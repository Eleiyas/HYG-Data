local M = G.Class("StarExpressManagerOrderItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:refresh(show_enter_anim, allow_timeout_roll)
  self._count_down = false
  self._allow_timeout_roll = allow_timeout_roll == true
  self._pending_timeout_roll = false
  self:set_active(self._extra_data ~= nil)
  if self._extra_data == nil then
    return
  end
  self._order_data = self._extra_data.order_data
  self._is_working = self._extra_data.is_working
  self._order_type = self._extra_data.order_type or star_express_module:get_order_type(self._order_data)
  if show_enter_anim then
    self._already_play_time_out_anim = false
  end
  self:_refresh_order_state(show_enter_anim)
  self:_refresh_order_info()
  UIUtil.set_text_by_id(self._txt_extra_fee_desc, "StarExpress_Space_ExtraFee")
  UIUtil.set_text_by_id(self._txt_all_count_desc, "StarExpress_Order_Total")
end

function M:_refresh_order_info()
  if self._order_data == nil then
    return
  end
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
      UIUtil.set_image(self._img_npc_icon, star_express_module.stranger_head_icon_path, self:get_load_proxy())
      self._state_head_icon:SetState(0)
    end
    if star_express_module:is_universe_order_revealed(self._order_data) then
      UIUtil.set_text_by_id(self._txt_name, "StarExpress_Space_OrderName", self._order_data.PlanetName)
    else
      UIUtil.set_text_by_id(self._txt_name, "StarExpress_Hud_SpaceOrderName", self._order_data.PlanetName)
    end
  end
  local item_cfg = item_module:get_cfg_by_id(self._order_data.TargetConfigId)
  UIUtil.set_image(self._img_target_item, item_cfg.icon, self:get_load_proxy())
  UIUtil.set_text(self._txt_target_name, item_cfg.name)
  self:bind_callback(self._btn_target_item, function()
    local data = {
      cfg_id = self._order_data.TargetConfigId,
      num = 1
    }
    UIManagerInstance:open("UI/StarExpress/StarExpressItemInfoDialog", data)
  end)
  local item_num = back_bag_module:get_item_num(self._order_data.TargetConfigId)
  UIUtil.set_text(self._txt_target_bag_num, TextMapFormatUtil.FormatInteger(item_num))
end

function M:_refresh_order_state(show_enter_anim)
  self._count_down = false
  local is_complete = self._order_data.CompleteTime ~= 0
  UIUtil.set_active(self._txt_desc, is_complete)
  UIUtil.set_active(self._trans_btn_group, self._is_working and not is_complete)
  local is_timeout = false
  if not is_complete then
    is_timeout = TimeUtil.ServerUtcTimeSeconds > self._order_data.StartTime + self._order_data.Duration * 60
    if not self._is_working then
      if not is_timeout then
        self._count_down = true
      elseif not show_enter_anim and not self._already_play_time_out_anim then
        self._animator_helper:SetTriggerWithCallback("expired")
      end
    elseif not is_timeout then
      self._count_down = true
    elseif not show_enter_anim and not self._already_play_time_out_anim then
      self._animator_helper:SetTriggerWithCallback("expired")
    end
    UIUtil.set_active(self._trans_not_working, not self._is_working)
  else
    is_timeout = self._order_data.CompleteTime > self._order_data.StartTime + self._order_data.Duration * 60
    if not is_timeout then
      self._state_complete_type:SetState(0)
    else
      self._state_complete_type:SetState(1)
    end
    self:_refresh_complete_desc(is_timeout)
    UIUtil.set_active(self._trans_not_working, false)
    local use_total_s = self._order_data.CompleteTime - self._order_data.StartTime
    local time_str = star_express_module:get_format_time(use_total_s, true)
    UIUtil.set_text(self._txt_complete_use_time, time_str)
  end
  local timeout_percent = star_express_module:get_out_time_percent()
  local reward = self._order_data.Reward
  local extra_fee = self._order_data.ExtraFee or 0
  if is_timeout then
    extra_fee = math.ceil(extra_fee * timeout_percent)
  end
  UIUtil.set_text(self._txt_reward_num, TextMapFormatUtil.FormatInteger(reward))
  local total = reward + extra_fee
  local order_id = tostring(self._order_data.OrderId)
  if self._roll_order_id ~= order_id then
    self._roll_order_id = order_id
    self._played_timeout_roll = is_timeout and not self._allow_timeout_roll
  end
  if is_timeout and not self._played_timeout_roll then
    self._played_timeout_roll = true
    self._roll_from_extra_fee = self._order_data.ExtraFee or 0
    self._roll_to_extra_fee = extra_fee
    self._roll_from_total = reward + self._roll_from_extra_fee
    self._roll_to_total = total
    if self._allow_timeout_roll then
      self._pending_timeout_roll = true
      UIUtil.set_text(self._txt_extra_reward_num, TextMapFormatUtil.FormatInteger(self._roll_from_extra_fee))
      if self._txt_coin_numall ~= nil then
        UIUtil.set_text(self._txt_coin_numall, TextMapFormatUtil.FormatInteger(self._roll_from_total))
      end
    else
      self:_do_timeout_reward_roll()
    end
  else
    UIUtil.set_text(self._txt_extra_reward_num, TextMapFormatUtil.FormatInteger(extra_fee))
    if self._txt_coin_numall ~= nil then
      UIUtil.set_text(self._txt_coin_numall, TextMapFormatUtil.FormatInteger(total))
    end
  end
  UIUtil.set_active(self._trans_cancel_mask, false)
  UIUtil.set_active(self._btn_cancel_order, not is_complete)
  if is_timeout and not self._already_play_time_out_anim then
    self._already_play_time_out_anim = true
  end
end

function M:_do_timeout_reward_roll()
  local txt_extra = self._txt_extra_reward_num
  local final_extra_fee = self._roll_to_extra_fee
  UIUtil.do_anim_txt_number_roll(txt_extra, self._roll_from_extra_fee, final_extra_fee, 0.5, nil, function()
    UIUtil.set_text(txt_extra, TextMapFormatUtil.FormatInteger(final_extra_fee))
  end)
  local txt_total = self._txt_coin_numall
  if txt_total == nil then
    return
  end
  local final_total = self._roll_to_total
  UIUtil.do_anim_txt_number_roll(txt_total, self._roll_from_total, final_total, 0.5, nil, function()
    UIUtil.set_text(txt_total, TextMapFormatUtil.FormatInteger(final_total))
  end)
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

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._count_down then
    self._remain_time = self._order_data.StartTime + self._order_data.Duration * 60 - TimeUtil.ServerUtcTimeSeconds
    if self._remain_time < 0 then
      self:_refresh_order_state()
      return
    end
    UIUtil.set_text(self._txt_time, star_express_module:get_format_time(self._remain_time, false))
  end
end

function M:on_disable()
  base.on_disable(self)
  self._order_data = nil
  self._order_type = nil
  self._roll_order_id = nil
  self._pending_timeout_roll = false
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaTrackingChange, function(info)
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self:_refresh_order_info()
    end)
  end)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_cancel_order, pack(self, M._on_btn_cancel_order_click))
  self:bind_callback(self._btn_confirm_cancel, pack(self, M._on_btn_confirm_cancel_click))
  self:bind_callback(self._btn_revert_cancel, pack(self, M._on_btn_revert_cancel_click))
  self:bind_callback(self._btn_tracking, pack(self, M._on_btn_tracking_click))
  self:bind_callback(self._btn_cancel_tracking, pack(self, M._on_btn_cancel_tracking_click))
  self:bind_callback(self._btn_move, pack(self, M._on_btn_move_click))
