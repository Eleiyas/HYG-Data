local M = G.Class("RequestTimeoutGuard")
local DEFAULT_TIMEOUT = 3
local TIP_INTERVAL = 1
local DEFAULT_TIP_TEXT_ID = ""

function M:__ctor(timeout)
  self._timeout = timeout or DEFAULT_TIMEOUT
  self._pending = false
  self._tip_time = 0
  self._gen = 0
end

function M:handle_click(tip_text_id)
  if not self._pending then
    return true
  end
  local now = CS.UnityEngine.Time.realtimeSinceStartup
  if now - self._tip_time >= TIP_INTERVAL then
    self._tip_time = now
    local text_id = tip_text_id or DEFAULT_TIP_TEXT_ID
    if string.is_valid(text_id) then
      UIUtil.show_tips_by_text_id(text_id)
    end
  end
  return false
end

function M:begin()
  if self._pending then
    return self._gen
  end
  self._pending = true
  self._tip_time = 0
  self._gen = self._gen + 1
  local gen = self._gen
  local timeout = self._timeout
  self._timer_id = CsTimerManagerUtil.StartTimer(timeout, function()
    if self._pending and self._gen == gen then
      self._pending = false
      self._timer_id = nil
    end
  end)
  return gen
end

function M:finish(gen)
  if gen ~= nil and gen ~= self._gen then
    return
  end
  self._pending = false
  self._gen = self._gen + 1
  if self._timer_id then
    CsTimerManagerUtil.StopTimer(self._timer_id)
    self._timer_id = nil
  end
end

function M:cancel()
  self._pending = false
  self._gen = self._gen + 1
  if self._timer_id then
    CsTimerManagerUtil.StopTimer(self._timer_id)
    self._timer_id = nil
  end
end

function M:__delete()
  self:cancel()
end

return M
