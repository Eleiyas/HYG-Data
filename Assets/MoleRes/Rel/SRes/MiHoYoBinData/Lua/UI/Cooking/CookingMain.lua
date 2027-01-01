cooking_module = cooking_module or {}

function cooking_module:add_event()
  cooking_module:remove_event()
  self._events = {}
  self._events[EventID.LuaShowCookTipsInfo] = pack(self, cooking_module.show_cook_tips_info)
  self._events[EventID.OnCookRecipeDataChangeNotify] = pack(self, cooking_module._on_cook_recipe_data_change_notify)
  self._events[EventID.OnCookRecipeCollectRsp] = pack(self, cooking_module._on_cook_recipe_collect_rsp)
  self._events[EventID.OnCookwareSwitchRsp] = pack(self, cooking_module._on_cookware_switch_rsp)
  self._events[EventID.LuaShowCookBuffTip] = pack(self, cooking_module.show_cook_buff_tip)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function cooking_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function cooking_module:get_have_added_ingredient_volume(cells, info, tbl_use_cfg_id)
  local volume = 0
  tbl_use_cfg_id = tbl_use_cfg_id or {}
  local cur_info_cfg_ids = {}
  for _, cell in pairs(cells) do
    local items = cell.items or {}
    if cell.server_data then
      items = {
        {
          server_data = cell.server_data,
          num = cell.num
        }
      }
    end
    for _, item in ipairs(items) do
      if 0 < item.num and item.server_data and tbl_use_cfg_id[item.server_data.ConFigID] == nil then
        local is_set_volume = false
        if string.is_valid(info.tag) then
          if CsCookManagerUtil.CheckFoodHasTag(item.server_data.ConFigID, info.tag) then
            is_set_volume = true
          end
        elseif item.server_data.ConFigID == info.id then
          is_set_volume = true
        end
        if is_set_volume then
          volume = volume + 1 * item.num
          cur_info_cfg_ids[item.server_data.ConFigID] = 1
          if volume >= info.minSize then
            break
          end
        end
      end
    end
  end
  for id, _ in pairs(cur_info_cfg_ids) do
    tbl_use_cfg_id[id] = 1
  end
  return volume
end

function cooking_module:get_cook_recipe_ingredients_lack_num(cells, cook_recipe_id)
  if cook_recipe_id <= 0 then
    return false
  end
  local infos = cooking_module:get_ingredient_infos_by_id(cook_recipe_id)
  local ret_lst = {}
  for i, info in ipairs(infos) do
    if info ~= nil then
      local volume = cooking_module:get_have_added_ingredient_volume(cells, info)
      ret_lst[i] = {
        info = info,
        num = math.max(info.minSize - volume, 0)
      }
    end
  end
  return ret_lst
end

function cooking_module:get_all_ingredient_info(cook_recipe_id)
  local ingredient_infos = {}
  local cook_recipe_cfg = ExcelDataUtil.get_value(typeof(BCookRecipeCfg), cook_recipe_id or 0)
  if is_null(cook_recipe_cfg) then
    return ingredient_infos
  end
  local min_num = 0
  local infos = list_to_table(cook_recipe_cfg.IngredientInfos)
  for _, info in ipairs(infos) do
    min_num = info.minSize
    for i = 1, min_num do
      table.insert(ingredient_infos, info)
    end
  end
  return ingredient_infos
end

