# Changelog

All notable changes. Versions follow [Semantic Versioning](https://semver.org/).

## 3.4.4

### Fixed
- If FrostedGlass makes cards look black or opaque, enable **Disable blur (compatibility mode)** in Settings > Appearance. Cards keep their configured opacity, and the choice survives deploys and updates.

## 3.4.3

### Added
- Card background opacity is configurable from Settings > Appearance (default 55%). Text, icons and graphs keep their own opacity.
- FrostedGlass is bundled in Slate, so the blur no longer depends on JaxCore or a globally installed plugin.

### Fixed
- Rainmeter 5 no longer shifts cards by snapping to nearby edges during layout realignment.
- Saved opacity survives repository deploys and in-app updates.
- Card glass has a subtle corner reflection and top-edge highlight.

## 3.4.2

### Fixed
- **The audio visualizer could stay frozen after the first silence** until the card was turned off and on. When it fell asleep it stopped its bars meter, and waking only changed an option that a stopped meter never reads. Waking now forces an update.
- **12-hour clock: AM/PM sat on a second line**, under or over the last digit. It now follows the digits on the same line, whatever the font size.
- The Clock card looked as if its checkbox was broken: the card is required (it runs the updater, the monitor watcher and the lock button). It now shows as `Clock  (required)`, greyed, with a tooltip.

### Added
- `ClockFontSize` (default `46`) sets the size of the Clock card digits. Editing `Clock.ini` does not last: every update replaces it, and the value here is kept.
## 3.4.1

### Fixed
- **GPU card showed a generic chip icon and no name or VRAM on every machine.** Rainmeter's Lua cannot run programs or read the registry, so `gpu.lua` found no GPU. The background sampler now reads the installed adapters and `gpu.lua` only reads its file. The name and icon appear a second or two after the skin loads.
## 3.4.0

### Added
- **Appearance page** in the settings window (accent color, per-card chart colors and full/slim size, graph scale). **Ctrl+S** applies, **Esc** closes.
- **Graph scale** (`GraphFloor`): CPU, GPU and disk graphs zoom in when idle (default 20%) or always show 0-100%.
- **Snapping off** (`LayoutSnap=0`, settings window > Layout): locking keeps cards exactly where you dropped them.
- **GPU picker** (`GPUAdapter`): force a card by part of its name when Windows lists several.
- Weather, Air quality and Public IP retry after 2 minutes when the network is not up yet at login.
- Automated tests (`tests/`) run by GitHub Actions on every push.

### Changed
- **GPU card reads the Windows GPU counters for every vendor**, through one background `pwsh` (`gpu_sampler.ps1`) instead of `nvidia-smi` or a `typeperf` process per sample. Much cheaper, and it picks the right card on machines with stale driver entries. `GPUTotalMB` now defaults to `0` (unknown).
- **Visualizer** runs at 40 fps with its own smoothing, and fully sleeps (band measures off) when silent.
- **Updater** verifies the release zip against the SHA-256 GitHub publishes, keeps every user value in `variables.inc` (not only a fixed list), never replaces `quotes.txt`, and refuses to run on a git checkout.
- **`get.ps1`** installs the latest release (not the `main` branch) and verifies its SHA-256.

### Fixed
- Saved card positions were lost when the taskbar was resized or auto-hidden; the layout key now depends on the monitor setup only (positions saved by 3.2.0 and older are still read).
- Right-click menu actions of the big clock card (realign, save, reset, lock, settings) ran in the wrong skin.
- Work cards: the Jira and Confluence cards no longer blank out when the fetch fails offline (VPN down), and Teams/mail text with accents no longer shows as `Reuni├│n`. The stopwatch no longer depends on a skin-wide update rate.

## 3.3.0

### Added
- **12-hour clock** (settings window → General → Clock, or `ClockFormat=12`). The big clock and the Clock card show a small AM/PM badge; the world clocks show it inline.
- **Per-card chart colors** (settings window → Cards): CPU, GPU, RAM, Disk and Network can use their own graph/bar accents. Right-click a swatch to follow the global accent again.
- **Slim / full cards** (settings window → Cards): CPU, GPU, RAM, Disk and Network can hide or show their history graph. Slim cards use 64 px; full cards use 128 px. RAM gains a full-mode history graph. Changing mode realigns all cards automatically.

### Fixed
- **GPU card stayed at 0% with an NVIDIA card.** Rainmeter's Lua could not run `nvidia-smi`, so every reading failed. The card now runs it through a Rainmeter `RunCommand` measure and keeps the last good value when one reading fails.
- **Monitor detector logged an error every 15 seconds** because `#NUMOFMONITORS#` is not a Rainmeter built-in variable. The topology signature now uses documented virtual-screen and work-area variables.

## 3.2.0

### Added
- **Units**: temperature in °C or °F and wind in km/h, mph, m/s or knots, set in the settings window or with `UnitTemp` / `UnitWind`. The default `auto` follows the Windows region's measurement system (U.S. gives °F and mph). Open-Meteo returns the values already converted.
- **Cards on / off** (settings window → Cards). The catalog lives in `Scripts/cards.psd1`; `variables.inc` keeps only your changes (`CardsOn`, `CardsOff`). Cards that are off are deactivated, and the layout closes their gaps. Work cards are now off by default. Before, any second monitor got them. An existing install keeps the cards it has on.
- **Up to four Disk cards**, one drive each (`Disk1`..`Disk4`). Each shows the space and the I/O of its own drive; the body is shared in `@Resources/disk.inc`.
- **Edit mode**: unlocking gives every card an accent border; locking snaps and **saves** the positions (no separate save step).
- **World clock with one or two cities** (`WorldClocks`). With one, the card shows a globe and a large time.
- **Eight extra cards, off by default**: Forecast (5 days), AirQuality (AQI, PM2.5, pollen), System (version, uptime), Ping, PublicIP, RecycleBin, Countdown (up to three dates) and Launcher (up to six shortcuts). New **Extras** page in the settings window for the ping host, AQI scale, dates and shortcuts.
- **Every card's right-click menu** has *Slate settings…* and *Lock / unlock layout*.
- Settings window in pages: General, Clocks, Cards, **Layout** (lock state, unlock / lock, realign, save, reset, monitors; asks to lock when you close it unlocked), About (update check, release notes, data folder). Dark dropdowns. **Apply** keeps the window open; **Revert** throws away changes not applied yet.

### Fixed
- **In-app updater**: installing an update failed right after copying the files (`Test-Path` was given `-and` as a parameter). Settings were lost and the files stayed UTF-8, which garbled symbols. If an older updater left an install that way, the next check converts the files and refreshes. Settings lost that way cannot be recovered.
- The hourly update check never ran (a RunCommand measure only runs when told to), so the pill appeared only after a refresh or a reboot.
- The updater no longer hangs when a file is locked (robocopy retried 1,000,000 times, 30 s apart), and it writes failures to `%APPDATA%\Rainmeter\SlateWork\update.log`.
- Scripts find Rainmeter through its running process, not only in `C:\Program Files\Rainmeter`.
- A realign no longer turns back on cards you deactivated.
- The settings window closed itself after applying an accent color. RunCommand kills the process it started when its skin refreshes, so the window now starts detached. For the same reason the updater cleans its temp folder before it refreshes Rainmeter.

## 3.1.0

### Added
- **Settings window** (right-click the clock → *Slate settings…*): location with city search, two world clocks with zone lookup, accent color with 14 swatches and free hex / `R,G,B` input.
- **Layout actions in the big clock's menu**: Realign widgets, Save current positions, Reset to smart default, Lock / unlock dragging.
- Configurable world-clock labels and per-clock DST flag (`WorldSub1/2`, `WorldDST1`).
- Documentation: new README with screenshots, and `docs/` (configuration, layout, performance, Work profile, troubleshooting), `CONTRIBUTING.md`, this changelog.

- **`.rmskin` package** (`Slate-vX.Y.Z.rmskin`, attached to every release): double-click it and Rainmeter's own installer does the rest. Build it locally with `package.ps1`.
- **GPU card works on AMD and Intel**, not only NVIDIA. It picks the adapter with the most VRAM, shows its name and vendor icon, and reads load and VRAM from the Windows GPU counters. NVIDIA still uses `nvidia-smi`.

### Changed
- **Layout engine now works in Rainmeter's scaled units.** Fixes cards stacking on top of each other (for example `Clock` and `CPU`) on high-DPI monitors such as 4K at 150%, and after switching monitors.
- **Monitor changes are detected with a built-in `Calc` measure** instead of starting PowerShell and compiling C# every 15 seconds.
- The layout lock icon follows the accent color.
- The updater also preserves `AccentColor`, `AccentFill`, `WorldDST1`, `WorldSub2`, `VizBarW` and `VizBarGap`.
- Performance: GPU queries `nvidia-smi` every 3 s instead of every second; Bluetooth refreshes every 3 min instead of every minute; the media card no longer redraws every second in standby; the visualizer runs at 30 fps (500 ms when silent); the stopwatch updates at 10 Hz while running and every 5 s when stopped.

## 3.0.0

- Release pipeline (GitHub Actions) and one-click in-app updater.
- Dynamic multi-monitor relayout, lock toggle and 8 px magnetic snap.
- Bluetooth card: charging bolt when the battery level is rising; improved diagnostics.
- Copilot quota: finds the JavaScript runtime without relying on `PATH` and keeps the last good cache when a fetch fails.
