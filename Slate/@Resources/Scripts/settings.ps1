# Slate settings - location, units, world clocks, accent color, cards and layout.
# Opened from the clock context menu ("Slate settings"). Runs only while the window is open, so it costs
# nothing the rest of the time. Writes @Resources\variables.inc (kept across updates by updater.ps1) and
# refreshes only the skins that use the changed values.
param([switch]$NoUI, [switch]$Detached)

# RunCommand kills the process it started when its skin refreshes (accent change, locking the layout), which
# closed this window. Start a copy it does not own and let the RunCommand child exit at once.
if (-not $NoUI -and -not $Detached) {
    # CreateNoWindow: no console flash. Not Start-Process -WindowStyle Hidden, which would hide the form as well.
    $psi = [Diagnostics.ProcessStartInfo]::new('pwsh.exe', "-NoProfile -STA -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Detached")
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    [Diagnostics.Process]::Start($psi) | Out-Null
    exit 0
}

$ErrorActionPreference = 'Stop'
$rm = (Get-Process Rainmeter -ErrorAction SilentlyContinue | Select-Object -First 1).Path
if (-not $rm) { $rm = Join-Path $env:ProgramFiles 'Rainmeter\Rainmeter.exe' }
$varsInc = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\variables.inc'))
$inv = [cultureinfo]::InvariantCulture

# ---------- variables.inc (UTF-16 once deployed, UTF-8 in the repo: keep whatever it is) ----------

function Read-Vars {
    $b = [IO.File]::ReadAllBytes($varsInc)
    $script:utf16 = $b.Length -ge 2 -and $b[0] -eq 0xFF -and $b[1] -eq 0xFE
    $enc = if ($script:utf16) { [Text.Encoding]::Unicode } else { [Text.UTF8Encoding]::new($false) }
    $script:text = $enc.GetString($b).TrimStart([char]0xFEFF)
    $map = @{}
    foreach ($m in [regex]::Matches($script:text, '(?m)^([A-Za-z0-9_]+)=([^\r\n]*)')) {
        $map[$m.Groups[1].Value] = $m.Groups[2].Value
    }
    $map
}

function Write-Vars([hashtable]$new) {
    $t = $script:text
    foreach ($k in $new.Keys) {
        $line = "$k=$($new[$k])"
        if ($t -match "(?m)^$k=") {
            $t = [regex]::Replace($t, "(?m)^$k=[^\r\n]*", [Text.RegularExpressions.MatchEvaluator]{ param($m) $line })
        } else {
            $t = $t.TrimEnd() + "`n$line`n"
        }
    }
    $enc = if ($script:utf16) { [Text.Encoding]::Unicode } else { [Text.UTF8Encoding]::new($false) }
    [IO.File]::WriteAllText($varsInc, $t, $enc)
}

# ---------- parsing / formatting ----------

# '#6EB9AC', '6EB9AC', '#6eb' or '110,185,172' -> @(r,g,b), else $null
function ConvertTo-Rgb([string]$s) {
    $s = $s.Trim()
    if ($s -match '^#?([0-9a-fA-F]{3})$') { $s = ($Matches[1].ToCharArray() | ForEach-Object { "$_$_" }) -join '' }
    if ($s -match '^#?([0-9a-fA-F]{6})$') {
        $h = $Matches[1]
        return @(0, 2, 4 | ForEach-Object { [Convert]::ToInt32($h.Substring($_, 2), 16) })
    }
    if ($s -match '^(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})$') {
        $v = @([int]$Matches[1], [int]$Matches[2], [int]$Matches[3])
        if (($v | Where-Object { $_ -gt 255 }).Count -eq 0) { return $v }
    }
    $null
}

# '5.5', '-8', '+5:30' -> hours as double, else $null
function ConvertTo-Offset([string]$s) {
    $s = $s.Trim().Replace(',', '.')
    if ($s -match '^([+-]?)(\d{1,2}):(\d{2})$') {
        $v = [int]$Matches[2] + [int]$Matches[3] / 60
        if ($Matches[1] -eq '-') { $v = -$v }
        return $v
    }
    $d = 0.0
    if ([double]::TryParse($s, [Globalization.NumberStyles]::Float, $inv, [ref]$d) -and $d -ge -12 -and $d -le 14) { return $d }
    $null
}

function Format-Num([double]$d, [string]$fmt) { $d.ToString($fmt, $inv) }

function Format-UtcLabel([double]$h) {
    $sign = if ($h -lt 0) { '-' } else { '+' }
    $abs = [Math]::Abs($h)
    $hh = [int][Math]::Floor($abs)
    $mm = [int][Math]::Round(($abs - $hh) * 60)
    if ($mm -eq 0) { "UTC$sign$hh" } else { "UTC$sign${hh}:{0:00}" -f $mm }
}

# ---------- place lookup (Open-Meteo geocoding: free, no key) ----------

function Find-Place([string]$q) {
    $u = 'https://geocoding-api.open-meteo.com/v1/search?count=6&language=en&format=json&name=' + [uri]::EscapeDataString($q)
    $r = Invoke-RestMethod -Uri $u -TimeoutSec 10
    if (-not $r.results) { return @() }
    @($r.results)
}

function Format-Place($p) {
    (@($p.name, $p.admin1, $p.country) | Where-Object { $_ }) -join ', '
}

# Offset of the zone's standard time and whether it observes DST. shortcut: Rainmeter applies DST with the
# machine's local rules, so a zone with different DST dates is off by an hour for a few weeks a year.
function Get-ZoneInfo([string]$id) {
    try {
        $z = [TimeZoneInfo]::FindSystemTimeZoneById($id)
        @{ Offset = $z.BaseUtcOffset.TotalHours; Dst = $z.SupportsDaylightSavingTime }
    } catch { $null }
}

if ($NoUI) { return }

# ---------- UI ----------

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
try { [Windows.Forms.Application]::SetHighDpiMode('PerMonitorV2') | Out-Null } catch {}
# Fonts follow the monitor DPI by themselves; positions and sizes are scaled by hand with the same factor.
$gdi = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $dpiScale = $gdi.DpiX / 96; $gdi.Dispose()
function Scale([int]$v) { [int][Math]::Round($v * $dpiScale) }

$bg = [Drawing.Color]::FromArgb(26, 28, 34)
$navBg = [Drawing.Color]::FromArgb(20, 22, 27)
$fieldBg = [Drawing.Color]::FromArgb(42, 45, 54)
$fg = [Drawing.Color]::FromArgb(230, 234, 242)
$dim = [Drawing.Color]::FromArgb(155, 164, 178)
$lineColor = [Drawing.Color]::FromArgb(44, 48, 58)
$hoverBg = [Drawing.Color]::FromArgb(32, 35, 42)

$cur = Read-Vars
$accRgb = ConvertTo-Rgb $cur['AccentColor']
if (-not $accRgb) { $accRgb = @(110, 185, 172) }
$accAlpha = if ($cur['AccentFill'] -match ',(\d+)$') { $Matches[1] } else { '42' }
$accColor = [Drawing.Color]::FromArgb($accRgb[0], $accRgb[1], $accRgb[2])
$scripts = $PSScriptRoot

