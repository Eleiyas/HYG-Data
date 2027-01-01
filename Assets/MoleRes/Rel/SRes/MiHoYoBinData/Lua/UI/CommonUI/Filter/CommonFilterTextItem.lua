local base = require("UI/CommonUI/Filter/CommonFilterItemBase")
local M = G.Class("CommonFilterTextItem", base)

function M:on_refresh(item_data)
  base.on_refresh(self, item_data)
  if string.is_valid(item_data.label_text_id) then
    UIUtil.set_text_by_id(self._txt, item_data.label_text_id)
  else
    UIUtil.set_text(self._txt, item_data.label or "")
  end
end

return M
