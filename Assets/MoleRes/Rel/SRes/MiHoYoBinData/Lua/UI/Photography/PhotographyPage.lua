local M = G.Class("PhotographyPage", G.UIWindow)
local base = G.UIWindow
local bubble_tip_data = require("UI/NpcBubble/NpcBubbleScrollListTipData")
local default_self_portrait_pos_id = 2000
local tracking_item_cls = "UI/Photography/PhotographyTaskTrackingItem"
local condition_item_cls = "UI/Photography/PhotographyTaskConditionItem"
local fly_item_cls = "UI/Photography/FlyItem"
local PhotographyMode = {
  ThirdPerson = 1,
  FirstPerson = 2,
  SelfPortrait = 3
}
local switch_btn_state = {select = 0, unselect = 1}
local dial_cfg = {}
dial_cfg[PhotographyMode.ThirdPerson] = {
  ratio_and_angle = {},
  dial_index = 2,
  max_camera_ratio_angle = 60,
  min_camera_ratio_angle = -60
}
table.insert(dial_cfg[PhotographyMode.ThirdPerson].ratio_and_angle, {
  angle = -60,
  ratio = 0.5,
  fov_ratio = 1
})
table.insert(dial_cfg[PhotographyMode.ThirdPerson].ratio_and_angle, {
  angle = -30,
  ratio = 0.75,
  fov_ratio = 0.662
})
table.insert(dial_cfg[PhotographyMode.ThirdPerson].ratio_and_angle, {
  angle = 0,
  ratio = 1,
  fov_ratio = 0.371
})
table.insert(dial_cfg[PhotographyMode.ThirdPerson].ratio_and_angle, {
  angle = 30,
  ratio = 1.5,
  fov_ratio = 0.16
})
table.insert(dial_cfg[PhotographyMode.ThirdPerson].ratio_and_angle, {
  angle = 60,
  ratio = 2,
  fov_ratio = 0.001
})
dial_cfg[PhotographyMode.FirstPerson] = {
  ratio_and_angle = {},
  dial_index = 2,
  max_camera_ratio_angle = 60,
  min_camera_ratio_angle = -60
}
table.insert(dial_cfg[PhotographyMode.FirstPerson].ratio_and_angle, {
  angle = -60,
  ratio = 0.5,
  fov_ratio = 1
})
table.insert(dial_cfg[PhotographyMode.FirstPerson].ratio_and_angle, {
  angle = -30,
  ratio = 0.75,
  fov_ratio = 0.662
})
table.insert(dial_cfg[PhotographyMode.FirstPerson].ratio_and_angle, {
  angle = 0,
  ratio = 1,
  fov_ratio = 0.371
})
table.insert(dial_cfg[PhotographyMode.FirstPerson].ratio_and_angle, {
  angle = 30,
  ratio = 1.5,
  fov_ratio = 0.16
})
table.insert(dial_cfg[PhotographyMode.FirstPerson].ratio_and_angle, {
  angle = 60,
  ratio = 2,
  fov_ratio = 1.0E-4
})
dial_cfg[PhotographyMode.SelfPortrait] = {
  ratio_and_angle = {},
  dial_index = 1,
  max_camera_ratio_angle = 72,
  min_camera_ratio_angle = -52.5
}
local expression_refresh_frame = 5
local expression_panel_cls = "UI/Photography/PhotographyExpressionPanel"
local preview_panel_cls = "UI/Photography/PhotoPreviewPanel"
local setting_panel_cls = "UI/Photography/PhotographSettingPanel"
local invite_npc_panel_cls = "UI/Photography/PhotographyInviteNpcPanel"
local hide_big_wheel_time = 0.3
local lerp_dop_time = 0.5
local far_clip_plane = 10

function M:build_dial_cfg(photogrphy_type, ratio_min, ration_max, ratio_center, fov_ratio_min, fov_ratio_max, fov_ratio_center, gear_count, is_smooth)
  local min_angle = dial_cfg[photogrphy_type].min_camera_ratio_angle
  local max_angle = dial_cfg[photogrphy_type].max_camera_ratio_angle
  for i = 1, gear_count do
    local t = (i - 1) / (gear_count - 1)
    local angle = Mathf.Lerp(min_angle, max_angle, t)
    local ratio, fov_ratio
    if angle < 0 then
      local ratio_t = angle / min_angle
      local fov_t = is_smooth and 3 * ratio_t * ratio_t - 2 * ratio_t * ratio_t * ratio_t or ratio_t
      ratio = Mathf.Lerp(ratio_center, ratio_min, ratio_t)
      fov_ratio = Mathf.Lerp(fov_ratio_center, fov_ratio_max, fov_t)
    else
      local ratio_t = angle / max_angle
      local fov_t = is_smooth and 3 * ratio_t * ratio_t - 2 * ratio_t * ratio_t * ratio_t or ratio_t
      ratio = Mathf.Lerp(ratio_center, ration_max, ratio_t)
      fov_ratio = Mathf.Lerp(fov_ratio_center, fov_ratio_min, fov_t)
    end
    table.insert(dial_cfg[photogrphy_type].ratio_and_angle, {
      angle = angle,
      ratio = ratio,
      fov_ratio = fov_ratio
    })
  end
end

