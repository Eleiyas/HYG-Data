recipe_module = recipe_module or {}

function recipe_module:_ensure_diy_ui_recipe_id_cache()
  if self._diy_ui_recipe_id_cache == nil then
    self._diy_ui_recipe_id_cache = {}
  end
end

function recipe_module:_remove_recipe_id_from_cache_entry(cache_entry, recipe_id)
  if cache_entry == nil or cache_entry._set == nil or cache_entry._list == nil then
    return
  end
  if cache_entry._set[recipe_id] == nil then
    return
  end
  cache_entry._set[recipe_id] = nil
  for i = #cache_entry._list, 1, -1 do
    if cache_entry._list[i] == recipe_id then
      table.remove(cache_entry._list, i)
      break
    end
  end
end

function recipe_module:_add_recipe_id_to_cache_entry(cache_entry, recipe_id)
  if cache_entry == nil then
    return
  end
  if cache_entry._set == nil then
    cache_entry._set = {}
  end
  if cache_entry._list == nil then
    cache_entry._list = {}
  end
  if cache_entry._set[recipe_id] ~= nil then
    return
  end
  cache_entry._set[recipe_id] = true
  table.insert(cache_entry._list, recipe_id)
end

function recipe_module:_recipe_match_diy_ui_cfg(diy_ui_cfg, recipe_id, recipe_data)
  if is_null(diy_ui_cfg) then
    return false
  end
  if diy_ui_cfg.uitype == recipe_module.diy_handbook_type.all then
    return true
  elseif diy_ui_cfg.uitype == recipe_module.diy_handbook_type.like then
    return not is_null(recipe_data) and recipe_data.IsLike
  elseif diy_ui_cfg.uitype == recipe_module.diy_handbook_type.furniture then
    if diy_ui_cfg.cfgtypeLength < 1 then
      return false
    end
    local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
    local classify_cfg = item_module:get_fur_classify_cfg_by_item_id(recipe_cfg.itemid)
    return not is_null(classify_cfg) and classify_cfg.fstclassify == diy_ui_cfg:cfgtype(0)
  elseif diy_ui_cfg.uitype == recipe_module.diy_handbook_type.id_cfg_type then
    local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
    local id_cfg = item_module:get_id_cfg_by_id(recipe_cfg.itemid)
    return not is_null(id_cfg) and item_module:is_tool(0, id_cfg)
  elseif diy_ui_cfg.uitype == recipe_module.diy_handbook_type.gift then
    local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
    local id_cfg = item_module:get_id_cfg_by_id(recipe_cfg.itemid)
    return not is_null(id_cfg) and item_module:is_send_gift(0, id_cfg)
  end
  return false
end

function recipe_module:_update_diy_ui_recipe_id_cache_on_add(recipe_data)
  if is_null(recipe_data) or self._diy_ui_recipe_id_cache == nil then
    return
  end
  local recipe_id = recipe_data.RecipeId
  for diy_ui_id, cache_entry in pairs(self._diy_ui_recipe_id_cache) do
    local diy_ui_cfg = recipe_module:get_diy_ui_cfg_by_id(diy_ui_id)
    if is_null(diy_ui_cfg) then
      self._diy_ui_recipe_id_cache[diy_ui_id] = nil
    elseif recipe_module:_recipe_match_diy_ui_cfg(diy_ui_cfg, recipe_id, recipe_data) then
      recipe_module:_add_recipe_id_to_cache_entry(cache_entry, recipe_id)
    end
  end
end

function recipe_module:_update_diy_ui_recipe_id_cache_on_remove(recipe_id)
  if recipe_id == nil or recipe_id <= 0 or self._diy_ui_recipe_id_cache == nil then
    return
  end
  for _, cache_entry in pairs(self._diy_ui_recipe_id_cache) do
    recipe_module:_remove_recipe_id_from_cache_entry(cache_entry, recipe_id)
  end
end

