theme_season_module = theme_season_module or {}

local function _make_merged_sender(event_type)
  return FuncMergeUtil.new(function()
    lua_event_module:send_event(event_type)
  end, {
    same_frame = true,
    leading = false,
    scene_independent = true
  })
end

function theme_season_module:add_event()
  theme_season_module:remove_event()
  local evt = lua_event_module.event_type
  self._send_season_data_changed, self._season_data_changed_ctrl = _make_merged_sender(evt.on_theme_season_data_changed)
  self._send_npc_goods_exchanged, self._npc_goods_exchanged_ctrl = _make_merged_sender(evt.on_npc_goods_exchanged)
  self._events = {}
  self._events[EventID.OnThemeSeasonInfoNotify] = pack(self, theme_season_module._on_season_info_notify)
  self._events[EventID.OnThemeBpGraduateExchangeRsp] = pack(self, theme_season_module._on_graduate_exchange_rsp)
  self._events[EventID.OnThemeBpPurchaseNotify] = pack(self, theme_season_module._on_bp_purchase_notify)
  self._events[EventID.OnThemeBpItemPurchaseRsp] = pack(self, theme_season_module._on_bp_item_purchase_rsp)
  self._events[EventID.OnNpcGoodsExchangeInfoNotify] = pack(self, theme_season_module._on_npc_goods_exchange_notify)
  self._events[EventID.OnNpcGoodsExchangeRsp] = pack(self, theme_season_module._on_npc_goods_exchange_rsp)
  self._events[EventID.OnNpcGoodsRepeatExchangeRsp] = pack(self, theme_season_module._on_npc_goods_repeat_exchange_rsp)
  self._events[EventID.OnThemeSeasonStoryRewardClaimRsp] = pack(self, theme_season_module._on_story_reward_claim_rsp)
  self._events[EventID.OnSeasonDailyMissionNotify] = pack(self, theme_season_module._on_daily_mission_notify)
  self._events[EventID.OnClaimSeasonDailyMissionRewardRsp] = pack(self, theme_season_module._on_claim_daily_reward_rsp)
  self._events[EventID.OnSeasonDailyMissionUpdateNotify] = pack(self, theme_season_module._on_daily_mission_update)
  self._events[EventID.TrackingChange] = pack(self, theme_season_module._on_daily_tracking_change)
  self._events[EventID.OnActivityDataChanged] = pack(self, theme_season_module._on_activity_data_changed)
  self._events[EventID.OnActivityDataAdded] = pack(self, theme_season_module._on_activity_data_changed)
  self._events[EventID.OnActivityListChanged] = pack(self, theme_season_module._on_activity_list_changed)
  self._events[EventID.OnActivityRemoved] = pack(self, theme_season_module._on_activity_list_changed)
  self._events[EventID.OnActivityWindowExistedChanged] = pack(self, theme_season_module._on_activity_list_changed)
  self._events[EventID.OnThemeSeasonExpiredTaskRecordNotify] = pack(self, theme_season_module._on_expired_task_record_notify)
  self._events[EventID.LuaOpenStateNotify] = pack(self, theme_season_module._on_open_state_notify)
  self._events[EventID.LuaOpenStateAllDataNotify] = pack(self, theme_season_module._on_open_state_all_data_notify)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function theme_season_module:remove_event()
  if self._season_data_changed_ctrl then
    self._season_data_changed_ctrl:dispose()
    self._season_data_changed_ctrl = nil
    self._send_season_data_changed = nil
  end
  if self._npc_goods_exchanged_ctrl then
    self._npc_goods_exchanged_ctrl:dispose()
    self._npc_goods_exchanged_ctrl = nil
    self._send_npc_goods_exchanged = nil
  end
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function theme_season_module:_on_season_info_notify(notify)
  self:update_from_notify(notify)
  self:update_season_time_state()
  if notify and notify.ExpiredSeasonTaskIdList then
    self:update_expired_season_task_ids(notify.ExpiredSeasonTaskIdList)
  end
  self._send_season_data_changed()
end

function theme_season_module:_on_graduate_exchange_rsp(rsp)
  if rsp == nil then
    return
  end
  if rsp.Retcode == 0 and 0 < rsp.GraduateConfigId then
    self:add_exchanged_graduate(rsp.GraduateConfigId)
    local cfg = self:get_theme_season_graduate_cfg_by_id(rsp.GraduateConfigId)
    local item_id = cfg and cfg.itemid or 0
    if 0 < item_id then
      common_ui_module:show_reward_dialog(nil, nil, {
        {
          id = item_id,
          num = cfg.itemcount or 1
        }
      })
    end
    lua_event_module:send_event(lua_event_module.event_type.on_theme_bp_graduate_exchanged)
  end