$form = New-Object Windows.Forms.Form
$form.Text = 'Slate settings'
$form.ClientSize = New-Object Drawing.Size((Scale 640), (Scale 500))
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.BackColor = $bg
$form.ForeColor = $fg
$form.Font = New-Object Drawing.Font('Segoe UI', 9)
$form.Text = "Slate settings  ·  v$($cur['SlateVersion'])"
$form.KeyPreview = $true
$form.SuspendLayout()   # one layout pass at the end instead of one per control added

# Controls go to the current page ($script:page); coordinates are relative to it.
$script:page = $form
function New-Ctl([string]$type, [int]$x, [int]$y, [int]$w, [int]$h, [string]$text) {
    $c = New-Object "Windows.Forms.$type"
    $c.SetBounds((Scale $x), (Scale $y), (Scale $w), (Scale $h))
    if ($text) { $c.Text = $text }
    if ($type -eq 'TextBox') { $c.BackColor = $fieldBg; $c.ForeColor = $fg; $c.BorderStyle = 'FixedSingle' }
    if ($type -eq 'Button') { $c.FlatStyle = 'Flat'; $c.BackColor = $fieldBg; $c.FlatAppearance.BorderColor = $dim }
    if ($type -eq 'Label') { $c.ForeColor = $fg; $c.TextAlign = 'MiddleLeft' }
    if ($type -eq 'ComboBox') {
        # Owner-drawn: a DropDownList ignores BackColor under visual styles and shows a white box
        $c.DropDownStyle = 'DropDownList'; $c.FlatStyle = 'Flat'; $c.BackColor = $fieldBg; $c.ForeColor = $fg; $c.DrawMode = 'OwnerDrawFixed'
        $c.Add_DrawItem({
            param($s, $e)
            if ($e.Index -lt 0) { return }
            $sel = ($e.State -band [Windows.Forms.DrawItemState]::Selected) -and -not ($e.State -band [Windows.Forms.DrawItemState]::ComboBoxEdit)
            $br = New-Object Drawing.SolidBrush $(if ($sel) { $dim } else { $fieldBg })
            $e.Graphics.FillRectangle($br, $e.Bounds); $br.Dispose()
            [Windows.Forms.TextRenderer]::DrawText($e.Graphics, [string]$s.Items[$e.Index], $e.Font, $e.Bounds, $(if ($sel) { $bg } else { $fg }), [Windows.Forms.TextFormatFlags]'VerticalCenter, Left, EndEllipsis')
        })
    }
    $script:page.Controls.Add($c)
    $c
}

$headerFont = New-Object Drawing.Font('Segoe UI Semibold', 9)
function New-Header([string]$text, [int]$y) {
    $l = New-Ctl Label 16 $y 468 20 $text
    $l.ForeColor = $dim
    $l.Font = $headerFont
    $line = New-Ctl Panel 16 ($y + 20) 468 1 ''
    $line.BackColor = $lineColor
}