function M:build_dial()
  table.clear(dial_cfg[PhotographyMode.SelfPortrait].ratio_and_angle)
  table.clear(dial_cfg[PhotographyMode.FirstPerson].ratio_and_angle)
  table.clear(dial_cfg[PhotographyMode.ThirdPerson].ratio_and_angle)
  local self_portrait_cfg = ExcelDataUtil.get_value(typeof(BPhotoFovCfg), 1)
  local first_person_cfg = ExcelDataUtil.get_value(typeof(BPhotoFovCfg), 3)
  local third_person_cfg = ExcelDataUtil.get_value(typeof(BPhotoFovCfg), 2)
  self:build_dial_cfg(PhotographyMode.SelfPortrait, self_portrait_cfg.startnum, self_portrait_cfg.endnum, self_portrait_cfg.median, 0.001, 1, 0.5, self_portrait_cfg.num, false)
  self:build_dial_cfg(PhotographyMode.FirstPerson, first_person_cfg.startnum, first_person_cfg.endnum, first_person_cfg.median, 0.001, 1, 0.371, first_person_cfg.num, true)
  self:build_dial_cfg(PhotographyMode.ThirdPerson, third_person_cfg.startnum, third_person_cfg.endnum, third_person_cfg.median, 0.001, 1, 0.371, third_person_cfg.num, true)
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Photography/CameraPage"
  self.config.type = EUIType.Page
  self.config.player_ctrl_cfg = {
    ctrl_cfg = {
      move = true,
      camera = true,
      ability = false
    },
    extra_cfg = {
      replace_rotate_allow_action = true,
      rotate_allow_action = ActionType.Act.CameraRAllowed,
      rotate_allow_check_click_ui = true
    }
  }
  self.config.ability_name = ""
  self.config.auto_ability = false
  self.config.enable_ui_state = false
  self._is_on_capture_flsh = false
  self._capture_flash_time = 0
  self._capture_flash_percent = 0
  self._capture_flash_duration = 0
  self._capture_flash_difference = 0
  self._last_focus_guid = -1
  self._big_wheel_showing = false
  self._hide_big_wheel_timer = 0
  self._timer_tick = false
  self._dial_angle = 0
  self._val_per_pix = 0.00273224043715847
  self.allow_rotate_mode_is_on = false
  self._photography_mode = PhotographyMode.FirstPerson
  self.performance_camera = false
  self.hide_stick = CsLocalSaveDataUtil.GetInt(LocalSaveID.PlayerHideStick) == 1
  self.show_grid_line = false
  self._camera_focus_moved = false
  self._remove_lerp_timer = 0
  self._tracking_items = {}
  self.selfie_stand = 0
  self._task_condition_items = {}
  self._cur_self_portrait_pos_id = default_self_portrait_pos_id
  self:build_dial()
  self._mode_state_counter = 1
  self._is_tracking_affair = false
end

function M:on_create()
  base.on_create(self)
  self._ui_state_group_hide:SetState(1)
  self._expression_panel = self:add_panel(expression_panel_cls, self._expression_panel_obj)
  self._expression_panel:set_active(false)
  self._preview_panel = self:add_panel(preview_panel_cls, self._obj_photo_previrw_panel)
  self._preview_panel:set_active(false)
  self._setting_panel = self:add_panel(setting_panel_cls, self._obj_setting_panel)
  self._setting_panel:set_active(false)
  self._invite_npc_panel = self:add_panel(invite_npc_panel_cls, self._obj_camera_npc_interact_panel)
  self._invite_npc_panel:set_active(false)
  self._fly_item = self:add_panel(fly_item_cls, self._trans_fly_pic)
  self._fly_item:set_active(false)
  self._dt_fly_finish:DORewind()
  self:_bind_callback()
  if not is_null(self._joy_stick) then
    self._joy_stick.uiCam = UIManagerInstance.ui_camera
  end
  if not is_null(self._lens_position_joy_stick) then
    self._lens_position_joy_stick.uiCam = UIManagerInstance.ui_camera
  end
  local tracking_item = self:add_panel(tracking_item_cls, self._obj_force_item)
  tracking_item:set_active(false)
  table.insert(self._tracking_items, tracking_item)
end

function M:set_active(active)
  base.set_active(self, active)
end

function M:_can_update_fov()
  if self._session_close_handled then
    return false
  end
  if CsGameplayUtilitiesCameraUtil.IsInPhotographyMode() then
    return true
  end
  return CsGameplayUtilitiesCameraUtil.QueryFovRatio() > 0
end

function M:_update_fov(immediately)
  if not self:_can_update_fov() then
    return
  end
  if not immediately then
    local fov = CsGameplayUtilitiesCameraUtil.QueryFovRatio()
    local value = fov + (self._target_fov - fov) * 0.3
    CsGameplayUtilitiesCameraUtil.SetFovRatio(value)
  else
    CsGameplayUtilitiesCameraUtil.SetFovRatio(self._target_fov)
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaExitPage, function(guid)
    if self.guid == guid then
      return
    end
    UIManagerInstance:close(self.guid)
  end)
  self:add_evt_listener(EventID.LuaGetPicture, function(item_data)
    CsCameraManagerUtil.SavePhoto(item_data.MakeGUID, item_data.P2 - 1)
  end)
  self:add_evt_listener(EventID.ControllerUIChange, function(layout_version)
    UIUtil.set_active(self._obj_key_tips, InputManagerIns:is_key_mouse())
  end)
  self:add_evt_listener(EventID.CameraControl.ClosePhotographCamera, function()
    if self._session_close_handled then
      return
    end
    self._session_close_handled = true
    self:_on_press_close(true)
  end)
end

function M:can_start_ability()
  return GameplayUtilities_Avatar.PhotographyUIValidateState()
end

function M:on_open()
  base.on_open(self)
  self._preview_session_id = (self._preview_session_id or 0) + 1
  self._pending_preview_result = nil
  self._is_preview_completion_pending = false
  self._session_close_handled = false
  self.is_world_owner = CsGameplayUtilitiesPlayerUtil.IsLocalPlayerSceneOwner()
  self:start_ability()
  self._expression_id = 0
  self._cur_self_portrait_pos_id = default_self_portrait_pos_id
  local is_performance = self:get_extra_data()
  self:set_extra_data(nil)
  self.performance_camera = is_performance
  self:_init_photography_mode()
  self._camera_focus_moved = false
  self:_refresh_fine_tuning_switch()
  UIUtil.set_active(self._wheel_obj, true)
  UIUtil.set_active(self._obj_content, true)
  UIUtil.set_active(self._btn_npc_reaction, true)
  UIUtil.set_active(self._obj_npc_come_icon, false)
  self._anim_npc_come_light:Stop()
  self._taking_photo = false
  UIUtil.set_active(self._shutter_eff, false)
  self._target_fov = 0.5
  self:_update_fov(true)
  self._big_slider_showing = false
  self._hide_big_slider_timer = 0
  self._timer_tick = false
  self._dial_angle = 0
  self._last_dial_angle = self._dial_angle
  self._in_wheel_scale_start = false
  self:_hide_big_wheel()
  self:_init_dial()
  self:_refresh_fov()
  UIUtil.set_active(self._touch_input, InputManagerIns:get_control_mode() == ActionType.ControlModeType.TouchScreen)
  local params = {}
  params.scene_id = tostring(level_module:get_cur_scene_id())
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.enter_photography, "EnterPhotography", params)
  self._canvas_group_small_mode.alpha = 1
  self:_refresh_tracking()
  if self.is_world_owner then
    CsPhotographyManagerUtil.InitAllInvitationNpc()
    self._invite_npc_panel:set_all_npc_data(CsPhotographyManagerUtil.invitationNpcs)
  end
  UIUtil.set_active(self._btn_invite_npc, self.is_world_owner)
  UIUtil.set_active(self._obj_npc_come_light, self.is_world_owner)
  self._anim_npc_come_light:Stop()
  self._anim_npc_come_light:Play("CameraCallNpcInitAnim")
