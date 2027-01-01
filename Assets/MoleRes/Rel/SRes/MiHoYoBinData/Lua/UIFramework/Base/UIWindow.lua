EUIType = {
  Scene = 2,
  BackgroundBoard = 3,
  Page = 4,
  Dialog = 5,
  Info = 6,
  Tip = 7,
  Top = 8
}
EUIMask = {
  None = 1,
  BlackScreen = 2,
  ScreenCapture = 3
}
EUIInputStackLevel = {
  high = 1,
  middle = 2,
  low = 3
}
local M = G.Class("UIWindow", G.UIPanel)
local base = G.UIPanel

function M:__ctor()
  self.config = {
    prefab_path = "",
    scene_prefab_path = "",
    env_profile_path = "",
    type = EUIType.Page,
    order_in_layer = 0,
    mask_type = EUIMask.None,
    is_singleton = true,
    is_always_cache = false,
    input_penetrate = false,
    input_stack_level = EUIInputStackLevel.low,
    player_ctrl_cfg = nil,
    input_lock_type = input_lock_type.none,
    destroy_when_clear_ui = true,
    input_action_cfg = {use_penetrating_actions = false, penetrating_actions = nil},
    ability_name = "",
    auto_ability = true,
    wait_previous_window_hide_until_show = false,
    enable_ui_state = nil
  }
  self.full_class_name = nil
  self.full_class_name_hash = nil
  self.class_name = self.__cname
  self.ui_scene_root = nil
  self.ui_scene_obj = nil
  self._input_actions_dirty = false
  self._open_sfx_list = nil
  self._close_sfx_list = nil
  self._audio_page_style = 0
  self._sfx_init = false
  self._page_audio = nil
  self._bgm_handle = 0
  self._mask_info = UIManagerInstance:get_mask_instance()
  self._ui_state_entered = false
  self._ui_state_tag = nil
  self._is_prepare_failed = false
end

function M:on_prepare()
  base.on_prepare(self)
  if string.is_valid(self.config.scene_prefab_path) then
    self._prepare_loading_count = self._prepare_loading_count + 1
    self:load_prefab_async(self.config.scene_prefab_path, function(go)
      local trans = go.transform
      trans:SetLocalPosition(0, 0, 0)
      self.ui_scene_obj = go
      self._prepare_loading_count = self._prepare_loading_count - 1
    end, self.ui_scene_root, false)
  end
end

function M:on_release()
  if self._ui_state_entered then
    Logger.LogWarning(string.format("[UIState] %s 释放时仍持有 UI 状态(未经过 UIManager 关闭), 在 on_release 兜底 exit", self.class_name))
    self:_exit_ui_state()
  end
  base.on_release(self)
  collectgarbage("collect")
end

function M:on_state_enter(state)
  if state == EUIState.Release then
    UIManagerInstance:release_window(self)
  elseif state == EUIState.Destroy then
    UIManagerInstance:detach_window(self)
  end
  base.on_state_enter(self, state)
end

function M:set_ui_culling(ui_trans, fix_scale)
  self._trans_ui_culling = ui_trans
  self._fix_scale_ui_culling = fix_scale
end

function M:on_open()
  base.on_open(self)
  self.trans:SetAsLastSibling()
end