# Runs a Slate script without blocking the window (layout, updater)
function Start-SlateScript([string]$file, [string]$argLine) {
    Start-Process pwsh.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $scripts $file)`" $argLine"
}

# ---------- navigation: one panel per page ----------

$doubleBuffered = [Windows.Forms.Control].GetProperty('DoubleBuffered', [Reflection.BindingFlags]'NonPublic, Instance')
$nav = New-Ctl Panel 0 0 130 500 ''
$nav.BackColor = $navBg
$pages = [ordered]@{}
$navButtons = @{}
$script:current = ''
function Show-Page([string]$name) {
    $script:current = $name
    $pages[$name].Visible = $true   # show the new page first, then hide the rest: no empty frame in between
    foreach ($k in $pages.Keys) { if ($k -ne $name) { $pages[$k].Visible = $false } }
    foreach ($k in $navButtons.Keys) {
        $on = $k -eq $name
        $navButtons[$k].BackColor = if ($on) { $fieldBg } else { $navBg }
        $navButtons[$k].ForeColor = if ($on) { $accColor } else { $fg }
        $navButtons[$k].Controls[0].Visible = $on   # accent bar on the left edge
        $navButtons[$k].FlatAppearance.MouseOverBackColor = if ($on) { $fieldBg } else { $hoverBg }
    }
    if ($name -eq 'Layout') { Update-LayoutPage $(if ([DateTime]::Now -gt $script:lockPendingUntil) { Get-Locked } else { $script:locked }) }
}
$tip = New-Object Windows.Forms.ToolTip
$i = 0
foreach ($name in 'General', 'Appearance', 'Clocks', 'Cards', 'Extras', 'Layout', 'About') {
    $p = New-Ctl Panel 136 0 504 440 ''
    $p.Visible = $false
    $doubleBuffered.SetValue($p, $true)   # no flicker while a page paints
    $pages[$name] = $p
    $script:page = $nav
    $b = New-Ctl Button 0 (16 + $i * 40) 130 36 "    $name"
    $b.TextAlign = 'MiddleLeft'; $b.FlatAppearance.BorderSize = 0; $b.BackColor = $navBg; $b.TabStop = $false
    $b.FlatAppearance.MouseOverBackColor = $hoverBg; $b.FlatAppearance.MouseDownBackColor = $fieldBg
    $bar = New-Object Windows.Forms.Panel
    $bar.SetBounds(0, (Scale 8), (Scale 3), (Scale 20)); $bar.BackColor = $accColor; $bar.Visible = $false
    $b.Controls.Add($bar)
    $b.Tag = $name
    $b.Add_Click({ Show-Page $this.Tag })
    $navButtons[$name] = $b
    $script:page = $form
    $i++
}

# ---------- General: location, units, clock ----------

$script:page = $pages['General']
New-Header 'LOCATION  (weather, sunrise / sunset)' 10
New-Ctl Label 16 34 80 24 'Search city' | Out-Null
$tbSearch = New-Ctl TextBox 100 34 290 24 ''
$btnFind = New-Ctl Button 398 33 86 26 'Find'
New-Ctl Label 16 66 80 24 'Name' | Out-Null
$tbName = New-Ctl TextBox 100 66 150 24 $cur['LocationName']
New-Ctl Label 258 66 28 24 'Lat' | Out-Null
$tbLat = New-Ctl TextBox 288 66 76 24 $cur['Latitude']
New-Ctl Label 370 66 40 24 'Lon' | Out-Null
$tbLon = New-Ctl TextBox 412 66 72 24 $cur['Longitude']

function Select-Place($results) {
    if ($results.Count -eq 1) { return $results[0] }
    $dlg = New-Object Windows.Forms.Form
    $dlg.Text = 'Pick a place'; $dlg.ClientSize = New-Object Drawing.Size((Scale 420), (Scale 190))
    $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.BackColor = $bg; $dlg.ForeColor = $fg
    $lb = New-Object Windows.Forms.ListBox
    $lb.SetBounds((Scale 10), (Scale 10), (Scale 400), (Scale 130)); $lb.BackColor = $fieldBg; $lb.ForeColor = $fg
    foreach ($p in $results) { $lb.Items.Add("$(Format-Place $p)  [$($p.timezone)]") | Out-Null }
    $lb.SelectedIndex = 0
    $ok = New-Object Windows.Forms.Button
    $ok.SetBounds((Scale 310), (Scale 150), (Scale 100), (Scale 28)); $ok.Text = 'Use this'; $ok.DialogResult = 'OK'
    $ok.FlatStyle = 'Flat'; $ok.BackColor = $fieldBg
    $dlg.Controls.AddRange(@($lb, $ok)); $dlg.AcceptButton = $ok
    $lb.Add_DoubleClick({ $dlg.DialogResult = 'OK' })
    $res = if ($dlg.ShowDialog($form) -eq 'OK') { $results[$lb.SelectedIndex] } else { $null }
    $dlg.Dispose()
    $res
}

# Returns the chosen place or $null (also reports lookup failures to the user)
function Search-Place([string]$q) {
    if (-not $q.Trim()) { return $null }
    $form.Cursor = 'WaitCursor'
    try { $res = @(Find-Place $q.Trim()) }
    catch { [Windows.Forms.MessageBox]::Show("Lookup failed: $($_.Exception.Message)", 'Slate settings') | Out-Null; return $null }
    finally { $form.Cursor = 'Default' }
    if ($res.Count -eq 0) { [Windows.Forms.MessageBox]::Show("No place found for '$q'.", 'Slate settings') | Out-Null; return $null }
    Select-Place $res
}

$btnFind.Add_Click({
    $p = Search-Place $tbSearch.Text
    if ($p) {
        $tbName.Text = [string]$p.name
        $tbLat.Text = Format-Num ([double]$p.latitude) '0.####'
        $tbLon.Text = Format-Num ([double]$p.longitude) '0.####'
    }
})

# Units: value written to variables.inc, then the text shown in the list
$imperial = (Get-ItemProperty 'HKCU:\Control Panel\International' -ErrorAction SilentlyContinue).iMeasure -eq '1'
$autoText = 'Auto (Windows: ' + $(if ($imperial) { 'U.S.' } else { 'metric' }) + ')'
$tempUnits = [ordered]@{ auto = $autoText; C = '°C'; F = '°F' }
$windUnits = [ordered]@{ auto = $autoText; kmh = 'km/h'; mph = 'mph'; ms = 'm/s'; kn = 'knots' }
# A list of values: .Tag holds the keys, unknown current value selects the first (auto / off)
function New-ValueList([int]$x, [int]$y, [int]$w, [System.Collections.Specialized.OrderedDictionary]$items, [string]$value) {
    $c = New-Ctl ComboBox $x $y $w 24 ''
    foreach ($t in $items.Values) { $c.Items.Add($t) | Out-Null }
    $keys = @($items.Keys)
    $idx = [Array]::FindIndex($keys, [Predicate[object]]{ param($k) $k -eq $value })   # -eq: case-insensitive, like units.inc
    $c.SelectedIndex = [Math]::Max($idx, 0)
    $c.Tag = $keys
    $c
}
New-Header 'UNITS  (weather)' 104
New-Ctl Label 16 128 80 24 'Temperature' | Out-Null
$cbTemp = New-ValueList 100 128 170 $tempUnits $cur['UnitTemp']
New-Ctl Label 284 128 40 24 'Wind' | Out-Null
$cbWind = New-ValueList 324 128 160 $windUnits $cur['UnitWind']

New-Header 'CLOCK' 172
New-Ctl Label 16 196 80 24 'Time' | Out-Null
$cbClockFmt = New-ValueList 100 196 170 ([ordered]@{ '24' = '24-hour  (14:05)'; '12' = '12-hour  (2:05 PM)' }) $cur['ClockFormat']

New-Header 'CALENDAR' 240
New-Ctl Label 16 264 80 24 'Week starts' | Out-Null
$cbWeekStart = New-ValueList 100 264 170 ([ordered]@{ Sunday = 'Sunday'; Monday = 'Monday (ISO 8601)' }) $cur['CalendarWeekStart']

# ---------- Appearance: accent color, card colors and size, graph scale ----------

$script:page = $pages['Appearance']
New-Header 'ACCENT COLOR' 10
$presets = '6EB9AC', '4FC3F7', '6E9BFF', 'A98BFF', 'E879C9', 'FF7A90', 'F2564B', 'FF9F5A', 'FFC857', 'B5E36B', '5FD38D', '3CCBC0', 'C3CAD6', 'F2F5FA'
New-Ctl Label 16 72 80 24 'Color' | Out-Null
$tbHex = New-Ctl TextBox 100 72 120 24 ('#{0:X2}{1:X2}{2:X2}' -f $accRgb[0], $accRgb[1], $accRgb[2])
$preview = New-Ctl Panel 232 72 28 24 ''
$preview.BorderStyle = 'FixedSingle'
$hint = New-Ctl Label 270 72 214 24 '#RRGGBB or R,G,B'
$hint.ForeColor = $dim
function Update-Preview {
    $c = ConvertTo-Rgb $tbHex.Text
    if ($c) { $preview.BackColor = [Drawing.Color]::FromArgb($c[0], $c[1], $c[2]) }
}
$tbHex.Add_TextChanged({ Update-Preview })
Update-Preview
for ($k = 0; $k -lt $presets.Count; $k++) {
    $b = New-Ctl Button (16 + $k * 34) 34 28 28 ''
    $b.BackColor = [Drawing.ColorTranslator]::FromHtml('#' + $presets[$k])
    $b.FlatAppearance.BorderColor = $dim
    $b.Tag = '#' + $presets[$k]
    $b.Add_Click({ $tbHex.Text = $this.Tag })
}

New-Header 'CARD COLORS AND SIZE  (↺ = follow the accent color)' 116
$accentVars = [ordered]@{ CPU = 'AccentCPU'; GPU = 'AccentGPU'; RAM = 'AccentRAM'; Disk = 'AccentDisk'; Network = 'AccentNet' }
$accentButtons = [ordered]@{}
$cardModeVars = [ordered]@{ CPU = 'CardModeCPU'; GPU = 'CardModeGPU'; RAM = 'CardModeRAM'; Disk = 'CardModeDisk'; Network = 'CardModeNet' }
$cardModeChecks = [ordered]@{}
function Resolve-Accent([string]$v) {
    $rgb = ConvertTo-Rgb $v
    if (-not $rgb) { $rgb = $accRgb }
    $rgb
}
for ($i = 0; $i -lt $accentVars.Count; $i++) {
    $name = @($accentVars.Keys)[$i]; $key = $accentVars[$name]
    $y = 144 + $i * 28   # one row per card: name, color, reset, size
    New-Ctl Label 16 $y 80 24 $name | Out-Null
    $b = New-Ctl Button 100 $y 30 24 ''
    $b.FlatAppearance.BorderColor = $dim; $b.Tag = $key
    $rgb = Resolve-Accent $cur[$key]
    $b.BackColor = [Drawing.Color]::FromArgb($rgb[0], $rgb[1], $rgb[2])
    $tip.SetToolTip($b, "Choose $name chart color. Right-click to follow the global accent.")
    $b.Add_Click({
        $d = New-Object Windows.Forms.ColorDialog
        $d.FullOpen = $true; $d.Color = $this.BackColor
        if ($d.ShowDialog($form) -eq 'OK') { $this.BackColor = $d.Color; $this.Text = '•' }
        $d.Dispose()
    })
    $b.Add_MouseUp({ param($s, $e) if ($e.Button -eq 'Right') { $s.BackColor = $accColor; $s.Text = '' } })
    $reset = New-Ctl Button 136 $y 26 24 '↺'
    $reset.FlatAppearance.BorderSize = 0; $reset.BackColor = $bg; $reset.ForeColor = $accColor
    $tip.SetToolTip($reset, "Use global accent for $name")
    $reset.Tag = $b
    $reset.Add_Click({ $this.Tag.BackColor = $accColor; $this.Tag.Text = '' })
    $accentButtons[$key] = $b
    $cb = New-Ctl CheckBox 176 $y 300 24 'Full card, with history graph'
    $tip.SetToolTip($cb, 'Show the full 128 px card with its history graph.')
    $modeKey = $cardModeVars[$name]
    $cb.Checked = ([string]$cur[$modeKey] -eq '1'); $cb.Tag = $modeKey
    $cardModeChecks[$modeKey] = $cb
}

New-Header 'GLASS & GRAPHS' 296
New-Ctl Label 16 320 80 24 'Opacity' | Out-Null
$tbOpacity = New-Ctl NumericUpDown 100 320 58 24 ''
$tbOpacity.Minimum = 10; $tbOpacity.Maximum = 100; $tbOpacity.Increment = 1
$opacityValue = 0
if (-not [int]::TryParse([string]$cur['CardOpacity'], [ref]$opacityValue)) { $opacityValue = 55 }
$tbOpacity.Value = [Math]::Max(10, [Math]::Min(100, $opacityValue))
$lblOpacity = New-Ctl Label 162 320 38 24 '55%'
$tip.SetToolTip($tbOpacity, 'Opacity of every card background. Lower values reveal more wallpaper.')
$tbOpacity.Add_ValueChanged({ $lblOpacity.Text = "$([int]$tbOpacity.Value)%" })
New-Ctl Label 214 320 50 24 'Scale' | Out-Null
$cbGraph = New-ValueList 268 320 216 ([ordered]@{ '20' = 'Zoom in when idle (20%+)'; '100' = 'Always 0-100%' }) $cur['GraphFloor']
$cbDisableBlur = New-Ctl CheckBox 16 352 468 24 'Disable blur (compatibility mode)'
$cbDisableBlur.Checked = ($cur['DisableCardBlur'] -eq '1')
$tip.SetToolTip($cbDisableBlur, 'Use this if card backgrounds look black or opaque. The opacity setting still applies.')

# ---------- Clocks: two world clocks ----------

$script:page = $pages['Clocks']
New-Header 'WORLD CLOCKS' 10
New-Ctl Label 16 34 80 24 'Show' | Out-Null
$cbClocks = New-ValueList 100 34 290 ([ordered]@{ '2' = 'Two cities side by side'; '1' = 'One city, with a globe' }) $cur['WorldClocks']
$world = @()
for ($i = 1; $i -le 2; $i++) {
    $y = 74 + ($i - 1) * 70
    New-Ctl Label 16 $y 80 24 "City $i" | Out-Null
    $row = [pscustomobject]@{
        City  = New-Ctl TextBox 100 $y 150 24 $cur["WorldCity$i"]
        Label = New-Ctl TextBox 306 $y 84 24 $cur["WorldSub$i"]
        Find  = New-Ctl Button 398 ($y - 1) 86 26 'Find zone'
        Off   = New-Ctl TextBox 100 ($y + 32) 70 24 $cur["WorldTZ$i"]
        Dst   = New-Ctl CheckBox 186 ($y + 32) 298 24 'Add daylight saving (machine rules)'
    }
    New-Ctl Label 258 $y 46 24 'Label' | Out-Null
    New-Ctl Label 16 ($y + 32) 80 24 'UTC offset' | Out-Null
    $row.Dst.Checked = ($cur["WorldDST$i"] -eq '1')
    $row.Find.Tag = $row
    $row.Find.Add_Click({
        $r = $this.Tag
        $p = Search-Place $r.City.Text
        if (-not $p) { return }
        $z = Get-ZoneInfo ([string]$p.timezone)
        if (-not $z) { [Windows.Forms.MessageBox]::Show("Unknown time zone '$($p.timezone)'.", 'Slate settings') | Out-Null; return }
        $r.City.Text = [string]$p.name
        $r.Off.Text = Format-Num $z.Offset '0.##'
        $r.Label.Text = Format-UtcLabel $z.Offset
        $r.Dst.Checked = [bool]$z.Dst
    })
    $world += $row
}
function Update-ClockRows { foreach ($c in $world[1].PSObject.Properties.Value) { $c.Enabled = $cbClocks.SelectedIndex -eq 0 } }
$cbClocks.Add_SelectedIndexChanged({ Update-ClockRows })
Update-ClockRows

# ---------- Cards: which cards are on, disk drives, layout ----------

$script:page = $pages['Cards']
$catalog = (Import-PowerShellDataFile (Join-Path $scripts 'cards.psd1')).Cards
function Get-VarList([string]$k) { @(([string]$cur[$k]) -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
$cardsOn = Get-VarList 'CardsOn'
$cardsOff = Get-VarList 'CardsOff'

New-Header 'CARDS  (a card that is off costs nothing)' 10
$lv = New-Ctl ListView 16 34 468 300 ''
$lv.View = 'Details'; $lv.CheckBoxes = $true; $lv.FullRowSelect = $true; $lv.HeaderStyle = 'Nonclickable'
$lv.BackColor = $fieldBg; $lv.ForeColor = $fg; $lv.BorderStyle = 'FixedSingle'
$lv.Columns.Add('Card', (Scale 170)) | Out-Null
$lv.Columns.Add('Group', (Scale 90)) | Out-Null
$lv.Columns.Add('Updates', (Scale 184)) | Out-Null
foreach ($d in $catalog | Where-Object { -not $_.Drive }) {
    $it = New-Object Windows.Forms.ListViewItem($(if ($d.Required) { "$($d.Name)  (required)" } else { $d.Name }))
    if ($d.Required) { $it.ForeColor = $dim }   # greyed: it cannot be turned off, the Clock card runs the updater, layout watcher and lock
    $it.SubItems.Add($(if ($d.Group -eq 'Work') { 'Work' } else { 'Desktop' })) | Out-Null
    $it.SubItems.Add($(if ($d.Required) { "$($d.Cost) (always on)" } else { $d.Cost })) | Out-Null
    $it.Tag = $d
    $it.Checked = if ($d.Required) { $true } elseif ($d.On) { $cardsOff -notcontains $d.Id } else { $cardsOn -contains $d.Id }
    $lv.Items.Add($it) | Out-Null
}
$lv.Add_ItemCheck({ param($s, $e) if ($s.Items[$e.Index].Tag.Required) { $e.NewValue = 'Checked' } })
$tip.SetToolTip($lv, 'The Clock card is required: it runs the updater, the monitor watcher and the lock button.')

New-Header 'DISKS  (one card per drive)' 346
$drives = [ordered]@{ '' = '(off)' }
foreach ($dr in [IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and $_.DriveType -in 'Fixed', 'Removable', 'Network' }) {
    $label = if ($dr.VolumeLabel) { " $($dr.VolumeLabel)" } else { '' }
    $drives[$dr.Name.TrimEnd('\')] = "$($dr.Name.TrimEnd('\'))$label  ($([Math]::Round($dr.TotalSize / 1GB)) GB)"
}
$diskLists = @()
for ($n = 1; $n -le 4; $n++) {
    $items = [ordered]@{}; foreach ($k in $drives.Keys) { $items[$k] = $drives[$k] }
    $v = [string]$cur["Disk$n"]
    if ($v -and -not $items.Contains($v)) { $items[$v] = "$v  (not connected)" }
    $x = if ($n % 2) { 16 } else { 258 }
    $y = 370 + [Math]::Floor(($n - 1) / 2) * 32
    New-Ctl Label $x $y 50 24 "Disk $n" | Out-Null
    $diskLists += New-ValueList ($x + 54) $y 172 $items $v
}

# ---------- Extras: ping, air quality, countdown, shortcuts ----------

$script:page = $pages['Extras']
New-Header 'PING  (host to measure)' 10
New-Ctl Label 16 34 80 24 'Host' | Out-Null
$tbPing = New-Ctl TextBox 100 34 200 24 $cur['PingHost']
New-Header 'AIR QUALITY' 66
New-Ctl Label 16 90 80 24 'Scale' | Out-Null
$cbAqi = New-ValueList 100 90 200 ([ordered]@{ auto = 'Auto (Windows region)'; us = 'US AQI'; eu = 'European AQI' }) $cur['AqiScale']
New-Header 'COUNTDOWN  (date as yyyy-MM-dd, empty = off)' 122
$cdRows = @()
for ($n = 1; $n -le 3; $n++) {
    $y = 146 + ($n - 1) * 28
    New-Ctl Label 16 $y 80 24 "Event $n" | Out-Null
    $d = New-Ctl TextBox 100 $y 100 24 $cur["CountdownDate$n"]
    New-Ctl Label 208 $y 40 24 'Name' | Out-Null
    $cdRows += [pscustomobject]@{ Date = $d; Name = New-Ctl TextBox 250 $y 234 24 $cur["CountdownName$n"] }
}
New-Header 'SHORTCUTS  (program, folder, file or URL)' 238
$scRows = @()
for ($n = 1; $n -le 6; $n++) {
    $y = 262 + ($n - 1) * 28
    New-Ctl Label 16 $y 80 24 "Shortcut $n" | Out-Null
    $row = [pscustomobject]@{
        Name   = New-Ctl TextBox 100 $y 110 24 $cur["ShortcutName$n"]
        Path   = New-Ctl TextBox 218 $y 232 24 $cur["ShortcutPath$n"]
        Browse = New-Ctl Button 458 $y 26 24 '...'
    }
    $row.Browse.Tag = $row
    $row.Browse.Add_Click({
        $r = $this.Tag
        $dlg = New-Object Windows.Forms.OpenFileDialog
        $dlg.Filter = 'All files (*.*)|*.*'; $dlg.DereferenceLinks = $false   # keep a .lnk as the shortcut itself
        if ($dlg.ShowDialog($form) -eq 'OK') {
            $r.Path.Text = $dlg.FileName
            if (-not $r.Name.Text.Trim()) { $r.Name.Text = [IO.Path]::GetFileNameWithoutExtension($dlg.FileName) }
        }
        $dlg.Dispose()
    })
    $scRows += $row
}

# ---------- Layout: edit mode (lock / unlock), arrange, monitors ----------

$script:page = $pages['Layout']
$stateDir = Join-Path $env:APPDATA 'Rainmeter\SlateWork'
function Get-Locked {
    try { $j = Get-Content (Join-Path $stateDir 'layout-state.json') -Raw | ConvertFrom-Json; if ($null -ne $j.locked) { return [bool]$j.locked } } catch {}
    $true
}
$script:locked = Get-Locked
$script:lockPendingUntil = [DateTime]::MinValue

New-Header 'EDIT MODE' 10
$lblLock = New-Ctl Label 16 34 468 24 ''
$btnLock = New-Ctl Button 16 64 220 32 ''
$hintLock = New-Ctl Label 16 104 468 40 ('Unlocked, every card gets an accent border: drag them anywhere. ' +
    'Locking saves the positions for this monitor setup.')
$hintLock.ForeColor = $dim; $hintLock.TextAlign = 'TopLeft'

function Update-LayoutPage([bool]$locked) {
    $script:locked = $locked
    if ($locked) {
        $lblLock.Text = 'Cards are locked.'; $btnLock.Text = 'Unlock to drag'
        $btnLock.BackColor = $fieldBg; $btnLock.ForeColor = $fg
    } else {
        $lblLock.Text = 'Cards are UNLOCKED: drag them now, then lock.'; $btnLock.Text = 'Lock and save positions'
        $btnLock.BackColor = $accColor; $btnLock.ForeColor = $bg
    }
    $saved = 0
    try { $saved = @((Get-Content (Join-Path $stateDir 'saved-layout.json') -Raw | ConvertFrom-Json).PSObject.Properties).Count } catch {}
    $mons = @([Windows.Forms.Screen]::AllScreens | Sort-Object { -not $_.Primary } | ForEach-Object {
        "$(if ($_.Primary) { 'Main' } else { 'Second' }): $($_.Bounds.Width) x $($_.Bounds.Height)"
    })
    $lblMon.Text = ($mons -join '   ·   ') + "`nSaved arrangements: $saved (each monitor setup keeps its own positions)"
}