end

function M:on_enable()
  base.on_enable(self)
  if self._preview_panel then
    self._preview_panel:reset_after_parent_disable()
  end
  local pending_result = self._pending_preview_result
  if pending_result and pending_result.session_id == self._preview_session_id then
    self._is_preview_completion_pending = true
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if self._preview_session_id ~= pending_result.session_id then
        return
      end
      self._is_preview_completion_pending = false
      if self._pending_preview_result ~= pending_result then
        return
      end
      self._pending_preview_result = nil
      self:_handle_preview_saved(pending_result.photo_id, pending_result.session_id)
    end)
  end
  bubble_tip_data:set_limit(self, 2)
  self._ui_state_group_expression:SetState(0)
  self:_refresh_mode_btn_select()
  UniversalRenderPipeline.EnableExcludeInCameraCapture()
  self._remove_lerp_timer = -1
  CsPhotographyManagerUtil.MouseForceShow = true
  self._fly_item:abort()
  self._dt_fly_finish:DORewind()
  UIUtil.set_active(self._obj_key_tips, InputManagerIns:is_key_mouse())
  if self._pushed then
    self._pushed = false
    if not self.performance_camera and not CsGameplayUtilitiesCameraUtil.IsInPhotographyMode() then
      self._session_close_handled = false
      CsGameplayUtilitiesCameraUtil.SwitchPhotographyMode(self._photography_mode)
    end
  end
end

function M:on_close()
  self._pending_preview_result = nil
  self._is_preview_completion_pending = false
  base.on_close(self)
  self:stop_ability()
  self._invite_npc_panel:clear_all()
  EventCenter.Broadcast(EventID.Performance.LuaCameraClose, nil)
end

function M:on_disable()
  self._pushed = true
  bubble_tip_data:clear_limit(self)
  base.on_disable(self)
  UniversalRenderPipeline.DisableExcludeInCameraCapture()
  self._bg_alpha.alpha = 0
  self._content_alpha.alpha = 0
  CsPhotographyManagerUtil.MouseForceShow = false
  CsHYGGlobalPostProcessManagerUtil.DisableBlur()
  for _, item in ipairs(self._tracking_items) do
    item:set_active(false)
  end
  if self._is_tracking_affair then
    CsPhotographyModuleUtil.ClearAffairPhotoTargetCache()
  end
  self._fly_item:abort()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._invite_npc_panel and not self._invite_npc_panel.is_active then
    self._invite_npc_panel:update(deltaTime)
  end
  if not self.is_active then
    return
  end
  if self._need_refresh_express_btn then
    self._refresh_expression_frame = self._refresh_expression_frame - 1
    if self._refresh_expression_frame < 0 then
      self._refresh_expression_frame = expression_refresh_frame
      self:_refresh_expression_btn()
    end
  end
  self._mode_state_counter = self._mode_state_counter - 1
  if 0 > self._mode_state_counter then
    self._mode_state_counter = expression_refresh_frame
    self:refresh_mode_change_state()
  end
  if self._wheel_down then
    self:_update_fov(false)
  end
  if self._remove_lerp_timer and 0 < self._remove_lerp_timer then
    self._remove_lerp_timer = self._remove_lerp_timer - deltaTime
    if 0 > self._remove_lerp_timer then
      CsHYGGlobalPostProcessManagerUtil.DisableBlur()
    end
  end
  if self._last_dial_angle == self._dial_angle then
    if self._in_wheel_scale_start then
      AudioManagerIns:post_event(WType.event.Play_ui_fb_camera_wheelscale_stop, nil, nil, nil, nil)
      self._in_wheel_scale_start = false
    end
  else
    AudioManagerIns:set_rtpc(WType.RTPC.RTPC_UI_Camera_WheelScale, self._dial_angle, 0)
    if not self._in_wheel_scale_start then
      AudioManagerIns:post_event(WType.event.Play_ui_fb_camera_wheelscale_start, nil, nil, nil, nil)
      self._in_wheel_scale_start = true
    end
  end
  self._last_dial_angle = self._dial_angle
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  self:bind_input_and_btn(ActionType.Act.OpenChatAction, self._expression_btn)
  self:bind_input_and_btn(ActionType.Act.TakePhoto, self._btn_shutter)
  self:bind_input_and_btn(ActionType.Act.Photograph, self._btn_close)
  self:bind_input_and_fun(ActionType.Act.CameraZoom, M._camera_zoom, ActionType.EType.InProgress)
end

function M:_camera_zoom(action)
  if self._wheel_down then
    return
  end
  local wheel_delta = InputManagerIns:get_axis(ActionType.Act.CameraZoom)
  if 1 < wheel_delta then
    wheel_delta = 1
  elseif wheel_delta < -1 then
    wheel_delta = -1
  end
  if wheel_delta == 0 then
    return
  end
  self._dial_angle = self._dial_angle + wheel_delta * 10
  if self._dial_angle > self.max_camera_ratio_angle then
    self._dial_angle = self.max_camera_ratio_angle
  end
  if self._dial_angle < self.min_camera_ratio_angle then
    self._dial_angle = self.min_camera_ratio_angle
  end
  self._trans_big_wheel_dial.rotation = Quaternion.Euler(0, 0, self._dial_angle)
  self:_refresh_fov()
  self:_update_fov(true)
