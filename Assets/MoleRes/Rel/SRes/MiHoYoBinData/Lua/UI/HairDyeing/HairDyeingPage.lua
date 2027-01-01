local M = G.Class("HairDyeingPage", G.UIWindow)
local base = G.UIWindow
local PANEL_CLASS = {
  mode_select = "UI/HairDyeing/HairDyeingModeSelectPanel",
  flower = "UI/HairDyeing/HairDyeingFlowerPanel",
  dye = "UI/HairDyeing/HairDyeingDyePanel",
  exchange = "UI/HairDyeing/HairDyeingExchangePanel"
}
local result_panel_cls = "UI/HairDyeing/HairDyeingResultPanel"
local placeholder_scene_path = "Scene/Map/4_UI/SceneMap_UI_HairDyeing"
local temp_player_owner = appearance_module.temp_player_owner and appearance_module.temp_player_owner.hair_dyeing or "hair_dyeing"
local appearance_return_sync_delay = 0.3
local panel_action_replay_delay = 0.15
local panel_action_retry_max = 40
local hidden_headwear_part_ids = {15}
local background_ramp_value = {default = 0, mode_select = 0.5}
local background_material_path = {
  default = "Materials/UIMaterials/UI_HairDyeingBG",
  exchange = "Materials/UIMaterials/UI_HairDyeingExchangeBG"
}
local background_texture_path = {
  mode_select = "UISprite/Load/BigPic/Appearance/Bg_HairDyeing_Pattern_1",
  default = "UISprite/Load/BigPic/Appearance/Bg_HairDyeing_Pattern_2"
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/HairDyeing/HairDyeingPage"
  self.config.type = EUIType.Page
  self.config.scene_prefab_path = placeholder_scene_path
  self._cur_cam_state = ""
  self._follow_target = nil
  self._look_target = nil
  self._player_root = nil
  self._cur_mode = nil
  self._cur_euler_y = 0
  self._panels = {}
  self._cur_panel_key = nil
  self._exchange_back_key = nil
  self._appearance_return_panel_key = nil
  self._mode_select_bound = false
  self._appearance_return_sync_co = nil
  self._panel_action_delay_co = nil
  self._page_close_broadcasted = false
  self._perform_panel_key = nil
  self._perform_min_elapsed = false
  self._perform_rainbow_triggered = false
  self._perform_keep_scene = false
  self._perform_min_co = nil
  self._perform_timeout_co = nil
  self._dye_action_request_id = nil
  self._dye_action_finish_co = nil
  self._dye_action_instance = nil
  self._pending_perform_result = nil
  self._cutscene_return_panel_key = nil
  self._is_new_session = false
  self._is_first_in_pending = false
  self._is_ui_scene_deferred = false
  self._is_ui_scene_entered = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_open()
  base.on_open(self)
  self._is_new_session = true
  hair_dyeing_module:report_page_open()
end

function M:on_enable()
  local appearance_return_panel_key = self._appearance_return_panel_key
  self._appearance_return_panel_key = nil
  local cutscene_return_panel_key = self._cutscene_return_panel_key
  self._cutscene_return_panel_key = nil
  local restore_panel_key = appearance_return_panel_key or cutscene_return_panel_key
  local is_new_session = self._is_new_session
  self._is_new_session = false
  local stack_return_panel_key = not (restore_panel_key ~= nil or is_new_session) and self._cur_panel_key or nil
  local is_first_in = restore_panel_key == nil and stack_return_panel_key == nil
  self._is_first_in_pending = is_first_in
  self._is_ui_scene_deferred = is_first_in
  base.on_enable(self)
  self._page_close_broadcasted = false
  hair_dyeing_module:sync_cur_style_id_from_appearance()
  if restore_panel_key ~= nil then
    self:_setup_ui_scene(self._cur_panel_key or "mode_select", true)
    self:_restore_panel_after_appearance(restore_panel_key)
  elseif stack_return_panel_key ~= nil then
    self:_setup_ui_scene(stack_return_panel_key, true)
    self:_switch_panel(stack_return_panel_key)
    self:_apply_panel_region_pulse(stack_return_panel_key)
    self:_hide_result()
  else
    self:show_mode_select()
  end
  local need_refresh = hair_dyeing_module:consume_need_refresh_from_appearance()
  if need_refresh and appearance_return_panel_key ~= "exchange" then
    self:_schedule_appearance_return_sync()
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
end

function M:on_disable()
  self:finish_dye_action(true, true)
  CsDyeingModuleUtil.ClearHairDyeingEnvCache()
  hair_dyeing_module:_clear_pending_dye_request()
  base.on_disable(self)
  self._is_first_in_pending = false
  self._is_ui_scene_deferred = false
  self._is_ui_scene_entered = false
  self:_reset_dye_perform_state()
  self:_stop_panel_action_delay()
  self:_stop_appearance_return_sync()
  self:_clear_panel_color_preview(self._cur_panel_key)
  appearance_module:destroy_temp_player(temp_player_owner)
  if string.is_valid(self._cur_cam_state) then
    CsGameplayUtilitiesCameraUtil.PopState(self._cur_cam_state)
  end
  self._cur_cam_state = ""
end

function M:on_close()
  self:_broadcast_page_close()
  self:finish_dye_action(true, true)
  CsDyeingModuleUtil.ClearHairDyeingEnvCache()
  hair_dyeing_module:clear_dye_session()
  for _, panel in pairs(self._panels or {}) do
    if panel ~= nil and panel.clear_dye_session_state then
      panel:clear_dye_session_state()
    end
  end
  self._appearance_return_panel_key = nil
  self._cutscene_return_panel_key = nil
  base.on_close(self)
  for key, panel in pairs(self._panels or {}) do
    if panel ~= nil and key ~= "mode_select" then
      panel._holder_cascade_show_state = nil
    end
  end
  if self._result_panel ~= nil then
    self._result_panel._holder_cascade_show_state = nil
  end
  self._cur_panel_key = nil
  self._cur_mode = nil
  self._exchange_back_key = nil
end

function M:on_destroy()
  self:_broadcast_page_close()
  self:finish_dye_action(true, true)
  hair_dyeing_module:cancel_rainbow_video_preloads()
  CsDyeingModuleUtil.ClearHairDyeingEnvCache()
  base.on_destroy(self)
end

function M:close_self()
  self:_broadcast_page_close()
  base.close_self(self)
end

function M:_broadcast_page_close()
  if self._page_close_broadcasted then
    return
  end
  self._page_close_broadcasted = true
  EventCenter.Broadcast(EventID.LuaHairDyeingPageClose)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaHairDyeRainbowVideo, pack(self, M._on_rainbow_video_trigger))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, M._handle_back_input)
