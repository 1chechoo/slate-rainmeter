# Slate card catalog: read by relayout.ps1 (placement) and settings.ps1 (Cards page).
# Id     = config under Slate\ (folder), Ini = skin file. W/H = size in Rainmeter units.
# Col    = home column: 'left' (desktop clock area), 1 / 2 (main columns), 'extra' (columns grown to the left of 1).
# Mode   = numeric variable in variables.inc (0=slim, 1=full); HFull / HSlim replace H while Mode is present.
#          Work cards use columns 1..3 of the secondary monitor (the 'extra' column when there is only one).
# On     = enabled by default. Users change that with CardsOn / CardsOff in variables.inc (settings window).
# Drive  = disk card: enabled while that variable in variables.inc holds a drive letter.
# Required = cannot be turned off (Clock hosts the updater, the layout watcher and the lock button).
# Order inside a column = order in this list.
@{
    Cards = @(
        @{ Id = 'DesktopClock';      Ini = 'DesktopClock.ini';   Name = 'Desktop clock';     Group = 'Home'; Col = 'left';  W = 760; H = 240; On = $true;  Cost = 'every 15 s' }
        @{ Id = 'Visualizer';        Ini = 'Visualizer.ini';     Name = 'Audio visualizer';  Group = 'Home'; Col = 'left';  W = 352; H = 72;  On = $true;  Cost = '40 fps while audio plays' }
        @{ Id = 'Clock';             Ini = 'Clock.ini';          Name = 'Clock';             Group = 'Home'; Col = 1;       W = 256; H = 128; On = $true;  Cost = 'every 15 s'; Required = $true }
        @{ Id = 'WorldClock';        Ini = 'WorldClock.ini';     Name = 'World clocks';      Group = 'Home'; Col = 1;       W = 256; H = 64;  On = $true;  Cost = 'every 15 s' }
        @{ Id = 'Weather';           Ini = 'Weather.ini';        Name = 'Weather';           Group = 'Home'; Col = 1;       W = 256; H = 128; On = $true;  Cost = 'web, every 15 min' }
        @{ Id = 'WeatherDetails';    Ini = 'WeatherDetails.ini'; Name = 'Wind / humidity / UV'; Group = 'Home'; Col = 1;    W = 256; H = 64;  On = $true;  Cost = 'web, every 15 min' }
        @{ Id = 'SunMoon';           Ini = 'SunMoon.ini';        Name = 'Sun and moon';      Group = 'Home'; Col = 1;       W = 256; H = 64;  On = $true;  Cost = 'web, every hour' }
        @{ Id = 'Calendar';          Ini = 'Calendar.ini';       Name = 'Calendar';          Group = 'Home'; Col = 1;       W = 256; H = 264; On = $true;  Cost = 'every minute' }
        @{ Id = 'CPU';               Ini = 'CPU.ini';            Name = 'CPU';               Group = 'Home'; Col = 2;       W = 256; H = 128; HFull = 128; HSlim = 64; Mode = 'CardModeCPU'; On = $true; Cost = 'every second' }
        @{ Id = 'RAM';               Ini = 'RAM.ini';            Name = 'Memory';            Group = 'Home'; Col = 2;       W = 256; H = 64;  HFull = 128; HSlim = 64; Mode = 'CardModeRAM'; On = $true; Cost = 'every 3 s' }
        @{ Id = 'GPU';               Ini = 'GPU.ini';            Name = 'GPU';               Group = 'Home'; Col = 2;       W = 256; H = 128; HFull = 128; HSlim = 64; Mode = 'CardModeGPU'; On = $true; Cost = 'every second' }
        @{ Id = 'Disk';              Ini = 'Disk.ini';           Name = 'Disk 1';            Group = 'Home'; Col = 2;       W = 256; H = 128; HFull = 128; HSlim = 64; Mode = 'CardModeDisk'; Drive = 'Disk1'; Cost = 'every second' }
        @{ Id = 'Network';           Ini = 'Network.ini';        Name = 'Network';           Group = 'Home'; Col = 2;       W = 256; H = 128; HFull = 128; HSlim = 64; Mode = 'CardModeNet'; On = $true; Cost = 'every second' }
        @{ Id = 'Media';             Ini = 'Media.ini';          Name = 'Now playing';       Group = 'Home'; Col = 2;       W = 256; H = 64;  On = $true;  Cost = 'every second' }
        @{ Id = 'Volume';            Ini = 'Volume.ini';         Name = 'Volume';            Group = 'Home'; Col = 2;       W = 256; H = 64;  On = $true;  Cost = 'every 2 s' }
        @{ Id = 'Disk2';             Ini = 'Disk2.ini';          Name = 'Disk 2';            Group = 'Home'; Col = 'extra'; W = 256; H = 128; HFull = 128; HSlim = 64; Mode = 'CardModeDisk'; Drive = 'Disk2'; Cost = 'every second' }
        @{ Id = 'Disk3';             Ini = 'Disk3.ini';          Name = 'Disk 3';            Group = 'Home'; Col = 'extra'; W = 256; H = 128; HFull = 128; HSlim = 64; Mode = 'CardModeDisk'; Drive = 'Disk3'; Cost = 'every second' }
        @{ Id = 'Disk4';             Ini = 'Disk4.ini';          Name = 'Disk 4';            Group = 'Home'; Col = 'extra'; W = 256; H = 128; HFull = 128; HSlim = 64; Mode = 'CardModeDisk'; Drive = 'Disk4'; Cost = 'every second' }
        @{ Id = 'Forecast';          Ini = 'Forecast.ini';       Name = '5-day forecast';    Group = 'Home'; Col = 'extra'; W = 256; H = 128; Cost = 'web, every hour' }
        @{ Id = 'AirQuality';        Ini = 'AirQuality.ini';     Name = 'Air quality / pollen'; Group = 'Home'; Col = 'extra'; W = 256; H = 64; Cost = 'web, every hour' }
        @{ Id = 'System';            Ini = 'System.ini';         Name = 'System / uptime';   Group = 'Home'; Col = 'extra'; W = 256; H = 64;  Cost = 'every minute' }
        @{ Id = 'Processes';         Ini = 'Processes.ini';      Name = 'Processes';        Group = 'Home'; Col = 'extra'; W = 256; H = 384; Cost = 'every 2-5 seconds' }
        @{ Id = 'Ping';              Ini = 'Ping.ini';           Name = 'Ping / latency';    Group = 'Home'; Col = 'extra'; W = 256; H = 64;  Cost = 'one ping every 30 s' }
        @{ Id = 'PublicIP';          Ini = 'PublicIP.ini';       Name = 'Public IP';         Group = 'Home'; Col = 'extra'; W = 256; H = 64;  Cost = 'web, every hour' }
        @{ Id = 'RecycleBin';        Ini = 'RecycleBin.ini';     Name = 'Recycle bin';       Group = 'Home'; Col = 'extra'; W = 256; H = 64;  Cost = 'every 30 s' }
        @{ Id = 'Countdown';         Ini = 'Countdown.ini';      Name = 'Countdown';         Group = 'Home'; Col = 'extra'; W = 256; H = 128; Cost = 'every minute' }
        @{ Id = 'Launcher';          Ini = 'Launcher.ini';       Name = 'Shortcuts';         Group = 'Home'; Col = 'extra'; W = 256; H = 64;  Cost = 'no updates' }
        @{ Id = 'Work\Comms';        Ini = 'Comms.ini';          Name = 'Teams / Outlook';   Group = 'Work'; Col = 1;       W = 256; H = 320; Cost = 'script, every 5 min' }
        @{ Id = 'Work\Bluetooth';    Ini = 'Bluetooth.ini';      Name = 'Bluetooth devices'; Group = 'Work'; Col = 1;       W = 256; H = 64;  Cost = 'script, every 3 min' }
        @{ Id = 'Work\Jira';         Ini = 'Jira.ini';           Name = 'Jira issues';       Group = 'Work'; Col = 1;       W = 256; H = 192; Cost = 'web, every 5 min (token)' }
        @{ Id = 'Work\Confluence';   Ini = 'Confluence.ini';     Name = 'Confluence pages';  Group = 'Work'; Col = 1;       W = 256; H = 192; Cost = 'web, every 5 min (token)' }
        @{ Id = 'Work\ClaudeCost';   Ini = 'ClaudeCost.ini';     Name = 'Claude cost';       Group = 'Work'; Col = 2;       W = 256; H = 128; Cost = 'script, every 15 min' }
        @{ Id = 'Work\CopilotQuota'; Ini = 'CopilotQuota.ini';   Name = 'Copilot quota';     Group = 'Work'; Col = 2;       W = 256; H = 128; Cost = 'script, every 15 min' }
        @{ Id = 'Work\AIModels';     Ini = 'AIModels.ini';       Name = 'AI model sheet';    Group = 'Work'; Col = 2;       W = 256; H = 520; Cost = 'static' }
        @{ Id = 'Work\Battery';      Ini = 'Battery.ini';        Name = 'Battery';           Group = 'Work'; Col = 3;       W = 256; H = 128; Cost = 'every 2 s' }
        @{ Id = 'Work\Focus';        Ini = 'Focus.ini';          Name = 'Focus timer';       Group = 'Work'; Col = 3;       W = 256; H = 128; Cost = 'every second' }
        @{ Id = 'Work\Stopwatch';    Ini = 'Stopwatch.ini';      Name = 'Stopwatch';         Group = 'Work'; Col = 3;       W = 256; H = 128; Cost = '10 Hz running, 5 s stopped' }
        @{ Id = 'Work\Notes';        Ini = 'Notes.ini';          Name = 'Notes';             Group = 'Work'; Col = 3;       W = 256; H = 384; Cost = 'every 5 s' }
    )
}
