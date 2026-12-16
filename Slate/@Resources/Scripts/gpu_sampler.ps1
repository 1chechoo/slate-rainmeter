# GPU load and memory for every vendor (NVIDIA, AMD, Intel, Qualcomm, virtual adapters), the way Task Manager
# shows it: per adapter, the busiest engine type (3D, compute, video...) summed over all processes.
# Started once by the GPU skin (MeasureGPUSampler) and stopped by it on refresh or unload. Reads the Windows GPU
# counters in-process through PDH, about 35 ms CPU per sample; a typeperf process per sample cost ~500 ms.
# English counter names: works on any Windows display language.
# Output, rewritten every -Seconds:  "G <luid> <percent>"  "D <luid> <dedicatedBytes>"  "S <luid> <sharedBytes>"
# and, for gpu.lua (Rainmeter's Lua has no io.popen and cannot read the registry), the installed adapters:
#   "A <vendorId> <dedicatedVideoMemory> <sharedSystemMemory> <luid> <name>"
param([Parameter(Mandatory)][string]$OutFile, [int]$Seconds = 3)
$ErrorActionPreference = 'Stop'

$source = @'
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Text;

public static class SlateGpuPdh {
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern uint PdhOpenQueryW(string src, IntPtr user, out IntPtr query);
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern uint PdhAddEnglishCounterW(IntPtr query, string path, IntPtr user, out IntPtr counter);
    [DllImport("pdh.dll")] static extern uint PdhCollectQueryData(IntPtr query);
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern uint PdhGetFormattedCounterArrayW(IntPtr counter, uint format, ref uint size, out uint count, IntPtr items);
    const uint PDH_FMT_DOUBLE = 0x200, PDH_MORE_DATA = 0x800007D2;

    static IntPtr query, engine, dedicated, shared;

    public static uint Open() {
        uint r = PdhOpenQueryW(null, IntPtr.Zero, out query);
        if (r == 0) r = PdhAddEnglishCounterW(query, @"\GPU Engine(*)\Utilization Percentage", IntPtr.Zero, out engine);
        if (r == 0) r = PdhAddEnglishCounterW(query, @"\GPU Adapter Memory(*)\Dedicated Usage", IntPtr.Zero, out dedicated);
        if (r == 0) r = PdhAddEnglishCounterW(query, @"\GPU Adapter Memory(*)\Shared Usage", IntPtr.Zero, out shared);
        if (r == 0) r = PdhCollectQueryData(query);   // rates need two collects: this is the first
        return r;
    }

    // instance name -> value. Wildcard counters list the instances alive at each collect (new processes included).
    static Dictionary<string, double> Read(IntPtr counter) {
        var values = new Dictionary<string, double>();
        uint size = 0, count;
        if (PdhGetFormattedCounterArrayW(counter, PDH_FMT_DOUBLE, ref size, out count, IntPtr.Zero) != PDH_MORE_DATA) return values;
        IntPtr buf = Marshal.AllocHGlobal((int)size);
        try {
            if (PdhGetFormattedCounterArrayW(counter, PDH_FMT_DOUBLE, ref size, out count, buf) != 0) return values;
            int item = IntPtr.Size + 16;   // PDH_FMT_COUNTERVALUE_ITEM_W: name pointer, CStatus + padding, double
            for (int i = 0; i < count; i++) {
                IntPtr p = buf + i * item;
                if (Marshal.ReadInt32(p + IntPtr.Size) != 0) continue;   // CStatus: skip invalid values
                string name = Marshal.PtrToStringUni(Marshal.ReadIntPtr(p));
                values[name] = BitConverter.Int64BitsToDouble(Marshal.ReadInt64(p + IntPtr.Size + 8));
            }
        } finally { Marshal.FreeHGlobal(buf); }
        return values;
    }

    // "pid_1_luid_0x00000000_0x0001A776_phys_0_eng_0_engtype_3D" -> "00000000_0001A776"
    static string Luid(string name) {
        int a = name.IndexOf("luid_", StringComparison.Ordinal), b = name.IndexOf("_phys", StringComparison.Ordinal);
        if (a < 0 || b < a) return null;
        return name.Substring(a + 5, b - a - 5).Replace("0x", "").ToUpperInvariant();
    }

    static void AddUp(Dictionary<string, double> into, string key, double v) {
        double cur; into.TryGetValue(key, out cur); into[key] = cur + v;
    }

