tutorial_module = tutorial_module or {}
tutorial_module.tutorial_handbook_type = {life_guide = 1, pop_up = 2}
local tutorial_group_reward_request_timeout_sec = 10

function tutorial_module:gen_all_tutorial()
  local tutorial_table = ExcelDataUtil.get_table(typeof(BTutorialHandbookCfg))
  for module_id, cfgs in pairs(dic_to_table(tutorial_table)) do
    local module_items = list_to_table(cfgs)
    for _, item in pairs(module_items) do
      if tutorial_module.all_tutorials[module_id] == nil then
        tutorial_module.all_tutorials[module_id] = {}
      end
      if tutorial_module.all_tutorials[module_id][item.tutorialgroupid] == nil then
        tutorial_module.all_tutorials[module_id][item.tutorialgroupid] = {}
      end
      table.insert(tutorial_module.all_tutorials[module_id][item.tutorialgroupid], item)
    end
  end
end

local function _platform_key(gid, tid)
  return gid * 10000 + tid
end

local _fallback_fields = {
  "tutorialcontent",
  "tutorialimage",
  "tutorialvideo"
}

function tutorial_module:_build_mobile_set(items)
  local mobile_set = {}
  local need = {}
  local need_count = 0
  for _, item in pairs(items) do
    if item.hardwareplatform == 2 then
      local key = _platform_key(item.tutorialgroupid, item.tutorialid)
      mobile_set[key] = true
      for _, f in ipairs(_fallback_fields) do
        if not string.is_valid(item[f]) then
          need[key] = true
          need_count = need_count + 1
          break
        end
      end
    end
  end
  local pc_fallback = {}
  if 0 < need_count then
    for _, item in pairs(items) do
      if item.hardwareplatform == 1 then
        local key = _platform_key(item.tutorialgroupid, item.tutorialid)
        if need[key] then
          pc_fallback[key] = {
            tutorialcontent = item.tutorialcontent,
            tutorialimage = item.tutorialimage,
            tutorialvideo = item.tutorialvideo
          }
          need_count = need_count - 1
          if need_count == 0 then
            break
          end
        end
      end
    end
  end
  return mobile_set, pc_fallback
end

function tutorial_module:_is_platform_match(item, mobile_set, hardware_id)
  local hp = item.hardwareplatform
  hardware_id = hardware_id or self.hardware_id
  if hp == hardware_id then
    return true
  end
  return hardware_id == 2 and hp == 1 and not mobile_set[_platform_key(item.tutorialgroupid, item.tutorialid)]
end

function tutorial_module:get_tutorial_field(item, field)
  local val = item[field]
  if string.is_valid(val) then
    return val
  end
  if self._pc_fallback_cache then
    local module_content = self._pc_fallback_cache[item.moduleid]
    if module_content then
      local fb = module_content[_platform_key(item.tutorialgroupid, item.tutorialid)]
      if fb then
        return fb[field]
      end
    end
  end
  return ""
end

function tutorial_module:_process_module_items(module_id, module_items, temp_mid, temp_gid, fill_finished)
  if table.count(module_items) > 0 then
    tutorial_module.tutorial_modules_info[module_id] = {
      modulename = module_items[1].modulename,
      moduleicon = module_items[1].moduleicon,
      moduledesc = module_items[1].moduledesc,
      id = module_id
    }
  end
  local group_id_to_item = {}
  local mobile_set, pc_fallback = self:_build_mobile_set(module_items)
  tutorial_module._pc_fallback_cache[module_id] = pc_fallback
  local ft = tutorial_module.finished_tutorials
  for _, item in pairs(module_items) do
    local gid = item.tutorialgroupid
    local tid = item.tutorialid
    if fill_finished and ft[module_id] and ft[module_id][gid] then
      ft[module_id][gid][tid] = tid
    end
    if self:_is_platform_match(item, mobile_set) then
      local ft_gid = ft[module_id] and ft[module_id][gid]
      local is_unlocked = ft_gid and ft_gid[tid] ~= nil
      local is_temp = temp_mid == module_id and temp_gid == gid
      if is_unlocked or is_temp then
        if group_id_to_item[gid] == nil then
          group_id_to_item[gid] = {}
        end
        table.insert(group_id_to_item[gid], item)
      end
    end
  end
  if table.count(group_id_to_item) > 0 then
    tutorial_module.tutorial_items_data[module_id] = group_id_to_item
  end
end

