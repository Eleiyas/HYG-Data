player_controller_module = player_controller_module or {}
require("Input/PlayerCtrl/PlayerControllerModuleInteraction")
require("Input/PlayerCtrl/ClickAndLongPressFlow")
player_controller_module.press_time = 0.3
player_controller_module.click_and_long_press_behavior = {
  press_down = 1,
  short_press = 2,
  long_press = 3
}

function player_controller_module:init()
  self:add_event()
  self._pick_data = {}
  self._interact_data = {}
  self._primary_key_data = {}
  self._selected_interaction_data = nil
  self._selected_interaction_item = nil
  self._long_pick_data = {}
  self._exit_holding_hand_data = {}
  self._special_tool_data = {}
  self._long_press_prop_data = {}
  self._cook_accelerate_data = {}
  self._all_shortcut_data = {}
  self._star_friend_data = {}
  self._star_friend_data_count = 0
  self._secret_santa_data = nil
  self._lantern_data = {}
  self._lantern_data_count = 0
  self._last_ui_ctrl_mode = PlayerCtrlUIMode.Common
  self._cur_ui_ctrl_mode = PlayerCtrlUIMode.Common
  self._cur_ui_ctrl_mode_items = nil
  self._is_use_prop_in_cd = false
  self._gallery_data = {}
  self._gameplay_interact_data = {}
end

function player_controller_module:add_event()
  self:remove_event()
  self._events = {}
  self._events[EventID.LuaSetPlayer] = pack(self, self._set_player)
  self._events[EventID.ControllerUIChange] = pack(self, self._on_controller_change)
  self._events[EventID.LuaAddOptionList] = pack(self, self._handle_lua_add_interact_list)
  self._events[EventID.LuaRemoveOptionList] = pack(self, self._handle_lua_remove_interact_list)
  self._events[EventID.LuaAddPrimaryKeyOption] = pack(self, self._handle_lua_add_primary_key_option)
  self._events[EventID.LuaRemovePrimaryKeyOption] = pack(self, self._handle_lua_remove_primary_key_option)
  self._events[EventID.ChangeUIControlMode] = pack(self, self._on_ui_ctrl_mode_change)
  self._events[EventID.onCloseFastRunUI] = pack(self, self._close_run_toggle)
  self._events[EventID.OnSouvenirSlotRefreshed] = pack(self, self._on_souvenir_slot_refreshed)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function player_controller_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function player_controller_module:_close_run_toggle()
  if player_controller then
    player_controller:close_run_toggle()
  end
end

function player_controller_module:_on_ui_ctrl_mode_change(mode)
  if mode then
    self._last_ui_ctrl_mode = self._cur_ui_ctrl_mode
    self._cur_ui_ctrl_mode = type(mode) == "number" and mode or mode
    self:_init_ui_ctrl_mode_item()
    self:_reconcile_gameplay_interact_slots()
    player_controller:refresh_ui_ctrl_mode()
    player_controller:refresh_ui()
  end
end

function player_controller_module:_init_ui_ctrl_mode_item()
  self._cur_ui_ctrl_mode_items = {}
  local items = PlayerControlConfig.GetUICtrlModeConfig(self._cur_ui_ctrl_mode, self:get_cur_ctrl_mode())
  if items then
    local item_tb = list_to_table(items)
    for _, item in ipairs(item_tb) do
      self._cur_ui_ctrl_mode_items[item] = 1
    end
  end
end

function player_controller_module:_create_base_interaction_item(add_data)
  return {
    click_value = add_data.numArg,
    numArg = add_data.numArg,
    arg_type = add_data.argType,
    is_show_option = true,
    is_background = add_data.isBackground,
    entity_guid = add_data.targetGuid,
    is_locked = add_data.isLock,
    action_type = add_data.interactShowType,
    gameplay_interact_cfg_id = add_data.gameplayInteractCfgId,
    tag = add_data.tag,
    press_time = (add_data.pickOpt == PickOpt.LongPress or add_data.pickOpt == PickOpt.ClickAndLongPress) and player_controller_module.press_time or 0,
    sort_index = add_data.sortIndex
  }
end

function player_controller_module:_add_named_interaction_fields(add_item, add_data)
  add_item.name = add_data.stringArg
  return add_item
end

function player_controller_module:_add_guid_interaction_fields(add_item, add_data)
  add_item.guid = add_data.targetGuid
  return add_item
end

