local M = G.Class("PacketBaseWindow", G.UIWindow)
local base = G.UIWindow
local item_option_panel = "UI/CommonUI/ItemOptionPanel"

function M:init()
  base.init(self)
  self.is_show_coin = true
  self.lst_coin_data = nil
  self._coin_panel = nil
  self.item_option_panel = nil
  self.item_detail_panel = nil
  self.is_need_lock_other_item = false
  self.config.input_lock_type = input_lock_type.lock_all
  self.bag_panel_cls_name = "UI/PacketView/CommonBagPanel"
  self.bag_show_type = back_bag_module.bag_show_type.bag
  self.cur_item_select_type = back_bag_module.packet_item_select_type.one_selected
  self.cur_item_select_type_cache = back_bag_module.packet_item_select_type.one_selected
  self.is_move = false
  self.cur_select_item = nil
  self.bag_tog_hide_type = {}
  self._is_close = false
end

function M:on_create()
  base.on_create(self)
  if not is_null(self._rect_item_option) then
    self.item_option_panel = self:add_panel(item_option_panel, self._rect_item_option)
    self.item_option_panel:init_data({
      bag_show_type = self.bag_show_type
    })
  end
end

function M:check_3c_validate()
  local extra_data = self:get_extra_data()
  if not extra_data then
    Logger.LogError("背包基础数据不能为nil")
    return
  end
  if not extra_data.show_mode then
    Logger.LogError("背包show_mode不能为nil")
  end
  return base.check_3c_validate(self)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  if self.item_option_panel then
    self.item_option_panel:hide()
  end
  if self.item_detail_panel then
    self.item_detail_panel:change_state(EUIState.Hide)
  end
  self:refresh()
  self:_refresh_coin_panel()
  CsPacketModuleUtil.SetCurBagShowType(self.bag_show_type)
  self:_request_expired_items()
end

function M:ui_stack_pop_show()
  base.on_enable(self)
  CsPacketModuleUtil.SetCurBagShowType(self.bag_show_type)
end

function M:on_disable()
  base.on_disable(self)
  CsPacketModuleUtil.SetCurBagShowType(back_bag_module.bag_show_type.none)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.update_bag_item_selected_num, function(server_data)
    self:on_update_bag_item_selected_num(server_data)
  end)
  self:add_evt_listener(EventID.onDailyRefresh, function()
    self:_request_expired_items()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Bag, function()
    self:on_input_bag_action()
  end)
end

function M:on_input_bag_action()
  if self._on_btn_close_click then
    self:_on_btn_close_click()
  end
end

function M:close_self()
  base.close_self(self)
end

function M:on_close()
  self._is_close = true
  if self.common_bag_panel then
    self.common_bag_panel:close_self()
  end
  base.on_close(self)
end

function M:_on_btn_enter_move_module_click()
  self.is_move = true
end

function M:_refresh_coin_panel()
  if not self._rect_coin_parent then
    return
  end
  if self._coin_panel == nil then
    self._coin_panel = self:add_panel(back_bag_module.coin_panel_cls, self._rect_coin_parent)
  end
  self._coin_panel:set_coin_data(self.lst_coin_data)
end

function M:refresh()
  self.is_move = false
  self:refresh_data()
  self:refresh_ui()
  self:refresh_coin_data()
end

function M:refresh_data()
  back_bag_module:init_tracking_task_filter_lists()
  self:refresh_common_bag_panel_data()
end

function M:refresh_data_by_back_pack_type(back_pack_type)
  self:refresh_common_bag_panel_data()
end

function M:get_lock_state(item)
  return CsPacketModuleUtil.GetItemDefaultLockStateByBagShowType(item, self.bag_show_type)
end

function M:refresh_ui()
  local extra_data = self:get_extra_data()
  if is_null(extra_data) then
    Logger.LogError("背包基础数据不能为nil")
    return
  end
  self.common_bag_panel:change_state(EUIState.Show)
  self:refresh_btn()
end

