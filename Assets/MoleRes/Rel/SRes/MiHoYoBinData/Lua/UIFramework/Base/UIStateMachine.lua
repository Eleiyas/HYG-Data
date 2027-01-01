EUIState = {
  Prepare = 1,
  Ready = 2,
  Open = 3,
  Show = 4,
  Hide = 5,
  Close = 6,
  Destroy = 7,
  Release = 8
}
local EUIStateName = {
  [1] = "Prepare",
  [2] = "Ready",
  [3] = "Open",
  [4] = "Show",
  [5] = "Hide",
  [6] = "Close",
  [7] = "Destroy",
  [8] = "Release"
}

local function state_name(state)
  if state == nil then
    return "nil"
  end
  return EUIStateName[state] or tostring(state)
end

local M = G.Class("UIStateMachine")

function M:__ctor()
  self._cur_state = EUIState.Prepare
  self._cur_state_ready = false
  self._target_state = EUIState.Prepare
  self._target_force_arrival = false
  self._pending_target_state = nil
  self._pending_force_arrival = false
  self._pre_state_machines = {}
  self._pre_state_machine_count = 0
  self._timeout = 60
  self._start_time = 0
end

function M:init(panel_class_name, guid, on_state_enter, on_state_ready)
  if guid == nil then
    Logger.LogError("[UIStateMachine]" .. panel_class_name .. " init, guid is nil")
    return
  end
  self._panel_class_name = panel_class_name
  self._guid = guid
  self._on_state_enter = on_state_enter
  self._on_state_ready = on_state_ready
end

function M:set_state_machine_enable(enable)
  self._state_machine_enable = enable
end

function M:set_target_state(state, force_arrival)
  force_arrival = force_arrival or false
  if not self._state_machine_enable then
    return
  end
  if self._target_state == state then
    if force_arrival then
      self._target_force_arrival = true
    end
    self._pending_target_state = nil
    self._pending_force_arrival = false
    return
  end
  if self._cur_state == state and self._target_state ~= nil then
    self:update(0)
  end
  if self._target_force_arrival and state < self._target_state then
    self:_debug_log(" set_target_state(pending)", self._cur_state, nil, state)
    self._pending_target_state = state
    self._pending_force_arrival = force_arrival
    return
  end
  self:_debug_log(" set_target_state", self._cur_state, nil, state)
  self._target_state = state
  self._target_force_arrival = force_arrival
  self._pending_target_state = nil
  self._pending_force_arrival = false
  self._start_time = 0
  UIManagerInstance:register_state_machine(self._guid, self)
end

function M:bind_pre_state(pre_state_machine_guid, pre_state_machine_state)
  if self._pre_state_machines[pre_state_machine_guid] == pre_state_machine_state then
    return
  end
  self:_debug_log(" bind_pre_state", self._cur_state, nil, self._target_state, pre_state_machine_state)
  if self._pre_state_machines[pre_state_machine_guid] == nil then
    self._pre_state_machine_count = self._pre_state_machine_count + 1
  end
  self._pre_state_machines[pre_state_machine_guid] = pre_state_machine_state
end

function M:on_pre_state_ready(pre_state_machine_guid, pre_state_machine_state, force_ready)
  if not self._pre_state_machines[pre_state_machine_guid] then
    return
  end
  if force_ready then
    self:_debug_log(" on_pre_state_ready(force_ready)", self._cur_state, nil, self._target_state, pre_state_machine_state)
  else
    self:_debug_log(" on_pre_state_ready", self._cur_state, nil, self._target_state, pre_state_machine_state)
  end
  if force_ready or self._pre_state_machines[pre_state_machine_guid] == pre_state_machine_state then
    self._pre_state_machines[pre_state_machine_guid] = nil
    self._pre_state_machine_count = self._pre_state_machine_count - 1
  end
end

function M:update(deltaTime)
  if not self._state_machine_enable then
    return
  end
  if self._target_state == nil then
    return
  end
  if self._pre_state_machine_count > 0 then
    return
  end
  self._start_time = self._start_time + deltaTime
  if self._start_time > self._timeout then
    local target_state = self._target_state
    self:_on_target_state_achieved()
    self._cur_state_ready = true
    Logger.LogError("[UIStateMachine]" .. self._panel_class_name .. " update, 状态流转超时（日志往上翻翻看看这个UI是不是报错了）：" .. " cur_state:" .. state_name(self._cur_state) .. " target_state:" .. state_name(target_state))
    return
  end
  if not self._cur_state_ready then
    return
  end
  local next_state = self:_check_next_state()
  self:on_state_enter(next_state)
end

function M:on_state_enter(next_state)
  if not self._state_machine_enable then
    return
  end
  if next_state == nil then
    self:_on_target_state_achieved()
    return
  end
  self:_debug_log(" on_state_enter", self._cur_state, next_state, self._target_state)
  self._cur_state = next_state
  self._cur_state_ready = false
  self._on_state_enter(self._cur_state)
  UIManagerInstance:on_pre_state_enter(self._guid, self._cur_state)
