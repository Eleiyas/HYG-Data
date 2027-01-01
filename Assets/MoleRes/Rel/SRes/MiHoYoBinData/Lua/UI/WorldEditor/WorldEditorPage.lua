local M = G.Class("WorldEditorPage", G.UIWindow)
local base = G.UIWindow
local ROAD_BRUSH_MODE_DECAL = 1
local GLOBAL_SHORTCUT_TIP_PATHS = {
  {
    key = "undo",
    path = "Content/Right/FunctionBtn/Btn_Revet/ShortCutInfo"
  },
  {
    key = "redo",
    path = "Content/Right/FunctionBtn/Btn_Recovery/ShortCutInfo"
  },
  {
    key = "save",
    path = "Content/Right/FunctionBtn/Btn_Save/ShortCutInfo"
  }
}

local function set_shortcut_tip_active(trans, active)
  if is_null(trans) then
    return
  end
  UIUtil.set_active(trans, active)
end

local L1_TAB_ORDER = {
  {
    key = "entity",
    toggle = "_toggle_entity",
    open_state = nil
  },
  {
    key = "road",
    toggle = "_toggle_road",
    open_state = "OpenStateSceneOverlay"
  },
  {
    key = "mountain",
    toggle = "_toggle_mountain",
    open_state = "OpenStateSceneRiverAndHillUgc"
  },
  {
    key = "river",
    toggle = "_toggle_river",
    open_state = "OpenStateSceneRiverAndHillUgc"
  }
}
local STATE_SHOWLIST_OFF = 0
local STATE_SHOWLIST_NORMAL = 1
local STATE_SHOWLIST_ROAD = 2
require("UI/WorldEditor/WorldEditorPage_IndoorExt")
require("UI/WorldEditor/WorldEditorPage_NpcHouseExt")
require("UI/WorldEditor/WorldEditorPage_UINavigation")

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/WorldEditor/WorldEditorPage"
  self.config.type = EUIType.Page
  self.edit_type = world_editor_module.edit_type.none
  self._cache_effect_list = {}
  self._session_inited = false
  self._is_closing = false
  self._cursor_active = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  UIUtil.set_active(self._trans_entity_panel, true)
  UIUtil.set_active(self._trans_road_panel, true)
  UIUtil.set_active(self._trans_terrain_panel, true)
  UIUtil.set_active(self._trans_printing_tips, false)
  self._entity_panel = self:add_panel("UI/WorldEditor/WorldEditorEntityPanel", self._trans_entity_panel)
  self._road_panel = self:add_panel("UI/WorldEditor/WorldEditorRoadPanel", self._trans_road_panel)
  self._terrain_panel = self:add_panel("UI/WorldEditor/WorldEditorTerrainPanel", self._trans_terrain_panel)
  self._single_entity_panel = self:add_panel("UI/WorldEditor/WorldEditorSingleEntityPanel", self._trans_single_entity_panel)
  self._multi_furniture_panel = self:add_panel_async("UI/WorldEditor/WorldEditorMultiFurniturePanel", nil, self.trans)
  self._setting_panel = self:add_panel("UI/WorldEditor/WorldEditorSettingPanel", self._trans_setting_panel)
  self._change_height_panel = self:add_panel("UI/WorldEditor/WorldEditorChangeHeightPanel", self._trans_change_height_panel)
  self._load_value_info_panel = self:add_panel_async("UI/LoadValue/LoadValueInfoPanel", nil, self._trans_load_value_root)
  self._load_value_hint_panel = self:add_panel_async("UI/LoadValue/LoadValueHintPanel", nil, self.trans)
  self._trans_main_track_root = self.trans:Find("main_track_root")
  self:_init_focus_machine()
  self._virtual_joy_stick.uiCam = UIManagerInstance.ui_camera
end

function M:on_enable()
  world_editor_module:unlock_enter_input()
  self._multi_room_ui_shown = nil
  self._global_shortcut_state_cur = nil
  if self._session_inited then
    base.on_enable(self)
    self:_correct_multi_select_ui()
    self:_consume_blueprint_place_session_intents()
    self:_sync_camera_input_suspend()
    return
  end
  self._session_inited = true
  self._is_miyouzhu_order_entry = world_editor_module:consume_pending_miyouzhu_order_entry()
  self:_refresh_scene_type()
  base.on_enable(self)
  local is_touch = InputManagerIns:is_touch()
  UIUtil.set_active(self._trans_mobile_move, is_touch)
  UIUtil.set_active(self._trans_mobile_rotate, is_touch)
  if is_touch then
    UIUtil.set_active(self._trans_mobile_rotate_icon, false)
    UIUtil.set_active(self._trans_mobile_action, false)
  end
  self._printing_tips_active = false
  self:set_printing_tips_active(false)
  self._last_is_editing = false
  self._tog_edit_mode.isOn = false
  self:_on_tog_edit_mode_click(false)
  self._toggle_entity.isOn = true
  self:_on_toggle_entity(true)
  self._toggle_road.isOn = false
  self:_on_toggle_road(false)
  self._toggle_mountain.isOn = false
  self:_on_toggle_mountain(false)
  self._toggle_river.isOn = false
  self:_on_toggle_river(false)
  self._entity_panel:clear_filter()
  if self._npc_dream_house_panel then
    self._npc_dream_house_panel:reset_enable_state()
  end
  self._terrain_panel:reset_mode_setting()
  self._setting_panel:reset_global_light_toggle()
  self:_check_open_state()
  self:reset_auto_save_timer()
  self:refresh_auto_save_ui()
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
  self:_closeFogCameraDensityMask()
  if self._edit_scene_type == world_editor_module.edit_scene_type.npc_house then
    if is_null(self._npc_dream_house_panel) then
      self._npc_dream_house_panel = self:add_panel_async("UI/WorldEditor/WorldEditorNpcDreamHousePanel", nil, self.trans)
    end
    self._npc_dream_house_panel:change_state(EUIState.Show)
  elseif not is_null(self._npc_dream_house_panel) then
    self._npc_dream_house_panel:change_state(EUIState.Hide)
  end
  self:_reset_multi_select_state()
  self:_reset_preview_state()
  local pending_enter_multi_select = world_editor_module:consume_pending_enter_multi_select()
  if pending_enter_multi_select and not is_null(RuntimeWorldEditor.Current) and not self:_is_multi_select_mode() then
    local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
    editCtrl:SetSelectMode(1)
  end
  self._focus_sm:reset()
  self._focus_sm:refresh()
  self:_consume_blueprint_place_session_intents()
  if world_editor_module:consume_pending_blueprint_compliance_notice() then
    new_blueprint_module:try_popup_compliance_notice()
  end
  self:_refresh_main_track_panel()
  self:_sync_camera_input_suspend()
end

function M:_consume_blueprint_place_session_intents()
  local need_exit_multi_select = world_editor_module:consume_pending_exit_multi_select()
  local pending_locate = world_editor_module:consume_pending_locate_blueprint()
  if not need_exit_multi_select and pending_locate == nil then
    return
  end
  if need_exit_multi_select then
    self:_exit_multi_select_if_needed()
  end
  if pending_locate ~= nil then
    self._entity_panel:locate_blueprint(pending_locate.domain, pending_locate.key)
  end
  if self._entity_panel then
    self._entity_panel:init_anim_trigger()
  end
end

