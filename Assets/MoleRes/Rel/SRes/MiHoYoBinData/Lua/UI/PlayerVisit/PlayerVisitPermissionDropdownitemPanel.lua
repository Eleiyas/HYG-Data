local M = G.Class("PlayerVisitPermissionDropdownitemPanel", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._permission_option_pools = {
    visit_permission_option_pool = {
      pool = {},
      active = {}
    }
  }
  self._id = 0
  self._cur_option_id = 0
  self._is_setting_value = false
  self._callback_bindded = false
end

function M:on_enable()
  base.on_enable(self)
  UIUtil.set_active(self._trans, false)
  self._index_to_ask_id = {}
  self._ask_id_to_index = {}
  self._is_setting_value = false
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.select_player_visit_permission, pack(self, self._on_select_player_visit_permission))
  self:add_evt_listener(EventID.OnPlayerVisitMainIslandPermission, pack(self, self._set_permission_info))
  self:add_lua_listener(lua_event_module.event_type.on_permission_type_change_ask_type, pack(self, self._refresh_dropdown_list))
  self:add_evt_listener(EventID.Tutorial.OnTutorialStart, function()
    if self.game_obj.activeInHierarchy then
      self:_refresh_tutorial_key()
    end
  end)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_callback(self._btn_temp, function()
  end)
end

function M:_add_ui_listener()
end

function M:set_info(name, id)
  if is_null(self._txt_name) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: _txt_name is null")
    return
  end
  if not is_null(name) then
    UIUtil.set_text(self._txt_name, name)
  end
  self._id = id
  self:_refresh_tutorial_key()
  if self._id == 4 then
    self._state_unlock:SetState(player_visit_module:is_upgrade_station() and 0 or 1)
  else
    self._state_unlock:SetState(0)
  end
end

function M:_refresh_tutorial_key()
  if self._id == 1 then
    self._tutorial_element:ActiveDynamicTutorialKey(TutorialUIKey.Online_StationAccessDropdown)
  elseif self._id == 2 then
    self._tutorial_element:ActiveDynamicTutorialKey(TutorialUIKey.Online_StationAsksAccessDropdown)
  elseif self._id == 4 then
    self._tutorial_element:ActiveDynamicTutorialKey(TutorialUIKey.Online_StationGiftDropdown)
  else
    self._tutorial_element:DeactiveDynamicTutorialKey()
  end
end

function M:refresh_permission_items(name, id)
  if is_null(self._txt_name) or is_null(self._dropdown) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: UI components are null")
    return
  end
  if not is_null(name) then
    UIUtil.set_text(self._txt_name, name)
  end
  self._id = id
  if is_null(player_visit_module) or is_null(player_visit_module.permission_info) or is_null(player_visit_module.permission_info[id]) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: permission_info is invalid")
    return
  end
  self._dropdown:ClearOptions()
  for _, option in pairs(player_visit_module.permission_info[id]) do
    if not is_null(option) then
      self:_add_drop_item(self._dropdown, option.permissiondes, option.permissiontype)
    end
  end
  self._dropdown:RefreshShownValue()
  self:_bindDropdownCallback()
end

function M:_refresh_dropdown()
  if is_null(self._dropdown) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: _dropdown is null")
    return
  end
  if is_null(player_visit_module) or is_null(player_visit_module.permission_info) or is_null(player_visit_module.permission_info[self._id]) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: permission_info is invalid")
    return
  end
  self._dropdown:ClearOptions()
  for _, option in pairs(player_visit_module.permission_info[self._id]) do
    if not is_null(option) then
      self:_add_drop_item(self._dropdown, option.permissiondes, option.permissiontype)
    end
  end
  self._dropdown:RefreshShownValue()
  self:_bindDropdownCallback()
end

function M:_bindDropdownCallback()
  if self._callback_bindded then
    return
  end
  self._callback_bindded = true
  self:bind_callback(self._dropdown, function(value)
    if self._is_setting_value then
      return
    end
    if self._id == 2 then
      local option_id = self._index_to_ask_id[value]
      if option_id then
        self:_on_select_player_visit_permission(self._id, option_id)
      end
    else
      self:_on_select_player_visit_permission(self._id, value)
    end
  end)
end

function M:_refresh_dropdown_list(options)
  if is_null(self._dropdown) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: _dropdown is null")
    return
  end
  if self._id ~= 2 then
    return
  end
  self._index_to_ask_id = {}
  self._ask_id_to_index = {}
  self._dropdown:ClearOptions()
  if not options or #options < 1 then
    self._canvas_group.alpha = 0.5
    self._dropdown.interactable = false
    return
  else
    UIUtil.set_active(self._trans, true)
    self._canvas_group.alpha = 1
    self._dropdown.interactable = true
  end
  for i = 0, #options do
    local option = options[i]
    if not is_null(option) then
      self:_add_drop_item(self._dropdown, option, i)
    end
  end
  self._is_setting_value = true
  if self._ask_id_to_index[self._cur_option_id] then
    self._dropdown.value = self._ask_id_to_index[self._cur_option_id]
    self._dropdown:RefreshShownValue()
  else
    player_visit_module.cur_permission_id[2] = 1
    self._cur_option_id = 1
    self._dropdown.value = self._ask_id_to_index[self._cur_option_id]
    self._dropdown:RefreshShownValue()
    CsPlayerVisitModuleUtil.SocialPlayerUpdateMainlandPermissionReq(tonumber(player_visit_module.cur_permission_id[1]), tonumber(player_visit_module.cur_permission_id[2]))
  end
  self._is_setting_value = false
