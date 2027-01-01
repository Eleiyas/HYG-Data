local M = G.Class("NewPacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow
local bag_count_show_ratio = 0.8
local bag_count_state = {near_limit = 0, reach_limit = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/NewPacketPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self._is_init = true
  self._cur_select_item = nil
  self.bag_show_type = back_bag_module.bag_show_type.bag
  self._mask_show_time = 0
  self._last_filter_index = 0
  self._is_show_cook_quick_eat_panel = false
  self._cook_quick_eat_panel = nil
  self._tbl_food_points = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_init_food_points()
  self:_init_habitat_item()
end

function M:on_enable()
  if self._is_close or self._is_init then
    self._is_close = false
    self._is_init = false
    self._cur_tog_type = back_bag_module.bag_main_type.none
    base.on_enable(self)
    self:_refresh_blueprint_floating_ui()
  else
    self:ui_stack_pop_show()
    local extra_data = self:get_extra_data()
    if not_null(extra_data) then
      self:focus_item_by_cfg_id(extra_data.focus_cfg_id, extra_data.focus_select)
      extra_data.focus_cfg_id = nil
      extra_data.focus_select = nil
    end
  end
  if self._need_reset_camera then
    self._need_reset_camera = false
    CsGameplayUtilitiesCameraUtil.RecalculateBackpackCameraOffset()
  end
  self:_refresh_habitat_item()
  self:_refresh_player_planet_eco_value_panel()
  self:_refresh_bag_count_ui()
  self:_refresh_main_track_panel()
end

function M:_refresh_player_planet_eco_value_panel()
  self._player_planet_eco_value_panel:set_show(self.bag_show_type == back_bag_module.bag_show_type.bag and social_module:should_show_gather_load_info())
end

function M:on_disable()
  base.on_disable(self)
end

function M:_on_tracking_data_changed()
  self:_refresh_main_track_panel()
end

function M:_is_show_main_track_panel()
  local check = not is_null(CsNpcGrowthModuleUtil) and CsNpcGrowthModuleUtil.IsFeastWorldEditorTracking or nil
  if is_null(check) or not check() then
    return false
  end
  return level_module:cur_level_is_player_house()
end

function M:_refresh_main_track_panel()
  if is_null(self._trans_main_track_root) then
    self._trans_main_track_root = self.trans:Find("content/main_track_root")
    if is_null(self._trans_main_track_root) then
      return
    end
  end
  local is_show = self:_is_show_main_track_panel()
  if is_null(self._main_track_panel) then
    if not is_show then
      return
    end
    self._main_track_panel = self:add_panel_async("UI/Tracking/TrackingMainPanel", nil, self._trans_main_track_root)
    self._main_track_panel:set_hide_tog(true)
  end
  self._main_track_panel:change_state(is_show and EUIState.Show or EUIState.Hide)
end

function M:update(deltaTime)
  if self._mask_show_time > 0 then
    self._mask_show_time = self._mask_show_time - deltaTime
    if self._mask_show_time <= 0 then
      self:_set_mask_state(false)
    end
  end
  base.update(self, deltaTime)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaTrackingChange, pack(self, M._on_tracking_data_changed))
  self:add_evt_listener(EventID.UpdateTrackingInfo, pack(self, M._on_tracking_data_changed))
  self:add_lua_listener(lua_event_module.event_type.hide_packet_page, function()
    self:_on_btn_close_click()
  end)
  self:add_lua_listener(lua_event_module.event_type.common_bag_panel_enable, function()
    if self.common_bag_panel:cur_tab_info_has_tag(EntityTagTags.Tags.food) and self._extra_data.show_cook_quick_eat then
      self:_on_btn_show_cook_quick_eat_click()
      self._extra_data.show_cook_quick_eat = false
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.close_item_num_dialog, function(is_close)
    self._is_item_num_dialog_open = false
    if not is_close then
      self.item_option_panel:show_item_option(self._cur_select_item.server_data)
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.open_item_num_dialog, function()
    self._is_item_num_dialog_open = true
    self.item_option_panel:hide()
  end)
  self:add_lua_listener(lua_event_module.event_type.bag_select_next_item, function()
    self:_set_mask_state(false)
  end)
  self:add_lua_listener(lua_event_module.event_type.bag_unselect_item, function()
    self:set_item_select_state(0)
  end)
  self:add_lua_listener(lua_event_module.event_type.show_packet_page_mask, function(time)
    self:_set_mask_state(true, time)
    self.item_option_panel:hide()
    self.item_detail_panel:change_state(EUIState.Hide)
  end)
  self:add_evt_listener(EventID.LuaPutItemFinished, function()
    self:_set_mask_state(false)
  end)
  self:add_evt_listener(EventID.OnSortBagRsp, function()
    self:refresh_data_by_back_pack_type(self._cur_tog_type)
    self:refresh_btn()
    self:reload_bag()
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Bag_Tips_ArrangeDone"))
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.sort_packet_success, "SortPacketSuccess", {
      back_pack_type = self._cur_tog_type
    })
  end)
  self:add_evt_listener(EventID.LuaChangePacket, function(change_data)
    if self._is_close then
      return
    end
    self.common_bag_panel:set_refresh_tog_tracking_state()
    self:_refresh_bag_count_ui()
  end)
  self:add_evt_listener(EventID.LuaRefreshBlueprintFloatingUI, pack(self, M._refresh_blueprint_floating_ui))
  self:add_lua_listener(lua_event_module.event_type.hide_cook_quick_eat_panel, function()
    self:_hide_cook_quick_eat_panel()
    self.common_bag_panel:on_filter_select(self._last_filter_index)
  end)
  self:add_lua_listener(lua_event_module.event_type.bag_tab_change, function()
    if self._is_show_cook_quick_eat_panel then
      self:_hide_cook_quick_eat_panel()
      self.common_bag_panel:on_filter_select(self._last_filter_index)
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.set_backpack_camera_reset, function()
    self._need_reset_camera = true
  end)
  self:add_evt_listener(EventID.OnVisitorInfoChange, function()
    self:_refresh_player_planet_eco_value_panel()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_sort, pack(self, M._on_btn_sort_click))
  self:bind_callback(self._btn_open_clothe_bag, pack(self, M._on_btn_open_clothe_bag_click))
  self:bind_callback(self._btn_enter_move_module, pack(self, M._on_btn_enter_move_module_click))
  self:bind_callback(self._btn_move_exit, pack(self, M._on_btn_move_exit_click))
  self:bind_callback(self._btn_move, pack(self, M._on_btn_move_click))
  self:bind_callback(self._btn_show_cook_quick_eat, pack(self, M._on_btn_show_cook_quick_eat_click))
