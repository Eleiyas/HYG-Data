local M = G.Class("ToolWheelPanel", G.UIPanel)
local base = G.UIPanel
local show_tool_bar_max_time = 0.3
local SlotNum = 9
local TOOL_WHEEL_DEBUG = false

local function _log_tw(msg)
  if TOOL_WHEEL_DEBUG then
    Logger.Log("[ToolWheel] " .. msg)
  end
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/ToolWheelPanel"
  self._is_tab_down = false
  self._has_notified_self_hide = false
  self._all_tools_items = nil
  self._all_tools_list_items = nil
  self._all_tools = nil
  self._tab_down_time = 0
  self._tab_down_click_time = 0
  self._is_pointer_enter = false
  self._is_show_tool_bar = false
  self._is_mouse_position_ready = true
  self._cur_select_index = 0
  self._cur_equip_index = 0
  self._is_open = false
  self._is_list = false
  self._pending_show_entrance_on_hide = false
  self._is_open_skin_page = false
  self._tool_item_callbacks = {
    on_click = pack(self, M._on_tool_item_click),
    on_pointer_enter = pack(self, M._on_tool_item_pointer_enter),
    on_pointer_exit = pack(self, M._on_tool_item_pointer_exit),
    on_begin_drag = pack(self, M._on_tool_item_begin_drag),
    on_drop = pack(self, M._on_tool_item_drop),
    on_end_drag = pack(self, M._on_tool_item_end_drag)
  }
  self._mat_black_white = nil
  self._play_audio_delay_frame = 0
  self._pending_play_audio = false
  self._is_hide_close_listener = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self:_preload_select_text_cache()
  UIUtil.set_text(self._txt_equip_name, "")
  self.binder:BindViewCallback(self._rect_pointer, EventTriggerType.PointerEnter, pack(self, M._on_pointer_enter))
  self.binder:BindViewCallback(self._rect_pointer, EventTriggerType.PointerExit, pack(self, M._on_pointer_exit))
end

function M:on_enable()
  base.on_enable(self)
  if self._extra_data ~= nil then
    self._is_quick_farming = self._extra_data.is_quick_farming
  else
    self._is_quick_farming = false
  end
  self._is_open = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateToolRing)
  self._ui_follow_mouse:SetCamera(UIManagerInstance.ui_camera)
  self:_refresh_data()
  self:_refresh_tools_ui()
  if self._is_show_tool_bar then
    self._is_mouse_position_ready = not InputManagerIns:is_key_mouse()
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self.holder:set_player_ctrl_cfg(true, false, false)
      if InputManagerIns:is_key_mouse() then
        self:_enable_mouse_tool_wheel_mode()
      end
    end)
  end
end

function M:on_disable()
  base.on_disable(self)
  if self._is_tab_down then
    self:_handle_tab_up(nil)
  end
  self:_on_self_hide()
end

function M:on_destroy()
  base.on_destroy(self)
  if self._is_show_tool_bar then
    self._is_show_tool_bar = false
    InputManagerIns:lock_mouse_setup(false)
  end
end

function M:update(deltaTime)
  if self._is_show_tool_bar and not self._is_list then
    if InputManagerIns:is_joystick() then
      self:_update_gamepad_stick()
    elseif not self._is_pointer_enter then
      self:_update_rotate()
    end
  end
  self:_check_play_audio(deltaTime)
end

function M:_check_play_audio(deltaTime)
  if not self._is_show_tool_bar then
    self._pending_play_audio = false
  end
  self._play_audio_delay_frame = math.max(0, self._play_audio_delay_frame - 1)
  if self._pending_play_audio and self._play_audio_delay_frame <= 0 then
    AudioManagerIns:post_event(WType.event.Play_ui_main_toolRing_highlight, self._rect_select.gameObject, nil, nil, nil)
    self._pending_play_audio = false
    self._play_audio_delay_frame = 0
  end
end

