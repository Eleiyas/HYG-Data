local M = G.Class("TrackingMainPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._is_init = false
  self.config.prefab_path = "UI/Tracking/TrackingMainPanel"
  self._cur_track_type = tracking_module.track_type.none
  self._top_condition_item = nil
  self._permanent_panel = nil
  self._is_need_refresh = false
  self._cur_track_type_cache = tracking_module.track_type.none
  self._all_tracking_data = nil
  self._is_hide_close_listener = false
  self._is_gamepad_interact_enable = false
  self._is_hide_tog = false
end

function M:set_hide_tog(is_hide)
  self._is_hide_tog = is_hide == true
  if not is_null(self._permanent_panel) then
    self._permanent_panel:set_block_jump(self._is_hide_tog)
  end
  if not is_null(self._trans_tog_parent) then
    self:_refresh_tog_show_state()
  end
  if not is_null(self._trans_shortcut) then
    self:_refresh_joystick_shortcut()
  end
end

function M:on_create()
  base.on_create(self)
  self._permanent_panel = self:add_panel("UI/Tracking/TrackingPermanentPanel", self._trans_tracking_permanent_panel)
  self._permanent_panel:set_block_jump(self._is_hide_tog)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_need_refresh = true
  tracking_module:reset_cur_tracking()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._is_need_refresh then
    if self._permanent_panel:is_play_animation() then
      return
    end
    self:_refresh()
    self._is_need_refresh = false
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  if self._refresh_plan_timer_id ~= nil then
    CsTimerManagerUtil.StopTimer(self._refresh_plan_timer_id)
    self._refresh_plan_timer_id = nil
  end
  base.on_destroy(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.TrackingMat, pack_with_3c(self, function()
    self._permanent_panel:on_btn_tracking_mat_state_change(true)
  end), ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.TrackingMat, pack_with_3c(self, function()
    self._permanent_panel:on_btn_tracking_mat_state_change(false)
  end), ActionType.EType.ButtonReleased)
  InputActionUtil.bind_d_pad_horizontal(self, M._on_dpad_switch_tab)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnTaskConditionChange, function(task_id)
    if not self.trans.gameObject.activeInHierarchy then
      self:_merge_refresh_tracking_data_plan()
      return
    end
    self:_check_memo_is_finish()
  end)
  self:add_evt_listener(EventID.LuaChangePacket, function(change_data)
    if not self.trans.gameObject.activeInHierarchy then
      self:_merge_refresh_tracking_data_plan()
      return
    end
    self:_check_feature_is_finish()
  end)
  self:add_evt_listener(EventID.LuaActivityTrackingItemChange, function()
    CsTrackingModuleUtil.RefreshDicTrackData(tracking_module.track_type.feature)
    if not self.trans.gameObject.activeInHierarchy then
      return
    end
    tracking_module:reset_cur_tracking()
    self._is_need_refresh = true
  end)
  self:add_lua_listener(lua_event_module.event_type.update_achieve_ntf, function()
    if not self.trans.gameObject.activeInHierarchy then
      self:_merge_refresh_tracking_data_plan()
      return
    end
    self:_check_feature_is_finish()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_season_daily_mission_update, function()
    if not self.trans.gameObject.activeInHierarchy then
      self:_merge_refresh_tracking_data_plan()
      return
    end
    self:_check_feature_is_finish()
  end)
  self:add_evt_listener(EventID.LuaTrackingChange, function(info)
    if not self.trans.gameObject.activeInHierarchy then
      return
    end
    self._is_need_refresh = true
  end)
  self:add_evt_listener(EventID.LuaTrackTypeChange, function(tracking_type)
    if not self.trans.gameObject.activeInHierarchy then
      return
    end
    if self._permanent_panel:is_play_animation() then
      self._is_need_refresh = true
      return
    end
    if self._cur_track_type == tracking_module.track_type.feature and tracking_module:has_finish_change(tracking_module.track_type.feature) then
      self._is_need_refresh = true
      return
    end
    if tracking_type == tracking_module.track_type.memo then
      self._tog_memo.isOn = true
    elseif tracking_type == tracking_module.track_type.feature then
      self._tog_feature.isOn = true
    end
  end)
  self:add_evt_listener(EventID.UpdateTrackingInfo, function(is_show_track)
    self:_refresh_tracking_data_plan()
    self._permanent_panel:refresh_tracking()
    if is_show_track then
      self:_refresh_blurry_tracking_ui()
    end
  end)
  self:add_evt_listener(EventID.ForceUpdateTrackingData, function()
    self:_refresh_data()
    self._permanent_panel:force_update_tracking_data()
  end)
  self:add_evt_listener(EventID.RefreshBlurryTracking, function()
    self:_refresh_blurry_tracking_ui()
  end)
  self:add_evt_listener(EventID.LuaOpenStateNotify, function()
    self:_refresh_tog_show_state()
    self._is_need_refresh = true
  end)
  self:add_evt_listener(EventID.OnTrackingExpired, function()
    self._is_need_refresh = true
  end)
  self:add_evt_listener(EventID.OnTrackingFreezeChange, function(is_freeze)
    self._is_need_refresh = true
  end)
  self:add_evt_listener(EventID.OnMapTrackNpc, function()
    self._is_need_refresh = true
  end)
  self:add_lua_listener(lua_event_module.event_type.tracking_completed_anim_play_over, function()
    if not self.trans.gameObject.activeInHierarchy then
      return
    end
    self._is_need_refresh = true
  end)
  self:add_lua_listener(lua_event_module.event_type.close_item_info, function()
    self._permanent_panel:refresh_mat_item_select_state()
  end)
  self:add_lua_listener(lua_event_module.event_type.cut_tracking_target, function(index)
    self._permanent_panel:set_tracking_target(index)
  end)
  self:add_evt_listener(EventID.TalkRabbitUIVisibleChange, function()
    if not self.trans.gameObject.activeInHierarchy then
      return
    end
    self._is_need_refresh = true
  end)
  self:add_lua_listener(lua_event_module.event_type.on_menu_wheel_state_change, pack(self, M._refresh_gamepad_interact))
