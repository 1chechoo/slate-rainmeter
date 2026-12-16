local cachePath = nil

local function applyMap(map)
  local mailState = map['olk_mail_state'] or '0 new mail'
  local upcomingCnt = map['upcoming_count'] or '0'
  local updated = map['updated'] or '--:--'

  SKIN:Bang('!SetVariable', 'MailState', mailState)
  SKIN:Bang('!SetVariable', 'UpcomingCount', upcomingCnt)
  SKIN:Bang('!SetVariable', 'CommsUpdated', updated)
  for i = 1, 8 do
    SKIN:Bang('!SetVariable', 'M' .. i .. 'Time', map['m' .. i .. '_time'] or '')
    SKIN:Bang('!SetVariable', 'M' .. i .. 'Title', map['m' .. i .. '_title'] or '')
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
  cachePath = SKIN:GetVariable('CommsCachePath', '')
  ReadCache()
end

function Update()
  SKIN:Bang('!CommandMeasure', 'MeasureFetchComms', 'Run')
  ReadCache()
  return SKIN:GetVariable('UpcomingCount', '0')
end