end

function theme_season_module:_on_bp_purchase_notify(notify)
  if notify == nil then
    return
  end
  if notify.ProductId > 0 then
    self:add_purchased_product(notify.ProductId)
    self:invalidate_npc_goods_cache()
    lua_event_module:send_event(lua_event_module.event_type.on_theme_bp_purchased)
    self:open_bp_purchase_success_dialog(notify.ProductId)
  end
end

function theme_season_module:_on_bp_item_purchase_rsp(rsp)
  if rsp == nil then
    return
  end
  if rsp.Retcode == 0 and 0 < rsp.ProductId then
    self:add_purchased_product(rsp.ProductId)
    self:invalidate_npc_goods_cache()
    lua_event_module:send_event(lua_event_module.event_type.on_theme_bp_purchased)
    self:open_bp_purchase_success_dialog(rsp.ProductId)
  else
    Logger.LogWarning("[ThemeSeason] BpItemPurchase failed, retcode=" .. tostring(rsp.Retcode))
  end
end

function theme_season_module:send_npc_goods_exchange(goods_config_ids)
  if goods_config_ids == nil or #goods_config_ids == 0 then
    return
  end
  self._npc_goods_exchange_pending = true
  CsThemeSeasonModuleUtil.SendNpcGoodsExchangeReqBatch(goods_config_ids)
end

function theme_season_module:_on_npc_goods_exchange_notify(notify)
  if notify == nil then
    return
  end
  self:update_npc_exchange_data(notify)
  if self._npc_goods_exchange_pending then
    return
  end
  self._send_npc_goods_exchanged()
end

function theme_season_module:_on_npc_goods_exchange_rsp(rsp)
  self._npc_goods_exchange_pending = false
  if rsp == nil or rsp.Retcode ~= 0 then
    self:_notify_npc_goods_exchanged()
    return
  end
  local id_list = rsp.GoodsConfigIdList
  if id_list == nil or 0 >= id_list.Count then
    self:_notify_npc_goods_exchanged()
    return
  end
  local reward_items = {}
  local bonus_count = 0
  local bonus_npc_id = 0
  for i = 0, id_list.Count - 1 do
    local config_id = id_list[i]
    local npc_id = self:get_npc_id_by_goods_config_id(config_id)
    if 0 < npc_id then
      self:add_npc_exchanged_goods(npc_id, config_id)
    end
    local goods_cfg = self:get_theme_season_npc_goods_cfg_by_id(config_id)
    local item_id = goods_cfg and goods_cfg.itemid or 0
    if 0 < item_id then
      local is_bonus = goods_cfg.bonus == true
      reward_items[#reward_items + 1] = {
        id = item_id,
        num = goods_cfg.itemcount or 0,
        bonus = is_bonus
      }
      if is_bonus then
        bonus_count = bonus_count + 1
        bonus_npc_id = npc_id
      end
    end
  end
  self:invalidate_npc_goods_cache()
  if 0 < #reward_items then
    if 0 < bonus_count then
      if self:start_npc_bonus_perform(bonus_npc_id, reward_items, 1 < bonus_count, pack(self, theme_season_module._notify_npc_goods_exchanged)) then
        return
      end
      self:open_npc_goods_reward_dialog(reward_items)
    else
      common_ui_module:show_reward_dialog(nil, nil, reward_items)
    end
  end
  self:_notify_npc_goods_exchanged()
end

function theme_season_module:_notify_npc_goods_exchanged()
  if self._send_npc_goods_exchanged then
    self._send_npc_goods_exchanged()
  end
end

function theme_season_module:send_npc_goods_repeat_exchange(goods_config_id, count)
  if (goods_config_id or 0) <= 0 or (count or 0) <= 0 then
    return
  end
  CsThemeSeasonModuleUtil.SendNpcGoodsRepeatExchangeReq(goods_config_id, count)
end

function theme_season_module:_on_npc_goods_repeat_exchange_rsp(rsp)
  if rsp == nil or rsp.Retcode ~= 0 then
    return
  end
  local goods_cfg = self:get_theme_season_npc_goods_cfg_by_id(rsp.GoodsConfigId)
  local item_id = goods_cfg and goods_cfg.itemid or 0
  local count = rsp.Count or 0
  if 0 < item_id and 0 < count then
    common_ui_module:show_reward_dialog(nil, nil, {
      {
        id = item_id,
        num = (goods_cfg.itemcount or 0) * count
      }
    })
  end