function tutorial_module:set_tutorial_data()
  self:pars_all_finished_tutorial(CsTutorialModuleUtil.GetAllTutorials())
  tutorial_module.tutorial_items_data = {}
  tutorial_module._pc_fallback_cache = {}
  local temp_mid = tutorial_module.temp_tutorial and tutorial_module.temp_tutorial.module_id or -1
  local temp_gid = tutorial_module.temp_tutorial and tutorial_module.temp_tutorial.group_id or -1
  local tutorial_table = ExcelDataUtil.get_table(typeof(BTutorialHandbookCfg))
  for module_id, cfgs in pairs(dic_to_table(tutorial_table)) do
    if tutorial_module.finished_tutorials[module_id] ~= nil or temp_mid == module_id then
      self:_process_module_items(module_id, list_to_table(cfgs), temp_mid, temp_gid, false)
    end
  end
end

function tutorial_module:_on_tutorial_history_data_updated()
  self:reset_hardware_info(InputManagerIns.is_touch() and 2 or 1)
  self:_notify_mobile_tutorial_red_point_refresh()
end

function tutorial_module:set_tutorial_data_with_param(finished_group)
  tutorial_module.finished_tutorials = finished_group
  tutorial_module.tutorial_content_to_ids = {}
  tutorial_module.tutorial_items_data = {}
  tutorial_module.tutorial_modules_info = {}
  tutorial_module._pc_fallback_cache = {}
  local tutorial_table = ExcelDataUtil.get_table(typeof(BTutorialHandbookCfg))
  for module_id, cfgs in pairs(dic_to_table(tutorial_table)) do
    if tutorial_module.finished_tutorials[module_id] ~= nil then
      self:_process_module_items(module_id, list_to_table(cfgs), -1, -1, true)
    end
  end
end

function tutorial_module._sort_by_sortid(a, b)
  local ref = tutorial_module._sort_ref
  local sa = ref[a][1].sortid or 0
  local sb = ref[b][1].sortid or 0
  if sa ~= sb then
    return sa < sb
  end
  return a < b
end

function tutorial_module._sort_by_module_and_sortid(a, b)
  local ref = tutorial_module._sort_ref
  local sa = ref[a][1].moduleid or 0
  local sb = ref[b][1].moduleid or 0
  if sa ~= sb then
    return sa < sb
  end
  sa = ref[a][1].sortid or 0
  sb = ref[b][1].sortid or 0
  if sa ~= sb then
    return sa < sb
  end
  return a < b
end

function tutorial_module:get_sorted_group_ids(tutorial_groups)
  local sorted = {}
  for group_id, _ in pairs(tutorial_groups) do
    table.insert(sorted, group_id)
  end
  tutorial_module._sort_ref = tutorial_groups
  table.sort(sorted, tutorial_module._sort_by_sortid)
  tutorial_module._sort_ref = nil
  return sorted
end

function tutorial_module:get_sorted_group_ids_with_red_point(tutorial_groups)
  local unrecorded = {}
  local recorded = {}
  for group_id, group_data in pairs(tutorial_groups) do
    local mid = group_data[1].moduleid
    local gid = group_data[1].tutorialgroupid
    if tutorial_module:is_tutorial_group_recorded(mid, gid) then
      table.insert(recorded, group_id)
    else
      table.insert(unrecorded, group_id)
    end
  end
  tutorial_module._sort_ref = tutorial_groups
  table.sort(unrecorded, tutorial_module._sort_by_module_and_sortid)
  table.sort(recorded, tutorial_module._sort_by_module_and_sortid)
  tutorial_module._sort_ref = nil
  local result = unrecorded
  for _, group_id in ipairs(recorded) do
    table.insert(result, group_id)
  end
  return result
end

function tutorial_module:reset_hardware_info(hardware_id)
  tutorial_module.hardware_id = hardware_id
  tutorial_module:set_tutorial_data()
end

function tutorial_module:pars_all_finished_tutorial(finished_tutorials)
  for module_id, group_tutorial in pairs(dic_to_table(finished_tutorials)) do
    local group_to_tutorial = {}
    for group_id, tutorials in pairs(dic_to_table(group_tutorial)) do
      local tutorial_table = {}
      for _, tutorial_id in pairs(list_to_table(tutorials)) do
        tutorial_table[tutorial_id] = tutorial_id
      end
      group_to_tutorial[group_id] = tutorial_table
    end
    if table.count(group_to_tutorial) > 0 then
      tutorial_module.finished_tutorials[module_id] = group_to_tutorial
    end
  end
  if tutorial_module.temp_tutorial ~= nil then
    local temp_module_id = tutorial_module.temp_tutorial.module_id
    local temp_group_id = tutorial_module.temp_tutorial.group_id
    if tutorial_module.finished_tutorials[temp_module_id] and tutorial_module.finished_tutorials[temp_module_id][temp_group_id] then
      tutorial_module.temp_tutorial = nil
    end
  end
