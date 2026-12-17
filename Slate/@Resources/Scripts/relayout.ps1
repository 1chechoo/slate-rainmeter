# Slate dynamic layout manager - Realign, Save, Reset, ToggleLock, Watch
param(
    [ValidateSet('Realign', 'Save', 'Reset', 'ToggleLock', 'Watch')]
    [string]$Action = 'Realign',
    [switch]$Force
)

$ErrorActionPreference = 'SilentlyContinue'
$rm = (Get-Process Rainmeter -ErrorAction SilentlyContinue | Select-Object -First 1).Path
if (-not $rm) { $rm = Join-Path $env:ProgramFiles 'Rainmeter\Rainmeter.exe' }
$rmIni = Join-Path $env:APPDATA 'Rainmeter\Rainmeter.ini'
$stateDir = Join-Path $env:APPDATA 'Rainmeter\SlateWork'
New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
$savedFile = Join-Path $stateDir 'saved-layout.json'
$stateFile = Join-Path $stateDir 'layout-state.json'

function Get-SlateMonitors {
    if (-not ('SlateMonitorHelper' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public class SlateMonitorInfo {
    public string DeviceName;
    public bool Primary;
    public int DpiX;
    public double Scale;
    public int X;
    public int Y;
    public int Width;
    public int Height;
    public int WorkX;
    public int WorkY;
    public int WorkWidth;
    public int WorkHeight;
    public int WorkRight;
}

public class SlateMonitorHelper {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    public struct MONITORINFOEX {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string szDevice;
    }

    public delegate bool MonitorEnumProc(IntPtr hMonitor, IntPtr hdcMonitor, ref RECT lprcMonitor, IntPtr dwData);

    [DllImport("user32.dll")]
    public static extern bool SetProcessDpiAwarenessContext(IntPtr value);

    [DllImport("user32.dll")]
    public static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr lprcClip, MonitorEnumProc lpfnEnum, IntPtr dwData);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    public static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFOEX lpmi);

    [DllImport("Shcore.dll")]
    public static extern int GetDpiForMonitor(IntPtr hmonitor, int dpiType, out uint dpiX, out uint dpiY);

    public static List<SlateMonitorInfo> GetMonitors() {
        try { SetProcessDpiAwarenessContext(new IntPtr(-4)); } catch {}
        var list = new List<SlateMonitorInfo>();
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, delegate(IntPtr hMon, IntPtr hdc, ref RECT r, IntPtr d) {
            MONITORINFOEX mi = new MONITORINFOEX();
            mi.cbSize = Marshal.SizeOf(typeof(MONITORINFOEX));
            uint dx = 96, dy = 96;
            try { GetDpiForMonitor(hMon, 0, out dx, out dy); } catch {}
            if (GetMonitorInfo(hMon, ref mi)) {
                var info = new SlateMonitorInfo();
                info.DeviceName = mi.szDevice;
                info.Primary = (mi.dwFlags & 1) != 0;
                info.DpiX = (int)dx;
                info.Scale = (double)dx / 96.0;
                info.X = mi.rcMonitor.Left;
                info.Y = mi.rcMonitor.Top;
                info.Width = mi.rcMonitor.Right - mi.rcMonitor.Left;
                info.Height = mi.rcMonitor.Bottom - mi.rcMonitor.Top;
                info.WorkX = mi.rcWork.Left;
                info.WorkY = mi.rcWork.Top;
                info.WorkWidth = mi.rcWork.Right - mi.rcWork.Left;
                info.WorkHeight = mi.rcWork.Bottom - mi.rcWork.Top;
                info.WorkRight = mi.rcWork.Right;
                list.Add(info);
            }
            return true;
        }, IntPtr.Zero);
        return list;
    }
}
'@
    }
    return [SlateMonitorHelper]::GetMonitors()
}

