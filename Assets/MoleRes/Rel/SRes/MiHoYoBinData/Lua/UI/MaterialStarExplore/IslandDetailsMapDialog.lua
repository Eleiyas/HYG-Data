local SUPER_CLS = "UI/MaterialStarExplore/IslandDetailsPanel"
local M = G.Class("IslandDetailsMapDialog", SUPER_CLS)
local base = require(SUPER_CLS)

function M:init()
  base.init(self)
  self.config.type = EUIType.Dialog
end

function M:set_close_callback(callback)
  self._on_close_callback = callback
end

function M:on_close()
  base.on_close(self)
  if self._on_close_callback ~= nil then
    self._on_close_callback()
  end
end

return M
