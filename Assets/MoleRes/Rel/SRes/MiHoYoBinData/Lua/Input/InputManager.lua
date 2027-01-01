local M = G.Class("InputManager")
require("Input/UIFocusArbiter")
local player_controller_class_name = "Input/PlayerCtrl/PlayerController"
local player_controller_data_module_class_name = "Input/PlayerCtrl/PlayerControllerModule"
local wait_time = 0.3
local cs_input_manager

local function get_cs_input_manager()
  if cs_input_manager == nil then
    local ok, mgr = pcall(function()
      return CS.miHoYo.HYG.Input.InputManager
    end)
    cs_input_manager = ok and mgr or false
  end
  return cs_input_manager
end

input_lock_type = {
  none = 0,
  lock_buttons = 1,
  lock_left_axis = 2,
  lock_right_axis = 4,
  lock_all = 65535
}
input_lock_from = {
  Common = 1,
  UIOpenAndClose = 2,
  DelayLock = 4,
  AppUnlock = 8,
  Pay = 16,
  WorldEditorEnter = 32
}
local soft_lock_mask = input_lock_from.UIOpenAndClose
local empty_penetrating = {}
ui_open_close_lock_whitelist = {
  [ActionType.Act.Move] = 1,
  [ActionType.Act.Camera] = 1,
  [ActionType.Act.FixedCamera] = 1,
  [ActionType.Act.CameraRAllowed] = 1,
  [ActionType.Act.RotateAllow] = 1,
  [ActionType.Act.CameraUpAndDown] = 1
}

function M:__ctor()
  self._mouse_manager = MouseManager
  self._lock_input = false
  self._lock_bit = 0
  self._frame_locks = {}
  self._soft_lock_whitelist = nil
  self._merged_penetrating_cache = nil
  self._merged_penetrating_src_a = nil
  self._merged_penetrating_src_b = nil
  self._wait_clock = 0
  self._is_touch_mask_init = false
  self.ctrl_data_module = require(player_controller_data_module_class_name)
  self.ctrl_data_module:init()
  self.player_controller = require(player_controller_class_name)
  self.player_controller:init()
  self.threeC_locks = {}
  self:_add_event()
  self.penetrating_actions = nil
end

function M:destroy()
  self:_remove_event()
  self.ctrl_data_module:remove_event()
  self.player_controller:destroy()
end