end

function M:_add_drop_item(drop_down, item, id)
  if is_null(drop_down) or is_null(item) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: invalid drop_down or item")
    return
  end
  local drop_item = Dropdown.OptionData()
  drop_item.text = item
  drop_down.options:Add(drop_item)
  if self._id == 2 then
    self._index_to_ask_id[drop_down.options.Count - 1] = id
    self._ask_id_to_index[id] = drop_down.options.Count - 1
  end
end

function M:_on_select_player_visit_permission(permission_id, option_id, force)
  if is_null(self._dropdown) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: _dropdown is null")
    return
  end
  if is_null(player_visit_module) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: player_visit_module is null")
    return
  end
  if player_visit_module.cur_permission_id[permission_id] == option_id then
    return
  end
  local is_public = level_module:is_cur_public_scene()
  local visitor_info_list = dic_to_list_table(CsSocialModuleUtil.GetAllVisitorInfos())
  local count = table.count(visitor_info_list)
  if not is_public then
    local owner_uid = player_module:get_scene_owner_uid()
    for _, visitor_info in ipairs(visitor_info_list) do
      if visitor_info.VisitorUid == owner_uid then
        count = count - 1
      end
    end
  end
  if not force and permission_id == 1 and tonumber(option_id) == 2 and 0 < count then
    self._is_setting_value = true
    self._dropdown.value = player_visit_module.cur_permission_id[permission_id]
    self._dropdown:RefreshShownValue()
    self._is_setting_value = false
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("Station_Close_Tips1"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
    popup:set_callbacks(function()
      CsPlayerVisitModuleUtil.WorldTempCloseVisitReq(player_visit_module.world_temp_close_visit_reason.close_visit_permission, false)
      self:_on_select_player_visit_permission(1, 2, true)
    end)
    popup:show()
    return
  end
  self._id = permission_id
  self._cur_option_id = option_id
  player_visit_module.cur_permission_id[self._id] = option_id
  self._is_setting_value = true
  if self._id == 2 then
    if self._ask_id_to_index[option_id] then
      self._dropdown.value = self._ask_id_to_index[option_id]
    end
  else
    self._dropdown.value = option_id
  end
  self._dropdown:RefreshShownValue()
  self._is_setting_value = false
  if self._id == 3 then
    CsPlayerVisitModuleUtil.SocialPlayerSetVisitChatVisibilityTypeReq(tonumber(player_visit_module.cur_permission_id[3]))
  elseif self._id == 4 then
    CsMainLandStationModuleUtil.SetStationSouvenirPermission(tonumber(player_visit_module.cur_permission_id[4]))
  else
    CsPlayerVisitModuleUtil.SocialPlayerUpdateMainlandPermissionReq(tonumber(player_visit_module.cur_permission_id[1]), tonumber(player_visit_module.cur_permission_id[2]))
  end
  if self._id == 1 then
    EventCenter.Broadcast(EventID.OnPermissionTypeChangeAskType, player_visit_module.cur_permission_id[1])
  end
end

function M:_set_original_permission(option_id)
  if is_null(self._dropdown) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: _dropdown is null")
    return
  end
  if is_null(player_visit_module) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: player_visit_module is null")
    return
  end
  self._cur_option_id = option_id
  player_visit_module.cur_permission_id[self._id] = option_id
  self._is_setting_value = true
  if self._id == 2 then
    if self._ask_id_to_index[option_id] then
      self._dropdown.value = self._ask_id_to_index[option_id]
    end
  else
    self._dropdown.value = option_id
  end
  self._dropdown:RefreshShownValue()
  self._is_setting_value = false
end

function M:_set_permission_info(permission)
  if is_null(permission) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: permission is null")
    return
  end
  if is_null(player_visit_module) then
    Logger.LogWarning("PlayerVisitPermissionDropdownitemPanel: player_visit_module is null")
    return
  end
  self:_refresh_dropdown()
  self._canvas_group.alpha = 1
  self._dropdown.interactable = true
  local permission_type = permission.PermissionType
  local ask_type = permission.AskType
  local chat_type = CsPlayerVisitModuleUtil.GetVisitChatPermission()
  local gift_permission = CsMainLandStationModuleUtil.GetStationSouvenirPermissionType()
  if self._id == 2 then
    self:_set_original_permission(ask_type)
    local options = player_visit_module:get_permission_map_ask_type(permission_type)
    self:_refresh_dropdown_list(options)
    UIUtil.set_active(self._trans, true)
  elseif self._id == 3 then
    self:_set_original_permission(chat_type)
    UIUtil.set_active(self._trans, true)
  elseif self._id == 1 then
    self:_set_original_permission(permission_type)
    UIUtil.set_active(self._trans, true)
  elseif self._id == 4 then
    self:_set_original_permission(gift_permission)
    UIUtil.set_active(self._trans, true)
  end
end

return M
