local M = G.Class("SellPacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow
local tag_states = {normal = 0, protected = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/SellPacketPage"
  self.bag_panel_cls_name = "UI/PacketView/SellBagPanel"
  self.config.type = EUIType.Page
  self._all_price = 0
  self._is_close = false
  self._stack_num_panel = nil
  self.bag_show_type = back_bag_module.bag_show_type.sell
  self.cur_item_select_type = back_bag_module.packet_item_select_type.num_multi_selected
  self._is_sell_succeed = false
  self._all_selected_protected_ids = nil
  self._pending_request_expired = false
  self._is_sell_tab_active = false
  self._shop_camera_state = "UIShopOutside"
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  self._is_sell_tab_active = false
  base.on_enable(self)
  self._is_close = false
  local tab = self._extra_data.tab or shop_module.glenn_shop_tab.sell
  local is_sell = tab == shop_module.glenn_shop_tab.sell
  self:_switch_tab(is_sell)
  local guid = CsPerformanceManagerUtil.Initiator
  local cfg_id = EntityUtil.get_cfg_id_by_guid(guid)
  local player_entity = EntityUtil.get_entity(player_module:get_player_guid())
  local target_entity = EntityUtil.get_entity(guid)
  if EntityUtil.is_npc(guid) then
    local is_has, shop_data = CsShopModuleUtil.TryGetNpcShopData(3)
    local shop_level = 0
    if is_has and shop_data then
      shop_level = shop_data.ShopLevel or 0
    end
    UIUtil.set_active(self._obj_btn_group, 1 <= shop_level or cfg_id ~= 3)
    self._shop_camera_state = "UIShopOutside"
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity(self._shop_camera_state, player_entity, target_entity)
  else
    UIUtil.set_active(self._obj_btn_group, cfg_id ~= 10754)
    if cfg_id ~= 10754 then
      self._shop_camera_state = "UIShopFocusR"
    else
      self._shop_camera_state = "UIShopFocusCabinetR"
    end
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity(self._shop_camera_state, target_entity, target_entity)
  end
end

function M:on_disable()
  base.on_disable(self)
  CsGameplayUtilitiesCameraUtil.PopState(self._shop_camera_state or "UIShopOutside")
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnPlaySellRsp, function()
    self._is_sell_succeed = true
  end)
  self:add_lua_listener(lua_event_module.event_type.hide_packet_page, function()
    self:_on_btn_close_click_self()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, function()
    self:_on_btn_close_click_self()
  end)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click_self))
  self:bind_callback(self._btn_sell, function()
    self:_on_btn_sell_click()
  end)
  self:bind_callback(self._btn_sell_tab, function()
    if shop_module:try_block_glenn_shop_with_tip() then
      return
    end
    self:_switch_tab(true)
  end)
  self:bind_callback(self._btn_shop_tab, function()
    if shop_module:try_block_glenn_shop_with_tip() then
      return
    end
    self:_switch_tab(false)
  end)
end

function M:_on_btn_close_click_self()
  if self._is_close then
    return
  end
  local performance_value = -1
  if self._is_sell_tab_active then
    performance_value = 3
    if self._is_sell_succeed then
      performance_value = 4
    end
  else
    performance_value = CsShopModuleUtil.shopData:GetNpcShoeBuyState()
  end
  self._is_close = true
  self._is_sell_succeed = false
  CsShopModuleUtil.shopData:GetNpcShoeBuyState(0)
  self:close_self()
  EventCenter.Broadcast(EventID.Performance.OnGlennShopEnd, performance_value)
  if self.common_bag_panel then
    self.common_bag_panel:close_self()
  end
end