function M:_send_play_audio()
  if not self._pending_play_audio then
    self._pending_play_audio = true
    self._play_audio_delay_frame = 3
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOpenStateNotify, function()
    if not self._is_open then
      self._is_open = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateToolRing)
    end
  end)
  local refresh_visible_tools = pack(self, M._refresh_visible_tools)
  self:add_evt_listener(EventID.LuaUpdateToolsSort, refresh_visible_tools)
  self:add_evt_listener(EventID.OnUpdatePlayTool, refresh_visible_tools)
  self:add_evt_listener(EventID.Tutorial.OnTutorialStart, function()
    if self.game_obj.activeInHierarchy then
      self:_refresh_tools_ui()
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.on_tool_wheel_down, pack(self, M._handle_tab_down))
  self:add_lua_listener(lua_event_module.event_type.show_tool_wheel_panel, pack(self, M._show_tool_wheel_panel))
end

function M:_refresh_visible_tools()
  if not self._is_show_tool_bar then
    return
  end
  self:_check_reset_dragging()
  self:_refresh_data()
  self:_refresh_tools_ui()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.ToolWheel, self._btn_close)
  self:bind_input_and_fun(ActionType.Act.ToolWheel, M._handle_tab_up, ActionType.EType.ButtonReleased)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:handle_input_action(action)
  if not action or action.handled then
    return
  end
  self:_inter_handle_input_action(action)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self.btn_pointer, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._btn_close_list, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._btn_tool_skinning, function()
    self:_on_btn_tool_skinning_click()
  end)
end

function M:_on_btn_tool_skinning_click()
  self._is_open_skin_page = true
  UIManagerInstance:open("UI/ToolSkin/ToolSkinPage")
end

function M:_on_btn_close_click()
  if self._is_tab_down == false then
    return
  end
  local items = self:_get_current_tools_items()
  local cls = items[self._cur_select_index]
  self:_put_on_equip(cls)
  self._is_tab_down = false
  self:_hide_tool_bar()
end

function M:_put_on_equip(cls)
  if not (not is_null(cls) and cls.data) or cls.is_lock then
    return
  end
  if self._is_open_skin_page then
    return
  end
  if cls.data.ConfigId and cls.data.ConfigId ~= 0 and not red_point_module:is_recorded_with_id(red_point_module.red_point_type.new_tool, cls.data.ConfigId) then
    red_point_module:record_with_id(red_point_module.red_point_type.new_tool, cls.data.ConfigId)
  end
  lua_event_module:send_event(lua_event_module.event_type.before_tool_wheel_bar_put_on_equip, cls.data.ConfigId)
  local guid = player_module:get_player_guid()
  if cls.data.ItemGuid == 0 then
    CsToolUtil.PlayerManualUnequip(guid)
  else
    local config_id = cls.data.ConfigId or 0
    if CsQuickFarmingModuleUtil.IsFarmTool(config_id) then
      CsQuickFarmingModuleUtil.EquipFarmToolFromToolWheel(cls.data.ItemGuid)
    end
    CsToolUtil.EquipToolByMakeGuid(guid, cls.data.ItemGuid)
    if config_id ~= 0 and config_id ~= 20015 then
      EventCenter.Broadcast(EventID.ShowStrength, 2)
    end
  end
end

function M:_refresh_data()
  self._cur_select_index = 0
  self._is_pointer_enter = false
  self._cur_equip_index = player_module:get_cur_equip_tool_index()
  self._all_tools = player_module:get_all_tool()
  self:_build_display_data()
end

function M:_build_display_data()
  local tools = self._all_tools
  local count = #tools
  self._display_tools = {}
  self._display_to_real = {}
  self._real_to_display = {}
  for i = 1, count do
    self._display_tools[i] = tools[i]
    self._display_to_real[i] = i
    self._real_to_display[i] = i
  end
  if self._is_list and 9 <= count then
    local bare_index
    for i, v in ipairs(tools) do
      if not is_null(v) and v.BareSlot then
        bare_index = i
        break
      end
    end
    if bare_index and bare_index ~= 9 then
      self._display_tools[9] = tools[bare_index]
      self._display_tools[bare_index] = tools[9]
      self._display_to_real[9] = bare_index
      self._display_to_real[bare_index] = 9
      self._real_to_display[bare_index] = 9
      self._real_to_display[9] = bare_index
    end
  end
