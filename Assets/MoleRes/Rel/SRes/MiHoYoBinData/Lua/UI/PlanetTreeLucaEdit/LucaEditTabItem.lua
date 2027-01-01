local M = G.Class("LucaEditTabItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._category_id = 0
end

function M:on_create()
  base.on_create(self)
end

function M:refresh(category_id)
  self._category_id = category_id or 0
  local cfg = luca_edit_module:get_category_cfg(self._category_id)
  if cfg == nil then
    self:set_active(false)
    return
  end
  self:set_active(true)
  if string.is_valid(cfg.lukacategoryicon) then
    UIUtil.set_image(self._img_select_icon, cfg.lukacategoryicon, self:get_load_proxy())
    UIUtil.set_image(self._img_unselect_icon, cfg.lukacategoryicon, self:get_load_proxy())
  end
  self:refresh_red_dot()
  self:refresh_selected_num()
end

function M:refresh_red_dot()
  local has_new = luca_edit_module:has_new_in_category(self._category_id)
  self._red_point:ShowRedPoint(has_new and RedPointType.NewRp or RedPointType.None)
end

function M:refresh_selected_num()
  local num = luca_edit_module:get_editing_equipped_count_in_category(self._category_id)
  UIUtil.set_active(self._trans_luca_selected_num, 0 < num)
  if 0 < num then
    UIUtil.set_text(self._txt_luca_selected_num, tostring(num))
  end
end

function M:get_tog()
  return self._tog
end

function M:get_category_id()
  return self._category_id
end

function M:set_selected(selected, notify)
  if notify then
    self._tog.isOn = selected
  else
    self._tog.isOnValue = selected
  end
end

return M
