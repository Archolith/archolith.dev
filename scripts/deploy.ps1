<#
.SYNOPSIS
Atomic release deploy of the static site to the SSD Nodes host (PowerShell 7).

.DESCRIPTION
Builds the allow-listed payload locally, packs it as a tar with a sha256 manifest,
uploads it to <SiteRoot>/releases/ and runs scripts/remote-release.sh on the host over
ssh stdin. The remote script verifies the files, flips the `current` symlink atomically,
checks the site through Caddy, and prunes old releases. Use -Rollback to switch back and
-List to show releases. Nothing is purged on Cloudflare; ?v= cache-busters handle that.

Requires the OpenSSH alias in ~/.ssh/config (pinned known_hosts). ssh/scp run with
BatchMode=yes and never accept new host keys.
#>
param(
    [string]$Target = "contabo",
    [string]$SiteRoot = "/var/www/html/releases/archolith.dev",
    [ValidateRange(2, 1000)]
    [int]$Keep = 5,
    [switch]$PlanOnly,
    [switch]$AllowDirty,
    [switch]$Rollback,
    [string]$To,
    [switch]$List
)

$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$remoteScriptPath = Join-Path $PSScriptRoot "remote-release.sh"
$payloadItems = @(
    "index.html",
    "privacy.html",
    "code-graph-memory.html",
    "mcp-memory-server.html",
    "hermes-agent-memory.html",
    "shared-agent-memory.html",
    "claude-md-memory.html",
    "pages.css",
    "favicon.ico",
    "favicon.svg",
    "favicon-32x32.png",
    "og-image.png",
    "robots.txt",
    "sitemap.xml",
    "fonts",
    "hero",
    "logos"
)

# Everything below is interpolated into a remote command line, so keep it to a safe charset.
if ($Target -notmatch '^[A-Za-z0-9._@-]+$') { throw "Invalid -Target: $Target" }
if ($SiteRoot -notmatch '^/[A-Za-z0-9._/-]+$' -or $SiteRoot.TrimEnd('/') -eq '') { throw "Invalid -SiteRoot: $SiteRoot" }
$SiteRoot = $SiteRoot.TrimEnd('/')
if ($To -and $To -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') { throw "Invalid -To release id: $To" }
if ($To -and -not $Rollback) { throw "-To only applies with -Rollback." }
if ($Rollback -and $List) { throw "Use either -Rollback or -List, not both." }

$sshOpts = @("-o", "BatchMode=yes")

function Get-Tool {
    param([string]$Name)
    $cmd = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $cmd) { throw "$Name not found on PATH." }
    return $cmd.Source
}

function Format-RemoteCommand {
    param([string[]]$RemoteArgs)
    return "ssh $($sshOpts -join ' ') $Target bash -s -- $($RemoteArgs -join ' ') < scripts/remote-release.sh"
}

# Streams scripts/remote-release.sh to `ssh <Target> bash -s -- <args>` on stdin as raw
# LF bytes (no CRLF, no BOM, no PowerShell string re-encoding). Returns stdout lines.
function Invoke-RemoteRelease {
    param([string[]]$RemoteArgs)

    $bytes = [System.IO.File]::ReadAllBytes($remoteScriptPath)
    $clean = [System.Collections.Generic.List[byte]]::new($bytes.Length)
    foreach ($b in $bytes) { if ($b -ne 13) { $clean.Add($b) } }

    $psi = [System.Diagnostics.ProcessStartInfo]::new((Get-Tool "ssh"))
    foreach ($o in $sshOpts) { $psi.ArgumentList.Add($o) }
    $psi.ArgumentList.Add($Target)
    foreach ($a in @("bash", "-s", "--") + $RemoteArgs) { $psi.ArgumentList.Add($a) }
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false

    $proc = [System.Diagnostics.Process]::Start($psi)
    $errTask = $proc.StandardError.ReadToEndAsync()
    $stdin = $proc.StandardInput.BaseStream
    $stdin.Write($clean.ToArray(), 0, $clean.Count)
    $stdin.Flush()
    $stdin.Close()
    $out = $proc.StandardOutput.ReadToEnd()
    $proc.WaitForExit()
    $err = $errTask.GetAwaiter().GetResult()

    $lines = @($out -split "`r?`n" | Where-Object { $_ -ne "" })
    foreach ($l in $lines) { Write-Host "  remote: $l" }
    foreach ($l in @($err -split "`r?`n" | Where-Object { $_ -ne "" })) { Write-Host "  remote! $l" -ForegroundColor Yellow }
    if ($proc.ExitCode -ne 0) {
        throw "Remote command failed with exit code $($proc.ExitCode): $($RemoteArgs -join ' ')"
    }
    return $lines
}

