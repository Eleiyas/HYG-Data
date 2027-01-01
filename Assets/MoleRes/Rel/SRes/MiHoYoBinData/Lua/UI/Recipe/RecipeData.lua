recipe_module = recipe_module or {}

function recipe_module:_init_all_recipe_data()
  self._all_recipe_data = {}
  self._all_has_recipe_group = {}
  for _, v in pairs(dic_to_table(CsRecipeManagerUtil.GetAllRecipeData())) do
    recipe_module:_add_recipe_data(v, true)
  end
  for group_id, cfg in pairs(dic_to_table(ExcelDataUtil.get_table(typeof(BDIYGroupCfg)))) do
    if CsTrackerModuleUtil.GetRecipeGroupConditionByTrackerId(cfg.trackerid) and is_null(self._all_has_recipe_group[group_id]) then
      self._all_has_recipe_group[group_id] = {}
    end
  end
  for _, v in pairs(self._all_has_recipe_group) do
    table.sort(v, function(a, b)
      if a.groupindex ~= b.groupindex then
        return a.groupindex < b.groupindex
      end
      return a.id < b.id
    end)
  end
end

function recipe_module:_show_learn_recipe_tips(tracker_id)
  tracker_id = tonumber(tracker_id)
  if tracker_id == nil or tracker_id == 0 then
    return
  end
  recipe_module:_init_recipe_tracker_data()
  local recipe_cfgs = self._tracker_id_map_cfg_id[tracker_id]
  local group_cfgs = self._tracker_id_map_cfg_group[tracker_id]
  if (recipe_cfgs == nil or table.count(recipe_cfgs) < 1) and (group_cfgs == nil or table.count(group_cfgs) < 1) then
    return
  end
  local tracker = CsTrackerModuleUtil.GetTrackerDataByCfgId(tracker_id)
  if is_null(tracker) or is_null(tracker.Condition) then
    return
  end
  local tracker_cfg = CsTrackerModuleUtil.GetTrackerCfgById(tracker_id)
  if is_null(tracker_cfg) then
    return
  end
  local target_count = list_to_table(tracker_cfg.goalprogresslist)[1] or 1
  local cond = CsConditionModuleUtil.GetConditionByGuid(tracker.Condition.Guid)
  if is_null(cond) or target_count > cond.TriggerCount then
    return
  end
  local unlearned_recipe_cfgs = recipe_module:_filter_unlearned_recipe_cfgs(recipe_cfgs)
  local pending_group_cfgs = table.shallow_copy(group_cfgs or {})
  if #unlearned_recipe_cfgs < 1 and #pending_group_cfgs < 1 then
    Logger.Log(string.format("[Recipe] tracker %d 关联的创想卡都已学会，不再弹学会提示", tracker_id))
    return
  end
  UIManagerInstance:open("UI/Recipe/LearnRecipeFinishTips", {
    tracker_id = tracker_id,
    recipe_cfgs = unlearned_recipe_cfgs,
    group_cfgs = pending_group_cfgs
  })
end

function recipe_module:_filter_unlearned_recipe_cfgs(recipe_cfgs)
  local result = {}
  if recipe_cfgs == nil then
    return result
  end
  for _, cfg in ipairs(recipe_cfgs) do
    if not recipe_module:recipe_is_learn(cfg.id) then
      table.insert(result, cfg)
    end
  end
  return result
end

function recipe_module:_init_recipe_tracker_data()
  if is_null(self._tracker_id_map_cfg_id) or table.count(self._tracker_id_map_cfg_id) == 0 then
    self._tracker_id_map_cfg_id = {}
    self._recipe_cfg = dic_to_table(ExcelDataUtil.get_table(typeof(BRecipeCfg))) or {}
    for _, cfg in pairs(self._recipe_cfg) do
      if not is_null(cfg.trackerid) and cfg.trackerid ~= 0 then
        if is_null(self._tracker_id_map_cfg_id[cfg.trackerid]) then
          self._tracker_id_map_cfg_id[cfg.trackerid] = {}
        end
        table.insert(self._tracker_id_map_cfg_id[cfg.trackerid], cfg)
      end
    end
  end
  if is_null(self._tracker_id_map_cfg_group) or table.count(self._tracker_id_map_cfg_group) == 0 then
    self._tracker_id_map_cfg_group = {}
    for _, cfg in pairs(dic_to_table(ExcelDataUtil.get_table(typeof(BDIYGroupCfg)))) do
      if not is_null(cfg.trackerid) and cfg.trackerid ~= 0 then
        if is_null(self._tracker_id_map_cfg_group[cfg.trackerid]) then
          self._tracker_id_map_cfg_group[cfg.trackerid] = {}
        end
        table.insert(self._tracker_id_map_cfg_group[cfg.trackerid], cfg)
      end
    end
  end
end

