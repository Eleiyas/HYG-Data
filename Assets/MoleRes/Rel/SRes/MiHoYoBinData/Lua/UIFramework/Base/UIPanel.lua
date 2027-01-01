local M = G.Class("UIPanel", G.UIBase)
local base = G.UIBase
local ButtonType = typeof(Button)
local ButtonExType = typeof(ButtonEx)
local InvokeType = {Func = 1, Button = 2}

function M:__ctor()
  self.config = {prefab_path = "", input_penetrate = true}
  self.guid = nil
  self._extra_data = nil
  self.container = {}
  self._need_update_panels = {}
  self.input_actions = {}
  self.input_action_functions = {}
  self.input_action_bind_btns = {}
  self._prefab_load_proxy = nil
  self._asset_load_proxy = nil
  self._prepare_loading_count = 0
  self._holder_cascade_show_state = nil
  self._holder_cascade_open_state = nil
  self.destroy_interruptible = true
  self._panel_async_loader = nil
  self.cname_hash = CsUIUtil.GetHashCode(self.__cname)
  self._is_exit_anim_complete = false
  self._is_hiding = false
  self._is_focused = false
  self._has_focus_action = false
  self._focus_action_ids = nil
  self._focus_bypassed_action_ids = nil
end

function M:init()
  base.init(self)
end

function M:init_state_machine(enable)
  self._state_machine = G.New("UIFramework/Base/UIStateMachine")
  self._state_machine:init(self.__cname, self.guid, pack(self, self.on_state_enter), pack(self, self.on_state_ready))
  self._state_machine:set_state_machine_enable(enable)
  self._state_machine:on_state_ready(EUIState.Prepare)
end

function M:change_state(state, trigger_by_holder, force_arrival)
  if not self._state_machine._state_machine_enable then
    Logger.LogError("[UIPanel]" .. self.__cname .. " change_state, state_machine is not enable")
    return
  end
  if self.destroy_interruptible == false then
    Logger.LogWarning("[UIPanel]" .. self.__cname .. " change_state, destroy is not interruptible, state = " .. tostring(state))
    return
  end
  if state == EUIState.Show then
    self._is_exit_anim_complete = false
    self._is_hiding = false
    UIManagerInstance:cancel_window_wait(self.guid)
  elseif state >= EUIState.Close then
    UIManagerInstance:cancel_window_wait(self.guid)
    if self._is_exit_anim_complete and not self._is_hiding then
      self._is_hiding = true
      self:_inner_set_active(false)
      self:on_disable()
      if self._state_machine and self._state_machine._state_machine_enable then
        self._state_machine:on_state_ready(EUIState.Hide)
      end
      self._is_hiding = false
      self._is_exit_anim_complete = false
    end
  end
  self._state_machine:set_target_state(state, force_arrival)
  self:_on_state_set(trigger_by_holder)
end

function M:get_state_machine_enable()
  return self._state_machine._state_machine_enable
end

function M:on_prepare()
  self._prepare_loading_count = self._prepare_loading_count + 1
  self:load_prefab_async(self.config.prefab_path, function(go)
    local trans = go.transform
    trans:SetParent(self.parent_trans, false)
    trans:SetLocalPosition(0, 0, 0)
    trans:SetLocalScale(1, 1, 1)
    self:set_gameobject(go)
    self.is_active = false
    self._prepare_loading_count = self._prepare_loading_count - 1
  end, nil, false)
end

function M:on_prepare_failed(path)
end

function M:_init_mono_async_panel_loader()
  if not_null(self._panel_async_loader) then
    return
  end
  self._panel_async_loader = UIUtil.find_cmpt(self.trans, nil, typeof(MonoAsyncPanelLoader))
  if is_null(self._panel_async_loader) then
    return
  end
  local all_panel_entry = list_to_table(self._panel_async_loader.panels)
  if #all_panel_entry <= 0 then
    return
  end
  for _, panel_entry in ipairs(all_panel_entry) do
    if string.is_valid(panel_entry.luaClass) then
      local panel = self:add_panel_async(panel_entry.luaClass, nil, panel_entry.parent)
      if panel.config.prefab_path ~= panel_entry.prefabPath then
        panel.config.prefab_path = panel_entry.prefabPath
      end
      self[panel_entry.luaName] = panel
    end
  end