end

function M:_switch_panel(key, on_ready, on_before_show)
  if is_null(self._trans_panel_parent) then
    Logger.LogError("[HairDyeingPage] _trans_panel_parent 未绑定，无法挂载子面板")
    return
  end
  local prev_key = self._cur_panel_key
  if prev_key ~= nil and prev_key ~= key then
    self:_clear_panel_color_preview(prev_key)
  end
  self._cur_panel_key = key
  
  local function reveal(panel)
    if on_before_show then
      on_before_show(panel)
    end
    panel:change_state(EUIState.Show)
    if prev_key ~= nil and prev_key ~= key then
      local prev_panel = self._panels[prev_key]
      if prev_panel ~= nil then
        if prev_panel:get_cur_ui_state() == EUIState.Show and prev_panel:is_play_anim() then
          prev_panel:stop_playing_anim(true)
        end
        prev_panel:change_state(EUIState.Hide)
      end
      self:finish_dye_action(false)
      CsDyeingModuleUtil.RefreshHairDyeTempPlayerColor()
    end
    self:_reset_player_rotation()
    self:_refresh_cam(key)
    self:_play_panel_action(key)
    self:_refresh_background(key)
    if on_ready then
      on_ready(panel)
    end
  end
  
  local panel = self._panels[key]
  if panel ~= nil then
    reveal(panel)
    return
  end
  self._panels[key] = self:add_panel_async(PANEL_CLASS[key], nil, self._trans_panel_parent, reveal)
