local M = G.Class("UIManager")
local UISceneLayerConfig = require("Gen/UISceneLayerConfig")
local main_page_cls = "UI/MainPage/MainPage"
local quick_plant_page_cls = "UI/QuickPlant/QuickPlantPage"
local best_friend_boating_entrance_page_cls = "UI/Friend/EntrancePage"
local profile_update = ApplicationUtil.IsEnableGM()

local function window_update_sample(window)
  local sample = window._update_sample
  if sample == nil then
    sample = "Lua.Update.UIManager." .. window.full_class_name
    window._update_sample = sample
  end
  return sample
end

local function state_machine_update_sample(state_machine)
  local sample = state_machine._update_sample
  if sample == nil then
    sample = "Lua.Update.UIManager.StateMachine." .. (state_machine._panel_class_name or "Unknown")
    state_machine._update_sample = sample
  end
  return sample
end

function M:__ctor()
  self._ui_root_prefab_path = "Launch/UI/UIRoot"
  self._init_bg_mask_prefab_path = "Launch/UI/InitBGMask"
  self._ui_root = nil
  self.canvas = nil
  self.canvas_rect = nil
  self.ui_camera = nil
  self._layers = {
    [EUIType.Scene] = {
      path = "Canvas/SceneLayer",
      trans = nil,
      order_trans = {}
    },
    [EUIType.BackgroundBoard] = {
      path = "Canvas/BackgroundBoardLayer",
      trans = nil,
      order_trans = {}
    },
    [EUIType.Page] = {
      path = "Canvas/PageLayer",
      trans = nil,
      order_trans = {}
    },
    [EUIType.Dialog] = {
      path = "Canvas/DialogLayer",
      trans = nil,
      order_trans = {}
    },
    [EUIType.Info] = {
      path = "Canvas/InfoLayer",
      trans = nil,
      order_trans = {}
    },
    [EUIType.Tip] = {
      path = "Canvas/TipLayer",
      trans = nil,
      order_trans = {}
    },
    [EUIType.Top] = {
      path = "Canvas/TopLayer",
      trans = nil,
      order_trans = {}
    }
  }
  self._is_init = false
  self._window_stack = {}
  self._window_not_in_stack = {}
  self._window_input_action_stack = {}
  self:_init_window_input_action_stack()
  self._current_scene_layer_config = nil
  self._singleton_windows = {}
  self._windows = {}
  self._cur_show_windows = {}
  self._show_window_guids_snapshot = {}
  self._show_window_guids_snapshot_count = 0
  self._running_state_machines = {}
  self._running_state_machines_count = 0
  self._running_state_machines_by_guid = {}
  self._canvas_sizes = {
    [LayoutVersion.Mobile] = {width = 1920, height = 1080},
    [LayoutVersion.PC] = {width = 2208, height = 1242},
    [LayoutVersion.PS] = {width = 2208, height = 1242}
  }
  self._layout_version = nil
  self.main_page_guid = 0
  self.quick_plant_page_guid = 0
  self._window_wait_relations = {}
  self._ui_scene_owner_guid = nil
  self._deferred_open_queue = G.New("UIFramework/UIDeferredOpenQueue", self)
end

function M:init_ui(callback)
  local go_name = "UIRoot"
  local go, handle
  go = GameObject.Find(go_name)
  if is_null(go) then
    go, handle = CsUIUtil.LoadPrefab(self._ui_root_prefab_path, nil, 0)
    go.name = go_name
    GameObject.DontDestroyOnLoad(go)
  end
  self._ui_root = go.transform
  self.canvas = UIUtil.find_cmpt(self._ui_root, "Canvas", typeof(MonoBaseCanvas))
  self.canvas_rect = UIUtil.find_rect_trans(self._ui_root, "Canvas")
  self.ui_camera = UIUtil.find_cmpt(self._ui_root, "UICamera", typeof(Camera))
  for _, v in pairs(self._layers) do
    v.trans = UIUtil.find_trans(self._ui_root, v.path)
  end
  self._init_bg_mask_root = UIUtil.find_trans(self._layers[EUIType.Scene].trans, "InitBGMaskRoot")
  self._order_trans_temp = UIUtil.find_trans(self._layers[EUIType.Scene].trans, "order_trans_temp")
  self._ui_scene_root = UIUtil.find_trans(self._ui_root, "UISceneRoot")
  local focused_hide_root = UIUtil.find_trans(self._ui_root, "FocusedUIHideRoot")
  if not is_null(focused_hide_root) then
    CsUIUtil.InitFocusedUIPool(focused_hide_root)
  end
  self:init_default_layout_version()
  CsUIUtil.uiCanvas = self:get_canvas()
  if ApplicationUtil.IsEnableGM() then
    GlobalVars.AlwaysCacheUI = CsLocalSaveDataUtil.GetBool(LocalSaveID.AlwaysCacheUI, GlobalVars.AlwaysCacheUI)
    Logger.Log("UIManager 设置AlwaysCacheUI " .. tostring(GlobalVars.AlwaysCacheUI))
  end
  self._is_init = true
  Logger.Log("UIManager InitUI: 初始化成功")
  self._mask_info = self:pre_open("UI/Item/MaskInfo")
  self._mask_texture_min_holder = 0
  if callback then
    callback()
  end
end

function M:register_state_machine(guid, state_machine)
  if self._running_state_machines_by_guid[guid] ~= nil then
    return
  end
  table.insert(self._running_state_machines, state_machine)
  self._running_state_machines_by_guid[guid] = state_machine
  self._running_state_machines_count = self._running_state_machines_count + 1
end

function M:on_pre_state_ready(guid, pre_state_machine_state)
  for i = self._running_state_machines_count, 1, -1 do
    if self._running_state_machines[i]._guid ~= guid then
      self._running_state_machines[i]:on_pre_state_ready(guid, pre_state_machine_state, false)
    end
  end
  self:_check_window_wait_target_complete(guid, pre_state_machine_state, true)
end

function M:on_pre_state_enter(guid, state)
  self:_check_window_wait_target_complete(guid, state, false)
end

