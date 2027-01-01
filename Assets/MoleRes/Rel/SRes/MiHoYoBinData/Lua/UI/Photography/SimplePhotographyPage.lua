local M = G.Class("SimplePhotographyPage", G.UIWindow)
local base = G.UIWindow
local bubble_tip_data = require("UI/NpcBubble/NpcBubbleScrollListTipData")
local expression_panel_cls = "UI/Photography/PhotographyExpressionPanel"
local preview_panel_cls = "UI/Photography/PhotoPreviewPanel"
local setting_panel_cls = "UI/Photography/PhotographSettingPanel"
local hide_big_wheel_time = 0.3
local PhotographyMode = {
  ThirdPerson = 1,
  FirstPerson = 2,
  SelfPortrait = 3
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Photography/CameraPage"
  self.config.type = EUIType.Page
  self._camera_entity = nil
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
  self.hide_stick = CsLocalSaveDataUtil.GetInt(LocalSaveID.PlayerHideStick) == 1
  self._camera_focus_moved = false
  self._last_saved_photo_id = 0
  self._photo_captured = false
  self._pending_preview_result = nil
  self._is_preview_completion_pending = false
end

function M:on_open()
  base.on_open(self)
  self._preview_session_id = (self._preview_session_id or 0) + 1
  self._pending_preview_result = nil
  self._is_preview_completion_pending = false
end

function M:on_close()
  local pending_result = self._pending_preview_result
  if pending_result and pending_result.session_id == self._preview_session_id and (pending_result.photo_id or 0) ~= 0 then
    self._last_saved_photo_id = pending_result.photo_id
  end
  self._pending_preview_result = nil
  self._is_preview_completion_pending = false
  base.on_close(self)
  EventCenter.Broadcast(EventID.Performance.LuaCameraClose, self._last_saved_photo_id or 0)
end

function M:on_create()
  base.on_create(self)
  self._expression_panel = self:add_panel(expression_panel_cls, self._expression_panel_obj)
  self._expression_panel:set_active(false)
  self._preview_panel = self:add_panel(preview_panel_cls, self._obj_photo_previrw_panel)
  self._preview_panel:set_active(false)
  self._setting_panel = self:add_panel(setting_panel_cls, self._obj_setting_panel)
  self._setting_panel:set_active(false)
  self:_bind_callback()
  if not is_null(self._joy_stick) then
    self._joy_stick.uiCam = UIManagerInstance.ui_camera
  end
  if not is_null(self._lens_position_joy_stick) then
    self._lens_position_joy_stick.uiCam = UIManagerInstance.ui_camera
  end
end

function M:set_active(active)
  base.set_active(self, active)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaExitPage, function(guid)
    if self.guid == guid then
      return
    end
    UIManagerInstance:close(self.guid)
  end)
  self:add_evt_listener(EventID.ControllerUIChange, function(layout_version)
    UIUtil.set_active(self._obj_key_tips, InputManagerIns:is_key_mouse())
  end)
end

