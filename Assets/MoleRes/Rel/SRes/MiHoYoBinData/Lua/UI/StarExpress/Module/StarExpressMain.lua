star_express_module = star_express_module or {}
local pending_track_valid_seconds = 120

function star_express_module:is_star_express_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseStarExpress)
end

function star_express_module:try_block_star_express_action_with_tip()
  if not self:is_star_express_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function star_express_module:try_block_star_express_entrance_with_tip()
  if not self:is_star_express_blocked() then
    return false
  end
  if self:has_ongoing_order() then
    return false
  end
  if not self._has_player_data then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function star_express_module:add_event()
  star_express_module:remove_event()
  self._events = {}
  self._events[EventID.onLoadingUIFinish] = pack(self, star_express_module._on_loading_ui_finish)
  self._events[EventID.WorldEdit.Common.OnExitRuntimeEditModeSuccess] = pack(self, star_express_module._on_loading_ui_finish)
  self._events[EventID.LuaShowStarExpressMainTip] = pack(self, star_express_module._on_order_finished)
  self._events[EventID.OnStarExpressRiderLevelUp] = pack(self, star_express_module._on_rider_level_up)
  self._events[EventID.OnStarExpressPlayerDataUpdate] = pack(self, star_express_module._on_player_data_update)
  self._events[EventID.onDailyRefresh] = pack(self, star_express_module._on_daily_refresh)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
  self._has_player_data = nil
  self._pending_open_order_page = nil
  self._pending_resume_working = nil
  star_express_module:_clear_pending_track_order()
end

function star_express_module:_on_loading_ui_finish()
  self._pending_resume_working = true
  CsStarExpressModuleUtil.RefreshPlayerExpressData()
end

function star_express_module:_is_in_star_sea()
  return CsStarSeaUtil.IsCurrentSceneMaterialStar() or CsStarSeaUtil.IsCurrentSceneStarSea()
end

function star_express_module:get_server_tracking_order()
  for _, order_data in ipairs(star_express_module:get_manager_orders()) do
    if order_data.Status == CS.Proto.StarExpressOrderStatus.Accepted and (order_data:IsTrackingCook() or order_data:IsTrackingNpc()) then
      return order_data
    end
  end
  return nil
end

function star_express_module:_resume_working_on_enter()
  local pending_track_order = star_express_module:_take_pending_track_order()
  if (star_express_module:get_server_tracking_order() ~= nil or pending_track_order ~= nil) and not CsStarExpressModuleUtil.IsWorking and not star_express_module:_is_in_star_sea() then
    star_express_module:change_working_state(function()
      star_express_module:_apply_server_tracking_state(pending_track_order)
    end)
    return
  end
  star_express_module:_apply_server_tracking_state(pending_track_order)
end

function star_express_module:_apply_server_tracking_state(pending_track_order)
  if not CsStarExpressModuleUtil.IsWorking then
    star_express_module:clear_delay_put_on_express_clothes()
    star_express_module:take_off_express_clothes()
    return
  end
  if star_express_module:_is_in_star_sea() then
    star_express_module:change_working_state()
    return
  end
  local world_owner_uid = CsGameplayUtilitiesPlayerUtil.GetWorldOwnerUid()
  local tracked_order, tracking_npc_order
  for _, order_data in ipairs(star_express_module:get_manager_orders()) do
    if order_data:IsTrackingNpc() then
      tracking_npc_order = order_data
    end
    if order_data.Status == CS.Proto.StarExpressOrderStatus.Accepted and (order_data:IsTrackingCook() or order_data:IsTrackingNpc()) then
      tracked_order = order_data
    end
    if order_data:IsUniverseOrderAndInOwnerPlanet() then
      if order_data:HasTargetItem() then
        CsStarExpressModuleUtil.AddSubmitInteractionToNpcHouse(order_data.NpcId)
      else
        CsStarExpressModuleUtil.RemoveSubmitInteractionToNpcHouse(order_data.NpcId)
      end
    end
  end
  if pending_track_order ~= nil and tracked_order == nil then
    tracked_order = pending_track_order
  end
  if tracked_order ~= nil then
    tracked_order:TrackOrder()
  end
  CsTrackingModuleUtil.RefreshDicTrackData(TrackType.Feature)
  EventCenter.Broadcast(EventID.OnMapTrackNpc, nil)
  if tracking_npc_order ~= nil then
    if world_owner_uid == tracking_npc_order.OwnerUid then
      EventCenter.Broadcast(EventID.UpdateTrackingInfo, true)
    else
      EventCenter.Broadcast(EventID.UpdateTrackingInfo, false)
    end
  end
  if star_express_module:has_tracking_order() or pending_track_order ~= nil then
    star_express_module:put_on_express_clothes(false)
  else
    star_express_module:clear_delay_put_on_express_clothes()
    star_express_module:take_off_express_clothes()
  end