function M:_reset_multi_select_state()
  self:_exit_multi_select_if_needed()
  if not is_null(self._multi_furniture_panel) then
    self._multi_furniture_panel:set_extra_data(nil)
    self._multi_furniture_panel:change_state(EUIState.Hide)
  end
end

function M:_exit_multi_select_if_needed()
  if not self:_is_multi_select_mode() then
    return
  end
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  editCtrl:SetSelectMode(0)
end

function M:_correct_multi_select_ui()
  if self:_is_multi_select_mode() then
    return
  end
  self:_on_exit_multi_select_mode()
end

function M:_on_tracking_data_changed()
  self:_refresh_main_track_panel()
end

function M:_is_show_main_track_panel()
  local check = not is_null(CsNpcGrowthModuleUtil) and CsNpcGrowthModuleUtil.IsFeastWorldEditorTracking or nil
  if is_null(check) or not check() then
    return false
  end
  if not level_module:cur_level_is_player_house() then
    return false
  end
  return not self:_is_in_preview()
end

function M:_is_in_preview()
  return not is_null(self._trans_preview) and self._trans_preview.gameObject.activeSelf
end

function M:_refresh_main_track_panel()
  if self._is_closing then
    return
  end
  if is_null(self._trans_main_track_root) then
    return
  end
  local is_show = self:_is_show_main_track_panel()
  if is_null(self._main_track_panel) then
    if not is_show then
      return
    end
    self._main_track_panel = self:add_panel_async("UI/Tracking/TrackingMainPanel", nil, self._trans_main_track_root)
    self._main_track_panel:set_hide_tog(true)
  end
  self._main_track_panel:change_state(is_show and EUIState.Show or EUIState.Hide)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaTrackingChange, pack(self, M._on_tracking_data_changed))
  self:add_evt_listener(EventID.UpdateTrackingInfo, pack(self, M._on_tracking_data_changed))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.SelectSingleEntity, pack(self, M.select_single_entity))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.DeselectSingleEntity, pack(self, M.deselect_single_entity))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.OnPerformHold, pack(self, M.on_perform_hold))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.OnSaveRsp, pack(self, M.on_save_rsp))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.ShowPlacePreview, pack(self, M._on_show_place_preview))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.HidePlacePreview, pack(self, M._on_hide_place_preview))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.EnterMultiSelectMode, pack(self, M._on_enter_multi_select_mode))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.ExitMultiSelectMode, pack(self, M._on_exit_multi_select_mode))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.MultiSelectChanged, pack(self, M._on_multi_select_changed))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.OnMultiPerformHold, pack(self, M._on_multi_perform_hold))
  self:add_evt_listener(EventID.WorldEdit.Common.OnTerrainRepairFinished, pack(self, M._on_terrain_repair_finished))
  self:add_evt_listener(EventID.WorldEdit.Common.OnEntityRepairFinished, pack(self, M._on_entity_repair_finished))
  self:add_evt_listener(EventID.AnimationEventTrigger, pack(self, M.on_animation_event_trigger))
  self:add_evt_listener(EventID.ControllerUIChange, pack(self, M._on_controller_ui_change))
end

function M:invalidate_edit_session()
  self._session_inited = false
  self._is_miyouzhu_order_entry = false
  self._cursor_active = false
  self._pending_hold_ui = nil
  self._multi_room_ui_shown = nil
  self._global_shortcut_state_cur = nil
  self.edit_type = world_editor_module.edit_type.none
  self:_reset_multi_select_state()
  self:_reset_preview_state()
end

function M:on_disable()
  base.on_disable(self)
  self:_force_suspend_camera_input()
end

function M:on_close()
  self._is_closing = true
  base.on_close(self)
  self:schedule_npc_house_exit_net_tip()
  self:invalidate_edit_session()
  self._focus_sm:reset()
  self._focus_sm:refresh()
  self:refresh_setting_active(false)
  self:deselect_single_entity()
  self:_on_hide_place_preview()
  if not is_null(self._main_track_panel) then
    self._main_track_panel:change_state(EUIState.Hide)
  end
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
  self:_revertFogCameraDensityMask()
  self._camera_input_suspended = nil
  self._is_closing = false
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  local can_undo = Undo.CanUndo()
  local can_redo = Undo.CanRedo()
  local can_save = self:_can_save_now()
  self._btn_undo.interactable = can_undo
  self._btn_redo.interactable = can_redo
  self._btn_save.interactable = can_save
  self:_refresh_global_shortcut_tips(can_undo, can_redo, can_save)
  self:_refresh_scene_cursor()
  self:_sync_camera_input_suspend()
  self:_flush_pending_hold_ui()
  self:refresh_multi_room_ui()
  self:refresh_global_shortcut_state()
  if InputManagerIns:is_touch() then
    local is_editing = RuntimeWorldEditor.Current and RuntimeWorldEditor.Current.tileGridEditHandler.IsContinuousEditInProgress
    if is_editing ~= self._last_is_editing then
      local suppress_restore = not is_editing and RuntimeWorldEditor.Current and RuntimeWorldEditor.Current.tileGridEditHandler.IsMultiTouchActive
      if not suppress_restore then
        self._last_is_editing = is_editing
        UIUtil.set_active(self._trans_mobile_move, not is_editing)
        UIUtil.set_active(self._trans_mobile_rotate, not is_editing)
      end
    end
  end
  if not is_null(self._trans_printing_tips) then
    local should_show = self._printing_tips_active and not CsUIUtil.IsPointerOverGameObject() and self._terrain_panel and self._terrain_panel:is_brush_active()
    self._trans_printing_tips.gameObject:SetActive(should_show)
    if should_show then
      self._trans_printing_tips.anchoredPosition = UIUtil.mouse_position_to_ui()
    end
  end
  self:_refresh_auto_save(deltaTime)
  self:_refresh_cross_day_tip(deltaTime)
end

function M:bind_input_action()
  self:bind_input_and_fun(ActionType.Act.Back, M._on_back_pressed, ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.Back, M._on_back_long_pressed, ActionType.EType.ButtonLongPressed)
  self:bind_input_and_fun(ActionType.Act.WorldEditorTestCamera, function()
    if InputManagerIns:is_joystick() then
      return
    end
    local x, y = InputManagerIns:get_vector2(ActionType.Act.WorldEditorTestCamera)
    x = x * CsAssetConfigManagerUtil.ugcCameraConfig.mobileCameraMoveSensitivity
    y = y * CsAssetConfigManagerUtil.ugcCameraConfig.mobileCameraMoveSensitivity
    if x and y then
      CsGameplayUtilitiesCameraUtil.MoveCamera(x, y)
    end
  end, ActionType.EType.ButtonRepeating)
  self:bind_input_and_fun(ActionType.Act.ButtonNorth, M._on_toggle_scene_cursor)
  self:bind_input_and_fun(ActionType.Act.ButtonWest, M._on_gamepad_button_west)
  self:bind_input_and_fun(ActionType.Act.DPad_Up, M._on_gamepad_switch_l1_tab)
  self:bind_input_and_fun(ActionType.Act.DPad_Down, M._on_gamepad_focus_npc_order)
  self:bind_input_and_fun(ActionType.Act.Start, M._on_gamepad_focus_setting)
  self:bind_input_and_btn(ActionType.Act.F, self._btn_photograph)
end

function M:_can_save_now()
  return RuntimeWorldEditor.Current ~= nil and RuntimeWorldEditor.Current.CanSaveNow