end

function M:_refresh_tools_ui()
  if self._all_tools_items == nil then
    self._all_tools_items = {}
  end
  if self._all_tools_list_items == nil then
    self._all_tools_list_items = {}
  end
  local trans_parent = self:_get_current_tools_parent()
  local items = self:_get_current_tools_items()
  for i, v in ipairs(self._display_tools) do
    local cls = items[i]
    if cls == nil then
      local obj = UIUtil.find_gameobject(trans_parent, "obj_tool_item_" .. i)
      cls = self:add_panel("UI/MainPage/ToolWheelItem", obj.transform, self._tool_item_callbacks)
      items[i] = cls
    end
    self:_set_tool_item(cls, i)
  end
  local select_cls = items[self._cur_select_index]
  if select_cls then
    select_cls:set_selected(true)
  end
end

function M:_set_tool_item(cls, index)
  local data = self._display_tools[index]
  local is_lock = false
  local display_equip_index = self._real_to_display[self._cur_equip_index] or self._cur_equip_index
  cls:set_data(index, data, is_lock, display_equip_index, self._is_quick_farming, InputManagerIns:is_key_mouse())
end

function M:_on_tool_item_click(cls)
  if not self._is_tab_down then
    return
  end
  self:_put_on_equip(cls)
  self._is_tab_down = false
  self:_hide_tool_bar()
end

function M:_on_tool_item_pointer_enter(cls)
  if not self._is_mouse_position_ready then
    return
  end
  if not cls.index then
    return
  end
  _log_tw("PointerEnter index:" .. cls.index .. " cur_select:" .. self._cur_select_index)
  self._is_pointer_enter = true
  self:_set_tool_index(cls.index)
end

function M:_on_tool_item_pointer_exit(cls)
  if not cls.index then
    return
  end
  _log_tw("PointerExit index:" .. cls.index .. " cur_select:" .. self._cur_select_index)
  self._is_pointer_enter = false
  self:_init_select()
end

function M:_on_tool_item_begin_drag(cls)
  if not cls.index then
    return
  end
  self:_refresh_all_slot(true)
  self._dragging_index = cls.index
  AudioManagerIns:post_event(WType.event.Play_ui_fb_toolwheel_pick, self._rect_select.gameObject, nil, nil, nil)
end

function M:_on_tool_item_drop(cls)
  if not cls.index or not self._dragging_index then
    return
  end
  local data = cls.data
  local is_empty = is_null(data) or data.ConfigId == 0 and not data.BareSlot
  local is_mobile_bare_slot = not is_null(data) and data.BareSlot and not InputManagerIns:is_key_mouse()
  if is_empty or is_mobile_bare_slot then
    return
  end
  local real_src = self._display_to_real[self._dragging_index] or self._dragging_index
  local real_dst = self._display_to_real[cls.index] or cls.index
  player_module:exchange_quick_slot_req(real_src, real_dst)
  if not self._is_list then
    self:_set_tool_index(cls.index)
  end
end

function M:_on_tool_item_end_drag(cls)
  if not cls.index then
    return
  end
  self._dragging_index = nil
  self:_refresh_all_slot(false)
  AudioManagerIns:post_event(WType.event.Play_ui_fb_toolwheel_down, self._rect_select.gameObject, nil, nil, nil)
end

function M:_refresh_all_slot(enable)
  local items = self:_get_current_tools_items()
  for _, cls in pairs(items) do
    cls:set_drop_target_active(enable)
  end
end

