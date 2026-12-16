# Troubleshooting

## Skins vanish after a reboot (OneDrive)

**Symptom.** Rainmeter is running but none of the Slate skins load. In `%APPDATA%\Rainmeter\Rainmeter.ini` every `[Slate\...]` section says `Active=0`.

**Cause.** Your `SkinPath` is inside a OneDrive-synced folder (the default `Documents\Rainmeter\Skins` is, when Documents is backed up) and Files On-Demand turned the skin files into cloud-only placeholders. If Rainmeter starts before OneDrive has the files, it cannot read them and deactivates the skin. A file that happened to be downloaded survives, which is why one skin may still load.

**Fix.** Keep the folder on the device:

```powershell
# Check: files with the 0x400000 (RecallOnDataAccess) attribute are still cloud-only
Get-ChildItem "$env:USERPROFILE\Documents\Rainmeter\Skins\Slate" -Recurse -File |
    Where-Object { $_.Attributes -band 0x400000 } | Measure-Object

# Fix: pin = "Always keep on this device"
attrib +P -U "$env:USERPROFILE\Documents\Rainmeter\Skins\Slate\*" /S /D
```

If your Documents path is different (for example `OneDrive - Company`), use the `SkinPath=` value from `%APPDATA%\Rainmeter\Rainmeter.ini`. Then reactivate the skins by running `deploy.ps1`, or right-click the big clock → **Realign widgets** once the clock is back. The most robust option is a `SkinPath` outside OneDrive.

## Cards overlap or sit in the wrong place after changing monitors

Right-click the big clock → **Realign widgets**. If that does not help, **Reset to smart default**. If Rainmeter was started before the second monitor was ready, realign once the monitors are up. See [LAYOUT.md](LAYOUT.md).

If you edited the layout engine and cards stack in one spot, check that positions are computed in Rainmeter's scaled units, not physical pixels (see [LAYOUT.md](LAYOUT.md#rainmeters-coordinate-space)).

## The settings window does not open

It needs PowerShell 7 (`pwsh`) on the machine's `PATH`. Check with `pwsh -v`. To see an error, run it by hand:

```powershell
pwsh -NoProfile -STA -File "<SkinPath>\Slate\@Resources\Scripts\settings.ps1"
```

The city search needs internet access to `geocoding-api.open-meteo.com`.

## Symbols look wrong (`·`, `°`, arrows)

Rainmeter 4.5 needs `.ini` and `.inc` files in UTF-16 for non-ASCII text. `deploy.ps1` and the in-app updater convert them. If you copied files by hand, run `deploy.ps1 -NoActivate`.

## Fonts look wrong

Install [Oxanium](https://fonts.google.com/specimen/Oxanium) and [Geist Mono](https://vercel.com/font) as static TTFs **for all users** (Windows Fonts folder), then refresh. Or change `FontMain` and friends in `variables.inc`.

## GPU card shows 0% or the wrong GPU

- **Any GPU (NVIDIA, AMD, Intel, Qualcomm...):** the card reads the Windows GPU counters, the same numbers Task Manager shows in its *GPU* tab, through one small background `pwsh` (`gpu_sampler.ps1`). If Task Manager shows activity and the card does not, check that PowerShell 7 (`pwsh`) is installed. Needs Windows 10 1709+ and a WDDM 2.0+ driver.
- **Laptop with two GPUs:** the card shows the one with the most dedicated VRAM (the discrete card). If the VRAM size is wrong, set `GPUTotalMB` in `variables.inc`.
- **Wrong card picked** (for example an old NVIDIA card, or the NVIDIA audio driver on an AMD machine): set `GPUAdapter` in `variables.inc` to part of the right name, such as `9070` or `AMD`, then refresh. Without it, the card already skips registry entries of cards that are no longer in the machine.
- **Integrated GPU (laptop without a discrete card):** the memory bar counts the shared system RAM the GPU uses, like Task Manager.

## Weather or sun/moon are empty

They need internet access to `api.open-meteo.com`. Check the coordinates in the settings window (latitude between −90 and 90, longitude between −180 and 180).

## The update pill does not appear, or the update fails

Slate checks GitHub when the clock card loads and then every hour (at most one request every 6 hours). Right-click the clock card (the small one with the date) → **Check for Slate Updates** forces a check. A failed check or install writes the reason to `%APPDATA%\Rainmeter\SlateWork\update.log`.

**Coming from v3.1.0 or older:** the updater in those versions has a bug. It installs the new files but then stops before restoring your settings. Use the `.rmskin` from the release page instead, or open **Slate settings…** again after the update. Later versions update correctly.

## A Work card is empty or says `NO TOKEN`

Check [WORK-PROFILE.md](WORK-PROFILE.md) for what that card needs, then confirm `%APPDATA%\Rainmeter\SlateWork\.env` exists. Run the fetcher by hand to see its output, for example:

```powershell
pwsh -NoProfile -File "<SkinPath>\Slate\@Resources\Scripts\fetch_jira.ps1" -OutFile "$env:TEMP\jira-test.txt"
Get-Content "$env:TEMP\jira-test.txt"
```

## High CPU

See [PERFORMANCE.md](PERFORMANCE.md#measuring-it-yourself). Deactivate cards you do not use; the visualizer and GPU card are the heaviest.