function M:dispatch_input_event(snapshot)
  if is_null(CsInputManagerUtil) then
    return false
  end
  if Config.enable_player_ctrl_log then
    Logger.Log("[PCLog] InputManager.dispatch_input_event enter")
  end
  self._frame_snapshot = snapshot
  self._frame_solved = {}
  self:_sync_conflict_log_flag()
  ui_focus_arbiter:begin_frame()
  self.penetrating_actions = nil
  self.use_penetrating_actions = false
  player_controller:pre_dispatch_ctrl_event()
  self:_handle_global_event()
  if not self:_check_input_availability() then
    if Config.enable_player_ctrl_log then
      Logger.Log("[PCLog] InputManager.dispatch_input_event EARLY RETURN, input not available (locked), lock_bit=" .. tostring(self._lock_bit))
    end
    player_controller:player_input_mgr_sync()
    return true
  end
  local need_stop = false
  local dispatched_player_ctrl = false
  local stack_level = UIManagerInstance:get_input_action_windows_stack()
  for i = EUIInputStackLevel.high, EUIInputStackLevel.low do
    local stack = stack_level[i]
    if stack then
      for j = #stack, 1, -1 do
        local window = stack[j]
        if window.is_active then
          local window_actions = window:get_all_input_actions()
          local event_handled = false
          if Config.enable_player_ctrl_log then
            Logger.Log("[PCLog] window visited, class=" .. tostring(window.full_class_name) .. " has_player_ctrl_cfg=" .. tostring(window.config.player_ctrl_cfg ~= nil) .. " input_penetrate=" .. tostring(window.config.input_penetrate) .. " use_penetrating_actions=" .. tostring(window.config.input_action_cfg and window.config.input_action_cfg.use_penetrating_actions))
          end
          if window.config.player_ctrl_cfg then
            local ctrl_cfg = window.config.player_ctrl_cfg.ctrl_cfg
            self:_dispatch_player_ctrl(ctrl_cfg, window.config.player_ctrl_cfg.extra_cfg)
            dispatched_player_ctrl = true
            local window_penetrating
            if self.use_penetrating_actions then
              window_penetrating = self.penetrating_actions or empty_penetrating
            end
            local cs_penetrating = self:_merge_penetrating(window_penetrating, self._soft_lock_whitelist)
            if cs_penetrating then
              CsInputManagerUtil.SetPenetratingActions(cs_penetrating)
            end
            local move_input_enabled = ctrl_cfg.move
            local camera_input_enabled = ctrl_cfg.camera
            local ability_input_enabled = ctrl_cfg.ability
            CsInputManagerUtil.Dispatch3CInputAction(move_input_enabled, camera_input_enabled, ability_input_enabled)
          elseif not window.config.input_penetrate and window.config.input_action_cfg.use_penetrating_actions == false then
            self:set_mouse_active(true, false)
          end
          for _, val in pairs(window_actions) do
            if not self:_has_solved(val.id) then
              local event_appeared = self:check_input_event(val)
              if event_appeared and self:is_input_locked() == false then
                val.handled = false
                window:handle_input_action(val)
                if val.handled then
                  self:_add_solved_list(val.id)
                end
                self:_record_dispatch(val, window.full_class_name, val.handled)
                event_handled = event_handled or val.handled
              end
            end
          end
          if not window.config.input_penetrate then
            if window.config.input_action_cfg.use_penetrating_actions == false then
              if not window.config.player_ctrl_cfg then
                CsInputManagerUtil.SetPenetratingActions(nil)
              end
              need_stop = true
              break
            end
            self.use_penetrating_actions = true
            self:_bind_penetrate_action(window.config.input_action_cfg.penetrating_actions)
            break
          end
        end
      end
    end
    if need_stop then
      break
    end
  end
  player_controller:player_input_mgr_sync()
  if Config.enable_player_ctrl_log and not dispatched_player_ctrl then
    Logger.Log("[PCLog] InputManager.dispatch_input_event DONE, no player_ctrl_cfg window dispatched this frame (need_stop=" .. tostring(need_stop) .. ")")
  end
  return false
end

function M:_merge_penetrating(a, b)
  if a == nil then
    return b
  end
  if b == nil then
    return a
  end
  if self._merged_penetrating_src_a == a and self._merged_penetrating_src_b == b and self._merged_penetrating_cache then
    return self._merged_penetrating_cache
  end
  local merged = {}
  for key, _ in pairs(a) do
    if b[key] == 1 then
      merged[key] = 1
    end
  end
  self._merged_penetrating_src_a = a
  self._merged_penetrating_src_b = b
  self._merged_penetrating_cache = merged
  return merged
end

function M:_bind_penetrate_action(actions)
  if table.count(self.penetrating_actions) > 0 and actions then
    local new_penetrate_actions = {}
    for key, val in pairs(actions) do
      if self.penetrating_actions[key] == 1 then
        new_penetrate_actions[key] = 1
      end
    end
    self.penetrating_actions = new_penetrate_actions
  else
    self.penetrating_actions = actions
  end
end

function M:_filter_action(actions)
  if self.penetrating_actions then
    for _, val in pairs(actions) do
      if self.penetrating_actions[val.type] == 1 then
        local event_appeared = self:check_input_event(val)
        if event_appeared then
          val.handled = false
          window:handle_input_action(val)
          if val.handled then
            self:_add_solved_list(val.id)
          end
          event_handled = event_handled or val.handled
        end
      end
    end
  end
end

function M:_dispatch_player_ctrl(ctrl_cfg, extra_cfg)
  local player_events = player_controller:dispatch_ctrl_event(ctrl_cfg, extra_cfg)
