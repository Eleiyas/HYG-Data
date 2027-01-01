npc_house_order_module = npc_house_order_module or {}
npc_house_order_module.score_category = {
  Cozy = "NPC_HOME_SCORE_CATEGORY_COZINESS",
  Style = "NPC_HOME_SCORE_CATEGORY_STYLE",
  Supplementary = "NPC_HOME_SCORE_CATEGORY_SUPPLEMENTARY"
}
npc_house_order_module.score_type = {
  Base = "NPC_HOME_SCORE_TYPE_BASE",
  Multiplier = "NPC_HOME_SCORE_TYPE_MULTIPLIER",
  FineTuning = "NPC_HOME_SCORE_TYPE_FINE_TUNING"
}
npc_house_order_module.order_type = {
  Easy = "NPC_HOME_DECORATION_ORDER_TYPE_EASY",
  Hard = "NPC_HOME_DECORATION_ORDER_TYPE_HARD"
}
npc_house_order_module.order_number_color = {
  {"#ffe972", "#fffad9"},
  {"#5a4632", "#a19989"}
}
npc_house_order_module.score_tip_ui_command = {
  ShowBestFurniture = 0,
  ShowFurniture = 1,
  ShowAddScore = 2,
  ShowResult = 3,
  ShowTopScore = 4,
  OpenScoreTip = 5,
  ShowStageScore = 6,
  ShowStyle = 7
}

function npc_house_order_module:build_npc_order_data(order)
  self.force_enter_npc_house_edit = true
  local quest_cfg = self:get_npc_design_quest_cfg(order.OrderCfgId)
  self.house_order_data = {
    order = order,
    quest_cfg = quest_cfg,
    npc_id = quest_cfg.npcid
  }
end

function npc_house_order_module:check_npc_house_order()
  if self.force_enter_npc_house_edit then
    self.force_enter_npc_house_edit = false
    return true
  end
  return false
end

function npc_house_order_module:_get_order_sort_priority(order)
  if self:is_order_state_unreleased(order) then
    return 3
  elseif self:is_order_state_accepted(order) then
    return 2
  elseif self:is_order_state_visible(order) then
    return 1
  elseif self:is_order_state_finished(order) then
    return 0
  end
  return -1
end

function npc_house_order_module:_order_sort_comparator(a, b)
  local pa = self:_get_order_sort_priority(a)
  local pb = self:_get_order_sort_priority(b)
  if pa ~= pb then
    return pa > pb
  end
  local ta = self:get_state_time(a)
  local tb = self:get_state_time(b)
  if ta ~= tb then
    return ta > tb
  end
  return a.OrderCfgId > b.OrderCfgId
end

function npc_house_order_module:get_order_list(is_main)
  local valid_orders = self:_get_valid_orders(is_main)
  table.sort(valid_orders, function(a, b)
    return self:_order_sort_comparator(a, b)
  end)
  local unfinished_order_list = {}
  local finished_order_list = {}
  for _, order in ipairs(valid_orders) do
    if self:is_order_state_finished(order) then
      table.insert(finished_order_list, order)
    else
      table.insert(unfinished_order_list, order)
    end
  end
  return unfinished_order_list, finished_order_list
end

function npc_house_order_module:_get_valid_orders(is_main)
  local orders = list_to_table(CsMiTaiModuleUtil.orders)
  local valid_orders = {}
  for index, order in ipairs(orders) do
    if order then
      local case = MitaiDecorationOrder.OrderStateOneofCase
      if order.OrderStateCase == case.Release and not is_main then
      elseif order.OrderStateCase == case.Release or order.OrderStateCase == case.Accept or order.OrderStateCase == case.Finish or order.OrderStateCase == case.Visible then
        table.insert(valid_orders, order)
      else
        Logger.LogWarning("住家订单可能存在异常，没有任何订单状态标识")
      end
    end
  end
  return valid_orders
end