end

function M:load_prefab_async(path, callback, parent, active)
  local prefab_load_proxy = self:get_prefab_load_proxy()
  local load_cb = callback
  if load_cb == nil then
    Logger.LogError("callback can`t be nil," .. path)
    return
  end
  prefab_load_proxy:LoadPrefabAsync(path, function(go)
    if is_null(go) then
      if self._prepare_loading_count > 0 then
        self:on_prepare_failed(path)
      end
      Logger.LogError("load prefab is null," .. path)
      return
    end
    local record_prepare_loading_count = self._prepare_loading_count
    load_cb(go)
    if 0 < record_prepare_loading_count and self._prepare_loading_count == 0 then
      self._state_machine:on_state_ready(EUIState.Ready)
    end
  end, parent, active)
end

function M:_on_state_set(trigger_by_holder)
  trigger_by_holder = trigger_by_holder or false
  if trigger_by_holder then
    return
  end
  self._holder_cascade_show_state = nil
  self._holder_cascade_open_state = nil
end

function M:on_state_enter(state)
  if state == EUIState.Prepare then
  elseif state == EUIState.Ready then
    self:on_prepare()
  elseif state == EUIState.Open then
    self:on_open()
    self._state_machine:on_state_ready(EUIState.Open)
  elseif state == EUIState.Show then
    self:set_active(true)
  elseif state == EUIState.Hide then
    self:set_active(false)
  elseif state == EUIState.Close then
    self:on_close()
    self._state_machine:on_state_ready(EUIState.Close)
  elseif state == EUIState.Destroy then
    self:on_destroy()
    self:_inner_destroy()
    self._state_machine:on_state_ready(EUIState.Destroy)
  elseif state == EUIState.Release then
    self._state_machine:on_state_ready(EUIState.Release)
  end
end

function M:on_state_ready(state)
  if state == EUIState.Prepare then
  elseif state == EUIState.Ready then
    self:on_create()
  elseif state == EUIState.Open then
  elseif state == EUIState.Show then
  elseif state == EUIState.Hide then
  elseif state == EUIState.Close then
  elseif state == EUIState.Destroy then
  elseif state == EUIState.Release then
    self:on_release()
  end
end

function M:add_panel(content, trans, extra_data)
  local target = content
  if string.is_valid(content) then
    target = G.New(content)
    target.guid = create_guid()
    target:init()
    if target.init_state_machine then
      target:init_state_machine(false)
    end
  end
  target.holder = self
  target:set_gameobject(trans.gameObject)
  target.is_active = false
  target:set_extra_data(extra_data)
  target:on_create()
  if self._session_opened then
    target:on_open()
  end
  if self.is_active then
    target:set_active(true)
  elseif target.game_obj.activeSelf then
    target:_inner_set_active(true)
  end
  table.insert(self.container, target)
  if target.update or target.late_update then
    table.insert(self._need_update_panels, target)
  end
  return target
end

function M:add_panel_async(content, extra_data, parent, callback)
  local target = content
  if string.is_valid(content) then
    target = G.New(content)
    target.guid = create_guid()
    target:init()
    target:init_state_machine(true)
  end
  target.holder = self
  target.parent_trans = parent
  target:set_extra_data(extra_data)
  target._add_panel_cb = callback
  if target.update or target.late_update then
    table.insert(self._need_update_panels, target)
  end
  table.insert(self.container, target)
  target:change_state(EUIState.Ready)
  return target
end

function M:remove_panel(instance)
  table.removewhere(self.container, function(t)
    return t == instance
  end)
  table.removewhere(self._need_update_panels, function(t)
    return t == instance
  end)
  if instance.is_active then
    instance:set_active(false, true)
  end
  if instance._session_opened then
    instance:on_close()
  end
  instance:on_destroy()
  instance:_inner_destroy()
  instance:on_release()
  self._input_actions_dirty = true
  self:_mark_input_actions_dirty()
end

