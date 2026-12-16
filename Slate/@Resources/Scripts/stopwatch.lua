local elapsed = 0
local startedClock = nil
local running = false
local lapCount = 0
local lastKick = 0
-- shortcut: os.clock() is C clock(), a 32-bit ms count since Rainmeter started; after ~24.8 days of
-- Rainmeter uptime it returns -1 and the stopwatch stops counting. Restart Rainmeter if it ever does.

local function formatTime(sec)
  local totalCentis = math.floor(sec * 100 + 0.5)
  local cs = totalCentis % 100
  local totalSec = math.floor(totalCentis / 100)
  local h = math.floor(totalSec / 3600)
  local m = math.floor((totalSec % 3600) / 60)
  local s = totalSec % 60
  if h > 0 then
    return string.format('%02d:%02d:%02d.%02d', h, m, s, cs)
  end
  return string.format('%02d:%02d.%02d', m, s, cs)
end

local function currentSeconds()
  if running and startedClock then
    return elapsed + math.max(0, os.clock() - startedClock)
  end
  return elapsed
end

local function syncUI(status)
  local sec = currentSeconds()
  local pct = math.floor(((sec % 60) / 60) * 100 + 0.5)
  SKIN:Bang('!CommandMeasure', 'MeasureTick', running and 'Execute 1' or 'Stop 1')
  SKIN:Bang('!SetVariable', 'StopwatchStatus', status)
  SKIN:Bang('!SetVariable', 'StopwatchPct', tostring(pct))
  SKIN:Bang('!SetVariable', 'StopwatchIcon', running and 'Pause.png' or 'Play.png')
  SKIN:Bang('!UpdateMeter', '*')
  SKIN:Bang('!Redraw')
end

function Initialize()
  SKIN:Bang('!SetVariable', 'StopwatchSub', 'Lap  --:--.--')
  syncUI('READY')
end

function Update()
  local sec = currentSeconds()
  if running then
    -- Keep the 100 ms tick alive, once a second only: Tick itself calls this Update every 100 ms
    if os.time() ~= lastKick then
      lastKick = os.time()
      SKIN:Bang('!CommandMeasure', 'MeasureTick', 'Execute 1')
    end
    local pct = math.floor(((sec % 60) / 60) * 100 + 0.5)
    SKIN:Bang('!SetVariable', 'StopwatchPct', tostring(pct))
  end
  return formatTime(sec)
end

function Toggle()
  if running then
    elapsed = currentSeconds()
    startedClock = nil
    running = false
    syncUI('PAUSED')
  else
    startedClock = os.clock()
    running = true
    syncUI('RUNNING')
  end
end

function Lap()
  local sec = currentSeconds()
  if sec <= 0 then return end
  lapCount = lapCount + 1
  SKIN:Bang('!SetVariable', 'StopwatchSub', string.format('Lap %d  ·  %s', lapCount, formatTime(sec)))
  SKIN:Bang('!UpdateMeter', 'MeterSub')
  SKIN:Bang('!Redraw')
end

function Reset()
  running = false
  startedClock = nil
  elapsed = 0
  lapCount = 0
  SKIN:Bang('!SetVariable', 'StopwatchSub', 'Lap  --:--.--')
  SKIN:Bang('!UpdateMeasure', 'MeasureStopwatch')
  syncUI('READY')
end