function npc_house_order_module:get_order_list_grouped_by_npc(is_main)
  local valid_orders = self:_get_valid_orders(is_main)
  local npc_orders = {}
  for i = 1, #valid_orders do
    local order = valid_orders[i]
    local cfg = self:get_npc_design_quest_cfg(order.OrderCfgId)
    if not_null(cfg) then
      npc_orders[cfg.npcid] = npc_orders[cfg.npcid] or {}
      table.insert(npc_orders[cfg.npcid], order)
    end
  end
  return npc_orders
end

function npc_house_order_module:get_house_order_list()
  local cur_scene_id = level_module:get_cur_scene_id()
  local order_list = {}
  if cur_scene_id then
    local unfinished_order_list, finished_order_list = self:get_order_list(false)
    for index, order in ipairs(finished_order_list) do
      if order then
        local quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(order.OrderCfgId)
        if quest_cfg then
          local npc_home_id = GameSceneUtility.GetNpcHomeSceneId(quest_cfg.npcid)
          if npc_home_id == cur_scene_id and quest_cfg.iscanredesign == 1 then
            table.insert(order_list, order)
          end
        end
      end
    end
    for index, order in ipairs(unfinished_order_list) do
      if order and order.OrderStateCase ~= MitaiDecorationOrder.OrderStateOneofCase.Visible then
        local quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(order.OrderCfgId)
        if quest_cfg then
          local npc_home_id = GameSceneUtility.GetNpcHomeSceneId(quest_cfg.npcid)
          if npc_home_id == cur_scene_id then
            table.insert(order_list, order)
          end
        end
      end
    end
  end
  return order_list
end

function npc_house_order_module:get_house_cur_order(order_list)
  local cur_scene_id = level_module:get_cur_scene_id()
  local npc_id = cur_scene_id and GameplayUtilities.MiTai.GetNpcIdBySceneId(cur_scene_id) or 0
  local filtered_orders = {}
  for _, order in ipairs(order_list) do
    local quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(order.OrderCfgId)
    if quest_cfg and quest_cfg.npcid == npc_id then
      table.insert(filtered_orders, order)
    end
  end
  table.sort(filtered_orders, function(a, b)
    local a_finished = npc_house_order_module:is_order_state_finished(a)
    local b_finished = npc_house_order_module:is_order_state_finished(b)
    if a_finished ~= b_finished then
      return not a_finished
    end
    if a_finished then
      return a.Finish.FinishTimestamp > b.Finish.FinishTimestamp
    else
      local a_timestamp = npc_house_order_module:get_state_time(a)
      local b_timestamp = npc_house_order_module:get_state_time(b)
      return a_timestamp > b_timestamp
    end
  end)
  if 0 < #filtered_orders then
    return filtered_orders[1]
  end
end

function npc_house_order_module:get_npc_design_quest_cfg(config_id)
  return ExcelDataUtil.get_value(typeof(BNpcDesignQuestCfg), config_id)
end

function npc_house_order_module:get_order_type(quest_cfg)
  if not quest_cfg then
    return ""
  end
  local order_type = quest_cfg.ordertype or ""
  if order_type == "1" then
    return self.order_type.Easy
  end
  if order_type == "2" then
    return self.order_type.Hard
  end
  return order_type
end

function npc_house_order_module:get_order_display_name(quest_cfg)
  if not quest_cfg then
    return ""
  end
  local text_id = quest_cfg.textid_name
  if type(text_id) == "string" and string.is_valid(text_id) then
    local text = UIUtil.get_text_by_id(text_id)
    if string.is_valid(text) then
      return text
    end
  end
  return text_id or ""
end

