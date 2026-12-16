<div align="center">

# ◈ SLATE

### A retro-futuristic, low-footprint desktop dashboard for Rainmeter

Frosted glass cards · live system telemetry · weather & calendar · dual-monitor aware layout · a built-in settings window

[![Release](https://img.shields.io/github/v/release/marcelofrau/slate-rainmeter?style=for-the-badge&color=6EB9AC&labelColor=1A1C22)](https://github.com/marcelofrau/slate-rainmeter/releases)
[![Rainmeter](https://img.shields.io/badge/Rainmeter-4.5%2B-6EB9AC?style=for-the-badge&logo=rainmeter&logoColor=white&labelColor=1A1C22)](https://www.rainmeter.net/)
[![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?style=for-the-badge&logo=windows&logoColor=white&labelColor=1A1C22)](https://www.microsoft.com/windows)
[![PowerShell](https://img.shields.io/badge/PowerShell-7.4%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white&labelColor=1A1C22)](https://github.com/PowerShell/PowerShell)
[![License](https://img.shields.io/badge/License-GPL--3.0-E25555?style=for-the-badge&labelColor=1A1C22)](LICENSE)

![Slate on a two-monitor desktop](docs/images/hero.png)

<sub>Left: the **Home** profile on the main monitor. Right: the optional **Work** profile on a second monitor.
Areas that show private data (mail, tickets, notes, spend) are blurred in the screenshots.</sub>

[Features](#-features) · [Install](#-install) · [Settings](#-settings) · [Widgets](#-widgets) · [Layout](#-layout-engine) · [Performance](#-performance) · [Docs](#-documentation)

</div>

---

## ✨ Features

| | |
| :--- | :--- |
| **26 modular skins** | 15 `Home` skins (clock, quotes, spectrum visualizer, weather, sun & moon, calendar, CPU, RAM, GPU, disk, network, media, volume) plus 11 optional `Work` cards. |
| **No external daemons** | CPU, RAM, disk and network come from native Windows counters through Rainmeter. The GPU (any vendor) is read from the Windows GPU counters, like Task Manager. No HWiNFO or AIDA64. |
| **Settings window** | Right-click the big clock → **Slate settings…** to set your location (with city search), two world clocks, the accent color and the units (metric, imperial or automatic from your Windows region). See [Settings](#-settings). |
| **Accent color** | 14 ready-made swatches or any `#RRGGBB` / `R,G,B` value. Every card, graph, icon and the visualizer follow it. |
| **Multi-monitor layout engine** | Detects monitor changes on its own, scales correctly on mixed-DPI setups (for example 4K at 150% plus a 1080p/1200p laptop panel), and can be realigned, saved, reset or locked from a menu. |
| **Built for a small footprint** | Display-change detection, GPU polling, media redraws and fetchers are all throttled. See [Performance](#-performance). |
| **Self-updater** | A small pill on the clock card appears when a new GitHub release exists. One click installs it and keeps your settings. |
| **Open data, no API keys** | Weather, sunrise/sunset and geocoding use [Open-Meteo](https://open-meteo.com/); public holidays use [Nager.Date](https://date.nager.at/). |

![Four accent colors](docs/images/themes.png)

---

## 🚀 Install

### One line

Open **PowerShell** (Start menu > type `powershell` > Enter), paste this and press Enter:

```powershell
irm https://raw.githubusercontent.com/marcelofrau/slate-rainmeter/main/get.ps1 | iex
```

It downloads Slate and starts the guided installer (language choice, then it installs Rainmeter, PowerShell 7 and the fonts if missing). [Read `get.ps1`](get.ps1) first if you want to know what it runs.

### Easiest way without a terminal

1. On this page click the green **Code** button > **Download ZIP**.
2. Right-click the ZIP > **Extract All...** (extract the whole thing, do not run it from inside the ZIP).
3. Double-click **`Install-Slate.cmd`**. If Windows says *"Windows protected your PC"*, click **More info > Run anyway**.
4. Pick your language (English / Português / Español) and press **Enter** at every question.

The installer detects what is missing (Rainmeter, PowerShell 7, the two fonts), installs it for you and puts Slate on your desktop. Full illustrated guide in English, Português and Español: **[docs/INSTALL.md](docs/INSTALL.md)**.

> **Do I need PowerShell 7?** Yes. The widgets run small `pwsh.exe` scripts to read weather, GPU, Bluetooth and so on. The installer installs it for you if it is missing (the old blue "Windows PowerShell" that ships with Windows is not enough).

### Already use Rainmeter? Install the package (`.rmskin`)

Download `Slate-vX.Y.Z.rmskin` from the [latest release](https://github.com/marcelofrau/slate-rainmeter/releases/latest) and double-click it. Rainmeter's installer copies the skins and opens the big clock. Right-click it > **Realign widgets** to bring up and place all the other cards.

A `.rmskin` cannot install programs, so you still need [PowerShell 7](https://github.com/PowerShell/PowerShell/releases) and the two fonts (right-click the `.ttf` files in `Documents\Rainmeter\Skins\Slate\@Resources\Fonts` > *Install*). `Install-Slate.cmd` does both for you.

### Manual install

**Requirements:** Windows 10/11, [Rainmeter 4.5+](https://www.rainmeter.net/), [PowerShell 7](https://github.com/PowerShell/PowerShell/releases) (`pwsh`) and two fonts:
[Oxanium](https://fonts.google.com/specimen/Oxanium) and [Geist Mono](https://vercel.com/font). The static TTFs are bundled in `Slate\@Resources\Fonts` (SIL OFL): right-click them > *Install*, or let `Install-Slate.cmd` do it.

```powershell
git clone https://github.com/marcelofrau/slate-rainmeter.git
cd slate-rainmeter

# Home profile: the 15 Home skins on your main monitor
pwsh -NoProfile -File .\deploy.ps1

# Work profile: Home on the main monitor + 11 Work cards on the second one
Copy-Item .env.example .env        # fill in only what you use, see docs/WORK-PROFILE.md
pwsh -NoProfile -File .\deploy.ps1 -ProfileName Work
```

No git? Download `Slate-vX.Y.Z.zip` from the [latest release](https://github.com/marcelofrau/slate-rainmeter/releases/latest), extract it and run `deploy.ps1` from the extracted folder.

`deploy.ps1` copies the skins into Rainmeter's `SkinPath` (it reads it from your `Rainmeter.ini`), converts the `.ini`/`.inc` files to the UTF-16 encoding Rainmeter needs for symbols, activates the skins and runs the layout engine.

Useful variations:

```powershell
pwsh -NoProfile -File .\deploy.ps1 -NoActivate    # update files in place, keep window positions
pwsh -NoProfile -File .\deploy.ps1 -ListMonitors  # show detected monitors, scale and work areas
```

> **Rainmeter inside OneDrive?** If your `Documents` folder is synced with *Files On-Demand*, Windows may turn the skin files into cloud-only placeholders. Rainmeter then cannot read them at startup and drops every skin. See [Troubleshooting](docs/TROUBLESHOOTING.md#skins-vanish-after-a-reboot-onedrive).

---

## ⚙️ Settings

Right-click the **big clock** (or the small clock card) and choose **Slate settings…**.

<p align="center"><img src="docs/images/settings.png" alt="Slate settings window" width="440"></p>

Every card's right-click menu has **Slate settings…** and **Lock / unlock layout**. The window has seven pages: **General** (location, units, 12/24-hour clock), **Appearance** (accent color, per-card colors and full/slim size, graph scale), **Clocks** (world clocks), **Cards** (which cards are on, disk drives), **Extras**, **Layout** and **About** (author, project links, credits and updates). **Ctrl+S** applies, **Esc** closes.

| Section | What you can set |
| :--- | :--- |
| **Location** | Type a city and press **Find**. Slate looks it up (Open-Meteo geocoding), lets you pick when several places match, and fills in the name, latitude and longitude used by the weather, details and sun/moon cards. |
| **Cards** | Tick the cards you want; a card that is off is deactivated and costs nothing. Work cards are off by default. Up to four **Disk** cards, one drive each. |
| **Appearance** | Accent color, a color per chart card (CPU / GPU / RAM / Disk / Network) and its size (64 px slim or 128 px full with a history graph), and the graph scale (zoom in when idle, or always 0–100%). |
| **Layout** | **Unlock to drag** gives the cards an accent border; **Lock and save positions** saves them (snapping to the 8 px grid unless **Snapping** is off). Realign, Save positions and Reset to default are here too. |
| **World clocks** | One city with a globe, or two side by side, each with a city, a short label, a UTC offset (`5.5`, `-8` or `+5:30`) and an optional daylight-saving flag. **Find zone** fills them in from a city name. |
| **Accent color** | Click a swatch, or type any `#RRGGBB`, `#RGB` or `R,G,B`. The preview square shows the result before you apply it. |
| **Units** | Temperature (°C / °F) and wind speed (km/h, mph, m/s, knots). **Auto** (the default) follows the *Measurement system* of your Windows region: U.S. gives °F and mph, metric gives °C and km/h. |
| **Clock** | 24-hour or 12-hour time, on the big clock, the Clock card and the world clocks. |

Press **Apply**: only the skins affected by what changed are refreshed (an accent change refreshes the whole suite). Values are stored in `Slate/@Resources/variables.inc` and survive in-app updates. The window exists only while it is open, so it costs nothing the rest of the time. Details and all variables: [docs/CONFIGURATION.md](docs/CONFIGURATION.md).

---

## 🧩 Widgets

![Home profile](docs/images/home.png)

<details>
<summary><b>Home profile · 15 skins</b></summary>

| Skin | Size | What it shows |
| :--- | :---: | :--- |
| **DesktopClock** | `760×240` | Large frameless clock, date bar and rotating sci-fi quotes with a terminal typewriter effect. Right-click for layout actions and settings. |
| **Visualizer** | dynamic | Draggable spectrum bar with peak hold. Right-click for column presets (`16 / 24 / 32 / 48 / 64`). Sleeps when nothing is playing. |
| **Clock** | `256×128` | 12 h or 24 h time, UTC offset badge and date. Also hosts the lock / realign button and the update pill. |
| **WorldClock** | `256×64` | One city with a globe, or two side by side. |
| **Weather** | `256×128` | Condition icon, temperature, feels-like and the day's min/max range. |
| **WeatherDetails** | `256×64` | Wind (with direction), humidity and UV index. |
| **SunMoon** | `256×64` | Moon phase icon and name, illumination, sunrise/sunset and the sun's position on its arc. |
| **Calendar** | `256×264` | Monthly calendar with arrow and scroll-wheel navigation and public-holiday markers with tooltips. |
| **CPU** | `256×64–128` | Model, utilization and clock speed, with optional scrolling graph. |
| **RAM** | `256×64–128` | Used / total, with a progress bar in slim mode or an optional history graph in full mode. |
| **GPU** | `256×64–128` | GPU model (NVIDIA, AMD or Intel), utilization and VRAM, with optional scrolling graph. |
| **Disk** | `256×64–128` | Used / total space and read/write throughput for one drive, with optional activity graph. Up to four Disk cards. |
| **Network** | `256×64–128` | Active adapter, connectivity and live up/down rate, with optional history graphs. |
| **Media** | `256×64` | Now Playing controls (previous / play-pause / next, progress). Shows system uptime when idle. |
| **Volume** | `256×64` | Master volume slider; scroll to change, click the icon to mute. |

</details>

<details>
<summary><b>Extra cards · off by default, turn them on in settings → Cards</b></summary>

| Skin | Size | What it shows | Cost |
| :--- | :---: | :--- | :--- |
| **Forecast** | `256×128` | Five days: weekday, icon, max / min (in your units). | Open-Meteo, once an hour |
| **AirQuality** | `256×64` | AQI (US or European scale), PM2.5 and pollen. | Open-Meteo, once an hour |
| **System** | `256×64` | Computer name, Windows version and uptime. | once a minute |
| **Ping** | `256×64` | Latency to a host (`PingHost`) with a small history graph. | one ping every 30 s |
| **PublicIP** | `256×64` | Public IP, city and ISP (ipinfo.io). Click the IP to copy it. | once an hour |
| **RecycleBin** | `256×64` | Items and size; open or empty the bin. | every 30 s |
| **Countdown** | `256×128` | Days left to up to three dates (settings → Extras). | once a minute |
| **Launcher** | `256×64` | Up to six shortcuts to programs, folders or URLs (settings → Extras). | none |

</details>

<details>
<summary><b>Work profile · 11 cards on the second monitor</b></summary>

![Work profile](docs/images/work.png)

These cards integrate with tools I use at work. They are optional, read-only, and every private value stays out of Git. See [docs/WORK-PROFILE.md](docs/WORK-PROFILE.md) for what each one needs.

| Skin | What it shows |
| :--- | :--- |
| **Comms** | Unread count and today's remaining meetings from the new Outlook client. |
| **Bluetooth** | Battery level of the connected headset, keyboard and mouse, with a charging bolt when the level is rising. |
| **Jira** | Your most recently updated unresolved issues. |
| **Confluence** | Recently updated pages. |
| **ClaudeCost** | Claude Code spend for today and the month, plus the Opus / Sonnet / Haiku mix. |
| **CopilotQuota** | Remaining GitHub Copilot premium interactions and days to reset. |
| **AIModels** | Static cheat sheet of model prices and when to use each. |
| **Battery** | Laptop charge, AC/battery state and a history graph. |
| **Focus** | Countdown timer with `5–30 min` presets. |
| **Stopwatch** | Centisecond stopwatch with lap display. |
| **Notes** | Local scratchpad; click to edit in your editor. |

</details>

---

## 🖥️ Layout engine

Slate positions its own cards. It handles the awkward parts of multi-monitor desktops:

- **Detects changes by itself.** A tiny measure watches Rainmeter's screen variables and only starts the layout script when the monitor arrangement really changes (docking, undocking, resolution or work-area changes).
- **Mixed DPI done right.** Rainmeter positions skins in each monitor's *scaled* units. Slate computes positions in those units, so a 4K screen at 150% next to a 100% panel lines up instead of stacking cards on top of each other.
- **Always reachable.** Right-click the big clock for **Realign widgets**, **Save current positions**, **Reset to smart default** and **Lock / unlock dragging**. The small clock card has the same actions as icons.
- **Per-arrangement memory.** Saved positions are stored per monitor arrangement, so your docked and undocked layouts do not fight each other.
- **Mode-aware packing.** Changing a chart card from 64 px slim to 128 px full (or back) recalculates the column and closes the gaps automatically.

Details, including how positions are calculated: [docs/LAYOUT.md](docs/LAYOUT.md).

---

## 🪶 Performance

Slate is meant to disappear into the background. The main rules:

| Rule | Example |
| :--- | :--- |
| Never poll with a new process when a built-in will do | Monitor changes are detected with Rainmeter variables, not by launching PowerShell every few seconds. |
| Throttle expensive probes | GPU counters every 3 s from one background process, Bluetooth every 3 min, cloud fetchers every 5–15 min. |
| Only redraw when something changed | The media card redraws once per 15 s in standby; the visualizer skips frames when bars do not move. |
| Sleep when idle | The visualizer drops to 2 updates per second when silent; the stopwatch to one every 5 s when stopped. |
| Keep static things static | The AI model sheet never updates; calendar and weather fetch on long intervals. |

The full table of update intervals is in [docs/PERFORMANCE.md](docs/PERFORMANCE.md).

---

## 🏗️ Architecture

```mermaid
flowchart LR
    subgraph Native["Windows / Rainmeter plugins"]
        Perf["UsageMonitor · SysInfo · Power<br/>CPU, RAM, disk, network, battery"]
        Audio["AudioLevel · Win7Audio · NowPlaying<br/>visualizer, volume, media"]
        GPU["Windows GPU counters<br/>GPU load and VRAM"]
    end
    subgraph Public["Keyless public APIs"]
        Meteo["Open-Meteo<br/>weather, sun, geocoding"]
        Nager["Nager.Date<br/>public holidays"]
    end
    subgraph Work["Work profile collectors (optional, local .env)"]
        Collect["PowerShell / Python fetchers<br/>mail, tickets, docs, AI usage, Bluetooth"]
        Cache["SlateWork cache files<br/>in AppData, outside Git"]
        Collect --> Cache
    end
    Perf --> Skins
    Audio --> Skins
    GPU --> Skins
    Meteo --> Skins
    Nager --> Skins
    Cache --> Skins
    Skins["26 Slate skins"]
    Layout["relayout.ps1<br/>layout engine"] -.->|positions| Skins
    Settings["settings.ps1<br/>settings window"] -.->|variables.inc| Skins
```

---

## 📚 Documentation

| Document | Contents |
| :--- | :--- |
| [docs/CONFIGURATION.md](docs/CONFIGURATION.md) | Every variable in `variables.inc`, where things are stored, what survives updates. |
| [docs/LAYOUT.md](docs/LAYOUT.md) | How the layout engine works, monitor and DPI handling, saved layouts. |
| [docs/PERFORMANCE.md](docs/PERFORMANCE.md) | Update interval of every skin and the design rules behind it. |
| [docs/WORK-PROFILE.md](docs/WORK-PROFILE.md) | Setting up the optional Work cards and keeping secrets out of Git. |
| [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | Skins missing after boot, misaligned cards, empty cards, fonts, encoding. |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Repo layout, how to test a change, how to cut a release. |
| [CHANGELOG.md](CHANGELOG.md) | What changed in each version. |

---

## 🙏 Credits & license

Released under the **GNU GPL v3.0**, see [LICENSE](LICENSE). Weather and monochrome icon assets are adapted from [QuantoFlx](https://github.com/stevehsudrawing/quantoflx) by Steve Hsu (CC BY-NC-SA 4.0). Weather data by [Open-Meteo](https://open-meteo.com/), holidays by [Nager.Date](https://date.nager.at/). Built on [Rainmeter](https://www.rainmeter.net/).
