le_mi_achievement_module = le_mi_achievement_module or {}

function le_mi_achievement_module:_init_data()
  self._all_achieve_data = {}
  self._cur_coin_get_source = nil
  self._all_can_get_group_id = nil
  CsLuaManagerUtil.LuaFunctionRegister:SetIsLeMiAchieveDoneFunc(pack(self, le_mi_achievement_module.c_sharp_call_achieve_on_going))
end

function le_mi_achievement_module:achieve_is_hide(group_id)
  local cfg = le_mi_achievement_module:get_achieve_group_cfg_by_id(group_id)
  if cfg == nil or cfg.ishide == 0 then
    return false
  end
  local server_data = le_mi_achievement_module:get_cur_achieve_data_by_id(group_id)
  if server_data and server_data.GroupStepId <= 1 and not server_data.IsAllRewardTaken and not le_mi_achievement_module:achieve_is_can_get(group_id) then
    return true
  end
  return false
end

function le_mi_achievement_module:set_coin_get_source(data)
  self._cur_coin_get_source = data
end

function le_mi_achievement_module:get_coin_get_source()
  return self._cur_coin_get_source or {}
end

function le_mi_achievement_module:get_cur_achieve_data_by_id(achieve_id)
  return self._all_achieve_data[achieve_id]
end

function le_mi_achievement_module:c_sharp_call_achieve_on_going(achieve_id)
  local achieve = le_mi_achievement_module:get_cur_achieve_data_by_id(achieve_id)
  if is_null(achieve) then
    return false
  end
  CsLuaManagerUtil.LuaFunctionRegister.bLeMiAchieveDone = not achieve.IsAllRewardTaken
end

function le_mi_achievement_module:achieve_is_can_get(id)
  local server_data = le_mi_achievement_module:get_cur_achieve_data_by_id(id)
  if server_data then
    return server_data.CurrentProgress >= server_data.TargetProgress and not server_data.IsAllRewardTaken and server_data.IsDisplay
  end
  return false
end

function le_mi_achievement_module:get_le_mi_app_red_point_state()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateMilestone) then
    return false
  end
  return le_mi_achievement_module:get_achievement_red_point_state() or le_mi_achievement_module:get_foot_step_red_point_state()
end

function le_mi_achievement_module:get_achievement_red_point_state()
  local all_achieve_dict = le_mi_achievement_module:get_all_achieve_dict()
  for _, groupd_id2achieve_ids in pairs(all_achieve_dict) do
    for _, achieve_ids in pairs(groupd_id2achieve_ids) do
      for _, achieve_id in ipairs(achieve_ids) do
        if le_mi_achievement_module:achieve_is_can_get(achieve_id) then
          return true
        end
      end
    end
  end
  return false
end

function le_mi_achievement_module:get_achievement_first_level_red_point_state(main_group_id)
  local all_achieve_dict = le_mi_achievement_module:get_all_achieve_dict()
  local groupd_id2achieve_ids = all_achieve_dict[main_group_id]
  for _, achieve_ids in pairs(groupd_id2achieve_ids) do
    for _, achieve_id in ipairs(achieve_ids) do
      if le_mi_achievement_module:achieve_is_can_get(achieve_id) then
        return true
      end
    end
  end
  return false
end

function le_mi_achievement_module:get_achievement_second_level_red_point_state(main_group_id, second_group_id)
  local all_achieve_dict = le_mi_achievement_module:get_all_achieve_dict()
  local achieve_ids = all_achieve_dict[main_group_id][second_group_id]
  for _, achieve_id in ipairs(achieve_ids) do
    if le_mi_achievement_module:achieve_is_can_get(achieve_id) then
      return true
    end
  end
  return false
end

function le_mi_achievement_module:get_last_achieve_data()
  return CsLeMiAchievementModuleUtil.GetLastAchievementData()
end

function le_mi_achievement_module:is_show_luca_reward(luca_num)
  if not luca_num or luca_num <= 0 then
    return false
  end
  local bottle_num = planet_tree_module:get_owned_upgrade_item_num()
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 212)
  local threshold = cfg and cfg.value or 0
  if 0 < threshold and bottle_num >= threshold then
    return false
  end
  return true
