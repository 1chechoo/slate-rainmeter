-- Logic tests for the Lua scripts, run outside Rainmeter with a mocked SKIN.
-- Rainmeter embeds Lua 5.1, so use LuaJIT:  luajit tests/lua_tests.lua
-- Covers the pure logic only (adapter choice, autoscale floor, visualizer sleep/wake); drawing is not tested.
local root = (arg[0]:gsub('\\', '/'):match('^(.*)/tests/[^/]*$') or '.') .. '/Slate/@Resources/Scripts/'

local failed, passed = 0, 0
local function check(name, cond, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print('FAIL ' .. name .. (detail and (' -> ' .. tostring(detail)) or '')) end
end

-- Records every !SetVariable / !SetOption / other bang; GetMeasure serves fake measures by name.
local function mockSkin(vars, measures)
  local log = { vars = {}, options = {}, bangs = {} }
  SKIN = {
    GetVariable = function(_, k, d) local v = vars[k]; if v == nil then return d end return v end,
    GetMeasure = function(_, name) return measures and measures[name] end,
    Bang = function(_, b, a, c, d)
      if b == '!SetVariable' then log.vars[a] = c
      elseif b == '!SetOption' then log.options[a .. '.' .. c] = d end
      log.bangs[#log.bangs + 1] = b .. ' ' .. tostring(a)
    end,
  }
  return log
end

-- ---------------- gpu.lua ----------------
-- The sampler writes one "A" line per registry adapter ahead of the counters; Rainmeter's Lua has no io.popen
-- (and no registry access), so gpu.lua must not need either: the test removes io.popen to prove it.
local function gpuRegistry(entries)
  local out = {}
  for _, e in ipairs(entries) do
    out[#out + 1] = string.format('A %d %d %d %08X_%08X %s', e.vendor, e.vram, e.shared or 0, 0, e.luid, e.desc)
  end
  return table.concat(out, '\n') .. '\n'
end

local gpuSample = ''
local function loadGpu(vars, registry)
  vars.GPUCachePath = 'gpu-sample.txt'
  local log = mockSkin(vars, nil)
  local realPopen, realOpen = io.popen, io.open
  io.popen = nil
  io.open = function(path, mode)
    if path == 'gpu-sample.txt' then return { read = function() return registry .. gpuSample end, close = function() end } end
    return realOpen(path, mode)
  end
  dofile(root .. 'gpu.lua')
  Initialize()
  return log, function(sample) gpuSample = sample; return Update() end, function() io.open = realOpen; io.popen = realPopen end
end
local GB, MB = 1024 ^ 3, 1024 ^ 2
local nv4090 = { guid = 'A', desc = 'NVIDIA GeForce RTX 4090', vendor = 0x10DE, vram = 24 * GB, luid = 0x1111 }
local amd9070 = { guid = 'B', desc = 'AMD Radeon RX 9070 XT', vendor = 0x1002, vram = 16 * GB, luid = 0x2222 }
local intel = { guid = 'C', desc = 'Intel(R) UHD Graphics', vendor = 0x8086, vram = 128 * MB, shared = 8 * GB, luid = 0x3333 }
local adreno = { guid = 'D', desc = 'Qualcomm(R) Adreno(TM) X1-85 GPU', vendor = 0x4D4F4351, vram = 0, shared = 16 * GB, luid = 0x4444 }

-- Live NVIDIA: load and VRAM from the sampler
local log, feed, done = loadGpu({}, gpuRegistry({ nv4090, intel }))
local usage = feed('G 00000000_00001111 12.5\nD 00000000_00001111 1073741824\nS 00000000_00001111 5\nG 00000000_00003333 40\nD 00000000_00003333 0\n')
check('NVIDIA picked by VRAM, with its icon', log.vars.GPUName == 'NVIDIA GeForce RTX 4090' and log.vars.GPUIcon == 'NVIDIA', tostring(log.vars.GPUName) .. ' / ' .. tostring(log.vars.GPUIcon))
check('NVIDIA load read', usage == 12.5, usage)
check('NVIDIA VRAM used = dedicated only', log.vars.GPUVRAMUsedBytes == '1073741824', log.vars.GPUVRAMUsedBytes)
check('NVIDIA VRAM total from the registry', log.vars.GPUVRAMTotalBytes == string.format('%.0f', 24 * GB), log.vars.GPUVRAMTotalBytes)
done()

-- Reddit case: removed NVIDIA card still in the registry (bigger VRAM); only the AMD card is live in the counters
log, feed, done = loadGpu({}, gpuRegistry({ nv4090, amd9070 }))
usage = feed('G 00000000_00002222 55\nD 00000000_00002222 2147483648\n')
check('stale NVIDIA entry loses to the live AMD card (name)', log.vars.GPUName == 'AMD Radeon RX 9070 XT', log.vars.GPUName)
check('stale NVIDIA entry loses to the live AMD card (icon)', log.vars.GPUIcon == 'AMD', log.vars.GPUIcon)
check('AMD load read', usage == 55, usage)
done()

-- GPUAdapter forces a card by name; an integrated GPU counts its shared memory
log, feed, done = loadGpu({ GPUAdapter = 'intel' }, gpuRegistry({ nv4090, amd9070, intel }))
feed('G 00000000_00003333 7\nD 00000000_00003333 100\nS 00000000_00003333 900\n')
check('GPUAdapter override picks Intel', log.vars.GPUName == 'Intel(R) UHD Graphics', log.vars.GPUName)
check('integrated: used = dedicated + shared', log.vars.GPUVRAMUsedBytes == '1000', log.vars.GPUVRAMUsedBytes)
check('integrated: total = dedicated + shared system memory', log.vars.GPUVRAMTotalBytes == string.format('%.0f', 128 * MB + 8 * GB), log.vars.GPUVRAMTotalBytes)
done()

-- Unknown vendor (Windows on ARM): generic icon, still measured
log, feed, done = loadGpu({}, gpuRegistry({ adreno }))
local adrenoLoad = feed('G 00000000_00004444 33\nD 00000000_00004444 0\nS 00000000_00004444 10\n')
check('unknown vendor gets the generic chip icon', log.vars.GPUIcon == 'Chip', log.vars.GPUIcon)
check('Adreno load read', adrenoLoad == 33, adrenoLoad)
done()
-- ---------------- autoscale.lua ----------------
local function autoscale(floor)
  local value = 0
  local log2 = mockSkin({ AutoScale = 'src|dst|' .. floor .. '|0.97|pk' }, { src = { GetValue = function() return value end } })
  dofile(root .. 'autoscale.lua')
  Initialize()
  return log2, function(v) value = v; Update() end
end
local l, feed = autoscale(20)
feed(2); check('autoscale floor 20: idle graph tops at 20', l.options['dst.MaxValue'] == '20.0', l.options['dst.MaxValue'])
feed(80); check('autoscale floor 20: spike raises the top', l.options['dst.MaxValue'] == '80.0', l.options['dst.MaxValue'])
l, feed = autoscale(100)
feed(2); feed(5)
check('autoscale floor 100: graph is always 0-100%', l.options['dst.MaxValue'] == '100.0', l.options['dst.MaxValue'])

-- ---------------- visualizer.lua ----------------
local level = 0
local bandMeasures = {}
local measures = { MeasureAudioRMS = { GetValue = function() return level end } }
for i = 0, 63 do measures['MeasureBand' .. i] = { GetValue = function() return level end } end
l = mockSkin({}, measures)
dofile(root .. 'visualizer.lua')
Initialize()
level = 0.5
Update()
check('visualizer: audio draws bars', l.options['MeterBars.Shape'] and l.options['MeterBars.Shape']:find('Rectangle'), l.options['MeterBars.Shape'])
level = 0
for _ = 1, 400 do Update() end
check('visualizer: long silence stops the bars meter', l.options['MeterBars.UpdateDivider'] == '-1', l.options['MeterBars.UpdateDivider'])
local disabled = 0
for _, b in ipairs(l.bangs) do if b == '!DisableMeasure MeasureBand0' then disabled = disabled + 1 end end
check('visualizer: sleeping disables the band measures', disabled == 1, disabled)
check('visualizer: never touches the [Rainmeter] section (ignored by Rainmeter)', l.options['Rainmeter.Update'] == nil, l.options['Rainmeter.Update'])
level = 0.5
Update()
check('visualizer: audio wakes the bars meter', l.options['MeterBars.UpdateDivider'] == '1', l.options['MeterBars.UpdateDivider'])
check('visualizer: waking forces a meter update (a meter at -1 never reads the new divider)', (function() for _, b in ipairs(l.bangs) do if b == '!UpdateMeter MeterBars' then return true end end end)(), 'no !UpdateMeter MeterBars')

-- ---------------- cache.lua through jira.lua ----------------
-- The scripts load cache.lua with a Windows path; map it so the test also runs on Linux CI.
local realDofile = dofile
dofile = function(path) return realDofile((path:gsub('\\', '/'))) end
local cacheFile = os.tmpname()
local fh = io.open(cacheFile, 'w')
fh:write('\239\187\191status=SYNCED\ntotal=3\nj1_key=ABC-1\nj1_sum=Fix it\nbase_url=https://x\n')
fh:close()
l = mockSkin({ ['@'] = (root:gsub('Scripts/$', '')), JiraCachePath = cacheFile }, {})
realDofile(root .. 'jira.lua')
Initialize()
check('cache: BOM line is read', l.vars.JiraStatus == 'SYNCED', l.vars.JiraStatus)
check('cache: issue label built', l.vars.J1Label == 'ABC-1 \194\183 Fix it', l.vars.J1Label)
local before = #l.bangs
ReadCache()
check('cache: unchanged file sets nothing', #l.bangs == before, #l.bangs - before)
os.remove(cacheFile)
dofile = realDofile

print(string.format('%d passed, %d failed', passed, failed))
os.exit(failed == 0 and 0 or 1)