end

function star_express_module:_set_pending_track_order(order_data)
  self._pending_track_order_id = tostring(order_data.OrderId)
  self._pending_track_expire_time = TimeUtil.ServerUtcTimeSeconds + pending_track_valid_seconds
end

function star_express_module:_clear_pending_track_order()
  self._pending_track_order_id = nil
  self._pending_track_expire_time = nil
end

function star_express_module:_take_pending_track_order()
  local pending_order_id = self._pending_track_order_id
  if pending_order_id == nil then
    return nil
  end
  if TimeUtil.ServerUtcTimeSeconds > (self._pending_track_expire_time or 0) then
    star_express_module:_clear_pending_track_order()
    return nil
  end
  for _, order_data in ipairs(star_express_module:get_manager_orders()) do
    if tostring(order_data.OrderId) == pending_order_id and order_data.Status == CS.Proto.StarExpressOrderStatus.Accepted then
      if not order_data:IsUniverseOrderAndInOwnerPlanet() then
        return nil
      end
      star_express_module:_clear_pending_track_order()
      return order_data
    end
  end
  star_express_module:_clear_pending_track_order()
  return nil
end

function star_express_module:gm_print_all_manager_order_uid()
  local manager_orders = star_express_module:get_manager_orders()
  for i, order_data in ipairs(manager_orders) do
    Logger.LogWarning(tostring(i) .. " 订单的玩家UID : " .. tostring(order_data.OwnerUid))
  end
end

function star_express_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
  self._has_player_data = nil
  self._pending_open_order_page = nil
  self._pending_resume_working = nil
  star_express_module:_clear_pending_track_order()
  self._pending_finish_tips_state = nil
  self._defer_finish_tips = nil
end

function star_express_module:open_main_page()
  if not self._has_player_data then
    self._pending_open_order_page = true
    CsStarExpressModuleUtil.RefreshPlayerExpressData()
    return true
  end
  if self:try_block_star_express_entrance_with_tip() then
    return false
  end
  star_express_module:_open_order_page()
  return true
end

function star_express_module:_open_order_page()
  self._defer_finish_tips = nil
  if star_express_module:is_daily_order_all_finished() then
    UIManagerInstance:open("UI/StarExpress/StarExpressDailyFinishPage", nil)
  else
    UIManagerInstance:open("UI/StarExpress/StarExpressMainPage", nil)
  end
end

function star_express_module:_on_daily_refresh()
  if star_express_module:is_order_page_showing() then
    star_express_module:mark_opened_main_page_today()
    CsStarExpressModuleUtil.RefreshExpressData()
    return
  end
  CsStarExpressModuleUtil.RefreshPlayerExpressData()
end

function star_express_module:is_order_page_showing()
  return UIManagerInstance:is_show("UI/StarExpress/StarExpressMainPage") ~= nil or UIManagerInstance:is_show("UI/StarExpress/StarExpressDailyFinishPage") ~= nil
end

function star_express_module:check_switch_to_order_page(finish_page)
  if star_express_module:get_cur_can_accept_order_num() <= 0 then
    return false
  end
  UIManagerInstance:close_page_with_dialogs_above(finish_page)
  UIManagerInstance:open("UI/StarExpress/StarExpressMainPage", nil)
  return true
end

