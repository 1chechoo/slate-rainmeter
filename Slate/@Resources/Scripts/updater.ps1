# Slate release Checker & 1-Click Self-Updater
# Actions: Check (respects 6h cache unless -Force), Apply (downloads latest release & updates skins safely), OpenNotes
param(
    [ValidateSet('Check', 'Apply', 'OpenNotes')]
    [string]$Action = 'Check',
    [switch]$Force
)

$ErrorActionPreference = 'SilentlyContinue'
# Rainmeter starts this script, so its own process tells where it lives (not always Program Files)
$rm = (Get-Process Rainmeter -ErrorAction SilentlyContinue | Select-Object -First 1).Path
if (-not $rm) { $rm = Join-Path $env:ProgramFiles 'Rainmeter\Rainmeter.exe' }
$rmIni = Join-Path $env:APPDATA 'Rainmeter\Rainmeter.ini'
$stateDir = Join-Path $env:APPDATA 'Rainmeter\SlateWork'
New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
$updateFile = Join-Path $stateDir 'update-state.json'
$logFile = Join-Path $stateDir 'update.log'

function Write-Log([string]$msg) {
    "$([DateTime]::Now.ToString('s')) $msg" | Add-Content -Path $logFile -Encoding UTF8
}

# Rainmeter 4.5+ needs UTF-16 LE (with BOM) .ini/.inc to read Unicode symbols
function Convert-SkinToUtf16 {
    Get-ChildItem $skinDir -Recurse -Include *.ini, *.inc | ForEach-Object {
        $t = [System.IO.File]::ReadAllText($_.FullName)
        [System.IO.File]::WriteAllText($_.FullName, $t, [System.Text.Encoding]::Unicode)
    }
}

# variables.inc keys the release owns: an update always brings their new value. Every other key is the user's.
$releaseKeys = '^(SlateVersion|SlateRepo|TimeFormat\d+|CardColor|CardStroke|CardBevel|GraphBorder|TextPrimary|TextSecondary|TextFaint|BarTrack|Font\w+)$'

# key -> value of every user key in a variables.inc text
function Get-UserVars([string]$text) {
    $vars = [ordered]@{}
    foreach ($m in [regex]::Matches($text, '(?m)^([A-Za-z0-9_]+)=([^\r\n]*)')) {
        if ($m.Groups[1].Value -notmatch $releaseKeys) { $vars[$m.Groups[1].Value] = $m.Groups[2].Value }
    }
    $vars
}

# Puts the user's values into the new release's variables.inc; keys the new file no longer has are dropped
function Merge-UserVars([string]$newText, $userVars) {
    foreach ($k in $userVars.Keys) {
        $line = "$k=$($userVars[$k])"
        $newText = [regex]::Replace($newText, "(?m)^$k=[^\r\n]*", [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $line })
    }
    $opacity = 0
    if ($userVars.Contains('CardOpacity') -and [int]::TryParse([string]$userVars['CardOpacity'], [ref]$opacity) -and $opacity -ge 10 -and $opacity -le 100) {
        $alpha = [int][Math]::Round($opacity * 255 / 100.0)
        $newText = [regex]::Replace($newText, '(?m)^CardColor=(\d+,\d+,\d+),\d+\r?$', "CardColor=`$1,$alpha")
    }
    $newText
}

# Resolve installed Slate folder and current version
$skinDir = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$varsInc = Join-Path $skinDir '@Resources\Variables.inc'
$currentVer = '3.0.0'
$repo = 'marcelofrau/slate-rainmeter'
if (Test-Path $varsInc) {
    $vContent = Get-Content $varsInc -Raw
    if ($vContent -match '(?m)^SlateVersion=([^\r\n]+)') { $currentVer = $Matches[1].Trim() }
    if ($vContent -match '(?m)^SlateRepo=([^\r\n]+)')    { $repo = $Matches[1].Trim() }
}

function Compare-SemVer([string]$v1, [string]$v2) {
    $c1 = ($v1 -replace '^v','').Split('-')[0]
    $c2 = ($v2 -replace '^v','').Split('-')[0]
    try {
        return ([version]$c1).CompareTo([version]$c2)
    } catch {
        return [string]::Compare($c1, $c2)
    }
}

function Set-UpdateBadge([bool]$hasUpdate, [string]$latestVer, [string]$tip) {
    $hidden = if ($hasUpdate) { '0' } else { '1' }
    $label  = if ($hasUpdate) { "UP v$latestVer" } else { '' }
    & $rm '!SetVariable' 'UpdateHidden' $hidden 'Slate\Clock'
    & $rm '!SetVariable' 'UpdateText'   $label  'Slate\Clock'
    & $rm '!SetVariable' 'UpdateTip'    $tip    'Slate\Clock'
    & $rm '!UpdateMeter' '*' 'Slate\Clock'
    & $rm '!Redraw' 'Slate\Clock'
}

