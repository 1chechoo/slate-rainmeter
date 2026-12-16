local cachePath = nil
local tick = 0

local function applyMap(map)
  local status = map['status'] or 'OFFLINE'
  local leftPct = tonumber(map['left_pct'] or '0') or 0
  local used = map['used'] or '0'
  local total = map['total'] or '0'
  local rem = map['rem'] or '0'
  local plan = map['plan'] or 'BUSINESS'
  local resetDays = map['reset_days'] or '--'
  local updated = map['updated'] or '--:--'

  SKIN:Bang('!SetVariable', 'CopilotStatus', status)
  SKIN:Bang('!SetVariable', 'CopilotLeftPct', string.format('%.1f', leftPct))
  SKIN:Bang('!SetVariable', 'CopilotUsed', used)
  SKIN:Bang('!SetVariable', 'CopilotTotal', total)
  SKIN:Bang('!SetVariable', 'CopilotRem', rem)
  SKIN:Bang('!SetVariable', 'CopilotPlan', plan)
  SKIN:Bang('!SetVariable', 'CopilotReset', resetDays)
  SKIN:Bang('!SetVariable', 'CopilotUpdated', updated)
  SKIN:Bang('!UpdateMeter', '*')
  SKIN:Bang('!Redraw')
end

function ReadCache()
  local map = ReadKeyValues(cachePath)
  if map then applyMap(map) end
end

function Initialize()
  dofile(SKIN:GetVariable('@') .. 'Scripts\\cache.lua')
  cachePath = SKIN:GetVariable('CopilotCachePath', '')
  ReadCache()
end

function Update()
  tick = tick + 1
  if tick % 15 == 0 then
    SKIN:Bang('!CommandMeasure', 'MeasureFetchCopilot', 'Run')
  end
  ReadCache()
  return SKIN:GetVariable('CopilotLeftPct', '0.0')
end