function M:remove_panel_async(instance)
  if not_null(instance.game_obj) then
    instance.game_obj.transform:SetParent(nil)
  end
  instance:change_state(EUIState.Release)
  table.removewhere(self.container, function(t)
    return t == instance
  end)
  table.removewhere(self._need_update_panels, function(t)
    return t == instance
  end)
  self._input_actions_dirty = true
  self:_mark_input_actions_dirty()
end

function M:on_create()
  base.on_create(self)
  self:_init_action_collector()
  self:_init_mono_async_panel_loader()
  self:check_adaptive()
  self:bind_input_action()
  self:_mark_input_actions_dirty()
  if self._add_panel_cb then
    self._add_panel_cb(self)
    self._add_panel_cb = nil
  end
  if self._has_binder then
    self.binder:AddAnimationEvent(function(key_tag)
      self:on_animation_event(key_tag)
    end)
  end
end

function M:on_open()
  base.on_open(self)
  for _, panel in pairs(self.container) do
    if panel._state_machine and panel._state_machine._state_machine_enable then
      if panel._holder_cascade_open_state == EUIState.Close then
        panel:change_state(EUIState.Open, true)
        panel._holder_cascade_open_state = nil
      end
    else
      panel:on_open()
    end
  end
end

function M:on_enable()
  base.on_enable(self)
  for _, panel in pairs(self.container) do
    if panel._state_machine and panel._state_machine._state_machine_enable then
      if panel._holder_cascade_show_state == EUIState.Hide then
        panel:change_state(EUIState.Show, true)
        panel._holder_cascade_show_state = nil
      end
    elseif panel.is_active then
      panel:on_enable()
    end
  end
  if not CsTutorialManagerUtil.IsNull() and self.holder and self.holder.full_class_name_hash then
    CsTutorialManagerUtil.TriggerTrackingPointWithIntIntParam(TutorialTrackingPoint.PageOpen_PanelShow, self.holder.full_class_name_hash, self.cname_hash)
  end
end

function M:on_disable()
  base.on_disable(self)
  for _, panel in pairs(self.container) do
    if panel._state_machine and panel._state_machine._state_machine_enable then
      local sm = panel._state_machine
      if not sm._target_state and sm._cur_state == EUIState.Show or sm._target_state == EUIState.Show then
        if sm._cur_state == EUIState.Show then
          panel:change_state(EUIState.Hide, true)
        else
          panel:change_state(sm._cur_state, true)
        end
        panel._holder_cascade_show_state = EUIState.Hide
      end
    elseif panel.is_active then
      panel:on_disable()
    end
  end
end

function M:on_close()
  base.on_close(self)
  for _, panel in pairs(self.container) do
    if panel._state_machine and panel._state_machine._state_machine_enable then
      local sm = panel._state_machine
      local effective_state = sm._target_state or sm._cur_state
      if effective_state >= EUIState.Open and effective_state <= EUIState.Hide then
        if not sm._target_state and sm._cur_state == EUIState.Show or sm._target_state == EUIState.Show then
          panel._holder_cascade_show_state = EUIState.Hide
        end
        panel:change_state(EUIState.Close, true)
        panel._holder_cascade_open_state = EUIState.Close
      end
    elseif panel._session_opened then
      panel:on_close()
    end
  end
end

function M:_get_running_state_machine()
  local panel = self
  local depth = 0
  while panel do
    depth = depth + 1
    if 32 < depth then
      Logger.LogError("[UIPanel] _get_running_state_machine holder chain exceeds 32, cname = " .. tostring(self.__cname))
      return nil
    end
    local state_machine = panel._state_machine
    if state_machine and state_machine._state_machine_enable then
      return state_machine
    end
    panel = panel.holder
  end
  return nil
end

function M:on_destroy()
  base.on_destroy(self)
  local panels = {}
  table.merge(panels, self.container)
  for _, panel in pairs(panels) do
    if panel._state_machine and panel._state_machine._state_machine_enable then
      self:remove_panel_async(panel)
      local waiter = self:_get_running_state_machine()
      if waiter then
        waiter:bind_pre_state(panel._state_machine._guid, EUIState.Release)
      end
    else
      panel:on_destroy()
      panel:_inner_destroy()
    end
  end
  table.clear(self._need_update_panels)
