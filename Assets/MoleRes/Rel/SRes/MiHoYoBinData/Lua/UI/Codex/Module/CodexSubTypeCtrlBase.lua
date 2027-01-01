local M = G.Class("CodexSubTypeCtrlBase")

function M:__ctor()
  self.sub_type = nil
  self.sub_type_name = nil
  self._item_count = -1
  self._unlocked_item_count = -1
  self._item_id_to_data_tbl = nil
  self._item_id_to_seq_tbl = nil
  self._item_seq_to_id_tbl = nil
  self._package_data_list = nil
  self._sub_type_cfg = nil
  self._is_food_sub_type = nil
  self._group_counts = nil
  self._topic_levels = 0
  self._sort_mode = codex_module.CreatureSortMode.Default
  self._sort_order = codex_module.CreatureSortOrder.Ascending
  self._sort_cache = {}
end

function M:init(sub_type)
  self.sub_type = sub_type
  self:_init_sub_type_data()
  if self:_init_data_sequence() then
    self:_rebuild_sorted_sequence()
  else
    self:_init_group_counts()
  end
end

function M:__delete()
  self._item_id_to_data_tbl = {}
  self._package_data_list = nil
end

function M:update_sub_type_data()
  self:_init_sub_type_data()
  self._sort_cache = {}
  self:invalidate_counts()
  if self:_init_data_sequence() then
    self:_rebuild_sorted_sequence()
  else
    self:_init_group_counts()
  end
end

function M:invalidate_counts()
  self._unlocked_item_count = -1
  self._sort_cache[codex_module.CreatureSortMode.CollectTime] = nil
end

function M:get_topic_levels()
  if not self:is_topic_sub_type() then
    return 0
  end
  if 0 < self._topic_levels then
    return self._topic_levels
  end
  for _, data in pairs(self._item_id_to_data_tbl) do
    if not_null(data.ServerData.Topic) then
      self._topic_levels = math.max(self._topic_levels, data.ServerData.Topic.MedalList.Count)
    end
  end
  return self._topic_levels
end

function M:is_topic_sub_type()
  local data = self:get_data_by_sequence(1)
  return data and data.HasTopic or false
end

function M:get_unlocked_item_count()
  if self._unlocked_item_count ~= -1 then
    return self._unlocked_item_count
  end
  local count = 0
  local is_pkg_sub_type = codex_module:is_package_sub_type(self.sub_type)
  local is_food = self:_is_food_sub_type_cached()
  for _, data in pairs(self._item_id_to_data_tbl) do
    if is_pkg_sub_type then
      local suite = data.ServerData and data.ServerData.Suite or nil
      if not_null(suite) and 0 < suite.CompleteTime then
        count = count + 1
      end
    elseif not data.IsPackage then
      local is_collected
      if is_food then
        is_collected = data.IsCooked
      else
        is_collected = data.IsUnlocked
      end
      if is_collected then
        count = count + 1
      end
    end
  end
  self._unlocked_item_count = count
  return self._unlocked_item_count
end

function M:_is_food_sub_type_cached()
  if self._is_food_sub_type == nil then
    self._is_food_sub_type = codex_module:get_type_by_sub_type(self.sub_type) == CodexDataType.Food
  end
  return self._is_food_sub_type
end

function M:get_item_count()
  return self._item_count
end

function M:get_unlock_cfgs()
  local sub_type_cfg = self:get_sub_type_cfg()
  local sub_type_id = self.sub_type and self.sub_type or nil
  if sub_type_cfg and sub_type_cfg.subtype then
    sub_type_id = sub_type_cfg.subtype
  end
  if sub_type_id == nil then
    return nil
  end
  local unlock_cfgs = codex_module:get_sub_type_unlock_cfgs(sub_type_id)
  if is_null(unlock_cfgs) then
    return nil
  end
  local cfg_tbl = {}
  for level, cfg in pairs(unlock_cfgs) do
    cfg_tbl[level] = cfg
  end
  return cfg_tbl
end

function M:get_curr_level_cfg()
  local level = self:get_sub_type_level()
  local unlock_cfgs = self:get_unlock_cfgs()
  if unlock_cfgs == nil then
    return nil
  end
  return unlock_cfgs[level]
end

function M:get_sub_type_level()
  local unlocked_count = self:get_unlocked_item_count()
  local unlock_cfgs = self:get_unlock_cfgs()
  if is_null(unlock_cfgs) then
    return 0
  end
  local i = 1
  while unlock_cfgs[i] and unlocked_count >= unlock_cfgs[i].num do
    i = i + 1
  end
  return i - 1
end

function M:is_topic_unlocked()
  if codex_module:is_item_sub_type(self.sub_type) then
    return false
  end
  return self:get_sub_type_level() >= 2