function npc_house_order_module:_get_order_pass_rubric(group_id)
  if not self.all_order_pass_rubric_data then
    self.all_order_pass_rubric_data = {}
  end
  if not self.all_order_pass_rubric_data[group_id] then
    local rubric_data = ExcelDataUtil.get_value(typeof(BNpcDesignPassRubricCfg), group_id)
    if rubric_data then
      local rubric_data_tb = list_to_table(rubric_data)
      table.sort(rubric_data_tb, function(a, b)
        return a.star < b.star
      end)
      self.all_order_pass_rubric_data[group_id] = rubric_data_tb
    end
  end
  return self.all_order_pass_rubric_data[group_id]
end

function npc_house_order_module:get_order_score_level(group_id)
  if not group_id then
    return nil
  end
  local score_level = {}
  local level_desc = {}
  local rubric_list = self:_get_order_pass_rubric(group_id)
  if not rubric_list then
    return nil
  end
  for i = 1, #rubric_list do
    table.insert(score_level, rubric_list[i].point)
    level_desc[rubric_list[i].star] = rubric_list[i].content
  end
  return score_level, level_desc
end

function npc_house_order_module:get_order_score_tips(order, furniture_list)
  if not order then
    return nil
  end
  local rubric_list = self:_get_order_pass_rubric(order.OrderCfgId)
  if not rubric_list then
    return nil
  end
  furniture_list = furniture_list or dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.sceneEntities)
  local tips_enum = CsMiTaiModuleUtil.CalculateFurnitureScoreTips(order, furniture_list, rubric_list[3].point, rubric_list[5].point)
  if tips_enum == 0 then
    return nil
  elseif tips_enum == 1 then
    return UIUtil.get_text_by_id("MiYouZhuOrder_Advice_Style")
  elseif tips_enum == 2 then
    return UIUtil.get_text_by_id("MiYouZhuOrder_Advice_Extra")
  elseif tips_enum == 3 then
    return UIUtil.get_text_by_id("MiYouZhuOrder_Advice_Rank")
  end
end

function npc_house_order_module:get_star_count_by_score(group_id, score)
  if not group_id or not score then
    return 0
  end
  local list = self:_get_order_pass_rubric(group_id)
  for i = #list, 1, -1 do
    if score >= list[i].point then
      return list[i].star
    end
  end
  return 0
end

function npc_house_order_module:get_total_star_count(order_id)
  if not order_id then
    return 0
  end
  local rubric_list = self:_get_order_pass_rubric(order_id)
  if not rubric_list then
    return 0
  end
  local max_stars = 0
  for _, rubric in ipairs(rubric_list) do
    if max_stars < rubric.star then
      max_stars = rubric.star
    end
  end
  return max_stars
end

function npc_house_order_module:check_pass_by_score(group_id, score)
  if not group_id or not score then
    return false
  end
  local list = self:_get_order_pass_rubric(group_id)
  for i = #list, 1, -1 do
    if score >= list[i].point then
      return list[i].ifpass == 1
    end
  end
  return false
end

function npc_house_order_module:get_comment_by_score(group_id, score)
  if not group_id or not score then
    return ""
  end
  local list = self:_get_order_pass_rubric(group_id)
  for i = #list, 1, -1 do
    if score >= list[i].point then
      return list[i].comment
    end
  end
  return ""
end

function npc_house_order_module:get_reward_list(group_id)
  if not group_id then
    return 0
  end
  local list = self:_get_order_pass_rubric(group_id)
  local reward_list = {}
  for i = #list, 1, -1 do
    if list[i].reward ~= 0 then
      table.insert(reward_list, list[i])
    end
  end
  return reward_list
end

function npc_house_order_module:get_pass_type(group_id)
  if not group_id then
    return 0
  end
  local list = self:_get_order_pass_rubric(group_id)
  if list and 0 < #list then
    return list[1].passtype
  end
  return 1
end

function npc_house_order_module:get_cur_submit_furns(order_data)
  local furn_list = order_data.LastFinishFurnitureList
  return list_to_table(furn_list)
end

