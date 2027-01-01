local M = G.Class("StarExpressAcceptOrderItem", G.UIPanel)
local base = G.UIPanel
local order_level_3 = 2

local function set_state(state_group, state)
  if state_group ~= nil then
    state_group:SetState(state)
  end
end

local function set_active(node, active)
  if node ~= nil then
    UIUtil.set_active(node, active)
  end
end

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._accept_requesting = false
  self._cancel_requesting = false
end

function M:refresh()
  self._count_down = false
  self._accept_requesting = false
  self._cancel_requesting = false
  self:set_active(self._extra_data ~= nil)
  if self._extra_data == nil then
    self._order_type = nil
    self._order_data = nil
    self._is_accepted = false
    self._accept_cool_down = false
    return
  end
  self._order_type = self._extra_data.order_type
  self._order_data = self._extra_data.order_data
  self._is_accepted = self._extra_data.is_accepted == true
  self._is_working = self._extra_data.is_working == true
  self:_refresh_order_info()
  self:_refresh_accept_state()
  self:_refresh_order_state()
  self:_refresh_btn_state()
  self:_refresh_duration()
  self:_refresh_reward()
  UIUtil.set_text_by_id(self._txt_extra_fee_desc, "StarExpress_Space_ExtraFee")
  UIUtil.set_text_by_id(self._txt_all_count_desc, "StarExpress_Order_Total")
end

function M:_refresh_order_info()
  if self._order_type == star_express_module.order_type.home then
    self._state_type:SetState(0)
  else
    self._state_type:SetState(1)
  end
  local item_cfg = item_module:get_cfg_by_id(self._order_data.TargetConfigId)
  if item_cfg then
    UIUtil.set_image(self._img_icon_food, item_cfg.icon, self:get_load_proxy())
    UIUtil.set_text(self._txt_name_food, item_cfg.name)
  else
    UIUtil.set_text(self._txt_name_food, "")
  end
  local item_num = back_bag_module:get_item_num(self._order_data.TargetConfigId)
  UIUtil.set_text(self._txt_bag_num, TextMapFormatUtil.FormatInteger(item_num))
  if self._order_type == star_express_module.order_type.home then
    local npc_cfg = npc_module:get_npc_cfg(self._order_data.NpcId)
    if npc_cfg then
      UIUtil.set_image(self._img_npc_icon, npc_cfg.iconnamesmall, self:get_load_proxy())
      UIUtil.set_text_by_id(self._txt_name, "StarExpress_Home_OrderName", npc_cfg.name)
    end
    self._state_head_icon:SetState(0)
  else
    local head_icon_path = star_express_module:is_universe_order_revealed(self._order_data) and star_express_module:get_player_head_icon_path(self._order_data.OwnerUid) or nil
    if head_icon_path ~= nil then
      UIUtil.set_image(self._img_friend_icon, head_icon_path, self:get_load_proxy())
      self._state_head_icon:SetState(1)
    else
      self._state_head_icon:SetState(0)
      UIUtil.set_image(self._img_npc_icon, star_express_module.stranger_head_icon_path, self:get_load_proxy())
    end
    if star_express_module:is_universe_order_revealed(self._order_data) then
      UIUtil.set_text_by_id(self._txt_name, "StarExpress_Space_OrderName", self._order_data.PlanetName)
    else
      UIUtil.set_text_by_id(self._txt_name, "StarExpress_Hud_SpaceOrderName", self._order_data.PlanetName)
    end
  end
end

function M:_refresh_duration()
  self._count_down = false
  if not self._is_accepted then
    UIUtil.set_text_by_id(self._txt_duration, "StarExpressMainPage_txt_coin_num_65", self._order_data.Duration)
    return
  end
  if self._order_data.CompleteTime ~= 0 then
    local use_total_s = self._order_data.CompleteTime - self._order_data.StartTime
    UIUtil.set_text(self._txt_duration, star_express_module:get_format_time(use_total_s, false))
    return
  end
  local remain_time = self:_get_remain_time()
  if remain_time <= 0 then
    UIUtil.set_text(self._txt_duration, star_express_module:get_format_time(0, false))
    return
  end
  self._count_down = true
  UIUtil.set_text(self._txt_duration, star_express_module:get_format_time(remain_time, false))
