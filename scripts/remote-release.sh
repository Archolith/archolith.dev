#!/usr/bin/env bash
# Remote half of scripts/deploy.ps1. Runs on the web host (bash, GNU coreutils, flock, tar).
#
#   remote-release.sh activate <root> <id> <keep>
#   remote-release.sh rollback <root> [<id>]
#   remote-release.sh list <root>
#   remote-release.sh prepare <root>
#
# Layout under <root>:
#   releases/<id>/            served files (no manifest, no json)
#   releases/<id>.files       sha256 manifest ("<sha256>  <relative path>"), never served
#   releases/<id>.json        release record, never served
#   current -> releases/<id>  symlink Caddy serves
#   .previous                 id that was current before the last switch
#   .deploy.lock              flock target for mutating subcommands
#
# deploy.ps1 uploads three temporary files into releases/ before calling activate:
#   .upload-<id>.tar  .upload-<id>.files  .upload-<id>.json
#
# REMOTE_RELEASE_SKIP_HTTP=1 skips ONLY the curl verification through Caddy. It exists
# solely for scripts/test-remote-release.sh, which runs without Caddy. Never set it in a
# real deploy; deploy.ps1 does not.
set -euo pipefail

HOST_NAME="archolith.dev"

die() { echo "ERROR: $*" >&2; exit 1; }