function Show-ClockFlash([string]$msg) {
    & $rm '!SetOption' 'MeterTZ' 'Text' $msg 'Slate\Clock'
    & $rm '!UpdateMeter' '*' 'Slate\Clock'
    & $rm '!Redraw' 'Slate\Clock'
    Start-Sleep -Milliseconds 1400
    & $rm '!SetOption' 'MeterTZ' 'Text' '%1' 'Slate\Clock'
    & $rm '!UpdateMeter' '*' 'Slate\Clock'
    & $rm '!Redraw' 'Slate\Clock'
}

$cached = @{
    lastCheckUtc = ''
    latestVersion = $currentVer
    releaseUrl = "https://github.com/$repo/releases"
    zipUrl = ''
}
if (Test-Path $updateFile) {
    try {
        $raw = Get-Content $updateFile -Raw | ConvertFrom-Json
        if ($raw.lastCheckUtc)  { $cached.lastCheckUtc  = [string]$raw.lastCheckUtc }
        if ($raw.latestVersion) { $cached.latestVersion = [string]$raw.latestVersion }
        if ($raw.releaseUrl)    { $cached.releaseUrl    = [string]$raw.releaseUrl }
        if ($raw.zipUrl)        { $cached.zipUrl        = [string]$raw.zipUrl }
    } catch {}
}

if ($Action -eq 'OpenNotes') {
    Start-Process $cached.releaseUrl
    exit 0
}

if ($Action -eq 'Check') {
    # Self-heal installs left half-done by the updater of v3.1.0 and older: files copied, never converted to UTF-16.
    # Never in a git checkout, where the files are UTF-8 on purpose.
    $vb = if ((Test-Path $varsInc) -and -not (Test-Path (Join-Path $skinDir '..\.git'))) { [System.IO.File]::ReadAllBytes($varsInc) } else { @() }
    if ($vb.Length -ge 2 -and -not ($vb[0] -eq 0xFF -and $vb[1] -eq 0xFE)) {
        Write-Log 'variables.inc not UTF-16: converting skin files and refreshing'
        Convert-SkinToUtf16
        & $rm !RefreshApp
        exit 0
    }

    $needFetch = $Force.IsPresent
    if (-not $needFetch) {
        if (-not $cached.lastCheckUtc) {
            $needFetch = $true
        } else {
            try {
                $lastDt = [DateTime]::Parse($cached.lastCheckUtc).ToUniversalTime()
                if (([DateTime]::UtcNow - $lastDt).TotalHours -ge 6) { $needFetch = $true }
            } catch { $needFetch = $true }
        }
    }

    if ($needFetch) {
        try {
            $headers = @{ 'User-Agent' = 'Slate-Rainmeter-Updater/3.0'; 'Accept' = 'application/vnd.github+json' }
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers -TimeoutSec 8
            if ($rel -and $rel.tag_name) {
                $latest = ($rel.tag_name -replace '^v','').Trim()
                $cached.latestVersion = $latest
                $cached.lastCheckUtc  = [DateTime]::UtcNow.ToString('o')
                if ($rel.html_url) { $cached.releaseUrl = [string]$rel.html_url }
                $asset = $rel.assets | Where-Object { $_.name -match '\.zip$' } | Select-Object -First 1
                if ($asset -and $asset.browser_download_url) {
                    $cached.zipUrl = [string]$asset.browser_download_url
                } else {
                    $cached.zipUrl = [string]$rel.zipball_url
                }
                $cached | ConvertTo-Json | Set-Content -Path $updateFile -Encoding UTF8
            }
        } catch { Write-Log "Check failed: $($_.Exception.Message)" }
    }

    $isNewer = (Compare-SemVer $cached.latestVersion $currentVer) -gt 0
    $tip = if ($isNewer) {
        "Slate v$($cached.latestVersion) available (installed: v$currentVer)`nLeft-click: 1-Click Auto-Update · Right-click: Release Notes"
    } else {
        "Slate v$currentVer (Up to date)"
    }
    Set-UpdateBadge $isNewer $cached.latestVersion $tip
    if ($Force -and -not $isNewer) {
        Show-ClockFlash "UP TO DATE v$currentVer"
    }
    exit 0
}

