local M = G.Class("MuseumCodexInfoPageTipDialog", G.UIWindow)
local base = G.UIWindow
local auto_close_duration = 3.0

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Museum/UI_Museum_CodexInfoPageTipDialog"
  self.config.type = EUIType.Info
  self.config.input_penetrate = true
end

function M:on_enable()
  base.on_enable(self)
  CoolDownManagerIns:unregister(self)
  CoolDownManagerIns:register(self, auto_close_duration, function()
    self:close_self()
  end)
end

function M:on_disable()
  base.on_disable(self)
  CoolDownManagerIns:unregister(self)
end

return M