end

function M:_refresh_background(panel_key)
  if self._is_ui_scene_deferred then
    return
  end
  self._background_materials = self._background_materials or {}
  self._background_sprites = self._background_sprites or {}
  local material_key = panel_key == "exchange" and "exchange" or "default"
  local material = self._background_materials[material_key]
  if is_null(material) then
    material = UIUtil.get_material(background_material_path[material_key], self:get_load_proxy())
    self._background_materials[material_key] = material
  end
  if is_null(material) then
    return
  end
  local texture = material:GetTexture("_AddTexture")
  if material_key ~= "exchange" then
    local texture_key = panel_key == "mode_select" and "mode_select" or "default"
    local sprite = self._background_sprites[texture_key]
    if is_null(sprite) then
      sprite = UIUtil.get_sprite(background_texture_path[texture_key], self:get_load_proxy())
      self._background_sprites[texture_key] = sprite
    end
    if not is_null(sprite) then
      texture = sprite.texture
    end
  end
  local ramp_value = material_key == "exchange" and material:GetFloat("_RampLerpFactor") or panel_key == "mode_select" and background_ramp_value.mode_select or background_ramp_value.default
  CsDyeingModuleUtil.SetHairDyeingBackgroundMaterial(material)
  CsDyeingModuleUtil.SetHairDyeingBackgroundAddTexture(texture)
  CsDyeingModuleUtil.SetHairDyeingBackgroundRamp(ramp_value)
end

function M:_hide_result()
  if self._result_panel ~= nil then
    self._result_panel:change_state(EUIState.Hide)
  end
end

function M:show_mode_select()
  self._cur_mode = nil
  hair_dyeing_module:stop_region_brightness_pulse()
  self:_switch_panel("mode_select", nil, function(panel)
    if not self._mode_select_bound then
      self._mode_select_bound = true
      panel:set_on_mode_selected(function(mode)
        self:enter_mode(mode)
      end)
      panel:set_on_close(function()
        self:close_self()
      end)
      panel:set_first_in_handler(function()
        return self:_consume_first_in()
      end, function()
        self:_open_deferred_ui_scene()
      end)
    end
  end)
  self:_hide_result()
end

function M:enter_mode(mode)
  if mode == hair_dyeing_module.dye_mode.dye and not hair_dyeing_module:has_gradient_region() then
    UIUtil.show_tips_by_text_id("HairDyeing_UI_Tips1")
    return
  end
  self._cur_mode = mode
  hair_dyeing_module._cur_dye_mode = mode
  local panel_key = mode == hair_dyeing_module.dye_mode.flower and "flower" or "dye"
  self:_switch_panel(panel_key, function(panel)
    panel:set_on_back(function()
      if hair_dyeing_module:is_dye_request_pending() then
        return
      end
      self:show_mode_select()
    end)
    if panel_key == "dye" and panel.set_on_exchange then
      panel:set_on_exchange(function(entry_data)
        self:show_exchange(entry_data)
      end)
    end
    if panel.set_on_haircut then
      panel:set_on_haircut(function()
        self:_open_appearance_from_panel(panel_key)
      end)
    end
    panel:refresh()
  end)
  self:_hide_result()
end

function M:show_exchange(entry_data)
  if hair_dyeing_module:is_dye_request_pending() then
    return
  end
  local from_key = self._cur_panel_key
  if from_key == "exchange" then
    from_key = self._exchange_back_key
  end
  self._exchange_back_key = from_key or "dye"
  entry_data = entry_data or {}
  if entry_data.style_id then
    hair_dyeing_module:set_cur_style_id(entry_data.style_id)
  end
  entry_data.from_key = self._exchange_back_key
  self:_switch_panel("exchange", function(panel)
    panel:set_on_back(function()
      self:_back_from_exchange()
    end)
    panel:set_on_haircut(function()
      self:_open_appearance_from_panel("exchange")
    end)
    panel:refresh(entry_data)
  end)
  self:_hide_result()
