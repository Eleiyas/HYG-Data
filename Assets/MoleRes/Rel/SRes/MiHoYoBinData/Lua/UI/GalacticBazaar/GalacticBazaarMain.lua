galactic_bazaar_module = galactic_bazaar_module or {}
local DANCE_ACTIVITY_ID = 1
local APPRAISAL_AI_HELP_ENABLED_EVENT = 4143

function galactic_bazaar_module:add_event()
  galactic_bazaar_module:remove_event()
  self._events = {}
  self._events[EventID.SceneActivity.OnSceneActivityJoin] = pack(self, galactic_bazaar_module._init_match_state)
  self._events[EventID.SceneActivity.OnSceneActivityCancelJoinResult] = pack(self, galactic_bazaar_module._on_cancel_join_result)
  self._events[EventID.SceneActivity.LuaCloseGalacticBazaarMatchingDialog] = pack(self, galactic_bazaar_module._on_close_match_dialog)
  self._events[EventID.SceneActivity.OnSceneActivityPlayerChanged] = pack(self, galactic_bazaar_module._on_scene_activity_player_changed)
  self._events[APPRAISAL_AI_HELP_ENABLED_EVENT] = pack(self, galactic_bazaar_module._on_appraisal_ai_help_enabled)
  self._events[EventID.SceneActivity.SwitchAppraisalUIStage] = pack(self, galactic_bazaar_module._on_switch_appraisal_ui_stage)
  self._events[EventID.SceneActivity.AppraisalSettleInfoNotify] = pack(self, galactic_bazaar_module._on_appraisal_settle_info_notify)
  self._events[EventID.BazzarStartupTaskChanged] = pack(self, galactic_bazaar_module._on_bazzar_starup_task_changed)
  self._events[EventID.onAfterLanguageChange] = pack(self, galactic_bazaar_module._on_after_language_change)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function galactic_bazaar_module:_on_after_language_change()
  galactic_bazaar_module:_clear_dance_music_cache()
end

function galactic_bazaar_module:_init_match_state(activity_id)
  activity_id = tonumber(activity_id) or 0
  if activity_id <= 0 then
    return
  end
  if activity_id == galactic_bazaar_module:get_cur_activity_id() then
    galactic_bazaar_module._match_state = true
  end
  galactic_bazaar_module:request_open_match_dialog(activity_id)
  if UIIdleDetectManagerIns ~= nil and UIIdleDetectManagerIns.main_active then
    EventCenter.Broadcast(EventID.SceneActivity.LuaOpenMatchPanel, activity_id)
  end
end

function galactic_bazaar_module:request_open_match_dialog(activity_id)
  activity_id = tonumber(activity_id) or 0
  if 0 < activity_id then
    galactic_bazaar_module._pending_open_match_dialog_activity_id = activity_id
    galactic_bazaar_module._pending_open_match_dialog_membership_observed = CsSceneActivityModuleUtil.IsLocalPlayerInActivityMatchPlayerList(activity_id)
  end
end

function galactic_bazaar_module:consume_pending_open_match_dialog(activity_id)
  if galactic_bazaar_module._pending_open_match_dialog_activity_id ~= activity_id then
    return false
  end
  galactic_bazaar_module._pending_open_match_dialog_activity_id = 0
  galactic_bazaar_module._pending_open_match_dialog_membership_observed = false
  return true
end

function galactic_bazaar_module:clear_pending_open_match_dialog(activity_id)
  if activity_id == nil or galactic_bazaar_module._pending_open_match_dialog_activity_id == activity_id then
    galactic_bazaar_module._pending_open_match_dialog_activity_id = 0
    galactic_bazaar_module._pending_open_match_dialog_membership_observed = false
  end
end

function galactic_bazaar_module:_on_cancel_join_result(data)
  if data ~= nil and data.value2 == 1 then
    galactic_bazaar_module:clear_pending_open_match_dialog(data.value1)
  end
end

function galactic_bazaar_module:_on_close_match_dialog()
  galactic_bazaar_module:clear_pending_open_match_dialog()
end