function recipe_module:_update_diy_ui_recipe_id_cache_on_update(recipe_data)
  if is_null(recipe_data) or self._diy_ui_recipe_id_cache == nil then
    return
  end
  local recipe_id = recipe_data.RecipeId
  for diy_ui_id, cache_entry in pairs(self._diy_ui_recipe_id_cache) do
    local diy_ui_cfg = recipe_module:get_diy_ui_cfg_by_id(diy_ui_id)
    if is_null(diy_ui_cfg) then
      self._diy_ui_recipe_id_cache[diy_ui_id] = nil
    else
      local is_match = recipe_module:_recipe_match_diy_ui_cfg(diy_ui_cfg, recipe_id, recipe_data)
      local is_in_cache = cache_entry._set and cache_entry._set[recipe_id] ~= nil
      if is_match and not is_in_cache then
        recipe_module:_add_recipe_id_to_cache_entry(cache_entry, recipe_id)
      elseif not is_match and is_in_cache then
        recipe_module:_remove_recipe_id_from_cache_entry(cache_entry, recipe_id)
      end
    end
  end
end

function recipe_module:add_event()
  recipe_module:remove_event()
  self._events = {}
  self._events[EventID.LikeRecipeRsp] = pack(self, recipe_module._add_recipe_data)
  self._events[EventID.OnRecipeAllRsp] = pack(self, recipe_module._init_all_recipe_data)
  self._events[EventID.OnRecipeAddRsp] = pack(self, recipe_module._init_all_recipe_data)
  self._events[EventID.OnRemoveRecipeNotify] = pack(self, recipe_module._remove_recipe_data)
  self._events[EventID.TrackerUpdateNotify] = pack(self, recipe_module._show_learn_recipe_tips)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function recipe_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function recipe_module:get_recipe_id_by_diy_ui_id(diy_ui_id)
  if diy_ui_id == nil or diy_ui_id <= 0 then
    return {}
  end
  local diy_ui_cfg = recipe_module:get_diy_ui_cfg_by_id(diy_ui_id)
  if diy_ui_cfg == nil then
    return {}
  end
  recipe_module:_ensure_diy_ui_recipe_id_cache()
  local cache_entry = self._diy_ui_recipe_id_cache[diy_ui_id]
  if cache_entry ~= nil and cache_entry._list ~= nil then
    return cache_entry._list
  end
  cache_entry = {
    _list = {},
    _set = {}
  }
  self._diy_ui_recipe_id_cache[diy_ui_id] = cache_entry
  local has_recipes = recipe_module:get_all_recipe_data()
  for recipe_id, recipe in pairs(has_recipes) do
    if recipe_module:_recipe_match_diy_ui_cfg(diy_ui_cfg, recipe_id, recipe) then
      recipe_module:_add_recipe_id_to_cache_entry(cache_entry, recipe_id)
    end
  end
  return cache_entry._list
end