end

function M:_on_btn_close_click()
  if self._is_close or self._mask_show_time > 0 then
    return
  end
  self:close_self()
end

function M:_on_btn_sort_click()
  if CsPacketModuleUtil.GetItemCountByBackPackType(self._cur_tog_type) <= 0 then
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Bag_Tips_ArrangeEmpty"))
    return
  end
  CsPacketModuleUtil.SendSortBagReq(self._cur_tog_type)
end

function M:_on_btn_open_clothe_bag_click()
  back_bag_module:open_clothe_bag_dialog()
end

function M:on_before_close()
  base.on_before_close(self)
  self._is_close = true
  self:_set_mask_state(false)
  CsGameplayUtilitiesCameraUtil.PopState("UIBackpack")
  self:_hide_cook_quick_eat_panel()
end

function M:_on_btn_enter_move_module_click()
end

function M:_on_btn_move_exit_click()
end

function M:_on_btn_move_click()
end

function M:_on_btn_show_cook_quick_eat_click()
  self:_open_cook_quick_eat_dialog()
end

function M:refresh()
  self._is_show_cook_quick_eat_panel = false
  self.cur_item_select_type = back_bag_module.packet_item_select_type.one_selected
  self._item_num_panel:change_state(EUIState.Hide)
  base.refresh(self)
end

function M:refresh_data()
  base.refresh_data(self)
end

function M:refresh_ui()
  base.refresh_ui(self)
  self.common_bag_panel:set_refresh_tog_tracking_state()
  self:_refresh_bag_count_ui()
end

