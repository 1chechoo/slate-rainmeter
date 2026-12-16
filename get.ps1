# Slate one-line installer. Run in PowerShell (any version):
#   irm https://raw.githubusercontent.com/marcelofrau/slate-rainmeter/main/get.ps1 | iex
# Downloads the latest Slate release (not the main branch), checks its SHA-256, then starts the guided
# installer (install.ps1). Read it first if you like.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$dir = Join-Path $env:TEMP 'slate-install'
if (Test-Path $dir) { Remove-Item $dir -Recurse -Force }
New-Item -ItemType Directory $dir -Force | Out-Null
$zip = Join-Path $dir 'slate.zip'
try {
    $rel = Invoke-RestMethod 'https://api.github.com/repos/marcelofrau/slate-rainmeter/releases/latest' -Headers @{ 'User-Agent' = 'Slate-Installer' }
} catch {
    # Unauthenticated GitHub API: 60 requests per hour per IP, often shared behind an office network
    throw "Could not read the latest release from GitHub ($($_.Exception.Message)). Try again later, or download the .rmskin from https://github.com/marcelofrau/slate-rainmeter/releases"
}
$asset = $rel.assets | Where-Object { $_.name -like '*.zip' } | Select-Object -First 1
if (-not $asset -or "$($asset.digest)" -notmatch '^sha256:([0-9a-fA-F]{64})$') { throw 'No Slate release zip with a SHA-256 digest found.' }
$hash = $Matches[1].ToUpperInvariant()
Write-Host "Downloading Slate $($rel.tag_name)..."
Invoke-WebRequest $asset.browser_download_url -OutFile $zip -UseBasicParsing
if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $hash) { throw 'Download damaged: its SHA-256 does not match the release.' }
Expand-Archive $zip $dir -Force
$src = (Get-ChildItem $dir -Recurse -Filter install.ps1 | Select-Object -First 1).Directory

# Child process so the machine's execution policy cannot block install.ps1; prefer PowerShell 7 when present.
$ps = if (Get-Command pwsh.exe -ErrorAction SilentlyContinue) { 'pwsh.exe' } else { 'powershell.exe' }
& $ps -NoProfile -ExecutionPolicy Bypass -File (Join-Path $src.FullName 'install.ps1')