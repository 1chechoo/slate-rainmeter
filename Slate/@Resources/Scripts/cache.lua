-- Shared by the Work cards (loaded with dofile from their Initialize).
-- Reads the key=value cache a fetch_*.ps1 wrote. Returns nil when the file is missing, empty or unchanged.
local last = {}

function ReadKeyValues(path)
  if not path or path == '' then return nil end
  local f = io.open(path, 'r')
  if not f then return nil end
  local raw = f:read('*a') or ''
  f:close()
  if raw == '' or raw == last[path] then return nil end
  last[path] = raw

  local map = {}
  for line in raw:gmatch('[^\r\n]+') do
    line = line:gsub('^\239\187\191', '')
    local k, v = line:match('^([^=]+)=(.*)$')
    if k and v then map[k] = v end
  end
  return map
end
