local cachePath = nil
local tick = 0

local function applyMap(map)
  local function hidden(key)
    return map[key] == '1' and '0' or '1'
  end
  SKIN:Bang('!SetVariable', 'BTActiveCount', map['active_count'] or '0')
  SKIN:Bang('!SetVariable', 'HSName', map['hs_name'] or 'Headset')
  SKIN:Bang('!SetVariable', 'HSBat', map['hs_bat'] or '0')
  SKIN:Bang('!SetVariable', 'HSCharging', map['hs_charging'] or '0')
  SKIN:Bang('!SetVariable', 'HSChargingHidden', hidden('hs_charging'))
  SKIN:Bang('!SetVariable', 'KBName', map['kb_name'] or 'Keyboard')
  SKIN:Bang('!SetVariable', 'KBBat', map['kb_bat'] or '0')
  SKIN:Bang('!SetVariable', 'KBCharging', map['kb_charging'] or '0')
  SKIN:Bang('!SetVariable', 'KBChargingHidden', hidden('kb_charging'))
  SKIN:Bang('!SetVariable', 'MSName', map['ms_name'] or 'Mouse')
  SKIN:Bang('!SetVariable', 'MSBat', map['ms_bat'] or '0')
  SKIN:Bang('!SetVariable', 'MSCharging', map['ms_charging'] or '0')
  SKIN:Bang('!SetVariable', 'MSChargingHidden', hidden('ms_charging'))
  SKIN:Bang('!UpdateMeter', '*')
  SKIN:Bang('!Redraw')
end

function ReadCache()
  local map = ReadKeyValues(cachePath)
  if map then applyMap(map) end
end

function Initialize()
  dofile(SKIN:GetVariable('@') .. 'Scripts\\cache.lua')
  cachePath = SKIN:GetVariable('BTCachePath', '')
  ReadCache()
end

function Update()
  tick = tick + 1
  if tick % 2 == 0 then
    SKIN:Bang('!CommandMeasure', 'MeasureFetchBT', 'Run')
  end
  ReadCache()
  return SKIN:GetVariable('BTActiveCount', '0')
end