function M:_update_rotate()
  if not self._is_mouse_position_ready then
    return
  end
  local all_count = #self._display_tools
  if all_count <= 0 then
    return
  end
  local rota_z = (-self._rect_follow_mouse.localEulerAngles.z + 360 / all_count / 2) % 360
  local index = math.abs(math.floor(rota_z / (360 / all_count))) + 1
  self:_set_tool_index(index)
end

local GAMEPAD_STICK_DEADZONE = 0.3

function M:_update_gamepad_stick()
  local all_count = #self._display_tools
  if all_count <= 0 then
    return
  end
  local stick_x, stick_y = InputManagerIns:get_vector2(ActionType.Act.RightStick)
  if not stick_x or not stick_y then
    return
  end
  local magnitude = math.sqrt(stick_x * stick_x + stick_y * stick_y)
  if magnitude < GAMEPAD_STICK_DEADZONE then
    return
  end
  local angle_rad = math.atan(stick_x, stick_y)
  local angle_deg = math.deg(angle_rad)
  if angle_deg < 0 then
    angle_deg = angle_deg + 360
  end
  self._rect_follow_mouse.localEulerAngles = Vector3(0, 0, -angle_deg)
  local sector = 360 / all_count
  local rota_z = (angle_deg + sector / 2) % 360
  local index = math.floor(rota_z / sector) + 1
  self:_set_tool_index(index)
end

function M:_set_tool_index(index)
  if self._cur_select_index == index then
    return
  end
  local items = self:_get_current_tools_items()
  local cls = items[index]
  if cls == nil then
    return
  end
  local last_cls = items[self._cur_select_index]
  if last_cls then
    _log_tw("deselect old index:" .. self._cur_select_index)
    last_cls:set_selected(false)
    last_cls:reset_transition_state()
  end
  self._cur_select_index = index
  cls:set_selected(true)
  self:_set_select_txt()
  self:_send_play_audio()
end

function M:_preload_select_text_cache()
  self._empty_handed_text = UIUtil.get_text_by_id("Tool_List_Empty_Handed")
end

function M:_get_tool_display_name(data)
  if data == nil then
    return ""
  end
  if data.BareSlot then
    if not self._empty_handed_text then
      self._empty_handed_text = UIUtil.get_text_by_id("Tool_List_Empty_Handed")
    end
    return self._empty_handed_text
  end
  local config_id = data.ConfigId or 0
  if config_id == 0 then
    return "-"
  end
  local cfg = item_module:get_cfg_by_id(config_id)
  if is_null(cfg) then
    return "-"
  end
  return cfg.name
end

function M:_set_select_txt()
  local name_str = "-"
  local items = self:_get_current_tools_items()
  if self._cur_select_index > 0 then
    local cls = items[self._cur_select_index]
    if cls == nil then
      name_str = ""
    else
      name_str = self:_get_tool_display_name(cls.data)
    end
  else
    local equip_data = self._all_tools and self._all_tools[self._cur_equip_index] or nil
    if equip_data ~= nil then
      name_str = self:_get_tool_display_name(equip_data)
    end
  end
  UIUtil.set_text(self._txt_equip_name, name_str)
end

function M:_reset_all_items_transition()
  local items = self:_get_current_tools_items()
  for _, cls in pairs(items) do
    cls:reset_transition_state()
  end
end

function M:_init_select(skip_select_txt)
  local items = self:_get_current_tools_items()
  local last_cls = items[self._cur_select_index]
  if last_cls then
    _log_tw("init_select deselect index:" .. self._cur_select_index)
    last_cls:set_selected(false)
    last_cls:reset_transition_state()
  end
  self._cur_select_index = 0
  if not skip_select_txt then
    self:_set_select_txt()
  end
end

function M:_handle_back(action)
  if self._is_show_tool_bar then
    self:_handle_tab_up(action)
  else
    action.handled = false
  end
end

