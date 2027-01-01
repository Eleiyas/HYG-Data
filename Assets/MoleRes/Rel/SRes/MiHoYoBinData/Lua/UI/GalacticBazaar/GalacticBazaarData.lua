galactic_bazaar_module = galactic_bazaar_module or {}
galactic_bazaar_module.bulletin_type = {
  task = 1,
  notice = 2,
  sub_01_panel = 3,
  sub_02_panel = 4
}
local SHOP_SALE_CONDITION_TRACKER_GOAL_DONE = "SHOP_SALE_CONDITION_TRACKER_GOAL_DONE"
local APPRAISAL_ACTIVITY_ID = 2

function galactic_bazaar_module:custom_string_split(str, delimiter, trim_whitespace)
  if not str or str == "" then
    return {}
  end
  delimiter = delimiter or ","
  trim_whitespace = trim_whitespace == nil and true or trim_whitespace
  local result = {}
  local pattern = "([^" .. delimiter .. "]+)"
  for match in string.gmatch(str, pattern) do
    if trim_whitespace then
      match = string.gsub(match, "^%s*(.-)%s*$", "%1")
    end
    if match ~= "" then
      table.insert(result, match)
    end
  end
  return result
end

function galactic_bazaar_module:get_is_first_galactic_bazaar_board()
  return OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateBazaarMarketHub)
end

function galactic_bazaar_module:set_is_first_galactic_bazaar_board()
  if not galactic_bazaar_module:get_is_first_galactic_bazaar_board() then
    CsSceneActivityModuleUtil.FirstInteractBazzarBoard()
  end
end

function galactic_bazaar_module:activity_matching_player_list()
  local player_list = CsSceneActivityModuleUtil.GetActivityMatchPlayerInfoList(galactic_bazaar_module:get_cur_activity_id())
  if player_list then
    self.matching_person_list = list_to_table(player_list)
    self.matching_count = table.count(self.matching_person_list)
  end
end

function galactic_bazaar_module:get_cur_activity_id()
  return CsSceneActivityModuleUtil.GetCurActivityId()
end

function galactic_bazaar_module:get_current_match_activity_id(appraisal_ai_owned)
  local cur_activity = galactic_bazaar_module:get_cur_activity_id()
  if cur_activity == APPRAISAL_ACTIVITY_ID and appraisal_ai_owned then
    return 0
  end
  if CsSceneActivityModuleUtil.IsLocalPlayerInActivityMatchPlayerList(APPRAISAL_ACTIVITY_ID) and not appraisal_ai_owned then
    return APPRAISAL_ACTIVITY_ID
  end
  if cur_activity ~= 0 and CsSceneActivityModuleUtil.IsLocalPlayerInActivityMatchPlayerList(cur_activity) then
    return cur_activity
  end
  return 0
end

function galactic_bazaar_module:get_activity_player_max_count(activity_id)
  local cfg = ExcelDataUtil.get_value(typeof(BShowScheduleCfg), activity_id)
  if not_null(cfg) then
    local info = cfg.participants
    local _, second_num = string.match(info, "([^:]+);([^:]+)")
    return tonumber(second_num) or 0
  end
  return 0
end

function galactic_bazaar_module:get_cur_activity_player_max_count()
  return galactic_bazaar_module:get_activity_player_max_count(galactic_bazaar_module:get_cur_activity_id())
end

function galactic_bazaar_module:dance_activity_dancing_player_list()
  local player_list = CsSceneActivityModuleUtil.GetDancePlayerInfoList(galactic_bazaar_module:get_cur_activity_id())
  if player_list then
    self.dancing_person_list = list_to_table(player_list)
  end
end

function galactic_bazaar_module:get_dancing_action_list()
  local ids_str = ExcelDataUtil.get_value(typeof(BPlayerCfg), 76).value
  ids_str = "1,2,3"
  local ids = self:custom_string_split(ids_str, ",", true)
  local action_list = {}
  for _, id in ipairs(ids) do
    local action_cfg = {
      id = tonumber(id),
      uistate = id - 1
    }
    if action_cfg then
      table.insert(action_list, action_cfg)
    end
  end
  return action_list