function player_controller_module:_add_pick_interaction_fields(add_item, add_data)
  add_item.is_long_pick = add_data.pickOpt == PickOpt.LongPress
  add_item.is_pick = add_data.interactShowType == InteractShowType.Pick
  add_item.lock_tip_type = add_data.lockTipType
  add_item.is_click_and_long_press = add_data.pickOpt == PickOpt.ClickAndLongPress
  return add_item
end

function player_controller_module:_replace_interaction_list_item(data_list, add_item)
  self:_remove_interaction_list_item(data_list, add_item.numArg)
  table.insert(data_list, add_item)
end

function player_controller_module:_remove_interaction_list_item(data_list, num_arg)
  local is_removed = false
  for i = #data_list, 1, -1 do
    if data_list[i].numArg == num_arg then
      table.remove(data_list, i)
      is_removed = true
    end
  end
  return is_removed
end

function player_controller_module:_set_counted_interaction_item(data_map, data_count, add_item)
  if data_map[add_item.numArg] == nil then
    data_count = data_count + 1
  end
  data_map[add_item.numArg] = add_item
  return data_count
end

function player_controller_module:_remove_counted_interaction_item(data_map, data_count, num_arg)
  if data_map[num_arg] == nil then
    return data_count, false
  end
  data_map[num_arg] = nil
  return data_count - 1, true
end

function player_controller_module:_handle_lua_add_long_press_prop_data(add_data)
  if is_null(add_data) or add_data.interactShowType == nil then
    return
  end
  local add_item = self:_create_base_interaction_item(add_data)
  self:_add_named_interaction_fields(add_item, add_data)
  self:_add_pick_interaction_fields(add_item, add_data)
  self:_replace_interaction_list_item(self._long_press_prop_data, add_item)
  player_controller:refresh_ui()
end

function player_controller_module:_handle_lua_add_special_tool_data(add_data)
  if is_null(add_data) or add_data.interactShowType == nil then
    return
  end
  self:_replace_interaction_list_item(self._special_tool_data, add_data)
  player_controller:refresh_ui()
end

function player_controller_module:_handle_lua_add_star_friend_data(add_data)
  if is_null(add_data) or add_data.interactShowType == nil then
    return
  end
  local add_item = self:_create_base_interaction_item(add_data)
  self:_add_guid_interaction_fields(add_item, add_data)
  self._star_friend_data_count = self:_set_counted_interaction_item(self._star_friend_data, self._star_friend_data_count, add_item)
end

function player_controller_module:_handle_lua_add_secret_santa_data(add_data)
  if is_null(add_data) or add_data.interactShowType == nil then
    return
  end
  local add_item = self:_create_base_interaction_item(add_data)
  self:_add_guid_interaction_fields(add_item, add_data)
  self._secret_santa_data = add_item
end

function player_controller_module:_handle_lua_remove_secret_santa_data(add_data)
  self._secret_santa_data = nil
end

function player_controller_module:_handle_lua_add_lantern_data(add_data)
  if is_null(add_data) or add_data.interactShowType == nil then
    return
  end
  local add_item = self:_create_base_interaction_item(add_data)
  self:_add_named_interaction_fields(add_item, add_data)
  self:_add_guid_interaction_fields(add_item, add_data)
  self._lantern_data_count = self:_set_counted_interaction_item(self._lantern_data, self._lantern_data_count, add_item)
end

function player_controller_module:_handle_lua_add_gallery_interaction_data(token_id_list)
  self._gallery_data = {token_id_list = token_id_list}
end

function player_controller_module:_handle_lua_remove_gallery_interaction_data()
  self._gallery_data = {token_id_list = nil}
end

function player_controller_module:_handle_lua_add_exit_holding_hand_data(add_data)
  if is_null(add_data) or add_data.interactShowType == nil then
    return
  end
  self:_replace_interaction_list_item(self._exit_holding_hand_data, add_data)
  player_controller:refresh_ui()
end

function player_controller_module:need_exit_holding_hand()
  return #self._exit_holding_hand_data > 0
end

function player_controller_module:exit_holding_hand()
  if self:need_exit_holding_hand() then
    local data = self._exit_holding_hand_data[1]
    CsUIUtil.OnOptionItemClick(data.argType, data.numArg)
  end
end

function player_controller_module:_set_player(data)
  if data then
    self.player = InputManagerIns:get_player_input_component()
  else
    Logger.Log("Lua设置Player false")
    self.player = nil
  end