if ($Action -eq 'Apply') {
    & $rm '!SetOption' 'MeterTZ' 'Text' 'UPDATING SLATE...' 'Slate\Clock'
    & $rm '!UpdateMeter' '*' 'Slate\Clock'
    & $rm '!Redraw' 'Slate\Clock'

    # A git checkout is updated with git: /MIR below would wipe uncommitted work in it
    if (Test-Path (Join-Path $skinDir '..\.git')) {
        Write-Log 'Apply: skipped, the skin folder is a git checkout'
        Show-ClockFlash 'GIT CHECKOUT: USE GIT PULL'
        exit 1
    }

    # Keep every user value from the installed Variables.inc; only the release-owned keys take the new value
    $userVars = Get-UserVars $(if (Test-Path $varsInc) { [System.IO.File]::ReadAllText($varsInc) } else { '' })

    # Fresh release info: the zip and its SHA-256 (GitHub publishes a "digest" for every release asset)
    $zipUrl = ''; $zipHash = ''
    $targetVer = $cached.latestVersion
    try {
        $headers = @{ 'User-Agent' = 'Slate-Rainmeter-Updater/3.0'; 'Accept' = 'application/vnd.github+json' }
        $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers -TimeoutSec 10
        if ($rel -and $rel.tag_name) {
            $targetVer = ($rel.tag_name -replace '^v','').Trim()
            $asset = $rel.assets | Where-Object { $_.name -match '\.zip$' } | Select-Object -First 1
            if ($asset -and ([string]$asset.digest) -match '^sha256:([0-9a-fA-F]{64})$') {
                $zipUrl = [string]$asset.browser_download_url
                $zipHash = $Matches[1]
            }
        }
    } catch { Write-Log "Apply: release lookup failed: $($_.Exception.Message)" }

    # No verified zip, no update: the copy below replaces the whole skin folder
    if (-not $zipUrl) {
        Write-Log 'Apply: no zip asset with a sha256 digest'
        Show-ClockFlash 'UPDATE FAILED'
        exit 1
    }

    $tmpDir = Join-Path $env:TEMP "slate-update-$([Guid]::NewGuid().ToString('N').Substring(0,8))"
    New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
    $zipFile = Join-Path $tmpDir 'slate.zip'

    try {
        Invoke-WebRequest -Uri $zipUrl -OutFile $zipFile -UseBasicParsing -TimeoutSec 30
        $got = (Get-FileHash -Path $zipFile -Algorithm SHA256).Hash
        if ($got -ne $zipHash.ToUpperInvariant()) { throw "zip sha256 $got does not match the release digest $zipHash" }
        Expand-Archive -Path $zipFile -DestinationPath $tmpDir -Force

        # Find extracted Slate skin directory
        $extractedSlate = Get-ChildItem -Path $tmpDir -Recurse -Directory -Filter 'Slate' |
            Where-Object { Test-Path (Join-Path $_.FullName '@Resources\Variables.inc') } |
            Select-Object -First 1

        if (-not $extractedSlate) {
            # Fallback if zip root is the Slate folder itself
            if (Test-Path (Join-Path $tmpDir '@Resources\Variables.inc')) {
                $extractedSlate = Get-Item $tmpDir
            }
        }

        if ($extractedSlate) {
            # /MIR drops files a release removed. /XF: quotes.txt is the user's own list, never replaced or deleted.
            # /R /W: a locked file must fail fast, not retry for days (robocopy default is 1,000,000 x 30 s)
            robocopy $extractedSlate.FullName $skinDir /MIR /XF quotes.txt /R:2 /W:1 /NJH /NJS /NDL /NFL | Out-Null
            $rc = $LASTEXITCODE

            # Restore user's personal variables into the new Variables.inc (also after a partial copy)
            if ((Test-Path $varsInc) -and $userVars.Count -gt 0) {
                $vText = Merge-UserVars ([System.IO.File]::ReadAllText($varsInc)) $userVars
                [System.IO.File]::WriteAllText($varsInc, $vText, [System.Text.Encoding]::Unicode)
            }

            Convert-SkinToUtf16
            if ($rc -ge 8) { throw "robocopy failed with exit code $rc" }

            $cached.latestVersion = $targetVer
            $cached.lastCheckUtc  = [DateTime]::UtcNow.ToString('o')
            $cached | ConvertTo-Json | Set-Content -Path $updateFile -Encoding UTF8

            Set-UpdateBadge $false $targetVer "Slate v$targetVer (Up to date)"
            Show-ClockFlash "UPDATED TO v$targetVer"
            $refresh = $true
        } else {
            Write-Log "Apply: no Slate folder in $zipUrl"
            Show-ClockFlash 'UPDATE ERR: ZIP'
        }
    } catch {
        Write-Log "Apply failed: $($_.Exception.Message)"
        Show-ClockFlash 'UPDATE ERROR'
    } finally {
        Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    # Last: the refresh restarts the Clock, whose RunCommand then kills this script
    if ($refresh) { & $rm !RefreshApp }
}
