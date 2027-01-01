fertilizer_blend_module = fertilizer_blend_module or {}

function fertilizer_blend_module:add_event()
  fertilizer_blend_module:remove_event()
  self._events = {}
  self._events[EventID.LuaOpenFertilizerBlendPage] = pack(self, fertilizer_blend_module.open_main_page)
  self._events[EventID.LuaOpenFertilizerBlendRewardDialog] = pack(self, fertilizer_blend_module.open_reward_dialog)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function fertilizer_blend_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function fertilizer_blend_module:open_main_page(guid)
  local state = fertilizer_blend_module:get_fertilizer_blend_state(guid)
  if state == fertilizer_blend_module.state.idle then
    self._selected_items = {}
    self._selected_order = {}
    self._elements = {}
    self._config_id_to_npk_cache = {}
    back_bag_module:open_packet_page({
      back_bag_module.bag_show_type.fertilizer_blend,
      back_bag_module.bag_main_type.normal,
      guid
    })
  elseif state == fertilizer_blend_module.state.working then
    local fertilizer_blend_info = EntityUtil.get_fertilizer_blend_info_by_guid(guid)
    local raw_items = list_to_table(fertilizer_blend_info.RawMaterials.RewardItemList)
    local item_map = {}
    for _, item_data in ipairs(raw_items) do
      if item_map[item_data.ItemConfigId] then
        item_map[item_data.ItemConfigId].num = item_map[item_data.ItemConfigId].num + item_data.Count
      else
        item_map[item_data.ItemConfigId] = {
          config_id = item_data.ItemConfigId,
          num = item_data.Count
        }
      end
    end
    local items = {}
    for _, item_data in pairs(item_map) do
      table.insert(items, item_data)
    end
    common_ui_module:show_item_common_confirm_dialog(UIUtil.get_text_by_id("FertilizerBlending_Tips_Remake_Title"), UIUtil.get_text_by_id("FertilizerBlending_Tips_Remake_Desc"), items, UIUtil.get_text_by_id("Common_No"), function()
      EventCenter.Broadcast(EventID.LuaAbortFertilizerBlendPageOpeningRequest)
    end, UIUtil.get_text_by_id("Common_Accept"), function()
      fertilizer_blend_module:cancel_fertilizer_blend(guid, function()
        fertilizer_blend_module:open_main_page(guid)
      end)
    end, true, function()
      EventCenter.Broadcast(EventID.LuaAbortFertilizerBlendPageOpeningRequest)
    end, true)
  elseif state == fertilizer_blend_module.state.finish then
    fertilizer_blend_module:take_fertilizer(guid)
    EventCenter.Broadcast(EventID.LuaAbortFertilizerBlendPageOpeningRequest)
  end
end

function fertilizer_blend_module:on_close_main_page()
  self._selected_items = nil
  self._selected_order = nil
  self._config_id_to_npk_cache = nil
  self._npk_cfgs = nil
  self._num_score_cfgs = nil
  self._num_score_map_cfgs = nil
  self._score_map_cache = nil
  self._score_map_level_max_bar = nil
end

function fertilizer_blend_module:open_reward_dialog(reward_list)
  if is_null(reward_list) then
    return
  end
  local rewards = array_to_table(reward_list)
  local items = {}
  for k, v in ipairs(rewards) do
    table.insert(items, {
      id = v.ItemConfigId,
      num = v.Count
    })
  end
  if 0 < #items then
    common_ui_module:show_reward_dialog(nil, nil, items)
  end
end

function fertilizer_blend_module:add_selected_item(config_id, stack_guid, selected_guids, num, is_single)
  if self._selected_items[stack_guid] == nil then
    self._selected_items[stack_guid] = {
      stack_guid = stack_guid,
      guids = selected_guids,
      config_id = config_id,
      num = num,
      is_single = is_single
    }
    table.insert(self._selected_order, stack_guid)
  else
    self._selected_items[stack_guid].num = num
    self._selected_items[stack_guid].guids = selected_guids
    self._selected_items[stack_guid].is_single = is_single
  end
end

function fertilizer_blend_module:remove_selected_item_by_stack_guid(stack_guid)
  if self._selected_items[stack_guid] ~= nil then
    self._selected_items[stack_guid] = nil
    for i = #self._selected_order, 1, -1 do
      if self._selected_order[i] == stack_guid then
        table.remove(self._selected_order, i)
        break
      end
    end
  end
end

function fertilizer_blend_module:has_selected_item(stack_guid)
  return self._selected_items[stack_guid] ~= nil
end

function fertilizer_blend_module:get_all_selected_items()
  return self._selected_items
end

function fertilizer_blend_module:get_selected_items_count()
  return table.count(self._selected_items)
end

function fertilizer_blend_module:get_total_selected_num()
  local total = 0
  for _, item_data in pairs(self._selected_items) do
    total = total + (item_data.num or 0)
  end
  return total
end