end

function M:_on_capture()
  self._flash_canvasgroup.alpha = 1
  self._is_on_capture_flsh = true
  self._capture_flash_time = 0
  self._capture_flash_difference = -1
  self._capture_flash_percent = 0
  self._capture_flash_duration = 0.4
end

function M:_update_capture_flash(deltaTime)
  if not self._is_on_capture_flsh then
    return
  end
  self._capture_flash_time = self._capture_flash_time + deltaTime
  self._capture_flash_percent = self._capture_flash_time / self._capture_flash_duration
  self._flash_canvasgroup.alpha = 1 + self._capture_flash_difference * self._capture_flash_percent
  if self._flash_canvasgroup.alpha <= 0 then
    self._is_on_capture_flsh = false
    self._flash_canvasgroup.alpha = 0
  end
end

function M:_on_press_close(force)
  if not force and self:_check_performance_camera() or self._taking_photo then
    return
  end
  if not force and self._is_preview_completion_pending then
    return
  end
  local broadcastToSession = not self._session_close_handled
  self._session_close_handled = true
  self:close_self()
  if broadcastToSession then
    EventCenter.Broadcast(EventID.CameraControl.ClosePhotographCamera, 0)
  end
end

function M:on_destroy()
  base.on_destroy(self)
  local should_broadcast = not self._session_close_handled
  self._session_close_handled = true
  if should_broadcast then
    EventCenter.Broadcast(EventID.CameraControl.ClosePhotographCamera, 0)
  end
end

function M:_build_player_info()
  local arr = {}
  local my_guid = player_module:get_player_guid()
  local entity_guids = CsUIUtil.EntityPerception(far_clip_plane)
  if entity_guids and entity_guids.Count > 0 then
    for i = 0, entity_guids.Count - 1 do
      local guid = entity_guids[i]
      if EntityUtil.is_player(guid) and guid ~= my_guid then
        local uid = EntityUtil.get_player_uid_by_entity_guid(guid)
        if uid and 0 < uid then
          local action_id = 0
          if CsGameplayUtilitiesReactionUtil.CanGetReactionInfoFromActorAGuid(guid) then
            local info = CsGameplayUtilitiesReactionUtil.GetReactionInfoFromActorAGuid(guid)
            if info then
              action_id = info.ActionId
            end
          end
          table.insert(arr, "{\"uid\":" .. tostring(uid) .. ",\"expression_id\":" .. tostring(action_id) .. "}")
        end
      end
    end
  end
  return "[" .. table.concat(arr, ",") .. "]"
end

function M:_take_capture(action)
  if self:_try_block_player_camera() then
    return
  end
  if self._taking_photo or self._is_preview_completion_pending then
    return
  end
  local capture_session_id = self._preview_session_id
  if CsAlbumManagerUtil.localPhotoCount >= CsAlbumManagerUtil.MaxPhotoCount then
    UIUtil.show_tips_by_text_id("UI_Camera_Photo_Count_Limit_Tip")
    return
  end
  self._taking_photo = true
  InputManagerIns:lock_input_while(0.3)
  local player_info = self:_build_player_info()
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.take_capture, "take_photo", {
    player_expression_id = self._expression_id,
    photography_mode = self._photography_mode,
    invite_npc = self._invite_npc_panel:get_invited_npc_str(),
    player_info = player_info
  })
  UIUtil.set_active(self._shutter_eff, false)
  UIUtil.set_active(self._shutter_eff, true)
  CsCoroutineManagerUtil.Invoke(0.2833333, function()
    if not self.is_active or self._preview_session_id ~= capture_session_id then
      if self._preview_session_id == capture_session_id then
        UIUtil.set_active(self._shutter_eff, false)
        self._taking_photo = false
      end
      return
    end
    UIUtil.set_active(self._shutter_eff, false)
    local x_offset = (1 - self._trans_inner.rect.width / UIManagerInstance.canvas_rect.rect.width) / 2
    local y_offset = (1 - self._trans_inner.rect.height / UIManagerInstance.canvas_rect.rect.height) / 2
    CsCameraManagerUtil.CreatePictureCenter(x_offset, y_offset, function(guid)
      if not self.is_active or self._preview_session_id ~= capture_session_id then
        if guid then
          CsCameraManagerUtil.DiscardPhotoTexture(guid)
        end
        if self._preview_session_id == capture_session_id then
          self._taking_photo = false
        end
        return
      end
      local sprite = CsCameraManagerUtil.GetPhoto(guid)
      CsPhotographyModuleUtil.CacheQueryingEntityGuids()
      if is_null(sprite) == false then
        local clothing_and_appearance_info = CsPhotographyManagerUtil.DetectPlayerClothingAndAppearanceInfos()
        local preview_session_id = capture_session_id
        local data = {
          mode = photo_module.PreviewMode.CameraPhoto,
          sprite = sprite,
          guid = guid,
          is_session_valid = function()
            return self.is_active and self._preview_session_id == preview_session_id
          end,
          clothing_and_appearance_info = clothing_and_appearance_info,
          bp_photography_mode = self._photography_mode,
          bp_player_expression_id = self._expression_id,
          bp_invite_npc = self._invite_npc_panel:get_invited_npc_str(),
          bp_player_info = player_info,
          action = function(photo_id)
            if self._preview_session_id ~= preview_session_id then
              return
            end
            self:_handle_preview_saved(photo_id, preview_session_id)
          end
        }
        InputManagerIns:set_mouse_active(true, false)
        self._preview_panel:set_extra_data(data)
        self:hide_main_panel()
        self._preview_panel:set_active(true)
      end
      self._taking_photo = false
    end)
  end)
end

function M:_handle_preview_saved(photo_id, preview_session_id)
  if self._preview_session_id ~= preview_session_id then
    return
  end
  if not self.is_active then
    self._pending_preview_result = {photo_id = photo_id, session_id = preview_session_id}
    return
  end
  self:show_main_panel()
  if self.performance_camera then
    self:_on_press_close(true)
  elseif photo_id and photo_id ~= 0 then
    self:_check_affair_photo_complete(photo_id)
    if not self._is_tracking_affair then
      self:check_task_complete(photo_id)
    end
  end