end

function M:_get_remain_time()
  return self._order_data.StartTime + self._order_data.Duration * 60 - TimeUtil.ServerUtcTimeSeconds
end

function M:_is_order_timeout()
  if not self._is_accepted then
    return false
  end
  if self._order_data.CompleteTime ~= 0 then
    return self._order_data.CompleteTime > self._order_data.StartTime + self._order_data.Duration * 60
  end
  return 0 >= self:_get_remain_time()
end

function M:_refresh_reward()
  local is_complete = self._is_accepted and self._order_data.CompleteTime ~= 0
  local is_timeout = self:_is_order_timeout()
  local reward = self._order_data.Reward
  local extra_fee = self._order_data.ExtraFee or 0
  if is_timeout then
    extra_fee = math.ceil(extra_fee * star_express_module:get_out_time_percent())
  end
  UIUtil.set_text(self._txt_reward_num, TextMapFormatUtil.FormatInteger(reward))
  local order_id = tostring(self._order_data.OrderId)
  if self._reward_order_id ~= order_id then
    self._reward_order_id = order_id
    self._played_timeout_reward_anim = is_timeout
  end
  if not is_complete and is_timeout and not self._played_timeout_reward_anim then
    self._played_timeout_reward_anim = true
    if self._anim_arrow_down ~= nil then
      self._anim_arrow_down:SetTrigger("arrow")
    end
    local txt_extra = self._txt_extra_reward_num
    local final_extra_fee = extra_fee
    UIUtil.do_anim_txt_number_roll(txt_extra, self._order_data.ExtraFee or 0, extra_fee, 0.5, nil, function()
      UIUtil.set_text(txt_extra, TextMapFormatUtil.FormatInteger(final_extra_fee))
    end)
  else
    if self._anim_arrow_down ~= nil then
      self._anim_arrow_down:SetTrigger("normal")
    end
    UIUtil.set_text(self._txt_extra_reward_num, TextMapFormatUtil.FormatInteger(extra_fee))
  end
  if self._txt_coin_numall ~= nil then
    UIUtil.set_text(self._txt_coin_numall, TextMapFormatUtil.FormatInteger(reward + extra_fee))
  end
end

function M:_refresh_accept_state()
  set_state(self._state_accept, self._is_accepted and 1 or 0)
  set_active(self._btn_accept, not self._is_accepted)
  local menu_locked = self._order_data.OrderLevel == order_level_3 and not self._is_accepted
  self._state_menu:SetState(menu_locked and 1 or 0)
  if self._order_data.OrderLevel == order_level_3 and self._anim_nomenu ~= nil then
    self._anim_nomenu:SetTrigger("open")
  end
  local no_quota = not self._is_accepted and 0 >= star_express_module:get_available_accept_order_num()
  local cool_down_remain = no_quota and star_express_module:get_cancel_order_cooldown_remain() or 0
  self._accept_cool_down = 0 < cool_down_remain
  if self._accept_cool_down then
    self._state_can_accept:SetState(2)
    self:_refresh_cool_down_text(cool_down_remain)
  else
    self._state_can_accept:SetState(no_quota and 1 or 0)
  end
  set_active(self._trans_close, self._is_accepted and self._order_data.CompleteTime == 0)
end

function M:_refresh_cool_down_text(remain_time)
  if self._txt_btn_cool_down == nil then
    return
  end
  UIUtil.set_text(self._txt_btn_cool_down, star_express_module:get_format_time(remain_time, true))
end