function M:unregister_state_machine(guid)
  for i = self._running_state_machines_count, 1, -1 do
    if self._running_state_machines[i]._guid == guid then
      table.remove(self._running_state_machines, i)
    else
      self._running_state_machines[i]:on_pre_state_ready(guid, nil, true)
    end
  end
  self._running_state_machines_by_guid[guid] = nil
  self._running_state_machines_count = self._running_state_machines_count - 1
  self:_force_release_window_wait(guid)
end

function M:update(deltaTime)
  if profile_update then
    lua_begin_sample("Lua.Update.UIManager.Windows")
  end
  local guids, count = self:_collect_show_window_guids()
  for i = 1, count do
    local window = self:_get_active_show_window(guids[i])
    if window then
      if profile_update then
        lua_begin_sample(window_update_sample(window))
      end
      window:update(deltaTime)
      if profile_update then
        lua_end_sample(window_update_sample(window))
      end
    end
  end
  if profile_update then
    lua_end_sample("Lua.Update.UIManager.Windows")
  end
  if self._running_state_machines_count > 0 then
    if profile_update then
      lua_begin_sample("Lua.Update.UIManager.StateMachine")
    end
    for i = self._running_state_machines_count, 1, -1 do
      local state_machine = self._running_state_machines[i]
      if profile_update then
        lua_begin_sample(state_machine_update_sample(state_machine))
      end
      state_machine:update(deltaTime)
      if profile_update then
        lua_end_sample(state_machine_update_sample(state_machine))
      end
    end
    if profile_update then
      lua_end_sample("Lua.Update.UIManager.StateMachine")
    end
  end
  self._deferred_open_queue:update()
end

function M:late_update(deltaTime)
  local guids, count = self:_collect_show_window_guids()
  for i = 1, count do
    local window = self:_get_active_show_window(guids[i])
    if window then
      window:late_update(deltaTime)
    end
  end
end

function M:_collect_show_window_guids()
  local list = self._show_window_guids_snapshot
  local count = 0
  for guid in pairs(self._cur_show_windows) do
    count = count + 1
    list[count] = guid
  end
  for i = count + 1, self._show_window_guids_snapshot_count do
    list[i] = nil
  end
  self._show_window_guids_snapshot_count = count
  return list, count
end

function M:_get_active_show_window(guid)
  local window = self._cur_show_windows[guid]
  if window and window.is_active then
    return window
  end
  return nil
end

function M:_register_window_wait(old_window, new_window, target_state, wait_ready)
  self:cancel_window_wait(old_window.guid)
  local epoch = (self._window_wait_epoch or 0) + 1
  self._window_wait_epoch = epoch
  self._window_wait_relations[old_window.guid] = {
    old_guid = old_window.guid,
    new_guid = new_window.guid,
    epoch = epoch,
    anim_complete = false,
    target_complete = false,
    target_state = target_state,
    wait_ready = wait_ready ~= false
  }
  Logger.Log("[UIManager] register_window_wait: old=" .. old_window.full_class_name .. " new=" .. new_window.full_class_name .. " target_state=" .. tostring(target_state) .. " wait_ready=" .. tostring(wait_ready ~= false))
end

function M:notify_window_exit_anim_complete(old_guid)
  local relation = self._window_wait_relations[old_guid]
  if relation == nil then
    return false
  end
  relation.anim_complete = true
  Logger.Log("[UIManager] notify_window_exit_anim_complete: old_guid=" .. tostring(old_guid) .. " target_complete=" .. tostring(relation.target_complete))
  if relation.target_complete then
    self:_complete_window_wait(old_guid)
  end
  return true
end

function M:_check_window_wait_target_complete(new_guid, state, ready_phase)
  ready_phase = ready_phase ~= false
  for old_guid, relation in pairs(self._window_wait_relations) do
    if relation.new_guid == new_guid and relation.target_state == state and relation.wait_ready == ready_phase then
      relation.target_complete = true
      Logger.Log("[UIManager] window_wait_target_complete: new_guid=" .. tostring(new_guid) .. " old_guid=" .. tostring(old_guid) .. " anim_complete=" .. tostring(relation.anim_complete) .. " ready_phase=" .. tostring(ready_phase))
      if relation.anim_complete then
        self:_complete_window_wait(old_guid)
      end
    end
  end
end

function M:_complete_window_wait(old_guid)
  local relation = self._window_wait_relations[old_guid]
  if relation == nil then
    return
  end
  self._window_wait_relations[old_guid] = nil
  local old_window = self._windows[old_guid]
  if old_window then
    Logger.Log("[UIManager] complete_window_wait: " .. old_window.full_class_name)
    old_window:complete_hide()
  end
end

function M:cancel_window_wait(old_guid)
  local relation = self._window_wait_relations[old_guid]
  if relation == nil then
    return
  end
  self._window_wait_relations[old_guid] = nil
  local old_window = self._windows[old_guid]
  if old_window then
    Logger.Log("[UIManager] cancel_window_wait: " .. old_window.full_class_name)
    if old_window._is_exit_anim_complete or old_window._state_machine and old_window._state_machine._cur_state == EUIState.Hide and not old_window._state_machine._cur_state_ready then
      old_window:complete_hide()
    end
  end
end

function M:_force_release_window_wait(guid)
  for old_guid, relation in pairs(self._window_wait_relations) do
    if relation.new_guid == guid then
      relation.target_complete = true
      Logger.LogWarning("[UIManager] force_release_window_wait: new_guid=" .. tostring(guid) .. " old_guid=" .. tostring(old_guid) .. "（目标窗口异常退出，强制释放等待）")
      if relation.anim_complete then
        self:_complete_window_wait(old_guid)
      else
      end
    end
  end
end

function M:is_window_waiting_for_hide(old_guid)
  return self._window_wait_relations[old_guid] ~= nil
end

function M:set_ui_scene_owner(guid)
  self._ui_scene_owner_guid = guid
  Logger.Log("[UIManager] set_ui_scene_owner: " .. tostring(guid))
end

function M:is_ui_scene_owner(guid)
  return self._ui_scene_owner_guid == guid
end