function M:_refresh_bag_count_ui()
  if is_null(self._obj_bag_count) then
    return
  end
  local max_count = CsPacketModuleUtil.GetPacketMaxCount()
  local cur_count = CsPacketModuleUtil.GetPacketCurCount()
  local ratio = 0 < max_count and cur_count / max_count or 0
  if ratio < bag_count_show_ratio then
    UIUtil.set_active(self._obj_bag_count, false)
    return
  end
  UIUtil.set_active(self._obj_bag_count, true)
  if not is_null(self._img_bag_count_progress) then
    self._img_bag_count_progress.fillAmount = math.min(ratio, 1)
  end
  if not is_null(self._state_group_bag_count) then
    local state = max_count <= cur_count and bag_count_state.reach_limit or bag_count_state.near_limit
    self._state_group_bag_count:SetState(state)
  end
end

function M:get_lock_state(item)
  return base.get_lock_state(self, item)
end

function M:bag_panel_tog_change(cur_tog_type)
  if star_express_module:has_tracking_order() and self.common_bag_panel:cur_tab_info_has_tag(EntityTagTags.Tags.clothing) then
    local last_tog_type = self._cur_tog_type
    star_express_module:show_confirm_exit_work_pop_up(function()
      star_express_module:change_working_state(function()
        if not star_express_module:is_working() then
          star_express_module:take_off_express_clothes()
        end
      end)
    end, function()
      local tog = self.common_bag_panel.all_togs[last_tog_type]
      if tog then
        tog:set_is_on(true)
      end
    end)
  end
  self._cur_tog_type = cur_tog_type
  self:_refresh_clothe_btn_show_state()
  self:_refresh_food_btn_show_state()
  self:_refresh_online_bag_state()
end

function M:_refresh_online_bag_state()
  local packet_tab_info = self.common_bag_panel:get_cur_tab_info()
  local is_online_bag = not_null(packet_tab_info) and packet_tab_info.packetTabId == back_bag_module.bag_tab_type.online_bag
  self.common_bag_panel:set_state_online(is_online_bag and 1 or 0)
end

function M:refresh_selected_ui(select_item_data)
  base.refresh_selected_ui(self, select_item_data)
  if self.is_move and is_null(select_item_data) then
    self._item_num_panel:change_state(EUIState.Hide)
  end
end

function M:refresh_option_panel(select_item_data)
  if self.item_option_panel == nil then
    return
  end
  if not_null(select_item_data) and not_null(select_item_data.server_data) then
    if self.is_move or self._is_show_cook_quick_eat_panel then
      return
    end
    self._cur_select_item = select_item_data
    if self._is_item_num_dialog_open then
      return
    end
    self.item_option_panel:show_item_option(select_item_data.server_data)
  else
    self._cur_select_item = nil
    self.item_option_panel:hide()
  end
end

function M:_refresh_clothe_btn_show_state()
  UIUtil.set_active(self._btn_open_clothe_bag, not CsGameplayUtilitiesSceneUtil.IsInSeasonScene() and self.common_bag_panel:cur_tab_info_has_tag(EntityTagTags.Tags.clothing))
end

function M:_refresh_food_btn_show_state()
  local is_show = self.common_bag_panel:cur_tab_info_has_tag(EntityTagTags.Tags.food)
  UIUtil.set_active(self._btn_show_cook_quick_eat, is_show)
  if not is_show then
    return
  end
  self:_refresh_food_points()
end

function M:refresh_btn()
  base.refresh_btn(self)
  self:_refresh_clothe_btn_show_state()
  self:_refresh_food_btn_show_state()
  UIUtil.set_active(self._btn_sort, not self.is_move)
end

function M:on_update_bag_item_selected_num(server_data)
  base.on_update_bag_item_selected_num(self, server_data)
  if is_null(server_data) then
    return
  end
  if self:get_cur_select_item_guid() <= 0 then
    self._item_num_panel:change_state(EUIState.Hide)
    return
  end
  if server_data.GUID ~= self:get_cur_select_item_guid() then
    return
  end
  local cur_num = self:get_cur_select_item_num()
  if cur_num <= 0 then
    self._item_num_panel:change_state(EUIState.Hide)
    return
  end
  self._item_num_panel:change_state(EUIState.Show)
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