end

function galactic_bazaar_module:get_reaction_list()
  local ids_str = ExcelDataUtil.get_value(typeof(BPlayerCfg), 106).paramstr
  local ids = self:custom_string_split(ids_str, ",", true)
  local reaction_list = {}
  for _, id in ipairs(ids) do
    if CsGameplayUtilitiesReactionUtil.CheckReactionUnlock(tonumber(id)) then
      local action_cfg = ExcelDataUtil.get_value(typeof(BReactionCfg), tonumber(id))
      if action_cfg then
        table.insert(reaction_list, action_cfg)
      end
    end
  end
  return reaction_list
end

function galactic_bazaar_module:Get_dance_finish_score_rank()
  local score_list = CsSceneActivityModuleUtil.GetDancePlayerInfoList(galactic_bazaar_module:get_cur_activity_id())
  if score_list then
    self.dance_finish_score_list = list_to_table(score_list)
  end
  local res = {}
  if not self.dance_finish_score_list or #self.dance_finish_score_list == 0 then
    return {
      [player_module:get_player_uid()] = {score = 0, rank = 0}
    }
  end
  table.sort(self.dance_finish_score_list, function(a, b)
    return a.Score > b.Score
  end)
  local cur_rank = 1
  for i, score_data in ipairs(self.dance_finish_score_list) do
    if self.dance_finish_score_list[i - 1] and self.dance_finish_score_list[i - 1].Score > score_data.Score then
      cur_rank = cur_rank + 1
    end
    res[score_data.PlayerUid] = {
      score = score_data.Score,
      rank = cur_rank
    }
  end
  return res
end

function galactic_bazaar_module:get_dance_score_level_list()
  local info = self:get_dance_settlement_info(self.cur_show_player)
  local res = {}
  table.insert(res, {
    name = UIUtil.get_text_by_id("RhythmShow_Evaluate_1"),
    point = info.PerfectCnt
  })
  table.insert(res, {
    name = UIUtil.get_text_by_id("RhythmShow_Evaluate_2"),
    point = info.GoodCnt
  })
  table.insert(res, {
    name = UIUtil.get_text_by_id("RhythmShow_Evaluate_3"),
    point = info.MissCnt
  })
  return res
end

function galactic_bazaar_module:get_dance_appraise(player_uid)
  local info = CsSceneActivityModuleUtil.GetDancePlayerAcoreRankInfo(player_uid)
  if info then
    return info.appraise
  end
  return "D"
end

function galactic_bazaar_module:get_dance_settlement_info(player_uid)
  local settlement_info = CsSceneActivityModuleUtil.GetDancePlayerSettlementInfo(player_uid)
  if settlement_info then
    self.dance_settlement_info = settlement_info
  end
  return self.dance_settlement_info
end

function galactic_bazaar_module:get_dance_settlement_info_slider()
  self.settlement_info_list = list_to_table(CsSceneActivityModuleUtil.GetDancePlayerSettlementInfo())
  if #self.settlement_info_list < 1 then
    return nil
  end
  local total_score = 0
  for _, settlement_info in ipairs(self.settlement_info_list) do
    total_score = total_score + settlement_info.CurScore
  end
  total_score = total_score + self.settlement_info_list[1].TeamScore
  return total_score
end

function galactic_bazaar_module:_build_dance_music_cache()
  local music_table = ExcelDataUtil.get_table(typeof(BDanceMusicCfg))
  if not music_table then
    self._dance_music_list = {}
    self._dance_music_diffi_map = {}
    return
  end
  local ids = {}
  for music_id, _ in pairs(music_table) do
    table.insert(ids, music_id)
  end
  table.sort(ids)
  local list = {}
  local diffi_map = {}
  for _, music_id in ipairs(ids) do
    local rows = music_table[music_id]
    local first = rows and rows[0]
    if first then
      table.insert(list, {
        id = music_id,
        name = first.name or "",
        theme = first.theme or "",
        is_unlock = galactic_bazaar_module:get_dance_music_unlock(music_id),
        best_score = galactic_bazaar_module:get_dance_music_history_best_score(music_id)
      })
      diffi_map[music_id] = rows
    end
  end
  self._dance_music_list = list
  self._dance_music_diffi_map = diffi_map