end

function M:on_level_destroy()
  self._preview_panel:set_active(false)
  self._ui_state_group_hide:SetState(1)
end

function M:_bind_callback()
  self:bind_callback(self._btn_close, pack(self, M._on_press_close))
  self:bind_callback(self._btn_shutter, pack(self, M._take_capture))
  self:bind_callback(self._expression_btn, pack(self, M._press_expression))
  self:bind_callback(self._btn_npc_reaction, pack(self, M._press_npc_reaction))
  self:bind_callback(self._btn_invite_npc, pack(self, M._press_invite_npc))
  self:bind_callback(self._btn_third, pack(self, M._change_to_third))
  self:bind_callback(self._btn_selfie, pack(self, M._change_to_selfie))
  self:bind_callback(self._btn_first, pack(self, M._change_to_first))
  self:bind_callback(self._camera_stand_switch, pack(self, M._on_camera_stand_switch))
  self:bind_callback(self._btn_reset, pack(self, M._on_reset))
  self:bind_callback(self._lens_position_joy_stick, pack(self, M._on_camera_position_offset))
  self:bind_callback(self._lens_toggle, pack(self, M._on_camera_follow_mode_change))
  self:bind_callback(self._btn_album, function()
    if self:_check_performance_camera() then
      return
    end
    if self:_try_block_player_camera() then
      return
    end
    photo_module:open_album_page()
  end)
  self:bind_callback(self._btn_setting, function()
    if self:_try_block_player_camera() then
      return
    end
    self._setting_panel:set_active(true)
  end)
  self:bind_callback(self._toggle_hide_ui, pack(self, M._on_hide_ui_toggle_changed))
  self.binder:BindViewCallback(self._trans_wheel_scale, EventTriggerType.PointerDown, pack(self, M._on_wheel_pointer_down))
  self.binder:BindViewCallback(self._trans_wheel_scale, EventTriggerType.Drag, pack(self, M._on_on_wheel_drag))
  self.binder:BindViewCallback(self._trans_wheel_scale, EventTriggerType.PointerUp, pack(self, M._on_on_wheel_pointer_up))
end

function M:_press_invite_npc()
  if self:_try_block_player_camera() then
    return
  end
  CsPhotographyManagerUtil.UpdateAllInvitationNpc()
  if self._invite_npc_panel:has_npc_invitation_count() then
    self:hide_main_panel()
    self._invite_npc_panel:set_active(true)
    self._invite_npc_panel:refresh()
  else
    UIUtil.show_tips_by_text_id("UI_Camera_Invite_Npc_No_Npc_Tip")
  end
end

function M:hide_main_panel()
  UIUtil.set_active(self._wheel_obj, false)
  UIUtil.set_active(self._obj_content, false)
  self:set_player_ctrl_cfg(false, false, false)
end

function M:show_main_panel()
  UIUtil.set_active(self._wheel_obj, true)
  UIUtil.set_active(self._obj_content, true)
  self:set_player_ctrl_cfg(true, true, false)
end

function M:set_player_ctrl_cfg(move_ctrl, camera_ctrl, ability_ctrl)
  local ctrl_cfg = {
    move = move_ctrl,
    camera = camera_ctrl,
    ability = ability_ctrl
  }
  self.config.player_ctrl_cfg.ctrl_cfg = ctrl_cfg
  if self.is_active and UIManagerInstance:is_top(self.guid) then
    player_controller:apply_player_ctrl_cfg(self, {ctrl_cfg = ctrl_cfg})
  end
end

function M:_press_npc_reaction()
  if self:_check_performance_camera() then
    return
  end
  if self:_try_block_player_camera() then
    return
  end
  self._anim_npc_come_light:Stop()
  self._anim_npc_come_light:Play("CameraCallNpcIngAnim")
  EntityUtil.broadcast_entity_event(EventIDTags.Tags.eventid_perception_cameranpcreaction, nil)
end

function M:_on_hide_ui_toggle_changed(is_hide)
  local state = 0
  if not is_hide then
    state = 1
  end
  self._ui_state_group_hide:SetState(state)
end

function M:_on_camera_follow_mode_change(is_on)
  if self:_check_performance_camera() then
    return
  end
  CsGameplayUtilitiesCameraUtil.TpsPhotographActiveFollow(is_on)
  self:_refresh_fine_tuning_switch()
  if is_on then
    self.config.player_ctrl_cfg.ctrl_cfg.camera = true
    CsGameplayUtilitiesCameraUtil.ResetCurrState()
  else
    self.config.player_ctrl_cfg.ctrl_cfg.camera = false
  end
  player_controller:sync_page_ctrl_to_cs(self.config.player_ctrl_cfg.ctrl_cfg)
end

function M:_on_camera_position_offset(dir)
  dir.x = -dir.x
  CsGameplayUtilitiesCameraUtil.SetTpsPhotographOffset(dir)
  if self._camera_focus_moved == false and (dir.x ~= 0 or dir.y ~= 0) then
    self._camera_focus_moved = true
    self:_refresh_fine_tuning_switch()
  end
end

function M:_on_reset()
  if self:_try_block_player_camera() then
    return
  end
  if self._photography_mode == PhotographyMode.SelfPortrait then
    self._camera_stand_switch:SetStage(0, false)
    CsGameplayUtilitiesCameraUtil.SwitchSelfieLocation(0)
    self.selfie_stand = 0
  elseif self._photography_mode == PhotographyMode.ThirdPerson then
    CsGameplayUtilitiesCameraUtil.ResetCurrState()
    self._camera_focus_moved = false
    UIUtil.set_active(self._btn_reset, false)
  end
end

function M:_on_camera_stand_switch(stage)
  if self:_check_performance_camera() then
    return
  end
  if self:_try_block_player_camera() then
    return
  end
  CsGameplayUtilitiesCameraUtil.SwitchSelfieLocation(stage)
  self.selfie_stand = stage
end

function M:change_self_portrait_pos(id)
  self._cur_self_portrait_pos_id = id
  CsGameplayUtilitiesCameraUtil.SwitchSelfiePose(self._cur_self_portrait_pos_id)
end