end

function tutorial_module:is_tutorial_unlock(module_id, group_id)
  return tutorial_module.finished_tutorials[module_id] ~= nil and tutorial_module.finished_tutorials[module_id][group_id] ~= nil
end

function tutorial_module:init_highlight_color()
  local sheet = TMPSettings.defaultStyleSheet
  if is_null(sheet) then
    Logger.LogError("default TMP style sheet missing")
    return
  end
  local style = sheet:GetStyle("UI_Light_Yellow")
  if is_null(style) then
    Logger.LogError("style not found")
    return
  end
  tutorial_module.highlight_opening = style.styleOpeningDefinition
  tutorial_module.highlight_closing = style.styleClosingDefinition
end

function tutorial_module:_update_graph_ui_dynamic_key()
  self.ui_dynamic_ui_key = {}
  local key_data = CsTutorialManagerUtil.GetCurTutorialDynamicUIKey()
  if key_data then
    local key_tbl = list_to_table(key_data)
    for _, data in ipairs(key_tbl) do
      if data then
        if self.ui_dynamic_ui_key[data.type] == nil then
          self.ui_dynamic_ui_key[data.type] = {}
        end
        table.insert(self.ui_dynamic_ui_key[data.type], data)
      end
    end
  end
end

function tutorial_module:check_tutorial_dynamic_key(type, param)
  if self.ui_dynamic_ui_key and self.ui_dynamic_ui_key[type] then
    for _, data in ipairs(self.ui_dynamic_ui_key[type]) do
      if data.param and data.param == param then
        return data.uiKey
      end
    end
  end
  return nil
end

function tutorial_module:check_tutorial_dynamic_key_2(type, param1, param2)
  if self.ui_dynamic_ui_key and self.ui_dynamic_ui_key[type] then
    for _, data in ipairs(self.ui_dynamic_ui_key[type]) do
      if data.param and data.param == param1 and data.param2 and data.param2 == param2 then
        return data.uiKey
      end
    end
  end
  return nil
end

function tutorial_module:get_packet_tag()
  if self.ui_dynamic_ui_key and self.ui_dynamic_ui_key[GraphDynamicUIKeyType.PacketTag] then
    return self.ui_dynamic_ui_key[GraphDynamicUIKeyType.PacketTag]
  end
  return nil
end

function tutorial_module:has_any_red_point()
  for module_id, module_data in pairs(tutorial_module.tutorial_items_data) do
    if module_id ~= 0 then
      local record_count = 0
      for group_id, _ in pairs(module_data) do
        if tutorial_module:is_tutorial_group_recorded(module_id, group_id) or not tutorial_module:is_tutorial_unlock(module_id, group_id) then
          record_count = record_count + 1
        end
      end
      if record_count < table.count(module_data) then
        return true
      end
    end
  end
  return false
end

function tutorial_module:is_tutorial_group_recorded(module_id, group_id)
  local module_pending = self._tutorial_group_reward_pending and self._tutorial_group_reward_pending[module_id]
  return CsTutorialModuleUtil.IsTutorialGroupRewardTaken(module_id, group_id) or module_pending ~= nil and module_pending[group_id] ~= nil
end

function tutorial_module:_notify_mobile_tutorial_red_point_refresh()
  red_point_util:mark_mobile_red_point_state_dirty("tutorial")
  EventCenter.Broadcast(EventID.RefreshPhoneRed, nil)
end

function tutorial_module:_notify_tutorial_group_red_point_change(module_id, group_id)
  lua_event_module:send_event(lua_event_module.event_type.tutorial_module_red_point_change, module_id, group_id)
  self:_notify_mobile_tutorial_red_point_refresh()
end

function tutorial_module:_clear_tutorial_group_reward_pending(groups, session_id)
  local cleared = false
  for _, group in ipairs(groups or {}) do
    local module_pending = self._tutorial_group_reward_pending[group.module_id]
    if module_pending ~= nil and module_pending[group.group_id] == session_id then
      module_pending[group.group_id] = nil
      cleared = true
      self:_notify_tutorial_group_red_point_change(group.module_id, group.group_id)
    end
  end
  return cleared
end

function tutorial_module:_expire_tutorial_group_reward_request(request)
  local requests = self._tutorial_group_reward_requests
  if requests == nil or requests[request] == nil then
    return false
  end
  requests[request] = nil
  request.expired = true
  request.timeout_co = nil
  self:_clear_tutorial_group_reward_pending(request.groups, request.session_id)
  return true
end