end

function M:_check_input_availability()
  return not self:_has_hard_lock()
end

function M:_has_hard_lock()
  return self._lock_bit & ~soft_lock_mask ~= 0
end

function M:_add_event()
  self:_remove_event()
  self._tbl_event = {}
  self._tbl_event[EventID.LuaSetMaskInfoShowState] = pack(self, M._show_touch_mask)
  self._tbl_event[EventID.LuaSetLoadingState] = function(is_loading)
    if is_loading == false then
      self:_clear_3c_lock()
    end
  end
  for k, v in pairs(self._tbl_event) do
    EventCenter.LuaAddListener(k, v)
  end
end

function M:_remove_event()
  if self._tbl_event then
    for k, v in pairs(self._tbl_event) do
      EventCenter.LuaRemoveListener(k, v)
    end
    self._tbl_event = nil
  end
end

function M:update(deltaTime)
  if self._wait_clock and self._wait_clock > 0 then
    self._wait_clock = self._wait_clock - deltaTime
    if self._wait_clock <= 0 then
      self:unlock_input(input_lock_from.DelayLock)
    end
  end
  self:_tick_frame_locks()
  if self.player_controller and self.player_controller.update then
    self.player_controller:update(deltaTime)
  end
  ui_focus_arbiter:update(deltaTime)
end

function M:add_global_action(action_type, func, event_type)
  if action_type then
    local input_action = G.New(InputAction)
    input_action:init(action_type, event_type)
    if not self._gl_input_acts then
      self._gl_input_acts = {}
      self._gl_input_act_funcs = {}
    end
    self._gl_input_acts[input_action.id] = input_action
    self._gl_input_act_funcs[input_action.id] = func
  end
end

function M:_handle_global_event()
  if self._gl_input_acts then
    for _, val in pairs(self._gl_input_acts) do
      if not self:_has_solved(val.id) and self._gl_input_act_funcs[val.id] and self:check_input_event(val) then
        self._gl_input_act_funcs[val.id](val)
        if val.handled then
          self:_add_solved_list(val.id)
        end
        self:_record_dispatch(val, "global", val.handled)
      end
    end
  end
end

function M:check_input_event(action)
  if self._frame_snapshot then
    if self._soft_lock_whitelist and self._soft_lock_whitelist[action.type] ~= 1 then
      return false
    end
    if self.penetrating_actions == nil or self.penetrating_actions[action.type] == 1 then
      local mask = self._frame_snapshot[action.type]
      if mask then
        return mask & 1 << action.event_type ~= 0
      end
    end
  end
  return false
end

function M:check_input_event_by_type(type, event_type)
  if not is_null(CsInputManagerUtil) then
    return CsInputManagerUtil.QueryInputEvent(type, event_type) == 1
  end
  return false
end

function M:get_player_input_component()
  if not is_null(CsInputManagerUtil) then
    return CsInputManagerUtil.GetPlayerInput()
  end
end

function M:_has_solved(id)
  if self._frame_solved and self._frame_solved[id] then
    return true
  end
  if not is_null(CsInputManagerUtil) then
    return CsInputManagerUtil.IsActionHandled(id)
  end
  return false
end

function M:_add_solved_list(id)
  if self._frame_solved then
    self._frame_solved[id] = true
  end
  CsInputManagerUtil.MarkActionHandled(id)
end

function M:_sync_conflict_log_flag()
  local enabled = Config.enable_input_conflict_log
  if enabled == self._conflict_log_enabled then
    return
  end
  self._conflict_log_enabled = enabled
  local mgr = get_cs_input_manager()
  if mgr then
    mgr.enableConflictLog = enabled
    Logger.LogWarning("[InputConflict] 诊断开关 = " .. tostring(enabled) .. "，已同步到 C#")
  else
    Logger.LogWarning("[InputConflict] 诊断开关 = " .. tostring(enabled) .. "，但拿不到 CS.miHoYo.HYG.Input.InputManager，C# 侧不会记录")
  end