end

function M:_back_from_exchange()
  local back_key = self._exchange_back_key or "dye"
  self._exchange_back_key = nil
  self:_switch_panel(back_key)
  self:_apply_panel_region_pulse(back_key)
  self:_hide_result()
end

function M:_clear_panel_color_preview(panel_key)
  local panel = self._panels[panel_key]
  if panel ~= nil and panel.clear_color_preview then
    panel:clear_color_preview()
  end
end

function M:_open_appearance_from_panel(panel_key)
  if hair_dyeing_module:is_dye_request_pending() then
    return
  end
  self._appearance_return_panel_key = panel_key
  self:_clear_panel_color_preview(panel_key)
  self:_reset_player_rotation()
  appearance_module:open_appearance_page_with_preset({
    type = appearance_module.tab_type.dress,
    preset_attrib_type = appearance_module.appearance_attrib_type.hair_style,
    from_hair_dyeing = true
  })
end

function M:_restore_panel_after_appearance(panel_key)
  if panel_key == "exchange" then
    local panel = self._panels[panel_key]
    if panel ~= nil then
      panel:change_state(EUIState.Hide)
    end
    self:_schedule_appearance_return_sync(panel_key)
    return
  end
  local mode = panel_key == "flower" and hair_dyeing_module.dye_mode.flower or panel_key == "dye" and hair_dyeing_module.dye_mode.dye or nil
  if mode == nil then
    self:show_mode_select()
    return
  end
  self._cur_mode = mode
  hair_dyeing_module._cur_dye_mode = mode
  if self._panels[panel_key] ~= nil then
    self:_switch_panel(panel_key)
    self:_apply_panel_region_pulse(panel_key)
  else
    self:enter_mode(mode)
  end
  self:_hide_result()
end

function M:_apply_panel_region_pulse(panel_key)
  local panel = self._panels[panel_key]
  if panel ~= nil and panel.apply_region_brightness_pulse then
    panel:apply_region_brightness_pulse()
  end
end

function M:show_result(result_data, on_closed)
  local source_panel_key = self._cur_panel_key
  local source_panel = self._panels[source_panel_key]
  local has_notified_closed = false
  
  local function notify_closed()
    if has_notified_closed then
      return
    end
    has_notified_closed = true
    if type(on_closed) == "function" then
      on_closed()
    end
  end
  
  local function reveal(panel)
    if not (not is_null(self.game_obj) and self.is_active) or self._cur_panel_key ~= source_panel_key then
      panel:change_state(EUIState.Hide)
      notify_closed()
      return
    end
    panel:set_result_data(result_data)
    panel:set_on_close(function()
      if self.is_active and self._cur_panel_key == source_panel_key and source_panel ~= nil then
        source_panel:change_state(EUIState.Show)
        self:_apply_panel_region_pulse(source_panel_key)
        self:_refresh_cam(source_panel_key)
      end
      self:_hide_result()
      notify_closed()
    end)
    panel:change_state(EUIState.Show)
    if source_panel ~= nil then
      source_panel:change_state(EUIState.Hide)
    end
    self:_refresh_cam("fail")
  end
  
  if self._result_panel ~= nil then
    reveal(self._result_panel)
    return
  end
  self._result_panel = self:add_panel_async(result_panel_cls, nil, self._trans_panel_parent, reveal)
end

function M:is_dye_performing()
  return self._perform_panel_key ~= nil
end

function M:finish_dye_action(stop_pose, cancel)
  local request_id = self._dye_action_request_id
  self._dye_action_request_id = nil
  self._dye_action_instance = nil
  if self._dye_action_finish_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._dye_action_finish_co)
    self._dye_action_finish_co = nil
  end
  if request_id == nil then
    return
  end
  self:_stop_panel_action_delay()
  if appearance_module._temp_player_owner == temp_player_owner then
    if stop_pose == true and CsAppearanceManagerUtil.IsTempPlayerDressUpReady() then
      appearance_module:play_dress_up_pose("", "ATLState_Avatar_BasicPerform_IdleAction")
    end
    if cancel ~= true then
      CsDyeingModuleUtil.CompleteHairDyePresentation(request_id)
    end
  end