function npc_house_order_module:get_order_favor_reward(group_id)
  if not group_id then
    return 0
  end
  local rubric_list = self:_get_order_pass_rubric(group_id)
  if not rubric_list then
    return 0
  end
  for i = 1, #rubric_list do
    if rubric_list[i].npcfavor ~= 0 then
      return rubric_list[i].npcfavor
    end
  end
  return 0
end

function npc_house_order_module:get_order_favor_reward_data(group_id)
  local item_id = 10347
  local count = self:get_order_favor_reward(group_id)
  return {item_id = item_id, item_count = count}
end

function npc_house_order_module:init_house_order_req_cfg()
  self.order_design_req_cfgs = {}
  local cfgs = ExcelDataUtil.get_table(typeof(BNpcDesignReqCfg)) or {}
  for k, v in pairs(cfgs) do
    local id = tonumber(k)
    local sub_data = {}
    for _, vv in ipairs(list_to_table(v)) do
      table.insert(sub_data, vv.Value)
    end
    table.sort(sub_data, function(a, b)
      return a.index < b.index
    end)
    self.order_design_req_cfgs[id] = sub_data
  end
end

function npc_house_order_module:get_house_order_req_list(order_id)
  if not self.order_design_req_cfgs then
    self:init_house_order_req_cfg()
  end
  return self.order_design_req_cfgs[order_id]
end

function npc_house_order_module:get_house_order_style_list(order_id)
  return {}
end

function npc_house_order_module:init_house_order_score_criteria_cfg()
  self.order_score_criteria_cfgs = {}
  local cfgs = ExcelDataUtil.get_table(typeof(BNpcFurScoreCriteriaCfg)) or {}
  for id, cfg in pairs(cfgs) do
    for _, quest_id in ipairs(flatbuffer_vector_to_table(cfg, "apply_quest_id_list")) do
      if not self.order_score_criteria_cfgs[quest_id] then
        self.order_score_criteria_cfgs[quest_id] = {}
      end
      if not self.order_score_criteria_cfgs[quest_id][cfg.score_category] then
        self.order_score_criteria_cfgs[quest_id][cfg.score_category] = {}
      end
      table.insert(self.order_score_criteria_cfgs[quest_id][cfg.score_category], cfg)
    end
  end
end

function npc_house_order_module:get_house_order_score_criteria_list(order_id, category)
  if not self.order_score_criteria_cfgs then
    self:init_house_order_score_criteria_cfg()
  end
  return self.order_score_criteria_cfgs[order_id] and self.order_score_criteria_cfgs[order_id][category] or {}
end

function npc_house_order_module:check_order_condition_by_runtime_furniture_list(order, runtime_furniture_list)
  if not order then
    return false, {}, false
  end
  local cs_result
  if runtime_furniture_list then
    cs_result = CsMiTaiModuleUtil.CheckOrderConditionWithRuntimeEditEntities(order, runtime_furniture_list)
  else
    cs_result = CsMiTaiModuleUtil.CheckOrderCondition(order)
  end
  if not cs_result then
    return false, {}, false
  end
  local lua_condition_satisfaction = {}
  if cs_result.ConditionSatisfactionDetails then
    for i = 0, cs_result.ConditionSatisfactionDetails.Count - 1 do
      local detail = cs_result.ConditionSatisfactionDetails[i]
      if detail then
        table.insert(lua_condition_satisfaction, {
          req_cfg = detail.ReqCfg,
          satisfied_count = detail.SatisfiedCount,
          max_count = detail.MaxCount,
          missing_essentials = detail.MissingEssentials,
          missing_count = detail.MissingCount,
          best_choice_satisfied = detail.BestChoiceSatisfied,
          satisfied_furniture_id = detail.SatisfiedFurnitureId
        })
      end
    end
  end
  self._cached_condition_satisfaction = lua_condition_satisfaction
  self._cached_order_id = order.OrderCfgId
  return cs_result.OverallSatisfied, lua_condition_satisfaction, cs_result.AllBestChoicesSatisfied
