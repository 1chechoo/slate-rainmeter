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

$old = "SlateVersion=3.2.0`r`nVizHeight=90`r`nFontMain=Mine`r`nShortcutPath1=C:\a `$1 b`r`nCardOpacity=37`r`nDisableCardBlur=1`r`nGone=1`r`n"
$new = "SlateVersion=3.4.0`r`nVizHeight=72`r`nFontMain=Oxanium`r`nShortcutPath1=explorer.exe`r`nCardOpacity=55`r`nCardColor=26,28,34,140`r`nDisableCardBlur=0`r`nBrandNew=5`r`n"
$merged = Merge-UserVars $new (Get-UserVars $old)
Test-That 'updater keeps a user value' ($merged -match '(?m)^VizHeight=90\r?$') $merged
Test-That 'updater takes the new version' ($merged -match '(?m)^SlateVersion=3\.4\.0\r?$') $merged
Test-That 'updater takes release-owned fonts' ($merged -match '(?m)^FontMain=Oxanium\r?$') $merged
Test-That 'updater keeps $ in values literally' ($merged.Contains('ShortcutPath1=C:\a $1 b')) $merged
Test-That 'updater reapplies saved card opacity' ($merged -match '(?m)^CardColor=26,28,34,94\r?$') $merged
Test-That 'updater preserves compatibility mode' ($merged -match '(?m)^DisableCardBlur=1\r?$') $merged
Test-That 'updater keeps blur on for installations without a saved mode' ((Merge-UserVars $new (Get-UserVars 'CardOpacity=37')) -match '(?m)^DisableCardBlur=0\r?$') $merged
Test-That 'updater keeps keys new in the release' ($merged -match '(?m)^BrandNew=5\r?$') $merged
Test-That 'updater drops keys the release removed' (-not ($merged -match '(?m)^Gone=')) $merged

# ---------- 3. Rainmeter 5 realign must disable edge snapping before moving ----------
$relayout = Get-Content (Join-Path $root 'Slate/@Resources/Scripts/relayout.ps1') -Raw
Test-That 'layout uses 8px card gaps' ($relayout -match '\$gap = 8') 'missing 8px gap'
$snapBeforeMove = $relayout.IndexOf("& `$rm '!SnapEdges' '0' `$card.c")
$move = $relayout.IndexOf("& `$rm '!Move' `$tx `$ty `$card.c", $snapBeforeMove)
$restoreSnap = $relayout.IndexOf("& `$rm '!SnapEdges' '1' `$card.c", $move)
Test-That 'realign disables SnapEdges before Move' ($snapBeforeMove -ge 0 -and $move -gt $snapBeforeMove -and $restoreSnap -gt $move) 'missing guarded move order'

# ---------- 4. FrostedGlass is bundled inside Slate, not required globally ----------
$blur = Get-Content (Join-Path $root 'Slate/@Resources/blur.inc') -Raw
Test-That 'blur uses FrostedGlass' ($blur -match '(?m)^Plugin=FrostedGlass$') $blur
Test-That 'FrostedGlass uses the saved compatibility setting' ($blur -match '(?m)^Disabled=#DisableCardBlur#$') $blur
$glass64 = Join-Path $root 'Slate/@Vault/Plugins/FrostedGlass/64bit/FrostedGlass.dll'
$glass32 = Join-Path $root 'Slate/@Vault/Plugins/FrostedGlass/32bit/FrostedGlass.dll'
Test-That 'bundled 64-bit FrostedGlass exists' (Test-Path $glass64) 'missing 64-bit plugin'
Test-That 'bundled 32-bit FrostedGlass exists' (Test-Path $glass32) 'missing 32-bit plugin'
if (Test-Path $glass64) { Test-That 'FrostedGlass x64 hash' ((Get-FileHash $glass64 -Algorithm SHA256).Hash -eq '7F0432B620F6C22835FE8E99D9ACB7E95DAB53672CD27465E5BCE2D7E6B14525') 'unexpected plugin bytes' }
if (Test-Path $glass32) { Test-That 'FrostedGlass x86 hash' ((Get-FileHash $glass32 -Algorithm SHA256).Hash -eq 'C7CCE57C4D48889CA6B59AE7533B97DF196723AF6A0F061F3EEE14CEF2AFCEF5') 'unexpected plugin bytes' }

# ---------- 5. card opacity affects only the slate background ----------
$settingsText = Get-Content (Join-Path $root 'Slate/@Resources/Scripts/settings.ps1') -Raw
Test-That 'opacity writes CardColor' ($settingsText -match 'CardColor = "26,28,34,\$cardAlpha"') 'CardColor alpha is not derived from opacity'
Test-That 'opacity does not rewrite foreground alpha' ($settingsText -notmatch 'TextPrimary =|AccentFill = .*cardAlpha') 'foreground alpha is coupled to card opacity'

# ---------- 6. RunCommand measures need a "Run" (UpdateDivider alone never starts them) ----------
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

# ---------- 7. options Rainmeter silently ignores ----------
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