end

function M:_record_dispatch(action, source, handled)
  if not handled or not self._conflict_log_enabled then
    return
  end
  local mgr = get_cs_input_manager()
  if mgr then
    mgr.RecordConflictDispatch(action.type, action.event_type, tostring(source))
  end
end

function M:record_ctrl_dispatch(action)
  self:_record_dispatch(action, "3C", true)
end

function M:get_axis(action_type)
  if not is_null(CsInputManagerUtil) then
    return CsInputManagerUtil.GetInputActionAxisValue(action_type)
  end
  return 0
end

function M:get_vector2(action_type)
  if not is_null(CsInputManagerUtil) then
    return CsInputManagerUtil.GetInputActionVector2Value(action_type)
  end
  return 0, 0
end

function M:get_vector3(action_type)
  if not is_null(CsInputManagerUtil) then
    return CsInputManagerUtil.GetInputActionVector3Value(action_type)
  end
  return 0, 0, 0
end

function M:get_val(action_type)
  if not is_null(CsInputManagerUtil) then
    return CsInputManagerUtil.GetInputActionValueObj(action_type)
  end
  return nil
end

function M:get_control_mode()
  if not is_null(CsInputManagerUtil) then
    return CsInputManagerUtil.GetControlModeType()
  end
end

function M:set_mouse_active(active, restorePos)
  if self._mouse_active == active then
    return
  end
  if not is_null(self._mouse_manager) and self._mouse_manager.lockSetup then
    self._mouse_active = active
    return
  end
  if restorePos == nil then
    restorePos = false
  end
  self._mouse_active = active
  if not is_null(self._mouse_manager) then
    if active then
      self._mouse_manager.UnlockMouse(restorePos)
    else
      self._mouse_manager.LockMouse()
    end
  end
end

function M:get_mouse_active()
  return self._mouse_active
end

function M:mouse_tool_wheel_mode(viewportPos)
  if not is_null(self._mouse_manager) then
    self._mouse_manager.ToolWheelMode(viewportPos)
  end
end

function M:is_joystick()
  return not is_null(player_controller_module) and player_controller_module:is_joystick()
end

function M:is_key_mouse()
  return not is_null(player_controller_module) and player_controller_module:is_key_mouse()
end

function M:is_touch()
  return not is_null(player_controller_module) and player_controller_module:is_touch()
end

function M:change_mode_type_with_out_ui(mode_type)
  if not is_null(CsInputManagerUtil) then
    CsInputManagerUtil.ChangeControlModeWithoutUI(mode_type)
  end
end

function M:change_mode_type_by_gm(mode_type)
  if not is_null(CsInputManagerUtil) then
    CsInputManagerUtil.ChangeControlModeByGM(mode_type)
  end
  if mode_type == ActionType.ControlModeType.TouchScreen then
    UIManagerInstance:change_layout_version(LayoutVersion.Mobile, true)
  elseif mode_type == ActionType.ControlModeType.KeyboardWithMouse then
    UIManagerInstance:change_layout_version(LayoutVersion.PC, true)
  elseif mode_type == ActionType.ControlModeType.Joypad then
    UIManagerInstance:change_layout_version(LayoutVersion.PS, true)
  end
end

function M:clear()
  self._lock_input = false
  self._lock_bit = 0
  self._wait_clock = 0
  self._is_touch_mask_init = false
  self.player_controller:destroy()
  self.threeC_locks = {}
  self:_clear_3c_lock()
end

function M:is_input_locked()
  return self:_has_hard_lock()
end

function M:lock_input(from, mask_type)
  if not from or 52 < from then
    Logger.LogWarning("锁定输入时，传入的参数不合法 " .. tostring(from))
    return
  end
  self._lock_bit = self._lock_bit | from
  Logger.Log("锁定输入 " .. tostring(self._lock_bit))
  if not self._lock_input and self._lock_bit ~= 0 then
    self:_lock_touch(mask_type)
  end
  self._lock_input = self._lock_bit ~= 0
  self:_sync_disable_input()