function M:on_enable()
  base.on_enable(self)
  self:_enter_ui_scene()
  if self.config.player_ctrl_cfg then
    local camera_ctrl = self.config.player_ctrl_cfg.ctrl_cfg.camera
    InputManagerIns:set_mouse_active(not camera_ctrl)
  else
    InputManagerIns:set_mouse_active(true)
  end
  if self._mask_info ~= nil then
    self._mask_info:clear_mask_texture()
  end
  CsUIUtil.OnOpenLuaUI(self.class_name, true)
  self:refresh_ui_state()
  self:play_open_sfx()
  if self.config.type == EUIType.Page or self.config.type == EUIType.Tip then
    self:_set_audio_page_style()
  end
  if self.config.auto_ability and self:can_start_ability() then
    self:start_ability()
  end
  if ApplicationUtil.IsEnableGM() and self.full_class_name_hash then
    lua_event_module:send_event(lua_event_module.event_type.on_page_enable, self.full_class_name, self.full_class_name_hash)
  end
  if not CsTutorialManagerUtil.IsNull() and self.full_class_name_hash then
    CsTutorialManagerUtil.TriggerPageOpenTrackingNextFrame(self.full_class_name_hash)
  end
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
  if not_null(self._trans_ui_culling) then
    UIManagerInstance:set_ui_culling(self._trans_ui_culling, self._fix_scale_ui_culling, self.guid)
  end
end

function M:set_active(active, ignore_anim)
  base.set_active(self, active, ignore_anim)
  if not active then
    self:play_close_sfx()
    self:resume_page_bgm()
    if not_null(self._trans_ui_culling) then
      UIManagerInstance:set_ui_culling(nil, nil, self.guid)
    end
  else
    self:play_page_bgm()
  end
end

function M:_enter_ui_scene()
  if not is_null(self.ui_scene_obj) then
    UIManagerInstance:handoff_ui_scene_owner(self.guid)
    UIUtil.set_active(self.ui_scene_obj, true)
    CsUISceneManagerUtil.EnterUIScene(self.ui_scene_obj, self.config.env_profile_path)
    UIManagerInstance:set_ui_scene_owner(self.guid)
  end
end

function M:_exit_ui_scene()
  if not is_null(self.ui_scene_obj) then
    UIUtil.set_active(self.ui_scene_obj, false)
    if UIManagerInstance:is_ui_scene_owner(self.guid) then
      CsUISceneManagerUtil.ExitUIScene()
      UIManagerInstance:clear_ui_scene_owner(self.guid)
    end
  end
end

function M:bind_close_btn(btn_close, dont_bind_back_action)
  if is_null(btn_close) then
    return
  end
  self:bind_callback(btn_close, pack(self, self.close_self))
  if not dont_bind_back_action then
    self:bind_input_and_btn(ActionType.Act.Back, btn_close)
  end
end

function M:has_open_sfx()
  self:_init_page_audio()
  if is_null(self._page_audio) then
    return false
  end
  return self._open_sfx_list and self._open_sfx_list.Count and self._open_sfx_list.Count > 0
end

function M:has_page_bgm()
  self:_init_page_audio()
  if is_null(self._page_audio) then
    return false
  end
  return self._page_audio and self._page_audio:HasBGM()
end

function M:_init_page_audio()
  if is_null(self._page_audio) and not self._sfx_init then
    local page_audio_configs = CsAssetConfigManagerUtil.uiPageAudioConfig
    local prefab_name = self:_get_prefab_name()
    if page_audio_configs and string.is_valid(prefab_name) then
      self._page_audio = page_audio_configs:GetPageAudioConfig(prefab_name, false)
      if not is_null(self._page_audio) then
        self._open_sfx_list = self._page_audio.opens
        self._open_sfx_priority = self._page_audio.openPriority
        self._close_sfx_list = self._page_audio.closes
        self._close_sfx_priority = self._page_audio.closePriority
        self._audio_page_style = self._page_audio.pageStyle
      end
    end
  end
  self._sfx_init = true
end