function M:_on_mode_switch(mode)
  local is_enable = CsGameplayUtilitiesCameraUtil.CanEnterPhotographyMode(PhotographyMode.SelfPortrait) and CsGameplayUtilitiesCameraUtil.CanEnterPhotographyMode(PhotographyMode.FirstPerson)
  if not is_enable then
    local txt = UIUtil.get_text_by_id("Photo_Switch_Tips1")
    UIUtil.show_tips_by_text_id("Photo_Switch_Tips1")
    return
  end
  if mode == 0 then
    self:_change_to_first()
  elseif mode == 1 then
    self:_change_to_selfie()
  elseif mode == 2 then
    self:_change_to_third()
  end
end

function M:_change_to_first()
  if self:_try_block_player_camera() then
    return
  end
  if self._need_refresh_express_btn then
    self:_stop_player_expression()
  end
  if not CsGameplayUtilitiesCameraUtil.CanEnterPhotographyMode(PhotographyMode.FirstPerson) then
    UIUtil.show_tips_by_text_id("Photo_Switch_Tips1")
    return
  end
  self._ui_state_group_expression:SetState(1)
  self:_change_photography_mode(PhotographyMode.FirstPerson)
end

function M:_change_to_third()
  if self:_try_block_player_camera() then
    return
  end
  self._ui_state_group_expression:SetState(0)
  self:_change_photography_mode(PhotographyMode.ThirdPerson)
end

function M:_change_to_selfie()
  if self:_try_block_player_camera() then
    return
  end
  if self._need_refresh_express_btn then
    self:_stop_player_expression()
  end
  if not CsGameplayUtilitiesCameraUtil.CanEnterPhotographyMode(PhotographyMode.SelfPortrait) then
    UIUtil.show_tips_by_text_id("Photo_Switch_Tips1")
    return
  end
  self._ui_state_group_expression:SetState(0)
  self:_change_photography_mode(PhotographyMode.SelfPortrait)
  CsGameplayUtilitiesCameraUtil.SwitchSelfieStick(self.hide_stick)
end

function M:_change_photography_mode(mode)
  if self:_check_performance_camera() then
    return
  end
  if self._photography_mode == mode then
    return
  end
  InputManagerIns:lock_input_while(lerp_dop_time)
  self.config.player_ctrl_cfg.ctrl_cfg.camera = true
  player_controller:sync_page_ctrl_to_cs(self.config.player_ctrl_cfg.ctrl_cfg)
  CsGameplayUtilitiesCameraUtil.SwitchPhotographyMode(mode)
  self._photography_mode = mode
  if self._photography_mode == PhotographyMode.ThirdPerson then
    self._lens_toggle.isOnValue = true
  end
  if self._photography_mode == PhotographyMode.SelfPortrait then
    self._camera_stand_switch:SetStage(0, false)
  end
  self._camera_focus_moved = false
  self:_refresh_fine_tuning_switch()
  self._remove_lerp_timer = -1
  CsHYGGlobalPostProcessManagerUtil.EnableBlur(50, 0.1, 1, 2)
  self:play_anim("PhotographyModeSwitch", function()
    CsHYGGlobalPostProcessManagerUtil.LerpBlur(5, 24, 0, 0, lerp_dop_time, 1, false)
    self._remove_lerp_timer = lerp_dop_time - 0.1
  end)
  if self._need_refresh_express_btn then
    self:_stop_player_expression()
  end
  self._dial_angle = 0
  self._last_dial_angle = self._dial_angle
  self._trans_big_wheel_dial.rotation = Quaternion.Euler(0, 0, self._dial_angle)
  self:_init_dial()
  self:_refresh_fov()
end

function M:_init_photography_mode()
  CsGameplayUtilitiesCameraUtil.SwitchPhotographyMode(PhotographyMode.ThirdPerson)
  self._photography_mode = PhotographyMode.ThirdPerson
  if self._photography_mode == PhotographyMode.ThirdPerson then
    self._lens_toggle.isOnValue = true
  end
  if self.performance_camera then
    self.config.player_ctrl_cfg.ctrl_cfg.move = false
  else
    self.config.player_ctrl_cfg.ctrl_cfg.move = true
  end
  self.config.player_ctrl_cfg.ctrl_cfg.camera = true
  player_controller:sync_page_ctrl_to_cs(self.config.player_ctrl_cfg.ctrl_cfg)
  local self_enable = CsGameplayUtilitiesCameraUtil.CanEnterPhotographyMode(PhotographyMode.SelfPortrait)
  local first_enable = CsGameplayUtilitiesCameraUtil.CanEnterPhotographyMode(PhotographyMode.FirstPerson)
  self._btn_third:SetSelect(true)
  self._btn_selfie:SetSelect(false)
  self._btn_first:SetSelect(false)
  if not self_enable then
    self._ui_state_group_self:SetState(1)
  else
    self._ui_state_group_self:SetState(0)
  end
  if not first_enable then
    self._ui_state_group_first:SetState(1)
  else
    self._ui_state_group_first:SetState(0)
  end
  self._ui_state_group_third:SetState(0)
  self.hide_stick = CsLocalSaveDataUtil.GetInt(LocalSaveID.PlayerHideStick) == 1
end

function M:refresh_mode_change_state()
  local self_enable = CsGameplayUtilitiesCameraUtil.CanEnterPhotographyMode(PhotographyMode.SelfPortrait)
  local first_enable = CsGameplayUtilitiesCameraUtil.CanEnterPhotographyMode(PhotographyMode.FirstPerson)
  if not self_enable then
    self._ui_state_group_self:SetState(1)
  else
    self._ui_state_group_self:SetState(0)
  end
  if not first_enable then
    self._ui_state_group_first:SetState(1)
  else
    self._ui_state_group_first:SetState(0)
  end
  self._ui_state_group_third:SetState(0)
end

function M:_press_expression()
  if self:_check_performance_camera() then
    return
  end
  if self:_try_block_player_camera() then
    return
  end
  if not Lua3CUtil.can_enter_function_entrance(FunctionEntranceType.ChatAction, false) then
    return
  end
  if self._photography_mode == PhotographyMode.ThirdPerson or self._photography_mode == PhotographyMode.SelfPortrait then
    self._expression_panel:set_active(true)
  else
    UIUtil.show_tips_by_text_id("UI_Camera_Expression_Lock_Tip")
  end