function star_express_module:_on_player_data_update(is_resume)
  self._has_player_data = true
  if self._pending_resume_working or is_resume == true then
    self._pending_resume_working = nil
    star_express_module:_resume_working_on_enter()
  end
  star_express_module:notify_award_red_point_dirty()
  if not self._pending_open_order_page then
    return
  end
  self._pending_open_order_page = nil
  if self:try_block_star_express_entrance_with_tip() then
    return
  end
  star_express_module:_open_order_page()
end

function star_express_module:open_award_page()
  UIManagerInstance:open("UI/StarExpress/StarExpressAwardPage", nil)
end

function star_express_module:open_manager_page(also_open_main_page)
  if self:try_block_star_express_action_with_tip() then
    return false
  end
  if also_open_main_page then
    star_express_module:open_main_page()
  end
  UIManagerInstance:open("UI/StarExpress/StarExpressManagerPage", nil)
  return true
end

function star_express_module:_on_order_finished()
  local has_ongoing_order = star_express_module:has_ongoing_order()
  local all_finished = not has_ongoing_order and star_express_module:get_cur_can_accept_order_num() <= 0
  local finish_tips_state = all_finished and star_express_module.tips_dialog_state.all_delivered or star_express_module.tips_dialog_state.delivered
  if star_express_module:_should_defer_tips() then
    self._pending_finish_tips_state = finish_tips_state
  else
    star_express_module:open_tips_dialog(finish_tips_state)
  end
  if not has_ongoing_order then
    star_express_module:check_take_off_clothes_on_track_end()
    star_express_module:stop_working_on_no_order()
  end
end

function star_express_module:stop_working_on_no_order()
  star_express_module:clear_delay_put_on_express_clothes()
  if not star_express_module:is_working() then
    return
  end
  star_express_module:change_working_state(function()
    if not star_express_module:is_working() then
      star_express_module:take_off_express_clothes()
    end
  end)
end

function star_express_module:on_order_cancelled(cancelled_order_data)
  star_express_module:check_take_off_clothes_on_track_end(cancelled_order_data)
  if star_express_module:has_ongoing_order() then
    return
  end
  star_express_module:stop_working_on_no_order()
end

function star_express_module:open_tips_dialog(state)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.star_express_finish_tip, {state = state})
end

function star_express_module:_on_rider_level_up()
  self._pending_rider_level_data = {
    rider_level = CsStarExpressModuleUtil.Level,
    total_order_count = CsStarExpressModuleUtil.TotalOrderCount
  }
  if star_express_module:_should_defer_tips() then
    return
  end
  star_express_module:check_open_exp_up_tips_dialog()
end

function star_express_module:is_main_page_showing()
  return UIManagerInstance:is_show("UI/StarExpress/StarExpressMainPage") ~= nil
end

function star_express_module:_should_defer_tips()
  return star_express_module:is_main_page_showing() or self._defer_finish_tips == true
end

function star_express_module:flush_pending_finish_tips()
  if self._defer_finish_tips then
    return
  end
  local state = self._pending_finish_tips_state
  self._pending_finish_tips_state = nil
  if state ~= nil then
    star_express_module:open_tips_dialog(state)
  end
  star_express_module:check_open_exp_up_tips_dialog()
end

function star_express_module:open_category_unlock_dialog(level)
  UIManagerInstance:open("UI/CommonUI/CommonCategoryUnlockDialog", {level = level})
end

function star_express_module:check_open_exp_up_tips_dialog()
  local data = self._pending_rider_level_data
  if data == nil then
    return
  end
  self._pending_rider_level_data = nil
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.star_express_exp_up_tip, data)
end

function star_express_module:is_working()
  return CsStarExpressModuleUtil.IsWorking
end

function star_express_module:change_working_state(callback)
  CsStarExpressModuleUtil.ChangeWorkState(function()
    if not star_express_module:is_working() then
      star_express_module:cancel_all_tracks()
    end
    if callback ~= nil then
      callback()
    end
  end)
end

function star_express_module:cancel_all_tracks()
  star_express_module:clear_delay_put_on_express_clothes()
  star_express_module:_clear_pending_track_order()
  for _, order_data in ipairs(star_express_module:get_manager_orders()) do
    if order_data:IsTrackingCook() or order_data:IsTrackingNpc() then
      order_data:CancelTrack()
    end
  end
