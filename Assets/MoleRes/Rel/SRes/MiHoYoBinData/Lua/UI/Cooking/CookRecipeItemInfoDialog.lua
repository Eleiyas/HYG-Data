local M = G.Class("CookRecipeItemInfoDialog", "UI/Item/ItemInfoDialog")
local base = G.ItemInfoDialog

function M:_refresh_data()
  if not base._refresh_data(self) then
    return false
  end
  self._is_learned = self:get_extra_data().is_learned
  return true
end

function M:_refresh_tag_style_ui()
  base._refresh_tag_style_ui(self)
  if not self._is_learned then
    UIUtil.set_active(self._trans_tag_style_parent, false)
  end
end

return M