end

function M:_on_wheel_pointer_down()
  UIUtil.set_active(self._obj_big_wheel, true)
  self._big_wheel_showing = true
  self._wheel_down = true
  self._canvas_group_small_mode.alpha = 0
end

function M:_on_on_wheel_pointer_up()
  self._timer_tick = true
  self._hide_big_wheel_timer = hide_big_wheel_time
  self:_update_fov(true)
  self._wheel_down = false
  self._canvas_group_small_mode.alpha = 1
  self:_hide_big_wheel()
end

function M:_on_on_wheel_drag(val)
  Logger.Log(val)
  Logger.Log(Screen.height)
  if val and val.delta and val.delta.y ~= 0 then
    self._dial_angle = self._dial_angle - val.delta.y * self._val_per_pix
    if self._dial_angle > self.max_camera_ratio_angle then
      self._dial_angle = self.max_camera_ratio_angle
    end
    if self._dial_angle < self.min_camera_ratio_angle then
      self._dial_angle = self.min_camera_ratio_angle
    end
    self._trans_big_wheel_dial.rotation = Quaternion.Euler(0, 0, self._dial_angle)
    self:_refresh_fov()
  end
end

function M:_init_dial()
  local cfg = dial_cfg[self._photography_mode]
  self.ratio_and_angle = cfg.ratio_and_angle
  self.max_camera_ratio_angle = cfg.max_camera_ratio_angle
  self.min_camera_ratio_angle = cfg.min_camera_ratio_angle
  UIUtil.set_active(self._obj_dial1, cfg.dial_index == 1)
  UIUtil.set_active(self._obj_dial2, cfg.dial_index == 2)
  self._val_per_pix = -(self.max_camera_ratio_angle - self.min_camera_ratio_angle) / self._trans_big_wheel_dial.rect.y * 0.9
end

function M:_refresh_fov()
  local angle = self._dial_angle
  local last_data
  for i, data in ipairs(self.ratio_and_angle) do
    if angle > data.angle then
      last_data = data
    elseif last_data then
      local diff_angle_ratio = (angle - last_data.angle) / (data.angle - last_data.angle)
      local ratio = last_data.ratio + (data.ratio - last_data.ratio) * diff_angle_ratio
      local fov_ratio = last_data.fov_ratio + (data.fov_ratio - last_data.fov_ratio) * diff_angle_ratio
      self:_refresh_camera_ratio_text(ratio)
      self._target_fov = fov_ratio
      break
    else
      self:_refresh_camera_ratio_text(data.ratio)
      self._target_fov = data.fov_ratio
      break
    end
  end
end

function M:_refresh_camera_ratio_text(ratio)
  local str = string.format("%.1f", ratio)
  if str:match("%.0$") then
    str = string.format("%.0f", ratio)
  end
  str = str .. "x"
  UIUtil.set_text(self._txt_camera_ratio_big, str)
  UIUtil.set_text(self._txt_camera_ratio_small, str)
end

function M:_hide_big_wheel()
  UIUtil.set_active(self._obj_big_wheel, false)
  self._big_wheel_showing = false
end

function M:_refresh_fine_tuning_switch()
  UIUtil.set_active(self._lens_toggle, self._photography_mode == PhotographyMode.ThirdPerson and not self.performance_camera)
  UIUtil.set_active(self._lens_position_joy_stick, self._photography_mode == PhotographyMode.ThirdPerson)
  UIUtil.set_active(self._camera_stand_switch, self._photography_mode == PhotographyMode.SelfPortrait)
  UIUtil.set_active(self._btn_reset, self._photography_mode == PhotographyMode.ThirdPerson and self._lens_toggle.isOn and self._camera_focus_moved)
  local self_enable = CsGameplayUtilitiesCameraUtil.CanEnterPhotographyMode(PhotographyMode.SelfPortrait)
  local first_enable = CsGameplayUtilitiesCameraUtil.CanEnterPhotographyMode(PhotographyMode.FirstPerson)
  if not self_enable then
    self._ui_state_group_self:SetState(1)
  else
    self._ui_state_group_self:SetState(0)
  end
  if not first_enable then
    self._ui_state_group_first:SetState(1)
  else
    self._ui_state_group_first:SetState(0)
  end
  self:_refresh_mode_btn_select()
  UIUtil.set_active(self._obj_role_position, self._photography_mode == PhotographyMode.ThirdPerson)
end

function M:_refresh_mode_btn_select()
  self._btn_third:SetSelect(self._photography_mode == PhotographyMode.ThirdPerson)
  self._btn_selfie:SetSelect(self._photography_mode == PhotographyMode.SelfPortrait)
  self._btn_first:SetSelect(self._photography_mode == PhotographyMode.FirstPerson)
end

local ExpressionBtnState = {UnSelect = 0, Select = 1}

function M:expression_selected(id)
  if not id then
    return
  end
  self._expression_id = id
  self._need_refresh_express_btn = true
  self._refresh_expression_frame = expression_refresh_frame
  self._expression_btn_state:SetState(ExpressionBtnState.Select)
  local cfg = ExcelDataUtil.get_value(typeof(BReactionCfg), id)
  if cfg and self._expression_icon then
    UIUtil.set_image(self._expression_icon, cfg.iconpath, self:get_load_proxy())
  end
  CsCoroutineManagerUtil.InvokeAfterFrames(5, function()
    self:refresh_mode_change_state()
  end)
end

function M:_refresh_expression_btn()
  if not (CsGameplayUtilitiesReactionUtil.GetCurrentRunningReactionId() > 0) then
    self._need_refresh_express_btn = false
    self._expression_btn_state:SetState(ExpressionBtnState.UnSelect)
  end
end

function M:_stop_player_expression()
  CsGameplayUtilitiesCameraUtil.StopSimpleReaction()
  self._need_refresh_express_btn = false
  self._expression_id = 0
  self._expression_btn_state:SetState(ExpressionBtnState.UnSelect)
  self:refresh_mode_change_state()
end