end

function M:unlock_input(from)
  if not from or 52 < from then
    Logger.LogWarning("解锁输入时，传入的参数不合法 " .. tostring(from))
    return
  end
  self._lock_bit = self._lock_bit & ~from
  Logger.Log("解锁输入 " .. tostring(self._lock_bit))
  self._frame_locks[from] = nil
  if from & soft_lock_mask ~= 0 and self._lock_bit & soft_lock_mask == 0 then
    self._soft_lock_whitelist = nil
  end
  self._lock_input = self._lock_bit ~= 0
  if not self._lock_input then
    self:_unlock_touch()
  end
  self:_sync_disable_input()
end

function M:_sync_disable_input()
  CsInputManagerUtil.disableInput = self:_has_hard_lock()
end

function M:lock_input_frames(from, frames, whitelist, mask_type)
  if not from or 52 < from then
    Logger.LogWarning("按帧锁定输入时，传入的参数不合法 " .. tostring(from))
    return
  end
  if not frames or frames <= 0 then
    return
  end
  self._frame_locks[from] = frames
  if from & soft_lock_mask ~= 0 then
    self._soft_lock_whitelist = whitelist or empty_penetrating
  end
  self:lock_input(from, mask_type)
end

function M:_tick_frame_locks()
  if next(self._frame_locks) == nil then
    return
  end
  for from, left in pairs(self._frame_locks) do
    left = left - 1
    if left <= 0 then
      self:unlock_input(from)
    else
      self._frame_locks[from] = left
    end
  end
end

function M:lock_input_while(time)
  self._wait_clock = time
  self:lock_input(input_lock_from.DelayLock)
end

function M:_lock_touch(mask_type)
  UIManagerInstance:set_touch_lock(true, mask_type)
end

function M:set_touch_mask_init()
  self._is_touch_mask_init = true
end

function M:_unlock_touch()
  UIManagerInstance:set_touch_lock(false)
end

function M:lock_3C(window, lock_type)
  if window == nil or window.__cname == nil then
    return
  end
  self.threeC_locks[window.__cname] = lock_type
  lock_type = input_lock_type.none
  local debugStr = ""
  local num = 1
  for key, val in pairs(self.threeC_locks) do
    if val then
      debugStr = debugStr .. tostring(num) .. ":" .. key
      num = num + 1
      lock_type = lock_type | val
    end
  end
  CsPlayerInputManagerUtil.SetUILock(lock_type, debugStr)
end

function M:unlock_3C(window)
  if window == nil or window.__cname == nil then
    return
  end
  local lock_type = input_lock_type.none
  if self.threeC_locks[window.__cname] ~= nil then
    self.threeC_locks[window.__cname] = nil
  else
    return
  end
  local debugStr = ""
  for key, val in pairs(self.threeC_locks) do
    if val then
      debugStr = debugStr .. "|" .. key
      lock_type = lock_type | val
    end
  end
  CsPlayerInputManagerUtil.SetUILock(lock_type, debugStr)
end

function M:_clear_3c_lock()
  self.threeC_locks = {}
  CsPlayerInputManagerUtil.SetUILock(input_lock_type.none, "")
end

function M:_show_touch_mask(is_show)
  if is_show then
    self:lock_input(input_lock_from.Common)
  else
    self:unlock_input(input_lock_from.Common)
  end
end

function M:lock_mouse_setup(lock)
  if is_null(self._mouse_manager) then
    return
  end
  local is_key_mouse = self:get_control_mode() == ActionType.ControlModeType.KeyboardWithMouse
  if lock then
    if not is_key_mouse then
      return
    end
    self._mouse_manager.lockSetup = true
    return
  end
  self._mouse_manager.lockSetup = false
  if self._mouse_active then
    self._mouse_manager.UnlockMouse()
  else
    self._mouse_manager.LockMouse()
  end
end

return M