function fertilizer_blend_module:get_total_selected_num_exclude(exclude_stack_guid)
  local total = 0
  for stack_guid, item_data in pairs(self._selected_items) do
    if stack_guid ~= exclude_stack_guid then
      total = total + (item_data.num or 0)
    end
  end
  return total
end

function fertilizer_blend_module:is_total_num_reached_limit()
  return self:get_total_selected_num() >= fertilizer_blend_module.total_put_in_max_num
end

function fertilizer_blend_module:get_ordered_selected_items()
  local items = {}
  for _, stack_guid in ipairs(self._selected_order) do
    local item_data = self._selected_items[stack_guid]
    if item_data ~= nil then
      table.insert(items, item_data)
    end
  end
  return items
end

function fertilizer_blend_module:get_npk_values(config_id)
  if self._config_id_to_npk_cache[config_id] then
    return self._config_id_to_npk_cache[config_id].n, self._config_id_to_npk_cache[config_id].p, self._config_id_to_npk_cache[config_id].k
  end
  local cfg = item_module:get_cfg_by_id(config_id)
  local rank = cfg.rank
  local n, p, k = 0, 0, 0
  if self._npk_cfgs == nil then
    self._npk_cfgs = ExcelDataUtil.get_table(typeof(BFertilizerNPKCfg))
  end
  for _, cfg in pairs(self._npk_cfgs) do
    if cfg.matchparamlist then
      local matched = false
      local tags = lua_str_split(cfg.matchparamlist, ",")
      for _, t in ipairs(tags) do
        if TagUtil.config_has_tag_by_string(config_id, t) then
          matched = true
          break
        end
      end
      if matched then
        if cfg.rankednvaluelist then
          n = n + cfg:rankednvaluelist(rank)
        end
        if cfg.rankedpvaluelist then
          p = p + cfg:rankedpvaluelist(rank)
        end
        if cfg.rankedkvaluelist then
          k = k + cfg:rankedkvaluelist(rank)
        end
      end
    end
  end
  self._config_id_to_npk_cache[config_id] = {
    n = n,
    p = p,
    k = k
  }
  return n, p, k
end

function fertilizer_blend_module:refresh_elements_value()
  self._elements[self.element_type.nitrogen] = 0
  self._elements[self.element_type.phosphorus] = 0
  self._elements[self.element_type.kalium] = 0
  for _, item_data in pairs(self._selected_items) do
    local item_number = item_data.num or 0
    local n, p, k = self:get_npk_values(item_data.config_id)
    self._elements[self.element_type.nitrogen] = self._elements[self.element_type.nitrogen] + n * item_number
    self._elements[self.element_type.phosphorus] = self._elements[self.element_type.phosphorus] + p * item_number
    self._elements[self.element_type.kalium] = self._elements[self.element_type.kalium] + k * item_number
  end
end

function fertilizer_blend_module:get_element_value(type)
  return self._elements[type]
end

function fertilizer_blend_module:get_elements_max_limit()
  local elements_max_limit = {}
  elements_max_limit[self.element_type.nitrogen] = ExcelDataUtil.get_value(typeof(BPlayerCfg), 176).value
  elements_max_limit[self.element_type.phosphorus] = ExcelDataUtil.get_value(typeof(BPlayerCfg), 177).value
  elements_max_limit[self.element_type.kalium] = ExcelDataUtil.get_value(typeof(BPlayerCfg), 178).value
  return elements_max_limit
end

function fertilizer_blend_module:get_item_score(config_id)
  local item_score = 0
  if self._num_score_cfgs == nil then
    self._num_score_cfgs = ExcelDataUtil.get_table(typeof(BFertilizerNumScoreCfg))
  end
  local item_cfg = item_module:get_cfg_by_id(config_id)
  if not is_null(item_cfg) then
    local rank = item_cfg.rank or 0
    for _, score_cfg in pairs(self._num_score_cfgs) do
      if string.is_valid(score_cfg.tagname) and TagUtil.config_has_tag_by_string(config_id, score_cfg.tagname) and rank < score_cfg.rankscorelistLength then
        item_score = item_score + score_cfg:rankscorelist(rank)
      end
    end
  end
  return item_score
end

function fertilizer_blend_module:_ensure_score_map_cache()
  if self._score_map_cache ~= nil then
    return
  end
  local all_groups = dic_to_list_table(ExcelDataUtil.get_table(typeof(BFertilizerNumScoreMapCfg)))
  local sorted = {}
  for sb, cfg_list in pairs(all_groups) do
    local level_map = {}
    for _, cfg in ipairs(cfg_list) do
      if cfg.numrangeLength >= 2 then
        level_map[cfg.plantlevel] = {
          cfg:numrange(0),
          cfg:numrange(1)
        }
      end
    end
    table.insert(sorted, {scorebar = sb, level_map = level_map})
  end
  table.sort(sorted, function(a, b)
    return a.scorebar < b.scorebar
  end)
  local level_last_range = {}
  local level_max_bar = {}
  for _, entry in ipairs(sorted) do
    for lv, range in pairs(entry.level_map) do
      level_last_range[lv] = range
      level_max_bar[lv] = entry.scorebar
    end
    for lv, range in pairs(level_last_range) do
      if entry.level_map[lv] == nil then
        entry.level_map[lv] = range
      end
    end
  end
  table.sort(sorted, function(a, b)
    return a.scorebar > b.scorebar
  end)
  self._score_map_cache = sorted
  self._score_map_level_max_bar = level_max_bar