$btnLock.Add_Click({
    Start-SlateScript 'relayout.ps1' '-Action ToggleLock'
    # relayout writes the new state after a few seconds; trust the click until then
    $script:lockPendingUntil = [DateTime]::Now.AddSeconds(10)
    Update-LayoutPage (-not $script:locked)
    $status.Text = if ($script:locked) { 'Locking: snapping and saving...' } else { 'Unlocked: drag the cards.' }
})

New-Header 'ARRANGE' 160
$btnRealign = New-Ctl Button 16 184 150 28 'Realign now'
$btnSave = New-Ctl Button 174 184 150 28 'Save positions'
$btnReset = New-Ctl Button 332 184 152 28 'Reset to default'
$btnRealign.Add_Click({ Start-SlateScript 'relayout.ps1' '-Action Realign -Force'; $status.Text = 'Realigning...' })
$btnSave.Add_Click({ Start-SlateScript 'relayout.ps1' '-Action Save'; $status.Text = 'Snapped and saved.' })
$btnReset.Add_Click({ Start-SlateScript 'relayout.ps1' '-Action Reset'; $status.Text = 'Back to the default layout.' })
$tip.SetToolTip($btnRealign, 'Put every card that is on at its saved spot (or the default one).')
$tip.SetToolTip($btnSave, 'Snap the cards to the grid and save where they are now, without locking.')
$tip.SetToolTip($btnReset, 'Forget the saved positions for this monitor setup and pack the cards again.')