function galactic_bazaar_module:_on_scene_activity_player_changed(activity_id)
  galactic_bazaar_module:_check_dance_match_changed(activity_id)
  local pending_activity_id = galactic_bazaar_module._pending_open_match_dialog_activity_id
  if pending_activity_id == 0 or pending_activity_id ~= activity_id then
    return
  end
  if CsSceneActivityModuleUtil.IsLocalPlayerInActivityMatchPlayerList(activity_id) then
    galactic_bazaar_module._pending_open_match_dialog_membership_observed = true
  elseif galactic_bazaar_module._pending_open_match_dialog_membership_observed then
    galactic_bazaar_module:clear_pending_open_match_dialog(activity_id)
  end
  if activity_id == galactic_bazaar_module:get_cur_activity_id() then
    galactic_bazaar_module:activity_matching_player_list()
  end
end

function galactic_bazaar_module:_reset_dance_match_snapshot()
  galactic_bazaar_module._last_dance_match_leader_uid = 0
  galactic_bazaar_module._last_dance_match_music_id = 0
  galactic_bazaar_module._last_dance_match_difficulty = 0
end

function galactic_bazaar_module:_check_dance_match_changed(activity_id)
  if activity_id ~= DANCE_ACTIVITY_ID then
    return
  end
  local prev_leader_uid = galactic_bazaar_module._last_dance_match_leader_uid or 0
  local prev_music_id = galactic_bazaar_module._last_dance_match_music_id or 0
  local prev_difficulty = galactic_bazaar_module._last_dance_match_difficulty or 0
  local cur_leader_uid, cur_music_id, cur_difficulty = 0, 0, 0
  if CsSceneActivityModuleUtil.IsLocalPlayerInActivityMatchPlayerList(activity_id) then
    cur_leader_uid = CsSceneActivityModuleUtil.GetDanceMatchLeaderUid(activity_id)
    cur_music_id = CsSceneActivityModuleUtil.GetDanceMatchMusicId(activity_id)
    cur_difficulty = CsSceneActivityModuleUtil.GetDanceMatchDifficulty(activity_id)
  end
  galactic_bazaar_module._last_dance_match_leader_uid = cur_leader_uid
  galactic_bazaar_module._last_dance_match_music_id = cur_music_id
  galactic_bazaar_module._last_dance_match_difficulty = cur_difficulty
  local my_uid = player_module:get_player_uid()
  if prev_leader_uid ~= 0 and prev_leader_uid ~= my_uid and cur_leader_uid == my_uid then
    UIUtil.show_tips_by_text_id("RhythmShow_BecomeLeader")
  end
  local song_changed = prev_music_id ~= 0 and cur_music_id ~= 0 and (prev_music_id ~= cur_music_id or prev_difficulty ~= cur_difficulty)
  if song_changed and cur_leader_uid ~= 0 and cur_leader_uid ~= my_uid then
    local diffi_cfg = galactic_bazaar_module:get_dance_music_diffi_cfg(cur_music_id, cur_difficulty)
    UIUtil.show_tips_by_text_id("RHYTHMSHOW_HOST_CHANGED_SONG", galactic_bazaar_module:get_dance_music_name(cur_music_id), diffi_cfg and diffi_cfg.leveldesc or "")
  end
end

function galactic_bazaar_module:set_match_state(state)
  galactic_bazaar_module._match_state = state
end

function galactic_bazaar_module:set_match_state_to_open_tool(state)
  galactic_bazaar_module._match_state_to_open_tool = state
end

function galactic_bazaar_module:get_match_state_to_open_tool()
  return galactic_bazaar_module._match_state_to_open_tool
end

function galactic_bazaar_module:get_match_state()
  return galactic_bazaar_module._match_state
end

function galactic_bazaar_module:_apply_dancing_context(args)
  self.dancing_context = args
  self.dancing_action = args.reactionAction
  self.is_show_score = args.IsShowScore
  self.cur_show_player_uid = args.PlayerUid
  self.pre_count_down = is_null(args.PreCountDown) and 0 or args.PreCountDown
end

function galactic_bazaar_module:open_dancing_panel(args)
  if is_null(args) then
    return
  end
  self:_apply_dancing_context(args)
  local page = UIManagerInstance:is_show("UI/GalacticBazaar/GalacticBazaarDancingPage")
  if page then
    if not page.is_active and not is_null(page.binder) then
      UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarDancingPage", "dancing")
    end
    page:_open_dancing_panel(self.dancing_action)
    return
  end
  UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarDancingPage", "dancing")