function Get-ResultField {
    param([string[]]$Lines, [string]$Name)
    foreach ($l in $Lines) {
        if ($l -match "^RESULT\b.*\b$Name=(\S+)") { return $Matches[1] }
    }
    return $null
}

if (-not (Test-Path -LiteralPath $remoteScriptPath)) { throw "Missing $remoteScriptPath" }

# --- List / Rollback need no payload and no git state.
if ($List) {
    $remoteArgs = @("list", $SiteRoot)
    Write-Host "Listing releases on ${Target}:$SiteRoot"
    if ($PlanOnly) { Write-Host "PlanOnly set; would run:"; Write-Host "  $(Format-RemoteCommand $remoteArgs)"; exit 0 }
    Invoke-RemoteRelease $remoteArgs | Out-Null
    exit 0
}

if ($Rollback) {
    $remoteArgs = @("rollback", $SiteRoot)
    if ($To) { $remoteArgs += $To }
    Write-Host "Rolling back ${Target}:$SiteRoot to $(if ($To) { $To } else { 'the newest release older than current' })"
    if ($PlanOnly) { Write-Host "PlanOnly set; would run:"; Write-Host "  $(Format-RemoteCommand $remoteArgs)"; exit 0 }
    $lines = Invoke-RemoteRelease $remoteArgs
    $cur = Get-ResultField $lines "current"
    $prev = Get-ResultField $lines "previous"
    if ($cur) { Write-Host "Current release: $cur (previous: $prev)" }
    Write-Host "Roll forward again with: .\scripts\deploy.ps1 -Rollback -To $prev"
    exit 0
}

