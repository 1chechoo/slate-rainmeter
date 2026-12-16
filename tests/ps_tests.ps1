# Checks for the PowerShell side and the skin files. Run: pwsh -NoProfile -File tests/ps_tests.ps1
# 1. every .ps1 parses  2. the updater keeps user values  3. every RunCommand measure is started somewhere
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$failed = 0; $passed = 0
function Test-That([string]$name, [bool]$ok, $detail) {
    if ($ok) { $script:passed++ } else { $script:failed++; Write-Host "FAIL $name -> $detail" }
}

# ---------- 1. parse ----------
foreach ($f in Get-ChildItem $root -Recurse -Filter *.ps1 | Where-Object FullName -notmatch '[\\/](dist|\.git)[\\/]') {
    $errs = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs)
    Test-That "parse $($f.Name)" ($errs.Count -eq 0) ($errs | Select-Object -First 1)
}

# ---------- 2. updater: user values survive, release-owned values update ----------
$updater = Join-Path $root 'Slate/@Resources/Scripts/updater.ps1'
$ast = [System.Management.Automation.Language.Parser]::ParseFile($updater, [ref]$null, [ref]$null)
foreach ($fn in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -in 'Get-UserVars', 'Merge-UserVars' }, $true)) {
    . ([scriptblock]::Create($fn.Extent.Text))
}
$releaseKeys = ($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$releaseKeys' }, $true) |
    Select-Object -First 1).Right.Extent.Text.Trim("'")

$old = "SlateVersion=3.2.0`r`nVizHeight=90`r`nFontMain=Mine`r`nShortcutPath1=C:\a `$1 b`r`nGone=1`r`n"
$new = "SlateVersion=3.4.0`r`nVizHeight=72`r`nFontMain=Oxanium`r`nShortcutPath1=explorer.exe`r`nBrandNew=5`r`n"
$merged = Merge-UserVars $new (Get-UserVars $old)
Test-That 'updater keeps a user value' ($merged -match '(?m)^VizHeight=90\r?$') $merged
Test-That 'updater takes the new version' ($merged -match '(?m)^SlateVersion=3\.4\.0\r?$') $merged
Test-That 'updater takes release-owned fonts' ($merged -match '(?m)^FontMain=Oxanium\r?$') $merged
Test-That 'updater keeps $ in values literally' ($merged.Contains('ShortcutPath1=C:\a $1 b')) $merged
Test-That 'updater keeps keys new in the release' ($merged -match '(?m)^BrandNew=5\r?$') $merged
Test-That 'updater drops keys the release removed' (-not ($merged -match '(?m)^Gone=')) $merged

# ---------- 3. RunCommand measures need a "Run" (UpdateDivider alone never starts them) ----------
$skinFiles = Get-ChildItem (Join-Path $root 'Slate') -Recurse -Include *.ini, *.inc, *.lua
$allText = ($skinFiles | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
foreach ($f in $skinFiles | Where-Object Extension -in '.ini', '.inc') {
    $section = $null
    foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
        if ($line -match '^\[(.+)\]') { $section = $Matches[1] }
        elseif ($section -and $line -match '^Plugin=RunCommand') {
            $started = $allText -match ([regex]::Escape($section) + '[''"]?\s*,?\s*[''"]Run[''"]')
            Test-That "RunCommand $($f.Name) [$section] is started" $started 'no !CommandMeasure ... "Run" anywhere'
        }
    }
}

# ---------- 4. options Rainmeter silently ignores ----------
foreach ($f in $skinFiles) {
    $t = [IO.File]::ReadAllText($f.FullName)
    # The [Rainmeter] section does not take !SetOption (docs: rainmeter-section), so e.g. Update cannot change at runtime
    Test-That "$($f.Name): no !SetOption on [Rainmeter]" (-not ($t -match "SetOption['""]?\s*,?\s*['""]?Rainmeter['""]?\s*,?\s*['""]?Update")) 'found'
}
foreach ($f in $skinFiles | Where-Object Extension -in '.ini', '.inc') {
    foreach ($sec in [regex]::Split([IO.File]::ReadAllText($f.FullName), '(?m)^(?=\[)')) {
        # IfConditionMode only affects IfCondition; an IfMatch without IfMatchMode=1 fires once, on the first match
        if ($sec -match '(?m)^IfMatch=' -and $sec -match '(?m)^IfConditionMode=' -and $sec -notmatch '(?m)^IfCondition=') {
            Test-That "$($f.Name) $(($sec -split "`n")[0].Trim()): IfMatch uses IfMatchMode" $false 'IfConditionMode on an IfMatch-only section'
        }
    }
}

Write-Host "$passed passed, $failed failed"
exit [int]($failed -gt 0)
