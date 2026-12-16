local cachePath = nil
local tick = 0

local function applyValues(map)
  local status = map['status'] or 'IDLE'
  local month = map['month'] or '--'
  local day = map['day'] or '--'
  local period = map['period'] or '--'
  local opusPct = tonumber(map['opus_pct'] or '0') or 0
  local sonnetPct = tonumber(map['sonnet_pct'] or '0') or 0
  local haikuPct = tonumber(map['haiku_pct'] or '0') or 0
  local opusTurns = map['opus_turns'] or '0'
  local sonnetTurns = map['sonnet_turns'] or '0'
  local haikuTurns = map['haiku_turns'] or '0'
  local finopsUrl = map['finops_url'] or ''
  local updated = map['updated'] or '--:--'

  SKIN:Bang('!SetVariable', 'CostStatus', status)
  SKIN:Bang('!SetVariable', 'CostMonth', month)
  SKIN:Bang('!SetVariable', 'CostDay', day)
  SKIN:Bang('!SetVariable', 'CostPeriod', period)
  SKIN:Bang('!SetVariable', 'OpusPct', string.format('%.1f', opusPct))
  SKIN:Bang('!SetVariable', 'SonnetPct', string.format('%.1f', sonnetPct))
  SKIN:Bang('!SetVariable', 'HaikuPct', string.format('%.1f', haikuPct))
  SKIN:Bang('!SetVariable', 'OpusTurns', opusTurns)
  SKIN:Bang('!SetVariable', 'SonnetTurns', sonnetTurns)
  SKIN:Bang('!SetVariable', 'HaikuTurns', haikuTurns)
  SKIN:Bang('!SetVariable', 'FinOpsUrl', finopsUrl)
  SKIN:Bang('!SetVariable', 'CostUpdated', updated)
  SKIN:Bang('!UpdateMeter', '*')
  SKIN:Bang('!Redraw')
end

function ReadCache()
  local map = ReadKeyValues(cachePath)
  if map then applyValues(map) end
end

function Initialize()
  dofile(SKIN:GetVariable('@') .. 'Scripts\\cache.lua')
  cachePath = SKIN:GetVariable('CostCachePath', '')
  ReadCache()
end

function Update()
  tick = tick + 1
  if tick % 15 == 0 then
    SKIN:Bang('!CommandMeasure', 'MeasureFetchCost', 'Run')
  end
  ReadCache()
  return SKIN:GetVariable('CostMonth', '--')
end