end

function M:_on_btn_cancel_order_click()
  if self._order_data == nil or self._order_data.CompleteTime ~= 0 then
    return
  end
  UIUtil.set_active(self._trans_cancel_mask, true)
  UIUtil.set_active(self._btn_cancel_order, false)
end

function M:_on_btn_confirm_cancel_click()
  if self._order_data == nil or self._order_data.CompleteTime ~= 0 then
    return
  end
  local order_data = self._order_data
  self._order_data:CancelTrack()
  self._order_data:CancelOrder(function()
    star_express_module:on_order_cancelled(order_data)
  end)
end

function M:_on_btn_revert_cancel_click()
  local is_complete = self._order_data.CompleteTime ~= 0
  UIUtil.set_active(self._trans_cancel_mask, false)
  UIUtil.set_active(self._btn_cancel_order, not is_complete)
end

function M:_on_btn_tracking_click()
  if self._order_data == nil then
    return
  end
  if star_express_module:try_block_star_express_action_with_tip() then
    return
  end
  self._order_data:TrackOrder()
  star_express_module:on_order_track_start()
end

function M:_on_btn_cancel_tracking_click()
  if self._order_data == nil then
    return
  end
  self._order_data:CancelTrack()
  star_express_module:check_take_off_clothes_on_track_end(self._order_data)
end

function M:_on_btn_move_click()
  if self._order_data == nil or self._order_data.OwnerUid == 0 then
    return
  end
  star_express_module:go_other_mainland(self._order_data, function()
    self.holder:close_self()
  end)
end

function M:play_complete_anim(cb)
  self._animator_helper:SetTriggerWithCallback("accept", cb)
end

function M:play_timeout_reward_roll()
  if not self._pending_timeout_roll then
    return
  end
  self._pending_timeout_roll = false
  self:_do_timeout_reward_roll()
end

function M:play_order_enter_anim(on_finish)
  local function on_enter_anim_end()
    self:play_timeout_reward_roll()
    
    if on_finish ~= nil then
      on_finish()
    end
  end
  
  if self._animator_helper == nil then
    on_enter_anim_end()
    return
  end
  self._animator_helper:SetTriggerWithCallback("in", on_enter_anim_end, false)
end

return M