end

function player_controller_module:_on_controller_change(layout_version)
  if is_null(layout_version) == false and not is_null(CsInputManagerUtil) then
    if layout_version == LayoutVersion.Mobile then
      player_controller_module._cur_ctrl_mode = ActionType.ControlModeType.TouchScreen
    elseif layout_version == LayoutVersion.PC then
      player_controller_module._cur_ctrl_mode = ActionType.ControlModeType.KeyboardWithMouse
    elseif layout_version == LayoutVersion.PS then
      player_controller_module._cur_ctrl_mode = ActionType.ControlModeType.Joypad
    else
      return
    end
    if CsGameManagerUtil.changeControllerWithoutLayout then
      player_controller:reload_ui()
    else
      player_controller:destroy()
    end
    self._all_shortcut_data = {}
    UIManagerInstance:change_layout_version(layout_version, true)
  end
end

function player_controller_module:get_cur_ctrl_mode()
  if self._cur_ctrl_mode == nil and not is_null(CsInputManagerUtil) then
    player_controller_module._cur_ctrl_mode = CsInputManagerUtil.GetControlModeType()
  end
  return self._cur_ctrl_mode
end

function player_controller_module:get_long_press_prop_data()
  if #self._long_press_prop_data <= 0 then
    return nil
  end
  return self._long_press_prop_data[1]
end

function player_controller_module:is_long_press_lock()
  if #self._long_press_prop_data <= 0 then
    return false
  end
  return self._long_press_prop_data[1].is_locked
end

function player_controller_module:press_long_press_prop_data()
  if #self._long_press_prop_data <= 0 then
    return
  end
  local long_press_prop_data = self:get_long_press_prop_data()
  if long_press_prop_data then
    CsUIUtil.OnOptionItemClick(long_press_prop_data.arg_type, long_press_prop_data.numArg)
  end
end

function player_controller_module:exist_special_tool_data()
  return #self._special_tool_data > 0
end

function player_controller_module:get_star_friend_data()
  return self._star_friend_data
end

function player_controller_module:has_star_friend_data()
  return self._star_friend_data_count > 0
end

function player_controller_module:get_secret_santa_data()
  return self._secret_santa_data
end

function player_controller_module:get_lantern_data()
  return self._lantern_data
end

function player_controller_module:has_lantern_data()
  return self._lantern_data_count > 0 or next(self._lantern_data) ~= nil
end

function player_controller_module:_get_main_camera()
  if is_null(self._main_camera) then
    self.main_camera = CsGameplayUtilitiesCameraUtil.GetMainCamera()
  end
  return self.main_camera
end

function player_controller_module:get_target_star_friend_data()
  if not self:has_star_friend_data() then
    return
  end
  local main_camera = self:_get_main_camera()
  local min_dist = 1
  local min_dist_star
  for _, star_data in pairs(self._star_friend_data) do
    local is_get, x, y, z = EntityUtil.try_get_entity_position_by_guid(star_data.guid)
    if is_get then
      if not self._pos then
        self._pos = Vector3(0, 0, 0)
      end
      self._pos:Set(x, y, z)
      local posInViewPoint = main_camera:WorldToViewportPoint(self._pos)
      local dist = math.abs(posInViewPoint.x - 0.5)
      if min_dist > dist then
        min_dist = dist
        min_dist_star = star_data
      end
    end
  end
  return min_dist_star
end

function player_controller_module:get_target_lantern_data()
  if next(self._lantern_data) == nil then
    return
  end
  local cs_aim_util = CsGameplayUtilitiesLanternUtil
  if not cs_aim_util or not cs_aim_util.GetCurrentLookAtAim then
    return
  end
  local aim = cs_aim_util.GetCurrentLookAtAim()
  if not (not is_null(aim) and aim.IsLantern) or aim.ownerGuid == 0 then
    return
  end
  for _, lantern_data in pairs(self._lantern_data) do
    if lantern_data.guid == aim.ownerGuid then
      lantern_data.world_pos = lantern_data.world_pos or Vector3(0, 0, 0)
      lantern_data.world_pos:Set(aim.worldX, aim.worldY, aim.worldZ)
      lantern_data.sender_name = tostring(aim.displayName or "")
      lantern_data.sub_index = aim.subIndex
      lantern_data.server_lantern_index = aim.serverLanternIndex
      lantern_data.wish_content = aim.content
      lantern_data.sender_uid = aim.senderUid
      lantern_data.boost_value = aim.boostValue
      lantern_data.wish_version = aim.wishVersion
      return lantern_data
    end
  end
  return