end

function galactic_bazaar_module:_clear_dance_music_cache()
  self._dance_music_list = nil
  self._dance_music_diffi_map = nil
  self._music_rank_cache = nil
end

function galactic_bazaar_module:get_dance_music_list()
  if not self._dance_music_list then
    self:_build_dance_music_cache()
  end
  return self._dance_music_list
end

function galactic_bazaar_module:get_dance_music_diffi_cfg(music_id, level)
  if not self._dance_music_diffi_map then
    self:_build_dance_music_cache()
  end
  local by_level = self._dance_music_diffi_map[music_id]
  return by_level and by_level[level] or nil
end

function galactic_bazaar_module:get_dance_music_name(music_id)
  if not music_id then
    return ""
  end
  local row = self:get_dance_music_diffi_cfg(music_id, 0)
  if row and row.name then
    return row.name
  end
  local list = self:get_dance_music_list()
  for _, entry in ipairs(list) do
    if entry.id == music_id then
      return entry.name or ""
    end
  end
  return ""
end

function galactic_bazaar_module:get_dance_music_preview_music(music_id)
  if not music_id then
    return ""
  end
  if not self._dance_music_diffi_map then
    self:_build_dance_music_cache()
  end
  local by_level = self._dance_music_diffi_map[music_id]
  if not by_level then
    return ""
  end
  for level = 0, 2 do
    local row = by_level[level]
    if row and string.is_valid(row.previewmusic) then
      return row.previewmusic
    end
  end
  return ""
end

function galactic_bazaar_module:_get_music_rank_thresholds(music_id, level)
  self._music_rank_cache = self._music_rank_cache or {}
  self._music_rank_cache[music_id] = self._music_rank_cache[music_id] or {}
  local cached = self._music_rank_cache[music_id][level]
  if cached then
    return cached
  end
  local thresholds = {}
  local rank_table = ExcelDataUtil.get_table(typeof(BMusicRankCfg))
  local all_rows = rank_table and rank_table[music_id]
  if all_rows then
    for _, row in pairs(all_rows) do
      if row.level == level and row.point and row.point ~= "" then
        local first = string.match(row.point, "([^,]+)")
        local point_min = tonumber(first)
        if point_min then
          table.insert(thresholds, {
            point = point_min,
            name = row.name or "",
            showvideo = row.showvideo or "",
            rewardid = row.rewardid or 0
          })
        end
      end
    end
    table.sort(thresholds, function(a, b)
      return a.point < b.point
    end)
  end
  self._music_rank_cache[music_id][level] = thresholds
  return thresholds
end

function galactic_bazaar_module:get_dance_appraise_by_score(score, music_id, level)
  music_id = music_id or CsSceneActivityModuleUtil.GetDanceMusicId(self:get_cur_activity_id())
  if not music_id then
    return "D"
  end
  level = level or self:get_dance_music_diffi()
  local thresholds = self:_get_music_rank_thresholds(music_id, level)
  local appraise = "D"
  for _, entry in ipairs(thresholds) do
    if score >= entry.point then
      appraise = entry.name
    else
      break
    end
  end
  return appraise
end

function galactic_bazaar_module:get_dance_music_id()
  return self._music_id or 1
end

function galactic_bazaar_module:set_dance_music_id(music_id)
  self._music_id = music_id
end

function galactic_bazaar_module:get_dance_music_diffi()
  return self._music_diffi or 0
end

function galactic_bazaar_module:set_dance_music_diffi(diffi)
  self._music_diffi = diffi
end

function galactic_bazaar_module:get_settlement_support_score()
  return 0
end

function galactic_bazaar_module:get_bulletin_list()
  local bulletin_list = ExcelDataUtil.get_table(typeof(BMarketBulletinCfg))
  self.bulletin_list = {}
  if bulletin_list then
    local list = dic_to_list_table(bulletin_list)
    for _, bulletin in pairs(list) do
      if bulletin.id == 7 then
        if little_corner_module:get_current_valid_activity() ~= 0 then
          table.insert(self.bulletin_list, bulletin)
        end
      else
        table.insert(self.bulletin_list, bulletin)
      end
    end
  end
  table.sort(self.bulletin_list, function(a, b)
    return a.id < b.id
  end)
  return self.bulletin_list