end

function M:_refresh_global_shortcut_tips(can_undo, can_redo, can_save)
  if not self._global_shortcut_tips then
    if is_null(self.trans) then
      return
    end
    self._global_shortcut_tips = {}
    for _, item in ipairs(GLOBAL_SHORTCUT_TIP_PATHS) do
      local trans = UIUtil.find_trans(self.trans, item.path)
      if is_null(trans) then
        Logger.LogError("[WorldEditorPage] 找不到全局快捷键提示节点: " .. item.path)
      else
        self._global_shortcut_tips[item.key] = trans
      end
    end
  end
  local is_joystick = InputManagerIns:is_joystick()
  local tips = self._global_shortcut_tips
  set_shortcut_tip_active(tips.undo, not is_joystick or can_undo)
  set_shortcut_tip_active(tips.redo, not is_joystick or can_redo)
  set_shortcut_tip_active(tips.save, not is_joystick or can_save)
end

function M:refresh_global_shortcut_state()
  local state
  if not InputManagerIns:is_joystick() then
    state = 0
  elseif self._npc_dream_house_panel and self._npc_dream_house_panel:is_order_list_expanded() then
    state = 0
  elseif not is_null(self._room_view_panel) and self._room_view_panel.is_active then
    state = 2
  else
    state = 1
  end
  if state == self._global_shortcut_state_cur then
    return
  end
  self._global_shortcut_state_cur = state
  self._state_group_global_shortcut:SetState(state)
end

function M:_on_gamepad_button_west()
  if self.edit_type == world_editor_module.edit_type.entity then
    return self._focus_sm:fire("focus_menu")
  end
end

function M:_on_gamepad_focus_setting()
  return self._focus_sm:fire("focus_setting")
end

function M:_on_back_pressed()
  if InputManagerIns:is_joystick() then
    self:_try_handle_back_layers()
  else
    self:handle_back()
  end
end

function M:_on_back_long_pressed()
  if not InputManagerIns:is_joystick() then
    return false
  end
  self:_exit_editor()
end

function M:set_scene_cursor_active(is_active)
  is_active = is_active and true or false
  self._cursor_active = is_active
  if is_active then
  end
  self:_on_toggle_hide(true)
  self:_refresh_mode_list_visible()
  self._focus_sm:refresh()
  lua_event_module:send_event(lua_event_module.event_type.on_world_editor_switch_cursor_mode, is_active)
end

function M:is_scene_cursor_active()
  return self._cursor_active
end

function M:_can_show_mode_list()
  local edit_type = self.edit_type
  if edit_type ~= world_editor_module.edit_type.entity and edit_type ~= world_editor_module.edit_type.road then
    return false
  end
  if is_null(self._trans_bottom) or not self._trans_bottom.gameObject.activeInHierarchy then
    return false
  end
  return true
end

function M:_can_toggle_scene_cursor()
  if not self:_can_show_mode_list() then
    return false
  end
  if self._single_entity_panel and self._single_entity_panel:is_entity_selected() then
    return false
  end
  if not is_null(self._multi_furniture_panel) and self._multi_furniture_panel.is_active then
    return false
  end
  if self._entity_panel and self._entity_panel.is_active and self._entity_panel:has_transient_layer() then
    return false
  end
  return true
end

function M:_on_toggle_scene_cursor()
  if not self:_can_toggle_scene_cursor() then
    return false
  end
  self:set_scene_cursor_active(not self._cursor_active)
end

function M:_refresh_mode_list_visible()
  local show_list = not self._cursor_active
  if self.edit_type == world_editor_module.edit_type.entity then
    if not self._entity_panel then
      return
    end
    if show_list == self._entity_panel.is_active then
      return
    end
    self._entity_panel:set_active(show_list)
    return
  end
  if self.edit_type == world_editor_module.edit_type.road then
    if not self._road_panel then
      return
    end
    if show_list == self._road_panel.is_active then
      return
    end
    self._road_panel:set_active(show_list)
  end
end

function M:_is_always_cursor_mode()
  local edit_type = self.edit_type
  return edit_type == world_editor_module.edit_type.mountain or edit_type == world_editor_module.edit_type.river
end

function M:_refresh_scene_cursor()
  if is_null(RuntimeWorldEditor.Current) then
    return
  end
  local enable = not self:_is_multi_list_expanded() and (self._cursor_active or self:_is_always_cursor_mode() or self:_is_multi_select_mode() or self:_is_holding_object())
  if self._single_entity_panel and enable then
    enable = not self._single_entity_panel:is_locating()
  end
  enable = enable and UIManagerInstance:is_top(self.guid)
  self:_refresh_showlist_tip(enable)
  if enable == self._last_cursor_enabled then
    return
  end
  self._last_cursor_enabled = enable
  RuntimeWorldEditor.Current:SetGamepadCursorEnabled(enable)
end

function M:_is_multi_list_expanded()
  if is_null(self._multi_furniture_panel) then
    return false
  end
  if not self._multi_furniture_panel.is_active then
    return false
  end
  return self._multi_furniture_panel._is_expanded == true
end

function M:_should_suspend_camera_input()
  if not self.is_active then
    return true
  end
  if not UIManagerInstance:is_top(self.guid) then
    return true
  end
  if self:_is_multi_list_expanded() then
    return true
  end
  if self._setting_panel and self._setting_panel.is_active then
    return true
  end
  return false
end

function M:_sync_camera_input_suspend()
  local editor = RuntimeWorldEditor.Current
  if is_null(editor) then
    return
  end
  local want = self:_should_suspend_camera_input()
  if want == self._camera_input_suspended then
    return
  end
  self._camera_input_suspended = want
  editor:SetCameraInputSuspended(want)
end

function M:_force_suspend_camera_input()
  self._camera_input_suspended = true
  local editor = RuntimeWorldEditor.Current
  if not is_null(editor) then
    editor:SetCameraInputSuspended(true)
  end
end

function M:_is_holding_object()
  if is_null(RuntimeWorldEditor.Current) then
    return false
  end
  local edit_handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  if is_null(edit_handler) or edit_handler.editCtrl == nil then
    return false
  end
  return edit_handler.editCtrl.IsHoldSessionActive or edit_handler.editCtrl.IsSelected
end

function M:_refresh_scene_cursor_hint(is_active)
  UIUtil.set_active(self._trans_shortcut_navi, is_active)
end

function M:_reset_scene_cursor()
  self:set_scene_cursor_active(false)
end

function M:_on_controller_ui_change()
  if self:is_scene_cursor_active() and not InputManagerIns:is_joystick() then
    self:set_scene_cursor_active(false)
    self._focus_sm:refresh()
  end
end

function M:_on_gamepad_focus_npc_order()
  if InputManagerIns:check_input_event_by_type(ActionType.Act.L2, ActionType.EType.ButtonPressing) then
    return false
  end
  return self._focus_sm:fire("focus_order")
end

function M:handle_back()
  if self:_try_handle_back_layers() then
    return
  end
  self:_exit_editor()
end