function M:_refresh_order_state()
  local show_desc = self._is_accepted and self._order_data.CompleteTime ~= 0
  UIUtil.set_active(self._txt_desc, show_desc)
  set_state(self._state_time, self:_is_order_timeout() and 1 or 0)
  if not self._is_accepted then
    set_active(self._trans_order_state, false)
    set_active(self._trans_cancel_mask, false)
    set_active(self._btn_cancel_order, false)
    return
  end
  set_active(self._trans_order_state, true)
  local is_complete = self._order_data.CompleteTime ~= 0
  if not is_complete then
    set_active(self._trans_not_working, not self._is_working)
  else
    local is_timeout = self._order_data.CompleteTime > self._order_data.StartTime + self._order_data.Duration * 60
    if not is_timeout then
      set_state(self._state_complete_type, 0)
    else
      set_state(self._state_complete_type, 1)
    end
    self:_refresh_complete_desc(is_timeout)
    set_active(self._trans_not_working, false)
    if self._txt_complete_use_time ~= nil then
      local use_total_s = self._order_data.CompleteTime - self._order_data.StartTime
      local time_str = star_express_module:get_format_time(use_total_s, true)
      UIUtil.set_text_by_id(self._txt_complete_use_time, "StarExpressManagerPage_txt_over_info_time_69", time_str)
    end
  end
  set_active(self._trans_cancel_mask, false)
  set_active(self._btn_cancel_order, not is_complete)
end

function M:_refresh_complete_desc(is_timeout)
  if self._order_type == star_express_module.order_type.home then
    local cfg = star_express_module:get_npc_desc_cfg(self._order_data.NpcId)
    local text_id = ""
    if cfg ~= nil then
      text_id = is_timeout and cfg.badcomment or cfg.goodcomment
    end
    UIUtil.set_text_by_id(self._txt_desc, text_id, item_module:get_item_name_by_id(self._order_data.TargetConfigId))
    return
  end
  UIUtil.set_text_by_id(self._txt_desc, "StarExpress_Space_UnknownOrder")
end

function M:_refresh_btn_state()
  local can_deliver = self._is_accepted and self._order_data ~= nil and self._order_data.CompleteTime == 0
  if not can_deliver then
    set_active(self._btn_make, false)
    set_active(self._btn_flow, false)
    set_active(self._btn_cancel_flow, false)
    return
  end
  local track_target_reachable = not self._order_data:IsTrackingNpc() or not self:_need_go_other_mainland()
  if self._order_data:IsTracking() and track_target_reachable then
    set_active(self._btn_make, false)
    set_active(self._btn_flow, false)
    set_active(self._btn_cancel_flow, true)
    return
  end
  local has_target_item = 0 < back_bag_module:get_item_num(self._order_data.TargetConfigId)
  set_active(self._btn_make, not has_target_item)
  set_active(self._btn_flow, has_target_item)
  set_active(self._btn_cancel_flow, false)
end

function M:_is_universe_order()
  return self._order_type == star_express_module.order_type.universe
end

function M:_try_block_universe_order_with_tip()
  if not self:_is_universe_order() then
    return false
  end
  local entry_type = ESettingEntryType.PrivacyAllowFriendRequests
  local has_value, allow_add_friend = CsSettingManagerUtil.GetEntryDataIncludeDefault(entry_type)
  if not has_value then
    return false
  end
  local settings = CsSettingManagerUtil.GameplaySettingsModule
  local account_config = settings and settings.AccountConfig
  local entry = account_config and account_config:GetEntry(entry_type)
  if entry ~= nil then
    allow_add_friend = entry:ClampDisplaySwitch(allow_add_friend)
  end
  if allow_add_friend then
    return false
  end
  UIUtil.show_tips_by_text_id("StarExpress_Setting_AddFriend_Off")
  return true
end

function M:_need_go_other_mainland()
  return self._order_type == star_express_module.order_type.universe and self._order_data.OwnerUid ~= 0 and CsGameplayUtilitiesPlayerUtil.GetWorldOwnerUid() ~= self._order_data.OwnerUid
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  self:_update_accept_cool_down()
  if not self._count_down then
    return
  end
  local remain_time = self:_get_remain_time()
  if remain_time <= 0 then
    self:_refresh_order_state()
    self:_refresh_btn_state()
    self:_refresh_duration()
    self:_refresh_reward()
    return
  end
  UIUtil.set_text(self._txt_duration, star_express_module:get_format_time(remain_time, false))
