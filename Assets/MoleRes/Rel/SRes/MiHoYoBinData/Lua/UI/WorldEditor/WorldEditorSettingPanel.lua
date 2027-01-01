local M = G.Class("WorldEditorSettingPanel", G.UIPanel)
local base = G.UIPanel
local REGION_DEBUG_TEST = false

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:_begin_edit_session()
  self:_refresh_by_scene_type()
  self:refresh_view()
end

function M:on_disable()
  self:_end_edit_session()
  base.on_disable(self)
end

function M:_refresh_by_scene_type()
  local indoor = self.holder._edit_scene_type == world_editor_module.edit_scene_type.player_house or self.holder._edit_scene_type == world_editor_module.edit_scene_type.npc_house
  local outdoor = self.holder._edit_scene_type == world_editor_module.edit_scene_type.outdoor
  local is_npc_house = self.holder._edit_scene_type == world_editor_module.edit_scene_type.npc_house
  UIUtil.set_active(self._trans_setting_npc_build, is_npc_house)
  UIUtil.set_active(self._trans_global_light, indoor)
  UIUtil.set_active(self._trans_setting_brightness, indoor and self:_can_edit_light_intensity() or REGION_DEBUG_TEST)
  UIUtil.set_active(self._trans_setting_temperature, indoor and self:_can_edit_light_temperature() or REGION_DEBUG_TEST)
  UIUtil.set_active(self._trans_auto_save, true)
end

function M:_can_edit_light_intensity()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateRoomSceneLightIntensity) then
    return false
  end
  local house_cfg = GameSceneUtility.GetSceneHouseBuildingCfg()
  if house_cfg == nil then
    return false
  end
  return house_cfg.caneditlightintensity ~= 0
end

function M:_can_edit_light_temperature()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateRoomSceneLightTemperature) then
    return false
  end
  local house_cfg = GameSceneUtility.GetSceneHouseBuildingCfg()
  if house_cfg == nil then
    return false
  end
  return house_cfg.caneditlighttemperature ~= 0
end

function M:refresh_view()
  if self.holder._edit_scene_type == world_editor_module.edit_scene_type.player_house or self.holder._edit_scene_type == world_editor_module.edit_scene_type.npc_house or REGION_DEBUG_TEST then
    self:_refresh_indoor_view()
  end
  if self.holder._edit_scene_type == world_editor_module.edit_scene_type.outdoor then
    self:_refresh_outdoor_view()
  end
  self._toggle_auto_save.isOnValue = CsLocalSaveDataUtil.GetBool(LocalSaveID.WorldEditorAutoSave, false)
end

function M:reset_global_light_toggle()
  if self._toggle_global_light.SetIsOnWithoutNotify ~= nil then
    self._toggle_global_light:SetIsOnWithoutNotify(false)
  else
    self._toggle_global_light.isOnValue = false
  end
end

function M:_refresh_indoor_view()
  self:_refresh_npc_build_toggle()
  local intensity, temperature = 0, 0
  local ctrl = self:_get_region_edit_ctrl()
  local region_id = self:_get_target_region_id()
  if ctrl ~= nil and region_id ~= 0 then
    local ok, i, t = ctrl:TryGetRegionLighting(region_id)
    if ok then
      intensity = i
      temperature = t
    end
  end
  local brightness_value = math.floor(intensity * 100 + 0.5)
  local temperature_value = math.floor(temperature * 100 + 0.5)
  self._refreshing = true
  self._slider_brightness.value = brightness_value
  self._input_brightness_value.text = tostring(brightness_value)
  self._slider_temperature.value = temperature_value
  self._input_temperature_value.text = tostring(temperature_value)
  self._refreshing = false
end

function M:_refresh_outdoor_view()
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:try_handle_back()
  if not self.is_active then
    return false
  end
  self:_on_btn_close_clicked()
  return true
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_clicked))
  self:bind_callback(self._btn_close_bg, pack(self, M._on_btn_close_clicked))
  self:bind_callback(self._toggle_global_light, pack(self, M._on_toggle_global_light_clicked))
  self:bind_callback(self._toggle_auto_save, pack(self, M._on_toggle_auto_save_clicked))
  self:bind_callback(self._toggle_npc_build, pack(self, M._on_toggle_npc_build_clicked))
  self:bind_slider_text_pair(self._slider_brightness, self._input_brightness_value, function(value)
    self:apply_brightness(value)
  end)
  self:bind_slider_text_pair(self._slider_temperature, self._input_temperature_value, function(value)
    self:apply_temperature(value)
  end)
end

function M:_on_btn_close_clicked()
  self:_end_edit_session()
  self.holder:refresh_setting_active(false)
end

function M:_on_toggle_global_light_clicked(is_on)
  RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:SwitchAllLightingFurniture(is_on)
end