function M:exit_move_module()
  base.exit_move_module(self)
  self._item_num_panel:change_state(EUIState.Hide)
end

function M:_set_mask_state(is_show, time)
  UIUtil.set_active(self._obj_mask, is_show)
  if is_show then
    self._mask_show_time = time or 0.1
  else
    self._mask_show_time = 0
    if not self._is_close then
      base.select_next_item(self)
    end
  end
end

function M:_refresh_blueprint_floating_ui()
  local blueprint_guid = CsBlueprintModuleUtil.CurrentOpenBlueprintGUID
  if 0 < blueprint_guid then
    if not self._blueprint_floating_ui then
      self._blueprint_floating_ui = self:add_panel_async("UI/Blueprint/BlueprintHUDPanel", {play_vx = true}, self.trans, nil)
    end
    self._blueprint_floating_ui:change_state(EUIState.Show)
  elseif self._blueprint_floating_ui then
    self._blueprint_floating_ui:change_state(EUIState.Hide)
  end
end

function M:_open_cook_quick_eat_dialog()
  if self._is_show_cook_quick_eat_panel then
    return
  end
  self:clear_all_select_item_data()
  UIUtil.set_active(self._btn_show_cook_quick_eat, false)
  self.cur_item_select_type = back_bag_module.packet_item_select_type.multi_selected
  self.common_bag_panel:set_cur_item_select_type(self.cur_item_select_type)
  self._last_filter_index = self.common_bag_panel:get_selected_filter_info().select_index
  local all_filter_info = self.common_bag_panel:get_selected_filter_info() or {}
  for index, info in ipairs(all_filter_info.filter_datas) do
    if info:HasTag(EntityTagTags.Tags.food) then
      self.common_bag_panel:on_filter_select(index)
      break
    end
  end
  self._is_show_cook_quick_eat_panel = true
  if self._cook_quick_eat_panel == nil then
    self:add_panel_async("UI/PacketView/CookQuickEatPanel", nil, self.trans, function(panel)
      self._cook_quick_eat_panel = panel
      self._cook_quick_eat_panel:change_state(EUIState.Show)
    end)
  else
    self._cook_quick_eat_panel:change_state(EUIState.Show)
  end
end

function M:_init_food_points()
  self._tbl_food_points = {}
  for i = 0, self._trans_food_point_parent.childCount - 1 do
    table.insert(self._tbl_food_points, UIUtil.get_child(self._trans_food_point_parent, i))
  end
end

function M:_init_habitat_item()
  self._habitat_item_cls = self:add_panel(blueprint_habitat_module.habitat_tracking_item_cls, self._trans_habitat_item)
  self._habitat_item_cls:set_open_info_page_call_back(function()
    self:_on_btn_close_click()
    return self._is_close
  end)
end

function M:_refresh_habitat_item()
  self._habitat_item_cls:refresh()
end

function M:_refresh_food_points()
  local slot_dic = dic_to_table(CsCookModuleUtil.GetAllFoodQuickBarSlotData())
  for i = 1, #self._tbl_food_points do
    local guid = 0
    if slot_dic ~= nil then
      guid = slot_dic[i - 1] or 0
    end
    UIUtil.set_active(self._tbl_food_points[i], 0 < guid)
  end
end

function M:_hide_cook_quick_eat_panel()
  if self._is_show_cook_quick_eat_panel then
    self._is_show_cook_quick_eat_panel = false
    self._cook_quick_eat_panel:change_state(EUIState.Hide)
    self.cur_item_select_type = back_bag_module.packet_item_select_type.one_selected
    self.common_bag_panel:set_cur_item_select_type(self.cur_item_select_type)
    self:clear_all_select_item_data()
    self:_refresh_food_btn_show_state()
  end
end

function M:select_item_by_multi_selected(server_data)
  if not self._is_show_cook_quick_eat_panel or is_null(self._cook_quick_eat_panel) then
    return false
  end
  return self._cook_quick_eat_panel:select_item(server_data)
end

function M:unselect_item_by_multi_selected(server_data)
  if not self._is_show_cook_quick_eat_panel or is_null(self._cook_quick_eat_panel) then
    return false
  end
  return self._cook_quick_eat_panel:unselect_item(server_data)
end

return M
