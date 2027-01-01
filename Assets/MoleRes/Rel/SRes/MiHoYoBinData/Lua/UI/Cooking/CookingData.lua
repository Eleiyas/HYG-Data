cooking_module = cooking_module or {}

function cooking_module:_init_data()
  self._cur_need_make_cook_recipe_id = 0
  self._cur_selected_cook_ware_guid = 0
  self._cur_selected_cook_ware_cfg_id = 0
  self._tbl_use_items = nil
  self._select_ingredient_data = nil
  self._selected_recipe_id = 0
  self._selected_recipe_index = 0
  self._cook_view_info = {}
  self._batch_cook_max_num = 1
end

function cooking_module:can_favorite_cook_recipe(recipe_id)
  return CsCookModuleUtil.CanFavoriteCookRecipe(recipe_id or 0)
end

function cooking_module:is_cook_recipe_favorite(recipe_id)
  return CsCookModuleUtil.IsCookRecipeFavorite(recipe_id or 0)
end

function cooking_module:get_cook_recipe_favorite_time(recipe_id)
  return CsCookModuleUtil.GetCookRecipeFavoriteTime(recipe_id or 0) or 0
end

function cooking_module:set_cook_recipe_favorite(recipe_id, is_favorite)
  return CsCookModuleUtil.SetCookRecipeFavorite(recipe_id or 0, is_favorite and true or false)
end

function cooking_module:toggle_cook_recipe_favorite(recipe_id)
  local ret = CsCookModuleUtil.ToggleCookRecipeFavorite(recipe_id or 0)
  if ret < 0 then
    return nil
  end
  return 0 < ret
end

function cooking_module:_on_cook_recipe_collect_rsp(recipe_id)
  lua_event_module:send_event(lua_event_module.event_type.refresh_cook_recipe_favorite, recipe_id)
end

function cooking_module:clear_cook_view_info()
  self._cook_view_info = {}
end

function cooking_module:set_cur_cook_view_mode(new_mode)
  self._cook_view_info.cur_mode = new_mode or cooking_module.cook_view_mode.none
end

function cooking_module:get_cur_cook_view_mode()
  return self._cook_view_info.cur_mode or cooking_module.cook_view_mode.none
end

function cooking_module:set_cur_need_make_cook_recipe_id(id)
  self._cur_need_make_cook_recipe_id = id or 0
  self:_calc_batch_cook_max_num()
end

function cooking_module:get_cur_need_make_cook_recipe_id()
  return self._cur_need_make_cook_recipe_id or 0
end

function cooking_module:set_cur_selected_cook_ware_guid(guid)
  self._cur_selected_cook_ware_guid = guid or 0
end

function cooking_module:get_cur_selected_cook_ware_guid()
  return self._cur_selected_cook_ware_guid or 0
end

function cooking_module:set_cur_selected_cook_ware_cfg_id(cfg_id)
  self._cur_selected_cook_ware_cfg_id = cfg_id or 0
end

function cooking_module:get_cur_selected_cook_ware_cfg_id()
  return self._cur_selected_cook_ware_cfg_id or 0
end

function cooking_module:add_use_item(add_item)
  if is_null(add_item) then
    return
  end
  if self._tbl_use_items == nil then
    self._tbl_use_items = {}
  end
  self._tbl_use_items[add_item.StackGuid] = add_item
  if self._select_ingredient_data then
    if self._select_ingredient_data.use_items == nil then
      self._select_ingredient_data.use_items = {}
    end
    self._select_ingredient_data.use_items[add_item.StackGuid] = add_item
  end
  lua_event_module:send_event(lua_event_module.event_type.change_ingredient_item, add_item)
end

function cooking_module:remove_use_item(del_item)
  if is_null(del_item) then
    return
  end
  if self._tbl_use_items == nil then
    self._tbl_use_items = {}
  end
  self._tbl_use_items[del_item.StackGuid] = nil
  if self._select_ingredient_data and self._select_ingredient_data.use_items then
    self._select_ingredient_data.use_items[del_item.StackGuid] = nil
  end
  lua_event_module:send_event(lua_event_module.event_type.change_ingredient_item, nil)
end

function cooking_module:get_use_items()
  local ret_items = {}
  for _, item in pairs(self._tbl_use_items or {}) do
    table.insert(ret_items, item)
  end
  return ret_items
end

function cooking_module:get_use_item_guids()
  local ret_items = {}
  for guid, _ in pairs(self._tbl_use_items or {}) do
    table.insert(ret_items, guid)
  end
  return ret_items
end

function cooking_module:close_use_items()
  self._tbl_use_items = nil
end

function cooking_module:set_select_ingredient_data(ingredient_data)
  self._select_ingredient_data = ingredient_data or nil
  if ingredient_data then
    CsCookModuleUtil.SetSelectedIngredientInfo(ingredient_data.info)
  else
    CsCookModuleUtil.SetSelectedIngredientInfo(nil)
  end
end

function cooking_module:get_select_ingredient_data()
  return self._select_ingredient_data
end

function cooking_module:set_selected_recipe_id(id)
  self._selected_recipe_id = id or 0
end

function cooking_module:set_selected_recipe_index(index)
  self._selected_recipe_index = index or 0
end

function cooking_module:get_selected_recipe_id()
  return self._selected_recipe_id or 0
end

function cooking_module:get_selected_recipe_index()
  return self._selected_recipe_index or 0
end

function cooking_module:get_batch_cook_max_num()
  return self._batch_cook_max_num or 1
end

function cooking_module:_calc_batch_cook_max_num()
  local recipe_id = self._cur_need_make_cook_recipe_id or 0
  if recipe_id <= 0 then
    self._batch_cook_max_num = 1
    return
  end
  local recipe_data = CsCookModuleUtil.GetCookRecipeDataById(recipe_id)
  if is_null(recipe_data) or not recipe_data.IsCanBatchCook then
    self._batch_cook_max_num = 1
    return
  end
  local can_make_count = CsCookModuleUtil.GetCookRecipeCanMakeCount(recipe_id)
  if 0 < can_make_count then
    local batch_cfg = ExcelDataUtil.get_value(typeof(BCookConstantCfg), 2)
    local batch_max = 5
    if not is_null(batch_cfg) and 0 < batch_cfg.value then
      batch_max = batch_cfg.value
    end
    self._batch_cook_max_num = math.min(can_make_count, batch_max)
  else
    self._batch_cook_max_num = 0
  end
end

function cooking_module:get_slot_preferred_cfg_ids(recipe_id, slot_index)
  local list = CsCookModuleUtil.GetSlotPreferredCfgIds(recipe_id or 0, slot_index or 0)
  return list_to_table(list) or {}
end

return cooking_module
