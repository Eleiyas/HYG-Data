local M = G.Class("SceneActivityBlankPage", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/SceneActivityBlankPage"
  self.config.type = EUIType.Page
end

function M:on_enable()
  base.on_enable(self)
  if self._extra_data ~= nil and self._extra_data.onShow ~= nil then
    self._extra_data:onShow()
    self._extra_data.onShow = nil
  end
end

return M