end

function M:play_dye_action(display_tag, idle_tag, request_id, fallback_duration)
  if self._dye_action_request_id ~= nil and self._dye_action_request_id ~= request_id then
    self:finish_dye_action(true)
  end
  if self._dye_action_finish_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._dye_action_finish_co)
    self._dye_action_finish_co = nil
  end
  local action_instance = {}
  self._dye_action_instance = action_instance
  self._dye_action_request_id = request_id
  self:refresh_dye_button_state()
  if not string.is_valid(display_tag) or not CsAppearanceManagerUtil.IsTempPlayerDressUpReady() then
    self:finish_dye_action(false)
    return
  end
  self:_stop_panel_action_delay()
  appearance_module:play_dress_up_pose(display_tag, idle_tag or "")
  if request_id ~= nil then
    local duration = fallback_duration or CsAppearanceManagerUtil.GetTempPlayerATLDuration(display_tag) or 0
    if duration <= 0 then
      duration = hair_dyeing_module.dye_perform.min_duration
    end
    self._dye_action_finish_co = CsCoroutineManagerUtil.Invoke(duration, function()
      if self._dye_action_instance ~= action_instance then
        return
      end
      self._dye_action_finish_co = nil
      self:finish_dye_action(false)
    end)
  end
end

function M:refresh_dye_button_state()
  local panel = self._panels[self._cur_panel_key]
  if panel ~= nil and panel.refresh_dyeable_state then
    panel:refresh_dyeable_state()
  end
end

function M:begin_dye_perform(display_tag, min_duration, idle_tag, request_id)
  local panel_key = self._cur_panel_key
  if panel_key ~= "dye" and panel_key ~= "exchange" then
    return
  end
  if self._perform_panel_key ~= nil then
    return
  end
  self._perform_panel_key = panel_key
  self._perform_min_elapsed = false
  self._perform_rainbow_triggered = false
  self._perform_keep_scene = false
  self._pending_perform_result = nil
  local panel = self._panels[panel_key]
  if panel ~= nil then
    panel:change_state(EUIState.Hide)
  end
  hair_dyeing_module:stop_region_brightness_pulse()
  self:_stop_panel_action_delay()
  self:_reset_player_rotation()
  self:_refresh_cam("perform")
  self:play_dye_action(display_tag, idle_tag, request_id)
  local cfg = hair_dyeing_module.dye_perform
  self._perform_min_co = CsCoroutineManagerUtil.Invoke(min_duration or cfg.min_duration, function()
    self._perform_min_co = nil
    self._perform_min_elapsed = true
    self:_try_flush_perform_result()
  end)
  self._perform_timeout_co = CsCoroutineManagerUtil.Invoke(cfg.timeout, function()
    self._perform_timeout_co = nil
    Logger.LogWarning("[HairDyeingPage] dye perform timeout, restore panel")
    local continuation = self._pending_perform_result
    self._pending_perform_result = nil
    self:finish_dye_action(true)
    self:_end_dye_perform()
    if continuation then
      continuation()
    end
  end)
end

function M:finish_dye_perform(continuation, keep_perform_scene, request_id)
  if self._perform_panel_key == nil and keep_perform_scene == true then
    local display_tag = hair_dyeing_module.dye_perform_atl[hair_dyeing_module.dye_mode.dye] or ""
    self:begin_dye_perform(display_tag, nil, nil, request_id)
  end
  if self._perform_panel_key == nil then
    if continuation then
      continuation()
    end
    return
  end
  self._perform_keep_scene = keep_perform_scene == true
  self._pending_perform_result = continuation
  self:_try_flush_perform_result()
end

function M:cancel_dye_perform(cancel_request)
  self:finish_dye_action(true, cancel_request)
  self:_end_dye_perform()
  self:refresh_dye_button_state()
end

function M:end_dye_perform(restore_panel)
  self:finish_dye_action(false)
  self:_end_dye_perform(restore_panel)
end

