local M = G.Class("ReplacePacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/ReplacePacketPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self._is_send = false
  self.bag_show_type = back_bag_module.bag_show_type.replace_bag
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._item_num_panel = self:add_panel(item_module.item_num_panel_cls_name, self._rect_item_num_panel)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.ReplaceAndDropTheItemSucceed, function()
    self:set_select_item_index(0)
    local event_value = back_bag_module:get_replace_item_type()
    back_bag_module:set_replace_item_type(back_bag_module.replace_item_type.none)
    self:close_self()
    EventCenter.Broadcast(EventID.Performance.OnReplaceBagEnd, event_value)
  end)
  self:add_evt_listener(EventID.LuaUpdateDepotData, function(change_data)
    self:close_self()
    EventCenter.Broadcast(EventID.Performance.OnReplaceBagEnd, back_bag_module.replace_item_type.move_to_warehouse)
  end)
  self:add_lua_listener(lua_event_module.event_type.close_item_num_dialog, function(is_close)
    if not is_close then
      self.item_option_panel:show_item_option(self._cur_select_item.server_data)
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.open_item_num_dialog, function()
    self.item_option_panel:hide()
  end)
  self:add_lua_listener(lua_event_module.event_type.hide_packet_page, function()
    self:_on_btn_close_click()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  if not back_bag_module:check_replace_item_type(back_bag_module.replace_item_type.none) and not back_bag_module:check_replace_item_type(back_bag_module.replace_item_type.release) then
    return
  end
  self._is_close = true
  self:close_self()
  EventCenter.Broadcast(EventID.Performance.OnReplaceBagEnd, back_bag_module:get_replace_item_type())
  back_bag_module:set_replace_item_type(back_bag_module.replace_item_type.none)
end

function M:refresh()
  self:_refresh_unlock_tog_type()
  self.cur_item_select_type = back_bag_module.packet_item_select_type.one_selected
  self._item_num_panel:hide()
  self._is_send = false
  base.refresh(self)
end

function M:refresh_data()
  base.refresh_data(self)
end

function M:refresh_ui()
  base.refresh_ui(self)
end

function M:get_lock_state(item)
  local options = list_to_table(CsGameplayUtilitiesUtil.GetItemOptions(item, self.bag_show_type))
  return base.get_lock_state(self, item) or #options <= 0
end

function M:exit_move_module()
  base.exit_move_module(self)
  self._item_num_panel:hide()
end

function M:on_update_bag_item_selected_num(server_data)
  base.on_update_bag_item_selected_num(self, server_data)
  if is_null(server_data) then
    return
  end
  if self:get_cur_select_item_guid() <= 0 then
    self._item_num_panel:hide()
    return
  end
  if server_data.GUID ~= self:get_cur_select_item_guid() then
    return
  end
  local cur_num = self:get_cur_select_item_num()
  if cur_num <= 0 then
    self._item_num_panel:hide()
    return
  end
  self._item_num_panel:show({
    price = 0,
    cur_num = cur_num,
    max_num = server_data.Count,
    server_data = server_data,
    num_change_callback = function(new_num)
      self:refresh_cur_select_item_num(new_num)
    end
  })
end

function M:get_replace_item_guid()
  local item = array_to_table(CsPacketModuleUtil.GeTemporaryBagItems() or {})[1]
  if is_null(item) then
    return 0
  end
  return item.GUID
end

function M:_refresh_unlock_tog_type()
  if CsSocialModuleUtil.IsSelfInGather() then
  else
    local item = back_bag_module:get_temporary_bag_item()
    if not is_null(item) then
    else
    end
  end
end

return M
