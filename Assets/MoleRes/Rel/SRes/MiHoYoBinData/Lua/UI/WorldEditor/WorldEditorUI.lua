world_editor_module = world_editor_module or {}
world_editor_module._cname = "world_editor_module"
local CROSS_DAY_ENTER_BANNED_SECONDS = 60
local CROSS_DAY_SAVE_POPUP_SECONDS = 30
local CROSS_DAY_FORCE_EXIT_SECONDS = 10
local CROSS_DAY_EXIT_WATCH_MAX_INTERVAL = 30
local CROSS_DAY_WRAP_JUMP_SECONDS = 3600

local function _cross_day_text_id(outdoor_id, indoor_id)
  if level_module:cur_level_is_player_house() or level_module:cur_level_is_npc_house() then
    return indoor_id
  end
  return outdoor_id
end

local function _check_valid_scene()
  if level_module:cur_world_type_is_main() then
    return true
  end
  if level_module:cur_level_is_player_house() then
    return true
  end
  if level_module:cur_level_is_npc_house() then
    return true
  end
  return false
end

local function _get_tip_text_and_reason()
  local tip_text = ""
  local reason = player_visit_module.world_temp_close_visit_reason.none
  if level_module:cur_world_type_is_main() then
    tip_text = string.format([[
%s
%s]], UIUtil.get_text_by_id("Visit_DoorClosed_PlanetEdit_Check1.1"), UIUtil.get_text_by_id("Visit_DoorClosed_PlanetEdit_Check1.2"))
    reason = player_visit_module.world_temp_close_visit_reason.island_edit
  end
  if level_module:cur_level_is_player_house() then
    tip_text = UIUtil.get_text_by_id("Visit_HouseClosed_Check")
    reason = player_visit_module.world_temp_close_visit_reason.room_edit
  end
  if level_module:cur_level_is_npc_house() then
    tip_text = UIUtil.get_text_by_id("Visit_HouseClosed_Check")
    reason = player_visit_module.world_temp_close_visit_reason.npc_room_edit
  end
  return tip_text, reason
end

function world_editor_module:is_npc_house_decor_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseMitaiHouse)
end

function world_editor_module:try_block_npc_house_decor_with_tip()
  if not self:is_npc_house_decor_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function world_editor_module:is_cur_house_decor_blocked()
  if level_module:cur_level_is_npc_house() then
    return self:is_npc_house_decor_blocked()
  end
  if level_module:cur_level_is_player_house() then
    return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseHouseDecor)
  end
  return false
end

local ENTER_INPUT_LOCK_TIMEOUT = 30
local EXIT_PENDING_TIMEOUT = 60

function world_editor_module:_lock_enter_input()
  self._enter_lock_gen = (self._enter_lock_gen or 0) + 1
  local gen = self._enter_lock_gen
  if not self._enter_input_locked then
    self._enter_input_locked = true
    InputManagerIns:lock_input(input_lock_from.WorldEditorEnter)
  end
  CsCoroutineManagerUtil.Invoke(ENTER_INPUT_LOCK_TIMEOUT, function()
    if self._enter_lock_gen ~= gen then
      return
    end
    self:unlock_enter_input()
  end)
end

function world_editor_module:unlock_enter_input()
  self._lock_for_temp_close_notify = false
  if not self._enter_input_locked then
    return
  end
  self._enter_input_locked = false
  self._enter_lock_gen = (self._enter_lock_gen or 0) + 1
  InputManagerIns:unlock_input(input_lock_from.WorldEditorEnter)
end

function world_editor_module:hand_off_temp_close_notify_lock()
  if not self._lock_for_temp_close_notify then
    return
  end
  self:unlock_enter_input()
end