end

function npc_house_order_module:get_cached_req_satisfaction(req_index)
  if not self._cached_condition_satisfaction then
    return nil
  end
  return self._cached_condition_satisfaction[req_index]
end

function npc_house_order_module:_check_one_order_condition(condition, furniture_list)
  if not furniture_list or not condition then
    return false, false, 0, false, 0
  end
  local cs_single_result = CsMiTaiModuleUtil.CheckOneOrderCondition(condition, furniture_list)
  if not cs_single_result then
    return false, false, 0, false, 0
  end
  return cs_single_result.MissingEssentials, cs_single_result.MissingCount, cs_single_result.SatisfiedCount, cs_single_result.BestChoiceSatisfied, cs_single_result.SatisfiedFurnitureId
end

function npc_house_order_module:_does_item_match_requirement(req_cfg, item_cfg_id)
  return CsMiTaiModuleUtil.DoesItemMatchRequirement(req_cfg, item_cfg_id)
end

function npc_house_order_module:get_furniture_score(order_data, furniture_list)
  local score = 0
  local req_list = self:get_house_order_req_list(order_data.OrderCfgId)
  if not req_list then
    return 0
  end
end

function npc_house_order_module:get_order_puzzle_furniture_cfg()
  local index = self:_get_order_puzzle_furniture()
  if index then
    local cur_order = CsMiTaiModuleUtil.curOrder
    local req_list = self:get_house_order_req_list(cur_order.OrderCfgId)
    if req_list then
      for i, cfg in ipairs(req_list) do
        if cfg and cfg.index == index then
          return cfg
        end
      end
    end
  end
  return nil
end

function npc_house_order_module:_get_order_puzzle_furniture()
  if CsMiTaiModuleUtil.HasUnlockedFurniture() then
    local cur_order = CsMiTaiModuleUtil.curOrder
    if cur_order then
    end
  end
  return nil
end

function npc_house_order_module:_load_order_house_icon(order_id, is_old)
  local relative_path = GameplayUtilities.MiTai.GetNpcHouseOrderScreenshotPath(order_id, is_old or false)
  return CsUIUtil.LoadFileImage(relative_path)
end

function npc_house_order_module:_find_order_cfg_id_by_type(npc_id, order_type)
  local orders = list_to_table(CsMiTaiModuleUtil.orders)
  for _, order in ipairs(orders) do
    local quest_cfg = self:get_npc_design_quest_cfg(order.OrderCfgId)
    if not_null(quest_cfg) and quest_cfg.npcid == npc_id and self:get_order_type(quest_cfg) == order_type then
      return order.OrderCfgId
    end
  end
  return nil
end

function npc_house_order_module:get_order_house_icon(order_id, is_old)
  local sprite = self:_load_order_house_icon(order_id, is_old)
  if not_null(sprite) then
    return sprite
  end
  local quest_cfg = self:get_npc_design_quest_cfg(order_id)
  if is_null(quest_cfg) or self:get_order_type(quest_cfg) ~= self.order_type.Hard then
    return nil
  end
  local easy_order_id = self:_find_order_cfg_id_by_type(quest_cfg.npcid, self.order_type.Easy)
  if not easy_order_id then
    return nil
  end
  return self:_load_order_house_icon(easy_order_id, is_old)
end

function npc_house_order_module:_find_order_unlock_condition(condition_node)
  if is_null(condition_node) then
    return nil
  end
  local leaf = condition_node.Leaf
  if not_null(leaf) and not_null(leaf.DecorationOrderFirstFinishDays) then
    return leaf.DecorationOrderFirstFinishDays
  end
  local child_list = condition_node.ChildList
  if is_null(child_list) then
    return nil
  end
  local nodes = child_list.NodeList
  for i = 0, nodes.Count - 1 do
    local condition = self:_find_order_unlock_condition(nodes[i])
    if not_null(condition) then
      return condition
    end
  end
  return nil