function M:_handle_tab_down(action)
  if GameplayUtilities_Avatar.ShouldShowToolWheelUnavailabeTip() then
    UIUtil.show_tips_by_text_id("Common_Page_Lock_Tip")
    return
  end
  if CsTutorialManagerUtil.tutorialShowing and CsTutorialModuleUtil.lockToolWheelHide and CsTutorialModuleUtil.toolWheelHideLockTime > 0 then
    InputManagerIns:lock_input_while(CsTutorialModuleUtil.toolWheelHideLockTime)
  end
  if not player_module:ui_default_validate_player_states() then
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
      error_type = "OpenToolWheelPanel",
      error_info = "player_states_invalid"
    })
    return
  end
  if not self._is_open then
    local error_info = "is_open:" .. tostring(self._is_open) .. ",can_equip_tool:" .. tostring(player_module:get_can_equip_tool())
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
      error_type = "OpenToolWheelPanel",
      error_info = error_info
    })
    return
  end
  if InputManagerIns:is_joystick() then
    if not self._is_tab_down then
      self._is_tab_down = true
      self:_show_tool_bar()
    end
    return
  end
  self._is_tab_down = not self._is_tab_down
  local guid = player_module:get_last_equip_make_guid()
  if Time.realtimeSinceStartup - self._tab_down_click_time < show_tool_bar_max_time and 0 < guid then
    self._is_tab_down = false
    self._tab_down_click_time = 0
  else
    self._tab_down_click_time = Time.realtimeSinceStartup
  end
  if self._is_tab_down then
    self:_show_tool_bar()
  else
    self:_hide_tool_bar()
  end
end

function M:_handle_tab_up(action)
  if not self._is_tab_down then
    return
  end
  local items = self:_get_current_tools_items()
  local cls = items[self._cur_select_index]
  if InputManagerIns:is_key_mouse() and action ~= nil and cls == nil then
    return
  end
  self:_put_on_equip(cls)
  self._is_tab_down = false
  self:_hide_tool_bar()
end

function M:_show_tool_wheel_panel()
  if not player_module:ui_default_validate_player_states() then
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
      error_type = "OpenToolWheelPanel",
      error_info = "player_states_invalid"
    })
    return
  end
  if not self._is_open then
    local error_info = "is_open:" .. tostring(self._is_open) .. ",can_equip_tool:" .. tostring(player_module:get_can_equip_tool())
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
      error_type = "OpenToolWheelPanel",
      error_info = error_info
    })
    return
  end
  self._is_tab_down = true
  self:_show_tool_bar()
end

function M:_enable_mouse_tool_wheel_mode()
  if not self._is_show_tool_bar then
    return
  end
  self._ui_follow_mouse:SetIsCanUpdate(false)
  InputManagerIns:mouse_tool_wheel_mode(self:_get_mouse_position())
  InputManagerIns:lock_mouse_setup(true)
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if not self._is_tab_down or not self._is_show_tool_bar then
      return
    end
    self:_init_select()
    self:_reset_all_items_transition()
    self._is_mouse_position_ready = true
    self._ui_follow_mouse:SetIsCanUpdate(true)
  end)
end

function M:_show_tool_bar()
  self._is_open_skin_page = false
  self:set_last_sibling()
  self:change_state(EUIState.Show)
  local use_ring = InputManagerIns:is_key_mouse() or InputManagerIns:is_joystick()
  self._is_list = not use_ring
  self._is_mouse_position_ready = not InputManagerIns:is_key_mouse()
  self:_refresh_data()
  self:_refresh_tools_ui()
  self.config.input_penetrate = false
  InputManagerIns:lock_3C(self, input_lock_type.lock_buttons)
  self._is_show_tool_bar = true
  if use_ring then
    self._rect_tools_parent:SetAnchoredPosX(0)
    self._rect_follow_mouse:SetAnchoredPosX(0)
    UIUtil.set_active(self._trans_tool_bar, true)
    UIUtil.set_active(self._trans_tool_list, false)
  else
    self._rect_tools_parent1:SetAnchoredPosX(0)
    self._rect_follow_mouse1:SetAnchoredPosX(0)
    UIUtil.set_active(self._trans_tool_bar, false)
    UIUtil.set_active(self._trans_tool_list, true)
  end
  UIUtil.set_active(self._btn_tool_skinning, CsToolSkinModuleUtil.HasAnyNonDefaultSkinUnlocked())
  lua_event_module:send_event(lua_event_module.event_type.open_tool_wheel)
  self:_on_self_show()
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    self.holder:set_player_ctrl_cfg(true, false, false)
    if InputManagerIns:is_key_mouse() then
      self:_enable_mouse_tool_wheel_mode()
    end
  end)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.open_tool_wheel_panel, "OpenToolWheelPanel", {})
