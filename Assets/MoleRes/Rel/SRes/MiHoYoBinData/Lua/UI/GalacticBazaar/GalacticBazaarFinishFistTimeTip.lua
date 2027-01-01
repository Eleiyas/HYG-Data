local M = G.Class("GalacticBazaarFinishFistTimeTip", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/GalacticBazaarFinishFistTimeTip"
  self.config.type = EUIType.Tip
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self._auto_hide_tween = DOTween.Sequence()
  self._auto_hide_tween:AppendInterval(5)
  self._auto_hide_tween:AppendCallback(function()
    self._auto_hide_tween = nil
    self:change_state(EUIState.Hide)
  end)
end

function M:on_disable()
  if self._auto_hide_tween then
    self._auto_hide_tween:Kill(false)
    self._auto_hide_tween = nil
  end
  base.on_disable(self)
end

return M
