local cachePath = nil

local function applyMap(map)
  local baseUrl = map['base_url'] or ''
  SKIN:Bang('!SetVariable', 'ConfBaseUrl', baseUrl)
  SKIN:Bang('!SetVariable', 'ConfStatus', map['status'] or 'OFFLINE')
  SKIN:Bang('!SetVariable', 'ConfCount', map['count'] or '0')
  SKIN:Bang('!SetVariable', 'ConfUpdated', map['updated'] or '--:--')
  for i = 1, 5 do
    SKIN:Bang('!SetVariable', 'C' .. i .. 'Title', map['c' .. i .. '_title'] or '')
    SKIN:Bang('!SetVariable', 'C' .. i .. 'Space', map['c' .. i .. '_space'] or '')
    SKIN:Bang('!SetVariable', 'C' .. i .. 'Url', map['c' .. i .. '_url'] or baseUrl)
  end
  SKIN:Bang('!UpdateMeter', '*')
  SKIN:Bang('!Redraw')
end

function ReadCache()
  local map = ReadKeyValues(cachePath)
  if map then applyMap(map) end
end

function Initialize()
  dofile(SKIN:GetVariable('@') .. 'Scripts\\cache.lua')
  cachePath = SKIN:GetVariable('ConfCachePath', '')
  ReadCache()
end

function Update()
  SKIN:Bang('!CommandMeasure', 'MeasureFetchConf', 'Run')
  ReadCache()
  return SKIN:GetVariable('ConfCount', '0')
end