function M:_on_toggle_auto_save_clicked(is_on)
  if CsLocalSaveDataUtil.GetBool(LocalSaveID.WorldEditorAutoSave, false) == is_on then
    return
  end
  if is_on and self.holder and self.holder._check_save_emergency_switch and self.holder:_check_save_emergency_switch(true) then
    if self._toggle_auto_save.SetIsOnWithoutNotify ~= nil then
      self._toggle_auto_save:SetIsOnWithoutNotify(false)
    else
      self._toggle_auto_save.isOnValue = false
    end
    return
  end
  CsLocalSaveDataUtil.SetBool(LocalSaveID.WorldEditorAutoSave, is_on)
  self.holder:reset_auto_save_timer()
  self.holder:refresh_auto_save_ui()
end

function M:_get_current_npc_cfg_id()
  if self.holder._edit_scene_type ~= world_editor_module.edit_scene_type.npc_house then
    return 0
  end
  local scene_id = level_module:get_cur_scene_id()
  return scene_id and GameplayUtilities.MiTai.GetNpcIdBySceneId(scene_id) or 0
end

function M:_set_npc_build_toggle_without_notify(is_on)
  self._toggle_npc_build:SetIsOnWithoutNotify(is_on)
end

function M:_refresh_npc_build_toggle()
  local npc_cfg_id = self:_get_current_npc_cfg_id()
  if npc_cfg_id == 0 then
    return
  end
  self:_set_npc_build_toggle_without_notify(CsNpcDecorationModuleUtil.IsIndoorDecorTriggerEnabled(npc_cfg_id))
end

function M:_on_toggle_npc_build_clicked(is_on)
  local npc_cfg_id = self:_get_current_npc_cfg_id()
  if npc_cfg_id == 0 then
    self:_refresh_npc_build_toggle()
    return
  end
  local request_sent = CsNpcDecorationModuleUtil.SetIndoorDecorTriggerEnabled(npc_cfg_id, is_on, function()
    if self.is_active then
      self:_refresh_npc_build_toggle()
    end
  end)
  if not request_sent then
    self:_refresh_npc_build_toggle()
  end
end

function M:bind_slider_text_pair(slider, text_field, apply_callback)
  if not slider or not text_field then
    return
  end
  self:bind_callback(slider, function(value)
    self:on_slider_changed(value, text_field, apply_callback)
  end)
  self:bind_callback(text_field, function(text)
    self:on_text_changed(text, slider, text_field, apply_callback)
  end)
end

function M:on_slider_changed(value, text_field, apply_callback)
  if self._updating_from_text then
    return
  end
  if text_field then
    local displayValue = math.floor(value)
    text_field.text = tostring(displayValue)
  end
  if apply_callback then
    apply_callback(value)
  end
end

function M:on_text_changed(text, slider, text_field, apply_callback)
  if not slider then
    return
  end
  local value = tonumber(text)
  if value then
    local clamped = math.max(0, math.min(100, value))
    self._updating_from_text = true
    slider.value = clamped
    if text_field then
      text_field.text = tostring(math.floor(clamped))
    end
    self._updating_from_text = false
    if apply_callback then
      apply_callback(clamped)
    end
  else
    local currentValue = math.floor(slider.value)
    if text_field then
      self._updating_from_text = true
      text_field.text = tostring(currentValue)
      self._updating_from_text = false
    end
  end
end

function M:_get_region_edit_ctrl()
  local rt = RuntimeWorldEditor.Current
  if rt == nil or rt.regionEditHandler == nil then
    return nil
  end
  return rt.regionEditHandler.regionEditCtrl
end

function M:_get_target_region_id()
  local ref_pos = CsGameplayUtilitiesCameraUtil.TryGetFollowPosition()
  return EditorViewModeController.GetActiveRoomIdValue(ref_pos)
end

function M:_begin_edit_session()
  local ctrl = self:_get_region_edit_ctrl()
  local region_id = self:_get_target_region_id()
  self._editing = ctrl ~= nil and region_id ~= 0 and ctrl:BeginLightingEdit(region_id) or false
  if self.holder and self.holder._sync_camera_input_suspend then
    self.holder:_sync_camera_input_suspend()
  end
end

function M:_end_edit_session()
  if self._editing then
    self._editing = false
    local ctrl = self:_get_region_edit_ctrl()
    if ctrl ~= nil then
      ctrl:EndLightingEdit()
    end
  end
  if self.holder and self.holder._sync_camera_input_suspend then
    self.holder:_sync_camera_input_suspend()
  end
end

function M:apply_brightness(value)
  if self._refreshing then
    return
  end
  local ctrl = self:_get_region_edit_ctrl()
  if ctrl ~= nil then
    ctrl:SetLightingIntensityLive(value / 100)
  end
end

function M:apply_temperature(value)
  if self._refreshing then
    return
  end
  local ctrl = self:_get_region_edit_ctrl()
  if ctrl ~= nil then
    ctrl:SetLightingTemperatureLive(value / 100)
  end
end

return M
