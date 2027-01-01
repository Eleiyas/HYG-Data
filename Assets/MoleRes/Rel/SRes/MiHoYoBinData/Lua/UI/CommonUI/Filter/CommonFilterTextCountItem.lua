local base = require("UI/CommonUI/Filter/CommonFilterTextItem")
local M = G.Class("CommonFilterTextCountItem", base)

function M:on_refresh(item_data)
  base.on_refresh(self, item_data)
  UIUtil.set_text(self._txt_num, tostring(item_data.count or 0))
end

return M
