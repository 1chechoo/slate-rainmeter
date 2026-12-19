; ================================================================
; Slate - configuracao do usuario
; Edite a vontade; depois: botao direito no skin > Refresh skin
; (ou rode deploy.ps1 de novo). Ou use: botao direito no relogio grande > Slate settings
; ================================================================

[Variables]
SlateVersion=3.4.4
SlateRepo=marcelofrau/slate-rainmeter
; --- Clima (Open-Meteo - gratis, sem API key) ---
Latitude=41.6488
Longitude=-0.8891
LocationName=Zaragoza
; Units: auto = Windows region (Settings > Time & language > Region > Measurement system)
; UnitTemp: auto, C or F | UnitWind: auto, kmh, mph, ms or kn
UnitTemp=auto
UnitWind=auto

; --- World Clock (TZ = UTC offset in hours, DST = 1 to add local daylight saving) ---
; WorldClocks: 1 = one city with a globe, 2 = two cities side by side
WorldClocks=2
WorldCity1=India
WorldSub1=IST
WorldTZ1=5.5
WorldDST1=0
WorldCity2=Portland
WorldTZ2=-8
WorldSub2=PT
WorldDST2=1

; --- Relogio ---
; ClockFormat: 24 (14:05) ou 12 (2:05 PM) - janela de configuracoes > General
ClockFormat=24
; CalendarWeekStart: Sunday or Monday (ISO 8601)
CalendarWeekStart=Sunday
TimeFormat24=%H:%M
TimeFormat12=%#I:%M
; ClockFontSize: size of the digits on the Clock card (default 46). Survives updates, unlike editing Clock.ini.
ClockFontSize=46

; --- Cores (R,G,B,A - paleta Retro-Futurista / Cyber-Sage) ---
AccentColor=110,185,172
AccentFill=110,185,172,42
; Per-card chart accents (settings window > Appearance). Defaults follow the global accent.
AccentCPU=#AccentColor#
AccentCPUFill=#AccentFill#
AccentGPU=#AccentColor#
AccentGPUFill=#AccentFill#
AccentRAM=#AccentColor#
AccentDisk=#AccentColor#
AccentDiskFill=#AccentFill#
AccentNet=#AccentColor#
AccentNetFill=#AccentFill#
CardOpacity=55
DisableCardBlur=0
CardColor=26,28,34,140
CardStroke=255,255,255,9
CardBevel=255,255,255,20
GraphBorder=255,255,255,36
TextPrimary=242,245,250,255
TextSecondary=195,202,214,235
TextFaint=155,164,178,200
BarTrack=255,255,255,54

; --- Fontes estaticas nativas (C:\Windows\Fonts - retro-futurista) ---
; Oxanium: geometrica quadrada sci-fi; Geist Mono: valores/metricas
FontMain=Oxanium
FontMedium=Oxanium Medium
FontBold=Oxanium SemiBold
FontClock=Oxanium Medium
FontMono=Geist Mono Medium

; --- Cards (settings window > Cards). Ids are folder names under Slate (see Scripts\cards.psd1) ---
; Card modes: 0=slim, 1=full. Defaults preserve each card's existing size.
CardModeCPU=1
CardModeGPU=1
CardModeRAM=0
CardModeDisk=1
CardModeNet=1
; CardsOn: extra cards turned on (e.g. Work\Notes,Work\Battery). CardsOff: default cards turned off (e.g. Media)
CardsOn=
CardsOff=
; Disk cards: one drive each (C:, D:...). Empty = card off
Disk1=C:
Disk2=
Disk3=
Disk4=

; --- Extra cards (off by default; settings window > Extras) ---
PingHost=1.1.1.1
; AqiScale: auto (U.S. region = US AQI, else European AQI), us or eu
AqiScale=auto
; Countdown: date as yyyy-MM-dd, empty = slot unused
CountdownDate1=
CountdownName1=
CountdownDate2=
CountdownName2=
CountdownDate3=
CountdownName3=
; Launcher: program, folder, file or URL; empty = slot hidden
ShortcutName1=Explorer
ShortcutPath1=explorer.exe
ShortcutName2=Terminal
ShortcutPath2=wt.exe
ShortcutName3=Settings
ShortcutPath3=ms-settings:
ShortcutName4=
ShortcutPath4=
ShortcutName5=
ShortcutPath5=
ShortcutName6=
ShortcutPath6=

; --- Hardware ---
; GPUTotalMB: fallback VRAM size when Windows does not report it. 0 = unknown.
GPUTotalMB=0
; GPUAdapter: force a card by part of its name (e.g. 9070 or AMD). Empty = automatic.
GPUAdapter=

; --- Graphs (CPU, GPU, disks): lowest top of the graph in %. 20 = zoom in when idle, 100 = always 0-100% ---
GraphFloor=20

; --- Layout: 1 = locking snaps cards to the 8 px grid / neighbours, 0 = keep them where dropped ---
LayoutSnap=1

; --- Visualizer (VU Meter Bar) ---
; VizBands: numero de colunas (ex: 16, 24, 32, 48). Se mudar, rode deploy.ps1
VizBands=32
VizBarW=8
VizBarGap=3
VizHeight=72
VizPeakHold=1
VizSensitivity=42