function M:_try_handle_back_layers()
  if self._setting_panel and self._setting_panel:try_handle_back() then
    return true
  end
  if self._entity_panel and self._entity_panel.game_obj.activeInHierarchy and self._entity_panel:try_handle_back() then
    return true
  end
  if not is_null(self._multi_furniture_panel) and self._multi_furniture_panel:try_handle_back() then
    return true
  end
  if self._single_entity_panel and self._single_entity_panel:try_handle_back() then
    return true
  end
  if self._focus_sm:fire("back") then
    return true
  end
  if self._cursor_active and self:_can_show_mode_list() then
    self:set_scene_cursor_active(false)
    return true
  end
  if self._road_panel and self._road_panel:try_handle_back() then
    return true
  end
  if self:try_handle_ceiling_back() then
    return true
  end
  if self:try_handle_preview_back() then
    return true
  end
  return false
end

function M:_exit_editor()
  if self._btn_close.gameObject.activeInHierarchy then
    self._btn_close.onClick:Invoke()
  end
end

function M:try_handle_ceiling_back()
  if not self._tog_edit_mode.isOn then
    return false
  end
  self._tog_edit_mode.isOn = false
  self:_on_tog_edit_mode_click(false)
  return true
end

function M:try_handle_preview_back()
  if not self._trans_preview or not self._trans_preview.gameObject.activeInHierarchy then
    return false
  end
  self:_on_btn_exit_preview_click()
  return true
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, self._on_btn_close_click))
  self:bind_callback(self._btn_more, pack(self, self._on_btn_more_click))
  self:bind_callback(self._btn_map, pack(self, self._on_btn_map_click))
  self:bind_callback(self._tog_edit_mode, pack(self, self._on_tog_edit_mode_click))
  self:bind_callback(self._btn_setting, pack(self, self._on_btn_setting_click))
  self:bind_callback(self._btn_photograph, pack(self, self._on_btn_photograph_click))
  self:bind_callback(self._btn_exit_preview, pack(self, self._on_btn_exit_preview_click))
  self:bind_callback(self._toggle_entity, pack(self, self._on_toggle_entity))
  self:bind_callback(self._toggle_road, pack(self, self._on_toggle_road))
  self:bind_callback(self._toggle_mountain, pack(self, self._on_toggle_mountain))
  self:bind_callback(self._toggle_river, pack(self, self._on_toggle_river))
  self:bind_callback(self._toggle_hide, pack(self, self._on_toggle_hide))
  self:bind_callback(self._btn_undo, pack(self, self._on_btn_undo_click))
  self:bind_callback(self._btn_redo, pack(self, self._on_btn_redo_click))
  self:bind_callback(self._btn_save, pack(self, self._on_btn_save_click))
  self.binder:BindViewCallback(self._trans_mobile_rotate, EventTriggerType.Drag, pack(self, self._on_mobile_rotate_drag))
  self.binder:BindViewCallback(self._trans_mobile_rotate, EventTriggerType.PointerDown, pack(self, self._on_mobile_rotate_pointer_down))
  self.binder:BindViewCallback(self._trans_mobile_rotate, EventTriggerType.PointerUp, pack(self, self._on_mobile_rotate_pointer_up))
end

function M:_on_btn_close_click()
  if self._edit_scene_type == world_editor_module.edit_scene_type.npc_house then
    self._npc_dream_house_panel:change_state(EUIState.Hide)
  end
  local auto_save_enabled = CsLocalSaveDataUtil.GetBool(LocalSaveID.WorldEditorAutoSave, false)
  if auto_save_enabled then
    if self:_check_save_emergency_switch(false) then
      self:_show_save_confirm_popup()
    else
      world_editor_module:exit_world_editor(true)
    end
    return
  end
  if RuntimeWorldEditor.Current.CanSaveNow then
    self:_show_save_confirm_popup()
  else
    world_editor_module:exit_world_editor(false)
  end
end

function M:_show_save_confirm_popup()
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(self._edit_scene_type == world_editor_module.edit_scene_type.outdoor and UIUtil.get_text_by_id("WorldEditor_Save_Tip") or UIUtil.get_text_by_id("Edit_Furniture_Info2"), UIUtil.get_text_by_id("WorldEditor_Save_Confirm"), UIUtil.get_text_by_id("WorldEditor_Save_Cancel"), nil)
  popup:set_callbacks(function()
    if self:_check_save_emergency_switch(true) then
      return
    end
    world_editor_module:exit_world_editor(true)
  end, function()
    world_editor_module:exit_world_editor(false)
  end, function()
  end)
  popup:set_style(ConfirmPopupStyle.NormalWithClose)
  popup:show()
end

function M:_on_btn_more_click()
  local menus_data = {
    show_position = self.trans:InverseTransformPoint(self._btn_more.transform.position),
    menus = {}
  }
  local is_entity_mode = self.edit_type == world_editor_module.edit_type.entity
  local is_multi = self:_is_multi_select_mode()
  table.insert(menus_data.menus, {
    valid = is_entity_mode or is_multi,
    desc = is_multi and UIUtil.get_text_by_id("WorldEditor_MenuExitMultiSelect") or UIUtil.get_text_by_id("WorldEditor_MenuMultiSelect"),
    call_back_action = pack(self, M._on_menu_multi_select_click)
  })
  table.insert(menus_data.menus, {
    valid = true,
    desc = UIUtil.get_text_by_id(self._is_miyouzhu_order_entry and "MiYouZhuApp_Guide" or "WorldEditor_MenuTutorial"),
    call_back_action = pack(self, M._on_btn_tutorial_click)
  })
  if self._edit_scene_type == world_editor_module.edit_scene_type.outdoor then
    table.insert(menus_data.menus, {
      valid = true,
      desc = UIUtil.get_text_by_id("WorldEditor_MenuMap"),
      call_back_action = pack(self, M._on_btn_map_click)
    })
  end
  table.insert(menus_data.menus, {
    valid = true,
    desc = UIUtil.get_text_by_id(self._is_miyouzhu_order_entry and "MiYouZhuApp_Preview" or "WorldEditor_MenuPreview"),
    call_back_action = pack(self, M._on_btn_preview_click)
  })
  if self._edit_scene_type == world_editor_module.edit_scene_type.player_house or self._edit_scene_type == world_editor_module.edit_scene_type.npc_house then
    table.insert(menus_data.menus, {
      valid = true,
      special = true,
      desc = UIUtil.get_text_by_id("WorldEditor_MenuRetrieveAll"),
      call_back_action = pack(self, M._on_btn_retrieve_all_click)
    })
  end
  table.insert(menus_data.menus, {
    valid = true,
    desc = UIUtil.get_text_by_id("WorldEditor_MenuRetrieveLost"),
    call_back_action = pack(self, M._on_menu_retrieve_lost_click)
  })
  if self._edit_scene_type == world_editor_module.edit_scene_type.outdoor then
    table.insert(menus_data.menus, {
      valid = true,
      desc = UIUtil.get_text_by_id("WorldEditor_MenuRepairTerrain"),
      call_back_action = pack(self, M._on_menu_repair_terrain_click)
    })
  end
  UIManagerInstance:open("UI/CommonUI/CommonMenuDarkDialog", menus_data)
end

function M:_on_menu_repair_terrain_click()
  self:_try_repair_with_save("WorldEditor_RepairTerrain_SaveConfirm", function()
    RuntimeWorldEditor.Current.tileGridEditHandler:ScanAndRepairAbnormalTerrain()
  end)
end

function M:_on_menu_retrieve_lost_click()
  self:_try_repair_with_save("WorldEditor_RetrieveLost_SaveConfirm", function()
    RuntimeWorldEditor.Current.eicEntityEditHandler:ScanAndRetrieveAbnormalEntities()
  end)
