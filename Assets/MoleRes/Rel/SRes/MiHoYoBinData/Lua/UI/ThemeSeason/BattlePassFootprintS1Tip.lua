local M = G.Class("BattlePassFootprintS1Tip", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI
local AUTO_CLOSE_DURATION = 2

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/BattlePass/BattlePass_FootprintS1Tip"
  self._show_time = 0
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._show_time = AUTO_CLOSE_DURATION
end

function M:on_disable()
  self._show_time = 0
  base.on_disable(self)
end

function M:update(delta_time)
  base.update(self, delta_time)
  if self._show_time > 0 then
    self._show_time = self._show_time - delta_time
  end
  if self._show_time <= 0 and not self._is_close then
    self:_close()
  end
end

function M:_close()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
end

return M
