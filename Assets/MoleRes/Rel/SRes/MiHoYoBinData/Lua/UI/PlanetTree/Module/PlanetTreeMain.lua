planet_tree_module = planet_tree_module or {}

function planet_tree_module:add_event()
  planet_tree_module:remove_event()
  self._events = {}
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function planet_tree_module:init_node_data()
  self._node_data_list = {}
  self._galaxy_type = CsGameplayUtilitiesGalaxyUtil.GetSelectedGalaxyType()
  local cfgs = self:get_planet_tree_cfgs()
  self._max_level = 0
  self._coin_item_ids = {}
  for level, cfg in ipairs(cfgs) do
    local node_ids
    if self._galaxy_type == 1 then
      node_ids = lua_str_split(cfg.nodelistforhexia, ",", true)
    elseif self._galaxy_type == 2 then
      node_ids = lua_str_split(cfg.nodelistfortafa, ",", true)
    end
    local node_data
    if node_ids ~= nil and 0 < #node_ids then
      if 1 < #node_ids then
        Logger.LogWarning("[PlanetTree] level " .. tostring(level) .. " has " .. tostring(#node_ids) .. " nodes, only the first one is used.")
      end
      local node_id = node_ids[1]
      local node_cfg = planet_tree_module:get_node_config(node_id)
      if node_cfg ~= nil then
        local unlock_cfg = lua_str_split(node_cfg.unlockitem, ":", true)
        local unlock_need_item = tonumber(unlock_cfg[1]) or 0
        local unlock_need_num = tonumber(unlock_cfg[2]) or 0
        if unlock_need_item ~= 0 then
          self._coin_item_ids[unlock_need_item] = true
        end
        local reward_item_id = 0
        local reward_item_num = 0
        if string.is_valid(cfg.upgradereward) then
          local reward_cfg = lua_str_split(cfg.upgradereward, ":", true)
          reward_item_id = tonumber(reward_cfg[1]) or 0
          reward_item_num = tonumber(reward_cfg[2]) or 0
        end
        local has_reward = reward_item_id ~= 0 and 0 < reward_item_num
        local node_type = node_cfg.nodetype
        local subtitle = node_cfg.subtitle
        local lock_sub_icon = node_cfg.locksubnodeicon
        local unlock_sub_icon = node_cfg.unlocksubnodeicon
        local has_sub_info = node_type == planet_tree_module.node_type.big and string.is_valid(subtitle) and string.is_valid(lock_sub_icon) and string.is_valid(unlock_sub_icon)
        node_data = {
          level = level,
          node_id = tonumber(node_id),
          node_type = node_type,
          has_sub_info = has_sub_info,
          subtitle = subtitle,
          lock_sub_icon = lock_sub_icon,
          unlock_sub_icon = unlock_sub_icon,
          sub_node_reward_num = node_cfg.subnodenum,
          node_name = node_cfg.nodename,
          node_reward_num = node_cfg.nodenum,
          preview_title = node_cfg.title,
          preview_desc = node_cfg.desc,
          preview_image = node_cfg.image,
          lock_icon = node_cfg.locknodeicon,
          unlock_icon = node_cfg.unlocknodeicon,
          video = node_cfg.video,
          unlock_need_item = unlock_need_item,
          unlock_need_num = unlock_need_num,
          reward_item_id = reward_item_id,
          reward_item_num = reward_item_num,
          has_reward = has_reward,
          state = planet_tree_module.node_state.lock,
          task_condition = self:_parse_unlock_tasks(node_cfg.unlocktasks)
        }
      end
    end
    self._node_data_list[level] = node_data
    self._max_level = level
  end
end

function planet_tree_module:get_all_node_data()
  return self._node_data_list
end

function planet_tree_module:get_node_data(level)
  return self._node_data_list[level]
end

function planet_tree_module:set_node_state(level, state)
  local node_data = self._node_data_list[level]
  if node_data == nil then
    return
  end
  node_data.state = state
end

function planet_tree_module:is_big_node(level)
  local node_data = self._node_data_list[level]
  if node_data == nil then
    return false
  end
  return node_data.node_type == planet_tree_module.node_type.big
end

function planet_tree_module:is_empty_node(level)
  local node_data = self._node_data_list[level]
  if node_data == nil then
    return false
  end
  return node_data.node_type == planet_tree_module.node_type.empty
end

function planet_tree_module:has_cut_scene(level)
  local cfg = self:get_plant_tree_cfg_by_level(level)
  if cfg == nil or cfg.cutscenemark == nil then
    return false
  end
  return cfg.cutscenemark == true or cfg.cutscenemark == 1
end

function planet_tree_module:need_play_branch_perf(level)
  if level == nil or level <= 0 then
    return false
  end
  return CsPlanetTreeModuleUtil.NeedPlayBranchPerf(level)
end

function planet_tree_module:get_all_luca_id()
  return self._coin_item_ids
end

function planet_tree_module:get_luca_slot_unlock_level(slot_index)
  if slot_index == nil or slot_index <= 0 then
    return 0
  end
  if self._luca_slot_unlock_levels == nil then
    local levels = {}
    for _, cfg in pairs(self:get_planet_tree_cfgs() or {}) do
      local level = cfg.id or 0
      for slot = 1, cfg.branch or 0 do
        if 0 < level and (levels[slot] == nil or level < levels[slot]) then
          levels[slot] = level
        end
      end
    end
    self._luca_slot_unlock_levels = levels
  end
  return self._luca_slot_unlock_levels[slot_index] or 0
end

function planet_tree_module:is_node_unlocked(level)
  local node_data = self:get_node_data(level)
  if node_data == nil then
    return false
  end
  local node_id = node_data.node_id or 0
  return CsPlanetTreeModuleUtil.IsNodeUnlocked(node_id, 0)
end

function planet_tree_module:submit_upgrade(level, callback)
  local node_data = self:get_node_data(level)
  if node_data == nil then
    if callback ~= nil then
      callback()
    end
    return
  end
  if not self:check_task_item(node_data) then
    if callback ~= nil then
      callback()
    end
    return
  end
  local node_id = node_data.node_id or 0
  if node_id == 0 then
    Logger.LogError("[PlanetTree] submit_upgrade: node_id is 0, level=" .. tostring(level))
    if callback ~= nil then
      callback()
    end
    return
  end
  CsPlanetTreeModuleUtil.SendUpgradeNodeReq(node_id, function()
    if callback ~= nil then
      callback()
    end
  end)
end

function planet_tree_module:mark_level_up_dialog_shown(level)
  red_point_module:record_with_id(red_point_module.red_point_type.planet_tree_level_up, level)
end

function planet_tree_module:show_level_up_dialog(level, return_to_page, play_complete_animation)
  local extra_data = {
    complete_level = level,
    return_to_page = return_to_page,
    play_complete_animation = play_complete_animation
  }
  if red_point_module:is_recorded_with_id(red_point_module.red_point_type.planet_tree_level_up, level) then
    planet_tree_module:return_from_level_up_dialog(extra_data)
    return
  end
  planet_tree_module:mark_level_up_dialog_shown(level)
  UIManagerInstance:open("UI/PlanetTree/PlanetTreeLevelUpDialog", extra_data)
end

function planet_tree_module:_wait_upgrade_cut_scene_end(on_end)
  self:_remove_upgrade_cut_scene_listener()
  self._upgrade_cut_scene_started = false
  self._upgrade_cut_scene_on_end = on_end
  self._upgrade_cut_scene_listener = pack(self, planet_tree_module._on_upgrade_cut_scene_show_changed)
  EventCenter.LuaAddListener(EventID.Performance.OnShowChanged, self._upgrade_cut_scene_listener)
end

function planet_tree_module:_on_upgrade_cut_scene_show_changed(is_show)
  if is_show then
    self._upgrade_cut_scene_started = true
    return
  end
  if not self._upgrade_cut_scene_started then
    return
  end
  local on_end = self._upgrade_cut_scene_on_end
  self:_remove_upgrade_cut_scene_listener()
  if on_end ~= nil then
    on_end()
  end
end

function planet_tree_module:_remove_upgrade_cut_scene_listener()
  local listener = self._upgrade_cut_scene_listener
  self._upgrade_cut_scene_listener = nil
  self._upgrade_cut_scene_started = false
  self._upgrade_cut_scene_on_end = nil
  if listener ~= nil then
    EventCenter.LuaRemoveListener(EventID.Performance.OnShowChanged, listener)
  end
end

function planet_tree_module:cancel_upgrade_cut_scene_wait()
  self:_remove_upgrade_cut_scene_listener()
end

function planet_tree_module:start_upgrade_flow(level, on_finish)
  if self:has_cut_scene(level) then
    self:_start_cut_scene_upgrade_flow(level, on_finish)
  else
    self:_start_page_upgrade_flow(level, on_finish)
  end
end

function planet_tree_module:_start_cut_scene_upgrade_flow(level, on_finish)
  EventCenter.Broadcast(EventID.OnPlanetTreeInteractionEnd, nil)
  self:_wait_upgrade_cut_scene_end(function()
    self:show_level_up_dialog(level, false, false)
  end)
  self:submit_upgrade(level, on_finish)
end

function planet_tree_module:_start_page_upgrade_flow(level, on_finish)
  self:submit_upgrade(level, function()
    self:show_level_up_dialog(level, true, not self:is_big_node(level))
    if on_finish ~= nil then
      on_finish()
    end
  end)
end

function planet_tree_module:return_from_level_up_dialog(extra_data)
  if extra_data == nil or not extra_data.return_to_page then
    return
  end
  UIManagerInstance:open("UI/PlanetTree/PlanetTreePage", {
    play_complete_animation = extra_data.play_complete_animation,
    complete_level = extra_data.complete_level
  })
end

function planet_tree_module:check_task_item(node_data)
  local item_cfg_id = node_data.unlock_need_item
  if item_cfg_id == 0 then
    return true
  end
  local item_num = back_bag_module:get_item_num(item_cfg_id)
  if item_num < node_data.unlock_need_num then
    return false
  end
  return true
end

function planet_tree_module:check_task_item_and_show_tip(level)
  local node_data = self:get_node_data(level)
  if node_data == nil or node_data.state ~= self.node_state.unlock then
    return false
  end
  if not self:check_task_item(node_data) then
    local item_cfg_id = node_data.unlock_need_item
    local item_cfg = item_module:get_cfg_by_id(item_cfg_id)
    UIUtil.show_tips_by_text_id("PlanetTree_Upgrade_Fail_Tip", item_cfg.name)
    return false
  end
  return true
end

function planet_tree_module:get_max_level()
  return self._max_level
end

function planet_tree_module:open_mission_jump_dialog(level)
  local node_data = self:get_node_data(level)
  if node_data == nil then
    return
  end
  local condition = node_data.task_condition
  if condition == nil or #condition == 0 then
    return
  end
  local task_ids = {}
  local seen = {}
  for _, group in ipairs(condition) do
    for _, task_id in ipairs(group) do
      if not seen[task_id] then
        seen[task_id] = true
        table.insert(task_ids, task_id)
      end
    end
  end
  if #task_ids == 0 then
    return
  end
  local is_or = 1 < #condition
  common_ui_module:show_mission_jump_dialog(task_ids, is_or)
end

function planet_tree_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function planet_tree_module:_parse_unlock_tasks(unlocktasks_str)
  local groups = {}
  if not string.is_valid(unlocktasks_str) then
    return groups
  end
  local is_or = string.find(unlocktasks_str, "|", 1, true) ~= nil
  local tag_strs = lua_str_split(unlocktasks_str, is_or and "|" or "&", true)
  local merged, seen = {}, {}
  for _, s in ipairs(tag_strs) do
    local tag_id = tonumber(s)
    if tag_id ~= nil and tag_id ~= 0 then
      local task_ids = self:get_task_ids_by_tag_id(tag_id) or {}
      if is_or then
        if 0 < #task_ids then
          table.insert(groups, task_ids)
        end
      else
        for _, task_id in ipairs(task_ids) do
          if not seen[task_id] then
            seen[task_id] = true
            table.insert(merged, task_id)
          end
        end
      end
    end
  end
  if not is_or and 0 < #merged then
    groups[1] = merged
  end
  return groups
end

return planet_tree_module