end

function M:_try_repair_with_save(confirm_text_id, repair_action)
  if not RuntimeWorldEditor.Current.HasUnsavedChanges then
    repair_action()
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id(confirm_text_id), UIUtil.get_text_by_id("Common_Confirm"), UIUtil.get_text_by_id("Common_Cancel"), nil)
  popup:set_callbacks(function()
    self:_save_then_repair(repair_action)
  end)
  popup:set_style(ConfirmPopupStyle.NormalWithClose)
  popup:show()
end

function M:_save_then_repair(repair_action)
  if self:_check_save_emergency_switch(true) then
    return
  end
  if not RuntimeWorldEditor.Current.CanSaveNow then
    return
  end
  RuntimeWorldEditor.Current:SaveAndUpload(function()
    repair_action()
  end)
  if self._edit_scene_type == world_editor_module.edit_scene_type.npc_house and CsMiTaiModuleUtil.curOrder then
    CsMiTaiModuleUtil.SaveMitaiDecorationOrder(CsMiTaiModuleUtil.curOrder.OrderCfgId)
  end
end

function M:_on_terrain_repair_finished(payload)
  M._show_repair_result_tip(payload, "WorldEditor_RepairTerrain_NoneTip", "WorldEditor_RepairTerrain_DoneTip")
end

function M:_on_entity_repair_finished(payload)
  M._show_repair_result_tip(payload, "WorldEditor_RetrieveLost_NoneTip", "WorldEditor_RetrieveLost_DoneTip")
end

function M._show_repair_result_tip(payload, none_text_id, done_text_id)
  if payload == nil then
    return
  end
  local RepairOutcome = CS.miHoYo.HYG.WorldEdit.Runtime.RepairOutcome
  local text_id
  if payload.Outcome == RepairOutcome.NothingToRepair then
    text_id = none_text_id
  elseif payload.Outcome == RepairOutcome.Repaired then
    text_id = done_text_id
  end
  if text_id ~= nil then
    UIUtil.show_tips_by_text_id(text_id)
  end
end

function M:_on_btn_tutorial_click()
  if self._edit_scene_type == world_editor_module.edit_scene_type.outdoor then
    tutorial_module:open_tutorial_handbook_page_with_tutorial_id(7, 11, 1)
  elseif self._edit_scene_type == world_editor_module.edit_scene_type.npc_house then
    tutorial_module:open_tutorial_handbook_page_with_tutorial_id(4, 9, 1)
  else
    tutorial_module:open_tutorial_handbook_page_with_tutorial_id(7, 2, 1)
  end
end

function M:_on_btn_map_click()
  CsMap3DManagerUtil.OpenMapUI(0, world_editor_module.map_mode.world_editor)
end

function M:_on_btn_preview_click()
  self:_on_toggle_hide(false)
  self:_set_preview_active(true)
  self:set_load_value_active(false)
  self._need_enable_grid_edit = RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.enabled
  self._need_enable_entity_edit = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl.enabled
  if self._need_enable_grid_edit then
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:Disable()
    self._terrain_panel:clear_world_editor_settings()
  end
  if self._need_enable_entity_edit then
    RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:Disable()
  end
end

function M:_on_btn_photograph_click()
  if self._taking_photo then
    return
  end
  if CsAlbumManagerUtil.localPhotoCount >= CsAlbumManagerUtil.MaxPhotoCount then
    UIUtil.show_tips_by_text_id("UI_Camera_Photo_Count_Limit_Tip")
    return
  end
  self._taking_photo = true
  InputManagerIns:lock_input_while(0.3)
  CsCameraManagerUtil.CreatePictureCenter(0, 0, function(guid)
    local sprite = CsCameraManagerUtil.GetPhoto(guid)
    if not_null(sprite) then
      UIManagerInstance:open("UI/Photography/PhotoPreviewDialog", {
        mode = photo_module.PreviewMode.WorldEditorCameraPhoto,
        sprite = sprite,
        guid = guid
      })
    end
    self._taking_photo = false
  end)
end

function M:_on_btn_exit_preview_click()
  self:_on_toggle_hide(true)
  self:_set_preview_active(false)
  self:set_load_value_active(true)
  if self._need_enable_grid_edit then
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:Enable()
    self._terrain_panel:refresh_world_editor_settings()
  end
  if self._need_enable_entity_edit then
    RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:Enable()
  end
end

function M:_set_preview_active(is_active)
  UIUtil.set_active(self._trans_preview, is_active)
  self:_refresh_main_track_panel()
end

function M:_reset_preview_state()
  local in_preview = not is_null(self._trans_preview) and self._trans_preview.gameObject.activeSelf
  self._need_enable_grid_edit = nil
  self._need_enable_entity_edit = nil
  if not in_preview then
    return
  end
  self:_set_preview_active(false)
  self:_on_toggle_hide(true)
end

function M:set_load_value_active(is_active)
  if self._edit_scene_type ~= world_editor_module.edit_scene_type.outdoor then
    return
  end
  self._load_value_info_panel:change_state(is_active and EUIState.Show or EUIState.Hide)
  self._load_value_hint_panel:change_state(is_active and EUIState.Show or EUIState.Hide)
end

function M:_on_btn_setting_click()
  self:refresh_setting_active(true)
end

function M:refresh_setting_active(is_active)
  self._setting_panel:set_active(is_active)
  self:_on_toggle_hide(not is_active)
  self:set_load_value_active(not is_active)
  UIUtil.set_active(self._trans_mobile_move, not is_active and InputManagerIns:is_touch())
end

function M:_on_toggle_entity(is_on)
  if is_on then
    self.edit_type = world_editor_module.edit_type.entity
    self._animator_entity:SetTrigger("in")
    self._entity_panel:set_active(true)
    self._entity_panel:refresh_on_enter()
    RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:Enable()
    self:set_mobile_rotate_active(false)
    EventCenter.Broadcast(EventID.WorldEdit.Common.OnEICEntityEditCtrlEnableChanged, true)
    self._dt_anim_bg_low:RecreateTweenAndPlay()
    self:set_load_value_active(true)
    self:_reset_scene_cursor()
  else
    self._animator_entity:SetTrigger("out")
    self._entity_panel:set_active(false)
    self._entity_panel:on_leave_entity_mode()
    RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:Disable()
    EventCenter.Broadcast(EventID.WorldEdit.Common.OnEICEntityEditCtrlEnableChanged, false)
    self:set_load_value_active(false)
  end
  self._focus_sm:refresh()
end

function M:_apply_terrain_mode_default_camera()
  if is_null(RuntimeWorldEditor.Current) then
    return
  end
  RuntimeWorldEditor.Current:ApplyTerrainModeDefaultCamera()
end

function M:_on_toggle_road(is_on)
  if is_on then
    self.edit_type = world_editor_module.edit_type.road
    self._animator_road:SetTrigger("in")
    self._road_panel:set_active(true)
    self._terrain_panel:set_active(true)
    self._terrain_panel:refresh_world_editor_settings()
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:Enable()
    self:set_mobile_rotate_active(true)
    EventCenter.Broadcast(EventID.WorldEdit.Common.OnTileGridEditCtrlEnableChanged, true)
    self._dt_anim_bg_high:RecreateTweenAndPlay()
    self:_apply_terrain_mode_default_camera()
    self:_reset_scene_cursor()
  else
    self._animator_road:SetTrigger("out")
    self._road_panel:set_active(false)
    self._terrain_panel:set_active(false)
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:Disable()
    EventCenter.Broadcast(EventID.WorldEdit.Common.OnTileGridEditCtrlEnableChanged, false)
  end
  self._focus_sm:refresh()