function M:_on_rainbow_video_trigger()
  if not self.is_active or self._perform_panel_key ~= "dye" then
    return
  end
  self._perform_rainbow_triggered = true
  self:_try_flush_perform_result()
end

function M:_try_flush_perform_result()
  if self._perform_panel_key == nil or self._pending_perform_result == nil then
    return
  end
  if self._perform_keep_scene then
    if not self._perform_rainbow_triggered then
      return
    end
  elseif not self._perform_min_elapsed then
    return
  end
  local continuation = self._pending_perform_result
  local keep_scene = self._perform_keep_scene
  self._pending_perform_result = nil
  self._perform_keep_scene = false
  if keep_scene then
    if self._perform_min_co ~= nil then
      CsCoroutineManagerUtil.StopCoroutine(self._perform_min_co)
      self._perform_min_co = nil
    end
    if self._perform_timeout_co ~= nil then
      CsCoroutineManagerUtil.StopCoroutine(self._perform_timeout_co)
      self._perform_timeout_co = nil
    end
  else
    self:_end_dye_perform()
  end
  continuation()
end

function M:hold_fail_expression()
  self:_stop_panel_action_delay()
  self:cancel_dye_perform()
  self:_play_fail_idle()
end

function M:_play_fail_idle()
  if is_null(self.game_obj) or not self.is_active then
    return
  end
  if not CsAppearanceManagerUtil.IsTempPlayerDressUpReady() then
    return
  end
  appearance_module:play_dress_up_pose("", "ATLState_Avatar_BasicPerform_IdleAction")
end

function M:_end_dye_perform(restore_panel)
  local panel_key = self._perform_panel_key
  if panel_key == nil then
    return
  end
  self:finish_dye_action(false)
  self:_reset_dye_perform_state()
  if restore_panel == false then
    return
  end
  if is_null(self.game_obj) or not self.is_active then
    return
  end
  if self._cur_panel_key ~= panel_key then
    return
  end
  local panel = self._panels[panel_key]
  if panel ~= nil then
    panel:change_state(EUIState.Show)
  end
  self:_refresh_cam(panel_key)
  self:_apply_panel_region_pulse(panel_key)
end

function M:_reset_dye_perform_state()
  if self._pending_perform_result ~= nil then
    hair_dyeing_module:cancel_rainbow_video_preloads()
  end
  self._perform_panel_key = nil
  self._perform_min_elapsed = false
  self._perform_rainbow_triggered = false
  self._perform_keep_scene = false
  self._pending_perform_result = nil
  if self._perform_min_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._perform_min_co)
    self._perform_min_co = nil
  end
  if self._perform_timeout_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._perform_timeout_co)
    self._perform_timeout_co = nil
  end
end

function M:mark_cutscene_transition()
  self._cutscene_return_panel_key = self._cur_panel_key or "dye"
end

function M:cancel_cutscene_transition()
  self._cutscene_return_panel_key = nil
end

function M:play_flower_dye_action(request_id, retry_left)
  if self._dye_action_request_id ~= nil and self._dye_action_request_id ~= request_id then
    self:finish_dye_action(true)
  end
  self._dye_action_request_id = request_id
  if CsDyeingModuleUtil.IsFailHairEquipped() == true then
    self:finish_dye_action(false)
    return
  end
  local panel_key = self._cur_panel_key
  if panel_key ~= "flower" then
    self:finish_dye_action(false)
    return
  end
  if not CsAppearanceManagerUtil.IsTempPlayerDressUpReady() then
    retry_left = retry_left or panel_action_retry_max
    if retry_left <= 0 then
      self:finish_dye_action(false)
      return
    end
    self:_stop_panel_action_delay()
    self._panel_action_delay_co = CsCoroutineManagerUtil.Invoke(panel_action_replay_delay, function()
      self._panel_action_delay_co = nil
      if not (not is_null(self.game_obj) and self.is_active) or self._cur_panel_key ~= panel_key then
        self:finish_dye_action(not self.is_active, not self.is_active)
        return
      end
      self:play_flower_dye_action(request_id, retry_left - 1)
    end)
    return
  end
  local cfg = hair_dyeing_module.flower_dye_action
  self:_stop_panel_action_delay()
  self:play_dye_action(cfg.atl, "", request_id, cfg.duration)
