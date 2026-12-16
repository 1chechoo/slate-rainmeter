-- GPU card for any vendor: NVIDIA, AMD, Intel, Qualcomm, virtual adapters.
-- Load and memory come from gpu_sampler.ps1 (Windows GPU counters, the same numbers as Task Manager), which
-- MeasureGPUSampler keeps running and which rewrites a small file every 3 s; Update reads it.
-- The adapter name, VRAM size, vendor and LUID come from HKLM\SOFTWARE\Microsoft\DirectX, read by the sampler too:
-- Rainmeter's Lua has no io.popen and no registry access, so it cannot read them itself.
local VENDORS = { [0x10DE] = 'NVIDIA', [0x1002] = 'AMD', [0x1022] = 'AMD', [0x8086] = 'Intel' }
-- Below this much dedicated memory the adapter is integrated and really works out of shared system RAM
local INTEGRATED_BELOW = 1024 * 1048576

local cachePath = ''
local lastRaw = nil
local targetLuid = nil     -- 'XXXXXXXX_XXXXXXXX' (hex, upper case) of the adapter shown
local target = nil         -- its registry entry, when known
local lastUsage = 0

-- Every real adapter in the registry ("A" lines of the sampler's file). Entries of GPUs that were removed stay
-- there forever, so the choice is checked against the live counters.
local adapters = {}
local function luidOf(a) return a.luid end
local function parseAdapters(text)
  adapters = {}
  for vendor, vram, shared, luid, name in text:gmatch('A (%d+) (%d+) (%d+) (%x+_%x+) ([^\r\n]+)') do
    adapters[#adapters + 1] = { vendor = tonumber(vendor), vram = tonumber(vram), shared = tonumber(shared), luid = luid:upper(), desc = name }
  end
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
  SKIN:Bang('!SetVariable', 'GPUVRAMUsedBytes', '0')
  -- Name, icon and sizes are published when the first sample arrives (the sampler needs a second or two)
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
  if #adapters == 0 then
    parseAdapters(raw)
    local a = bestAdapter()
    targetLuid = a and luidOf(a)
    publish(a)
  end
  local s = parse(raw)
  if s.count > 0 then apply(s) end
end

function Update()
  ReadSample()
  return lastUsage
end