end

function M:_on_toggle_mountain(is_on)
  if is_on then
    self.edit_type = world_editor_module.edit_type.mountain
    self._animator_mountain:SetTrigger("in")
    self._terrain_panel:set_active(true)
    self._terrain_panel:refresh_world_editor_settings()
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:Enable()
    self:set_mobile_rotate_active(true)
    EventCenter.Broadcast(EventID.WorldEdit.Common.OnTileGridEditCtrlEnableChanged, true)
    self._dt_anim_bg_low:RecreateTweenAndPlay()
    self:_apply_terrain_mode_default_camera()
    self:_reset_scene_cursor()
  else
    self._animator_mountain:SetTrigger("out")
    self._terrain_panel:set_active(false)
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:Disable()
    EventCenter.Broadcast(EventID.WorldEdit.Common.OnTileGridEditCtrlEnableChanged, false)
  end
  self._focus_sm:refresh()
end

function M:_on_toggle_river(is_on)
  if is_on then
    self.edit_type = world_editor_module.edit_type.river
    self._animator_river:SetTrigger("in")
    self._terrain_panel:set_active(true)
    self._terrain_panel:refresh_world_editor_settings()
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:Enable()
    self:set_mobile_rotate_active(true)
    EventCenter.Broadcast(EventID.WorldEdit.Common.OnTileGridEditCtrlEnableChanged, true)
    self._dt_anim_bg_low:RecreateTweenAndPlay()
    self:_apply_terrain_mode_default_camera()
    self:_reset_scene_cursor()
  else
    self._animator_river:SetTrigger("out")
    self._terrain_panel:set_active(false)
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:Disable()
    EventCenter.Broadcast(EventID.WorldEdit.Common.OnTileGridEditCtrlEnableChanged, false)
  end
  self._focus_sm:refresh()
end

function M:_refresh_showlist_tip(is_active)
  if not InputManagerIns:is_joystick() then
    self._state_group_show_list:SetState(STATE_SHOWLIST_OFF)
    return
  end
  local state = STATE_SHOWLIST_OFF
  if is_active then
    if self.edit_type == world_editor_module.edit_type.entity then
      state = STATE_SHOWLIST_NORMAL
    end
    if self.edit_type == world_editor_module.edit_type.road then
      state = STATE_SHOWLIST_ROAD
    end
  end
  self._state_group_show_list:SetState(state)
end

function M:is_other_edit_ui_force_hidden()
  if self._single_entity_panel and self._single_entity_panel:is_entity_selected() and not self._is_single_closing then
    return true
  end
  if self:_is_multi_select_mode() then
    return true
  end
  if self._trans_preview and self._trans_preview.gameObject.activeSelf then
    return true
  end
  if self._setting_panel and self._setting_panel.is_active then
    return true
  end
  if self:is_scene_cursor_active() then
    return true
  end
  return false
end

function M:_on_toggle_hide(is_on)
  local is_on_outdoor = is_on and self._edit_scene_type == world_editor_module.edit_scene_type.outdoor
  UIUtil.set_active(self._trans_top, is_on)
  UIUtil.set_active(self._trans_left, is_on_outdoor)
  UIUtil.set_active(self._trans_func_btns, is_on)
  UIUtil.set_active(self._trans_bottom, is_on)
  self._change_height_panel:set_active(is_on_outdoor and true or false)
  if is_on and self.edit_type == world_editor_module.edit_type.entity and self._entity_panel and self._entity_panel:is_show_extend() then
    self._entity_panel:init_anim_trigger()
    self._entity_panel._anim_pose_dirty = true
  end
  if not is_on and not self._is_closing then
    local in_overview = not is_null(RuntimeWorldEditor.Current) and RuntimeWorldEditor.Current.IsInOverview
    if not in_overview and not is_null(self._room_view_panel) then
      self._multi_room_ui_shown = false
      self._room_view_panel:change_state(EUIState.Hide)
    end
  end
  self._focus_sm:refresh()
end

function M:_on_btn_undo_click()
  self:reset_auto_save_timer()
  Undo.PerformUndo()
end

function M:_on_btn_redo_click()
  self:reset_auto_save_timer()
  Undo.PerformRedo()
end

function M:_check_island_build_emergency_switch(show_tip)
  if self._edit_scene_type ~= world_editor_module.edit_scene_type.outdoor then
    return false
  end
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseIslandBuild) then
    if show_tip ~= false then
      CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    end
    return true
  end
  return false
end

function M:_check_house_decor_emergency_switch(show_tip)
  local switch_type
  if self._edit_scene_type == world_editor_module.edit_scene_type.player_house then
    switch_type = EmergencySwitchType.EmergencySwitchCloseHouseDecor
  elseif self._edit_scene_type == world_editor_module.edit_scene_type.npc_house then
    switch_type = EmergencySwitchType.EmergencySwitchCloseMitaiHouse
  else
    return false
  end
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(switch_type) then
    if show_tip ~= false then
      CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    end
    return true
  end
  return false
end

function M:_check_save_emergency_switch(show_tip)
  if self:_check_island_build_emergency_switch(show_tip) then
    return true
  end
  if self:_check_house_decor_emergency_switch(show_tip) then
    return true
  end
  return false
end

function M:_on_btn_save_click(show_tip)
  if self:_check_save_emergency_switch(show_tip) then
    return
  end
  if RuntimeWorldEditor.Current.CanSaveNow then
    RuntimeWorldEditor.Current:SaveAndUpload()
    if self._edit_scene_type == world_editor_module.edit_scene_type.npc_house and CsMiTaiModuleUtil.curOrder then
      CsMiTaiModuleUtil.SaveMitaiDecorationOrder(CsMiTaiModuleUtil.curOrder.OrderCfgId)
    end
  end
end

function M:_on_mobile_rotate_drag(evt)
  local delta = evt.delta * CsAssetConfigManagerUtil.ugcCameraConfig.mobileCameraRotateSensitivity
  CsGameplayUtilitiesCameraUtil.TryRotateCamera(delta.x, delta.y, ActionType.CamValFrom.Default)
end

function M:_on_mobile_rotate_pointer_down(evt)
  UIUtil.set_active(self._trans_mobile_rotate_icon, true)
end

function M:_on_mobile_rotate_pointer_up(evt)
  UIUtil.set_active(self._trans_mobile_rotate_icon, false)
end

function M:get_select_road_id()
  return self._road_panel:get_select_road_id()
end

function M:get_select_decal_id()
  return self._road_panel:get_select_decal_id()
end

function M:get_select_decal_direction()
  return self._road_panel:get_select_decal_direction()
end

function M:get_cur_brush_mode()
  return self._road_panel:get_cur_brush_mode()
end

function M:set_printing_tips_active(active)
  self._printing_tips_active = active
end