function tutorial_module:_remove_tutorial_group_reward_request(request)
  local requests = self._tutorial_group_reward_requests
  if requests == nil or requests[request] == nil then
    return false
  end
  requests[request] = nil
  if request.timeout_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(request.timeout_co)
    request.timeout_co = nil
  end
  return true
end

function tutorial_module:_cancel_tutorial_group_reward_requests()
  local requests = self._tutorial_group_reward_requests
  self._tutorial_group_reward_requests = {}
  if requests == nil then
    return
  end
  for request, _ in pairs(requests) do
    request.cancelled = true
    if request.timeout_co ~= nil then
      CsCoroutineManagerUtil.StopCoroutine(request.timeout_co)
      request.timeout_co = nil
    end
  end
end

function tutorial_module:_track_tutorial_group_reward_request(groups, session_id)
  self._tutorial_group_reward_requests = self._tutorial_group_reward_requests or {}
  local request = {groups = groups, session_id = session_id}
  self._tutorial_group_reward_requests[request] = true
  request.timeout_co = CsCoroutineManagerUtil.Invoke(tutorial_group_reward_request_timeout_sec, function()
    self:_expire_tutorial_group_reward_request(request)
  end)
  return request
end

function tutorial_module:begin_tutorial_group_reward_session()
  self:cancel_tutorial_group_reward_session(false)
  self._tutorial_group_reward_session_active = true
  self._tutorial_group_reward_groups = {}
  self._tutorial_group_reward_pending = self._tutorial_group_reward_pending or {}
end

function tutorial_module:cancel_tutorial_group_reward_session(clear_pending)
  local session_id = self._tutorial_group_reward_session_id
  local groups = self._tutorial_group_reward_groups
  self._tutorial_group_reward_session_id = (self._tutorial_group_reward_session_id or 0) + 1
  self._tutorial_group_reward_session_active = false
  self._tutorial_group_reward_groups = {}
  if clear_pending then
    self:_cancel_tutorial_group_reward_requests()
    self._tutorial_group_reward_pending = {}
  else
    self._tutorial_group_reward_pending = self._tutorial_group_reward_pending or {}
    self:_clear_tutorial_group_reward_pending(groups, session_id)
  end
end

function tutorial_module:settle_tutorial_group_reward_session()
  if not self._tutorial_group_reward_session_active then
    return
  end
  self._tutorial_group_reward_session_active = false
  local session_id = self._tutorial_group_reward_session_id
  local groups = self._tutorial_group_reward_groups
  self._tutorial_group_reward_groups = {}
  if groups == nil or #groups == 0 then
    return
  end
  local module_ids = {}
  local group_ids = {}
  for _, group in ipairs(groups) do
    table.insert(module_ids, group.module_id)
    table.insert(group_ids, group.group_id)
  end
  local request = self:_track_tutorial_group_reward_request(groups, session_id)
  local is_sent = CsTutorialModuleUtil.TakeTutorialGroupRewardsReq(module_ids, group_ids, function(retcode)
    local is_current_request = self:_remove_tutorial_group_reward_request(request)
    local pending_cleared = self:_clear_tutorial_group_reward_pending(groups, session_id)
    if not is_current_request then
      if request.expired and not request.cancelled and retcode == 0 then
        for _, group in ipairs(groups) do
          self:_notify_tutorial_group_red_point_change(group.module_id, group.group_id)
        end
      end
      return
    end
    if retcode == 0 and not pending_cleared then
      for _, group in ipairs(groups) do
        self:_notify_tutorial_group_red_point_change(group.module_id, group.group_id)
      end
    end
  end)
  if not is_sent then
    self:_remove_tutorial_group_reward_request(request)
    self:_clear_tutorial_group_reward_pending(groups, session_id)
  end
end

function tutorial_module:queue_tutorial_group_reward(module_id, group_id)
  if not self._tutorial_group_reward_session_active or module_id == nil or module_id <= 0 or group_id == nil or group_id <= 0 or not self:is_tutorial_unlock(module_id, group_id) then
    return false
  end
  if self:is_tutorial_group_recorded(module_id, group_id) then
    return false
  end
  local module_pending = self._tutorial_group_reward_pending[module_id]
  if module_pending == nil then
    module_pending = {}
    self._tutorial_group_reward_pending[module_id] = module_pending
  end
  local session_id = self._tutorial_group_reward_session_id
  module_pending[group_id] = session_id
  table.insert(self._tutorial_group_reward_groups, {module_id = module_id, group_id = group_id})
  self:_notify_tutorial_group_red_point_change(module_id, group_id)
  return true
end

return tutorial_module