end

function M:_update_accept_cool_down()
  if not self._accept_cool_down then
    return
  end
  local remain_time = star_express_module:get_cancel_order_cooldown_remain()
  if remain_time <= 0 then
    self._accept_cool_down = false
    if self.holder ~= nil and self.holder.on_accept_cool_down_finish ~= nil then
      self.holder:on_accept_cool_down_finish()
    end
    self:_refresh_accept_state()
    return
  end
  self:_refresh_cool_down_text(remain_time)
end

function M:_on_btn_accept_click()
  if self._order_data == nil or self._is_accepted or self._accept_requesting then
    return
  end
  if star_express_module:try_block_star_express_action_with_tip() or self:_try_block_universe_order_with_tip() then
    return
  end
  if star_express_module:get_available_accept_order_num() <= 0 then
    local cool_down_remain = star_express_module:get_cancel_order_cooldown_remain()
    if 0 < cool_down_remain then
      self._accept_cool_down = true
      UIUtil.show_tips_by_text_id("StarExpress_Order_CancelNotify", star_express_module:get_format_time(cool_down_remain, true))
      return
    end
  end
  self._accept_requesting = true
  self._order_data:AcceptOrder(pack(self, M._on_accept_order_success), pack(self, M._on_accept_order_fail))
end

function M:_on_accept_order_success()
  if self.holder ~= nil and self.holder.on_order_accepted ~= nil then
    self.holder:on_order_accepted(self)
    return
  end
  CsStarExpressModuleUtil.RefreshExpressData()
end

function M:_on_accept_order_fail()
  self._accept_requesting = false
end

function M:_on_cool_down_click()
  local cool_down_text
  if self._txt_btn_cool_down ~= nil then
    cool_down_text = self._txt_btn_cool_down.text
  else
    cool_down_text = star_express_module:get_format_time(star_express_module:get_cancel_order_cooldown_remain(), true)
  end
  UIUtil.show_tips_by_text_id("StarExpress_Order_CancelNotify", cool_down_text)
end

function M:_on_btn_make_click()
  if self._order_data == nil then
    return
  end
  if star_express_module:try_block_star_express_action_with_tip() then
    return
  end
  self._order_data:TrackOrder()
  star_express_module:on_order_track_start(true)
  self:_close_page_and_show_delivery_tips()
end

function M:_close_page_and_show_delivery_tips()
  if self.holder ~= nil and self.holder.close_for_order_action ~= nil then
    self.holder:close_for_order_action()
  end
  star_express_module:open_tips_dialog(star_express_module.tips_dialog_state.start_deliver)
end

function M:_on_btn_flow_click()
  if self._order_data == nil then
    return
  end
  if star_express_module:try_block_star_express_action_with_tip() or self:_try_block_universe_order_with_tip() then
    return
  end
  if self:_is_universe_order() then
    if self:_need_go_other_mainland() then
      star_express_module:go_other_mainland(self._order_data, function()
        self.holder:close_self()
      end)
      return
    end
    if self._order_data.OwnerUid == 0 then
      if self.holder ~= nil and self.holder.close_for_order_action ~= nil then
        self.holder:close_for_order_action()
      end
      star_express_module:submit_order(self._order_data)
      return
    end
  end
  self._order_data:TrackOrder()
  star_express_module:on_order_track_start(true)
  self:_close_page_and_show_delivery_tips()
end

function M:_on_btn_cancel_flow_click()
  if self._order_data == nil then
    return
  end
  self._order_data:CancelTrack()
  star_express_module:check_take_off_clothes_on_track_end(self._order_data)
end