function cooking_module:get_one_ingredient_type_info(info, preferred_cfg_ids)
  if info == nil then
    return {}
  end
  local item_ids = cooking_module:get_item_ids_by_ingredient_info(info)
  local rank_cache = {}
  local num_cache = {}
  local donated_cache = {}
  
  local function get_rank(id)
    local rank = rank_cache[id]
    if rank == nil then
      local cfg = item_module:get_cfg_by_id(id)
      rank = cfg and cfg.rank or 0
      rank_cache[id] = rank
    end
    return rank
  end
  
  local function is_donated(id)
    local donated = donated_cache[id]
    if donated == nil then
      local cfg = item_module:get_cfg_by_id(id)
      donated = not cfg or not item_module:is_animal(id, cfg) or CsGalleryModuleUtil.HasDonated(id)
      donated_cache[id] = donated
    end
    return donated
  end
  
  local function get_num(id)
    local num = num_cache[id]
    if num == nil then
      num = back_bag_module:get_item_num(id) or 0
      num_cache[id] = num
    end
    return num
  end
  
  local preferred_order = {}
  if preferred_cfg_ids then
    for i, id in ipairs(preferred_cfg_ids) do
      id = tonumber(id) or 0
      if 0 < id and preferred_order[id] == nil then
        preferred_order[id] = i
      end
    end
  end
  table.sort(item_ids, function(id1, id2)
    local p1 = preferred_order[id1]
    local p2 = preferred_order[id2]
    local prefer1 = p1 ~= nil and 0 < get_num(id1)
    local prefer2 = p2 ~= nil and 0 < get_num(id2)
    if prefer1 and prefer2 then
      return p1 < p2
    end
    if prefer1 ~= prefer2 then
      return prefer1
    end
    local donated1 = is_donated(id1)
    local donated2 = is_donated(id2)
    if donated1 ~= donated2 then
      return donated1
    end
    local rank1 = get_rank(id1)
    local rank2 = get_rank(id2)
    if rank1 ~= rank2 then
      return rank1 < rank2
    end
    local num1 = get_num(id1)
    local num2 = get_num(id2)
    if num1 ~= num2 then
      return num1 > num2
    end
    return id1 < id2
  end)
  local add_info = {
    items = {},
    need_volume = info.minSize
  }
  local lustrous_groups = {}
  for _, item_id in ipairs(item_ids) do
    local stacks = list_to_table(CsPacketModuleUtil.GetStacksByCfgId(item_id))
    if 0 < #stacks then
      table.sort(stacks, function(s1, s2)
        local lustrous1 = cooking_module:is_stack_lustrous(s1)
        local lustrous2 = cooking_module:is_stack_lustrous(s2)
        if lustrous1 ~= lustrous2 then
          return lustrous2
        end
        local star1 = s1.firstItem and s1.firstItem.StarLevel or 0
        local star2 = s2.firstItem and s2.firstItem.StarLevel or 0
        if star1 ~= star2 then
          return star1 < star2
        end
        local c1 = s1.Count or 0
        local c2 = s2.Count or 0
        if c1 ~= c2 then
          return c1 > c2
        end
        return (s1.StackGuid or 0) < (s2.StackGuid or 0)
      end)
      local split = #stacks
      while 0 < split and cooking_module:is_stack_lustrous(stacks[split]) do
        split = split - 1
      end
      if split < #stacks then
        local lustrous_stacks = {}
        for i = split + 1, #stacks do
          table.insert(lustrous_stacks, stacks[i])
          stacks[i] = nil
        end
        table.insert(lustrous_groups, lustrous_stacks)
      end
      if 0 < #stacks then
        table.insert(add_info.items, stacks)
      end
    end
  end
  for _, stacks in ipairs(lustrous_groups) do
    table.insert(add_info.items, stacks)
  end
  return add_info
end

function cooking_module:is_stack_lustrous(stack)
  return not_null(stack) and item_module:is_lustrous(stack.firstItem)
end

function cooking_module:bag_has_recipe_ingredients(recipe_id)
  if recipe_id <= 0 then
    return false
  end
  local infos = cooking_module:get_ingredient_infos_by_id(recipe_id)
  local tbl_use_cfg_id = {}
  for _, info in ipairs(infos) do
    if info ~= nil then
      local cur_info_cfg_ids = {}
      local ingredient_info = cooking_module:get_one_ingredient_type_info(info)
      if ingredient_info then
        for i, items in ipairs(ingredient_info.items) do
          for index, stack in ipairs(items) do
            if tbl_use_cfg_id[stack.ConfigId] == nil then
              cur_info_cfg_ids[stack.ConfigId] = 1
              local food_size = CsCookManagerUtil.GetFoodSize(stack.ConfigId)
              ingredient_info.need_volume = ingredient_info.need_volume - stack.Count * food_size
              if 0 >= ingredient_info.need_volume then
                break
              end
            end
          end
          if 0 >= ingredient_info.need_volume then
            break
          end
        end
        if 0 < ingredient_info.need_volume then
          return false
        end
        for id, _ in pairs(cur_info_cfg_ids) do
          tbl_use_cfg_id[id] = 1
        end
      end
    end
  end
  return true
end

function cooking_module:get_item_ids_by_ingredient_info(info)
  if is_null(info) then
    return {}
  end
  local item_ids
  if info.id > 0 then
    item_ids = {
      info.id
    }
  else
    item_ids = list_to_table(CsCookManagerUtil.GetFoodByTag(info.tag))
  end
  return item_ids
end

function cooking_module:get_all_cook_recipe_red_state_by_cur_cook_ware_guid(guid)
  local all_recipe = list_to_table(CsCookModuleUtil.GetCookRecipeByCookwareGuid(guid))
  for _, recipe in pairs(all_recipe) do
    if cooking_module:get_cook_recipe_red_state(recipe.Id) then
      return true
    end
  end
  return false