function M:clear_ui_scene_owner(guid)
  if self._ui_scene_owner_guid == guid then
    self._ui_scene_owner_guid = nil
    Logger.Log("[UIManager] clear_ui_scene_owner: " .. tostring(guid))
  end
end

function M:handoff_ui_scene_owner(new_owner_guid)
  local old_owner_guid = self._ui_scene_owner_guid
  if old_owner_guid == nil or old_owner_guid == new_owner_guid then
    return
  end
  local old_owner = self._windows[old_owner_guid]
  if old_owner and not is_null(old_owner.ui_scene_obj) then
    UIUtil.set_active(old_owner.ui_scene_obj, false)
    CsUISceneManagerUtil.ExitUIScene()
    Logger.Log("[UIManager] handoff_ui_scene: old=" .. old_owner.full_class_name .. " new_guid=" .. tostring(new_owner_guid))
  end
  self._ui_scene_owner_guid = nil
end

function M:_force_clear_ui_scene_owner(guid)
  if self._ui_scene_owner_guid == guid then
    local owner = self._windows[guid]
    if owner and not is_null(owner.ui_scene_obj) then
      CsUISceneManagerUtil.ExitUIScene()
    end
    self._ui_scene_owner_guid = nil
    Logger.Log("[UIManager] force_clear_ui_scene_owner: " .. tostring(guid))
  end
end

function M:pre_open(class_name, extra_data)
  if not self:_safe_check(class_name) then
    return
  end
  local target = self:_create_window_if_need(class_name, extra_data)
  if not target._state_machine:is_res_loaded() and (target._state_machine._target_state == nil or target._state_machine._target_state < EUIState.Ready) then
    target:change_state(EUIState.Ready)
  end
  return target
end

function M:open(class_name, extra_data)
  if not self:_safe_check(class_name) then
    return nil, nil
  end
  if self._deferred_open_queue:try_intercept(class_name, extra_data) then
    return nil, nil
  end
  if self._is_clearing_windows then
    Logger.LogWarning("[UIManager] open called during clearing windows: " .. class_name)
  end
  Logger.Log("UIManager open " .. class_name)
  local target = self:_create_window_if_need(class_name, extra_data)
  self:_reset_mask_texture_holder()
  self:_check_ui_stack(target)
  self:_set_window_active(target, true)
  if target ~= nil and target.full_class_name == main_page_cls then
    self.main_page_guid = target.guid
  end
  if target ~= nil and target.full_class_name == quick_plant_page_cls then
    self.quick_plant_page_guid = target.guid
  end
  return target.guid, target
end

function M:_safe_check(class_name)
  if not self._is_init then
    Logger.LogError("UIManager safe_check: 尚未初始化成功")
    return false
  end
  if type(class_name) ~= "string" then
    Logger.LogError("UIManager safe_check: class_name传入类型不是string")
    return false
  end
  return true
end

function M:_create_window_if_need(class_name, extra_data)
  local is_new_create = false
  local target = self:get_window_by_class(class_name)
  if not target then
    target = G.New(class_name)
    target.guid = create_guid()
    target:init()
    target.full_class_name = class_name
    target.full_class_name_hash = CsUIUtil.GetHashCode(class_name)
    target.parent_trans = self:_try_get_order_trans(target.config)
    target.ui_scene_root = self._ui_scene_root
    self._windows[target.guid] = target
    if target.config.is_singleton then
      self._singleton_windows[class_name] = target
    end
    is_new_create = true
    target:init_state_machine(true)
  end
  target:set_extra_data(extra_data)
  return target, is_new_create
end

function M:_try_get_order_trans(config)
  local order_trans = self._layers[config.type].order_trans[config.order_in_layer]
  if is_null(order_trans) then
    order_trans = UIUtil.find_trans(self._layers[config.type].trans, "order_trans_" .. config.order_in_layer)
    if is_null(order_trans) then
      order_trans = GameObject.Instantiate(self._order_trans_temp.gameObject)
      order_trans.name = "order_trans_" .. config.order_in_layer
      order_trans = order_trans.transform
      order_trans:SetParent(self._layers[config.type].trans)
      UIUtil.set_active(order_trans, true)
    end
    order_trans = UIUtil.find_cmpt(order_trans, nil, typeof(RectTransform))
    UIUtil.reset_trans_pos(order_trans)
    order_trans:SetAnchorMin(0, 0)
    order_trans:SetAnchorMax(1, 1)
    local index = 0
    for k, _ in pairs(self._layers[config.type].order_trans) do
      if k < config.order_in_layer then
        index = index + 1
      end
    end
    order_trans:SetSiblingIndex(index)
    self._layers[config.type].order_trans[config.order_in_layer] = order_trans
  end
  return order_trans
end

function M:_lock_input_on_switch(target, active)
  if not self:need_in_input_action_stack(target.config) then
    return
  end
  if not target:check_active_lock(active) then
    return
  end
  local state_machine = target._state_machine
  if state_machine == nil or state_machine._target_state == nil then
    return
  end
  InputManagerIns:lock_input_frames(input_lock_from.UIOpenAndClose, Config.ui_open_close_lock_frames, ui_open_close_lock_whitelist, target.config.mask_type)
end

function M:_set_window_active(target, active, trigger_by_stack)
  trigger_by_stack = trigger_by_stack or false
  if active then
    self:_check_scene_layer_config(target)
    Logger.Log(target.full_class_name .. "_set_window_active true")
    self._cur_show_windows[target.guid] = target
    target:change_state(EUIState.Show)
    target:refresh_ui_state()
    self:_lock_input_on_switch(target, true)
    self:_check_3c_lock(target)
  else
    Logger.Log(target.full_class_name .. "_set_window_active false | " .. tostring(self._cur_show_windows[target.guid]))
    if self._cur_show_windows[target.guid] then
      self._cur_show_windows[target.guid] = nil
    end
    if trigger_by_stack then
      target:change_state(EUIState.Hide)
    else
      target:change_state(EUIState.Close, false, true)
      self:_check_3c_unlock(target)
    end
    target:refresh_ui_state()
    self:_lock_input_on_switch(target, false)
  end
end