function world_editor_module:_watch_enter_edit_request()
  local gen = self._enter_lock_gen
  
  local function check()
    if self._enter_lock_gen ~= gen or not self._enter_input_locked then
      return
    end
    local editor = RuntimeWorldEditor.Current
    if editor == nil or is_null(editor) then
      self:unlock_enter_input()
      return
    end
    if editor.IsServerRequestInFlight then
      CsCoroutineManagerUtil.Invoke(0.2, check)
      return
    end
    if not editor.IsInEditMode then
      self._is_in_world_editor = false
      self:_stop_cross_day_exit_watch()
      self:set_pending_miyouzhu_order_entry(false)
      self:unlock_enter_input()
    end
  end
  
  CsCoroutineManagerUtil.Invoke(0.2, check)
end

function world_editor_module:_begin_exit_pending()
  self._exit_pending = true
  self._exit_pending_gen = (self._exit_pending_gen or 0) + 1
  self:_arm_exit_pending_timeout(self._exit_pending_gen)
end

function world_editor_module:_arm_exit_pending_timeout(gen)
  CsCoroutineManagerUtil.Invoke(EXIT_PENDING_TIMEOUT, function()
    self:_on_exit_pending_timeout(gen)
  end)
end

function world_editor_module:get_exit_pending_gen()
  return self._exit_pending_gen
end

function world_editor_module:_on_exit_pending_timeout(gen)
  if self._exit_pending_gen ~= gen or not self._exit_pending then
    return
  end
  local editor = RuntimeWorldEditor.Current
  local still_exiting = editor ~= nil and not is_null(editor) and (editor.IsInEditMode or editor.IsExitingEditMode or editor.IsServerRequestInFlight)
  if still_exiting then
    self:_arm_exit_pending_timeout(gen)
    return
  end
  self:_finish_exit_world_editor()
end

function world_editor_module:_on_exit_runtime_edit_mode_success()
  self:_finish_exit_world_editor()
end

function world_editor_module:_finish_exit_world_editor()
  if not self._exit_pending then
    return
  end
  self._exit_pending = false
  self._exit_pending_gen = (self._exit_pending_gen or 0) + 1
  self._is_in_world_editor = false
end

function world_editor_module:enter_world_editor(enter_multi_select, on_enter_confirmed)
  if self._wait_for_temp_close_count_down or self._is_in_world_editor or self._exit_pending then
    return false
  end
  if self:is_cur_house_decor_blocked() then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return false
  end
  if not self:check_can_enter_world_editor() then
    return false
  end
  local tip_text, reason = _get_tip_text_and_reason()
  player_visit_module:check_and_handle_world_temp_close_visit(tip_text, reason, nil, function()
    self:set_pending_enter_multi_select(enter_multi_select == true)
    self._wait_for_temp_close_count_down = true
    self._lock_for_temp_close_notify = true
    self:_lock_enter_input()
    if new_blueprint_module ~= nil then
      new_blueprint_module:clear_entering_place()
    end
    if on_enter_confirmed then
      on_enter_confirmed()
    end
  end)
  return true
end

function world_editor_module:process_enter_world_editor()
  self._lock_for_temp_close_notify = false
  local success = RuntimeWorldEditor.Current:EnterEditMode()
  if not success then
    self:set_pending_miyouzhu_order_entry(false)
    self:unlock_enter_input()
    return
  end
  self:_lock_enter_input()
  self:_watch_enter_edit_request()
  if not CsTutorialManagerUtil.IsNull() then
    CsTutorialManagerUtil.ForceQuitTutorial()
  end
  CsPlanetTreeUtil.CacheCurScenePlanetTreeLevel()
  self._is_in_world_editor = true
  self:_start_cross_day_exit_watch()
end

function world_editor_module:exit_world_editor(save, quit_temp_close, close_editor_page)
  local success = RuntimeWorldEditor.Current:ExitEditMode(save)
  if not success then
    return false
  end
  self:_stop_cross_day_exit_watch()
  self:_begin_exit_pending()
  if save and level_module:cur_level_is_npc_house() and CsMiTaiModuleUtil.curOrder then
    CsMiTaiModuleUtil.SaveMitaiDecorationOrder(CsMiTaiModuleUtil.curOrder.OrderCfgId)
  end
  if quit_temp_close ~= false then
    CsPlayerVisitModuleUtil.WorldTempCloseVisitReq(player_visit_module.world_temp_close_visit_reason.island_edit, true)
  end
  if close_editor_page ~= false then
    local window = UIManagerInstance:get_window_by_class("UI/WorldEditor/WorldEditorPage")
    if window then
      window:close_self()
    end
  end
  lua_event_module:send_event(lua_event_module.event_type.set_click_scene_active, true)
  return true