end

function player_controller_module:press_lantern_interaction()
  local lantern_data = self:get_target_lantern_data()
  if lantern_data and not lantern_data.is_locked then
    CsUIUtil.OnOptionItemClick(lantern_data.arg_type, lantern_data.numArg)
  end
end

function player_controller_module:exist_pick_items()
  return #self._pick_data > 0
end

function player_controller_module:press_pick()
  local pick_data = self:get_pick_data()
  if pick_data then
    CsUIUtil.OnOptionItemClick(pick_data.arg_type, pick_data.numArg)
  end
end

function player_controller_module:get_shake_icon()
  return self:get_interact_icon(InteractShowType.Shake)
end

function player_controller_module:get_cook_accelerate_icon()
  if #self._cook_accelerate_data > 0 then
    return self:get_interact_icon(InteractShowType.CookAccelerate)
  end
  return nil
end

function player_controller_module:get_coffee_cup_icon()
  local cup_id = 0
  if cup_id and cup_id ~= 0 then
    local icon_sprite = PlayerControlConfig.GetHandHeldIcon(cup_id)
    return icon_sprite
  end
  return nil
end

function player_controller_module:has_cook_accelerate_data()
  return #self._cook_accelerate_data > 0
end

function player_controller_module:cook_accelerate()
  if #self._cook_accelerate_data > 0 then
    local data = self._cook_accelerate_data[1]
    CsUIUtil.OnOptionItemClick(data.argType, data.numArg)
  end
end

function player_controller_module:get_interact_icon(show_type)
  local show_type_icon = PlayerControlConfig.GetInteractIcon(show_type)
  return show_type_icon
end

function player_controller_module:get_short_cut_cfg(short_cut)
end

function player_controller_module:get_default_farming_icon()
  return PlayerControlConfig.GetDefaultFarmingIcon()
end

function player_controller_module:get_precise_farming_icon()
  return PlayerControlConfig.GetPreciseFarmingIcon()
end

function player_controller_module:is_joystick()
  return is_null(player_controller_module._cur_ctrl_mode) == false and player_controller_module._cur_ctrl_mode == ActionType.ControlModeType.Joypad
end

function player_controller_module:is_key_mouse()
  return is_null(player_controller_module._cur_ctrl_mode) == false and player_controller_module._cur_ctrl_mode == ActionType.ControlModeType.KeyboardWithMouse
end

function player_controller_module:is_touch()
  return is_null(player_controller_module._cur_ctrl_mode) == false and player_controller_module._cur_ctrl_mode == ActionType.ControlModeType.TouchScreen
end

function player_controller_module:set_use_prop_in_cd(in_cd)
  self._is_use_prop_in_cd = in_cd and true or false
end

function player_controller_module:is_use_prop_in_cd()
  return self._is_use_prop_in_cd == true
end

function player_controller_module:get_gallery_interaction_data()
  return self._gallery_data
end

local lock_tip_text_id = {
  [1] = "Guest_Permission_Fail",
  [2] = "Guest_Permission_Ownership_Denied",
  [3] = "User_Permission_AlwaysDenied",
  [4] = "SpringFestival_Activity_NotStartYet"
}

function player_controller_module:get_lock_tip_text_id(tip_type)
  return lock_tip_text_id[tip_type or 0] or "Guest_Permission_Fail"
end

local gameplay_interact_item_slots

local function get_gameplay_interact_item_slots()
  if gameplay_interact_item_slots == nil then
    gameplay_interact_item_slots = {
      PlayerCtrlUIItem.GameplayInteract1,
      PlayerCtrlUIItem.GameplayInteract2,
      PlayerCtrlUIItem.GameplayInteract3,
      PlayerCtrlUIItem.GameplayInteract4 or 3626528469,
      PlayerCtrlUIItem.GameplayInteract5 or 3563815773
    }
  end
  return gameplay_interact_item_slots
end

local gameplay_interact_touch_slot_index = {
  [10] = 1,
  [11] = 2,
  [20] = 3,
  [15] = 4,
  [14] = 5
}
local gameplay_interact_pc_slot_count = 5
local gameplay_interact_touch_slot_count = 5

function player_controller_module:_get_gameplay_interact_slot_count()
  if InputManagerIns:is_touch() then
    return gameplay_interact_touch_slot_count
  end
  return gameplay_interact_pc_slot_count