end

function galactic_bazaar_module:ensure_dancing_panel(args)
  if is_null(args) then
    return
  end
  local page = UIManagerInstance:is_show("UI/GalacticBazaar/GalacticBazaarDancingPage")
  if page and page:is_dancing_panel_ready(args) then
    return
  end
  self:open_dancing_panel(args)
end

function galactic_bazaar_module:open_dance_finished_panel(args)
  self.cur_show_player = tonumber(args)
  local page = UIManagerInstance:is_show("UI/GalacticBazaar/GalacticBazaarDancingPage")
  if page then
    page:open_dance_finished_panel()
  else
    UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarDancingPage", "dance_finished")
  end
end

function galactic_bazaar_module:show_cheer_score_showcase(cheer)
  local page = UIManagerInstance:is_show("UI/GalacticBazaar/GalacticBazaarDancingPage")
  if page then
    page:show_cheer_score_showcase(cheer)
  else
    self._pending_cheer = cheer
    UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarDancingPage", "cheer_showcase")
  end
end

function galactic_bazaar_module:open_dance_settlement_page()
  self.cur_player_settlement_info = galactic_bazaar_module:get_dance_settlement_info(player_module:get_player_uid())
  self.cur_player_appraise = galactic_bazaar_module:get_dance_appraise(self.cur_player_settlement_info.PlayerUid)
  self.music_id = CsSceneActivityModuleUtil.GetDanceMusicId(galactic_bazaar_module:get_cur_activity_id())
  self.rank = galactic_bazaar_module:Get_dance_finish_score_rank()[self.cur_player_settlement_info.PlayerUid]
  self.total_score = galactic_bazaar_module:get_dance_settlement_info_slider()
  UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarDanceSettlementPage")
end

function galactic_bazaar_module:get_dance_music_history_best_score(music_id)
  return CsSceneActivityModuleUtil.GetMusicDifficultyHighestScore(music_id) or {}
end

function galactic_bazaar_module:get_dance_music_unlock(music_id)
  return true
end

local CHEER_PAGE_PATH = "UI/GalacticBazaar/GalacticbazaarSupportPage"

function galactic_bazaar_module:open_cheer_page(args)
  if args == nil or is_null(args) or args.reactionAction == nil then
    return nil
  end
  galactic_bazaar_module:close_support_entrance_info()
  local page = UIManagerInstance:is_show(CHEER_PAGE_PATH)
  if page then
    page:on_cheer_open_event(args)
    return page
  end
  local _, opened = UIManagerInstance:open(CHEER_PAGE_PATH, args)
  return opened
end

function galactic_bazaar_module:close_cheer_page()
  local page = UIManagerInstance:is_show(CHEER_PAGE_PATH)
  if page then
    page:close_self()
  end
end

local SUPPORT_ENTRANCE_INFO_PATH = "UI/GalacticBazaar/GalacticbazaarSupportEntranceInfo"

function galactic_bazaar_module:open_support_entrance_info()
  UIManagerInstance:open(SUPPORT_ENTRANCE_INFO_PATH)
end

function galactic_bazaar_module:close_support_entrance_info()
  local page = UIManagerInstance:is_show(SUPPORT_ENTRANCE_INFO_PATH)
  if page then
    page:close_self()
  end
end

function galactic_bazaar_module:close_all_other_pages()
  local history_chat_page = UIManagerInstance:is_show("UI/ChatMain/HistoryChatPage")
  if history_chat_page then
    history_chat_page:close_self()
  end
  local page = UIManagerInstance:is_show("UI/ChatAction/ChatActionDialog")
  if page then
    page:close_self()
  end
end

function galactic_bazaar_module:open_appraisal_stage_transition_info(stage, countdown)
  local data = {stage = stage, time = countdown}
  if self._cur_appraisal_stage == stage or stage == galactic_bazaar_module.AppraisalUIStage.Showcase then
    return
  end
  self._cur_appraisal_stage = stage
  UIManagerInstance:open("UI/GalacticBazaar/Appraisal/AppraisalTransitionInfo", data)
end