function M:refresh_common_bag_panel_data()
  local extra_data = self:get_extra_data()
  if not extra_data then
    Logger.LogError("背包基础数据不能为nil")
    return
  end
  self:clear_all_select_item_data()
  self.common_bag_panel:set_extra_data(extra_data.bag_main_type)
  self.common_bag_panel:set_cur_item_select_type(self.cur_item_select_type)
  self.common_bag_panel:refresh_data(self.bag_show_type)
  self.common_bag_panel:set_focus_cfg_id(extra_data.focus_cfg_id, extra_data.focus_select)
  extra_data.focus_cfg_id = nil
  extra_data.focus_select = nil
end

function M:focus_item_by_cfg_id(cfg_id, is_select)
  if is_null(self.common_bag_panel) then
    return
  end
  self.common_bag_panel:focus_item(cfg_id, is_select)
end

function M:refresh_bag_show_type(new_type)
  if self.bag_show_type == new_type then
    return
  end
  self.bag_show_type = new_type
  if self.item_option_panel then
    self.item_option_panel:init_data({
      bag_show_type = self.bag_show_type
    })
  end
end

function M:refresh_coin_data()
  if self.is_show_coin then
    local coin_types = {
      back_bag_module.coin_type.gold
    }
    self.lst_coin_data = {
      coin_types = coin_types,
      is_auto_update = true,
      coin_anim_time = 0.5
    }
  end
end

function M:refresh_selected_ui(select_item_data)
  self:refresh_detail_panel(select_item_data)
  self:refresh_option_panel(select_item_data)
end

function M:bag_panel_tog_change(cur_tog_type)
end

function M:refresh_detail_panel(select_item_data)
  if self.item_detail_panel then
    if not_null(select_item_data) and not_null(select_item_data.server_data) then
      self.item_detail_panel:change_state(EUIState.Show)
      self.item_detail_panel:show(select_item_data.server_data)
    else
      self.item_detail_panel:change_state(EUIState.Hide)
    end
  end
end

function M:refresh_option_panel(select_item_data)
  if self.item_option_panel == nil then
    return
  end
  if not_null(select_item_data) and not_null(select_item_data.server_data) then
    if self.is_move then
      return
    end
    self.cur_select_item = select_item_data
    self.item_option_panel:show_item_option(select_item_data.server_data)
  else
    self.cur_select_item = nil
    self.item_option_panel:hide()
  end
end

function M:get_max_select_item_num(server_data, cur_num)
  cur_num = cur_num or 0
  if cur_num == 0 then
    cur_num = server_data.Count
  end
  return cur_num
end

function M:subtract_select_item_num(server_data, cur_num)
  return 0
end

function M:get_all_select_item_data()
  return self.common_bag_panel:get_all_select_item_data()
end

function M:clear_all_select_item_data()
  self.common_bag_panel:clear_all_select_item_data()
end

function M:refresh_cur_select_item_num(new_num)
  self.common_bag_panel:refresh_cur_select_item_num(new_num or 0)
end

function M:change_item_num_by_guid(guid, change_num)
  self.common_bag_panel:change_item_num_by_guid(guid, change_num or 0)
end

function M:get_cur_select_item_guid()
  return self.common_bag_panel:get_cur_select_item_guid()
end

function M:get_cur_select_item_num()
  return self.common_bag_panel:get_cur_select_item_num()
end

function M:set_select_item_index(new_index)
  self.common_bag_panel:set_select_item_index(new_index or 0)
end

function M:set_item_select_state(new_index)
  self.common_bag_panel:set_item_select_state(new_index or 0)
end

function M:reload_bag()
  self.common_bag_panel:reload_bag()
end

function M:refresh_btn()
end

function M:on_update_bag_item_selected_num(server_data)
end

function M:get_item_select_num_by_guid(guid)
  if self.common_bag_panel then
    return self.common_bag_panel:get_item_select_num_by_guid(guid)
  end
  return 0
end

function M:select_next_item()
  self.common_bag_panel:select_next_item()
end

function M:grid_scroller_refresh_current()
  self.common_bag_panel:grid_scroller_refresh_current()
end

function M:exit_move_module()
end

function M:get_replace_item_guid()
  return 0
end

function M:_request_expired_items()
  CsPacketModuleUtil.RequestGetExpiredItemsByTags()
end

return M