function M:on_enable()
  base.on_enable(self)
  if self._preview_panel then
    self._preview_panel:reset_after_parent_disable()
  end
  bubble_tip_data:set_limit(self, 2)
  self._ui_state_group_hide:SetState(1)
  UniversalRenderPipeline.EnableExcludeInCameraCapture()
  UIUtil.set_active(self._obj_role_position, false)
  if not self._stay_same then
    self._camera_focus_moved = false
    UIUtil.set_active(self._obj_btn_npc_come_light, false)
    self._taking_photo = false
    self._last_saved_photo_id = 0
    self._photo_captured = false
    local extra_data = self:get_extra_data() or {}
    self._task_id = extra_data.task_id
    self._task_photo_index = extra_data.task_photo_index
    self._can_retake = extra_data.can_retake
    UIUtil.set_active(self._shutter_eff, false)
    EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
    local params = {}
    params.scene_id = tostring(level_module:get_cur_scene_id())
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.enter_photography, "EnterPhotography", params)
    self._canvas_group_small_mode.alpha = 1
    UIUtil.set_active(self._touch_input, false)
    UIUtil.set_active(self._expression_btn, false)
    UIUtil.set_active(self._btn_npc_reaction, false)
    UIUtil.set_active(self._camera_stand_switch, false)
    UIUtil.set_active(self._trans_btn_mode, false)
    UIUtil.set_active(self._btn_reset, false)
    UIUtil.set_active(self._lens_position_joy_stick, false)
    UIUtil.set_active(self._lens_toggle, false)
    UIUtil.set_active(self._btn_album, false)
    UIUtil.set_active(self._btn_setting, false)
    UIUtil.set_active(self._trans_wheel_scale, false)
    UIUtil.set_active(self._btn_invite_npc, false)
    UIUtil.set_active(self._obj_big_wheel, false)
    UIUtil.set_active(self._obj_key_tips, false)
    UIUtil.set_active(self._obj_camera_npc_interact_panel, false)
  end
  CsPhotographyManagerUtil.MouseForceShow = true
  local pending_result = self._pending_preview_result
  if pending_result and pending_result.session_id == self._preview_session_id then
    self._photo_captured = true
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
  self._stay_same = false
end

function M:on_disable()
  bubble_tip_data:clear_limit(self)
  base.on_disable(self)
  UniversalRenderPipeline.DisableExcludeInCameraCapture()
  self._bg_alpha.alpha = 0
  self._content_alpha.alpha = 0
  CsPhotographyManagerUtil.MouseForceShow = false
  self._task_id = nil
  self._task_photo_index = nil
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  self:bind_input_and_btn(ActionType.Act.TakePhoto, self._btn_shutter)
end

function M:_on_hide_ui_toggle_changed(is_hide)
  local state = 0
  if not is_hide then
    state = 1
  end
  self._ui_state_group_hide:SetState(state)
end

function M:_on_press_close(force)
  if self._taking_photo then
    return
  end
  if not force and (self._photo_captured or self._is_preview_completion_pending) then
    return
  end
  if not force and self:_check_performance_camera() then
    return
  end
  self:close_self()
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:_take_capture(action)
  if self._taking_photo or self._is_preview_completion_pending then
    return
  end
  local capture_session_id = self._preview_session_id
  local task_id = self._task_id
  local task_photo_index = self._task_photo_index
  local can_retake = self._can_retake
  if not task_id and CsAlbumManagerUtil.localPhotoCount >= CsAlbumManagerUtil.MaxPhotoCount then
    UIUtil.show_tips_by_text_id("UI_Camera_Photo_Count_Limit_Tip")
    return
  end
  self._taking_photo = true
  InputManagerIns:lock_input_while(0.3)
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
      if is_null(sprite) == false then
        local preview_session_id = capture_session_id
        local data = {
          mode = photo_module.PreviewMode.MainlineCameraPhoto,
          sprite = sprite,
          guid = guid,
          task_id = task_id,
          task_photo_index = task_photo_index,
          can_retake = can_retake ~= nil and can_retake ~= 0,
          is_session_valid = function()
            return self.is_active and self._preview_session_id == preview_session_id
          end,
          action = function(photo_id)
            if self._preview_session_id ~= preview_session_id then
              return
            end
            self:_handle_preview_saved(photo_id, preview_session_id)
          end
        }
        self._photo_captured = true
        InputManagerIns:set_mouse_active(true, false)
        self._preview_panel:set_extra_data(data)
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
  self._last_saved_photo_id = photo_id or 0
  self:_on_press_close(true)
end

function M:_bind_callback()
  self:bind_callback(self._btn_close, pack(self, M._on_press_close))
  self:bind_callback(self._btn_shutter, pack(self, M._take_capture))
  self:bind_callback(self._toggle_hide_ui, pack(self, M._on_hide_ui_toggle_changed))
end

function M:_check_performance_camera()
  UIUtil.show_tips_by_text_id("Tip_TaskTakePhoto_Limit")
  return true
end

return M