function galactic_bazaar_module:_on_switch_appraisal_ui_stage(info)
  local stage = info.Stage
  self:sync_ai_helper_round()
  galactic_bazaar_module:set_cur_stage_info(info)
  galactic_bazaar_module:close_all_other_pages()
  if stage < 0 then
    stage = galactic_bazaar_module.AppraisalUIStage.SpeakingSolo
  else
    self:switch_appraisal_ui_stage(info)
    if stage == galactic_bazaar_module.AppraisalUIStage.SpeakingSolo then
      return
    end
  end
  self:open_appraisal_stage_transition_info(stage, galactic_bazaar_module:get_appraisal_time_const().stage_transition)
end

function galactic_bazaar_module:_on_appraisal_settle_info_notify(info)
  galactic_bazaar_module:set_appraisal_settle_info(info)
end

function galactic_bazaar_module:open_settle()
  CsCoroutineManagerUtil.InvokeAfterFrames(1, function()
    local info = {
      TodayTopic = "11",
      HighestPrice = 9999,
      RewardCount = 0,
      RealPrice = 1000,
      TodaySellCount = 0
    }
    UIManagerInstance:open("UI/GalacticBazaar/Appraisal/AppraisalComfirmSellDialog", info)
  end)
end

function galactic_bazaar_module:switch_appraisal_ui_stage(info)
  local stage = info.Stage
  local page = UIManagerInstance:is_show("UI/GalacticBazaar/Appraisal/AppraisalChattingPage")
  if page then
    page:refresh(info)
  else
    page = UIManagerInstance:open("UI/GalacticBazaar/Appraisal/AppraisalChattingPage", info)
  end
end

function galactic_bazaar_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function galactic_bazaar_module:generate_and_refreshitems(uiwindow, pool, item_datas, prefab_transform, parent_transform, item_cls, refresh_callback)
  if is_null(uiwindow) or is_null(pool) or is_null(prefab_transform) or is_null(parent_transform) then
    Logger.LogWarning("common item tool - required parameters are null")
    return
  end
  if is_null(pool) then
    Logger.LogWarning("item_pool is null")
    return
  end
  self:reset_items(pool.active, pool.pool)
  pool.active = {}
  for id, item_data in pairs(item_datas) do
    self:add_item(uiwindow, pool.pool, pool.active, prefab_transform, parent_transform, item_cls, item_data, refresh_callback)
  end
end

function galactic_bazaar_module:add_item(uiwindow, item_pool, active_items, prefab_transform, parent_transform, panel_class, item_data, refresh_callback)
  if is_null(uiwindow) or is_null(item_pool) or is_null(active_items) or is_null(prefab_transform) or is_null(parent_transform) then
    Logger.LogWarning(" required parameters are null")
    return nil
  end
  local item
  if 0 < #item_pool then
    item = table.remove(item_pool)
  else
    if is_null(prefab_transform.gameObject) then
      Logger.LogWarning(" prefab_transform.gameObject is null")
      return nil
    end
    local obj = UIUtil.load_prefab_set_parent(prefab_transform.gameObject, parent_transform)
    if is_null(obj) then
      Logger.LogWarning("failed to load prefab")
      return nil
    end
    if panel_class then
      item = uiwindow:add_panel(panel_class, obj)
      if is_null(item) then
        Logger.LogWarning(" failed to add panel")
        return nil
      end
    else
      item = obj
    end
  end
  if item.trans then
    item.trans:SetParent(parent_transform)
    item.trans:SetAsLastSibling()
    item:set_active(true)
  else
    item.transform:SetParent(parent_transform)
    item.transform:SetAsLastSibling()
    UIUtil.set_active(item, true)
  end
  if refresh_callback and type(refresh_callback) == "function" then
    refresh_callback(item, item_data)
  end
  table.insert(active_items, item)
  return item
end

function galactic_bazaar_module:reset_items(active_items, item_pool)
  for _, item in ipairs(active_items) do
    if item.trans then
      item:set_active(false)
    else
      UIUtil.set_active(item, false)
    end
    table.insert(item_pool, item)
  end
  active_items = {}
end

function galactic_bazaar_module:get_gouhuo_state()
  return self._gouhuo_state or 0
end

function galactic_bazaar_module:set_gouhuo_state(state)
  self._gouhuo_state = state
end

function galactic_bazaar_module:_on_bazzar_starup_task_changed()
  galactic_bazaar_module:cache_completed_startup_task()
end

return galactic_bazaar_module