function M:select_single_entity(entity)
  local need_anim = not self._single_entity_panel:is_entity_selected() or self._is_single_closing
  self:_on_toggle_hide(false)
  UIUtil.set_active(self._trans_mobile_move, false)
  if need_anim then
    self:stop_playing_anim()
    self:play_anim("anim_worldEditorpage_singlefurniture_in")
  end
  self._single_entity_panel:set_extra_data({
    source = world_editor_module.edit_entity_source.scene,
    entityData = entity
  })
  self._single_entity_panel:refresh_view()
  if self._edit_scene_type == world_editor_module.edit_scene_type.npc_house then
    self:set_npc_house_panel_active(false)
  end
end

function M:deselect_single_entity()
  local need_anim = self._single_entity_panel:is_entity_selected()
  
  local function callback()
    self._is_single_closing = false
    self._single_entity_panel:set_extra_data(nil)
    self._single_entity_panel:refresh_view()
  end
  
  if need_anim then
    self._is_single_closing = true
    self:stop_playing_anim()
    if self._entity_panel._tog_expand.isOn then
      self:play_anim("anim_worldEditorpage_singlefurniture_out2", callback)
    else
      self:play_anim("anim_worldEditorpage_singlefurniture_out", callback)
    end
  else
    callback()
  end
  self:_on_toggle_hide(true)
  UIUtil.set_active(self._trans_mobile_move, InputManagerIns:is_touch())
  if not self._entity_panel:is_show_extend() and self._edit_scene_type == world_editor_module.edit_scene_type.npc_house then
    self:set_npc_house_panel_active(true)
  end
end

function M:on_perform_hold(edit_entity)
  self._pending_hold_ui = {
    source = edit_entity.source,
    entityData = edit_entity.entityData,
    itemData = edit_entity.itemData
  }
end

function M:_flush_pending_hold_ui()
  local pending = self._pending_hold_ui
  if pending == nil then
    return
  end
  self._pending_hold_ui = nil
  local rt = RuntimeWorldEditor.Current
  if is_null(rt) then
    return
  end
  local edit_handler = rt.eicEntityEditHandler
  if is_null(edit_handler) or edit_handler.editCtrl == nil or not edit_handler.editCtrl.IsHolding then
    return
  end
  local need_anim = not self._single_entity_panel:is_entity_selected() or self._is_single_closing
  self:_on_toggle_hide(false)
  UIUtil.set_active(self._trans_mobile_move, false)
  if need_anim then
    self:stop_playing_anim()
    self:play_anim("anim_worldEditorpage_singlefurniture_in")
  end
  self._single_entity_panel:set_extra_data(pending)
  self._single_entity_panel:refresh_view()
  if self._edit_scene_type == world_editor_module.edit_scene_type.npc_house then
    self:set_npc_house_panel_active(false)
  end
end

function M:on_save_rsp(is_success)
  local auto_save_enabled = CsLocalSaveDataUtil.GetBool(LocalSaveID.WorldEditorAutoSave, false)
  if not auto_save_enabled then
    if is_success and self._is_miyouzhu_order_entry then
      return
    end
    local text_id = is_success and "WorldEditor_Save_Success" or "WorldEditor_Save_Fail"
    UIUtil.show_tips_by_text_id(text_id)
  elseif self._auto_save_timer > 1 then
    self._animator_auto_save:SetTrigger("out")
  end
end

function M:_on_show_place_preview(cell_rect)
  if self._edit_scene_type ~= world_editor_module.edit_scene_type.outdoor then
    return
  end
  self._load_value_hint_panel:set_extra_data(cell_rect)
  self._load_value_hint_panel:refresh_view()
end

function M:_on_hide_place_preview()
  if self._edit_scene_type ~= world_editor_module.edit_scene_type.outdoor then
    return
  end
  self._load_value_hint_panel:set_extra_data(nil)
  self._load_value_hint_panel:refresh_view()
end

function M:on_animation_event_trigger(event_name)
  if event_name == "worldeditor_tab_unlock_finish" then
    self:_check_open_state()
  end
end

function M:_refresh_scene_type()
  if level_module:cur_level_is_player_house() then
    self._edit_scene_type = world_editor_module.edit_scene_type.player_house
  elseif level_module:cur_level_is_npc_house() then
    self._edit_scene_type = world_editor_module.edit_scene_type.npc_house
  elseif level_module:cur_level_is_main() then
    self._edit_scene_type = world_editor_module.edit_scene_type.outdoor
  end
  UIUtil.set_active(self._trans_left, self._edit_scene_type == world_editor_module.edit_scene_type.outdoor)
  UIUtil.set_active(self._tog_edit_mode, self._edit_scene_type == world_editor_module.edit_scene_type.player_house or self._edit_scene_type == world_editor_module.edit_scene_type.npc_house)
  self._change_height_panel:set_active(self._edit_scene_type == world_editor_module.edit_scene_type.outdoor)
  self._load_value_info_panel:change_state(self._edit_scene_type == world_editor_module.edit_scene_type.outdoor and EUIState.Show or EUIState.Hide)
  self._load_value_hint_panel:change_state(self._edit_scene_type == world_editor_module.edit_scene_type.outdoor and EUIState.Show or EUIState.Hide)
end

function M:_check_open_state()
  self._state_group_entity:SetState(1)
  if OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateSceneOverlay) then
    if not red_point_module:is_recorded(red_point_module.red_point_type.world_editor_overlay_new) then
      self._state_group_road:SetState(0)
      red_point_module:record(red_point_module.red_point_type.world_editor_overlay_new)
      self._animator_road:SetTrigger("unlock")
    else
      self._state_group_road:SetState(1)
    end
  else
    self._state_group_road:SetState(0)
  end
  if OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateSceneRiverAndHillUgc) then
    if not red_point_module:is_recorded(red_point_module.red_point_type.world_editor_terrain_new) then
      self._state_group_mountain:SetState(0)
      self._state_group_river:SetState(0)
      red_point_module:record(red_point_module.red_point_type.world_editor_terrain_new)
      self._animator_mountain:SetTrigger("unlock")
      self._animator_river:SetTrigger("unlock")
    else
      self._state_group_mountain:SetState(1)
      self._state_group_river:SetState(1)
    end
  else
    self._state_group_mountain:SetState(0)
    self._state_group_river:SetState(0)
  end
  self:_refresh_available_l1_tabs()
end

