local cachePath = nil

local function applyMap(map)
  local baseUrl = map['base_url'] or ''
  SKIN:Bang('!SetVariable', 'JiraBaseUrl', baseUrl)
  SKIN:Bang('!SetVariable', 'JiraStatus', map['status'] or 'OFFLINE')
  SKIN:Bang('!SetVariable', 'JiraTotal', map['total'] or '0')
  SKIN:Bang('!SetVariable', 'JiraUpdated', map['updated'] or '--:--')
  for i = 1, 5 do
    local k = map['j' .. i .. '_key'] or ''
    local s = map['j' .. i .. '_sum'] or ''
    local st = map['j' .. i .. '_status'] or ''
    local u = map['j' .. i .. '_url'] or baseUrl
    local label = (k ~= '' and (k .. ' · ' .. s)) or ''
    SKIN:Bang('!SetVariable', 'J' .. i .. 'Label', label)
    SKIN:Bang('!SetVariable', 'J' .. i .. 'Status', st)
    SKIN:Bang('!SetVariable', 'J' .. i .. 'Url', u)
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
  cachePath = SKIN:GetVariable('JiraCachePath', '')
  ReadCache()
end

function Update()
  SKIN:Bang('!CommandMeasure', 'MeasureFetchJira', 'Run')
  ReadCache()
  return SKIN:GetVariable('JiraTotal', '0')
end