New-Header 'MONITORS' 228
$lblMon = New-Ctl Label 16 252 468 44 ''
$lblMon.ForeColor = $dim; $lblMon.TextAlign = 'TopLeft'

New-Header 'SNAPPING' 304
$cbSnap = New-Ctl CheckBox 16 328 468 24 'Snap cards to the 8 px grid and to their neighbours when locking'
$cbSnap.Checked = ($cur['LayoutSnap'] -ne '0')

# Follows a lock or unlock done from a card's menu while this window is open. Runs only while the page is shown.
$lockTimer = New-Object Windows.Forms.Timer
$lockTimer.Interval = 2000
$lockTimer.Add_Tick({
    if ($pages['Layout'].Visible -and [DateTime]::Now -gt $script:lockPendingUntil) {
        $l = Get-Locked
        if ($l -ne $script:locked) { Update-LayoutPage $l }
    }
})
$lockTimer.Start()

# ---------- About ----------

$script:page = $pages['About']
$repo = "https://github.com/$($cur['SlateRepo'])"
$owner = ($cur['SlateRepo'] -split '/')[0]

# Colored link that opens in the default browser
function New-Link([int]$x, [int]$y, [int]$w, [string]$text, [string]$url, [switch]$Bold) {
    $l = New-Ctl LinkLabel $x $y $w 20 $text
    $l.LinkArea = New-Object Windows.Forms.LinkArea(0, $text.Length)
    $l.LinkColor = $accColor; $l.ActiveLinkColor = $accColor; $l.VisitedLinkColor = $accColor; $l.LinkBehavior = 'HoverUnderline'
    $l.TextAlign = 'MiddleLeft'
    if ($Bold) { $l.Font = New-Object Drawing.Font('Segoe UI Semibold', 9) }
    $l.Tag = $url
    $l.Add_Click({ Start-Process $this.Tag })
    $l
}

