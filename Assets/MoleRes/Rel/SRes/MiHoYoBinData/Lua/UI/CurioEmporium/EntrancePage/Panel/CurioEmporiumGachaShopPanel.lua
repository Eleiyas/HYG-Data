local base = require("UI/CurioEmporium/EntrancePage/Panel/CurioEmporiumEntranceHotSalePanel")
local M = G.Class("CurioEmporiumGachaShopPanel", base)

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CurioEmporium/CurioEmporiumDirectSalePanel"
  self._filter_func_type = curio_emporium_module.entrance_tag_type.gacha
end

return M