end

function M:_add_ui_listener()
  self:bind_callback(self._tog_memo, pack(self, M._on_tog_memo_click))
  self:bind_callback(self._tog_feature, pack(self, M._on_tog_feature_click))
end

function M:_on_tog_memo_click(is_on)
  if is_on then
    if not self._is_init then
      return
    end
    if self._is_hide_tog then
      return
    end
    if self._cur_track_type == tracking_module.track_type.memo then
      return
    end
    self._cur_track_type = tracking_module.track_type.memo
    tracking_module:set_cur_track_type(self._cur_track_type)
    if self._permanent_panel:is_play_animation() then
      self._cur_track_type_cache = tracking_module.track_type.none
      self._permanent_panel:interrupt_animation_and_refresh(self._cur_track_type)
      self:_refresh_top_tips_ui()
    else
      self:_tog_change()
    end
  end
end

function M:_on_tog_feature_click(is_on)
  if is_on then
    if not self._is_init then
      return
    end
    if self._is_hide_tog then
      return
    end
    if self._cur_track_type == tracking_module.track_type.feature then
      return
    end
    self._cur_track_type = tracking_module.track_type.feature
    tracking_module:set_cur_track_type(self._cur_track_type)
    local feature_tracking_data = self._all_tracking_data and self._all_tracking_data[tracking_module.track_type.feature]
    if not_null(feature_tracking_data) and feature_tracking_data.source_type == tracking_module.data_source_type.activity then
      CsTrackingModuleUtil.RefreshDicTrackData(tracking_module.track_type.feature)
      self._all_tracking_data[tracking_module.track_type.feature] = tracking_module:get_track_data_by_track_type(tracking_module.track_type.feature)
    end
    if self._permanent_panel:is_play_animation() then
      self._cur_track_type_cache = tracking_module.track_type.none
      self._permanent_panel:interrupt_animation_and_refresh(self._cur_track_type)
      self:_refresh_top_tips_ui()
    else
      self:_tog_change()
    end
  end
end

function M:_refresh_gamepad_interact(is_enable)
  self._is_gamepad_interact_enable = is_enable == true
  self:_refresh_joystick_shortcut()
end

function M:_on_dpad_switch_tab(action)
  if not self._is_gamepad_interact_enable then
    return false
  end
  if self._is_hide_tog then
    return false
  end
  local tog
  if InputActionUtil.is_left(action) then
    tog = self._tog_memo
  elseif InputActionUtil.is_right(action) then
    tog = self._tog_feature
  else
    return false
  end
  if self._is_init and not is_null(tog) and tog.gameObject.activeInHierarchy then
    tog.isOn = true
  end
  return true
end

function M:_refresh_joystick_shortcut()
  if self._trans_shortcut == nil then
    return
  end
  UIUtil.set_active(self._trans_shortcut, self._is_gamepad_interact_enable == true)
end