end

function galactic_bazaar_module:get_dance_shop_list()
  self.dance_shop_list = {}
  local added = {}
  local shop_list = list_to_table(CsSceneActivityModuleUtil.GetBazzarShopGoodsList())
  for _, goods_id in ipairs(shop_list) do
    local goods_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), goods_id)
    if goods_cfg then
      table.insert(self.dance_shop_list, goods_cfg)
      added[goods_cfg.id] = true
    end
  end
  for support_id, _ in pairs(ExcelDataUtil.get_table(typeof(BStoreDetailSupportCfg))) do
    if not added[support_id] and self:check_good_locked(support_id) then
      local goods_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), support_id)
      if goods_cfg then
        table.insert(self.dance_shop_list, goods_cfg)
      end
    end
  end
  return self.dance_shop_list
end

function galactic_bazaar_module:get_good_lock_tips(good_id)
  local support_cfg = ExcelDataUtil.get_value(typeof(BStoreDetailSupportCfg), good_id)
  if not support_cfg then
    return ""
  end
  return support_cfg.locktips or ""
end

function galactic_bazaar_module:get_good_lock_progress(good_id)
  local cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), good_id)
  if not cfg or cfg.saleconditiontype ~= SHOP_SALE_CONDITION_TRACKER_GOAL_DONE then
    return 0, 0
  end
  local params = self:custom_string_split(cfg.saleconditionparams)
  local tracker_id = tonumber(params[1])
  local progress_index = tonumber(params[2]) or 0
  if not tracker_id then
    return 0, 0
  end
  local tracker_cfg = CsTrackerModuleUtil.GetTrackerCfgById(tracker_id)
  if not tracker_cfg then
    return 0, 0
  end
  local target = list_to_table(tracker_cfg.goalprogresslist)[progress_index + 1] or 0
  local tracker_data = CsTrackerModuleUtil.GetTrackerDataByCfgId(tracker_id)
  local current = tracker_data and tracker_data.Condition and tracker_data.Condition.TriggerCount or 0
  return current, target
end

function galactic_bazaar_module:check_good_sold_out(good_id)
  local cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), good_id)
  if cfg.limittype ~= 0 then
    local buy_count = CsSceneActivityModuleUtil.GetBazzarBuyGoodsCount(cfg.id)
    if buy_count >= cfg.availcount then
      return true
    else
      return false
    end
  else
    return false
  end
end

function galactic_bazaar_module:check_good_locked(good_id)
  local cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), good_id)
  if not cfg or cfg.saleconditiontype ~= SHOP_SALE_CONDITION_TRACKER_GOAL_DONE then
    return false
  end
  local params = self:custom_string_split(cfg.saleconditionparams)
  local tracker_id = tonumber(params[1])
  local progress_index = tonumber(params[2]) or 0
  if not tracker_id then
    return false
  end
  local tracker_cfg = CsTrackerModuleUtil.GetTrackerCfgById(tracker_id)
  if not tracker_cfg then
    return false
  end
  local progress_list = list_to_table(tracker_cfg.goalprogresslist)
  local target_progress = progress_list[progress_index + 1]
  if not target_progress then
    return false
  end
  local tracker_data = CsTrackerModuleUtil.GetTrackerDataByCfgId(tracker_id)
  if not tracker_data or not tracker_data.Condition then
    return true
  end
  return target_progress > tracker_data.Condition.TriggerCount
end

function galactic_bazaar_module:get_market_task_cfg(task_id)
  local cfg = ExcelDataUtil.get_value(typeof(BMarketTaskCfg), task_id)
  return cfg
end

function galactic_bazaar_module:get_random_pool_cfg(id)
  local cfg = ExcelDataUtil.get_value(typeof(BRandomPoolCfg), id)
  return list_to_table(cfg)
end

function galactic_bazaar_module:get_startup_tasks()
  return CsSceneActivityModuleUtil.GetBazzarStartupTaskMap()