function New-CreditLink([int]$x, [int]$y, [int]$w, [string]$text, [string]$url) {
    $b = New-Ctl Button $x $y $w 22 $text
    $b.FlatAppearance.BorderSize = 0; $b.BackColor = $bg; $b.ForeColor = $accColor; $b.TextAlign = 'MiddleLeft'
    $b.Tag = $url
    $b.Add_Click({ Start-Process $this.Tag })
    $b
}

$mark = New-Ctl Label 16 6 300 32 '◈  SLATE'
$mark.Font = New-Object Drawing.Font('Segoe UI Semibold', 15, [Drawing.FontStyle]::Bold); $mark.ForeColor = $accColor
$ver = New-Ctl Label 364 14 120 20 "v$($cur['SlateVersion'])"; $ver.TextAlign = 'MiddleRight'; $ver.ForeColor = $dim
New-Ctl Label 16 40 468 20 'A retro-futuristic, low-footprint desktop dashboard for Rainmeter.' | Out-Null
$tag2 = New-Ctl Label 16 58 468 20 'Frosted-glass cards, live telemetry, weather and calendar.'
$tag2.ForeColor = $dim

New-Header 'AUTHOR' 86
New-Ctl Label 16 108 76 20 'Created by' | Out-Null
New-Link 92 108 170 'Marcelo Frau' "https://github.com/$owner" -Bold | Out-Null
New-Link 262 108 222 "@$owner on GitHub" "https://github.com/$owner" | Out-Null

New-Header 'PROJECT' 138
$btnRepo = New-Ctl Button 16 160 112 28 'Repository'
$btnReleases = New-Ctl Button 136 160 112 28 'Releases'
$btnIssues = New-Ctl Button 256 160 112 28 'Report an issue'
$btnLicense = New-Ctl Button 376 160 108 28 'License'
$btnRepo.Add_Click({ Start-Process $repo })
$btnReleases.Add_Click({ Start-Process "$repo/releases" })
$btnIssues.Add_Click({ Start-Process "$repo/issues" })
$btnLicense.Add_Click({ Start-Process "$repo/blob/main/LICENSE" })
$tip.SetToolTip($btnIssues, 'Bugs and ideas are welcome. Please add the Rainmeter log (About dialog > Log).')
$tip.SetToolTip($btnLicense, 'Slate is free and open source under the GNU General Public License v3.0.')

New-Header 'UPDATES' 198
$btnCheck = New-Ctl Button 16 220 152 28 'Check for updates'
$btnNotes = New-Ctl Button 176 220 152 28 'Release notes'
$btnData = New-Ctl Button 336 220 148 28 'Open data folder'
$btnCheck.Add_Click({ Start-SlateScript 'updater.ps1' '-Action Check -Force'; $status.Text = 'Checking... the clock card shows the result.' })
$btnNotes.Add_Click({ Start-SlateScript 'updater.ps1' '-Action OpenNotes' })
$btnData.Add_Click({ Start-Process explorer.exe (Join-Path $env:APPDATA 'Rainmeter\SlateWork') })

New-Header 'CREDITS' 258
$credits = @(
    'Rainmeter · Desktop customization engine',
    'QuantoFlx · Card layout, icons and weather art by Steve Hsu (CC BY-NC-SA 4.0)',
    'Open-Meteo · Weather, sun times and city lookup',
    'Nager.Date · Public holidays on the calendar',
    'Oxanium + Geist Mono · Fonts under SIL Open Font License'
)
$rowY = 280
foreach ($text in $credits) {
    $t = New-Ctl Label 16 $rowY 468 20 $text
    $t.AutoEllipsis = $true; $t.ForeColor = $dim
    $rowY += 21
}

$about = New-Ctl Label 16 384 468 48 ('Free and open source under the GNU General Public License v3.0. Settings live in @Resources\variables.inc and survive updates. ' +
    'Card positions are saved per monitor arrangement when you lock the layout. Update problems are logged in the data folder (update.log).')
$about.ForeColor = $dim; $about.TextAlign = 'TopLeft'

# ---------- Apply / close ----------

$script:page = $form
$status = New-Ctl Label 152 456 186 24 ''
$status.ForeColor = $dim
$footerLine = New-Ctl Panel 136 444 504 1 ''
$footerLine.BackColor = $lineColor
$btnApply = New-Ctl Button 344 454 92 28 'Apply'
$btnApply.BackColor = $accColor; $btnApply.ForeColor = $bg; $btnApply.FlatAppearance.BorderSize = 0
$btnApply.Font = $headerFont
$btnRevert = New-Ctl Button 442 454 92 28 'Revert'
$btnClose = New-Ctl Button 540 454 92 28 'Close'
# Ctrl+S applies, Esc closes
$form.Add_KeyDown({
    param($s, $e)
    if ($e.Control -and $e.KeyCode -eq 'S') { $btnApply.PerformClick(); $e.SuppressKeyPress = $true }
    elseif ($e.KeyCode -eq 'Escape') { $form.Close() }
})
$tip.SetToolTip($btnApply, 'Save and show the changes (Ctrl+S). The window stays open.')
$tip.SetToolTip($btnRevert, 'Throw away the changes not applied yet (back to the saved values).')
$btnClose.Add_Click({ $form.Close() })
$form.Add_FormClosing({
    param($s, $e)
    if ($script:locked) { return }
    $r = [Windows.Forms.MessageBox]::Show('The cards are still unlocked. Lock them and save their positions?', 'Slate settings', 'YesNoCancel', 'Question')
    if ($r -eq 'Cancel') { $e.Cancel = $true }
    elseif ($r -eq 'Yes') { Start-SlateScript 'relayout.ps1' '-Action ToggleLock' }
})
$form.AcceptButton = $null