function recipe_module:sort_recipe_id(ids, sort_type, sequence_type, temp_tracking_index)
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  local tracking_item_ids = {}
  local item_ids = {}
  for _, recipe_id in pairs(ids) do
    table.insert(item_ids, recipe_module:get_recipe_cfg_by_id(recipe_id).itemid)
  end
  if not is_null(tracking_data) then
    local tracking_list = {}
    if temp_tracking_index then
      tracking_list = list_to_table(tracking_data.data:GetTrackingPointIdsByItemIdsAndNodeIndex(item_ids, nil, temp_tracking_index)) or {}
    elseif tracking_data.source_type ~= tracking_module.data_source_type.miyouzhu then
      if tracking_data.source_type == tracking_module.data_source_type.recipe then
        tracking_list = list_to_table(tracking_data.data:GetRecipeTrackingPointIdsByItemIds(item_ids, nil)) or {}
      else
        tracking_list = list_to_table(tracking_data.data:GetTrackingPointIdsByItemIds(item_ids, nil)) or {}
      end
    end
    for _, item_id in pairs(tracking_list) do
      tracking_item_ids[item_id] = true
    end
  end
  sort_type = sort_type or recipe_module.diy_handbook_sort_type.type
  local sort_tbl = {}
  local sort_id = 0
  local recipe_cfg, recipe
  for _, recipe_id in pairs(ids) do
    if sort_type == recipe_module.diy_handbook_sort_type.theme then
      recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
      sort_id = recipe_module:get_group_id_by_recipe_cfg(recipe_cfg) * 1000000000 + recipe_cfg.id
    elseif sort_type == recipe_module.diy_handbook_sort_type.type then
      recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
      local is_tool = item_module:is_tool(recipe_cfg.itemid)
      if is_tool then
        sort_id = -recipe_cfg.targetCfg.id
      else
        local furniture_cfg = item_module:get_fur_cfg_by_id(recipe_cfg.itemid)
        if furniture_cfg ~= nil then
          sort_id = furniture_cfg.classification * 100 + recipe_cfg.targetCfg.id
        else
          sort_id = recipe_cfg.targetCfg.id
        end
      end
    elseif sort_type == recipe_module.diy_handbook_sort_type.quality then
      recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
      sort_id = recipe_cfg.targetCfg.rank * 1000000000 + recipe_cfg.targetCfg.id
    elseif sort_type == recipe_module.diy_handbook_sort_type.get_time then
      recipe = recipe_module:get_recipe_data_by_id(recipe_id)
      if not is_null(recipe) then
        sort_id = recipe.Timestamp
      end
    end
    local is_in_tracking = tracking_item_ids[recipe_module:get_recipe_cfg_by_id(recipe_id).itemid] ~= nil
    table.insert(sort_tbl, {
      sort_id = sort_id,
      id = recipe_id,
      is_in_tracking = is_in_tracking
    })
  end
  table.sort(sort_tbl, function(a, b)
    if a.is_in_tracking and not b.is_in_tracking then
      return true
    end
    if b.is_in_tracking and not a.is_in_tracking then
      return false
    end
    if a.is_in_tracking and b.is_in_tracking then
      return a.id < b.id
    end
    local a_need_top = self._all_task_recipe_cfg and self._all_task_recipe_cfg[a.id] ~= nil and self._all_task_recipe_cfg[a.id].bistop
    local b_need_top = self._all_task_recipe_cfg and self._all_task_recipe_cfg[b.id] ~= nil and self._all_task_recipe_cfg[b.id].bistop
    if a_need_top and not b_need_top then
      return true
    end
    if b_need_top and not a_need_top then
      return false
    end
    if sequence_type then
      return a.sort_id < b.sort_id
    else
      return a.sort_id > b.sort_id
    end
  end)
  return sort_tbl
end

function recipe_module:get_all_has_recipe_group()
  if self._all_has_recipe_group == nil then
    recipe_module:_init_all_recipe_data()
  end
  return self._all_has_recipe_group
end

function recipe_module:get_has_recipe_ids_by_group_id(id)
  if self._all_has_recipe_group == nil then
    recipe_module:_init_all_recipe_data()
  end
  return self._all_has_recipe_group[id] or {}
end

function recipe_module:diy_ui_id_is_like(diy_ui_id)
  if diy_ui_id and 0 < diy_ui_id then
    local diy_ui_cfg = recipe_module:get_diy_ui_cfg_by_id(diy_ui_id)
    return diy_ui_cfg.uitype == recipe_module.diy_handbook_type.like
  end
  return false
end

function recipe_module:get_recipe_is_new(recipe_id)
  if recipe_id == nil or recipe_id <= 0 then
    return false
  end
  return CsRecipeManagerUtil.GetRecipeIsNew(recipe_id)
end

function recipe_module:recipe_group_is_new(group_id)
  if group_id == nil or group_id <= 0 then
    return RedPointType.None
  end
  local datas = recipe_module:get_has_recipe_ids_by_group_id(group_id) or {}
  for _, data in pairs(datas) do
    if recipe_module:get_recipe_is_new(data.id) then
      return RedPointType.NewRp
    end
  end
  return RedPointType.None
end

function recipe_module:recipe_group_is_show_red_point(group_id)
  if group_id == nil or group_id <= 0 then
    return RedPointType.None
  end
  if CsRecipeManagerUtil.GetRecipeGroupRedState(group_id) then
    return RedPointType.StrongRP
  end
  return recipe_module:recipe_group_is_new(group_id)
end

function recipe_module:get_recipe_name(recipe_id, is_item_name)
  local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
  if is_null(recipe_cfg) then
    return ""
  end
  if is_item_name then
    return item_module:get_item_name_by_id(recipe_cfg.itemid)
  end
  return recipe_cfg.name
end

return recipe_module