end

function star_express_module:on_order_track_start(delay_to_page_close)
  if delay_to_page_close then
    star_express_module:set_delay_put_on_express_clothes()
    return
  end
  star_express_module:put_on_express_clothes(false)
end

function star_express_module:check_take_off_clothes_on_track_end(ignore_order_data)
  star_express_module:clear_delay_put_on_express_clothes()
  star_express_module:_clear_pending_track_order()
  if star_express_module:has_tracking_order(ignore_order_data) then
    return
  end
  star_express_module:take_off_express_clothes()
end

function star_express_module:set_delay_put_on_express_clothes()
  self._put_on_clothes = true
end

function star_express_module:clear_delay_put_on_express_clothes()
  self._put_on_clothes = nil
end

function star_express_module:has_delay_put_on_express_clothes()
  return self._put_on_clothes == true
end

function star_express_module:check_express_clothes_on_close()
  if self._put_on_clothes then
    self._put_on_clothes = nil
    star_express_module:put_on_express_clothes(true)
    return
  end
  if star_express_module:has_tracking_order() then
    star_express_module:put_on_express_clothes(false)
  end
end

function star_express_module:put_on_express_clothes(with_perform)
  CsStarExpressModuleUtil.PutOnCloth(with_perform)
end

function star_express_module:take_off_express_clothes()
  CsStarExpressModuleUtil.TakeOffCloth()
end

function star_express_module:go_other_mainland(order_data, success_callback)
  if self:try_block_star_express_action_with_tip() then
    return
  end
  if not star_express_module:is_working() then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("StarExpress_Manage_Gocheck2", order_data.PlanetName), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), UIUtil.get_text_by_id("StarExpress_Manage_Gocheck1"))
  popup:set_callbacks(function()
    if star_express_module:try_block_star_express_action_with_tip() then
      return
    end
    order_data:TrackOrder()
    social_module:request_visit_player_mainland(social_module.social_transport_entry_source.star_express, order_data.OwnerUid, function(is_success)
      if is_success then
        star_express_module:_set_pending_track_order(order_data)
        success_callback()
      else
        star_express_module:put_on_express_clothes(false)
        star_express_module:submit_order(order_data)
      end
    end)
  end)
  popup:show()
end

function star_express_module:submit_order(order_data)
  if self:try_block_star_express_action_with_tip() then
    return
  end
  if order_data == nil or not star_express_module:is_working() then
    return
  end
  local item_num = back_bag_module:get_item_num(order_data.TargetConfigId)
  if item_num == 0 then
    return
  end
  self._defer_finish_tips = true
  star_express_module:_close_order_page_on_submit()
  order_data:SubmitOrder(function()
    star_express_module:_show_deliver_help_tip()
  end, function()
    self._defer_finish_tips = false
  end)
end

function star_express_module:_close_order_page_on_submit()
  local page = UIManagerInstance:is_show("UI/StarExpress/StarExpressMainPage")
  if page ~= nil and page.close_for_order_action ~= nil then
    page:close_for_order_action()
  end
end

function star_express_module:_show_deliver_help_tip()
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.common_tip, {
    txt = UIUtil.get_text_by_id("StarExpress_Manage_DeliverHelp"),
    on_close = function()
      if not star_express_module._defer_finish_tips then
        return
      end
      star_express_module._defer_finish_tips = false
      star_express_module:flush_pending_finish_tips()
    end
  })
end

function star_express_module:show_confirm_exit_work_pop_up(yes_callback, no_callback)
  local popup = UIUtil.get_confirm_popup()
  popup:set_style(ConfirmPopupStyle.NormalWithoutClose)
  popup:set_texts(UIUtil.get_text_by_id("StarExpress_Manage_UnclothCheck"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(yes_callback, no_callback, no_callback)
  popup:show()
end

function star_express_module:test_finish_order()
  local manager_orders = star_express_module:get_manager_orders()
  for _, order in ipairs(manager_orders) do
    if order.CompleteTime == 0 then
      order:SubmitOrder()
      return
    end
  end
end

return star_express_module