# Work area of a monitor in Rainmeter units: offset from the monitor's own origin is divided by its DPI scale.
# shortcut: verified only for 150% primary + 100% secondary; a non-primary monitor with scale != 1 is untested.
function Get-LogicalWork($m) {
    $s = $m.Scale
    $x = $m.X + ($m.WorkX - $m.X) / $s
    $y = $m.Y + ($m.WorkY - $m.Y) / $s
    $w = $m.WorkWidth / $s
    $h = $m.WorkHeight / $s
    [pscustomobject]@{
        X = [int][Math]::Round($x); Y = [int][Math]::Round($y)
        Width = [int][Math]::Round($w); Height = [int][Math]::Round($h)
        Right = [int][Math]::Round($x + $w)
    }
}

# ---------- Cards: catalog (cards.psd1) + what the user turned on (variables.inc) ----------
$varsInc = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\variables.inc'))
$vars = @{}
if (Test-Path $varsInc) {
    $vb = [IO.File]::ReadAllBytes($varsInc)
    $venc = if ($vb.Length -ge 2 -and $vb[0] -eq 0xFF -and $vb[1] -eq 0xFE) { [Text.Encoding]::Unicode } else { [Text.UTF8Encoding]::new($false) }
    foreach ($m in [regex]::Matches($venc.GetString($vb), '(?m)^([A-Za-z0-9_]+)=([^\r\n]*)')) { $vars[$m.Groups[1].Value] = $m.Groups[2].Value.Trim() }
}
function Get-VarList([string]$k) { @(([string]$vars[$k]) -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
$catalog = (Import-PowerShellDataFile (Join-Path $PSScriptRoot 'cards.psd1')).Cards
function Get-Cards {
    $cardsOn = Get-VarList 'CardsOn'
    $cardsOff = Get-VarList 'CardsOff'
    @(foreach ($d in $catalog) {
        $on = if ($d.Required) { $true }
              elseif ($d.Drive) { [bool]$vars[$d.Drive] }
              elseif ($d.On) { $cardsOff -notcontains $d.Id }
              else { $cardsOn -contains $d.Id }
        $height = if ($d.Mode) { if ([string]$vars[$d.Mode] -eq '1') { $d.HFull } else { $d.HSlim } } else { $d.H }
        [pscustomobject]@{ id = $d.Id; c = "Slate\$($d.Id)"; i = $d.Ini; col = $d.Col; group = $d.Group; w = $d.W; h = $height; on = $on
                           mode = if ($d.Mode) { $vars[$d.Mode] } else { '' }; default = [bool]$d.On; fixed = [bool]($d.Required -or $d.Drive) }
    })
}
$allCards = Get-Cards
# Which cards are on: Watch realigns when this changes (settings window, update)
$cardsKey = (@($allCards | Where-Object on | ForEach-Object { "$($_.c):$($_.mode)" }) -join ',')

$screens = Get-SlateMonitors
$primary = $screens | Where-Object { $_.Primary } | Select-Object -First 1
if (-not $primary) { $primary = $screens[0] }
$secondary = $screens | Where-Object { -not $_.Primary } | Select-Object -First 1

$sigParts = foreach ($s in ($screens | Sort-Object X, Y)) {
    "$($s.X),$($s.Y),$($s.Width)x$($s.Height),$($s.WorkX),$($s.WorkY),$($s.WorkWidth)x$($s.WorkHeight),$($s.Primary)"
}
$legacyKey = "M$($screens.Count)_" + ($sigParts -join '|')   # layouts saved by v3.2.0 and older
# Monitor setup only: a taskbar resize or auto-hide must not look like a new arrangement and lose the saved positions
$topologyKey = "M$($screens.Count)_" + ((@($screens | Sort-Object X, Y | ForEach-Object { "$($_.X),$($_.Y),$($_.Width)x$($_.Height),$($_.Primary)" })) -join '|')

# Default: locked = $true (protected from accidental drag; UNLOCKED is highlighted when active)
$state = @{ locked = $true; lastTopology = ''; lastCards = '' }
if (Test-Path $stateFile) {
    try {
        $loaded = Get-Content $stateFile -Raw | ConvertFrom-Json
        if ($null -ne $loaded.locked) { $state.locked = [bool]$loaded.locked }
        if ($null -ne $loaded.lastTopology) { $state.lastTopology = [string]$loaded.lastTopology }
        if ($null -ne $loaded.lastCards) { $state.lastCards = [string]$loaded.lastCards } else { $migrateCards = $true }
    } catch {}
}

function Save-State {
    $state | ConvertTo-Json | Set-Content -Path $stateFile -Encoding UTF8
}

function Read-IniPositions {
    $posMap = @{}
    if (Test-Path $rmIni) {
        $lines = [System.IO.File]::ReadAllLines($rmIni)
        $curSec = ''
        foreach ($l in $lines) {
            if ($l -match '^\[(.+)\]') {
                $curSec = $Matches[1]
            } elseif ($curSec -match '^Slate\\') {
                if (-not $posMap.ContainsKey($curSec)) { $posMap[$curSec] = @{} }
                if ($l -match '^WindowX=(.+)$') { $posMap[$curSec]['x'] = [int]$Matches[1] }
                if ($l -match '^WindowY=(.+)$') { $posMap[$curSec]['y'] = [int]$Matches[1] }
                if ($l -match '^Active=(.+)$')  { $posMap[$curSec]['active'] = [int]$Matches[1] }
            }
        }
    }
    return $posMap
}

# Magnetic grid & neighbor spacing snap (enforces 8px gap between 256px columns and vertical neighbors)
function Invoke-MagneticSnap {
    $posMap = Read-IniPositions
    $gap = 8
    $thresh = 22

    # 1. Build X and Y magnetic anchor lines from active cards (with 8px spacing)
    $activeList = @()
    foreach ($card in $allCards) {
        if ($card.col -eq 'left') { continue }
        $p = $posMap[$card.c]
        if ($p -and $p.active -eq 1 -and $null -ne $p.x -and $null -ne $p.y) {
            $activeList += @{
                c = $card.c
                x = [int]$p.x
                y = [int]$p.y
                w = [int]$card.w
                h = [int]$card.h
            }
        }
    }

    # Snap X first: align either to same column X or adjacent column X (+/- 264px = 256w + 8gap)
    foreach ($item in $activeList) {
        $bestX = $item.x
        $bestDist = $thresh + 1
        foreach ($other in $activeList) {
            if ($other.c -eq $item.c) { continue }
            $candidates = @(
                $other.x,
                ($other.x + $other.w + $gap),
                ($other.x - $item.w - $gap)
            )
            foreach ($cx in $candidates) {
                $d = [Math]::Abs($item.x - $cx)
                if ($d -gt 0 -and $d -lt $bestDist) {
                    $bestDist = $d
                    $bestX = $cx
                }
            }
        }
        # Also snap to the 8px grid if not snapped to a neighbor
        if ($bestDist -gt $thresh) {
            $gridX = [int]([Math]::Round($item.x / 8.0) * 8)
            if ([Math]::Abs($item.x - $gridX) -le 6) { $bestX = $gridX }
        }
        $item.x = $bestX
    }

    # Snap Y: within the same column (or nearby X), enforce exact 8px vertical gap or top alignment
    $byY = $activeList | Sort-Object y
    foreach ($item in $byY) {
        $bestY = $item.y
        $bestDist = $thresh + 1
        foreach ($other in $byY) {
            if ($other.c -eq $item.c) { continue }
            # Same column check
            if ([Math]::Abs($item.x - $other.x) -le 16) {
                $candidates = @(
                    ($other.y + $other.h + $gap),
                    ($other.y - $item.h - $gap)
                )
                foreach ($cy in $candidates) {
                    $d = [Math]::Abs($item.y - $cy)
                    if ($d -lt $bestDist) {
                        $bestDist = $d
                        $bestY = $cy
                    }
                }
            } else {
                # Neighbor column top/bottom alignment
                $candidates = @(
                    $other.y,
                    ($other.y + $other.h - $item.h)
                )
                foreach ($cy in $candidates) {
                    $d = [Math]::Abs($item.y - $cy)
                    if ($d -lt $bestDist) {
                        $bestDist = $d
                        $bestY = $cy
                    }
                }
            }
        }
        if ($bestDist -gt $thresh) {
            $gridY = [int]([Math]::Round($item.y / 8.0) * 8)
            if ([Math]::Abs($item.y - $gridY) -le 6) { $bestY = $gridY }
        }
        $item.y = $bestY
    }

    # Apply any snapped coordinates back to Rainmeter and update posMap
    foreach ($item in $activeList) {
        $orig = $posMap[$item.c]
        if ($orig.x -ne $item.x -or $orig.y -ne $item.y) {
            & $rm '!Move' $item.x $item.y $item.c
            $posMap[$item.c]['x'] = $item.x
            $posMap[$item.c]['y'] = $item.y
        }
    }
    return $posMap
}

function Update-ClockBadge([string]$statusText) {
    # Locked = subtle/faint; Unlocked = highlighted in Cyber-Sage Accent + open shackle!
    $lockColor   = if ($state.locked) { '155,164,178,105' } else { '#AccentColor#,255' }
    $shackleRightY = if ($state.locked) { '5' } else { '2' }
    $lockTip     = if ($state.locked) { 'Cards LOCKED (click to unlock & drag)' } else { 'EDIT MODE: drag the cards, then click to lock (saves the positions; snaps to 8px gaps unless snapping is off in settings)' }
    & $rm '!SetVariable' 'LockColor' $lockColor 'Slate\Clock'
    & $rm '!SetVariable' 'LockShackleY' $shackleRightY 'Slate\Clock'
    & $rm '!SetVariable' 'LockTip' $lockTip 'Slate\Clock'
    if ($statusText) {
        & $rm '!SetOption' 'MeterTZ' 'Text' $statusText 'Slate\Clock'
        & $rm '!UpdateMeter' '*' 'Slate\Clock'
        & $rm '!Redraw' 'Slate\Clock'
        Start-Sleep -Milliseconds 1200
        & $rm '!SetOption' 'MeterTZ' 'Text' '%1' 'Slate\Clock'
    }
    & $rm '!UpdateMeter' '*' 'Slate\Clock'
    & $rm '!Redraw' 'Slate\Clock'
}

# One-time migration, first run after the card catalog shipped (v3.1.0 and older activated every card on each
# realign): keep the cards the user has on right now instead of falling back to the defaults.
if ($migrateCards) {
    $act = Read-IniPositions
    $vars['CardsOn'] = (@($allCards | Where-Object { -not $_.fixed -and -not $_.default -and $act[$_.c].active -eq 1 } | ForEach-Object id) -join ',')
    $vars['CardsOff'] = (@($allCards | Where-Object { -not $_.fixed -and $_.default -and $act[$_.c] -and $act[$_.c].active -ne 1 } | ForEach-Object id) -join ',')
    $vt = $venc.GetString($vb).TrimStart([char]0xFEFF)
    foreach ($k in 'CardsOn', 'CardsOff') {
        $line = "$k=$($vars[$k])"
        $vt = if ($vt -match "(?m)^$k=") { [regex]::Replace($vt, "(?m)^$k=[^\r\n]*", [Text.RegularExpressions.MatchEvaluator]{ param($m) $line }) } else { $vt.TrimEnd() + "`r`n$line`r`n" }
    }
    [IO.File]::WriteAllText($varsInc, $vt, $venc)
    $allCards = Get-Cards
    $cardsKey = (@($allCards | Where-Object on | ForEach-Object { "$($_.c):$($_.mode)" }) -join ',')
    $state.lastCards = $cardsKey   # nothing to realign: the cards stay where they are
    Save-State
}
# Snap to the 8px grid / neighbours, then remember the positions for this monitor arrangement
function Save-Layout {
    # LayoutSnap=0 (settings > Layout): keep the cards exactly where they were dropped
    $posMap = if ($vars['LayoutSnap'] -eq '0') { Read-IniPositions } else { Invoke-MagneticSnap }
    $saved = @{}
    if (Test-Path $savedFile) {
        try {
            $raw = Get-Content $savedFile -Raw | ConvertFrom-Json
            foreach ($p in $raw.PSObject.Properties) { $saved[$p.Name] = $p.Value }
        } catch {}
    }
    $saved[$topologyKey] = $posMap
    $saved | ConvertTo-Json -Depth 4 | Set-Content -Path $savedFile -Encoding UTF8
}

# Edit mode: accent border on every active card, so it is obvious they can be dragged. Locking refreshes
# the cards, which drops the override. Frameless skins (desktop clock, visualizer) have no MeterCard.
function Set-EditHighlight([bool]$on) {
    $posMap = Read-IniPositions
    $accent = if ($vars['AccentColor']) { $vars['AccentColor'] } else { '110,185,172' }
    $fill = if ($vars['CardColor']) { $vars['CardColor'] } else { '26,28,34,210' }
    # Clock last: this script may run from the Clock's RunCommand, which kills it when the Clock refreshes
    foreach ($card in @($allCards | Where-Object c -ne 'Slate\Clock') + @($allCards | Where-Object c -eq 'Slate\Clock')) {
        if ($card.col -eq 'left' -or -not $posMap[$card.c] -or $posMap[$card.c].active -ne 1) { continue }
        if ($on) {
            & $rm '!SetOption' 'MeterCard' 'Shape' "Rectangle 1,1,254,$($card.h - 2),6,6 | StrokeWidth 1.5 | Stroke Color $accent,230 | Fill Color $fill" $card.c
            & $rm '!UpdateMeter' 'MeterCard' $card.c
            & $rm '!Redraw' $card.c
        } else {
            & $rm '!Refresh' $card.c
        }
    }
}

if ($Action -eq 'ToggleLock') {
    $state.locked = -not $state.locked
    $val = if ($state.locked) { '0' } else { '1' }
    # Locking ends the edit: snap and save in one go, no separate "Save positions" step needed
    if ($state.locked) { Save-Layout }
    foreach ($card in $allCards) {
        if (-not $card.on) { continue }
        & $rm '!Draggable' $val $card.c
        & $rm '!SnapEdges' '1' $card.c
    }
    Save-State
    # Badge first: locking ends with the Clock refresh, which stops this script (see Set-EditHighlight)
    $msg = if ($state.locked) { 'LOCKED + SAVED' } else { 'EDIT MODE: DRAG CARDS' }
    Update-ClockBadge $msg
    Set-EditHighlight (-not $state.locked)
    exit 0
}

if ($Action -eq 'Save') {
    Save-Layout
    Update-ClockBadge 'SNAPPED & SAVED'
    exit 0
}
if ($Action -eq 'Reset') {
    if (Test-Path $savedFile) {
        try {
            $saved = @{}
            $raw = Get-Content $savedFile -Raw | ConvertFrom-Json
            foreach ($p in $raw.PSObject.Properties) {
                if ($p.Name -ne $topologyKey -and $p.Name -ne $legacyKey) { $saved[$p.Name] = $p.Value }
            }
            $saved | ConvertTo-Json -Depth 4 | Set-Content -Path $savedFile -Encoding UTF8
        } catch {}
    }
    $Action = 'Realign'
    $Force = $true
}

if ($Action -eq 'Watch') {
    Update-ClockBadge ''
    if (-not $Force -and $state.lastTopology -eq $topologyKey -and $state.lastCards -eq $cardsKey) {
        exit 0
    }
    $Action = 'Realign'
}

if ($Action -eq 'Realign') {
    $state.lastTopology = $topologyKey
    $state.lastCards = $cardsKey
    Save-State

    $customPositions = $null
    if (Test-Path $savedFile) {
        try {
            $raw = Get-Content $savedFile -Raw | ConvertFrom-Json
            $prop = $raw.PSObject.Properties[$topologyKey]
            if (-not $prop) { $prop = $raw.PSObject.Properties[$legacyKey] }
            if ($prop) { $customPositions = $prop.Value }
        } catch {}
    }

    # Rainmeter positions/sizes are in each monitor's scaled (logical) units, not physical pixels
    # (4K @150%: ini X=2304 -> physical 3456, 256px card -> 384px). Lay everything out in logical units.
    # Only cards that are on take a slot, so turning one off closes its gap instead of leaving a hole.
    $on = @($allCards | Where-Object on)
    $pos = @{}
    function Get-StackH($cards) { $h = -8; foreach ($c in $cards) { $h += $c.h + 8 }; [Math]::Max(0, $h) }
    function Add-Stack($cards, [int]$x, [int]$y, [int]$gap = 8) { foreach ($c in $cards) { $pos[$c.c] = @($x, $y); $y += $c.h + $gap } }
    # Columns that grow leftwards from $x, starting a new one when the next card would pass $bottom
    function Add-Columns($cards, [int]$x, [int]$top, [int]$bottom) {
        $y = $top
        foreach ($c in $cards) {
            if ($y -gt $top -and $y + $c.h -gt $bottom) { $x -= 264; $y = $top }
            $pos[$c.c] = @($x, $y); $y += $c.h + 8
        }
    }

    $pw = Get-LogicalWork $primary
    $homeOn = @($on | Where-Object { $_.group -eq 'Home' })
    $col1 = @($homeOn | Where-Object { $_.col -eq 1 })
    $col2 = @($homeOn | Where-Object { $_.col -eq 2 })
    $extra = @($homeOn | Where-Object { $_.col -eq 'extra' })
    $work = @($on | Where-Object { $_.group -eq 'Work' })
    # Without a second monitor, Work cards join the extra columns of the primary one
    if ($null -eq $secondary) { $extra += $work }

    $homeStackH = [Math]::Max((Get-StackH $col1), (Get-StackH $col2))
    $rightMargin = [Math]::Max(48, [int][Math]::Round($pw.Width * 0.0375))
    $col2X = $pw.Right - 256 - $rightMargin
    $col1X = $col2X - 8 - 256
    $topY  = $pw.Y + [Math]::Max(24, [int][Math]::Floor(($pw.Height - $homeStackH) / 2))
    Add-Stack $col1 $col1X $topY
    Add-Stack $col2 $col2X $topY
    # shortcut: extra columns can run into the desktop clock on narrow screens; drag them, locking saves the spot
    Add-Columns $extra ($col1X - 264) $topY ($pw.Y + $pw.Height - 24)

    $leftX = $pw.X + [Math]::Max(48, [int][Math]::Round($pw.Width * 0.085))
    $leftY = $pw.Y + [Math]::Max(60, [int][Math]::Round($pw.Height * 0.52))
    Add-Stack @($homeOn | Where-Object { $_.col -eq 'left' }) $leftX $leftY 10

    if ($null -ne $secondary) {
        $sw = Get-LogicalWork $secondary
        $wCols = 1..3 | ForEach-Object { $n = $_; ,@($work | Where-Object { $_.col -eq $n }) }
        $workStackH = ($wCols | ForEach-Object { Get-StackH $_ } | Measure-Object -Maximum).Maximum
        $secMargin = [Math]::Max(32, [int][Math]::Round($sw.Width * 0.05))
        $wCol3X = $sw.Right - 256 - $secMargin
        $wTopY  = $sw.Y + [Math]::Max(16, [int][Math]::Floor(($sw.Height - $workStackH) / 2))
        Add-Stack $wCols[0] ($wCol3X - 528) $wTopY
        Add-Stack $wCols[1] ($wCol3X - 264) $wTopY
        Add-Stack $wCols[2] $wCol3X $wTopY
    }

    $dragVal = if ($state.locked) { '0' } else { '1' }
    $posMap = Read-IniPositions
    foreach ($card in $allCards) {
        if (-not $card.on) {
            if ($posMap[$card.c] -and $posMap[$card.c].active -eq 1) { & $rm '!DeactivateConfig' $card.c }
            continue
        }
        $tx, $ty = $pos[$card.c]
        if ($customPositions -and $customPositions.PSObject.Properties[$card.c]) {
            $cp = $customPositions.PSObject.Properties[$card.c].Value
            if ($null -ne $cp.x -and $null -ne $cp.y) {
                $tx = [int]$cp.x
                $ty = [int]$cp.y
            }
        }
        & $rm '!ActivateConfig' $card.c $card.i
        & $rm '!SnapEdges' '0' $card.c
        & $rm '!Move' $tx $ty $card.c
        & $rm '!Draggable' $dragVal $card.c
        & $rm '!SnapEdges' '1' $card.c
    }
    Update-ClockBadge 'LAYOUT REALIGNED'
}