end

function player_controller_module:_collect_gameplay_interact_data()
  local list = {}
  local slot_count = self:_get_gameplay_interact_slot_count()
  self._gameplay_interact_data = self._gameplay_interact_data or {}
  for i = 1, slot_count do
    local data = self._gameplay_interact_data[i]
    if data then
      table.insert(list, data)
    end
  end
  return list
end

function player_controller_module:_count_gameplay_interact_data()
  return #self:_collect_gameplay_interact_data()
end

function player_controller_module:_remove_gameplay_interact_by_num_arg(num_arg)
  local removed = false
  local slot_count = self:_get_gameplay_interact_slot_count()
  self._gameplay_interact_data = self._gameplay_interact_data or {}
  for i = 1, slot_count do
    local data = self._gameplay_interact_data[i]
    if data and data.numArg == num_arg then
      self._gameplay_interact_data[i] = nil
      removed = true
    end
  end
  return removed
end

function player_controller_module:_assign_gameplay_interact_slots(candidates)
  table.sort(candidates, function(a, b)
    return (a.sort_index or 0) > (b.sort_index or 0)
  end)
  local slots = {}
  local overflow = {}
  local pending = {}
  local slot_count = self:_get_gameplay_interact_slot_count()
  for _, data in ipairs(candidates) do
    local touch_slot = PlayerControlConfig.GetGameplayInteractTouchSlot(data.gameplay_interact_cfg_id)
    local index = gameplay_interact_touch_slot_index[touch_slot]
    if index and slot_count >= index and slots[index] == nil then
      slots[index] = data
    else
      table.insert(pending, data)
    end
  end
  if InputManagerIns:is_touch() then
    for _, data in ipairs(pending) do
      table.insert(overflow, data)
    end
  else
    for _, data in ipairs(pending) do
      local placed = false
      for i = 1, slot_count do
        if slots[i] == nil then
          slots[i] = data
          placed = true
          break
        end
      end
      if not placed then
        table.insert(overflow, data)
      end
    end
  end
  local item_slots = get_gameplay_interact_item_slots()
  for i = 1, slot_count do
    if slots[i] and not self:is_ctrl_ui_item_active(item_slots[i]) then
      table.insert(overflow, slots[i])
      slots[i] = nil
    end
  end
  self._gameplay_interact_data = slots
  return overflow
end

function player_controller_module:has_gameplay_interact_btn_cfg(cfg_id)
  return PlayerControlConfig.HasGameplayInteractBtnCfg(cfg_id)
end

function player_controller_module:should_use_gameplay_interact_item(cfg_id)
  return self:has_gameplay_interact_btn_cfg(cfg_id)
end

function player_controller_module:_sort_interact_data()
  table.sort(self._interact_data, function(a, b)
    return (a.sort_index or 0) > (b.sort_index or 0)
  end)
end

function player_controller_module:_reconcile_gameplay_interact_slots()
  local source = {}
  for _, data in ipairs(self._interact_data) do
    table.insert(source, data)
  end
  for _, data in ipairs(self._long_pick_data) do
    table.insert(source, data)
  end
  for _, data in ipairs(self:_collect_gameplay_interact_data()) do
    table.insert(source, data)
  end
  local candidates = {}
  self._interact_data = {}
  self._long_pick_data = {}
  for _, data in ipairs(source) do
    if self:has_gameplay_interact_btn_cfg(data.gameplay_interact_cfg_id) then
      table.insert(candidates, data)
    elseif data.is_long_pick then
      table.insert(self._long_pick_data, data)
    else
      table.insert(self._interact_data, data)
    end
  end
  local overflow = self:_assign_gameplay_interact_slots(candidates)
  for _, data in ipairs(overflow) do
    if data.is_long_pick then
      table.insert(self._long_pick_data, data)
    else
      table.insert(self._interact_data, data)
    end
  end
  self:_sort_interact_data()
  lua_event_module:send_event(lua_event_module.event_type.interaction_list_refresh)
end

function player_controller_module:_append_overflow_interaction(data)
  if data == nil then
    return
  end
  if data.is_long_pick then
    table.insert(self._long_pick_data, data)
    return
  end
  table.insert(self._interact_data, data)
  self:_sort_interact_data()
end

function player_controller_module:get_gameplay_interact_item_type_by_slot(slot_index)
  return get_gameplay_interact_item_slots()[slot_index]