function M:_get_prefab_name()
  if string.is_valid(self.config.prefab_path) then
    local strs = lua_str_split(self.config.prefab_path, "/")
    if 0 < #strs then
      return strs[#strs]
    end
  end
  return nil
end

function M:_set_audio_page_style()
  if WType.state.stategroup_ui_screenDucking and self._audio_page_style ~= 0 and self._audio_page_style ~= WType.state.stategroup_ui_screenDucking.None then
    AudioManagerIns:set_state(WType.state.stategroup_ui_screenDucking.GroupID, self._audio_page_style)
  end
end

function M:play_open_sfx()
  if self:has_open_sfx() then
    local iter = self._open_sfx_list:GetEnumerator()
    while iter:MoveNext() do
      if iter.Current ~= WType.event.None then
        AudioManagerIns:play_sfx(iter.Current, self._open_sfx_priority)
      end
    end
  end
end

function M:play_close_sfx()
  self:_init_page_audio()
  if not is_null(self._page_audio) and self._close_sfx_list and self._close_sfx_list.Count and self._close_sfx_list.Count > 0 then
    local iter = self._close_sfx_list:GetEnumerator()
    while iter:MoveNext() do
      if iter.Current ~= WType.event.None then
        AudioManagerIns:play_sfx(iter.Current, self._close_sfx_priority)
      end
    end
  end
end

function M:play_page_bgm()
  if not is_null(self._page_audio) and self._page_audio and self._page_audio:HasBGM() then
    self._bgm_handle = CsBGMManagerUtil.SetUIBGM(BGMLayer.UI, self._page_audio)
  end
end

function M:resume_page_bgm()
  if self:has_page_bgm() then
    CsBGMManagerUtil.ResumeBGM(self._bgm_handle)
    self._bgm_handle = 0
  end
end

function M:on_before_close()
end

function M:on_disable()
  base.on_disable(self)
  self:_exit_ui_scene()
  CsUIUtil.OnOpenLuaUI(self.class_name, false)
  self:refresh_ui_state()
  if self.config.input_lock_type ~= input_lock_type.none then
    InputManagerIns:unlock_3C(self)
  end
  if self.config.auto_ability then
    self:stop_ability()
  end
end

function M:on_level_prepare()
end

function M:on_level_destroy()
end

function M:close_self()
  self:on_before_close()
  UIManagerInstance:close(self.guid)
end

function M:add_panel(content, trans, extra_data, handle)
  local panel = base.add_panel(self, content, trans, extra_data, handle)
  self:set_dirty(panel)
  return panel
end

function M:remove_panel(instance)
  self:set_dirty(instance)
  base.remove_panel(self, instance)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:handle_input_action(action)
  if not action or action.handled then
    return
  end
  local modal_collector = self:_find_modal_collector()
  if modal_collector then
    modal_collector:Dispatch(action.type, action.event_type)
    action.handled = true
    return
  end
  base.handle_input_action(self, action)
end

function M:_find_modal_collector()
  if not_null(self._action_collector) and self._action_collector.HasModal then
    return self._action_collector
  end
  return self:_find_modal_in_container(self)
end

function M:_find_modal_in_container(node)
  if not node.container then
    return nil
  end
  for _, panel in pairs(node.container) do
    if panel.is_active and not_null(panel._action_collector) and panel._action_collector.HasModal then
      return panel._action_collector
    end
    local found = self:_find_modal_in_container(panel)
    if found then
      return found
    end
  end
  return nil
end

function M:handle_back(action)
  self:close_self()
  action.handled = true
end

function M:_collect_input_actions_recursive(node, out)
  if not node or not node.container then
    return
  end
  for _, panel in pairs(node.container) do
    if panel.input_actions then
      for id, val in pairs(panel.input_actions) do
        out[id] = val
      end
    end
    self:_collect_input_actions_recursive(panel, out)
  end
end

function M:get_all_input_actions()
  if self._input_actions_dirty then
    if self._aggregated_input_actions == nil then
      self._aggregated_input_actions = {}
    else
      table.clear(self._aggregated_input_actions)
    end
    for id, val in pairs(self.input_actions) do
      self._aggregated_input_actions[id] = val
    end
    self:_collect_input_actions_recursive(self, self._aggregated_input_actions)
    self:_collect_collector_actions(self, self._aggregated_input_actions)
    self._input_actions_dirty = false
  end
  return self._aggregated_input_actions or self.input_actions
end

function M:_collect_collector_actions(node, out)
  if not_null(node._action_collector) then
    local count, action_types, event_types = node._action_collector:GetActiveActionPairs()
    if 0 < count and action_types and event_types then
      for i = 0, count - 1 do
        local action_type = action_types[i]
        local event_type = event_types[i]
        local input_action = G.New(InputAction)
        input_action:init(action_type, event_type)
        if not out[input_action.id] then
          out[input_action.id] = input_action
        end
      end
    end
  end
  if node.container then
    for _, panel in pairs(node.container) do
      if panel.is_active then
        self:_collect_collector_actions(panel, out)
      end
    end
  end
end

function M:set_penetrate_actions(actions)
  if not self.config.input_action_cfg.penetrating_actions then
    self.config.input_action_cfg.penetrating_actions = {}
  else
    table.clear(self.config.input_action_cfg.penetrating_actions)
  end
  self.config.input_action_cfg.use_penetrating_actions = true
  if actions then
    for _, action in ipairs(actions) do
      if action and action ~= 0 then
        self.config.input_action_cfg.penetrating_actions[action] = 1
      end
    end
  end
end

function M:clear_penetrate_actions()
  self.config.input_action_cfg.use_penetrating_actions = false
  self.config.input_action_cfg.penetrating_actions = nil
end

function M:set_dirty(panel)
  self._input_actions_dirty = true
end

function M:check_3c_validate()
  return GameplayUtilities_Avatar.UIDefaultValidatePlayerStates()
end

function M:clear_on_relogin()
end

function M:is_ui_state_enabled()
  local enable = self.config.enable_ui_state
  if enable ~= nil then
    return enable == true
  end
  local ui_type = self.config.type
  if ui_type ~= EUIType.Page and ui_type ~= EUIType.Dialog then
    return false
  end
  return self.config.player_ctrl_cfg == nil
end

function M:is_ui_state_entered()
  return self._ui_state_entered == true
end

function M:refresh_ui_state()
  local need_ui_state = not self._is_prepare_failed and UIManagerInstance:is_show_by_guid(self.guid) ~= nil and self:is_ui_state_enabled()
  if need_ui_state then
    self:_enter_ui_state()
  else
    self:_exit_ui_state()
  end
end

function M:_enter_ui_state()
  if self._ui_state_entered then
    return
  end
  if not self:is_ui_state_enabled() then
    return
  end
  local cfg_tag = Lua3CUtil.get_ui_state_tag_by_window(self.class_name)
  local used_tag = Lua3CUtil.enter_ui_state(self.class_name, cfg_tag)
  if used_tag ~= nil then
    self._ui_state_entered = true
    self._ui_state_tag = used_tag
  end
end

function M:_exit_ui_state()
  if not self._ui_state_entered then
    return
  end
  local used_tag = self._ui_state_tag
  self._ui_state_entered = false
  self._ui_state_tag = nil
  Lua3CUtil.exit_ui_state(self.class_name, used_tag)
end

function M:on_prepare_failed(path)
  base.on_prepare_failed(self, path)
  self._is_prepare_failed = true
  Logger.LogWarning(string.format("[UIState] %s 准备阶段加载失败(%s), 释放 UI 状态标记和 3C 锁", self.class_name, tostring(path)))
  self:_exit_ui_state()
  if self.config.input_lock_type ~= input_lock_type.none then
    InputManagerIns:unlock_3C(self)
  end
end

function M:can_start_ability()
  return string.is_valid(self.config.ability_name)
end

function M:start_ability()
  if string.is_valid(self.config.ability_name) then
    EntityUtil.start_ui_ability(self.config.ability_name)
  end
end

function M:stop_ability()
  if string.is_valid(self.config.ability_name) then
    EntityUtil.stop_ui_ability(self.config.ability_name)
  end
end

function M:check_active_lock(is_active)
  return true
end

return M