end

function galactic_bazaar_module:cache_completed_startup_task()
  self._local_taken_startup_reward_ids = nil
  if CsSceneActivityModuleUtil.IsBazzarStartupRewardTaken() then
    return
  end
  local startup_task_map = CsSceneActivityModuleUtil.GetBazzarStartupTaskMap()
  if self.cached_completed_task == nil then
    self.cached_completed_task = {}
    for k, v in pairs(startup_task_map) do
      self.cached_completed_task[k] = v.IsCompleted
    end
  else
    for k, v in pairs(startup_task_map) do
      local task_pre_state = self.cached_completed_task[k]
      if task_pre_state ~= v.IsCompleted and v.IsCompleted == true then
        if not self.new_completed_startup_task then
          self.new_completed_startup_task = {}
        end
        self.new_completed_startup_task[k] = true
      end
      self.cached_completed_task[k] = v.IsCompleted
    end
  end
  lua_event_module:send_event(lua_event_module.event_type.on_galactic_new_startup_task_completed_state_changed)
end

function galactic_bazaar_module:get_new_completed_startup_task()
  return self.new_completed_startup_task
end

function galactic_bazaar_module:clear_new_completed_startup_task()
  if self.new_completed_startup_task then
    self.new_completed_startup_task = nil
    lua_event_module:send_event(lua_event_module.event_type.on_galactic_new_startup_task_completed_state_changed)
  end
end

function galactic_bazaar_module:get_startup_tasks_cfg(id)
  local cfg = ExcelDataUtil.get_value(typeof(BMarketStartUpTaskCfg), id)
  return cfg
end

function galactic_bazaar_module:get_startup_reward_cfg(id)
  local cfg = ExcelDataUtil.get_value(typeof(BMarketStartUpRewardCfg), id)
  return cfg
end

function galactic_bazaar_module:mark_startup_point_reward_taken(reward_cfg_id)
  if not reward_cfg_id or reward_cfg_id <= 0 then
    return
  end
  self._local_taken_startup_reward_ids = self._local_taken_startup_reward_ids or {}
  self._local_taken_startup_reward_ids[reward_cfg_id] = true
end

function galactic_bazaar_module:has_startup_point_reward_can_take()
  if CsSceneActivityModuleUtil.IsBazzarStartupRewardTaken() then
    return false
  end
  local completed_count = CsSceneActivityModuleUtil.GetBazzarStartupCompletedTaskCount() or 0
  if completed_count <= 0 then
    return false
  end
  local taken_map = {}
  for _, reward_cfg_id in ipairs(list_to_table(CsSceneActivityModuleUtil.GetBazzarTakenStartupRewardIdList()) or {}) do
    taken_map[reward_cfg_id] = true
  end
  for reward_cfg_id in pairs(self._local_taken_startup_reward_ids or {}) do
    taken_map[reward_cfg_id] = true
  end
  for key, cfg in pairs(ExcelDataUtil.get_table(typeof(BMarketStartUpRewardCfg)) or {}) do
    local need_count = cfg.needTaskCount or cfg.needtaskcount
    local cfg_id = cfg and cfg.id or key
    if need_count and 0 < need_count and completed_count >= need_count and not taken_map[cfg_id] then
      return true
    end
  end
  return false
end

function galactic_bazaar_module:has_daily_task_reward_can_take()
  local daily_tasks = list_to_table(CsSceneActivityModuleUtil.GetBazzarDailyTaskList())
  for _, task in ipairs(daily_tasks) do
    if task.IsCompleted and task.TakeRewardTime == 0 then
      return true
    end
  end
  return false
end

local SCHEDULE_PREPARE, SCHEDULE_RUNNING = 3, 4
galactic_bazaar_module._ai_helper_no_used_time = -1
galactic_bazaar_module._ai_helper_countdown_time = 0

function galactic_bazaar_module:is_ai_helper_blocked()
  return self._ai_helper_blocked == true
end

