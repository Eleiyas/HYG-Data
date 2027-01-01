local M = G.Class("MuseumChooseLivingthingItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._creature_id = nil
  self._on_click = nil
end

function M:on_create()
  base.on_create(self)
  self._btn_item = UIUtil.find_cmpt(self.trans, nil, typeof(ButtonEx))
  if not_null(self._btn_item) then
    self:bind_callback(self._btn_item, pack(self, M._on_btn_item))
  end
end

function M:_on_btn_item()
  if self._on_click then
    self._on_click(self._creature_id)
  end
end

function M:_refresh_codex_info()
  local codex_data = codex_module:get_data_by_id(self._creature_id)
  local sub_type_ctrl = not is_null(codex_data) and codex_module:get_sub_type_controller(codex_data.Type, codex_data.SubType) or nil
  UIUtil.set_text(self._txt_group_name, not is_null(codex_data) and codex_module:get_sub_type_display_name(codex_data.SubType) or "")
  if sub_type_ctrl == nil then
    UIUtil.set_text(self._txt_progress, "")
    UIUtil.set_text(self._txt_id, "")
    return
  end
  UIUtil.set_text(self._txt_progress, string.format("%d/%d", sub_type_ctrl:get_unlocked_item_count(), sub_type_ctrl:get_item_count()))
  local _, sequence = sub_type_ctrl:get_group_sequence_by_id(self._creature_id)
  UIUtil.set_text(self._txt_id, 0 < sequence and string.format("%03d", sequence) or "")
end

function M:refresh(item_data)
  self._creature_id = item_data.creature_id
  self._on_click = item_data.on_click
  UIUtil.set_image(self._img_item_icon, item_module:get_item_big_icon(self._creature_id), self:get_load_proxy())
  self:_refresh_codex_info()
  self:set_select(false)
end

function M:set_select(is_select)
  if not_null(self._btn_item) then
    self._btn_item:SetSelect(is_select == true)
  end
end

function M:get_creature_id()
  return self._creature_id
end

return M