function Select-Value($combo, [string]$value) {
    $combo.SelectedIndex = [Math]::Max([Array]::FindIndex([object[]]$combo.Tag, [Predicate[object]]{ param($k) $k -eq $value }), 0)
}

# Puts the saved values back into every control
function Set-Controls($v) {
    Select-Value $cbWeekStart $v['CalendarWeekStart']
    $tbSearch.Text = ''; $tbName.Text = $v['LocationName']; $tbLat.Text = $v['Latitude']; $tbLon.Text = $v['Longitude']
    Select-Value $cbTemp $v['UnitTemp']; Select-Value $cbWind $v['UnitWind']; Select-Value $cbClocks $v['WorldClocks']; Select-Value $cbClockFmt $v['ClockFormat']
    Select-Value $cbGraph $v['GraphFloor']; $cbSnap.Checked = ($v['LayoutSnap'] -ne '0')
    $cbDisableBlur.Checked = ($v['DisableCardBlur'] -eq '1')
    $opacityValue = 0
    if (-not [int]::TryParse([string]$v['CardOpacity'], [ref]$opacityValue)) { $opacityValue = 55 }
    $tbOpacity.Value = [Math]::Max(10, [Math]::Min(100, $opacityValue))
    $lblOpacity.Text = "$([int]$tbOpacity.Value)%"
    $rgb = ConvertTo-Rgb $v['AccentColor']
    if ($rgb) { $tbHex.Text = '#{0:X2}{1:X2}{2:X2}' -f $rgb[0], $rgb[1], $rgb[2] }
    foreach ($k in $accentButtons.Keys) {
        $a = Resolve-Accent $v[$k]
        $accentButtons[$k].BackColor = [Drawing.Color]::FromArgb($a[0], $a[1], $a[2])
        $accentButtons[$k].Text = if (([string]$v[$k]) -match '^#' -or -not (ConvertTo-Rgb $v[$k])) { '' } else { '•' }
    }
    foreach ($k in $cardModeChecks.Keys) { $cardModeChecks[$k].Checked = ([string]$v[$k] -eq '1') }
    for ($i = 1; $i -le 2; $i++) {
        $r = $world[$i - 1]
        $r.City.Text = $v["WorldCity$i"]; $r.Label.Text = $v["WorldSub$i"]; $r.Off.Text = $v["WorldTZ$i"]; $r.Dst.Checked = $v["WorldDST$i"] -eq '1'
    }
    $on = @(([string]$v['CardsOn']) -split ',' | ForEach-Object { $_.Trim() })
    $off = @(([string]$v['CardsOff']) -split ',' | ForEach-Object { $_.Trim() })
    foreach ($it in $lv.Items) {
        $d = $it.Tag
        $it.Checked = if ($d.Required) { $true } elseif ($d.On) { $off -notcontains $d.Id } else { $on -contains $d.Id }
    }
    for ($n = 1; $n -le 4; $n++) { Select-Value $diskLists[$n - 1] $v["Disk$n"] }
    $tbPing.Text = $v['PingHost']; Select-Value $cbAqi $v['AqiScale']
    for ($n = 1; $n -le 3; $n++) { $cdRows[$n - 1].Date.Text = $v["CountdownDate$n"]; $cdRows[$n - 1].Name.Text = $v["CountdownName$n"] }
    for ($n = 1; $n -le 6; $n++) { $scRows[$n - 1].Name.Text = $v["ShortcutName$n"]; $scRows[$n - 1].Path.Text = $v["ShortcutPath$n"] }
}
$btnRevert.Add_Click({ Set-Controls (Read-Vars); $status.Text = 'Back to the saved values.' })