function M:_on_btn_icon_food_click()
  if self._order_data == nil then
    return
  end
  local data = {
    cfg_id = self._order_data.TargetConfigId,
    num = 1
  }
  UIManagerInstance:open("UI/StarExpress/StarExpressItemInfoDialog", data)
end

function M:_on_btn_cancel_order_click()
  if self._order_data == nil or self._order_data.CompleteTime ~= 0 then
    return
  end
  set_active(self._trans_cancel_mask, true)
  set_active(self._btn_cancel_order, false)
end

function M:_on_btn_confirm_cancel_click()
  if self._order_data == nil or self._order_data.CompleteTime ~= 0 then
    return
  end
  self:_cancel_order()
end

function M:_on_btn_close_click()
  if not (self._order_data ~= nil and self._is_accepted) or self._order_data.CompleteTime ~= 0 then
    return
  end
  if self._cancel_requesting then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  local cancel_cooldown_minute = math.ceil(star_express_module:get_cancel_order_cooldown_seconds() / 60)
  popup:set_texts(UIUtil.get_text_by_id("StarExpress_Order_CancelMain", cancel_cooldown_minute), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), UIUtil.get_text_by_id("StarExpress_Order_CancelTitle"))
  popup:set_callbacks(function()
    self:_cancel_order()
  end)
  popup:show()
end

function M:_cancel_order()
  if self._order_data == nil or self._cancel_requesting then
    return
  end
  self._cancel_requesting = true
  self._order_data:CancelTrack()
  self._order_data:CancelOrder(function()
    self._cancel_requesting = false
    star_express_module:on_order_cancelled(self._order_data)
    CsStarExpressModuleUtil.RefreshOpenHomeOrders()
    CsStarExpressModuleUtil.RefreshOpenUniverseOrders()
  end, function()
    self._cancel_requesting = false
  end)
end

function M:_on_btn_revert_cancel_click()
  if self._order_data == nil then
    return
  end
  set_active(self._trans_cancel_mask, false)
  set_active(self._btn_cancel_order, self._order_data.CompleteTime == 0)
end

function M:on_disable()
  base.on_disable(self)
  self._order_type = nil
  self._order_data = nil
  self._count_down = false
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaTrackingChange, function()
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if self._order_data == nil then
        return
      end
      self:_refresh_btn_state()
    end)
  end)
  self:add_evt_listener(EventID.LuaChangePacket, function()
    if self._order_data == nil then
      return
    end
    local item_num = back_bag_module:get_item_num(self._order_data.TargetConfigId)
    UIUtil.set_text(self._txt_bag_num, TextMapFormatUtil.FormatInteger(item_num))
    self:_refresh_btn_state()
  end)
end

function M:play_order_enter_anim()
  if self._animator_helper == nil then
    return
  end
  self._animator_helper:SetTriggerWithCallback("in")
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_accept, pack(self, M._on_btn_accept_click))
  if self._btn_cool_down ~= nil then
    self:bind_callback(self._btn_cool_down, pack(self, M._on_cool_down_click))
  end
  if self._btn_icon_food ~= nil then
    self:bind_callback(self._btn_icon_food, pack(self, M._on_btn_icon_food_click))
  end
  self:bind_callback(self._btn_make, pack(self, M._on_btn_make_click))
  self:bind_callback(self._btn_flow, pack(self, M._on_btn_flow_click))
  self:bind_callback(self._btn_cancel_flow, pack(self, M._on_btn_cancel_flow_click))
  if self._btn_close ~= nil then
    self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  end
  if self._btn_cancel_order ~= nil then
    self:bind_callback(self._btn_cancel_order, pack(self, M._on_btn_cancel_order_click))
  end
  if self._btn_confirm_cancel ~= nil then
    self:bind_callback(self._btn_confirm_cancel, pack(self, M._on_btn_confirm_cancel_click))
  end
  if self._btn_revert_cancel ~= nil then
    self:bind_callback(self._btn_revert_cancel, pack(self, M._on_btn_revert_cancel_click))
  end
end

return M