end

function M:has_new_items()
  local is_package_sub_type = codex_module:is_package_sub_type(self.sub_type)
  for id, data in pairs(self._item_id_to_data_tbl) do
    if data.IsUnlocked and (is_package_sub_type or not data.IsPackage) and codex_module:is_new_item(id) then
      return true
    end
  end
  return false
end

function M:has_reward_items()
  if self:_has_package_reward() then
    return true
  end
  if self:_has_progress_reward() then
    return true
  end
  if self:_has_tag_num_reward() then
    return true
  end
  if self:get_sub_type_level() < 2 then
    return false
  end
  for id, data in pairs(self._item_id_to_data_tbl) do
    if data.IsUnlocked and codex_module:is_reward_item(id) then
      return true
    end
  end
  return false
end

function M:get_medal_statics()
  return self:_collect_medal_statics(false)
end

function M:get_highest_medal_statics()
  return self:_collect_medal_statics(true)
end

function M:_collect_medal_statics(highest_only)
  local statics = {}
  if not self:is_topic_sub_type() then
    return statics
  end
  local max_task_rank = self:get_topic_levels()
  for i = 1, max_task_rank do
    table.insert(statics, 0)
  end
  for id, _ in pairs(self._item_id_to_data_tbl) do
    local item_statics = codex_module:get_medal_statics_by_id(id)
    if item_statics ~= nil then
      for i = #item_statics, 1, -1 do
        if item_statics[i] and item_statics[i] == 1 then
          if i == #item_statics then
            statics[max_task_rank] = statics[max_task_rank] + 1
          else
            statics[i] = statics[i] + 1
          end
          if highest_only then
            break
          end
        end
      end
    end
  end
  return statics
end

function M:get_sub_type_info()
  local sub_type_cfg = self:get_sub_type_cfg()
  local type = codex_module:get_type_by_sub_type(self.sub_type)
  local type_name = codex_module:get_type_display_name(type) or sub_type_cfg and sub_type_cfg.name or ""
  local sub_type_info = {
    sub_type = self.sub_type,
    sub_type_name = sub_type_cfg and sub_type_cfg.subname or "",
    icon_path = sub_type_cfg and sub_type_cfg.icon or nil,
    priority = sub_type_cfg and sub_type_cfg.subtypedisplaypriority or 0,
    type_name = type_name,
    sub_type_id = sub_type_cfg and sub_type_cfg.subtype or self.sub_type and self.sub_type or 0,
    type_id = sub_type_cfg and sub_type_cfg.maintype or 0
  }
  return sub_type_info
end

function M:get_data_by_sequence(sequence)
  if sequence <= 0 or sequence > self._item_count then
    return nil
  end
  return self._item_id_to_data_tbl[self._item_seq_to_id_tbl[sequence]]
end

function M:get_data_by_group_sequence(group_index, local_sequence)
  local global_index = 0
  local i = 1
  while group_index > i and i <= #self._group_counts do
    global_index = global_index + self._group_counts[i]
    i = i + 1
  end
  if i > #self._group_counts or local_sequence > self._group_counts[i] then
    return nil
  end
  global_index = global_index + local_sequence
  return self:get_data_by_sequence(global_index)
end

function M:get_prev_global_sequence(sequence)
  if type(sequence) ~= "number" then
    return 0
  end
  sequence = sequence - 1
  if sequence == 0 then
    sequence = self._item_count
  end
  return sequence
end

function M:get_next_global_sequence(sequence)
  if type(sequence) ~= "number" then
    return 0
  end
  sequence = sequence + 1
  if sequence == self._item_count then
    sequence = 1
  end
  return sequence
end

function M:get_prev_group_sequence(group_index, local_sequence)
  local_sequence = local_sequence - 1
  if local_sequence == 0 then
    group_index = group_index - 1
    if group_index < 1 then
      group_index = #self._group_counts
    end
    local_sequence = self._group_counts[group_index]
  end
  return group_index, local_sequence
end

function M:get_next_group_sequence(group_index, local_sequence)
  local_sequence = local_sequence + 1
  if local_sequence > self._group_counts[group_index] then
    group_index = group_index + 1
    if group_index > #self._group_counts then
      group_index = 1
    end
    local_sequence = 1
  end
  return group_index, local_sequence
end

function M:global_to_group_sequence(sequence)
  local group_counts = self._group_counts
  local i = 1
  while 0 < sequence - group_counts[i] do
    sequence = sequence - group_counts[i]
    i = i + 1
  end
  return i, sequence
end

function M:group_to_global_sequence(group_index, local_sequence)
  local global_index = 0
  for i = 1, group_index - 1 do
    global_index = global_index + self._group_counts[i]
  end
  return global_index + local_sequence
