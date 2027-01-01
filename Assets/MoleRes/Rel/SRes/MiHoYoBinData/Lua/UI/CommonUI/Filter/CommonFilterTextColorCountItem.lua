local base = require("UI/CommonUI/Filter/CommonFilterTextCountItem")
local M = G.Class("CommonFilterTextColorCountItem", base)

function M:on_refresh(item_data)
  base.on_refresh(self, item_data)
  if string.is_valid(item_data.icon_path) then
    UIUtil.set_image(self._img_icon, item_data.icon_path, self:get_load_proxy())
  end
  if item_data.color ~= nil then
    UIUtil.set_image_color(self._img_icon, item_data.color)
  end
end

return M