end

function M:_enter_ui_scene()
  if self._is_ui_scene_deferred or self._is_ui_scene_entered then
    return
  end
  self._is_ui_scene_entered = true
  base._enter_ui_scene(self)
end

function M:_exit_ui_scene()
  if not self._is_ui_scene_entered then
    return
  end
  self._is_ui_scene_entered = false
  base._exit_ui_scene(self)
end

function M:_open_deferred_ui_scene()
  if not self._is_ui_scene_deferred then
    return
  end
  self._is_ui_scene_deferred = false
  if is_null(self.game_obj) or not self.is_active then
    return
  end
  self:_enter_ui_scene()
  self:_setup_ui_scene(self._cur_panel_key or "mode_select", false)
end

function M:_setup_ui_scene(panel_key, force_cam)
  self:_refresh_scene_root()
  self:_refresh_cam(panel_key, force_cam)
  self:_refresh_background(panel_key)
  self:_refresh_temp_player()
end

function M:_consume_first_in()
  local is_first_in = self._is_first_in_pending
  self._is_first_in_pending = false
  return is_first_in
end

function M:_refresh_scene_root()
  CsDyeingModuleUtil.InitHairDyeingEnv(self.ui_scene_obj.transform)
  self._follow_target = UIUtil.find_trans(self.ui_scene_obj, "Art/FollowTarget")
  self._look_target = UIUtil.find_trans(self.ui_scene_obj, "Art/LookTarget")
  self._player_root = UIUtil.find_trans(self.ui_scene_obj, "Art/PlayerRoot")
end

function M:_refresh_cam(panel_key, force)
  if self._is_ui_scene_deferred then
    return
  end
  local new_state = hair_dyeing_module.cam_state[panel_key] or hair_dyeing_module.cam_state.mode_select
  if not force and self._cur_cam_state == new_state then
    return
  end
  if string.is_valid(self._cur_cam_state) then
    CsGameplayUtilitiesCameraUtil.PopState(self._cur_cam_state)
  end
  self._cur_cam_state = new_state
  if force then
    CsUIUtil.SetNextCameraBlendCut(new_state)
  end
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform(self._cur_cam_state, self._follow_target, self._look_target)
end

function M:_get_panel_display_tag(panel_key)
  local cfg = hair_dyeing_module:get_tab_cfg(panel_key)
  local display_tag = cfg and cfg.atl or ""
  if not string.is_valid(display_tag) or display_tag == "null" then
    return ""
  end
  return display_tag
end

function M:_play_panel_action(panel_key)
  self:finish_dye_action(false)
  if self._is_ui_scene_deferred then
    return
  end
  if not CsAppearanceManagerUtil.IsTempPlayerDressUpReady() then
    self:_schedule_panel_action(panel_key)
    return
  end
  local display_tag = self:_get_panel_display_tag(panel_key)
  self:_stop_panel_action_delay()
  appearance_module:play_dress_up_pose(display_tag, "")
end

function M:_stop_panel_action_delay()
  if self._panel_action_delay_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._panel_action_delay_co)
    self._panel_action_delay_co = nil
  end
end

function M:_schedule_panel_action(panel_key, retry_left)
  self:_stop_panel_action_delay()
  retry_left = retry_left or panel_action_retry_max
  if retry_left <= 0 then
    return
  end
  self._panel_action_delay_co = CsCoroutineManagerUtil.Invoke(panel_action_replay_delay, function()
    self._panel_action_delay_co = nil
    if is_null(self.game_obj) or not self.is_active then
      return
    end
    local key = panel_key or self._cur_panel_key
    if key == nil or key ~= self._cur_panel_key then
      return
    end
    if not CsAppearanceManagerUtil.IsTempPlayerDressUpReady() then
      self:_schedule_panel_action(key, retry_left - 1)
      return
    end
    self:_play_panel_action(key)
  end)