end

function M:_inner_destroy()
  if not is_null(self._prefab_load_proxy) then
    ResourcesUtil.DeallocatePrefabLoadProxy(self._prefab_load_proxy)
    self._prefab_load_proxy = nil
  end
  if not is_null(self._asset_load_proxy) then
    ResourcesUtil.DeallocateAssetLoadProxy(self._asset_load_proxy)
    self._asset_load_proxy = nil
  end
  base._inner_destroy(self)
end

function M:on_release()
  for _, panel in pairs(self.container) do
    panel:on_release()
  end
  base.on_release(self)
end

function M:set_active(active, ignore_anim)
  if self.is_active == active then
    return
  end
  ignore_anim = ignore_anim or false
  if ignore_anim then
    if active then
      self:_inner_set_active(true)
      local enable_err = self:_safe_on_enable()
      self:enter_anim_call_back()
      self:_report_on_enable_error(enable_err)
    else
      self:exit_anim_call_back()
    end
  elseif active then
    self:_inner_set_active(true)
    local enable_err = self:_safe_on_enable()
    self:play_enter_anim()
    self:_report_on_enable_error(enable_err)
  else
    self:play_exit_anim()
  end
end

function M:_safe_on_enable()
  local ok, err = xpcall(self.on_enable, debug.traceback, self)
  if ok then
    return nil
  end
  return tostring(err)
end

function M:_report_on_enable_error(err)
  if err == nil then
    return
  end
  Logger.LogError("[UIPanel]" .. tostring(self.__cname) .. " on_enable 报错，已跳过其剩余逻辑并继续完成 Show 流转：" .. err)
end

function M:play_enter_anim()
  if self._has_binder then
    self._is_play_anim = true
    self.binder:PlayEnterAnim(function()
      self._is_play_anim = false
      self:enter_anim_call_back()
    end)
  else
    self:enter_anim_call_back()
  end
end

function M:play_exit_anim()
  if self._has_binder then
    self._is_play_anim = true
    self.binder:PlayExitAnim(function()
      self._is_play_anim = false
      self:exit_anim_call_back()
    end)
  else
    self:exit_anim_call_back()
  end
end

function M:enter_anim_call_back()
  if self._state_machine and self._state_machine._state_machine_enable then
    self._state_machine:on_state_ready(EUIState.Show)
  end
end

function M:exit_anim_call_back()
  self:complete_hide()
end

function M:complete_hide()
  if self._is_hiding then
    return
  end
  if UIManagerInstance:is_window_waiting_for_hide(self.guid) then
    local target_state = self._state_machine._target_state
    if target_state == nil or target_state <= EUIState.Hide then
      self._is_exit_anim_complete = true
      local handled = UIManagerInstance:notify_window_exit_anim_complete(self.guid)
      if handled then
        return
      end
    end
    UIManagerInstance:cancel_window_wait(self.guid)
  end
  self._is_hiding = true
  self:_inner_set_active(false)
  self:on_disable()
  if self._state_machine and self._state_machine._state_machine_enable then
    self._state_machine:on_state_ready(EUIState.Hide)
  end
  self._is_hiding = false
  self._is_exit_anim_complete = false
end

function M:stop_playing_anim(not_rewind)
  if self._has_binder then
    local is_rewind = not not_rewind
    self.binder:StopAnimation(is_rewind)
    self._is_play_anim = false
  end
end

function M:on_animation_event(key_tag)
end

function M:_init_action_collector()
  if is_null(self.game_obj) then
    return
  end
  self._action_collector = self.game_obj:GetComponent(typeof(CS.miHoYo.HYG.Input.UINavigationActionCollector))
  if not_null(self._action_collector) then
    self._action_collector:SetDirtyCallback(function()
      self:_mark_input_actions_dirty()
    end)
  end
end

function M:bind_input_action()
end