check_root() {
    root=${1:-}
    [ -n "$root" ] || die "site root is empty"
    [ "$root" != "/" ] || die "refusing site root '/'"
    case "$root" in /*) ;; *) die "site root must be an absolute path: $root" ;; esac
    [ -d "$root" ] || die "site root is not an existing directory: $root"
    [ -O "$root" ] || die "site root is not owned by the current user: $root"
    root=${root%/}
    [ -n "$root" ] || die "refusing site root '/'"
    rel="$root/releases"
    mkdir -p "$rel"
}

take_lock() {
    exec 9>"$root/.deploy.lock"
    flock -n 9 || die "another deploy holds $root/.deploy.lock; try again when it finishes"
}

check_id() {
    case "${1:-}" in
        ""|.*|*[!A-Za-z0-9._-]*) die "invalid release id: '${1:-}'" ;;
    esac
}

current_id() {
    if [ -L "$root/current" ]; then
        basename "$(readlink "$root/current")"
    fi
}

# Release ids newest first (by directory mtime).
list_ids() {
    find "$rel" -mindepth 1 -maxdepth 1 -type d ! -name '*.staging' -printf '%T@ %f\n' \
        | LC_ALL=C sort -rn | sed 's/^[^ ]* //'
}

previous_id() {
    local cur p
    cur=$(current_id)
    p=""
    if [ -f "$root/.previous" ]; then
        p=$(head -n 1 "$root/.previous")
    fi
    if [ -n "$p" ] && [ "$p" != "$cur" ] && [ -d "$rel/$p" ]; then
        echo "$p"
        return 0
    fi
    older_than "$cur"
}

# Newest release older than $1 (or newest overall when $1 is empty / not found).
older_than() {
    local want=$1 seen=0 i
    if [ -z "$want" ]; then
        list_ids | sed -n 1p
        return 0
    fi
    while IFS= read -r i; do
        if [ "$seen" = 1 ]; then echo "$i"; return 0; fi
        if [ "$i" = "$want" ]; then seen=1; fi
    done < <(list_ids)
    return 0
}

switch_to() {
    local id=$1
    [ -d "$rel/$id" ] || die "release does not exist: $id"
    if [ -e "$root/current" ] && [ ! -L "$root/current" ]; then
        die "$root/current exists and is not a symlink; refusing to replace it"
    fi
    rm -f "$root/current.tmp"
    ln -s "releases/$id" "$root/current.tmp"
    mv -T "$root/current.tmp" "$root/current"
}

# verify_http <id> <full: 1|0>; prints reason to stderr and returns 1 on failure.
verify_http() {
    local id=$1 full=$2 body code want got
    if [ "${REMOTE_RELEASE_SKIP_HTTP:-}" = "1" ]; then
        echo "verify: HTTP check skipped (REMOTE_RELEASE_SKIP_HTTP=1, test only)"
        return 0
    fi
    body=$(mktemp)
    code=$(curl -fsS -k --max-time 20 --resolve "$HOST_NAME:443:127.0.0.1" \
        -o "$body" -w '%{http_code}' "https://$HOST_NAME/") || { rm -f "$body"; echo "GET / failed" >&2; return 1; }
    if [ "$code" != "200" ]; then rm -f "$body"; echo "GET / returned $code" >&2; return 1; fi
    if [ -f "$rel/$id.files" ]; then
        want=$(awk '$2 == "index.html" { print $1 }' "$rel/$id.files")
        got=$(sha256sum "$body" | cut -d' ' -f1)
        if [ -z "$want" ] || [ "$want" != "$got" ]; then
            rm -f "$body"; echo "GET / sha256 $got does not match manifest index.html sha256 '$want'" >&2; return 1
        fi
    fi
    rm -f "$body"
    if [ "$full" = "1" ]; then
        code=$(curl -fsS -k --max-time 20 --resolve "$HOST_NAME:443:127.0.0.1" \
            -o /dev/null -w '%{http_code}' "https://$HOST_NAME/fonts/fonts.css") || { echo "GET /fonts/fonts.css failed" >&2; return 1; }
        if [ "$code" != "200" ]; then echo "GET /fonts/fonts.css returned $code" >&2; return 1; fi
    fi
    echo "verify: https://$HOST_NAME/ OK"
    return 0
}

cmd_activate() {
    local id=${2:-} keep=${3:-}
    check_root "${1:-}"
    check_id "$id"
    case "$keep" in ""|*[!0-9]*) die "keep must be a number" ;; esac
    [ "$keep" -ge 2 ] || die "keep must be at least 2"
    take_lock

    local up_tar="$rel/.upload-$id.tar" up_files="$rel/.upload-$id.files" up_json="$rel/.upload-$id.json"
    local staging="$rel/$id.staging" cur prev
    cur=$(current_id)

    if [ "$cur" = "$id" ] && [ -d "$rel/$id" ]; then
        rm -f "$up_tar" "$up_files" "$up_json"
        echo "already current: $id"
        return 0
    fi

    [ -f "$up_tar" ] && [ -f "$up_files" ] && [ -f "$up_json" ] || die "missing uploaded files for $id in $rel"

    abort_staging() { rm -rf "$staging"; rm -f "$up_tar" "$up_files" "$up_json"; die "$1"; }

    rm -rf "$staging"
    mkdir "$staging"
    # -m: stamp with this host's clock; list_ids orders releases by mtime and the
    # deploying machine's clock may be skewed.
    tar -m -xf "$up_tar" -C "$staging" || abort_staging "tar extraction failed"

    [ -f "$staging/index.html" ] || abort_staging "index.html missing from release $id"
    if [ -n "$(find "$staging" ! -type f ! -type d -print -quit)" ]; then
        abort_staging "release contains entries that are neither files nor directories"
    fi

    local expected actual
    expected=$(awk '{ sub(/^[^ ]+  /, ""); print }' "$up_files" | LC_ALL=C sort)
    actual=$(cd "$staging" && find . -type f -printf '%P\n' | LC_ALL=C sort)
    if [ "$expected" != "$actual" ]; then
        echo "file list differs from manifest (< manifest, > staging):" >&2
        diff <(echo "$expected") <(echo "$actual") >&2 || true
        abort_staging "release $id has missing or extra files"
    fi
    (cd "$staging" && sha256sum -c --quiet "$up_files") >&2 || abort_staging "sha256 mismatch in release $id"

    find "$staging" -type d -exec chmod 755 {} +
    find "$staging" -type f -exec chmod 644 {} +

    if [ -d "$rel/$id" ]; then
        echo "replacing existing non-current release $id"
        rm -rf "$rel/$id"
    fi
    mv -T "$staging" "$rel/$id"
    mv -f "$up_files" "$rel/$id.files"
    mv -f "$up_json" "$rel/$id.json"
    chmod 644 "$rel/$id.files" "$rel/$id.json"
    rm -f "$up_tar"

    prev=$cur
    switch_to "$id"
    if ! verify_http "$id" 1; then
        if [ -n "$prev" ] && [ -d "$rel/$prev" ]; then
            switch_to "$prev"
            die "verification of $id failed; switched back to $prev"
        fi
        die "verification of $id failed; there was no previous release to switch back to"
    fi

    if [ -n "$prev" ]; then echo "$prev" > "$root/.previous"; fi
    prune "$keep"
    echo "RESULT current=$id previous=${prev:-none}"
}

prune() {
    local keep=$1 n=0 id cur prev
    cur=$(current_id)
    prev=$(previous_id)
    while IFS= read -r id; do
        n=$((n + 1))
        [ "$n" -le "$keep" ] && continue
        [ "$id" = "$cur" ] && continue
        [ -n "$prev" ] && [ "$id" = "$prev" ] && continue
        echo "prune: $id"
        rm -rf "$rel/$id" "$rel/$id.files" "$rel/$id.json"
    done < <(list_ids)
}

cmd_rollback() {
    local target=${2:-} cur
    check_root "${1:-}"
    take_lock
    cur=$(current_id)
    [ -n "$cur" ] || die "no current release"
    if [ -z "$target" ]; then
        target=$(older_than "$cur")
        [ -n "$target" ] || die "no release older than $cur to roll back to"
    fi
    check_id "$target"
    [ -d "$rel/$target" ] || die "release does not exist: $target"
    if [ "$target" = "$cur" ]; then
        echo "already current: $target"
        return 0
    fi
    switch_to "$target"
    if ! verify_http "$target" 0; then
        switch_to "$cur"
        die "verification of $target failed; switched back to $cur"
    fi
    echo "$cur" > "$root/.previous"
    echo "RESULT current=$target previous=$cur"
}

cmd_list() {
    local cur prev id built mark
    check_root "${1:-}"
    cur=$(current_id)
    prev=$(previous_id)
    while IFS= read -r id; do
        built=""
        if [ -f "$rel/$id.json" ]; then
            built=$(sed -n 's/.*"builtAtUtc"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$rel/$id.json" | head -n 1)
        fi
        mark=""
        [ "$id" = "$cur" ] && mark=" [current]"
        [ -n "$prev" ] && [ "$id" = "$prev" ] && mark="$mark [previous]"
        echo "$id  built ${built:-unknown}$mark"
    done < <(list_ids)
}

sub=${1:-}
[ $# -gt 0 ] && shift
case "$sub" in
    activate) cmd_activate "$@" ;;
    rollback) cmd_rollback "$@" ;;
    list)     cmd_list "$@" ;;
    # Run by deploy.ps1 before uploading: check_root creates releases/ on a fresh root.
    prepare)  check_root "${1:-}"; echo "prepared $rel" ;;
    *) die "usage: remote-release.sh activate <root> <id> <keep> | rollback <root> [<id>] | list <root> | prepare <root>" ;;
esac