end

function npc_house_order_module:_get_first_finish_star_order_time(order, star_level)
  if is_null(order) or is_null(order.FirstFinishStarOrderTimeList) then
    return nil
  end
  local finish_time_list = order.FirstFinishStarOrderTimeList
  for i = 0, finish_time_list.Count - 1 do
    local finish_info = finish_time_list[i]
    if finish_info.StarLevel == star_level and 0 < finish_info.FinishTime then
      return finish_info.FinishTime
    end
  end
  return nil
end

function npc_house_order_module:get_order_unlock_timestamp(quest_cfg)
  if is_null(quest_cfg) or not string.is_valid(quest_cfg.condition) then
    return nil
  end
  local condition_root = CsConditionManagerUtil.GetConditionNode(quest_cfg.condition)
  local unlock_condition = self:_find_order_unlock_condition(condition_root)
  if is_null(unlock_condition) then
    return nil
  end
  local prerequisite_order = CsMiTaiModuleUtil.FindOrder(unlock_condition.OrderCfgId)
  local first_finish_time = self:_get_first_finish_star_order_time(prerequisite_order, unlock_condition.StarLevel)
  if not first_finish_time then
    return nil
  end
  return self:_calc_order_unlock_timestamp(first_finish_time, unlock_condition.Days)
end

function npc_house_order_module:_calc_order_unlock_timestamp(first_finish_time, days)
  if days <= 0 then
    return first_finish_time
  end
  local seconds_per_day = 86400
  local cross_day_seconds = LogicTime.CrossDayTimeSpan.TotalSeconds
  local timezone_seconds = LogicTime.TimeZoneOffset.TotalSeconds
  local finish_local_time = first_finish_time + timezone_seconds
  local finish_game_day = math.floor((finish_local_time - cross_day_seconds) / seconds_per_day)
  local unlock_local_time = (finish_game_day + days) * seconds_per_day + cross_day_seconds
  return unlock_local_time - timezone_seconds
end

function npc_house_order_module:refresh_order_unlock_countdown(text_component, unlock_timestamp, last_text)
  if not unlock_timestamp or is_null(text_component) then
    return unlock_timestamp, last_text
  end
  local remain_seconds = math.max(0, unlock_timestamp - TimeUtil.ServerUtcTimeSeconds)
  local remain_text = UIUtil.format_left_time(remain_seconds)
  if remain_text ~= last_text then
    UIUtil.set_text_by_id(text_component, "MiYouZhuApp_ComplexNotReach", remain_text)
    last_text = remain_text
  end
  if remain_seconds <= 0 then
    return nil, nil
  end
  return unlock_timestamp, last_text
end

function npc_house_order_module:is_order_state_visible(order)
  return order.OrderStateCase == MitaiDecorationOrder.OrderStateOneofCase.Visible
end

function npc_house_order_module:is_order_state_unreleased(order)
  return order.OrderStateCase == MitaiDecorationOrder.OrderStateOneofCase.Release
end

function npc_house_order_module:is_order_state_accepted(order)
  return order.OrderStateCase == MitaiDecorationOrder.OrderStateOneofCase.Accept
end

function npc_house_order_module:is_order_state_finished(order)
  return order.OrderStateCase == MitaiDecorationOrder.OrderStateOneofCase.Finish
end

function npc_house_order_module:get_order_state(order)
  if self:is_order_state_finished(order) then
    return 2
  elseif self:is_order_state_accepted(order) then
    return 1
  elseif self:is_order_state_unreleased(order) or self:is_order_state_visible(order) then
    return 0
  end
  return -1
end

function npc_house_order_module:get_state_time(order)
  if self:is_order_state_finished(order) then
    return order.Finish.FinishTimestamp
  elseif self:is_order_state_accepted(order) then
    return order.Accept.AcceptTimestamp
  elseif self:is_order_state_unreleased(order) then
    return order.Release.ReleaseTimestamp
  elseif self:is_order_state_visible(order) then
    return order.Visible.VisibleTimestamp
  end
  return 0