end

function M:get_global_sequence_by_id(id)
  local sequence = self._item_id_to_seq_tbl[id]
  return sequence or 0
end

function M:get_group_sequence_by_id(id)
  local global_seq = self:get_global_sequence_by_id(id)
  local group_index, group_seq = self:global_to_group_sequence(global_seq)
  if group_seq == 0 then
    return 0, 0
  else
    return group_index, group_seq
  end
end

function M:get_data_group_counts()
  return self._group_counts
end

function M:sort_data_by_sequence(data_list)
  table.sort(data_list, function(a, b)
    local seq_a = self._item_id_to_seq_tbl[a.CurrentServerData.Id]
    local seq_b = self._item_id_to_seq_tbl[b.CurrentServerData.Id]
    if seq_a and seq_b then
      return seq_a < seq_b
    elseif seq_a then
      return true
    else
      return false
    end
  end)
  return data_list
end

function M:_init_sub_type_data()
  if self.sub_type == nil then
    return false
  end
  local cs_sub_type_data = CsCodexModuleUtil.GetCodexDataDicBySubType(self.sub_type)
  self._item_id_to_data_tbl = dic_to_table(cs_sub_type_data)
  return true
end

function M:_init_data_sequence()
  if self._item_id_to_data_tbl ~= nil or self:_init_sub_type_data() then
    self._item_seq_to_id_tbl = {}
    self._item_id_to_seq_tbl = {}
    local count = 0
    local need_reindex = false
    local is_pkg_sub_type = codex_module:is_package_sub_type(self.sub_type)
    local package_list = {}
    for id, data in pairs(self._item_id_to_data_tbl) do
      local is_package = data.IsPackage
      if is_package then
        table.insert(package_list, data)
      end
      if is_pkg_sub_type or not is_package then
        local seq = data.Sequence
        if seq <= 0 or self._item_seq_to_id_tbl[seq] ~= nil then
          need_reindex = true
        end
        self._item_seq_to_id_tbl[seq] = id
        self._item_id_to_seq_tbl[id] = seq
        count = count + 1
      end
    end
    if need_reindex then
      local id_list = {}
      for id, _ in pairs(self._item_id_to_seq_tbl) do
        table.insert(id_list, id)
      end
      table.sort(id_list, self:_get_reindex_comparator())
      self._item_seq_to_id_tbl = {}
      self._item_id_to_seq_tbl = {}
      for idx, id in ipairs(id_list) do
        self._item_seq_to_id_tbl[idx] = id
        self._item_id_to_seq_tbl[id] = idx
      end
    end
    self._item_count = count
    self._package_data_list = package_list
    return true
  end
  return false
end

function M:_get_reindex_comparator()
  return function(a, b)
    return a < b
  end
end

function M:_init_group_counts()
  if self._item_count <= 0 then
    self._group_counts = {}
    return true
  end
  self._group_counts = {
    [1] = self._item_count
  }
  return true
end

function M:set_sort_mode(mode)
  self:set_sort_params(mode, nil)
end

function M:get_sort_mode()
  return self._sort_mode
end

function M:set_sort_order(order)
  self:set_sort_params(nil, order)
end

function M:get_sort_order()
  return self._sort_order
end

function M:set_display_sequence(ordered_ids)
  self._item_seq_to_id_tbl = {}
  self._item_id_to_seq_tbl = {}
  for seq, id in ipairs(ordered_ids) do
    self._item_seq_to_id_tbl[seq] = id
    self._item_id_to_seq_tbl[id] = seq
  end
  self._item_count = #ordered_ids
  self:_init_group_counts()
end

function M:set_sort_params(mode, order, force_rebuild)
  local mode_changed = mode ~= nil and mode ~= self._sort_mode
  local order_changed = order ~= nil and order ~= self._sort_order
  local sort_cache_missing = self._sort_cache[mode or self._sort_mode] == nil
  if not mode_changed and not order_changed and not force_rebuild and not sort_cache_missing then
    return
  end
  if mode ~= nil then
    self._sort_mode = mode
  end
  if order ~= nil then
    self._sort_order = order
  end
  self:_rebuild_sorted_sequence()
end