end

function M:_hide_tool_bar()
  self:_check_reset_dragging()
  self:change_state(EUIState.Hide)
  self:_on_self_hide()
end

function M:exit_anim_call_back()
  base.exit_anim_call_back(self)
  _log_tw("exit_anim_call_back cur_select:" .. self._cur_select_index)
  self._is_show_tool_bar = false
  self.config.input_penetrate = true
  InputManagerIns:unlock_3C(self)
  self._ui_follow_mouse:SetIsCanUpdate(false)
  self:_init_select(true)
  UIUtil.set_active(self._trans_tool_bar, false)
  UIUtil.set_active(self._trans_tool_list, false)
  InputManagerIns:lock_mouse_setup(false)
  self.holder:refresh_ability_availability()
end

function M:_on_pointer_enter(evt)
  self._is_pointer_enter = true
  self:_init_select()
end

function M:_on_pointer_exit(evt)
  self._is_pointer_enter = false
end

function M:is_showing()
  return self._is_show_tool_bar
end

function M:set_last_sibling()
  self.trans:SetAsLastSibling()
end

function M:_check_reset_dragging()
  if self._dragging_index then
    local items = self:_get_current_tools_items()
    local cls = items[self._dragging_index]
    if cls then
      cls:cancel_drag()
    end
    self._dragging_index = nil
  end
end

function M:_get_current_tools_parent()
  if self._is_list then
    return self._trans_tools_parent1
  end
  return self._rect_tools_parent
end

function M:_get_mouse_position()
  return UIManagerInstance.ui_camera:WorldToViewportPoint(self._rect_tools_parent.position)
end

function M:_get_current_tools_items()
  if self._all_tools_items == nil then
    self._all_tools_items = {}
  end
  if self._all_tools_list_items == nil then
    self._all_tools_list_items = {}
  end
  if self._is_list then
    return self._all_tools_list_items
  else
    return self._all_tools_items
  end
end

function M:_on_self_hide()
  if self._has_notified_self_hide then
    return
  end
  self._has_notified_self_hide = true
  self._pending_show_entrance_on_hide = true
  local ctrl_ui = player_controller.ctrl_ui
  if ctrl_ui then
    ctrl_ui:on_tool_wheel_panel_hide()
  end
  local entrance_panel = self.holder:get_panel(MainPanelType.EntranceButton)
  if entrance_panel then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if is_null(self.game_obj) or not self._pending_show_entrance_on_hide then
        return
      end
      self._pending_show_entrance_on_hide = false
      local panel = self.holder:get_panel(MainPanelType.EntranceButton)
      if panel then
        panel:show_top_right_btns()
      end
    end)
  end
end

function M:_on_self_show()
  self._has_notified_self_hide = false
  self._pending_show_entrance_on_hide = false
  local entrance_panel = self.holder:get_panel(MainPanelType.EntranceButton)
  if entrance_panel then
    entrance_panel:hide_top_right_btns()
  end
  local ctrl_ui = player_controller.ctrl_ui
  if ctrl_ui then
    ctrl_ui:on_tool_wheel_panel_show()
  end
end

function M:reset_is_tab_down()
  self._is_tab_down = false
end

return M