end

function M:_refresh_temp_player()
  self:_stop_panel_action_delay()
  self:_reset_player_rotation()
  appearance_module:create_temp_player(self._player_root, temp_player_owner)
  appearance_module:reset_cloth()
  appearance_module:set_cloth_show_state_by_part_ids(hidden_headwear_part_ids, false)
  CsAppearanceManagerUtil.SetOnTempPlayerReadyCallback(function()
    if is_null(self.game_obj) or not self.is_active then
      return
    end
    appearance_module:set_cloth_show_state_by_part_ids(hidden_headwear_part_ids, false)
    if self._perform_panel_key == nil and self._cur_panel_key ~= nil then
      local cur_panel = self._panels[self._cur_panel_key]
      if cur_panel ~= nil and cur_panel._preview_cur_color then
        cur_panel:_preview_cur_color()
      end
      self:_apply_panel_region_pulse(self._cur_panel_key)
    end
    self:_schedule_panel_action()
  end)
end

function M:_refresh_cur_workspace_panel(is_appearance_return)
  local panel_key = self._cur_panel_key
  if panel_key ~= "flower" and panel_key ~= "dye" and panel_key ~= "exchange" then
    return
  end
  local panel = self._panels[panel_key]
  if is_appearance_return and panel ~= nil and panel.refresh_after_appearance then
    panel:refresh_after_appearance()
  elseif panel ~= nil and panel.refresh then
    panel:refresh()
  end
end

function M:_refresh_dyeable_state()
  local panel = self._panels[self._cur_panel_key]
  if panel ~= nil and panel.refresh_dyeable_state then
    panel:refresh_dyeable_state()
  end
end

function M:_stop_appearance_return_sync()
  if self._appearance_return_sync_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._appearance_return_sync_co)
    self._appearance_return_sync_co = nil
  end
end

function M:_schedule_appearance_return_sync(panel_key_to_restore)
  self:_stop_appearance_return_sync()
  self._appearance_return_sync_co = CsCoroutineManagerUtil.Invoke(appearance_return_sync_delay, function()
    self._appearance_return_sync_co = nil
    if is_null(self.game_obj) or not self.is_active then
      return
    end
    local style_id = hair_dyeing_module:sync_cur_style_id_from_appearance()
    if style_id ~= nil and 0 < style_id then
      appearance_module:active_attrib_by_id(style_id)
      CsDyeingModuleUtil.RefreshHairDyeTempPlayerColor()
    end
    appearance_module:set_cloth_show_state_by_part_ids(hidden_headwear_part_ids, false)
    self:_refresh_cur_workspace_panel(true)
    if panel_key_to_restore ~= nil then
      if self._cur_panel_key ~= panel_key_to_restore then
        return
      end
      self:_switch_panel(panel_key_to_restore)
      self:_apply_panel_region_pulse(panel_key_to_restore)
      self:_hide_result()
    elseif self._cur_panel_key ~= nil then
      self:_refresh_background(self._cur_panel_key)
      self:_play_panel_action(self._cur_panel_key)
    end
  end)
end

function M:_add_ui_listener()
  self.binder:BindViewCallback(self._trans_model_area, EventTriggerType.Drag, pack(self, M._on_drag))
end

function M:_handle_back_input(action)
  if self._perform_panel_key ~= nil or hair_dyeing_module:is_dye_request_pending() then
    return
  end
  if self._cur_panel_key == "exchange" then
    self:_back_from_exchange()
    return
  end
  if self._cur_mode ~= nil then
    self:show_mode_select()
    return
  end
  self:close_self()
end

function M:_on_drag(evt)
  if self._perform_panel_key ~= nil then
    return
  end
  local delta_x = evt.delta.x
  self._cur_euler_y = self._cur_euler_y - delta_x * hair_dyeing_module.rotate_speed
  appearance_module:update_player_euler_angles_y(self._cur_euler_y)
end

function M:_reset_player_rotation()
  self._cur_euler_y = 0
  appearance_module:update_player_euler_angles_y(0)
end

return M
