# Performance

Slate runs all day, so every skin is written to do as little as possible.

## Design rules

1. **Do not start processes to poll.** A new `pwsh` costs far more than a Rainmeter measure. Monitor changes are detected with a `Calc` measure over built-in screen variables; the script starts only on a change.
2. **Throttle expensive probes.** The GPU counters are read by one long-lived background `pwsh` every 3 s (~1.6% of one core, ~110 MB RAM), instead of a `typeperf` process per sample (~17%). Bluetooth (a PnP query) every 3 minutes. Cloud fetchers every 5–15 minutes.
3. **Redraw only when something changed.** The media card in standby redraws once every 15 s (the uptime is the only thing that moves); the visualizer rewrites a bar only when its shape changed.
4. **Sleep when idle.** The visualizer drops to 2 updates/s after a few seconds of silence; the stopwatch updates every 5 s when stopped.
5. **Keep static things static.** `DynamicVariables=1` is declared per meter that needs it, never globally.
6. **A failed fetch keeps the last good data.** The Copilot fetcher leaves its cache untouched when a request fails, so the card does not drop to zeros.

## Update intervals

| Skin | Interval | Notes |
| :--- | :--- | :--- |
| Clock | 15 s | Plus the display-change measure. Update check once an hour. |
| DesktopClock | 15 s | The typewriter animation runs only while a new quote is being typed. |
| Visualizer | 25 ms | 40 fps while audio plays. Silent: the band measures and the bars meter stop. |
| CPU, Network, Media | 1 s | |
| Processes | 1 s | Reads CPU every 2 s, GPU every 3 s and RAM every 5 s.|
| GPU | 1 s | Reads the file `gpu_sampler.ps1` rewrites every 3 s. |
| Disk | 1 s | Free-space counters every 30 s. |
| RAM | 3 s | |
| Volume | 2 s | |
| WorldClock | 15 s | |
| Calendar | 1 min | Public holidays come from Nager.Date, by year. |
| SunMoon | 1 min | |
| Weather, WeatherDetails | 15 min | One HTTP request each. |
| Work · Comms, Jira, Confluence | 5 min | One `pwsh` per fetch. Also on click of the refresh icon. |
| Work · Bluetooth | 3 min | |
| Work · ClaudeCost, CopilotQuota | 15 min | |
| Work · Battery | 2 s | |
| Work · Focus | 1 s | |
| Work · Stopwatch | 100 ms running, 5 s stopped | |
| Work · Notes | 5 s | Re-reads the notes file. |
| Work · AIModels | never | Static sheet. |

## Measuring it yourself

- **Task Manager → Details → `Rainmeter.exe`** for CPU and memory of the engine.
- **Process Explorer** shows one long-lived `pwsh.exe` (the GPU sampler) and short-lived `pwsh.exe` and `python.exe` children, which are the fetchers. With the Work profile off you should see almost none.
- To find the cost of one skin, deactivate it from Rainmeter's manage window and compare.

If you want it even lighter, deactivate the cards you do not use. A deactivated skin costs nothing. The visualizer and the GPU card are the heaviest on a typical system.