function M:_on_btn_sell_click()
  if shop_module:try_block_glenn_shop_with_tip() then
    return
  end
  local select_items = self:get_all_select_item_data()
  local food_market_tags = self:_get_gelian_food_market_sell_crops(select_items)
  if 0 < #food_market_tags then
    if gelian_market_module:try_block_crop_market_with_tip() then
      return
    end
    
    local function yes_callback()
      back_bag_module:open_packet_page({
        [1] = back_bag_module.bag_show_type.gelian_market,
        [2] = back_bag_module.bag_main_type.normal
      })
    end
    
    local show_name = TagUtil.get_tag_name_in_game_by_string(food_market_tags[1])
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("Market_Crop_Shop_Tips", show_name), UIUtil.get_text_by_id("Common_Accept"), UIUtil.get_text_by_id("Common_No"))
    popup:set_callbacks(yes_callback)
    popup:show()
    return
  end
  
  local function sell_callback()
    if shop_module:try_block_glenn_shop_with_tip() then
      return
    end
    local items = {}
    for _, item_data in pairs(select_items) do
      for guid, num in pairs(back_bag_module:get_select_stack_info_by_stack_id(item_data.server_data.StackGuid)) do
        items[guid] = num
      end
    end
    CsPacketModuleUtil.PlaySellReq(items, self:get_extra_data().npc_id or 0)
    self:clear_all_select_item_data()
    self:set_select_item_index(0)
    self:_refresh_all_price()
    self:_refresh_sell_btn_ui()
  end
  
  local title_str = UIUtil.get_text_by_id("Sell_TransConfirm_Tips")
  if #self._all_selected_protected_ids > 0 then
    title_str = UIUtil.get_text_by_id("Bag_SaleNotice_01")
  end
  back_bag_module:show_sell_item_confirm_dialog(title_str, back_bag_module.coin_type.gold, self._all_price, select_items, UIUtil.get_text_by_id("Sell_TransConfirm_Cancle"), nil, UIUtil.get_text_by_id("Sell_TransConfirm_OK"), sell_callback, true, nil)
end

function M:_switch_tab(is_sell)
  self._is_sell_tab_active = is_sell
  UIUtil.set_active(self._obj_sell_content, is_sell)
  UIUtil.set_active(self._btn_shop_tab, is_sell)
  UIUtil.set_active(self._btn_sell_tab, not is_sell)
  if not self._shop_panel then
    self._shop_panel = self:add_panel("UI/Shop/GlennShopPanel", self._obj_shop_content)
  end
  if self._shop_panel then
    self._shop_panel:set_active(not is_sell)
  end
  if is_sell then
    if self._pending_request_expired then
      self._pending_request_expired = false
      CsPacketModuleUtil.RequestGetExpiredItemsByTags()
    end
    self:_report_sell_tab_probe("switch")
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if not self._is_close then
        self:_report_sell_tab_probe("switch_next_frame")
      end
    end)
  end
end

function M:refresh()
  base.refresh(self)
end

function M:refresh_data()
  local extra_data = self:get_extra_data()
  if is_null(extra_data) then
    return
  end
  base.refresh_data(self)
end

function M:refresh_ui()
  base.refresh_ui(self)
  self._stack_num_panel:change_state(EUIState.Hide)
  self:_refresh_all_price()
  self:_refresh_sell_btn_ui()
end

function M:refresh_selected_ui(select_item_data)
  base.refresh_selected_ui(self, select_item_data)
  if is_null(select_item_data) then
    self._stack_num_panel:change_state(EUIState.Hide)
  end
end