function M:_check_performance_camera()
  if self.performance_camera then
    UIUtil.show_tips_by_text_id("Tip_TaskTakePhoto_Limit")
    return true
  end
  return false
end

function M:_try_block_player_camera()
  if self.performance_camera then
    return false
  end
  return photo_module:try_block_camera_with_tip()
end

function M:_refresh_tracking()
  local has_affair, npc_id, affair_id = CsPhotographyModuleUtil.TryGetTrackingPhotoAffair()
  if has_affair then
    self._is_tracking_affair = true
    self:_init_affair_photo(npc_id, affair_id)
  else
    self._is_tracking_affair = false
    self:refresh_photography_task()
  end
end

function M:refresh_photography_task()
  CsPhotographyModuleUtil.InitPhotoGraphTask()
  local all_node = CsPhotographyModuleUtil.trackingNodes
  if all_node then
    local all_data = list_to_table(all_node)
    self:_refresh_tracking_item(all_data)
    self:_refresh_task_condition_item(all_data)
  else
    self:_refresh_tracking_item(nil)
    self:_refresh_task_condition_item(nil)
  end
end

function M:_refresh_tracking_item(all_data)
  local count = 0
  for i, data in ipairs(all_data) do
    if i > #self._tracking_items then
      local obj = UIUtil.load_prefab_set_parent(self._obj_force_item, self._trans_force_root)
      local item = self:add_panel(tracking_item_cls, obj)
      table.insert(self._tracking_items, item)
    end
    count = count + 1
    local item = self._tracking_items[i]
    item:set_active(true)
    item:refresh(data)
  end
  if count < #self._tracking_items then
    for i = count + 1, #self._tracking_items do
      self._tracking_items[i]:set_active(false)
    end
  end
end

function M:_refresh_task_condition_item(all_data)
  local count = 0
  for i, data in ipairs(all_data) do
    if i > #self._task_condition_items then
      local obj = UIUtil.load_prefab_set_parent(self._obj_item_condition, self._trans_task_condition_parent)
      local item = self:add_panel(condition_item_cls, obj)
      table.insert(self._task_condition_items, item)
    end
    count = count + 1
    local item = self._task_condition_items[i]
    item:set_active(true)
    item:refresh(data)
  end
  if count < #self._task_condition_items then
    for i = count + 1, #self._task_condition_items do
      self._task_condition_items[i]:set_active(false)
    end
  end
end

function M:check_task_complete(photo_id)
  if not photo_id or photo_id == 0 then
    return
  end
  if CsPhotographyModuleUtil.IsTrackingTaskComplete() then
    CsPhotographyModuleUtil.RequestTaskComplete(CsPhotographyModuleUtil.currentTrackingTaskId, photo_id, function(rsp)
      if rsp and rsp.Retcode == 0 then
        for _, item in ipairs(self._task_condition_items) do
          if item.is_active then
            item:set_complete()
          end
        end
      end
    end)
    CsCoroutineManagerUtil.Invoke(1, function()
      if self.is_active then
        self:refresh_photography_task()
      end
    end)
  end
  CsPhotographyModuleUtil.CheckTaskCompleteAndRequest(photo_id)
end

function M:change_grid_line_state(is_on)
  self.show_grid_line = is_on
  UIUtil.set_active(self._trans_grid_lines, is_on)
end

function M:fly_save_photo_item(photo_id, callback)
  if not self.is_active then
    if callback then
      callback()
    end
    return
  end
  local photo_data = CsAlbumManagerUtil.GetPhoto(photo_id)
  photo_data:LoadPhotoTextureAsync(function(has_tex)
    local sprite = has_tex and photo_data.photoSprite or nil
    if not self.is_active or is_null(sprite) then
      if callback then
        callback()
      end
      CsAlbumManagerUtil.ReleasePhoto(photo_data)
      return
    end
    local pos = self._trans_fly_pic.parent:InverseTransformPoint(self._btn_album.transform.position)
    local target_pos = Vector2(pos.x, pos.y)
    local start_pos = Vector2.zero
    local duration = 0.28
    self._fly_item:set_extra_data({
      sprite = sprite,
      start_pos = start_pos,
      target_pos = target_pos,
      duration = duration,
      end_callback = function()
        if callback then
          callback()
        end
        CsAlbumManagerUtil.ReleasePhoto(photo_data)
      end
    })
    self._fly_item:set_active(true)
  end)
end

function M:play_fly_item_finish_effect()
  self._dt_fly_finish:DORestart()
end

function M:_init_affair_photo(npc_id, affair_id)
  self._affair_npc_id = npc_id
  self._affair_affair_id = affair_id
  CsPhotographyModuleUtil.InitAffairPhotoTargets(npc_id, affair_id)
  if #self._tracking_items == 0 then
    local obj = UIUtil.load_prefab_set_parent(self._obj_force_item, self._trans_force_root)
    local item = self:add_panel(tracking_item_cls, obj)
    table.insert(self._tracking_items, item)
  end
  local item = self._tracking_items[1]
  item:set_affair_mode()
  item:set_active(true)
end

function M:_check_affair_photo_complete(photo_id)
  if not photo_id or photo_id == 0 then
    return
  end
  local has_tracking, npc_id, affair_id = CsPhotographyModuleUtil.TryGetTrackingPhotoAffair()
  if has_tracking and CsPhotographyModuleUtil.IsAffairPhotoTargetInFrame(npc_id, affair_id) then
    local has_affair, affair_data = CsNpcGrowthModuleUtil.TryGetAffairData(npc_id, affair_id)
    if has_affair and not is_null(affair_data) then
      if affair_data.AffairId == 206 then
        CsPhotographyModuleUtil.RequestUploadAffairPhoto(npc_id, affair_id, photo_id)
      elseif affair_data.AffairId == 41 then
        CsPhotographyModuleUtil.RequestAffairPhotoComplete(npc_id, affair_id, photo_id)
      end
      CsCoroutineManagerUtil.Invoke(1, function()
        if self.is_active then
          self:_refresh_tracking()
        end
      end)
    end
  end
  CsPhotographyModuleUtil.CheckAffairPhotoCompleteAndRequest(photo_id)
end

return M