function M:_refresh()
  if self:_check_feature_change_finish() then
    return
  end
  if self:_check_memo_is_finish() then
    return
  end
  if self:_check_feature_is_finish() then
    return
  end
  self._is_init = true
  self:_refresh_data()
  self:_refresh_top_tips_ui()
  self:_refresh_tog_show_state()
  self:_refresh_red_point_feature()
  UIUtil.set_active(self._trans_content, true)
  if self._is_hide_tog then
    self._cur_track_type = tracking_module.track_type.memo
    self:_tog_change()
  elseif tracking_module:is_cur_track_type(tracking_module.track_type.feature) then
    if self._tog_feature.isOn then
      if self._cur_track_type == tracking_module.track_type.feature then
        self:_tog_change()
      else
        self:_on_tog_feature_click(true)
      end
    else
      self._tog_feature.isOn = true
    end
  elseif self._tog_memo.isOn then
    if self._cur_track_type == tracking_module.track_type.memo then
      self:_tog_change()
    else
      self:_on_tog_memo_click(true)
    end
  else
    self._tog_memo.isOn = true
  end
  local is_memo_unlocked = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateTaskBoard)
  local is_show = is_memo_unlocked or tracking_module:is_can_tracking(tracking_module.track_type.feature) or tracking_module:is_can_tracking(tracking_module.track_type.memo) or tracking_module:is_show_top() or self._permanent_panel:is_play_animation()
  local is_show_talking_rabbit = self:_is_show_talking_rabbit()
  local is_show_interview = self:_is_show_interview()
  if is_show_interview then
    is_show_talking_rabbit = false
  end
  is_show = is_show and not is_show_talking_rabbit and not is_show_interview
  UIUtil.set_active(self._trans_content, is_show)
  if is_show then
    self:_refresh_blurry_tracking_ui()
    UIUtil.set_active(self._obj_not_tracking_tips, false)
  end
  if is_show_talking_rabbit then
    self:show_talking_rabbit_panel()
  else
    self:hide_talking_rabbit_panel()
  end
  self:_refresh_joystick_shortcut()
end

function M:_refresh_data()
  self._all_tracking_data = {}
  self._all_tracking_data[tracking_module.track_type.memo] = tracking_module:get_track_data_by_track_type(tracking_module.track_type.memo)
  self._all_tracking_data[tracking_module.track_type.feature] = tracking_module:get_track_data_by_track_type(tracking_module.track_type.feature)
end

function M:_tog_change()
  if self._all_tracking_data == nil then
    return
  end
  self._permanent_panel:refresh(self._cur_track_type)
  self:_refresh_top_tips_ui()
end

function M:_refresh_tog_show_state()
  local is_open = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFunctionMemorandum)
  UIUtil.set_active(self._tog_feature, is_open)
  UIUtil.set_active(self._trans_tog_parent, not self._is_hide_tog)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_tog_parent)
end

function M:rebuild_content()
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_content)
end

function M:get_cur_tracking_data()
  if self._all_tracking_data == nil then
    self:_refresh_data()
  end
  return self._all_tracking_data[self._cur_track_type]
end

function M:refresh_data_by_finish()
  self:_refresh_data()
end

function M:set_tracking_type_by_cache()
  if self._cur_track_type_cache ~= self._cur_track_type and self._cur_track_type_cache ~= tracking_module.track_type.none then
    tracking_module:set_cur_track_type(self._cur_track_type_cache)
    self._cur_track_type_cache = tracking_module.track_type.none
  end
  self._is_need_refresh = true
end

function M:_refresh_tracking_data_plan()
  for _, data in pairs(self._all_tracking_data or {}) do
    data.data:UpdateNodeProgress()
  end
end

function M:_merge_refresh_tracking_data_plan()
  if self._refresh_plan_timer_id ~= nil then
    return
  end
  self._refresh_plan_timer_id = CsTimerManagerUtil.InvokeNextFrame(function()
    self._refresh_plan_timer_id = nil
    self:_refresh_tracking_data_plan()
  end, TimerTickPhase.UpdateCoroutine, CsTimerManagerUtil.SCENE_INDEPENDENT)
end

function M:_refresh_red_point_feature()
  local feature_tracking_data = self._all_tracking_data[tracking_module.track_type.feature]
  local red_state = RedPointType.None
  if not_null(feature_tracking_data) and feature_tracking_data.data:IsFinish() then
    if feature_tracking_data.source_type == tracking_module.data_source_type.theme_season_daily_task then
      if theme_season_module:has_daily_claimable() then
        red_state = RedPointType.StrongRP
      end
    else
      red_state = RedPointType.StrongRP
    end
  end
  self._red_point_feature:ShowRedPoint(red_state)
end

function M:_check_feature_change_finish()
  local feature = tracking_module.track_type.feature
  if not tracking_module:has_finish_change(feature) then
    return false
  end
  if self._is_hide_tog then
    return false
  end
  if self._cur_track_type ~= feature then
    CsTrackingModuleUtil.ClearLastChangeInfoByTrackType(feature)
    return false
  end
  self._is_init = true
  self:_refresh_data()
  self:_refresh_top_tips_ui()
  self:_refresh_tog_show_state()
  self:_refresh_red_point_feature()
  UIUtil.set_active(self._trans_content, true)
  self:_tog_change()
  return true