function galactic_bazaar_module:_set_ai_helper_blocked(blocked)
  if self:is_ai_helper_blocked() == blocked then
    return
  end
  self._ai_helper_blocked = blocked
  self._ai_helper_reply_valid = false
  lua_event_module:send_event(lua_event_module.event_type.on_appraisal_ai_help_block_changed)
  if blocked then
    UIUtil.show_tips_by_text_id("Appraisal_ActionButtonBlocked")
  end
end

function galactic_bazaar_module:_reset_ai_helper_round()
  self._ai_helper_countdown_time = 0
  self._ai_helper_no_used_time = -1
  self._ai_helper_reply_valid = false
  self:_set_ai_helper_blocked(false)
end

function galactic_bazaar_module:sync_ai_helper_round()
  local status = CsSceneActivityModuleUtil.GetActivityScheduleStatus(APPRAISAL_ACTIVITY_ID)
  if status ~= SCHEDULE_PREPARE and status ~= SCHEDULE_RUNNING then
    return
  end
  local started = CsSceneActivityModuleUtil.GetStatusStartTime(status)
  if started <= 0 or self._ai_helper_schedule == status and self._ai_helper_round_start == started then
    return
  end
  local same_round = status == SCHEDULE_RUNNING and self._ai_helper_schedule == SCHEDULE_PREPARE and self._ai_helper_prepare_start ~= nil and CsSceneActivityModuleUtil.GetStatusStartTime(SCHEDULE_PREPARE) == self._ai_helper_prepare_start
  if not same_round then
    self:_reset_ai_helper_round()
  end
  self._ai_helper_schedule = status
  self._ai_helper_round_start = started
  self._ai_helper_prepare_start = status == SCHEDULE_PREPARE and started or nil
end

function galactic_bazaar_module:_on_appraisal_ai_help_enabled(enabled)
  local status = CsSceneActivityModuleUtil.GetActivityScheduleStatus(APPRAISAL_ACTIVITY_ID)
  if status ~= SCHEDULE_PREPARE and status ~= SCHEDULE_RUNNING or not CsSceneActivityModuleUtil.IsInActivityPlayerList(APPRAISAL_ACTIVITY_ID) then
    return
  end
  self:sync_ai_helper_round()
  self:_set_ai_helper_blocked(not enabled)
end

function galactic_bazaar_module:get_ai_helper_no_used_time()
  return self._ai_helper_no_used_time
end

function galactic_bazaar_module:set_ai_helper_no_used_time(time)
  self._ai_helper_no_used_time = time
end

function galactic_bazaar_module:get_ai_helper_countdown_time()
  return self._ai_helper_countdown_time
end

function galactic_bazaar_module:set_ai_helper_countdown_time(time)
  self._ai_helper_countdown_time = time
end

function galactic_bazaar_module:on_ai_helper_option_req()
  self._ai_helper_reply_valid = true
  self._ai_helper_countdown_time = self:get_appraisal_time_const().ai_help_cd
  self._ai_helper_no_used_time = -1
end

function galactic_bazaar_module:can_show_ai_helper_reply()
  return self._ai_helper_reply_valid and not self:is_ai_helper_blocked()
end

function galactic_bazaar_module:get_ai_helper_state()
  if self._ai_helper_countdown_time > 0 then
    return 2
  end
  local time_const = self:get_appraisal_time_const()
  if self._ai_helper_no_used_time ~= -1 and self._ai_helper_no_used_time >= time_const.ai_help_no_used_time then
    return 1
  end
  return 0
end

function galactic_bazaar_module:sync_ai_helper_to_panel(panel)
  self:sync_ai_helper_round()
  local state = self:get_ai_helper_state()
  panel:set_ai_help_state(state)
  if state == 2 then
    local time_const = self:get_appraisal_time_const()
    panel:set_ai_cd(math.ceil(self._ai_helper_countdown_time), self._ai_helper_countdown_time / time_const.ai_help_cd)
  end
end

function galactic_bazaar_module:sync_chat_type_to_panel(panel, stage_data)
  if is_null(panel) or is_null(stage_data) then
    return
  end
  if stage_data.Stage == galactic_bazaar_module.AppraisalUIStage.Ready or stage_data.Stage == galactic_bazaar_module.AppraisalUIStage.Preheat then
    panel:set_chat_type(2)
    return
  end
  local can_input = stage_data.SpokespersonUid == player_module:get_player_uid() or stage_data.SpokespersonUid == 0
  panel:set_chat_type(can_input and 1 or 2)