function M:_check_ui_stack(target)
  if target.config.type == EUIType.Page then
    self:_close_dialogs_above_page(target)
    self:_hide_top_page(target)
  end
  if self:_need_in_stack(target.config.type) then
    local index_in_stack = self:_find_stack_index(target)
    if index_in_stack == nil then
      table.insert(self._window_stack, target)
    elseif index_in_stack ~= #self._window_stack then
      table.remove(self._window_stack, index_in_stack)
      table.insert(self._window_stack, target)
      if not_null(target.trans) then
        target.trans:SetAsLastSibling()
      end
      Logger.Log(target.__cname .. " 已在UI栈中，提升至栈顶")
    end
  elseif not self._window_not_in_stack[target.guid] then
    self._window_not_in_stack[target.guid] = target
  end
  if self:need_in_input_action_stack(target.config) then
    self:_remove_input_stack(target)
    table.insert(self._window_input_action_stack[target.config.input_stack_level], target)
    self:_refresh_controller_ui_cfg()
  end
end

function M:_show_top_page()
  local peak_windows = self:_get_peak_windows()
  for i, v in pairs(peak_windows) do
    self:_set_window_active(v, true, true)
  end
end

function M:_hide_top_page(new_top_target)
  local peak_windows = self:_get_peak_windows()
  for i, v in pairs(peak_windows) do
    if v.guid ~= new_top_target.guid then
      if new_top_target.config.wait_previous_window_hide_until_show then
        self:_register_window_wait(v, new_top_target, EUIState.Show, false)
        self:_set_window_active(v, false, true)
      else
        self:_set_window_active(v, false, true)
      end
    end
  end
end

function M:_need_in_stack(ui_type)
  if ui_type == EUIType.Page or ui_type == EUIType.Dialog then
    return true
  end
  return false
end

function M:need_in_input_action_stack(config)
  local ui_type = config.type
  local handle_input = config.handle_input
  if ui_type == EUIType.Page or ui_type == EUIType.Dialog or handle_input then
    return true
  end
  return false
end

function M:_get_peak_windows()
  local result = {}
  for i = #self._window_stack, 1, -1 do
    table.insert(result, self._window_stack[i])
    if self._window_stack[i].config.type == EUIType.Page then
      break
    end
  end
  return result
end

function M:_find_stack_index(target)
  local stack = self._window_stack
  if stack == nil then
    return nil
  end
  for i = 1, #stack do
    if stack[i].guid == target.guid then
      return i
    end
  end
  return nil
end

function M:_close_dialogs_above_page(page_window)
  local index_in_stack = self:_find_stack_index(page_window)
  if index_in_stack == nil then
    return
  end
  local dialogs_to_close = {}
  for i = index_in_stack + 1, #self._window_stack do
    local window = self._window_stack[i]
    if window.config.type == EUIType.Page then
      break
    end
    if window.config.type == EUIType.Dialog then
      table.insert(dialogs_to_close, window)
    end
  end
  for _, dialog in ipairs(dialogs_to_close) do
    Logger.Log("[UIManager] close_dialog_above_page: page=" .. page_window.full_class_name .. " dialog=" .. dialog.full_class_name)
    dialog:close_self()
  end
end

function M:_resolve_page_window(page, caller_name)
  local page_window = page
  if type(page) == "string" then
    page_window = self:get_windows_by_guid(page)
  end
  if page_window == nil or page_window.config == nil then
    Logger.LogError("UIManager " .. caller_name .. ": 目标Page不存在 " .. tostring(page))
    return nil
  end
  if page_window.config.type ~= EUIType.Page then
    Logger.LogError("UIManager " .. caller_name .. ": 目标不是Page " .. tostring(page_window.full_class_name))
    return nil
  end
  return page_window
end

function M:close_dialogs_above_page(page)
  local page_window = self:_resolve_page_window(page, "close_dialogs_above_page")
  if page_window == nil then
    return
  end
  self:_close_dialogs_above_page(page_window)
end

function M:close_page_with_dialogs_above(page)
  local page_window = self:_resolve_page_window(page, "close_page_with_dialogs_above")
  if page_window == nil then
    return
  end
  self:_close_dialogs_above_page(page_window)
  page_window:close_self()
end

function M:get_input_action_windows_stack()
  return self._window_input_action_stack
end

function M:is_in_stack(class_name)
  for k, v in pairs(self._window_stack) do
    if v.full_class_name == class_name then
      return v
    end
  end
  return nil
end

function M:set_touch_lock(is_lock, mask_type)
  if self._mask_info == nil then
    return
  end
  if not self._windows[self._mask_info.guid] then
    self._mask_info = self:pre_open("UI/Item/MaskInfo")
  end
  if is_lock then
    self._mask_info:set_extra_data(mask_type)
    if self._mask_info.game_obj ~= nil then
      self._mask_info._state_machine:set_state_machine_enable(false)
      self._mask_info.trans:SetAsLastSibling()
      self._mask_info:set_active(true, true)
      self._mask_info._state_machine:set_state_machine_enable(true)
    end
  elseif self._mask_info.game_obj ~= nil then
    self._mask_info._state_machine:set_state_machine_enable(false)
    self._mask_info:set_active(false, true)
    self._mask_info._state_machine:set_state_machine_enable(true)
  end
end

function M:_check_3c_lock(target)
  if target.config.input_lock_type ~= input_lock_type.none then
    InputManagerIns:lock_3C(target, target.config.input_lock_type)
  end
  return true
end

function M:_check_3c_unlock(target)
  if target.config.input_lock_type ~= input_lock_type.none then
    InputManagerIns:unlock_3C(target)
  end
end

function M:_reset_mask_texture_holder()
  self._mask_texture_min_holder = 3
end

