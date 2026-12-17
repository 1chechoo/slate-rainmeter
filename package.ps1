# Builds Slate-vX.Y.Z.rmskin, the double-click package for Rainmeter's own skin installer.
# Usage: pwsh -NoProfile -File .\package.ps1 [-OutDir .\dist]
param(
    [string]$OutDir = (Join-Path $PSScriptRoot 'dist')
)

$ErrorActionPreference = 'Stop'
$ver = (Get-Content (Join-Path $PSScriptRoot 'VERSION') -Raw).Trim()
$out = Join-Path $OutDir "Slate-v$ver.rmskin"
$stage = Join-Path ([IO.Path]::GetTempPath()) "slate-rmskin-$([guid]::NewGuid().ToString('N'))"

try {
    New-Item -ItemType Directory -Force $OutDir, "$stage\Skins" | Out-Null
    Copy-Item (Join-Path $PSScriptRoot 'Slate') "$stage\Skins\Slate" -Recurse

    # Same as deploy.ps1: Rainmeter needs UTF-16 LE (with BOM) to read Unicode symbols in .ini/.inc.
    $utf16 = [Text.Encoding]::Unicode
    foreach ($f in Get-ChildItem "$stage\Skins" -Recurse -Include *.ini, *.inc) {
        [IO.File]::WriteAllText($f.FullName, [IO.File]::ReadAllText($f.FullName), $utf16)
    }

    # Opens DesktopClock; its right-click menu has "Realign widgets", which loads and places every other card.
    $manifest = @"
[rmskin]
Name=Slate
Author=Slate Contributors
Version=$ver
LoadType=Skin
Load=Slate\DesktopClock\DesktopClock.ini
VariableFiles=Slate\@Resources\variables.inc
MinimumRainmeter=4.5.0
MinimumWindows=10.0
"@
    [IO.File]::WriteAllText("$stage\RMSKIN.ini", $manifest, $utf16)

    Remove-Item $out -ErrorAction SilentlyContinue
    [IO.Compression.ZipFile]::CreateFromDirectory($stage, $out, [IO.Compression.CompressionLevel]::Optimal, $false)

    # Footer Rainmeter checks (struct PackageFooter): int64 size of the zip, byte flags, char key[7] = "RMSKIN\0".
    $zipSize = (Get-Item $out).Length
    $footer = [byte[]]([BitConverter]::GetBytes([int64]$zipSize) + [byte]0 + [Text.Encoding]::ASCII.GetBytes("RMSKIN") + [byte]0)
    $fs = [IO.File]::Open($out, 'Append')
    $fs.Write($footer, 0, $footer.Length)
    $fs.Close()
}
finally {
    Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
}

# Self-check: the footer and the zip must read back the way Rainmeter's installer reads them.
$bytes = [IO.File]::ReadAllBytes($out)
$tail = $bytes[($bytes.Length - 16)..($bytes.Length - 1)]
if ([BitConverter]::ToInt64($tail, 0) -ne ($bytes.Length - 16) -or [Text.Encoding]::ASCII.GetString($tail, 9, 6) -ne 'RMSKIN') { throw 'Bad .rmskin footer.' }
$zip = [IO.Compression.ZipFile]::OpenRead($out)
$names = $zip.Entries.FullName
$zip.Dispose()
$required = @(
    'RMSKIN.ini',
    'Skins/Slate/DesktopClock/DesktopClock.ini',
    'Skins/Slate/@Vault/Plugins/FrostedGlass/32bit/FrostedGlass.dll',
    'Skins/Slate/@Vault/Plugins/FrostedGlass/64bit/FrostedGlass.dll'
)
$missing = @($required | Where-Object { $names -notcontains $_ })
if ($missing) { throw "Missing entries in .rmskin: $($missing -join ', ')" }

Write-Host "Built $out ($([Math]::Round($bytes.Length / 1MB, 1)) MB, $($names.Count) entries)"
