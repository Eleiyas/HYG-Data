local base = require("UI/CommonUI/Filter/CommonFilterItemBase")
local M = G.Class("CommonFilterSizeListItem", base)

function M:init()
  base.init(self)
  self._stars = {}
end

function M:on_refresh(item_data)
  base.on_refresh(self, item_data)
  local extra_count = (item_data.star or item_data.key or 1) - 1
  local star_parent = self._obj_item_star.transform.parent
  for i = 1, extra_count do
    if self._stars[i] == nil then
      self._stars[i] = GameObject.Instantiate(self._obj_item_star, star_parent)
    end
    UIUtil.set_active(self._stars[i], true)
  end
  for i = extra_count + 1, #self._stars do
    UIUtil.set_active(self._stars[i], false)
  end
end

return M