end

function galactic_bazaar_module:update_ai_helper(deltaTime)
  local ai_state_change, ai_cd, ai_cd_fill
  if self._ai_helper_countdown_time > 0 then
    self._ai_helper_countdown_time = self._ai_helper_countdown_time - deltaTime
    if self._ai_helper_countdown_time <= 0 then
      self._ai_helper_countdown_time = 0
      self._ai_helper_no_used_time = 0
      ai_state_change = 0
    end
    local time_const = self:get_appraisal_time_const()
    ai_cd = math.ceil(self._ai_helper_countdown_time)
    ai_cd_fill = self._ai_helper_countdown_time / time_const.ai_help_cd
  end
  if self._ai_helper_no_used_time ~= -1 then
    self._ai_helper_no_used_time = self._ai_helper_no_used_time + deltaTime
    if self._ai_helper_no_used_time >= self:get_appraisal_time_const().ai_help_no_used_time then
      ai_state_change = 1
    end
  end
  return ai_state_change, ai_cd, ai_cd_fill
end

function galactic_bazaar_module:get_appraisal_time_const()
  if table.count(self._appraisal_time_const) == 0 then
    self._appraisal_time_const = {
      stage_transition = 0,
      solo_countdown = 0,
      mixed_countdown = 0,
      ai_help_no_used_time = 0,
      settle_skip_time = 0,
      ai_help_cd = 0,
      daily_sell_count = 0
    }
    self._appraisal_time_const.stage_transition = ExcelDataUtil.get_value(typeof(BAppraisalGlobalCfg), 17).value
    self._appraisal_time_const.solo_countdown = ExcelDataUtil.get_value(typeof(BAppraisalGlobalCfg), 18).value
    self._appraisal_time_const.mixed_countdown = ExcelDataUtil.get_value(typeof(BAppraisalGlobalCfg), 19).value
    self._appraisal_time_const.ai_help_no_used_time = ExcelDataUtil.get_value(typeof(BAppraisalGlobalCfg), 20).value
    self._appraisal_time_const.settle_skip_time = ExcelDataUtil.get_value(typeof(BAppraisalGlobalCfg), 14).value
    self._appraisal_time_const.ai_help_cd = ExcelDataUtil.get_value(typeof(BAppraisalGlobalCfg), 8).value
    self._appraisal_time_const.daily_sell_count = ExcelDataUtil.get_value(typeof(BAppraisalGlobalCfg), 9).value
  end
  return self._appraisal_time_const
end

function galactic_bazaar_module:set_appraisal_time_const(key, value)
  self._appraisal_time_const[key] = value
end

function galactic_bazaar_module:get_appraisal_settle_info()
  return self._appraisal_settle_info
end

function galactic_bazaar_module:set_appraisal_settle_info(info)
  self._appraisal_settle_info = info
end

function galactic_bazaar_module:get_dance_shop_page_data()
  if is_null(self._dance_shop_page_data) then
    self._dance_shop_page_data = {}
    local page_list = {}
    local page_data = ExcelDataUtil.get_table(typeof(BBazzarShopPageCfg))
    for _, page_cfg in ipairs(page_data) do
      local page_id = page_cfg.pagetype
      if not page_list[page_id] then
        page_list[page_id] = {}
      end
      table.insert(page_list[page_id], page_cfg)
    end
    for page_id, page_cfg_list in pairs(page_list) do
      table.sort(page_cfg_list, function(a, b)
        return a.id < b.id
      end)
      table.insert(self._dance_shop_page_data, {id = page_id, page_cfg_list = page_cfg_list})
    end
    table.sort(self._dance_shop_page_data, function(a, b)
      return a.id < b.id
    end)
  end
  return self._dance_shop_page_data
end

function galactic_bazaar_module:get_cur_stage_info()
  return self._cur_stage_info
end

function galactic_bazaar_module:set_cur_stage_info(info)
  self._cur_stage_info = info
end

return galactic_bazaar_module
