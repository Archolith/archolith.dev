#!/usr/bin/env bash
# Offline self-test for scripts/remote-release.sh. Needs bash, flock, tar, sha256sum, GNU find.
# Sets REMOTE_RELEASE_SKIP_HTTP=1 (test-only switch that skips the Caddy curl step).
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="$here/remote-release.sh"
command -v flock >/dev/null || { echo "flock not available; cannot run" >&2; exit 2; }

export REMOTE_RELEASE_SKIP_HTTP=1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
root="$work/site"
mkdir -p "$root"
fails=0

ok()   { echo "PASS: $*"; }
fail() { echo "FAIL: $*"; fails=$((fails + 1)); }
check() { local desc=$1; shift; if "$@"; then ok "$desc"; else fail "$desc"; fi; }
seq_n=0

# upload <id> [tamper]: builds a payload and stages the three uploads like deploy.ps1 does.
upload() {
    local id=$1 tamper=${2:-} src="$work/src-$1"
    rm -rf "$src"; mkdir -p "$src/fonts"
    echo "<html>$id</html>" > "$src/index.html"
    echo "@font-face{}" > "$src/fonts/fonts.css"
    (cd "$src" && find . -type f -printf '%P\n' | LC_ALL=C sort | xargs sha256sum) > "$work/$id.files"
    echo "{\"project\":\"archolith.dev\",\"releaseId\":\"$id\",\"builtAtUtc\":\"2026-01-0${id#r}T00:00:00Z\"}" > "$work/$id.json"
    if [ "$tamper" = "tamper" ]; then echo "evil" >> "$src/index.html"; fi
    if [ "$tamper" = "extra" ]; then echo "x" > "$src/extra.txt"; fi
    mkdir -p "$root/releases"
    tar -cf "$root/releases/.upload-$id.tar" -C "$src" .
    cp "$work/$id.files" "$root/releases/.upload-$id.files"
    cp "$work/$id.json" "$root/releases/.upload-$id.json"
}

# Directory mtime drives ordering; make it deterministic.
stamp() { seq_n=$((seq_n + 1)); touch -d "@$((1700000000 + seq_n * 1000))" "$root/releases/$1"; }

current() { basename "$(readlink "$root/current")"; }

# --- activate r1 (first deploy, no previous)
upload r1
out=$(bash "$script" activate "$root" r1 2); stamp r1
check "first activate switches to r1" test "$(current)" = r1
check "first activate has no previous" grep -q 'previous=none' <<<"$out"
check "symlink target is relative" test "$(readlink "$root/current")" = "releases/r1"
check "manifest not inside release" test ! -e "$root/releases/r1/deploy-files.txt"
check "r1.files and r1.json stored beside release" test -f "$root/releases/r1.files" -a -f "$root/releases/r1.json"
check "upload tar removed" test ! -e "$root/releases/.upload-r1.tar"
check "dirs 755" test "$(stat -c %a "$root/releases/r1/fonts")" = 755
check "files 644" test "$(stat -c %a "$root/releases/r1/index.html")" = 644

# --- activate r1 again: already current
upload r1
out=$(bash "$script" activate "$root" r1 2)
check "second activate says already current" grep -q 'already current' <<<"$out"
check "already-current cleans temp uploads" test ! -e "$root/releases/.upload-r1.tar"

# --- tampered file must fail and not switch
upload r2 tamper
if bash "$script" activate "$root" r2 2 >/dev/null 2>&1; then fail "tampered activate should fail"; else ok "tampered activate fails"; fi
check "tampered activate did not switch" test "$(current)" = r1
check "tampered release not installed" test ! -e "$root/releases/r2"
check "tampered staging removed" test ! -e "$root/releases/r2.staging"
upload r2 extra
if bash "$script" activate "$root" r2 2 >/dev/null 2>&1; then fail "extra-file activate should fail"; else ok "extra-file activate fails"; fi
check "extra-file activate did not switch" test "$(current)" = r1

# --- good r2, r3, r4 with keep=2
for r in r2 r3 r4; do upload "$r"; bash "$script" activate "$root" "$r" 2 >/dev/null; stamp "$r"; done
check "current is r4" test "$(current)" = r4
check "previous r3 kept" test -d "$root/releases/r3"
check "r1 pruned" test ! -e "$root/releases/r1"
check "r2 pruned" test ! -e "$root/releases/r2"
check "r1/r2 .files .json pruned" test ! -e "$root/releases/r1.files" -a ! -e "$root/releases/r2.json"
check "r3/r4 records kept" test -f "$root/releases/r3.files" -a -f "$root/releases/r4.json"

# --- list
out=$(bash "$script" list "$root")
check "list marks current" grep -q '^r4 .*\[current\]' <<<"$out"
check "list marks previous" grep -q '^r3 .*\[previous\]' <<<"$out"
check "list shows built time" grep -q 'built 2026-01-04' <<<"$out"

# --- rollback (no id) and explicit
out=$(bash "$script" rollback "$root")
check "rollback moves to r3" test "$(current)" = r3
check "rollback reports previous r4" grep -q 'previous=r4' <<<"$out"
if bash "$script" rollback "$root" nope >/dev/null 2>&1; then fail "rollback to missing id should fail"; else ok "rollback to missing id fails"; fi
check "failed rollback left current" test "$(current)" = r3
bash "$script" rollback "$root" r4 >/dev/null
check "explicit rollback to r4" test "$(current)" = r4

# --- prune never removes current or previous even when they are old
bash "$script" rollback "$root" r3 >/dev/null     # current r3 (older), previous r4
upload r5; bash "$script" activate "$root" r5 2 >/dev/null; stamp r5
upload r6; bash "$script" activate "$root" r6 2 >/dev/null; stamp r6
check "current r6 present" test -d "$root/releases/r6"
check "previous r5 present" test -d "$root/releases/r5"
check "old r3 pruned once neither current nor previous" test ! -e "$root/releases/r3"

# --- lock contention
exec 8>"$root/.deploy.lock"; flock -n 8
upload r7
if bash "$script" activate "$root" r7 2 >/dev/null 2>"$work/lock.err"; then fail "activate under lock should fail"; else
    if grep -q 'another deploy holds' "$work/lock.err"; then ok "lock contention fails clearly"; else fail "lock error text"; fi
fi
flock -u 8
check "lock contention did not switch" test "$(current)" = r6

# --- root safety
if bash "$script" activate / r8 2 >/dev/null 2>&1; then fail "root / should be refused"; else ok "root / refused"; fi
if bash "$script" activate "" r8 2 >/dev/null 2>&1; then fail "empty root should be refused"; else ok "empty root refused"; fi
if bash "$script" activate "$work/missing" r8 2 >/dev/null 2>&1; then fail "missing root should be refused"; else ok "missing root refused"; fi

echo "failures: $fails"
[ "$fails" = 0 ]