function M:bind_input_and_fun(action_type, func, ...)
  if action_type then
    local actions
    if type(action_type) ~= "table" then
      actions = {}
      table.insert(actions, action_type)
    else
      actions = action_type
    end
    for _, type in ipairs(actions) do
      local list = {
        ...
      }
      if #list == 0 then
        self:_add_input_action(type, func, nil, InvokeType.Func)
      else
        for _, val in pairs(list) do
          self:_add_input_action(type, func, val, InvokeType.Func)
        end
      end
    end
  end
end

function M:bind_input_and_btn(action_type, btn, ...)
  if action_type and btn then
    local actions
    if type(action_type) ~= "table" then
      actions = {}
      table.insert(actions, action_type)
    else
      actions = action_type
    end
    local type = btn:GetType()
    if type == ButtonExType or type == ButtonType then
      local btn_invoke_data = {
        obj = btn.gameObject,
        button = btn
      }
      for _, type in ipairs(actions) do
        local list = {
          ...
        }
        if #list == 0 then
          self:_add_input_action(type, btn_invoke_data, ActionType.EType.ButtonPressed, InvokeType.Button)
        else
          for _, val in pairs(list) do
            self:_add_input_action(type, btn_invoke_data, val, InvokeType.Button)
          end
        end
      end
    else
      Logger.LogError("绑定的按钮类型错误，请检查")
    end
  end
end

function M:bind_focus_action(action_type, ...)
  if not action_type then
    return
  end
  local ids_before = {}
  for id, _ in pairs(self.input_actions) do
    ids_before[id] = true
  end
  self:bind_input_and_fun(action_type, M._on_focus_action, ...)
  self._focus_action_ids = self._focus_action_ids or {}
  for id, _ in pairs(self.input_actions) do
    if not ids_before[id] then
      self._focus_action_ids[id] = true
    end
  end
  self._has_focus_action = true
end

function M:bind_unfocus_action(action_type, ...)
  if not action_type then
    return
  end
  if not self._has_focus_action then
    Logger.LogError("未绑定聚焦动作，绑定失焦动作前须先绑定聚焦动作")
    return
  end
  self:bind_input_and_fun(action_type, M._on_unfocus_action, ...)
end

function M:bind_focus_bypassed_action(action_type, ...)
  if not action_type then
    return
  end
  if not self._has_focus_action then
    Logger.LogError("未绑定聚焦动作，绑定屏蔽动作前须先绑定聚焦")
    return
  end
  local actions
  if type(action_type) ~= "table" then
    actions = {}
    table.insert(actions, action_type)
  else
    actions = action_type
  end
  self._focus_bypassed_action_ids = self._focus_bypassed_action_ids or {}
  for _, type in ipairs(actions) do
    local list = {
      ...
    }
    if #list == 0 then
      local input_action = G.New(InputAction)
      input_action:init(type, nil)
      self._focus_bypassed_action_ids[input_action.id] = true
    else
      for _, val in pairs(list) do
        local input_action = G.New(InputAction)
        input_action:init(type, val)
        self._focus_bypassed_action_ids[input_action.id] = true
      end
    end
  end
end

function M:is_focused()
  return self._is_focused
end

function M:request_focus()
  return ui_focus_arbiter:request(self, function(focused)
    self:_set_focused(focused)
  end, self._focus_bypassed_action_ids)
end

function M:release_focus()
  ui_focus_arbiter:release(self)
end

function M:_set_focused(focused)
  self._is_focused = focused
  self:on_focus_changed(focused)
end

function M:on_focus_changed(focused)
  Logger.Log("[panel focus]" .. tostring(self.config.prefab_path) .. " | focus changed:" .. tostring(focused))
end

function M:_on_focus_action(action)
  if self._is_focused or self:request_focus() then
    return true
  end
  return false
end

function M:_on_unfocus_action(action)
  if not self._is_focused then
    return false
  end
  self:release_focus()
  return true
end

function M:_is_focus_enabled()
  return InputManagerIns:is_joystick()
end

function M:_mark_input_actions_dirty()
  local node = self
  while node do
    node._input_actions_dirty = true
    node = node.holder
  end
end

