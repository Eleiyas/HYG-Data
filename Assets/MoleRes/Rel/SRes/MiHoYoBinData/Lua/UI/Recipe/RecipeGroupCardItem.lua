local M = G.Class("RecipeGroupCardItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  local extra_data = self:get_extra_data() or {}
  self._on_click = extra_data.on_click
  self:bind_callback(self._btn_item, pack(self, M._on_btn_item_click))
end

function M:set_data(group_id, index)
  self.group_id = group_id
  self.index = index
  local group_cfg = recipe_module:get_group_cfg_by_id(group_id)
  if is_null(group_cfg) then
    Logger.LogError("RecipeGroupCardItem:set_data group cfg nil, group_id=" .. tostring(group_id))
    return
  end
  local cur_num = #(recipe_module:get_has_recipe_ids_by_group_id(group_id) or {})
  local max_num = #(recipe_module:get_recipe_cfg_ids_by_group_id(group_id) or {})
  UIUtil.set_image(self._img_pic, group_cfg.lockedpath, self:get_load_proxy())
  UIUtil.set_text(self._txt_name, group_cfg.name)
  UIUtil.set_text(self._txt_num, string.format("%s/%s", cur_num, max_num))
end

function M:_on_btn_item_click()
  if self._on_click then
    self._on_click(self)
  end
end

return M