end

function world_editor_module:set_pending_enter_multi_select(pending)
  self._pending_enter_multi_select = pending == true
end

function world_editor_module:set_pending_miyouzhu_order_entry(pending)
  self._pending_miyouzhu_order_entry = pending == true
end

function world_editor_module:consume_pending_miyouzhu_order_entry()
  local pending = self._pending_miyouzhu_order_entry == true
  self._pending_miyouzhu_order_entry = false
  return pending
end

function world_editor_module:consume_pending_enter_multi_select()
  local pending = self._pending_enter_multi_select == true
  self._pending_enter_multi_select = false
  return pending
end

function world_editor_module:set_pending_exit_multi_select(pending)
  self._pending_exit_multi_select = pending == true
end

function world_editor_module:consume_pending_exit_multi_select()
  local pending = self._pending_exit_multi_select == true
  self._pending_exit_multi_select = false
  return pending
end

function world_editor_module:set_pending_locate_blueprint(domain, key)
  self._pending_locate_blueprint = {domain = domain, key = key}
end

function world_editor_module:consume_pending_locate_blueprint()
  local pending = self._pending_locate_blueprint
  self._pending_locate_blueprint = nil
  return pending
end

function world_editor_module:set_pending_blueprint_compliance_notice(pending)
  self._pending_blueprint_compliance_notice = pending == true
end

function world_editor_module:consume_pending_blueprint_compliance_notice()
  local pending = self._pending_blueprint_compliance_notice == true
  self._pending_blueprint_compliance_notice = false
  return pending
end

function world_editor_module:clear_blueprint_pending_intents()
  self._pending_enter_multi_select = false
  self._pending_exit_multi_select = false
  self._pending_locate_blueprint = nil
  self._pending_blueprint_compliance_notice = false
end

function world_editor_module:_start_cross_day_exit_watch()
  self._cross_day_exit_gen = (self._cross_day_exit_gen or 0) + 1
  self._cross_day_exit_popup_shown = false
  self._cross_day_exit_prev_remaining = nil
  self._cross_day_exit_crossed = false
  self:_on_cross_day_exit_watch(self._cross_day_exit_gen)
end

function world_editor_module:_stop_cross_day_exit_watch()
  self._cross_day_exit_gen = (self._cross_day_exit_gen or 0) + 1
  self._cross_day_exit_popup_shown = false
  self._cross_day_exit_prev_remaining = nil
  self._cross_day_exit_crossed = false
end

function world_editor_module:_schedule_cross_day_exit_watch(gen)
  if self._cross_day_exit_gen ~= gen or not self._is_in_world_editor then
    return
  end
  local delay = 1
  if not self._cross_day_exit_crossed then
    local remaining = CsUIUtil.SecondsToNextCrossDay()
    local slack = remaining - CROSS_DAY_SAVE_POPUP_SECONDS
    delay = 1 < slack and math.min(CROSS_DAY_EXIT_WATCH_MAX_INTERVAL, slack) or 1
  end
  CsCoroutineManagerUtil.InvokeRealtime(delay, function()
    self:_on_cross_day_exit_watch(gen)
  end)
end