function M:_refresh_all_price()
  self._all_price = 0
  local all_select_item_data = self:get_all_select_item_data() or {}
  UIUtil.set_active(self._obj_item_price, 0 < #all_select_item_data)
  if #all_select_item_data <= 0 then
    return
  end
  for _, item_data in pairs(all_select_item_data) do
    self._all_price = self._all_price + back_bag_module:get_all_price_by_stack_id(item_data.server_data.StackGuid)
  end
  self._all_price = math.modf(self._all_price)
  UIUtil.set_text(self._txt_item_sell_price, TextMapFormatUtil.FormatInteger(self._all_price))
end

function M:_refresh_sell_btn_ui()
  local all_select_item_data = self:get_all_select_item_data() or {}
  local select_num = #all_select_item_data
  self._btn_sell.interactable = 0 < select_num
  if 0 < select_num then
    UIUtil.set_text(self._txt_btn_sell_title, string.format(UIUtil.get_text_by_id("Sell_Trans_Confirm"), select_num))
  else
    UIUtil.set_text_by_id(self._txt_btn_sell_title, "Sell_Trans_Choosing")
  end
  self:_refresh_selected_protected_ids()
  local tag_state = tag_states.normal
  if 0 < #self._all_selected_protected_ids then
    tag_state = tag_states.protected
  end
  self._ui_state_group_sell_tag:SetState(tag_state)
end

function M:on_update_bag_item_selected_num(server_data)
  base.on_update_bag_item_selected_num(self, server_data)
  self:_refresh_all_price()
  self:_refresh_sell_btn_ui()
  if is_null(server_data) then
    return
  end
  if self:get_cur_select_item_guid() <= 0 then
    self._stack_num_panel:change_state(EUIState.Hide)
    return
  end
  if server_data.StackGuid ~= self:get_cur_select_item_guid() then
    return
  end
  local cur_num = self:get_cur_select_item_num()
  if cur_num <= 0 then
    self._stack_num_panel:change_state(EUIState.Hide)
    return
  end
  self._stack_num_panel:change_state(EUIState.Show)
  self._stack_num_panel:show({
    cur_num = cur_num,
    max_num = server_data.Count,
    server_data = server_data,
    is_price_select_enabled = true,
    num_change_callback = function(new_num)
      self:refresh_cur_select_item_num(new_num)
      self:_refresh_all_price()
      self:_refresh_sell_btn_ui()
    end
  })
end

function M:_refresh_selected_protected_ids()
  local select_items = self:get_all_select_item_data()
  self._all_selected_protected_ids = {}
  for _, item_data in pairs(select_items) do
    if item_data.server_data.isProtectedItem then
      table.insert(self._all_selected_protected_ids, item_data.server_data.ConfigId)
    end
  end
end

function M:_get_gelian_food_market_sell_crops(items)
  if not CsGeLianMarketModuleUtil.IsUnlockInScene() or not CsGeLianMarketModuleUtil.IsSelfUnlock() then
    return {}
  end
  local ids = {}
  for i = 1, #items do
    local item = items[i]
    table.insert(ids, item.server_data.ConfigId)
  end
  local final_tags = {}
  local tags = list_to_table(CsGeLianMarketModuleUtil.GetSellingTagsByConfigIds(ids))
  local is_self = player_module:get_player_uid() == player_module:get_scene_owner_uid()
  for i = 1, #tags do
    local tag = tags[i]
    local sell_limit = CsGeLianMarketModuleUtil.GetSellLimitByScope(tag, is_self)
    if 0 < sell_limit then
      table.insert(final_tags, tag)
    end
  end
  return final_tags
end

function M:_report_sell_tab_probe(stage)
  pcall(function()
    local panel = self.common_bag_panel
    local content_active = not_null(self._obj_sell_content) and self._obj_sell_content.activeInHierarchy or false
    local info = table.concat({
      "stage=" .. tostring(stage),
      "sell_tab=" .. tostring(self._is_sell_tab_active),
      "content=" .. tostring(content_active),
      "panel=" .. tostring(panel ~= nil),
      "panel_active=" .. tostring(panel ~= nil and panel.is_active),
      "show=" .. tostring(panel ~= nil and #(panel._lst_cur_show_data or {})),
      "npc=" .. tostring(self:get_extra_data() and self:get_extra_data().npc_id or 0)
    }, "|")
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
      error_type = "gelian_sell_blank",
      error_info = info
    })
  end)
end

function M:_request_expired_items()
  self._pending_request_expired = true
  if self._is_sell_tab_active then
    self._pending_request_expired = false
    CsPacketModuleUtil.RequestGetExpiredItemsByTags()
  end
end

return M