function M:_refresh_available_l1_tabs()
  local list = self._available_l1_tabs
  if not list then
    list = {}
    self._available_l1_tabs = list
  end
  for i = #list, 1, -1 do
    list[i] = nil
  end
  for _, tab in ipairs(L1_TAB_ORDER) do
    if tab.open_state == nil or OpenStateUtil.GetStateIsOpen(OpenStateType[tab.open_state]) then
      list[#list + 1] = tab
    end
  end
end

function M:_find_cur_l1_tab_index()
  local list = self._available_l1_tabs
  if not list then
    return nil
  end
  for i, tab in ipairs(list) do
    if self.edit_type == world_editor_module.edit_type[tab.key] then
      return i
    end
  end
  return nil
end

local function next_index_in_ring(count, cur)
  if count <= 0 then
    return nil
  end
  if cur == nil or cur < 1 or count <= cur then
    return 1
  end
  return cur + 1
end

function M:_on_gamepad_switch_l1_tab()
  if not self._available_l1_tabs then
    self:_refresh_available_l1_tabs()
  end
  local list = self._available_l1_tabs
  local target_index = next_index_in_ring(#list, self:_find_cur_l1_tab_index())
  if target_index == nil then
    return false
  end
  local toggle = self[list[target_index].toggle]
  if is_null(toggle) or not toggle.gameObject.activeInHierarchy then
    return false
  end
  if toggle.isOn then
    return false
  end
  toggle.isOn = true
  return true
end

function M:refresh_auto_save_ui()
  local auto_save_enabled = CsLocalSaveDataUtil.GetBool(LocalSaveID.WorldEditorAutoSave, false)
  UIUtil.set_active(self._btn_save, not auto_save_enabled)
  UIUtil.set_active(self._trans_auto_save_tip, false)
end

local CROSS_DAY_TIP_LEAD_SECONDS = 600

function M:_cross_day_text_id(outdoor_id, indoor_id)
  return self._edit_scene_type == world_editor_module.edit_scene_type.outdoor and outdoor_id or indoor_id
end

function M:_refresh_cross_day_tip(deltaTime)
  local remaining_seconds = CsUIUtil.SecondsToNextCrossDay()
  if remaining_seconds <= CROSS_DAY_TIP_LEAD_SECONDS then
    UIUtil.set_active(self._trans_day_change_tip, true)
    local minutes = math.floor(remaining_seconds / 60)
    local seconds = remaining_seconds % 60
    UIUtil.set_text_by_id(self._txt_count_down, self:_cross_day_text_id("WorldEditor_Daily_Tip", "WorldEditor_Indoor_Daily_Tip"), string.format("%02d", minutes), string.format("%02d", seconds))
  else
    UIUtil.set_active(self._trans_day_change_tip, false)
  end
end

local AUTO_SAVE_POST_EDIT_DELAY = 3

function M:_refresh_auto_save(deltaTime)
  local value = CsLocalSaveDataUtil.GetBool(LocalSaveID.WorldEditorAutoSave, false)
  if not value then
    return
  end
  local auto_save_interval = world_editor_module.auto_save_interval
  self._auto_save_timer = (self._auto_save_timer or 0) + deltaTime
  if auto_save_interval < self._auto_save_timer then
    self._auto_save_timer = auto_save_interval
  end
  if auto_save_interval <= self._auto_save_timer then
    if RuntimeWorldEditor.Current.IsContinuousEditInProgress then
      self._auto_save_deferred_after_edit = true
      return
    end
    if not RuntimeWorldEditor.Current.HasUnsavedChanges then
      self:reset_auto_save_timer()
      return
    end
    if not RuntimeWorldEditor.Current.CanSaveNow then
      self._auto_save_timer = auto_save_interval - AUTO_SAVE_POST_EDIT_DELAY
      return
    end
    if self._auto_save_deferred_after_edit then
      self._auto_save_deferred_after_edit = false
      self._auto_save_timer = auto_save_interval - AUTO_SAVE_POST_EDIT_DELAY
      return
    end
    self:_on_btn_save_click(false)
    UIUtil.set_active(self._trans_auto_save_tip, false)
    UIUtil.set_active(self._trans_auto_save_tip, true)
    self:reset_auto_save_timer()
  end
  if self._auto_save_timer > 1 and self._auto_save_timer - deltaTime <= 1 and not RuntimeWorldEditor.Current.IsServerRequestInFlight then
    self._animator_auto_save:SetTrigger("out")
  end
end

function M:_closeFogCameraDensityMask()
  if EnvironmentSystemManager.GlobalEnviroSkyNew == nil or EnvironmentSystemManager.GlobalEnviroSkyNew.profile == nil then
    return
  end
  local components = list_to_table(EnvironmentSystemManager.GlobalEnviroSkyNew.profile:GetComponents())
  for _, c in pairs(components) do
    if c:GetType() == typeof(CS.miHoYo.HYG.VolumetricFogComponent) then
      local volumetricFogComponent = c
      self._origin_use_camera_density_mask = volumetricFogComponent.useCameraDensityMask.value
      volumetricFogComponent.useCameraDensityMask:Override(false)
      return
    end
  end
end

function M:_revertFogCameraDensityMask()
  if EnvironmentSystemManager.GlobalEnviroSkyNew == nil or EnvironmentSystemManager.GlobalEnviroSkyNew.profile == nil then
    return
  end
  local components = list_to_table(EnvironmentSystemManager.GlobalEnviroSkyNew.profile:GetComponents())
  for _, c in pairs(components) do
    if c:GetType() == typeof(CS.miHoYo.HYG.VolumetricFogComponent) then
      local volumetricFogComponent = c
      self._origin_use_camera_density_mask = volumetricFogComponent.useCameraDensityMask.value
      volumetricFogComponent.useCameraDensityMask:Override(self._origin_use_camera_density_mask)
      return
    end
  end
end

function M:get_edit_scene_type()
  return self._edit_scene_type or world_editor_module.edit_scene_type.none
end

function M:set_ceiling_edit_mode(is_on)
  self._tog_edit_mode.isOn = is_on
end

function M:set_mobile_rotate_active(is_active)
  if not InputManagerIns:is_touch() then
    return
  end
  UIUtil.set_active(self._trans_mobile_rotate, is_active)
  if is_active then
    RuntimeWorldEditor.Current.cameraEditHandler:SetMobileCameraMode(1)
  else
    RuntimeWorldEditor.Current.cameraEditHandler:SetMobileCameraMode(2)
  end
end

function M:apply_filter(id_list, tag_list, text)
  self._entity_panel:apply_filter(id_list, tag_list, text)
end

function M:reset_auto_save_timer()
  self._auto_save_timer = 0
  self._auto_save_deferred_after_edit = nil
end

function M:_is_multi_select_mode()
  if is_null(RuntimeWorldEditor.Current) then
    return false
  end
  local edit_handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  if is_null(edit_handler) or edit_handler.editCtrl == nil then
    return false
  end
  return edit_handler.editCtrl.IsInMultiSelectMode
end

function M:_on_menu_multi_select_click()
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  if self:_is_multi_select_mode() then
    editCtrl:SetSelectMode(0)
  else
    editCtrl:SetSelectMode(1)
  end
end

function M:_on_enter_multi_select_mode()
  self._single_entity_panel:set_extra_data(nil)
  self._single_entity_panel:refresh_view()
  self:_on_toggle_hide(false)
  if self._edit_scene_type == world_editor_module.edit_scene_type.npc_house then
    self:set_npc_house_panel_active(false)
  end
  if not is_null(self._multi_furniture_panel) then
    self._multi_furniture_panel:set_extra_data({count = 0})
    self._multi_furniture_panel:change_state(EUIState.Show)
    self._multi_furniture_panel:refresh_view()
  end
end

function M:_on_exit_multi_select_mode()
  if not is_null(self._multi_furniture_panel) then
    self._multi_furniture_panel:set_extra_data(nil)
    self._multi_furniture_panel:change_state(EUIState.Hide)
  end
  self._single_entity_panel:set_extra_data(nil)
  self._single_entity_panel:refresh_view()
  self:_on_toggle_hide(true)
  if self._edit_scene_type == world_editor_module.edit_scene_type.npc_house and not self._entity_panel:is_show_extend() then
    self:set_npc_house_panel_active(true)
  end
end

function M:_on_multi_select_changed(count)
  if not is_null(self._multi_furniture_panel) then
    self._multi_furniture_panel:set_extra_data({count = count})
    self._multi_furniture_panel:refresh_view()
  end
end

function M:_on_multi_perform_hold()
end

return M