end

function fertilizer_blend_module:get_auto_put_in_num(config_id, max_num)
  local _, _, is_max, total_score, max_bar = self:get_preview_output_num()
  if max_bar == nil then
    return max_num
  end
  if is_max then
    return math.min(1, max_num)
  end
  local item_score = self:get_item_score(config_id)
  if item_score <= 0 then
    return max_num
  end
  local needed_num = math.max(1, math.floor((max_bar - total_score) / item_score) + 1)
  return math.min(max_num, needed_num)
end

function fertilizer_blend_module:get_preview_output_num()
  local total_score = 0
  for _, item_data in pairs(self._selected_items) do
    total_score = total_score + self:get_item_score(item_data.config_id) * (item_data.num or 0)
  end
  self:_ensure_score_map_cache()
  local growth_level = self:_get_score_map_plant_level(crop_growth_module:get_cur_level())
  if growth_level == nil then
    return 0, 0, false, total_score, nil
  end
  local max_bar = self._score_map_level_max_bar[growth_level]
  for _, entry in ipairs(self._score_map_cache) do
    if total_score > entry.scorebar then
      local range = entry.level_map[growth_level]
      if range ~= nil then
        local is_max = max_bar ~= nil and max_bar <= entry.scorebar
        return range[1], range[2], is_max, total_score, max_bar
      end
    end
  end
  return 0, 0, false, total_score, max_bar
end

function fertilizer_blend_module:_get_score_map_plant_level(growth_level)
  if growth_level == nil then
    return nil
  end
  local level_max_bar = self._score_map_level_max_bar
  if level_max_bar == nil then
    return nil
  end
  if level_max_bar[growth_level] ~= nil then
    return growth_level
  end
  local fallback
  for lv, _ in pairs(level_max_bar) do
    if lv <= growth_level and (fallback == nil or lv > fallback) then
      fallback = lv
    end
  end
  return fallback
end

function fertilizer_blend_module:start_fertilizer_blend(fertilizer_blend_guid, callback)
  if self._selected_items == nil or table.count(self._selected_items) == 0 then
    return
  end
  local guid_to_count = {}
  for _, item_data in pairs(self._selected_items) do
    if item_data.is_single then
      guid_to_count[item_data.guids[1]] = item_data.num
    else
      for _, guid in ipairs(item_data.guids) do
        guid_to_count[guid] = 1
      end
    end
  end
  CsFertilizerBlendModuleUtil.SendBlendFertilizerReq(fertilizer_blend_guid, guid_to_count, callback)
end

function fertilizer_blend_module:take_fertilizer(fertilizer_blend_guid, callback)
  CsFertilizerBlendModuleUtil.SendTakeBlendFertilizerReq(fertilizer_blend_guid, callback)
end

function fertilizer_blend_module:cancel_fertilizer_blend(fertilizer_blend_guid, callback)
  CsFertilizerBlendModuleUtil.SendCancelBlendFertilizerReq(fertilizer_blend_guid, callback)
end

function fertilizer_blend_module:get_fertilizer_blend_state(fertilizer_blend_guid)
  local fertilizer_blend_info = EntityUtil.get_fertilizer_blend_info_by_guid(fertilizer_blend_guid)
  if fertilizer_blend_info == nil then
    return fertilizer_blend_module.state.idle
  end
  local state = fertilizer_blend_module.state.idle
  if not_null(fertilizer_blend_info.Fertilizers) and not_null(fertilizer_blend_info.Fertilizers.RewardItemList) and fertilizer_blend_info.Fertilizers.RewardItemList.Count > 0 then
    state = fertilizer_blend_module.state.finish
  elseif 0 < fertilizer_blend_info.StartTimeSeconds then
    if 0 < fertilizer_blend_module:get_working_remain_time(fertilizer_blend_guid) then
      state = fertilizer_blend_module.state.working
    else
      state = fertilizer_blend_module.state.finish
    end
  end
  return state
end

function fertilizer_blend_module:get_working_remain_time(fertilizer_blend_guid)
  local fertilizer_blend_info = EntityUtil.get_fertilizer_blend_info_by_guid(fertilizer_blend_guid)
  if fertilizer_blend_info == nil then
    return 0
  end
  local total_seconds = fertilizer_blend_module:get_consuming_time_seconds(fertilizer_blend_info.OutputFertilizerNum)
  local elapsed = TimeUtil.ServerUtcTimeSeconds - fertilizer_blend_info.StartTimeSeconds
  local remain = total_seconds - elapsed
  if remain < 0 then
    remain = 0
  end
  return remain
end

return fertilizer_blend_module