function M:close(guid, dont_pop_stack)
  dont_pop_stack = dont_pop_stack or false
  local target = self._windows[guid]
  if not target then
    Logger.LogWarning("UIManager close: can not find guid = " .. guid)
    return
  end
  Logger.Log("UIManager close:" .. target.full_class_name)
  Profiler.BeginSample("LuaUI.Close.SetInactive")
  self:_set_window_active(target, false)
  Profiler.EndSample()
  Profiler.BeginSample("LuaUI.Close.InputStack")
  if self:need_in_input_action_stack(target.config) and #self._window_input_action_stack[target.config.input_stack_level] > 0 then
    self:_remove_input_stack(target)
  end
  Profiler.EndSample()
  Profiler.BeginSample("LuaUI.Close.StackAndShowTop")
  if self:_need_in_stack(target.config.type) then
    if 0 >= #self._window_stack then
      Profiler.EndSample()
      return
    end
    if target.config.type == EUIType.Page then
      local top_window = self._window_stack[#self._window_stack]
      if top_window == target and not dont_pop_stack then
        table.remove(self._window_stack)
        self:_show_top_page()
      else
        local is_topmost_page = true
        for i = #self._window_stack, 1, -1 do
          if self._window_stack[i] == target then
            table.remove(self._window_stack, i)
            break
          end
          if self._window_stack[i].config.type == EUIType.Page then
            is_topmost_page = false
          end
        end
        if is_topmost_page and not dont_pop_stack then
          self:_show_top_page()
        end
      end
    else
      for i = #self._window_stack, 1, -1 do
        if self._window_stack[i] == target then
          table.remove(self._window_stack, i)
          break
        end
      end
    end
  else
    self._window_not_in_stack[target.guid] = nil
  end
  Profiler.EndSample()
  Profiler.BeginSample("LuaUI.Close.DestroyWindow")
  if (not target.config.is_singleton or not GlobalVars.AlwaysCacheUI) and not target.config.is_always_cache then
    self:_inner_destroy_window(target)
  end
  Profiler.EndSample()
end

function M:close_all_stack_window_without_main_page()
  local window_stack_copy = {}
  table.merge(window_stack_copy, self._window_stack)
  for i = #window_stack_copy, 1, -1 do
    local win = window_stack_copy[i]
    if win.guid ~= self.main_page_guid and win.full_class_name ~= best_friend_boating_entrance_page_cls then
      win:on_before_close()
      self:close(win.guid, true)
    end
  end
  self:_show_top_page()
end

function M:close_all_stack_window()
  local window_stack_copy = {}
  table.merge(window_stack_copy, self._window_stack)
  for i = #window_stack_copy, 1, -1 do
    window_stack_copy[i]:on_before_close()
    self:close(window_stack_copy[i].guid, true)
  end
end

function M:destroy_window(guid)
  local target = self._windows[guid]
  if not target then
    Logger.LogError("UIManager destroy_window: illegal guid = " .. guid)
    return
  end
  if self.main_page_guid == guid then
    self.main_page_guid = 0
  end
  if self.quick_plant_page_guid == guid then
    self.quick_plant_page_guid = 0
  end
  self:_set_window_active(target, false)
  self:_inner_destroy_window(target)
end

function M:_inner_destroy_window(target)
  self:_check_3c_unlock(target)
  local index = -1
  for i, v in ipairs(self._window_stack) do
    if v.guid == target.guid then
      index = i
      break
    end
  end
  if index ~= -1 then
    table.remove(self._window_stack, index)
  end
  self:_remove_input_stack(target)
  self._window_not_in_stack[target.guid] = nil
  self._cur_show_windows[target.guid] = nil
  target:refresh_ui_state()
  self:_inner_delete(target)
end

function M:_inner_delete(instance)
  if instance.__ctype == ClassType.Instance then
    instance:change_state(EUIState.Release)
  end
end

function M:detach_window(target)
  self._windows[target.guid] = nil
  if self._singleton_windows[target.full_class_name] == target then
    self._singleton_windows[target.full_class_name] = nil
  end
end

function M:release_window(target)
  self:detach_window(target)
  self:_force_clear_ui_scene_owner(target.guid)
  self:cancel_window_wait(target.guid)
  if self._relogin_pending_guids and self._relogin_pending_guids[target.guid] then
    self._relogin_pending_guids[target.guid] = nil
    self._relogin_pending_count = self._relogin_pending_count - 1
    if self._relogin_pending_count == 0 then
      self._relogin_pending_guids = nil
      self._is_clearing_windows = false
      if self._clear_on_relogin_callback then
        self._clear_on_relogin_callback()
        self._clear_on_relogin_callback = nil
      end
    end
  end
  if self._back_home_pending_guids and self._back_home_pending_guids[target.guid] then
    self._back_home_pending_guids[target.guid] = nil
    self._back_home_pending_count = self._back_home_pending_count - 1
    if self._back_home_pending_count == 0 then
      self._back_home_pending_guids = nil
      self._is_clearing_windows = false
      if self._clear_on_back_home_callback then
        self._clear_on_back_home_callback()
        self._clear_on_back_home_callback = nil
      end
    end
  end
  if self._destroy_all_pending_guids and self._destroy_all_pending_guids[target.guid] then
    self._destroy_all_pending_guids[target.guid] = nil
    self._destroy_all_pending_count = self._destroy_all_pending_count - 1
    if self._destroy_all_pending_count == 0 then
      self._destroy_all_pending_guids = nil
      self._is_clearing_windows = false
      if self._destroy_all_callback then
        self._destroy_all_callback()
        self._destroy_all_callback = nil
      end
    end
  end
end

function M:is_top(guid)
  if guid and #self._window_stack > 0 then
    return guid == self._window_stack[#self._window_stack].guid
  end
  return false
end

function M:get_window_by_class(class_name)
  return self._singleton_windows[class_name]
end

function M:is_singleton_window_busy(class_name)
  return self:_is_window_busy(self:get_window_by_class(class_name))
end

function M:set_deferred_open_gate(gate)
  self._deferred_open_queue:set_gate(gate)
end

function M:clear_deferred_opens()
  self._deferred_open_queue:clear()
end

function M:get_deferred_open_count()
  return self._deferred_open_queue:get_count()
end

function M:is_window_busy_by_guid(guid)
  return self:_is_window_busy(self:get_windows_by_guid(guid))
end

function M:_is_window_busy(window)
  if window == nil then
    return false
  end
  if window._session_opened then
    return true
  end
  return window._state_machine ~= nil and window._state_machine._target_state ~= nil
end

function M:_check_scene_layer_config(target)
  local scene_windows = UISceneLayerConfig[target.config.prefab_path]
  if scene_windows then
    for _, window in pairs(self._window_not_in_stack) do
      if window.config and window.config.type == EUIType.Scene and window.__cname and window.__cname ~= "SceneUIManagerPage" then
        local should_show = scene_windows[window.config.prefab_path] or false
        if not_null(window.trans) and not window._is_play_anim then
          local cur_state = window._state_machine and window._state_machine._cur_state
          local is_stable_state = cur_state >= EUIState.Show or cur_state <= EUIState.Close
          if is_stable_state then
            self:_set_window_active(window, should_show)
          end
        end
      end
    end
    if scene_ui_manager and scene_ui_manager.apply_scene_visibility_config then
      scene_ui_manager:apply_scene_visibility_config(scene_windows)
    end
  end
  self._current_scene_layer_config = scene_windows
end

function M:is_show(class_name)
  for k, v in pairs(self._cur_show_windows) do
    if v.full_class_name == class_name then
      return v
    end
  end
  return nil
end

function M:is_show_by_hash(class_name_hash)
  for k, v in pairs(self._cur_show_windows) do
    if v.full_class_name_hash == class_name_hash then
      return v
    end
  end
  return nil
end

function M:is_show_by_guid(guid)
  for k, v in pairs(self._cur_show_windows) do
    if v.guid == guid then
      return v
    end
  end
  return nil
end

function M:is_active(class_name)
  for k, v in pairs(self._cur_show_windows) do
    if v.full_class_name == class_name and v.is_active then
      return v
    end
  end
  return nil
end

function M:_get_reload_windows_or_panel_id(cls_name, cls)
  local reload_id, panel_id
  for k, v in pairs(self._windows) do
    if v.full_class_name == cls_name then
      reload_id = k
      break
    elseif v.container then
      for kk, vv in pairs(v.container) do
        if cls.__cname == vv.__cname then
          reload_id = k
          panel_id = kk
          break
        end
      end
    end
  end
  return reload_id, panel_id
end

function M:reload_all_stack_window_until_find_page()
  local window_stack_copy = {}
  table.merge(window_stack_copy, self._window_stack)
  local first_page_index
  for i = #window_stack_copy, 1, -1 do
    if window_stack_copy[i].config.type == EUIType.Page then
      first_page_index = i
      break
    end
  end
  if first_page_index then
    for i = first_page_index, #window_stack_copy do
      self:reload_windows_class(window_stack_copy[i].full_class_name, window_stack_copy[i], true)
    end
  end
end

function M:reload_windows_class(cls_name, cls, force_show)
  local reload_id, panel_id = self:_get_reload_windows_or_panel_id(cls_name, cls)
  if reload_id then
    if panel_id == nil then
      local data = self._windows[reload_id]:get_extra_data()
      local is_show = false
      if self._cur_show_windows[reload_id] then
        is_show = true
      end
      self:destroy_window(reload_id)
      if is_show or force_show then
        self:open(cls_name, data)
      end
    else
      local data = self._windows[reload_id]:get_extra_data()
      local window_cls_name = self._windows[reload_id].full_class_name
      local is_show = false
      if self._cur_show_windows[reload_id] then
        is_show = true
      end
      self:destroy_window(reload_id)
      if is_show or force_show then
        self:open(window_cls_name, data)
      end
    end
  end
end

function M:get_windows_by_guid(guid)
  if string.is_valid(guid) and self._windows then
    return self._windows[guid]
  end
  return nil
end

function M:get_is_clearing()
  return self._is_clearing_windows
end

function M:destroy_all(callback)
  self._is_clearing_windows = true
  self._deferred_open_queue:clear()
  self._destroy_all_pending_guids = {}
  local destroy_windows = {}
  for _, v in pairs(self._windows) do
    if v then
      table.insert(destroy_windows, v)
      self._destroy_all_pending_guids[v.guid] = true
    end
  end
  local pending_count = #destroy_windows
  self._destroy_all_pending_count = pending_count
  self._destroy_all_callback = callback
  if pending_count == 0 then
    self._is_clearing_windows = false
    self._singleton_windows = {}
    self._window_stack = {}
    self:_init_window_input_action_stack()
    self._cur_show_windows = {}
    if callback then
      callback()
    end
    return
  end
  for _, v in ipairs(destroy_windows) do
    self:_inner_destroy_window(v)
  end
  self._singleton_windows = {}
  self._window_stack = {}
  self:_init_window_input_action_stack()
  self._cur_show_windows = {}
end

function M:clear_on_relogin(callback)
  self._is_clearing_windows = true
  self._deferred_open_queue:clear()
  self._relogin_pending_guids = {}
  local windows_to_destroy = {}
  for _, window in pairs(self._windows) do
    if window and window.config.destroy_when_clear_ui then
      table.insert(windows_to_destroy, window)
      self._relogin_pending_guids[window.guid] = true
    end
  end
  local pending_count = #windows_to_destroy
  self._relogin_pending_count = pending_count
  self._clear_on_relogin_callback = callback
  if pending_count == 0 then
    self._is_clearing_windows = false
    if callback then
      callback()
    end
    return
  end
  for _, window in ipairs(windows_to_destroy) do
    if window.clear_on_relogin then
      window:clear_on_relogin()
    end
    self:_inner_destroy_window(window, true)
    window.destroy_interruptible = false
  end
end

function M:clear_on_back_home(callback)
  self._is_clearing_windows = true
  self._deferred_open_queue:clear()
  self._back_home_pending_guids = {}
  local windows_to_destroy = {}
  for _, v in pairs(self._windows) do
    if v and v.config.destroy_when_clear_ui then
      table.insert(windows_to_destroy, v)
      self._back_home_pending_guids[v.guid] = true
    end
  end
  local pending_count = #windows_to_destroy
  self._back_home_pending_count = pending_count
  self._clear_on_back_home_callback = callback
  if pending_count == 0 then
    self._is_clearing_windows = false
    if callback then
      callback()
    end
    return
  end
  for _, v in pairs(self._windows) do
    if v and not v.config.destroy_when_clear_ui and v.clear_on_back_home then
      v:clear_on_back_home()
    end
  end
  for _, v in ipairs(windows_to_destroy) do
    self:_inner_destroy_window(v, true)
    v.destroy_interruptible = false
  end
end

function M:get_mask_instance()
  return self._mask_info
end

function M:on_level_prepare()
  for _, window in pairs(self._windows) do
    if not is_null(window.game_obj) then
      window:on_level_prepare()
    end
  end
end

function M:on_level_destroy()
  for _, window in pairs(self._windows) do
    if not is_null(window.game_obj) then
      window:on_level_destroy()
    end
  end
end

function M:check_adaptive()
  self:init_indent()
  for _, window in pairs(self._windows) do
    if not is_null(window.game_obj) then
      window:check_adaptive()
    end
  end
end

function M:set_init_bg_mask(active)
  if is_null(self._init_bg_mask_root) then
    return
  end
  UIUtil.set_active(self._init_bg_mask_root, active)
  if active then
    if CsUIUtil.InitBgMaskHandle == 0 then
      local _, handle = CsUIUtil.LoadPrefab(self._init_bg_mask_prefab_path, self._init_bg_mask_root, 0)
      CsUIUtil.InitBgMaskHandle = handle or 0
    end
  elseif CsUIUtil.InitBgMaskHandle ~= 0 then
    for i = self._init_bg_mask_root.childCount - 1, 0, -1 do
      UIUtil.destroy_go(self._init_bg_mask_root:GetChild(i).gameObject)
    end
    ResourcesUtil.DismissResource(CsUIUtil.InitBgMaskHandle)
    CsUIUtil.InitBgMaskHandle = 0
  end
end

function M:destroy(callback)
  self:set_init_bg_mask(true)
  self._clear_on_back_home_callback = nil
  self._back_home_pending_guids = nil
  self._clear_on_relogin_callback = nil
  self._relogin_pending_guids = nil
  self:destroy_all(function()
    self._is_init = false
    if not_null(self._culling_quad_fitter) then
      ResourcesUtil.DismissResource(self._culling_quad_fitter_handle)
      UIUtil.destroy_go(self._culling_quad_fitter.gameObject)
    end
    if callback then
      callback()
    end
  end)
end

function M:init_default_layout_version()
  local runtime_platform = ApplicationUtil.GetTargetPlatform()
  local fallback_layout_version
  if runtime_platform == CS.Proto.PlatformType.Android or runtime_platform == CS.Proto.PlatformType.Ios then
    fallback_layout_version = LayoutVersion.Mobile
  elseif runtime_platform == CS.Proto.PlatformType.Switch or runtime_platform == CS.Proto.PlatformType.Ps4 or runtime_platform == CS.Proto.PlatformType.Ps5 then
    fallback_layout_version = LayoutVersion.PS
  else
    fallback_layout_version = LayoutVersion.PC
  end
  self:change_layout_version(UIAdaptiveUtils.GetLayoutVersionByControlMode(fallback_layout_version), true)
  self:init_indent()
end

function M:change_layout_version(layout_version, force)
  if not (self._layout_version ~= layout_version or force) or is_null(self.canvas) then
    return
  end
  UIAdaptiveUtils.layoutVersion = layout_version
  self._layout_version = layout_version
  local size = self._canvas_sizes[self._layout_version]
  self:set_canvas_size(size.width, size.height)
  UIAdaptiveUtils.ApplyFix(self._ui_root, layout_version, self._ui_root_prefab_path)
end

function M:set_canvas_size(width, height)
  self.canvas:SetCanvasSize(width, height)
end

function M:get_canvas_size()
  return self.canvas:GetCanvasSize()
end

function M:get_canvas()
  return self.canvas:GetCanvas()
end

function M:get_layout_version()
  self._layout_version = UIAdaptiveUtils.layoutVersion
  return self._layout_version
end

function M:init_indent()
  local indent = self:get_indent()
  if indent == 0 or UIAdaptiveUtils.indentScreenWidth ~= Screen.width then
    if Screen.safeArea and Screen.safeArea.width then
      indent = math.max(0, (Screen.width - Screen.safeArea.width) / 2)
    else
      indent = 0
    end
    UIAdaptiveUtils.indentScreenWidth = Screen.width
  end
  self:set_indent(math.floor(indent))
end

function M:set_indent(indent)
  if is_null(self.canvas) then
    return
  end
  UIAdaptiveUtils.indent = indent
  self.canvas:RefreshIndent()
end

function M:get_indent()
  return UIAdaptiveUtils.indent
end

function M:_refresh_controller_ui_cfg()
  local found_page
  local stop_by_page = false
  for i = EUIInputStackLevel.high, EUIInputStackLevel.low do
    local stack = self._window_input_action_stack[i]
    if 0 < #stack then
      local cur_window
      for i = #stack, 1, -1 do
        cur_window = stack[i]
        if cur_window.config.player_ctrl_cfg then
          found_page = cur_window
          break
        end
        if cur_window.config.type == EUIType.Page then
          stop_by_page = true
          break
        end
      end
    end
    if stop_by_page or found_page ~= nil then
      break
    end
  end
  if found_page then
    player_controller:apply_player_ctrl_cfg(found_page, found_page.config.player_ctrl_cfg)
  else
    player_controller:apply_player_ctrl_cfg()
  end
end

function M:_remove_input_stack(target)
  local index = -1
  local is_top = false
  local stack = self._window_input_action_stack[target.config.input_stack_level]
  local count = #stack
  if count == 0 then
    return
  end
  for i = count, 1, -1 do
    is_top = i == count
    if stack[i].guid == target.guid then
      index = i
      break
    end
  end
  if index ~= -1 then
    table.remove(stack, index)
    if is_top then
      self:_refresh_controller_ui_cfg()
    end
  end
end

function M:is_main_page_on_enable()
  local main_page = self:is_show_by_guid(self.main_page_guid)
  if is_null(main_page) then
    return false
  end
  local entrance_panel = main_page:get_panel(MainPanelType.EntranceButton)
  if main_page and main_page._state_machine and main_page._state_machine._cur_state == EUIState.Show and entrance_panel and entrance_panel._state_machine._cur_state == EUIState.Show then
    return true
  end
  return false
end

function M:is_main_page_in_idle()
  local top_window = self:_find_first_stack_page()
  if top_window ~= nil and top_window.guid == self.main_page_guid and top_window._state_machine and top_window._state_machine._cur_state == EUIState.Show then
    return true
  end
  return false
end

function M:is_main_page_exist()
  local page = self:is_show_by_guid(self.main_page_guid)
  if page and page._state_machine and (page._state_machine._cur_state == EUIState.Show or page._state_machine._target_state == EUIState.Show) then
    return true
  end
  page = self:is_show_by_guid(self.quick_plant_page_guid)
  if page and page._state_machine and (page._state_machine._cur_state == EUIState.Show or page._state_machine._target_state == EUIState.Show) then
    return true
  end
  return false
end

function M:get_main_page_state()
  local main_page = self:is_show_by_guid(self.main_page_guid)
  local main_state_machine = main_page and main_page._state_machine
  local quick_plant_page = self:is_show_by_guid(self.quick_plant_page_guid)
  local quick_plant_state_machine = quick_plant_page and quick_plant_page._state_machine
  local is_quick_plant_page_show = quick_plant_state_machine and (quick_plant_state_machine._cur_state == EUIState.Show or quick_plant_state_machine._target_state == EUIState.Show) or false
  local is_exist = main_state_machine and (main_state_machine._cur_state == EUIState.Show or main_state_machine._target_state == EUIState.Show) or is_quick_plant_page_show
  local is_active = false
  if not is_null(main_page) and main_state_machine and main_state_machine._cur_state == EUIState.Show then
    local entrance_panel = main_page:get_panel(MainPanelType.EntranceButton)
    if entrance_panel and entrance_panel._state_machine and entrance_panel._state_machine._cur_state == EUIState.Show then
      is_active = true
    end
  end
  local is_idle = false
  local top_window = self:_find_first_stack_page()
  if top_window ~= nil and top_window.guid == self.main_page_guid and top_window._state_machine and top_window._state_machine._cur_state == EUIState.Show and top_window._state_machine._cur_state_ready and not self:_has_blocking_ui_transition() then
    is_idle = true
  end
  return is_exist, is_idle, is_active, is_quick_plant_page_show
end

function M:_has_blocking_ui_transition()
  local count = self._running_state_machines_count
  if count == nil or count <= 0 then
    return false
  end
  for i = 1, count do
    local state_machine = self._running_state_machines[i]
    if state_machine ~= nil then
      local window = self._windows[state_machine._guid]
      if window ~= nil and window.guid ~= self.main_page_guid and window.config ~= nil and window.config.input_penetrate == false and self:need_in_input_action_stack(window.config) then
        return true
      end
    end
  end
  return false
end

function M:_find_first_stack_page()
  for i = EUIInputStackLevel.high, EUIInputStackLevel.low do
    local stack = self._window_input_action_stack[i]
    if stack and 0 < #stack then
      local cur_window
      for i = #stack, 1, -1 do
        cur_window = stack[i]
        if cur_window and cur_window.config.input_penetrate == false then
          return cur_window
        end
      end
    end
  end
  return nil
end

function M:_init_window_input_action_stack()
  self._window_input_action_stack = {}
  self._window_input_action_stack[EUIInputStackLevel.high] = {}
  self._window_input_action_stack[EUIInputStackLevel.middle] = {}
  self._window_input_action_stack[EUIInputStackLevel.low] = {}
end

function M:debug_hide_all_except_top_layer()
  if self._debug_hidden_layers then
    Logger.LogWarning("[UIManager] debug_hide_all_except_top_layer: 已经处于调试隐藏状态，请先调用 debug_restore_hidden_windows")
    return
  end
  self._debug_hidden_layers = {}
  for ui_type, layer in pairs(self._layers) do
    if ui_type ~= EUIType.Top and not_null(layer.trans) then
      local go = layer.trans.gameObject
      if go.activeSelf then
        table.insert(self._debug_hidden_layers, layer)
        go:SetActive(false)
      end
    end
  end
  Logger.Log("[UIManager] debug_hide_all_except_top_layer: 隐藏了 " .. #self._debug_hidden_layers .. " 个Layer")
end

function M:debug_restore_hidden_windows()
  if not self._debug_hidden_layers then
    Logger.LogWarning("[UIManager] debug_restore_hidden_windows: 没有需要恢复的窗口")
    return
  end
  local count = #self._debug_hidden_layers
  for _, layer in ipairs(self._debug_hidden_layers) do
    if not_null(layer.trans) then
      layer.trans.gameObject:SetActive(true)
    end
  end
  self._debug_hidden_layers = nil
  Logger.Log("[UIManager] debug_restore_hidden_windows: 恢复了 " .. count .. " 个Layer")
end

function M:set_ui_culling(ui_trans, fix_scale, guid)
  if is_null(self._culling_quad_fitter) and not_null(ui_trans) then
    self._culling_quad_loading_guid = guid
    CsUIUtil.LoadPrefabAsync("UISceneObj/UICullingQuad.prefab", function(obj, handle)
      self._culling_quad_fitter = UIUtil.find_cmpt(obj.transform, nil, typeof(UIOcclusionQuadFitter))
      self._culling_quad_fitter_handle = handle
      if self._culling_quad_loading_guid ~= guid then
        return
      end
      self._culling_quad_loading_guid = nil
      self._culling_quad_fitter:FitToUI(ui_trans, self.ui_camera, fix_scale, guid)
    end, self._ui_scene_root)
  else
    if is_null(self._culling_quad_fitter) then
      if self._culling_quad_loading_guid == guid then
        self._culling_quad_loading_guid = nil
      end
      return
    end
    if is_null(ui_trans) then
      self._culling_quad_fitter:Reset(guid)
    else
      self._culling_quad_fitter:FitToUI(ui_trans, self.ui_camera, fix_scale, guid)
    end
  end
end

return M