function recipe_module:_add_recipe_data(recipe_data, is_init)
  if is_null(recipe_data) then
    return
  end
  local is_new = self._all_recipe_data[recipe_data.RecipeId] == nil
  self._all_recipe_data[recipe_data.RecipeId] = recipe_data
  local cfg = recipe_module:get_recipe_cfg_by_id(recipe_data.RecipeId)
  local group_id = recipe_module:get_group_id_by_recipe_cfg(cfg)
  if 0 < group_id and self._all_has_recipe_group[group_id] == nil then
    self._all_has_recipe_group[group_id] = {}
  end
  if is_new then
    if 0 < group_id then
      table.insert(self._all_has_recipe_group[group_id], cfg)
    end
    recipe_module:_update_diy_ui_recipe_id_cache_on_add(recipe_data)
  else
    recipe_module:_update_diy_ui_recipe_id_cache_on_update(recipe_data)
  end
  if not is_init then
    if 0 < group_id then
      table.sort(self._all_has_recipe_group[group_id], function(a, b)
        if a.groupindex ~= b.groupindex then
          return a.groupindex < b.groupindex
        end
        return a.id < b.id
      end)
    end
    lua_event_module:send_event(lua_event_module.event_type.recipe_data_change, recipe_data.RecipeId)
  end
end

function recipe_module:_remove_recipe_data(recipe_id)
  if recipe_id == nil or recipe_id <= 0 then
    return
  end
  if self._all_recipe_data == nil then
    recipe_module:_init_all_recipe_data()
  end
  self._all_recipe_data[recipe_id] = nil
  local cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
  if not is_null(cfg) and self._all_has_recipe_group ~= nil then
    local group_list = self._all_has_recipe_group[recipe_module:get_group_id_by_recipe_cfg(cfg)]
    if group_list ~= nil then
      for i = #group_list, 1, -1 do
        if group_list[i] ~= nil and group_list[i].id == recipe_id then
          table.remove(group_list, i)
          break
        end
      end
    end
  end
  recipe_module:_update_diy_ui_recipe_id_cache_on_remove(recipe_id)
  lua_event_module:send_event(lua_event_module.event_type.recipe_data_change, recipe_id)
end

function recipe_module:get_all_recipe_data()
  if self._all_recipe_data == nil then
    recipe_module:_init_all_recipe_data()
  end
  return self._all_recipe_data
end

function recipe_module:get_recipe_data_by_id(recipe_id)
  if self._all_recipe_data == nil then
    recipe_module:_init_all_recipe_data()
  end
  if self._all_recipe_data[recipe_id] == nil then
    self._all_recipe_data[recipe_id] = CsRecipeManagerUtil.GetRecipeDataByCfgId(recipe_id)
  end
  return self._all_recipe_data[recipe_id]
end

function recipe_module:set_cur_recipe_id(recipe_id)
  self._cur_recipe_id = recipe_id
end

function recipe_module:get_cur_recipe_id()
  return self._cur_recipe_id
end

function recipe_module:set_cur_recipe_index(index)
  self._cur_recipe_index = index
end

function recipe_module:get_cur_recipe_index()
  return self._cur_recipe_index
end

function recipe_module:set_cur_show_recipe_ids(show_recipe_ids)
  self._cur_show_recipe_ids = show_recipe_ids
end

function recipe_module:get_cur_show_recipe_ids()
  return self._cur_show_recipe_ids
end

function recipe_module:recipe_is_learn(recipe_id)
  if recipe_id == nil then
    return
  end
  return CsRecipeManagerUtil.RecipeIsLearn(recipe_id)
end

function recipe_module:get_task_recipe_cfg(recipe_id)
  if recipe_id == nil or recipe_id <= 0 then
    return nil
  end
  if self._all_task_recipe_cfg == nil then
    recipe_module:_load_all_recipe_cfg()
  end
  return self._all_task_recipe_cfg[recipe_id]
end

function recipe_module:get_remain_make_count(recipe_id)
  local task_cfg = recipe_module:get_task_recipe_cfg(recipe_id)
  if task_cfg == nil or task_cfg.maxproduce == nil or task_cfg.maxproduce <= 0 then
    return nil
  end
  local recipe_data = recipe_module:get_recipe_data_by_id(recipe_id)
  local used = 0
  if not is_null(recipe_data) then
    used = recipe_data.UseTimes or 0
  end
  return math.max(0, task_cfg.maxproduce - used)
end

function recipe_module:check_can_make(recipe_id, recipe_cfg)
  recipe_cfg = recipe_cfg or recipe_module:get_recipe_cfg_by_id(recipe_id)
  if is_null(recipe_cfg) then
    return false
  end
  local remain = recipe_module:get_remain_make_count(recipe_id)
  if remain ~= nil and remain <= 0 then
    return false
  end
  local is_tag = recipe_cfg.recipetype == 1
  for i = 1, 5 do
    if is_tag then
      local need_tag = recipe_cfg["itemtag" .. i]
      local need_num = recipe_cfg["tagnum" .. i]
      if string.is_valid(need_tag) and need_num ~= nil and need_num ~= 0 and need_num > back_bag_module:get_item_num_by_tag(need_tag) then
        return false
      end
    else
      local need_id = recipe_cfg["itemid" .. i]
      local need_num = recipe_cfg["itemnum" .. i]
      if need_id ~= nil and need_num ~= nil and need_id ~= 0 and need_num ~= 0 and need_num > back_bag_module:get_item_num(need_id) then
        return false
      end
    end
  end
  return true
end

function recipe_module:add_recipe_use_times(recipe_id, count)
  if recipe_id == nil or recipe_id <= 0 or count == nil or count <= 0 then
    return
  end
  local cs_data = CsRecipeManagerUtil.GetRecipeDataByCfgId(recipe_id)
  if is_null(cs_data) then
    return
  end
  cs_data.UseTimes = (cs_data.UseTimes or 0) + count
  if self._all_recipe_data ~= nil then
    self._all_recipe_data[recipe_id] = cs_data
  end
end

return recipe_module
