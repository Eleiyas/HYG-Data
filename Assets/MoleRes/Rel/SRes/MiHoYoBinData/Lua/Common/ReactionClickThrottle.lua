local M = {}
local INTERVAL = 0.16
local _last

function M.blocked()
  local now = Time.realtimeSinceStartup
  return _last ~= nil and now - _last < INTERVAL
end

function M.mark()
  _last = Time.realtimeSinceStartup
end

return M