end

function theme_season_module:_on_story_reward_claim_rsp(rsp)
  if rsp == nil then
    return
  end
  if rsp.Retcode == 0 and 0 < rsp.BpStoryId then
    self:add_claimed_story_reward(rsp.BpStoryId)
    local reward_items = self:get_story_reward_items(rsp.BpStoryId)
    if reward_items and 0 < #reward_items then
      common_ui_module:show_reward_dialog(nil, nil, reward_items)
    end
    self._send_season_data_changed()
  end
end

function theme_season_module:_on_activity_data_changed(activity_id)
  local season_activity_id = self:get_season_activity_id()
  if 0 < season_activity_id and season_activity_id == activity_id then
    self:update_season_time_state()
    self._send_season_data_changed()
    return
  end
  if self:is_season_story_chapter_activity(activity_id) then
    self._send_season_data_changed()
  end
end

function theme_season_module:_on_activity_list_changed()
  if self:get_cur_season_id() <= 0 then
    return
  end
  self:update_season_time_state()
  self._send_season_data_changed()
end

function theme_season_module:_on_open_state_notify(state_type)
  if state_type == OpenStateType.OpenStateWorldStationPerformance or state_type == OpenStateType.OpenStateThemeSeasonConchDoor then
    self._send_season_data_changed()
    return
  end
  if state_type ~= OpenStateType.OpenStateThemeSeason then
    return
  end
  self:update_season_time_state()
  self._send_season_data_changed()
end

function theme_season_module:_on_open_state_all_data_notify()
  self._send_season_data_changed()
end

function theme_season_module:_on_daily_mission_notify(notify)
  local old_group_id = self._cur_daily_tracking_group_id or 0
  self:update_from_daily_notify(notify)
  lua_event_module:send_event(lua_event_module.event_type.on_season_daily_mission_changed)
  local group_id = self:get_daily_group_id()
  if 0 < group_id then
    self._cur_daily_tracking_group_id = group_id
  end
  if not self:_should_auto_track_daily_mission(old_group_id, group_id) then
    return
  end
  self:_enqueue_daily_mission_tracking(group_id)
end

function theme_season_module:_should_auto_track_daily_mission(old_group_id, group_id)
  if old_group_id ~= 0 and old_group_id ~= group_id then
    self._daily_tracking_first_login_handled = true
    return true
  end
  if not TimeUtil.IsTodayFirstLogin then
    return false
  end
  if not self._daily_tracking_first_login_handled then
    self._daily_tracking_first_login_handled = true
    return true
  end
  return false
end

function theme_season_module:_enqueue_daily_mission_tracking(group_id)
  local mission_list = self:get_daily_mission_list()
  if group_id <= 0 or mission_list == nil or #mission_list <= 0 then
    self._pending_daily_tracking_group_id = 0
    return
  end
  self._pending_daily_tracking_group_id = group_id
  self:_try_enqueue_daily_mission_tracking()
end

function theme_season_module:_try_enqueue_daily_mission_tracking()
  if UIIdleDetectManagerIns == nil then
    return
  end
  local group_id = self._pending_daily_tracking_group_id
  UIIdleDetectManagerIns:enqueue_after_daily_process_transaction("theme_season_daily_tracking", function()
    return self:_execute_daily_mission_tracking(group_id)
  end)
end

function theme_season_module:_execute_daily_mission_tracking(group_id)
  if self._pending_daily_tracking_group_id ~= group_id or self:get_daily_group_id() ~= group_id then
    return true
  end
  if not self:is_season_active() or self:is_theme_season_entry_hidden() then
    self._pending_daily_tracking_group_id = 0
    return true
  end
  local mission_list = self:get_daily_mission_list()
  if mission_list == nil or #mission_list <= 0 then
    self._pending_daily_tracking_group_id = 0
    return true
  end
  local feature_type = tracking_module.track_type.feature
  local source_type = tracking_module.data_source_type.theme_season_daily_task
  if tracking_module:is_tracking_by_track_type(feature_type, source_type, group_id) then
    self:_prepare_daily_tracking_new_anim(group_id)
    EventCenter.Broadcast(EventID.LuaTrackingChange, nil)
    return true
  end
  self._waiting_daily_tracking_confirm = true
  tracking_module:set_tracking_by_data_change(feature_type, source_type, group_id, true, true)
  return true
end