function world_editor_module:_on_cross_day_exit_watch(gen)
  if self._cross_day_exit_gen ~= gen or not self._is_in_world_editor then
    return
  end
  local editor = RuntimeWorldEditor.Current
  if editor == nil or is_null(editor) then
    self:_stop_cross_day_exit_watch()
    return
  end
  if not editor.IsInEditMode then
    self:_schedule_cross_day_exit_watch(gen)
    return
  end
  local remaining = CsUIUtil.SecondsToNextCrossDay()
  local prev = self._cross_day_exit_prev_remaining
  self._cross_day_exit_prev_remaining = remaining
  local crossed = prev ~= nil and remaining > prev + CROSS_DAY_WRAP_JUMP_SECONDS
  if crossed or self._cross_day_exit_crossed then
    self._cross_day_exit_crossed = true
    if not self:_exit_world_editor_for_cross_day(true) then
      self:_schedule_cross_day_exit_watch(gen)
    end
    return
  end
  if remaining <= CROSS_DAY_FORCE_EXIT_SECONDS then
    self._cross_day_exit_crossed = true
    if not self:_exit_world_editor_for_cross_day(true) then
      self:_schedule_cross_day_exit_watch(gen)
    end
    return
  end
  if remaining <= CROSS_DAY_SAVE_POPUP_SECONDS then
    self:_show_cross_day_exit_popup(remaining)
  end
  self:_schedule_cross_day_exit_watch(gen)
end

function world_editor_module:_show_cross_day_exit_popup(remaining_seconds)
  if self._cross_day_exit_popup_shown or not self._is_in_world_editor then
    return
  end
  self._cross_day_exit_popup_shown = true
  local auto_save_enabled = CsLocalSaveDataUtil.GetBool(LocalSaveID.WorldEditorAutoSave, false)
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(auto_save_enabled and UIUtil.get_text_by_id(_cross_day_text_id("WorldEditor_Auto_Save_Tip", "WorldEditor_Indoor_Auto_Save_Tip")) or UIUtil.get_text_by_id(_cross_day_text_id("WorldEditor_Save_Tip", "WorldEditor_Indoor_Save_Tip")), auto_save_enabled and UIUtil.get_text_by_id("WorldEditor_AutoSave_Confirm") or UIUtil.get_text_by_id("WorldEditor_Save_Confirm"), UIUtil.get_text_by_id("WorldEditor_Save_Cancel"), nil)
  popup:set_callbacks(function()
    world_editor_module:_exit_world_editor_for_cross_day(true)
  end, function()
    world_editor_module:_exit_world_editor_for_cross_day(false)
  end, function()
    world_editor_module:_exit_world_editor_for_cross_day(false)
  end, function()
    world_editor_module:_exit_world_editor_for_cross_day(true)
  end)
  local countdown = remaining_seconds - CROSS_DAY_FORCE_EXIT_SECONDS
  if 0 < countdown then
    popup:set_countdown(countdown)
  end
  popup.data.style = auto_save_enabled and ConfirmPopupStyle.ForcedPopup or ConfirmPopupStyle.NormalWithoutClose
  popup:show()
end

function world_editor_module:_exit_world_editor_for_cross_day(save)
  if not self:exit_world_editor(save, nil, false) then
    return false
  end
  local window = UIManagerInstance:get_window_by_class("UI/WorldEditor/WorldEditorPage")
  if window then
    window:invalidate_edit_session()
  end
  self:clear_blueprint_pending_intents()
  self:set_pending_miyouzhu_order_entry(false)
  UIManagerInstance:close_all_stack_window_without_main_page()
  return true
end

function world_editor_module:check_can_enter_world_editor()
  if not _check_valid_scene() then
    UIUtil.show_tips_by_text_id("WorldEditor_Online_Banned_Tip")
    return false
  end
  if CsUIUtil.SecondsToNextCrossDay() <= CROSS_DAY_ENTER_BANNED_SECONDS then
    UIUtil.show_tips_by_text_id(level_module:cur_world_type_is_main() and "WorldEditor_CrossDay_Banned_Tip" or "WorldEditor_Indoor_CrossDay_Banned_Tip")
    return false
  end
  if not player_module:is_local_player_scene_owner() then
    UIUtil.show_tips_by_text_id("WorldEditor_Online_Banned_Tip")
    return false
  end
  if CsInteractionUtil.IsFurnitureEditForbidden() then
    UIUtil.show_tips_by_text_id("Edit_Furniture_Tip_HasVisitor")
    return false
  end
  return true
end

return world_editor_module or {}