$btnApply.Add_Click({
    $err = @()
    $c = ConvertTo-Rgb $tbHex.Text
    if (-not $c) { $err += 'Accent color: use #RRGGBB or R,G,B.' }
    $lat = 0.0; $lon = 0.0
    $okLat = [double]::TryParse($tbLat.Text.Replace(',', '.'), [Globalization.NumberStyles]::Float, $inv, [ref]$lat) -and [Math]::Abs($lat) -le 90
    $okLon = [double]::TryParse($tbLon.Text.Replace(',', '.'), [Globalization.NumberStyles]::Float, $inv, [ref]$lon) -and [Math]::Abs($lon) -le 180
    if (-not $okLat -or -not $okLon) { $err += 'Location: latitude (-90..90) and longitude (-180..180) must be numbers.' }
    if (-not $tbName.Text.Trim()) { $err += 'Location: name is empty.' }
    $offs = @()
    for ($i = 0; $i -lt 2; $i++) {
        $o = ConvertTo-Offset $world[$i].Off.Text
        if ($null -eq $o) { $err += "World clock $($i + 1): offset must be like 5.5, -8 or +5:30 (range -12..14)." }
        if (-not $world[$i].City.Text.Trim()) { $err += "World clock $($i + 1): city is empty." }
        $offs += $o
    }
    if (-not $tbPing.Text.Trim() -or $tbPing.Text.Trim() -match '\s') { $err += 'Ping: host is required and cannot contain spaces.' }
    for ($n = 1; $n -le 3; $n++) {
        $cd = $cdRows[$n - 1]; $dt = $cd.Date.Text.Trim(); $dn = $cd.Name.Text.Trim(); $when = [DateTime]::MinValue
        if ($dt -and -not [DateTime]::TryParseExact($dt, 'yyyy-MM-dd', $inv, 'None', [ref]$when)) { $err += "Countdown $n`: date must be yyyy-MM-dd." }
        elseif ([bool]$dt -ne [bool]$dn) { $err += "Countdown $n`: needs both a date and a name." }
    }
    if ($err.Count) { [Windows.Forms.MessageBox]::Show(($err -join "`n"), 'Slate settings') | Out-Null; return }

    $cardOpacity = [int]$tbOpacity.Value
    $cardAlpha = [int][Math]::Round($cardOpacity * 255 / 100.0)
    $new = [ordered]@{
        Latitude = Format-Num $lat '0.####'; Longitude = Format-Num $lon '0.####'; LocationName = $tbName.Text.Trim()
        AccentColor = "$($c[0]),$($c[1]),$($c[2])"; AccentFill = "$($c[0]),$($c[1]),$($c[2]),$accAlpha"
        CardOpacity = $cardOpacity; CardColor = "26,28,34,$cardAlpha"
        DisableCardBlur = [int]$cbDisableBlur.Checked
        UnitTemp = $cbTemp.Tag[$cbTemp.SelectedIndex]; UnitWind = $cbWind.Tag[$cbWind.SelectedIndex]
        WorldClocks = $cbClocks.Tag[$cbClocks.SelectedIndex]
        ClockFormat = $cbClockFmt.Tag[$cbClockFmt.SelectedIndex]
        CalendarWeekStart = $cbWeekStart.Tag[$cbWeekStart.SelectedIndex]
        GraphFloor = $cbGraph.Tag[$cbGraph.SelectedIndex]; LayoutSnap = $(if ($cbSnap.Checked) { '1' } else { '0' })
    }
    foreach ($key in $cardModeChecks.Keys) { $new[$key] = if ($cardModeChecks[$key].Checked) { '1' } else { '0' } }
    foreach ($key in $accentButtons.Keys) {
        $b = $accentButtons[$key]
        if ($b.Text -eq '•') {
            $rgb = $b.BackColor
            $new[$key] = "$($rgb.R),$($rgb.G),$($rgb.B)"
            if ($key -ne 'AccentRAM') { $new["$key`Fill"] = "$($rgb.R),$($rgb.G),$($rgb.B),$accAlpha" }
        } else {
            $new[$key] = '#AccentColor#'
            if ($key -ne 'AccentRAM') { $new["$key`Fill"] = '#AccentFill#' }
        }
    }
    for ($i = 0; $i -lt 2; $i++) {
        $n = $i + 1; $r = $world[$i]
        $label = $r.Label.Text.Trim(); if (-not $label) { $label = Format-UtcLabel $offs[$i] }
        $new["WorldCity$n"] = $r.City.Text.Trim()
        $new["WorldSub$n"] = $label
        $new["WorldTZ$n"] = Format-Num $offs[$i] '0.##'
        $new["WorldDST$n"] = if ($r.Dst.Checked) { '1' } else { '0' }
    }
    # Cards are stored as differences from the catalog defaults, so new default cards in updates still show up
    $new['CardsOn'] = (@($lv.Items | Where-Object { $_.Checked -and -not $_.Tag.On -and -not $_.Tag.Required } | ForEach-Object { $_.Tag.Id }) -join ',')
    $new['CardsOff'] = (@($lv.Items | Where-Object { -not $_.Checked -and $_.Tag.On } | ForEach-Object { $_.Tag.Id }) -join ',')
    for ($n = 1; $n -le 4; $n++) { $new["Disk$n"] = $diskLists[$n - 1].Tag[$diskLists[$n - 1].SelectedIndex] }

    $new['PingHost'] = $tbPing.Text.Trim(); $new['AqiScale'] = $cbAqi.Tag[$cbAqi.SelectedIndex]
    for ($n = 1; $n -le 3; $n++) { $new["CountdownDate$n"] = $cdRows[$n - 1].Date.Text.Trim(); $new["CountdownName$n"] = $cdRows[$n - 1].Name.Text.Trim() }
    for ($n = 1; $n -le 6; $n++) { $new["ShortcutName$n"] = $scRows[$n - 1].Name.Text.Trim(); $new["ShortcutPath$n"] = $scRows[$n - 1].Path.Text.Trim() }

    $old = Read-Vars
    $changed = @($new.Keys | Where-Object { [string]$old[$_] -ne [string]$new[$_] })
    if (-not $changed) { $status.Text = 'Nothing changed.'; return }
    Write-Vars ([hashtable]$new)
    $script:cur = Read-Vars

    # Cards turned on or off (disks included): the layout watcher activates, deactivates and repacks them
    $layoutChanged = [bool]($changed | Where-Object { $_ -match '^Cards' -or ($_ -match '^Disk\d$' -and ([bool]$old[$_]) -ne ([bool]$new[$_])) })
    if ($changed -contains 'AccentColor' -or $changed -contains 'CardColor' -or $changed -contains 'CardOpacity' -or $changed -contains 'DisableCardBlur') {
        & $rm '!RefreshApp'   # the clock card's refresh runs the layout watcher as well
    } else {
        if ($changed | Where-Object { $_ -match '^(Latitude|Longitude|LocationName|UnitTemp|UnitWind)$' }) {
            'Slate\Weather', 'Slate\WeatherDetails', 'Slate\SunMoon' | ForEach-Object { & $rm '!Refresh' $_ }
        }
        if ($changed | Where-Object { $_ -match '^World' }) { & $rm '!Refresh' 'Slate\WorldClock' }
        if ($changed -contains 'GraphFloor') { 'CPU', 'GPU', 'Disk', 'Disk2', 'Disk3', 'Disk4' | ForEach-Object { & $rm '!Refresh' "Slate\$_" } }
        if ($changed -contains 'CalendarWeekStart') { & $rm '!Refresh' 'Slate\Calendar' }
        if ($changed -contains 'ClockFormat') { 'Slate\Clock', 'Slate\DesktopClock', 'Slate\WorldClock' | ForEach-Object { & $rm '!Refresh' $_ } }
        $modeRefresh = @()
        if ($changed -contains 'CardModeCPU') { $modeRefresh += 'Slate\CPU' }
        if ($changed -contains 'CardModeGPU') { $modeRefresh += 'Slate\GPU' }
        if ($changed -contains 'CardModeRAM') { $modeRefresh += 'Slate\RAM' }
        if ($changed -contains 'CardModeDisk') { $modeRefresh += 'Slate\Disk', 'Slate\Disk2', 'Slate\Disk3', 'Slate\Disk4' }
        if ($changed -contains 'CardModeNet') { $modeRefresh += 'Slate\Network' }
        $modeRefresh | Sort-Object -Unique | ForEach-Object { & $rm '!Refresh' $_ }
        $accentRefresh = @()
        if ($changed | Where-Object { $_ -match '^AccentCPU' }) { $accentRefresh += 'Slate\CPU' }
        if ($changed | Where-Object { $_ -match '^AccentGPU' }) { $accentRefresh += 'Slate\GPU' }
        if ($changed | Where-Object { $_ -match '^AccentRAM' }) { $accentRefresh += 'Slate\RAM' }
        if ($changed | Where-Object { $_ -match '^AccentDisk' }) { $accentRefresh += 'Slate\Disk', 'Slate\Disk2', 'Slate\Disk3', 'Slate\Disk4' }
        if ($changed | Where-Object { $_ -match '^AccentNet' }) { $accentRefresh += 'Slate\Network' }
        $accentRefresh | Sort-Object -Unique | ForEach-Object { & $rm '!Refresh' $_ }
        foreach ($k in $changed | Where-Object { $_ -match '^Disk(\d)$' -and $old[$_] -and $new[$_] }) {
            & $rm '!Refresh' $(if ($k -eq 'Disk1') { 'Slate\Disk' } else { "Slate\$k" })
        }
        foreach ($m in @{ PingHost = 'Ping'; AqiScale = 'AirQuality'; Countdown = 'Countdown'; Shortcut = 'Launcher' }.GetEnumerator()) {
            if ($changed | Where-Object { $_ -like "$($m.Key)*" }) { & $rm '!Refresh' "Slate\$($m.Value)" }
        }
        if ($modeRefresh.Count) { Start-SlateScript 'relayout.ps1' '-Action Realign -Force' }
        elseif ($layoutChanged) { Start-SlateScript 'relayout.ps1' '-Action Watch' }
    }
    $status.Text = "Applied ($($changed.Count) changed)."
})

Show-Page 'General'
$form.ResumeLayout()
# Windows creates a page's control handles the first time it is shown, which made the first visit of each page
# lag (70-220 ms). Create them right after the window is up instead, while the user reads the first page.
function Initialize-Handles($c) { $null = $c.Handle; foreach ($x in $c.Controls) { Initialize-Handles $x } }
$form.Add_Shown({ $form.BeginInvoke([Action]{ foreach ($p in $pages.Values) { Initialize-Handles $p } }) | Out-Null })
[void]$form.ShowDialog()
