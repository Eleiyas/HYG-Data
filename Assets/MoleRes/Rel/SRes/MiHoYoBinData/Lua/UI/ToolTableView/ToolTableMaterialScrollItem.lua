local M = G.Class("ToolTableMaterialScrollItem", G.UIBase)
local base = G.UIBase

function M:on_create()
  base.on_create(self)
  self._img_icon = UIUtil.find_image(self.trans, "Icon/Pic")
  self._txt_name = UIUtil.find_text(self.trans, "Name")
  self._txt_num_r = UIUtil.find_text(self.trans, "Num_R")
  self._txt_num_l = UIUtil.find_text(self.trans, "Num_R/Num_L")
  self._btn_item = UIUtil.find_button_ex(self.trans)
  if not_null(self._btn_item) then
    self:bind_callback(self._btn_item, pack(self, M._on_btn_item_click))
  end
end

function M:_on_btn_item_click()
  if self._data == nil or self._data.is_tag then
    return
  end
  local item_id = self._data.item_id
  if item_id == nil or item_id <= 0 then
    return
  end
  item_module:open_item_info_dialog(item_id, self._data.has_num)
end

function M:set_load_proxy(load_proxy)
  self._load_proxy = load_proxy
end

function M:refresh(make_num)
  self._data = self:get_extra_data()
  if self._data then
    self:set_active(true)
    if self._data.is_tag then
      local tag = self._data.tag
      local icon_path = TagUtil.get_tag_icon_by_string(tag)
      UIUtil.set_image(self._img_icon, icon_path, self._load_proxy)
      UIUtil.set_text(self._txt_name, TagUtil.get_tag_name_in_game_by_string(tag))
      self:refresh_num(make_num)
    else
      local item_id = self._data.item_id
      local item_cfg = item_module:get_cfg_by_id(item_id)
      item_module:set_item_icon(self._img_icon, nil, item_cfg, nil, self._load_proxy)
      UIUtil.set_text(self._txt_name, item_cfg.name)
      self:refresh_num(make_num)
    end
  end
end

function M:refresh_num(make_num)
  local need_num = self._data.need_num * make_num
  local has_num = self._data.has_num
  local has_num_str
  if need_num > has_num then
    has_num_str = ColorUtil.color_text(ColorUtil.C.tool_table_material_text_red, tostring(has_num))
  else
    has_num_str = ColorUtil.color_text(ColorUtil.C.tool_table_material_text_green, tostring(has_num))
  end
  UIUtil.set_text(self._txt_num_l, has_num_str)
  UIUtil.set_text(self._txt_num_r, "/" .. need_num)
end

return M