end

function npc_house_order_module:get_sort_order(order)
  if self:is_order_state_accepted(order) then
    return 1
  elseif self:is_order_state_unreleased(order) then
    return 0
  elseif self:is_order_state_visible(order) then
    return 2
  end
  return 0
end

function npc_house_order_module:is_order_read(order_id)
  return red_point_module:is_recorded_with_id(red_point_module.red_point_type.npc_house_unread_order, order_id)
end

function npc_house_order_module:mark_order_as_read(order_id)
  red_point_module:record_with_id(red_point_module.red_point_type.npc_house_unread_order, order_id)
end

function npc_house_order_module:has_unread_orders()
  local orders = list_to_table(CsMiTaiModuleUtil.orders)
  for _, order in ipairs(orders) do
    local quest_cfg = self:get_npc_design_quest_cfg(order.OrderCfgId)
    if quest_cfg and self:is_order_state_unreleased(order) and not self:is_order_read(order.OrderCfgId) then
      return true
    end
  end
  return false
end

function npc_house_order_module:get_current_best_furniture()
  local cur_order = CsMiTaiModuleUtil.curOrder
  if not cur_order then
    return {}
  end
  local req_list = self:get_house_order_req_list(cur_order.OrderCfgId)
  if not req_list then
    return {}
  end
  local best_furniture = {}
  for _, req_cfg in ipairs(req_list) do
    if req_cfg and req_cfg.requiretype == 2 then
      local furniture_id = tonumber(req_cfg.paramstr)
      if furniture_id then
        table.insert(best_furniture, {
          id = furniture_id,
          count = req_cfg.number,
          index = req_cfg.index
        })
      end
    end
  end
  return best_furniture
end

function npc_house_order_module:get_furniture_cfg(furniture_id)
  if not furniture_id then
    return nil
  end
  local furniture_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), furniture_id)
  if not furniture_cfg then
    Logger.LogWarning(string.format("找不到家具配置，ID: %d", furniture_id))
    return nil
  end
  return furniture_cfg
end

function npc_house_order_module:get_score_cap_cfg(quest_id)
  local cfgs = ExcelDataUtil.get_table(typeof(BNpcScoreComponentCapCfg))
  local quest_cfgs = {}
  if cfgs then
    for _, cfg in pairs(cfgs) do
      if cfg.quest_id == quest_id then
        table.insert(quest_cfgs, cfg)
      end
    end
  end
  return quest_cfgs
end

function npc_house_order_module:get_request_display_name(req_cfg)
  if req_cfg == nil then
    return ""
  end
  if string.is_valid(req_cfg.display) then
    return req_cfg.display
  end
  local param_id = tonumber(req_cfg.paramstr)
  if param_id == nil then
    return ""
  end
  if req_cfg.requiretype == 1 then
    return TagUtil.get_tag_name_in_game(param_id)
  elseif req_cfg.requiretype == 2 then
    local cfg = item_module:get_cfg_by_id(param_id)
    if cfg then
      return cfg.name
    end
  end
  return ""
end

function npc_house_order_module:get_request_display_num(satisfied_count, number, color_idx)
  local fmt_satisfied = TextMapFormatUtil.FormatInteger(satisfied_count)
  local fmt_number = TextMapFormatUtil.FormatInteger(number)
  if color_idx == nil or not self.order_number_color[color_idx] then
    return fmt_satisfied .. "/" .. fmt_number
  end
  local color_list = self.order_number_color[color_idx]
  if number <= satisfied_count then
    return string.format("<color=%s>%s/%s", color_list[2], fmt_satisfied, fmt_number)
  else
    return string.format("<color=%s>%s<color=%s>/%s", color_list[1], fmt_satisfied, color_list[2], fmt_number)
  end
end

return npc_house_order_module