end

function M:_check_memo_is_finish()
  if self._top_condition_item ~= nil then
    self._top_condition_item:refresh_plan()
  end
  if self._all_tracking_data == nil then
    return false
  end
  local memo_tracking_data = self._all_tracking_data[tracking_module.track_type.memo]
  if not_null(memo_tracking_data) and tracking_module:is_tracking_by_track_type(tracking_module.track_type.memo, memo_tracking_data.source_type, memo_tracking_data.source_id) then
    self:_refresh_tracking_data_plan()
    if memo_tracking_data.data:IsFinish() and self._cur_track_type ~= tracking_module.track_type.memo then
      self._cur_track_type_cache = self._cur_track_type
      self._tog_memo.isOn = true
      return true
    end
    self._is_need_refresh = true
  end
  return false
end

function M:_check_feature_is_finish()
  if self._all_tracking_data == nil then
    return false
  end
  local is_refresh_data = false
  local feature_tracking_data = self._all_tracking_data[tracking_module.track_type.feature]
  if not_null(feature_tracking_data) and self._cur_track_type ~= tracking_module.track_type.feature and not feature_tracking_data.data:IsFinish() then
    is_refresh_data = true
    self:_refresh_tracking_data_plan()
    if feature_tracking_data.data:IsFinish() then
      self._cur_track_type_cache = self._cur_track_type
      self._tog_feature.isOn = true
      return true
    else
      feature_tracking_data.data:InitNodeIsPlayAnimState()
    end
  end
  if not is_refresh_data then
    self:_refresh_tracking_data_plan()
  end
  self._is_need_refresh = true
  self:_refresh_red_point_feature()
  return false
end

function M:_refresh_top_tips_ui()
  local top_data, is_show = self:_refresh_top_tips_show_state()
  if not is_show then
    return
  end
  if not is_null(self._top_condition_item) then
    self._top_condition_item:refresh(nil)
  end
  if self._top_condition_item == nil then
    self._top_condition_item = self:add_panel(memo_module.memo_hud_condition_item_cls_name, self._trans_item_condition_top)
    self:bind_callback(self._top_condition_item:get_btn(), function()
      if self._is_hide_tog then
        return
      end
      memo_module:open_memo_page(true)
    end)
  end
  local tracking_data = tracking_module:create_lua_track_data(top_data.trackingData, tracking_module.track_type.memo)
  local node_infos = tracking_data.tracking_tree.node_infos
  self._top_condition_item:refresh(node_infos[1], false, 1)
end

function M:_refresh_top_tips_show_state()
  local top_data = memo_module:get_top_memo_node_data()
  local is_show = not is_null(top_data) and self._cur_track_type == tracking_module.track_type.memo and tracking_module:get_is_show_memo_top_item()
  UIUtil.set_active(self._trans_item_condition_top, is_show)
  return top_data, is_show
end

function M:_refresh_blurry_tracking_ui()
  local is_show = tracking_module:is_in_blurry_tracking()
  UIUtil.set_active(self._trans_blurry_tracking_tips, is_show)
  if not is_show then
    return
  end
  local tracking_data = tracking_module:get_track_data_by_track_type(self._cur_track_type)
  if is_null(tracking_data) then
    return
  end
  local tracking_node = tracking_data.tracking_tree.node_infos[tracking_data.data.CurTrackingIndex + 1]
  if is_null(tracking_node) then
    return
  end
  local item_id = tracking_node:GetTrackingItemId()
  if 0 < item_id then
    item_module:set_item_icon(self._img_blurry_tracking_icon, item_id, nil, nil, self:get_load_proxy())
    return
  end
  local tag = tracking_node:GetTrackingTag()
  if 0 < tag then
    UIUtil.set_image(self._img_blurry_tracking_icon, TagUtil.get_tag_icon(tag), self:get_load_proxy())
  end
end

function M:_is_show_talking_rabbit()
  return GameplayUtilities_LlmaiNpc.GouhuotuCanShowTalkingRabbit()
end

function M:show_talking_rabbit_panel()
  if is_null(self._talking_rabbit_panel) then
    self._talking_rabbit_panel = self:add_panel_async("UI/Tracking/TalkingRabbitPanel", nil, self._trans_root)
  end
  self._talking_rabbit_panel:change_state(EUIState.Show)
end

function M:hide_talking_rabbit_panel()
  if is_null(self._talking_rabbit_panel) then
    return
  end
  self._talking_rabbit_panel:change_state(EUIState.Hide)
end

function M:_is_show_interview()
  return goodman_interview_module:is_active()
end

return M