end

function le_mi_achievement_module:get_foot_step_ring_dist()
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 200)
  return cfg and cfg.value or 0
end

function le_mi_achievement_module:get_foot_step_data()
  return CsLeMiAchievementModuleUtil.GetFootStepData()
end

function le_mi_achievement_module:get_total_distance()
  return CsLeMiAchievementModuleUtil.GetTotalDistance() or 0
end

function le_mi_achievement_module:get_total_unread_distance()
  return CsLeMiAchievementModuleUtil.GetTotalUnreadDistance() or 0
end

function le_mi_achievement_module:get_type_distance_list()
  return CsLeMiAchievementModuleUtil.GetTypeDistanceList()
end

function le_mi_achievement_module:get_claimed_rounds()
  return CsLeMiAchievementModuleUtil.GetClaimedRounds() or 0
end

function le_mi_achievement_module:get_foot_step_type_distance(type)
  return CsLeMiAchievementModuleUtil.GetFootStepTypeDistance(type)
end

function le_mi_achievement_module:get_unread_distance(type)
  return CsLeMiAchievementModuleUtil.GetUnreadDistance(type)
end

function le_mi_achievement_module:is_health_step_count_enabled()
  return CsLeMiAchievementModuleUtil.IsHealthStepCountEnabled()
end

function le_mi_achievement_module:get_current_step_count()
  return CsLeMiAchievementModuleUtil.GetCurrentStepCount() or 0
end

function le_mi_achievement_module:request_health_step_count_authorization()
  CsLeMiAchievementModuleUtil.RequestHealthStepCountAuthorization()
end

function le_mi_achievement_module:get_foot_step_completed_rounds()
  local ring_dist = le_mi_achievement_module:get_foot_step_ring_dist()
  if ring_dist <= 0 then
    return 0
  end
  return math.floor(le_mi_achievement_module:get_total_distance() / ring_dist)
end

function le_mi_achievement_module:get_foot_step_progress()
  local ring_dist = le_mi_achievement_module:get_foot_step_ring_dist()
  if ring_dist <= 0 then
    return 0
  end
  local total = le_mi_achievement_module:get_total_distance()
  local completed = math.floor(total / ring_dist)
  if completed > le_mi_achievement_module:get_claimed_rounds() then
    return 1
  end
  return total % ring_dist / ring_dist
end

function le_mi_achievement_module:get_foot_step_red_point_state()
  return le_mi_achievement_module:get_foot_step_completed_rounds() > le_mi_achievement_module:get_claimed_rounds()
end

function le_mi_achievement_module:get_foot_step_reward_cfg_list()
  local list = {}
  local cfg_table = ExcelDataUtil.get_table(typeof(BFootStepRewardCfg))
  if cfg_table then
    for _, cfg in pairs(cfg_table) do
      if cfg then
        table.insert(list, cfg)
      end
    end
    table.sort(list, function(a, b)
      return a.distance < b.distance
    end)
  end
  return list
end

function le_mi_achievement_module:get_foot_step_ring_reward_list()
  local ring_dist = le_mi_achievement_module:get_foot_step_ring_dist()
  if ring_dist <= 0 then
    return {}
  end
  local list = le_mi_achievement_module:get_foot_step_reward_cfg_list()
  if #list == 0 then
    return {}
  end
  local next_dist = (le_mi_achievement_module:get_claimed_rounds() + 1) * ring_dist
  local target_cfg = list[#list]
  for i = 1, #list do
    if next_dist <= list[i].distance then
      target_cfg = list[i]
      break
    end
  end
  return list_to_table(ExcelDataUtil.get_value(typeof(BRandomPoolCfg), target_cfg.randompool)) or {}
end

function le_mi_achievement_module:get_behavior_category_list()
  local list = {}
  local cfg_table = ExcelDataUtil.get_table(typeof(BBehaviorInfoCfg))
  if cfg_table then
    for behavior_id, _ in pairs(cfg_table) do
      table.insert(list, behavior_id)
    end
    table.sort(list)
  end
  return list
end

return le_mi_achievement_module
