local M = G.Class("FertilizerBlendBagPanel", "UI/PacketView/CommonBagPanel")
local base = G.CommonBagPanel

function M:init()
  base.init(self)
  self._last_select_index = 0
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_fertilizer_blend_bag_slot_changed, function()
    self:_refresh_unconfirmed_selections()
    self:_clear_select_state_if_removed()
    self:refresh_bag()
  end)
end

function M:init_filter_info()
  if self.tbl_bag_show_filter_info[self.cur_tog_type] == nil then
    local tab_info = CsPacketModuleUtil.GetPacketTabInfoByIndex(self._bag_show_type, self.cur_tog_type - 1)
    if not is_null(tab_info) and not is_null(tab_info.EnsureFilterInitialized) then
      tab_info:EnsureFilterInitialized()
    end
  end
  return base.init_filter_info(self)
end

function M:tog_change()
  self:_refresh_unconfirmed_selections()
  self.holder:refresh_fertilizer_blend_ui()
  self._last_select_index = 0
  base.tog_change(self)
end

function M:on_confirm_select_btn_click()
  self:_refresh_unconfirmed_selections()
  self:refresh_bag()
end

function M:_select_item(index, by_click, is_force_refresh)
  self:_refresh_unconfirmed_selections()
  base._select_item(self, index, by_click, is_force_refresh)
  if self._last_select_index > 0 then
    local cls, cls_data = self:_get_item_cls_and_data_by_index(self._last_select_index)
    if not is_null(cls_data) and not is_null(cls_data.server_data) then
      if self._tbl_cur_multi_stack[cls_data.server_data.StackGuid] ~= nil then
        cls:set_cur_num_txt(self._tbl_cur_multi_stack[cls_data.server_data.StackGuid])
        cls:refresh()
      end
      self.holder:refresh_slot_ui()
    end
  end
  self._last_select_index = index
end

function M:_refresh_unconfirmed_selections()
  local last_stack = self._tbl_cur_multi_stack or {}
  self._tbl_cur_multi_stack = {}
  local all_selected = fertilizer_blend_module:get_all_selected_items()
  if all_selected then
    for stack_guid, data in pairs(all_selected) do
      self._tbl_cur_multi_stack[stack_guid] = data.num
    end
  end
  for stack_guid, _ in pairs(last_stack) do
    if self._tbl_cur_multi_stack[stack_guid] == nil then
      back_bag_module:set_select_stack(stack_guid, nil)
    end
  end
end

function M:_clear_select_state_if_removed()
  local cur_guid = self:get_cur_select_item_guid()
  if 0 < cur_guid and self._tbl_cur_multi_stack[cur_guid] == nil then
    self:set_select_item_index(0)
    self._last_select_index = 0
  end
end

return M