function theme_season_module:_on_daily_tracking_change()
  if not self._waiting_daily_tracking_confirm then
    return
  end
  local group_id = self._pending_daily_tracking_group_id
  local feature_type = tracking_module.track_type.feature
  local source_type = tracking_module.data_source_type.theme_season_daily_task
  if group_id <= 0 or not tracking_module:is_tracking_by_track_type(feature_type, source_type, group_id) then
    return
  end
  self:_prepare_daily_tracking_new_anim(group_id)
end

function theme_season_module:_should_keep_memo_tracking()
  local memo_type = tracking_module.track_type.memo
  return tracking_module:is_cur_track_type(memo_type) and tracking_module:is_can_tracking(memo_type)
end

function theme_season_module:_prepare_daily_tracking_new_anim(group_id)
  local feature_type = tracking_module.track_type.feature
  local source_type = tracking_module.data_source_type.theme_season_daily_task
  if group_id <= 0 or not tracking_module:is_tracking_by_track_type(feature_type, source_type, group_id) then
    return
  end
  if self:_should_keep_memo_tracking() then
    CsTrackingModuleUtil.RefreshDicTrackData(TrackType.Feature)
    CsTrackingModuleUtil.ClearLastChangeInfoByTrackType(feature_type)
  else
    tracking_module:set_cur_track_type(feature_type)
    CsTrackingModuleUtil.RefreshDicTrackData(TrackType.Feature)
    CsTrackingModuleUtil.SetLastChangeInfo(TrackingChangeType.New, feature_type, source_type, group_id)
  end
  self._pending_daily_tracking_group_id = 0
  self._waiting_daily_tracking_confirm = false
end

function theme_season_module:_clear_daily_mission_tracking()
  local group_id = self:get_daily_group_id()
  if group_id <= 0 then
    return
  end
  local feature_type = tracking_module.track_type.feature
  local source_type = tracking_module.data_source_type.theme_season_daily_task
  if not tracking_module:is_tracking_by_track_type(feature_type, source_type, group_id) then
    return
  end
  tracking_module:set_tracking_by_data_change(feature_type, source_type, group_id, false, false)
end

function theme_season_module:_on_claim_daily_reward_rsp(rsp)
  if rsp == nil then
    return
  end
  if rsp.Retcode == 0 then
    self:apply_daily_reward_claimed(rsp.TrackerId)
    local mission_list = self:get_daily_mission_list()
    local all_reward_claimed = 0 < #mission_list
    for i = 1, #mission_list do
      if self:get_daily_mission_state(mission_list[i].tracker_id) ~= self.DAILY_MISSION_STATE.CLAIMED then
        all_reward_claimed = false
        break
      end
    end
    if all_reward_claimed then
      self:_clear_daily_mission_tracking()
    end
  else
    self:clear_reward_pending(rsp.TrackerId)
  end
  lua_event_module:send_event(lua_event_module.event_type.on_season_daily_mission_reward, rsp)
end

function theme_season_module:_on_daily_mission_update(notify)
  local tracker_id = notify and notify.TrackerId or 0
  local mission = self:get_daily_mission_by_tracker(tracker_id)
  local was_finished = mission and mission.is_finish
  local has_new_finished_mission = notify and notify.IsFinishConditionMet and not was_finished
  self:update_from_daily_mission_update(notify)
  if has_new_finished_mission and self:is_season_active() and not self:is_theme_season_entry_hidden() then
    local events = self._events
    CsTimerManagerUtil.Invoke(0.2, function()
      if self._events ~= events then
        return
      end
      if level_module:is_loading() then
        UIIdleDetectManagerIns:enqueue_after_loading_transaction("theme_season_daily_mission_tip", function()
          hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.theme_season_daily_mission_tip)
          return true
        end)
      else
        hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.theme_season_daily_mission_tip)
      end
    end, TimerTickPhase.UpdateCoroutine, CsTimerManagerUtil.SCENE_INDEPENDENT)
  end
  lua_event_module:send_event(lua_event_module.event_type.on_season_daily_mission_update, tracker_id)
end

function theme_season_module:_on_expired_task_record_notify()
  local task_ids = CsThemeSeasonModuleUtil.GetExpiredSeasonTaskIds()
  self:update_expired_season_task_ids(task_ids)
  if task_ids then
    for _, task_id in ipairs(list_to_table(task_ids)) do
      CsMemoModuleUtil.RemoveTaskMemoNode(task_id)
    end
  end
  lua_event_module:send_event(lua_event_module.event_type.on_theme_season_expired_task)
end

return theme_season_module