end

function cooking_module:get_cook_recipe_red_state(recipe_id)
  if is_null(recipe_id) or recipe_id <= 0 then
    return false
  end
  return not red_point_module:is_recorded_with_id(red_point_module.red_point_type.cook_recipe, recipe_id)
end

function cooking_module:set_cook_recipe_red_state_to_read(recipe_id)
  if is_null(recipe_id) or recipe_id <= 0 then
    return
  end
  red_point_module:record_with_id(red_point_module.red_point_type.cook_recipe, recipe_id)
end

function cooking_module:check_strength_up_before_eat(make_guid, callback)
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 183)
  local threshold = (cfg and cfg.value or 0) / 100
  local _, max_stamina = CsCookUtil.TryGetMaxStamina()
  local _, current_stamina = CsCookUtil.TryGetStamina()
  if current_stamina >= max_stamina * threshold then
    local tip_text = max_stamina <= current_stamina and UIUtil.get_text_by_id("Confirm_Text_EatRepeat") or UIUtil.get_text_by_id("Confirm_Text_EatRepeat2")
    local yes_txt = UIUtil.get_text_by_id("Confirm_Text_EatRepeat_Continue")
    local no_txt = UIUtil.get_text_by_id("Confirm_Text_EatRepeat_Cancel")
    CsUIUtil.ShowDialogPage("Player", tip_text, true, yes_txt, callback, no_txt, nil, nil, function()
      EventCenter.Broadcast(EventID.Performance.LuaDialogShowStrength, true)
    end)
  else
    callback()
  end
end

function cooking_module:cook_recipe_is_can_make(recipe_id)
  return CsCookModuleUtil.GetCookRecipeCanMakeCount(recipe_id) > 0
end

function cooking_module:get_unlock_cookware_ids()
  return list_to_table(CsCookModuleUtil.GetUnlockCookwareIds())
end

function cooking_module:get_all_cookware_ids()
  local all_cfgs = dic_to_table(ExcelDataUtil.get_table(typeof(BCookWareCfg)))
  local ids = {}
  for _, cfg in pairs(all_cfgs) do
    table.insert(ids, cfg.cookwareid)
  end
  return ids
end

function cooking_module:cookware_is_unlock(id)
  return CsCookModuleUtil.CookwareIsUnlock(id)
end

function cooking_module:_on_cook_recipe_data_change_notify(data)
  local last_data = data.lastData
  local new_data = CsCookModuleUtil.GetCookRecipeDataById(last_data.Id)
  local info = {
    recipe_id = new_data.Id,
    last_value = last_data.SliderValue,
    new_value = new_data.SliderValue,
    is_learn = data.isNewRecipe,
    last_lv = last_data.Lv,
    cur_lv = new_data.Lv,
    is_max = new_data.ProficiencyRatio >= 100,
    daily_exp_max = new_data.DailyProficiencyProgress.Current == new_data.DailyProficiencyProgress.Goal
  }
  cooking_module._last_recipe_proficiency_info = info
  if data.reason == cooking_module.recipe_change_reason.use_item or data.reason == cooking_module.recipe_change_reason.unlock_by_use then
    info.daily_exp_max = false
    player_module:play_learn_anim(last_data.Id, function()
      cooking_module:show_cook_tips_info(info)
    end)
  else
  end
end

function cooking_module:_on_cookware_switch_rsp(new_id)
  cooking_module:set_cur_selected_cook_ware_cfg_id(new_id)
  lua_event_module:send_event(lua_event_module.event_type.cookware_switch)
end

function cooking_module:show_cook_buff_tip(context)
  if context == nil then
    return
  end
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.cook_buff_tip, context)
end

function cooking_module:get_ingredient_infos_by_id(recipe_id)
  if recipe_id <= 0 then
    return {}
  end
  local cook_recipe_cfg = ExcelDataUtil.get_value(typeof(BCookRecipeCfg), recipe_id)
  if is_null(cook_recipe_cfg) then
    return {}
  end
  local infos = list_to_table(cook_recipe_cfg.IngredientInfos)
  table.insert(infos, cook_recipe_cfg.CondimentInfo)
  return infos
end

function cooking_module:get_batch_cook_default_num()
  local recipe_id = self._cur_need_make_cook_recipe_id or 0
  if recipe_id <= 0 then
    return 1
  end
  local can_make_by_quality = CsCookModuleUtil.GetCookRecipeCanMakeCountByQuality(recipe_id)
  local default_num = math.min(can_make_by_quality, self._batch_cook_max_num or 1)
  if default_num < 1 then
    default_num = 1
  end
  return default_num
end

return cooking_module