function M:_add_input_action(action_type, func_or_btn, event_type, invoke_type)
  if action_type then
    local input_action = G.New(InputAction)
    input_action:init(action_type, event_type)
    self.input_actions[input_action.id] = input_action
    if invoke_type == InvokeType.Button then
      if self.input_action_functions[input_action.id] ~= nil then
        self.input_action_functions[input_action.id] = nil
      end
      self.input_action_bind_btns[input_action.id] = func_or_btn
    elseif invoke_type == InvokeType.Func then
      if self.input_action_bind_btns[input_action.id] ~= nil then
        self.input_action_bind_btns[input_action.id] = nil
      end
      self.input_action_functions[input_action.id] = func_or_btn
    end
    self:_mark_input_actions_dirty()
  end
end

function M:handle_input_action(action)
  if not action or action.handled then
    return
  end
  if self:_is_focus_enabled() then
    local cur_focus_bypassed_actions = ui_focus_arbiter:get_focus_bypassed_action_ids()
    if cur_focus_bypassed_actions and cur_focus_bypassed_actions[action.id] then
      action.handled = true
    end
    if self._has_focus_action and not ui_focus_arbiter:is_focus_within(self) and not self._focus_action_ids[action.id] then
      return
    end
  end
  if self.container then
    for _, panel in pairs(self.container) do
      if action.handled then
        return
      end
      if panel.handle_input_action and panel.is_active then
        panel:handle_input_action(action)
        if panel.config and panel.config.input_penetrate == false then
          return
        end
      end
    end
  end
  if not action.handled and not_null(self._action_collector) then
    local handled = self._action_collector:Dispatch(action.type, action.event_type)
    if handled then
      action.handled = true
    end
  end
  if not action.handled then
    self:_inter_handle_input_action(action)
  end
end

function M:_inter_handle_input_action(action)
  if self.input_action_functions and self.input_action_bind_btns[action.id] and self.input_action_bind_btns[action.id].obj.activeInHierarchy then
    action.handled = true
    self.input_action_bind_btns[action.id].button.onClick:Invoke()
  end
  if self.input_action_functions and self.input_action_functions[action.id] then
    action.handled = true
    if self.input_action_functions[action.id](self, action) == false then
      action.handled = false
    end
  end
end

function M:update(deltaTime)
  if self.is_active == false then
    return
  end
  if base.update then
    base.update(self, deltaTime)
  end
  for _, panel in ipairs(self._need_update_panels) do
    if panel.is_active and panel.update then
      panel:update(deltaTime)
    end
  end
end

function M:late_update(deltaTime)
  if self.is_active == false then
    return
  end
  if base.late_update then
    base.late_update(self, deltaTime)
  end
  for _, panel in ipairs(self._need_update_panels) do
    if panel.is_active and panel.late_update then
      panel:late_update(deltaTime)
    end
  end
end

function M:check_adaptive()
  local layout_version = UIManagerInstance:get_layout_version()
  UIAdaptiveUtils.ApplyFix(self.trans, layout_version, self.config.prefab_path)
  for _, panel in pairs(self.container) do
    if panel.check_adaptive then
      panel:check_adaptive()
    end
  end
end

function M:is_panel_showing(class_name)
  for _, panel in pairs(self.container) do
    if panel.is_showing and panel:is_showing() and panel.__cname == class_name then
      return panel
    end
  end
  return nil
end

function M:is_panel_showing_by_hash(class_name_hash)
  for _, panel in pairs(self.container) do
    if panel.is_showing and panel:is_showing() and panel.cname_hash == class_name_hash then
      return panel
    end
  end
  return nil
end

function M:get_cur_ui_state()
  if self._state_machine then
    return self._state_machine._cur_state
  end
  return 0
end

function M:is_showing()
  return self.is_active
end

function M:is_in_show_state()
  return self:get_cur_ui_state() == EUIState.Show
end

function M:get_load_proxy()
  if self._asset_load_proxy == nil then
    self._asset_load_proxy = ResourcesUtil.AllocateAssetLoadProxy()
  end
  return self._asset_load_proxy
end

function M:get_prefab_load_proxy()
  if self._prefab_load_proxy == nil then
    self._prefab_load_proxy = ResourcesUtil.AllocatePrefabLoadProxy()
  end
  return self._prefab_load_proxy
end

return M
