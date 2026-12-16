-- GPU card for any vendor: NVIDIA, AMD, Intel, Qualcomm, virtual adapters.
-- Load and memory come from gpu_sampler.ps1 (Windows GPU counters, the same numbers as Task Manager), which
-- MeasureGPUSampler keeps running and which rewrites a small file every 3 s; Update reads it.
-- The adapter name, VRAM size, vendor and LUID come from HKLM\SOFTWARE\Microsoft\DirectX (no admin needed).
local VENDORS = { [0x10DE] = 'NVIDIA', [0x1002] = 'AMD', [0x1022] = 'AMD', [0x8086] = 'Intel' }
-- Below this much dedicated memory the adapter is integrated and really works out of shared system RAM
local INTEGRATED_BELOW = 1024 * 1048576

local cachePath = ''
local lastRaw = nil
local targetLuid = nil     -- 'XXXXXXXX_XXXXXXXX' (hex, upper case) of the adapter shown
local target = nil         -- its registry entry, when known
local lastUsage = 0

local function run(command)
  local ok, process = pcall(io.popen, command, 'r')
  if not ok or not process then return '' end
  local text = process:read('*a') or ''
  process:close()
  return text
end

-- shortcut: tonumber('0x...') overflows on a 32-bit unsigned long; parse hex by hand (exact up to 2^53).
local function hex(text)
  local n = 0
  for digit in text:gsub('^0[xX]', ''):gmatch('%x') do n = n * 16 + tonumber(digit, 16) end
  return n
end

-- Every real adapter in the registry. Entries of GPUs that were removed stay there forever, so the choice is
-- checked against the live counters on the first sample.
local adapters = {}
local function listAdapters()
  local cur = nil
  local function flush()
    if cur and cur.desc and not cur.desc:find('Basic Render') and not cur.desc:find('Remote') then
      adapters[#adapters + 1] = cur
    end
  end
  for line in run('reg query "HKLM\\SOFTWARE\\Microsoft\\DirectX" /s 2>nul'):gmatch('[^\r\n]+') do
    if line:find('^HKEY_') then
      flush()
      cur = {}
    elseif cur then
      local key, value = line:match('^%s+(%S+)%s+REG_%u+%s+(.-)%s*$')
      if key == 'Description' then cur.desc = value
      elseif key == 'DedicatedVideoMemory' then cur.vram = hex(value)
      elseif key == 'SharedSystemMemory' then cur.shared = hex(value)
      elseif key == 'VendorId' then cur.vendor = hex(value)
      elseif key == 'AdapterLuid' then cur.luid = hex(value) end
    end
  end
  flush()
end

local function luidOf(a)
  return a.luid and string.format('%08X_%08X', math.floor(a.luid / 4294967296), a.luid % 4294967296)
end

local function integrated(a)
  return a and (a.vram or 0) < INTEGRATED_BELOW
end

-- Adapter with the most dedicated VRAM (the discrete card on iGPU + dGPU machines) that passes `accept`.
-- Variable GPUAdapter (case-insensitive part of the name, e.g. "9070" or "AMD") forces a specific card.
local function bestAdapter(accept)
  local match = (SKIN:GetVariable('GPUAdapter', '') or ''):lower()
  local best
  for _, a in ipairs(adapters) do
    if (match == '' or a.desc:lower():find(match, 1, true)) and (not accept or accept(a))
       and (not best or (a.vram or 0) > (best.vram or 0)) then
      best = a
    end
  end
  return best
end

-- Name, icon and memory size of the card shown. An integrated GPU's memory is its shared system RAM.
local function publish(a)
  target = a
  local fallback = (tonumber(SKIN:GetVariable('GPUTotalMB', '0')) or 0) * 1048576
  local total = a and ((a.vram or 0) + (integrated(a) and (a.shared or 0) or 0)) or 0
  if total <= 0 then total = fallback end
  SKIN:Bang('!SetVariable', 'GPUName', a and a.desc or 'GPU')
  SKIN:Bang('!SetVariable', 'GPUIcon', a and VENDORS[a.vendor] or 'Chip')
  SKIN:Bang('!SetVariable', 'GPUVRAMTotalBytes', string.format('%.0f', total))
end

function Initialize()
  cachePath = SKIN:GetVariable('GPUCachePath', '')
  listAdapters()
  local a = bestAdapter()
  targetLuid = a and luidOf(a)
  publish(a)
  SKIN:Bang('!SetVariable', 'GPUVRAMUsedBytes', '0')
end

-- Sampler output: "G <luid> <percent>", "D <luid> <dedicatedBytes>", "S <luid> <sharedBytes>".
local function parse(text)
  local s = { load = {}, ded = {}, shared = {}, count = 0 }
  for kind, luid, value in text:gmatch('([GDS]) (%S+) (%S+)') do
    local t = (kind == 'G' and s.load) or (kind == 'D' and s.ded) or s.shared
    t[luid] = tonumber(value) or 0
    s.count = s.count + 1
  end
  return s
end

local function apply(s)
  if not targetLuid or not s.ded[targetLuid] then
    -- registry entry missing or stale (card removed or swapped): the registry adapter live in the counters;
    -- else the adapter using the most dedicated memory
    local live = bestAdapter(function(a) local l = luidOf(a); return l and s.ded[l] end)
    if live then
      targetLuid = luidOf(live)
      publish(live)
    else
      local top = -1
      for l, bytes in pairs(s.ded) do
        if bytes > top then targetLuid, top = l, bytes end
      end
    end
  end
  lastUsage = math.min(100, s.load[targetLuid] or 0)
  local used = (s.ded[targetLuid] or 0) + (integrated(target) and (s.shared[targetLuid] or 0) or 0)
  SKIN:Bang('!SetVariable', 'GPUVRAMUsedBytes', string.format('%.0f', used))
end

-- Reads the sampler's file; skips work when it has not changed since the last update.
function ReadSample()
  if cachePath == '' then return end
  local f = io.open(cachePath, 'r')
  if not f then return end
  local raw = f:read('*a') or ''
  f:close()
  if raw == lastRaw then return end
  lastRaw = raw
  local s = parse(raw)
  if s.count > 0 then apply(s) end
end

function Update()
  ReadSample()
  return lastUsage
end