Push-Location $repoRoot
$workDir = $null
$succeeded = $false
try {
    $status = git status --porcelain
    if ($LASTEXITCODE -ne 0) { throw "Unable to read git status." }
    $dirty = [bool]$status
    if ($dirty -and -not $AllowDirty) {
        throw "Working tree is dirty. Commit first, or rerun with -AllowDirty for an intentional test deploy."
    }

    $commit = (git rev-parse --short HEAD).Trim()
    if ($LASTEXITCODE -ne 0) { throw "Unable to read git commit." }
    $branch = (git rev-parse --abbrev-ref HEAD).Trim()
    if ($LASTEXITCODE -ne 0) { throw "Unable to read git branch." }

    foreach ($item in $payloadItems) {
        if (-not (Test-Path -LiteralPath (Join-Path $repoRoot $item))) {
            throw "Missing deploy payload item: $item"
        }
    }

    $nowUtc = (Get-Date).ToUniversalTime()
    $releaseId = $commit
    if ($dirty) { $releaseId = "$commit-dirty-$($nowUtc.ToString('yyyyMMddHHmmss'))" }

    $workDir = Join-Path ([System.IO.Path]::GetTempPath()) ("archolith-dev-deploy-" + $releaseId)
    if (Test-Path -LiteralPath $workDir) { Remove-Item -LiteralPath $workDir -Recurse -Force }
    $payloadDir = Join-Path $workDir "payload"
    New-Item -ItemType Directory -Path $payloadDir -Force | Out-Null

    foreach ($item in $payloadItems) {
        Copy-Item -LiteralPath (Join-Path $repoRoot $item) -Destination (Join-Path $payloadDir $item) -Recurse -Force
    }

    # Manifest: "<sha256>  <relative path>" per file, sorted, LF endings, no BOM.
    $payloadFull = (Resolve-Path $payloadDir).Path
    $entries = @(Get-ChildItem -LiteralPath $payloadFull -Recurse -File | ForEach-Object {
        $rel = $_.FullName.Substring($payloadFull.Length).TrimStart("\", "/").Replace("\", "/")
        $hash = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        [pscustomobject]@{ Path = $rel; Hash = $hash }
    })
    if ($entries.Count -lt 2) { throw "Payload file list looks empty ($($entries.Count) entries); refusing to deploy." }
    if (-not ($entries | Where-Object { $_.Path -eq "index.html" })) { throw "Payload has no index.html." }
    $sorted = [string[]]($entries | ForEach-Object { $_.Path })
    [Array]::Sort($sorted, [System.StringComparer]::Ordinal)
    $byPath = @{}
    foreach ($e in $entries) { $byPath[$e.Path] = $e.Hash }
    $manifestText = (($sorted | ForEach-Object { "$($byPath[$_])  $_" }) -join "`n") + "`n"

    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    $manifestFile = Join-Path $workDir "$releaseId.files"
    [System.IO.File]::WriteAllText($manifestFile, $manifestText, $utf8NoBom)

    $record = [ordered]@{
        project = "archolith.dev"
        commit = $commit
        branch = $branch
        releaseId = $releaseId
        builtAtUtc = $nowUtc.ToString("yyyy-MM-ddTHH:mm:ssZ")
    }
    $jsonFile = Join-Path $workDir "$releaseId.json"
    [System.IO.File]::WriteAllText($jsonFile, (($record | ConvertTo-Json -Compress) + "`n"), $utf8NoBom)

    # System tar (bsdtar). The Git Bash tar on PATH would misread Windows paths.
    $tarExe = Join-Path $env:SystemRoot "System32\tar.exe"
    if (-not (Test-Path -LiteralPath $tarExe)) { $tarExe = Get-Tool "tar" }
    $tarFile = Join-Path $workDir "$releaseId.tar"
    & $tarExe -cf $tarFile -C $payloadFull .
    if ($LASTEXITCODE -ne 0) { throw "tar failed with exit code $LASTEXITCODE." }

    $releases = "$SiteRoot/releases"
    $uploads = @(
        @{ Local = "$releaseId.tar";   Remote = "$releases/.upload-$releaseId.tar" },
        @{ Local = "$releaseId.files"; Remote = "$releases/.upload-$releaseId.files" },
        @{ Local = "$releaseId.json";  Remote = "$releases/.upload-$releaseId.json" }
    )
    $remoteArgs = @("activate", $SiteRoot, $releaseId, "$Keep")

    Write-Host "Prepared archolith.dev release:"
    Write-Host "  Release id: $releaseId (commit $commit, branch $branch$(if ($dirty) { ', DIRTY tree' }))"
    Write-Host "  Local:      $workDir"
    Write-Host "  Files:      $($entries.Count) in $($payloadItems.Count) payload items"
    Write-Host "  Remote:     ${Target}:$SiteRoot (keep newest $Keep releases)"
    foreach ($item in $payloadItems) { Write-Host "    - $item" }
    Write-Host "Steps:"
    foreach ($u in $uploads) {
        Write-Host "  scp $($sshOpts -join ' ') $($u.Local) ${Target}:$($u.Remote)"
    }
    Write-Host "  $(Format-RemoteCommand $remoteArgs)"
    Write-Host "  (remote: verify sha256 manifest, atomic symlink switch, Caddy check, auto-revert on failure, prune)"

    if ($PlanOnly) {
        Write-Host "PlanOnly set; not connecting. Payload kept at $workDir"
        $workDir = $null
        exit 0
    }

    # Validates the site root and creates releases/ there, which scp cannot do.
    Invoke-RemoteRelease @("prepare", $SiteRoot) | Out-Null
    $scp = Get-Tool "scp"
    Push-Location $workDir
    try {
        foreach ($u in $uploads) {
            & $scp @sshOpts -q $u.Local "${Target}:$($u.Remote)"
            if ($LASTEXITCODE -ne 0) { throw "scp of $($u.Local) failed with exit code $LASTEXITCODE." }
        }
    } finally {
        Pop-Location
    }

    $lines = Invoke-RemoteRelease $remoteArgs
    $alreadyCurrent = [bool]($lines | Where-Object { $_ -like "already current*" })
    $prev = Get-ResultField $lines "previous"
    $succeeded = $true

    if ($alreadyCurrent) {
        Write-Host "Release $releaseId was already current; nothing changed."
    } else {
        Write-Host "Deployed release: $releaseId"
        Write-Host "Previous release: $(if ($prev) { $prev } else { 'none' })"
        if ($prev -and $prev -ne "none") {
            Write-Host "Rollback with:    .\scripts\deploy.ps1 -Rollback -To $prev"
        } else {
            Write-Host "Rollback with:    .\scripts\deploy.ps1 -Rollback   (no previous release yet)"
        }
    }
    Write-Host "If updated JS/CSS appears stale, purge Cloudflare cache for archolith.dev."
} finally {
    Pop-Location
    if ($workDir -and $succeeded -and (Test-Path -LiteralPath $workDir)) {
        Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