function M:_rebuild_sorted_sequence()
  local sort_mode = self._sort_mode
  local items = self._sort_cache[sort_mode]
  if not items then
    items = {}
    local is_pkg_sub_type = codex_module:is_package_sub_type(self.sub_type)
    for id, data in pairs(self._item_id_to_data_tbl) do
      if is_pkg_sub_type or not data.IsPackage then
        table.insert(items, {id = id, data = data})
      end
    end
    local SortMode = codex_module.CreatureSortMode
    if sort_mode == SortMode.Quality then
      table.sort(items, function(a, b)
        local rank_a = a.data.ItemCfg and a.data.ItemCfg.rank or 0
        local rank_b = b.data.ItemCfg and b.data.ItemCfg.rank or 0
        if rank_a ~= rank_b then
          return rank_a > rank_b
        end
        return a.data.IdCfg.id < b.data.IdCfg.id
      end)
    elseif sort_mode == SortMode.CollectTime then
      table.sort(items, function(a, b)
        local time_a = a.data.ServerData.UnlockTime or 0
        local time_b = b.data.ServerData.UnlockTime or 0
        local collected_a = 0 < time_a
        local collected_b = 0 < time_b
        if collected_a ~= collected_b then
          return collected_a
        end
        if collected_a and time_a ~= time_b then
          return time_a > time_b
        end
        return a.data.IdCfg.id < b.data.IdCfg.id
      end)
    else
      table.sort(items, function(a, b)
        local sea_a = codex_module:is_seasonal(a.data)
        local sea_b = codex_module:is_seasonal(b.data)
        if sea_a ~= sea_b then
          return sea_a
        end
        local seq_a = self._item_id_to_seq_tbl[a.id] or 0
        local seq_b = self._item_id_to_seq_tbl[b.id] or 0
        return seq_a < seq_b
      end)
    end
    self._sort_cache[sort_mode] = items
  end
  self._item_seq_to_id_tbl = {}
  self._item_id_to_seq_tbl = {}
  if self._sort_order == codex_module.CreatureSortOrder.Descending then
    local function append_reversed(first, last)
      for i = last, first, -1 do
        local seq = #self._item_seq_to_id_tbl + 1
        
        self._item_seq_to_id_tbl[seq] = items[i].id
        self._item_id_to_seq_tbl[items[i].id] = seq
      end
    end
    
    if sort_mode == codex_module.CreatureSortMode.CollectTime then
      local unlocked_count = 0
      for _, entry in ipairs(items) do
        if 0 >= (entry.data.ServerData.UnlockTime or 0) then
          break
        end
        unlocked_count = unlocked_count + 1
      end
      append_reversed(1, unlocked_count)
      append_reversed(unlocked_count + 1, #items)
    else
      append_reversed(1, #items)
    end
  else
    for seq, entry in ipairs(items) do
      self._item_seq_to_id_tbl[seq] = entry.id
      self._item_id_to_seq_tbl[entry.id] = seq
    end
  end
  self._item_count = #items
  self:_init_group_counts()
end

function M:_has_package_reward()
  local package_list = self._package_data_list
  if package_list == nil then
    return false
  end
  for i = 1, #package_list do
    local suite_data = package_list[i].ServerData.Suite
    if not_null(suite_data) and suite_data.CompleteTime > 0 and not suite_data.IsCompleteRewardTaken then
      return true
    end
  end
  return false
end

function M:_has_progress_reward()
  local unlock_cfgs = self:get_unlock_cfgs()
  if not unlock_cfgs then
    return false
  end
  local sub_type_cfg = self:get_sub_type_cfg()
  local sub_type_id = self.sub_type and self.sub_type or nil
  if sub_type_cfg and sub_type_cfg.subtype then
    sub_type_id = sub_type_cfg.subtype
  end
  if sub_type_id == nil then
    return false
  end
  local unlocked_count = self:get_unlocked_item_count()
  for _, cfg in ipairs(unlock_cfgs) do
    if unlocked_count >= cfg.num then
      local reward_data = CsCodexModuleUtil.GetSubTypeLevelRewardData(sub_type_id, cfg.level)
      if not_null(reward_data) and not reward_data.IsRewardsTaken then
        return true
      end
    end
  end
  return false
end

function M:_has_tag_num_reward()
  local sub_type_cfg = self:get_sub_type_cfg()
  if not sub_type_cfg then
    return false
  end
  local tag = sub_type_cfg.contenttag
  if not tag or tag == "" then
    local maintype = sub_type_cfg.maintype
    if maintype then
      tag = codex_module:get_main_tag(maintype)
    end
  end
  if not tag or tag == "" then
    return false
  end
  local cs_list = CsCodexModuleUtil.GetTagNumRewardListByTag(tag)
  if is_null(cs_list) then
    return false
  end
  for i = 0, cs_list.Count - 1 do
    local rd = cs_list[i]
    if rd.IsUnlocked and not rd.IsRewardTaken then
      return true
    end
  end
  return false
end

function M:get_sub_type_cfg()
  if self._sub_type_cfg == nil then
    self._sub_type_cfg = codex_module:get_sub_type_cfg(self.sub_type) or false
  end
  return self._sub_type_cfg or nil
end

return M