end

function M:on_state_ready(check_state)
  if not self._state_machine_enable then
    return
  end
  if self._cur_state ~= check_state then
    Logger.LogError("[UIStateMachine]" .. self._panel_class_name .. " on_state_ready, 状态流转失败，状态不一致：" .. " cur_state:" .. state_name(self._cur_state) .. " check_state:" .. state_name(check_state))
    return
  end
  self._cur_state_ready = true
  self:_debug_log(" on_state_ready", self._cur_state, nil, self._target_state)
  self._on_state_ready(self._cur_state)
  UIManagerInstance:on_pre_state_ready(self._guid, check_state)
end

function M:_check_next_state()
  if self._target_state == nil then
    return nil
  end
  if self._target_state == self._cur_state then
    return nil
  end
  if self._cur_state == nil then
    return EUIState.Prepare
  end
  if self._cur_state == EUIState.Destroy and self._target_state < EUIState.Destroy then
    Logger.LogWarning("[UIStateMachine]" .. self._panel_class_name .. " _check_next_state, 特殊流转限制，destroy不能流转回之前的状态，强制流转到release：" .. " cur_state:" .. state_name(self._cur_state) .. " target_state:" .. state_name(self._target_state))
    self._target_state = EUIState.Release
    return EUIState.Release
  end
  if self._cur_state <= EUIState.Show and self._target_state <= EUIState.Show or self._cur_state >= EUIState.Hide and self._target_state >= EUIState.Hide then
    if self._cur_state < self._target_state then
      return self._cur_state + 1
    else
      Logger.LogWarning("[UIStateMachine]" .. self._panel_class_name .. " _check_next_state, 同栈状态流转失败，状态不能回退：" .. " cur_state:" .. state_name(self._cur_state) .. " target_state:" .. state_name(self._target_state))
      return nil
    end
  else
    if self._cur_state == EUIState.Prepare and self._target_state ~= EUIState.Release then
      Logger.LogWarning("[UIStateMachine]" .. self._panel_class_name .. " _check_next_state, 特殊流转限制，prepare只能流转向release：" .. " cur_state:" .. state_name(self._cur_state) .. " target_state:" .. state_name(self._target_state))
      return nil
    elseif self._cur_state == EUIState.Ready and (self._target_state == EUIState.Hide or self._target_state == EUIState.Close) then
      Logger.LogWarning("[UIStateMachine]" .. self._panel_class_name .. " _check_next_state, 特殊流转限制，ready不能流转向hide和close：" .. " cur_state:" .. state_name(self._cur_state) .. " target_state:" .. state_name(self._target_state))
      return nil
    elseif self._cur_state == EUIState.Release then
      Logger.LogWarning("[UIStateMachine]" .. self._panel_class_name .. " _check_next_state, 特殊流转限制，release不能流转向任何状态：" .. " cur_state:" .. state_name(self._cur_state) .. " target_state:" .. state_name(self._target_state))
      return nil
    end
    return 9 - self._cur_state
  end
end

function M:_on_target_state_achieved()
  local pending = self._pending_target_state
  local pending_force = self._pending_force_arrival
  self._target_state = nil
  self._target_force_arrival = false
  self._pending_target_state = nil
  self._pending_force_arrival = false
  if pending then
    self:set_target_state(pending, pending_force)
  else
    UIManagerInstance:unregister_state_machine(self._guid)
  end
end

function M:is_res_loaded()
  if self._cur_state_ready then
    return self._cur_state >= EUIState.Ready and self._cur_state <= EUIState.Close
  else
    return self._cur_state >= EUIState.Open and self._cur_state <= EUIState.Close
  end
end

function M:_debug_log(func_name, cur_state, next_state, target_state, pre_state)
  if not Config.enable_ui_state_log then
    return
  end
  if next_state == nil and pre_state == nil then
    Logger.Log("[UIStateMachine]" .. self._panel_class_name .. " guid:" .. self._guid .. func_name .. ", cur_state = " .. state_name(cur_state) .. " target_state = " .. state_name(target_state) .. " passed_time = " .. tostring(self._start_time))
  elseif next_state == nil and pre_state ~= nil then
    Logger.Log("[UIStateMachine]" .. self._panel_class_name .. " guid:" .. self._guid .. func_name .. ", cur_state = " .. state_name(cur_state) .. " target_state = " .. state_name(target_state) .. " pre_state = " .. state_name(pre_state))
  else
    Logger.Log("[UIStateMachine]" .. self._panel_class_name .. " guid:" .. self._guid .. func_name .. ", cur_state = " .. state_name(cur_state) .. " next_state = " .. state_name(next_state) .. " target_state = " .. state_name(target_state))
  end
end

return M