end

function player_controller_module:get_gameplay_interact_slot_index(item_type)
  local slots = get_gameplay_interact_item_slots()
  for i, slot_type in ipairs(slots) do
    if slot_type == item_type then
      return i
    end
  end
  return nil
end

function player_controller_module:get_gameplay_interact_data_by_item(item_type)
  local index = self:get_gameplay_interact_slot_index(item_type)
  if index == nil then
    return nil
  end
  return self._gameplay_interact_data[index]
end

function player_controller_module:_press_gameplay_interact_data(data)
  if data == nil then
    return
  end
  if data.is_locked and not data.lock_pass_through then
    local tip_id = self:get_lock_tip_text_id(data.lock_tip_type)
    UIUtil.show_tips_by_text_id(tip_id)
    return
  end
  if data.ui_style == self.special_ui_style.luck_bag_exchange_tip then
    UIUtil.show_tips_by_text_id("SpringFestival_PlayerCantExchange")
    return
  end
  if data.is_click_and_long_press then
    click_and_long_press_flow:begin(data, nil, "shortcut")
    return
  end
  CsUIUtil.OnOptionItemClick(data.arg_type, data.numArg)
end

function player_controller_module:press_gameplay_interact_by_item(item_type)
  self:_press_gameplay_interact_data(self:get_gameplay_interact_data_by_item(item_type))
end

function player_controller_module:get_gameplay_interact_icon(cfg_id, show_type)
  local path = PlayerControlConfig.GetGameplayInteractIcon(cfg_id)
  if string.is_valid(path) then
    return path
  end
  return self:get_interact_icon(show_type)
end

function player_controller_module:get_gameplay_interact_shortcut_action(cfg_id)
  if self:is_joystick() then
    return PlayerControlConfig.GetGameplayInteractJoypadAction(cfg_id)
  end
  return PlayerControlConfig.GetGameplayInteractKeyMouseAction(cfg_id)
end

local gameplay_interact_slot_fallback_actions

local function get_gameplay_interact_slot_fallback_actions()
  if gameplay_interact_slot_fallback_actions == nil then
    gameplay_interact_slot_fallback_actions = {
      ActionType.Act.Alpha1,
      ActionType.Act.Alpha2,
      ActionType.Act.Alpha3,
      ActionType.Act.Alpha4,
      ActionType.Act.Alpha5
    }
  end
  return gameplay_interact_slot_fallback_actions
end

function player_controller_module:get_gameplay_interact_shortcut_action_by_slot(slot_index)
  local data = self._gameplay_interact_data and self._gameplay_interact_data[slot_index]
  if data == nil then
    return nil
  end
  local action = self:get_gameplay_interact_shortcut_action(data.gameplay_interact_cfg_id)
  if action == nil or action == 0 then
    action = get_gameplay_interact_slot_fallback_actions()[slot_index]
  end
  return action
end

function player_controller_module:press_gameplay_interact_by_slot(slot_index)
  self:_press_gameplay_interact_data(self._gameplay_interact_data and self._gameplay_interact_data[slot_index])
end

function player_controller_module:get_gameplay_interact_shortcut_cfg(cfg_id)
  return PlayerControlConfig.GetGameplayInteractShortCutConfig(cfg_id)
end

function player_controller_module:is_ctrl_ui_item_active(type)
  if self._cur_ui_ctrl_mode_items == nil then
    self:_init_ui_ctrl_mode_item()
  end
  return self._cur_ui_ctrl_mode_items[type] == 1
end

function player_controller_module:get_cur_ui_ctrl_mode()
  return self._cur_ui_ctrl_mode
end

function player_controller_module:get_no_hand_hold_icon()
  return PlayerControlConfig.GetNoHandHoldIcon()
end

function player_controller_module:get_float_in_water_icon()
  return PlayerControlConfig.GetFishingFloatInWaterIcon()
end

function player_controller_module:get_touch_default_pick_icon()
  return PlayerControlConfig.GetTouchDefaultPickIcon()
end

function player_controller_module:get_touch_pick_icon()
  return PlayerControlConfig.GetTouchPickIcon()
end

function player_controller_module:get_touch_default_interaction_icon()
  return PlayerControlConfig.GetTouchDefaultInteractionIcon()
end

function player_controller_module:get_exit_holding_hand_icon()
  return PlayerControlConfig.GetExitHoldingHandIcon()
end

return player_controller_module