    public static string Sample() {
        PdhCollectQueryData(query);
        var perType = new Dictionary<string, double>();   // "luid|engtype" -> sum over processes and engines
        foreach (var kv in Read(engine)) {
            string luid = Luid(kv.Key);
            int t = kv.Key.IndexOf("engtype_", StringComparison.Ordinal);
            if (luid != null && t >= 0) AddUp(perType, luid + "|" + kv.Key.Substring(t + 8), kv.Value);
        }
        var load = new Dictionary<string, double>();      // luid -> busiest engine type
        foreach (var kv in perType) {
            string luid = kv.Key.Substring(0, kv.Key.IndexOf('|'));
            double cur; load.TryGetValue(luid, out cur);
            load[luid] = Math.Max(cur, Math.Min(100, kv.Value));
        }
        var ded = new Dictionary<string, double>(); var shr = new Dictionary<string, double>();
        foreach (var kv in Read(dedicated)) { string l = Luid(kv.Key); if (l != null) AddUp(ded, l, kv.Value); }
        foreach (var kv in Read(shared)) { string l = Luid(kv.Key); if (l != null) AddUp(shr, l, kv.Value); }

        var sb = new StringBuilder();
        var inv = CultureInfo.InvariantCulture;
        foreach (var kv in load) sb.Append("G ").Append(kv.Key).Append(' ').Append(kv.Value.ToString("0.#", inv)).Append('\n');
        foreach (var kv in ded) sb.Append("D ").Append(kv.Key).Append(' ').Append(kv.Value.ToString("0", inv)).Append('\n');
        foreach (var kv in shr) sb.Append("S ").Append(kv.Key).Append(' ').Append(kv.Value.ToString("0", inv)).Append('\n');
        return sb.ToString();
    }
}
'@

$dir = Split-Path -Parent $OutFile
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
# Compiling loads the C# compiler (~100 MB) into this long-lived process: do it once into a cached DLL
$hash = [BitConverter]::ToString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($source))).Replace('-', '').Substring(0, 12)
$dll = Join-Path $dir "SlateGpuPdh-$hash.dll"
if (-not (Test-Path $dll)) {
    $cs = "$dll.cs"
    [IO.File]::WriteAllText($cs, $source)
    $q = { param($s) "'" + $s.Replace("'", "''") + "'" }   # single-quoted PowerShell literal
    Start-Process pwsh -ArgumentList '-NoProfile', '-Command', "Add-Type -Path $(& $q $cs) -OutputAssembly $(& $q $dll)" -Wait -WindowStyle Hidden
    Remove-Item -LiteralPath $cs -ErrorAction SilentlyContinue
}
if (Test-Path $dll) { Add-Type -Path $dll } else { Add-Type -TypeDefinition $source }
[Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
$rc = [SlateGpuPdh]::Open()
if ($rc -ne 0) { [IO.File]::WriteAllText($OutFile, "ERROR pdh 0x{0:X8}`n" -f $rc); exit 1 }

# RunCommand stops this on skin refresh/unload; the Rainmeter check covers a crash or a forced exit
# Adapters from HKLM\SOFTWARE\Microsoft\DirectX (no admin needed); removed cards stay listed, gpu.lua checks them against the live counters
$adapters = foreach ($k in Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\DirectX' -ErrorAction SilentlyContinue) {
    $v = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
    if (-not $v.Description -or $v.Description -match 'Basic Render|Remote') { continue }
    $luid = [uint64]$v.AdapterLuid
    'A {0} {1} {2} {3:X8}_{4:X8} {5}' -f [uint32]$v.VendorId, [uint64]$v.DedicatedVideoMemory, [uint64]$v.SharedSystemMemory, [uint32]($luid -shr 32), [uint32]($luid -band 0xFFFFFFFF), $v.Description
}
$adapterText = (@($adapters) -join "`n") + "`n"

$rainmeter = Get-Process Rainmeter -ErrorAction SilentlyContinue | Select-Object -First 1
$tmp = "$OutFile.tmp"
Start-Sleep -Seconds 1
while ($true) {
    [IO.File]::WriteAllText($tmp, $adapterText + [SlateGpuPdh]::Sample())
    [IO.File]::Move($tmp, $OutFile, $true)   # readers never see a half-written file
    Start-Sleep -Seconds $Seconds
    if ($rainmeter -and $rainmeter.HasExited) { exit 0 }
}
