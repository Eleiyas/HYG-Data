local M = G.Class("CountdownPhotoShootPage", G.UIWindow)
local base = G.UIWindow
local expression_panel_cls = "UI/Photography/PhotographyExpressionPanel"
local expression_mode_third_person = 1
local CdState = {Hide = 0, Show = 1}
local HideUIState = {Hide = 0, Show = 1}
local ExpressionBtnState = {UnSelect = 0, Select = 1}
local shutter_effect_duration = 0.2833333
local default_countdown_total = 5

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Photography/CameraPage"
  self.config.type = EUIType.Page
  self.config.player_ctrl_cfg = {
    ctrl_cfg = {
      move = true,
      camera = false,
      ability = false
    },
    ui_cfg = {
      player_ctrl = false,
      ability = false,
      tip = false
    }
  }
  self._photography_mode = expression_mode_third_person
  self._countdown_total = default_countdown_total
  self._countdown_remain = 0
  self._shoot_triggered = false
  self._last_show_second = -1
  self._selected_expression_id = 0
end

function M:on_create()
  base.on_create(self)
  self._expression_panel = self:add_panel(expression_panel_cls, self._expression_panel_obj)
  self._expression_panel:set_active(false)
  self:bind_callback(self._expression_btn, pack(self, M._on_press_expression))
  if not is_null(self._joy_stick) then
    self._joy_stick.uiCam = UIManagerInstance.ui_camera
  end
end

function M:on_open()
  base.on_open(self)
  self._selected_expression_id = 0
  self._expression_panel:clear_select()
  self._expression_panel:set_active(false)
  local extra_data = self:get_extra_data() or {}
  self._countdown_total = extra_data.countdown_total or default_countdown_total
  self._countdown_remain = self._countdown_total
  self._shoot_triggered = false
  self._last_show_second = -1
  self._on_shoot_end = extra_data.on_shoot_end
end

function M:on_enable()
  base.on_enable(self)
  UniversalRenderPipeline.EnableExcludeInCameraCapture()
  self._ui_state_group_hide:SetState(HideUIState.Show)
  self:_hide_free_camera_controls()
  UIUtil.set_active(self._touch_input, InputManagerIns:get_control_mode() == ActionType.ControlModeType.TouchScreen)
  self:_apply_expression_btn()
  self:_refresh_countdown(math.ceil(self._countdown_remain))
  self._state_group_cd:SetState(CdState.Show)
  CsPhotographyManagerUtil.MouseForceShow = true
end

function M:on_disable()
  base.on_disable(self)
  UniversalRenderPipeline.DisableExcludeInCameraCapture()
  self._state_group_cd:SetState(CdState.Hide)
  self._bg_alpha.alpha = 0
  self._content_alpha.alpha = 0
  CsPhotographyManagerUtil.MouseForceShow = false
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._shoot_triggered then
    return
  end
  self._countdown_remain = self._countdown_remain - deltaTime
  if self._countdown_remain <= 0 then
    self._countdown_remain = 0
  end
  local remain_second = math.ceil(self._countdown_remain)
  if remain_second ~= self._last_show_second then
    self._last_show_second = remain_second
    self:_refresh_countdown(remain_second)
  end
  if self._countdown_remain <= 0 then
    self._shoot_triggered = true
    self:_auto_capture()
  end
end

function M:_hide_free_camera_controls()
  UIUtil.set_active(self._btn_shutter, false)
  UIUtil.set_active(self._btn_close, false)
  UIUtil.set_active(self._lens_position_joy_stick, false)
  UIUtil.set_active(self._lens_toggle, false)
  UIUtil.set_active(self._camera_stand_switch, false)
  UIUtil.set_active(self._trans_btn_mode, false)
  UIUtil.set_active(self._btn_reset, false)
  UIUtil.set_active(self._trans_wheel_scale, false)
  UIUtil.set_active(self._wheel_obj, false)
  UIUtil.set_active(self._btn_album, false)
  UIUtil.set_active(self._btn_setting, false)
  UIUtil.set_active(self._btn_invite_npc, false)
  UIUtil.set_active(self._btn_npc_reaction, false)
  UIUtil.set_active(self._trans_grid_lines, false)
  UIUtil.set_active(self._toggle_hide_ui, false)
  UIUtil.set_active(self._obj_key_tips, false)
  UIUtil.set_active(self._obj_camera_npc_interact_panel, false)
  UIUtil.set_active(self._obj_photo_previrw_panel, false)
  UIUtil.set_active(self._obj_role_position, false)
  UIUtil.set_active(self._obj_btn_npc_come_light, false)
  UIUtil.set_active(self._shutter_eff, false)
end

function M:_refresh_countdown(remain_seconds)
  local remain = tonumber(remain_seconds) or 0
  UIUtil.set_text(self._txt_cd_dynamic, tostring(remain))
  if 0 < self._countdown_total then
    self._slider_cd.value = remain / self._countdown_total
  end
end

function M:_auto_capture()
  if CsAlbumManagerUtil.localPhotoCount >= CsAlbumManagerUtil.MaxPhotoCount then
    UIUtil.show_tips_by_text_id("UI_Camera_Photo_Count_Limit_Tip")
    self:_finish_with_photo(0)
    return
  end
  InputManagerIns:lock_input_while(0.3)
  UIUtil.set_active(self._shutter_eff, false)
  UIUtil.set_active(self._shutter_eff, true)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.take_capture, "take_photo", {
    player_expression_id = self._selected_expression_id,
    photography_mode = self._photography_mode
  })
  CsCoroutineManagerUtil.Invoke(shutter_effect_duration, function()
    UIUtil.set_active(self._shutter_eff, false)
    local x_offset = (1 - self._trans_inner.rect.width / UIManagerInstance.canvas_rect.rect.width) / 2
    local y_offset = (1 - self._trans_inner.rect.height / UIManagerInstance.canvas_rect.rect.height) / 2
    CsCameraManagerUtil.CreatePictureCenter(x_offset, y_offset, function(guid)
      if guid == 0 then
        self:_finish_with_photo(0)
        return
      end
      self:_finish_with_photo(guid)
    end)
  end)
end

function M:_finish_with_photo(photo_guid)
  self:close_self()
  if self._on_shoot_end then
    self._on_shoot_end(photo_guid)
  end
end

function M:_on_press_expression()
  if not Lua3CUtil.can_enter_function_entrance(FunctionEntranceType.ChatAction, false) then
    return
  end
  self._expression_panel:set_active(true)
end

function M:expression_selected(id)
  if not id then
    return
  end
  self._selected_expression_id = id
  self:_apply_expression_btn()
end

function M:_apply_expression_btn()
  if self._selected_expression_id == 0 then
    self._expression_btn_state:SetState(ExpressionBtnState.UnSelect)
    return
  end
  self._expression_btn_state:SetState(ExpressionBtnState.Select)
  local cfg = ExcelDataUtil.get_value(typeof(BReactionCfg), self._selected_expression_id)
  if cfg then
    UIUtil.set_image(self._expression_icon, cfg.iconpath, self:get_load_proxy())
  end
end

return M
