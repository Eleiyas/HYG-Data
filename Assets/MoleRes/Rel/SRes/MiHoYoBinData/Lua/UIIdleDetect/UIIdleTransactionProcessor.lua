local M = G.Class("UIIdleTransactionProcessor")
M.transaction_stage = {
  main_active_after_daily_process = 1,
  main_active_after_main_level_loading = 2,
  main_active_after_loading = 3
}
local loading_page_paths = {
  "UI/Loading/LoadingPage",
  "UI/Loading/SimpleLoadingPage",
  "UI/Loading/StarExploreLoadingPage",
  "UI/VX/CommonTransitionPage_1"
}
local star_friend_social_page_cls = "UI/Friend/StarFriendSocialPage"
local favour_level_tip_cls = "UI/NpcFavour/NpcFavourLevelUpTip/NpcFavourLevelUpTip"
local favour_task_tip_cls = "UI/NpcFavour/FavorTaskTip/FavorTaskTip"
local favour_tip_classes = {favour_level_tip_cls, favour_task_tip_cls}

local function is_unawaited_reward_dialog(extra_data)
  if type(extra_data) ~= "table" then
    return false
  end
  return extra_data.callback == nil and extra_data.after_close_callback == nil
end

local favour_deferred_dialog_filters = {
  ["UI/Item/GetItemCommonDialog"] = is_unawaited_reward_dialog
}
local favour_dialog_defer_timeout = 20
local MOVE_LOCK_FAILSAFE_SECONDS = 3

local function lock_move_for_dialog(owner, tag)
  if owner._dialog_move_lock_timer ~= nil then
    CsTimerManagerUtil.StopTimer(owner._dialog_move_lock_timer)
  end
  EntityUtil.set_player_move(false)
  owner._dialog_move_lock_timer = CsTimerManagerUtil.StartTimer(MOVE_LOCK_FAILSAFE_SECONDS, function()
    owner._dialog_move_lock_timer = nil
    EntityUtil.set_player_move(true)
    Logger.LogError(string.format("[MoveLockFailsafe] UIIdleTransactionProcessor(%s) 3s未释放强制解锁", tag))
  end, 0, 1)
end

local function unlock_move_for_dialog(owner, is_handover)
  if owner._dialog_move_lock_timer ~= nil then
    CsTimerManagerUtil.StopTimer(owner._dialog_move_lock_timer)
    owner._dialog_move_lock_timer = nil
  end
  if not is_handover then
    EntityUtil.set_player_move(true)
  end
end

local function is_favour_tip_busy()
  for _, class_name in ipairs(favour_tip_classes) do
    if UIManagerInstance:is_singleton_window_busy(class_name) then
      return true
    end
  end
  return false
end

local function is_loading_page_showing()
  for _, page_path in ipairs(loading_page_paths) do
    if UIManagerInstance:is_show(page_path) ~= nil then
      return true
    end
  end
  return false
end

function M:init()
  self._events = nil
  self._is_loading = false
  self._loading_finish_serial = 0
  self._pending_daily_refresh = false
  self:_add_event()
  self.npc_favour_level_up_data = {}
  self.npc_favour_task_data = {}
  self.npc_move_out_confirm_data = {}
  self._is_showing_move_out_confirm = false
  self.npc_favour_data = {}
  self.app_unlock_data = {}
  self.join_activity_id = 0
  self.npc_bubble_data_list = {}
  self.remove_npc_bubble_data_list = {}
  self._has_foot_step_archpor_rest_tip = false
  self.new_moonlet_data = {}
  self._pending_npc_house_order_tip = false
  self.new_reaction_data = {}
  self.lantern_riddle_active_tip_data = {}
  self._current_phone_call_npc_id = 0
  self._co_scope = nil
  self._transactions = {}
  self._daily_process_done = self:_is_scene_ready_for_daily_popup()
  self._is_showing_favor_level_up = false
  self._force_show_favour_level_up_pending = false
  self._is_showing_delivery_reward = false
  self._delivery_reward_waiting = false
  self._favour_dialog_defer_stall_time = 0
  self._favour_dialog_defer_released = false
  if UIManagerInstance ~= nil then
    UIManagerInstance:set_deferred_open_gate(self:_create_favour_dialog_gate())
  end
end

function M:destroy()
  self._force_show_favour_level_up_pending = false
  if UIManagerInstance ~= nil then
    UIManagerInstance:set_deferred_open_gate(nil)
    UIManagerInstance:clear_deferred_opens()
  end
  self:_remove_event()
  self:_clear_coroutine_scope()
end

function M:_add_event()
  self:_remove_event()
  self._events = {}
  self._events[EventID.showFavourTip] = pack(self, M._on_npc_favour_level_up)
  self._events[EventID.ShowFavorTaskTips] = pack(self, M._on_npc_favour_task_tip)
  self._events[EventID.OnNpcResidentsChangeCancelled] = pack(self, M._on_npc_residents_change_cancelled)
  self._events[EventID.CanShowFavourLevelUp] = pack(self, M._set_can_show_favour_level_up_tip)
  self._events[EventID.OnNpcFavourIncrease] = pack(self, M._on_npc_favour_increase)
  self._events[EventID.LuaRefreshPhoneCallEffect] = pack(self, M._on_refresh_phone_call_effect)
  self._events[EventID.OnArchporDataCached] = pack(self, M._on_archpor_data_cached)
  self._events[EventID.LuaOpenStateNotify] = pack(self, M._on_open_state_notify)
  self._events[EventID.SceneActivity.OnSceneActivityJoin] = pack(self, M._on_scene_activity_join)
  self._events[EventID.OnNpcBubbleShow] = pack(self, M._on_show_npc_bubble)
  self._events[EventID.OnNpcBubbleRemove] = pack(self, M._on_remove_npc_bubble)
  self._events[EventID.LuaOverHeadHintShowState] = pack(self, M._on_change_overhead_hint_show_state)
  self._events[EventID.LuaShowFootStepArchporRestTip] = pack(self, M.on_foot_step_archpor_rest_tip)
  self._events[EventID.FriendNewMoonletCreate] = pack(self, M.on_new_moonlets_created)
  self._events[EventID.MitaiDecorationOrderRelease] = pack(self, M._on_new_npc_house_order_notify)
  self._events[EventID.LuaShowNewReactionTip] = pack(self, M._on_show_new_reaction_tip)
  self._events[EventID.LuaSetLoadingState] = pack(self, M._on_loading_state_change)
  self._events[EventID.LuaSetTransitionLoadingState] = pack(self, M._on_loading_state_change)
  self._events[EventID.LuaShowDispatchAwardsTip] = pack(self, M._on_show_dispatch_awards_tip)
  self._events[EventID.LuaShowStarBayUnlockTip] = pack(self, M._on_show_star_bay_unlock_tip)
  self._events[EventID.LuaShowLanternRiddleActiveTip] = pack(self, M._on_show_lantern_riddle_active_tip)
  self._events[EventID.LuaShowSpringFestivalCornerOpenTip] = pack(self, M._on_show_spring_festival_corner_open_tip)
  self._events[EventID.beforeLoadingUIFinish] = pack(self, M._on_before_loading_ui_finish)
  self._events[EventID.onDailyProcessEnd] = pack(self, M._on_daily_process_end)
  self._events[EventID.onDailyRefresh] = pack(self, M._on_daily_refresh)
  self._events[EventID.SpringFestivalDailyRefreshNotify] = pack(self, M._on_spring_festival_daily_refresh)
  self._events[EventID.OnSocialGiftInboxChanged] = pack(self, M._on_social_gift_changed)
  self._events[EventID.OnSocialGiftReceivedPush] = pack(self, M._on_social_gift_changed)
  self._events[EventID.OnSecretSantaUpdate] = pack(self, M._on_secret_santa_update)
  self._events[EventID.LuaOnDeliveryRewardEnqueued] = pack(self, M._on_delivery_reward_changed)
  self._events[EventID.LuaOnPaySessionEnd] = pack(self, M._on_delivery_reward_changed)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function M:_remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function M:tick(deltaTime)
  if self._force_show_favour_level_up_pending then
    self:_try_force_show_favour_level_up_tip()
  end
  self:_update_favour_dialog_defer_timeout(deltaTime)
  self:_tick_delivery_reward_waiting()
end

function M:_create_favour_dialog_gate()
  return {
    filters = favour_deferred_dialog_filters,
    is_blocking = function()
      return self:_is_favour_dialog_gate_blocking()
    end,
    can_release = function()
      return not is_loading_page_showing()
    end
  }
end

function M:_is_favour_dialog_gate_blocking()
  if not Config.enable_favour_dialog_defer or self._favour_dialog_defer_released then
    return false
  end
  if UIIdleDetectManagerIns:has_favour_presentation() then
    return true
  end
  if is_favour_tip_busy() or self._is_showing_move_out_confirm then
    return true
  end
  return false
end

function M:_is_favour_chain_waiting()
  if is_favour_tip_busy() or self._is_showing_move_out_confirm then
    return true
  end
  if is_loading_page_showing() or not UIIdleDetectManagerIns.main_idle then
    return true
  end
  return CsPerformanceManagerUtil ~= nil and CsPerformanceManagerUtil.IsPerformanceShowing()
end

function M:_update_favour_dialog_defer_timeout(delta_time)
  if not UIIdleDetectManagerIns:has_favour_presentation() then
    self._favour_dialog_defer_released = false
    self._favour_dialog_defer_stall_time = 0
    return
  end
  if self._favour_dialog_defer_released or 0 >= UIManagerInstance:get_deferred_open_count() or self:_is_favour_chain_waiting() then
    self._favour_dialog_defer_stall_time = 0
    return
  end
  self._favour_dialog_defer_stall_time = self._favour_dialog_defer_stall_time + delta_time
  if self._favour_dialog_defer_stall_time < favour_dialog_defer_timeout then
    return
  end
  self._favour_dialog_defer_released = true
  self._favour_dialog_defer_stall_time = 0
  Logger.LogWarning(string.format("[FavourDialogDefer] presentation 疑似泄漏，超时放行暂缓弹窗：presentation=%d deferred=%d level_up=%d task=%d move_out=%d", UIIdleDetectManagerIns:get_favour_presentation_count(), UIManagerInstance:get_deferred_open_count(), #self.npc_favour_level_up_data, #self.npc_favour_task_data, #self.npc_move_out_confirm_data))
end

function M:_on_loading_state_change(is_loading)
  local was_loading = self._is_loading
  self._is_loading = is_loading
  if is_loading then
    self._force_show_favour_level_up_pending = false
    return
  end
  if was_loading then
    self._loading_finish_serial = self._loading_finish_serial + 1
  end
  self:_try_show_favour_level_up_tip_after_loading(1.0)
  self:_try_process_transactions(self.transaction_stage.main_active_after_main_level_loading)
  self:_try_process_transactions(self.transaction_stage.main_active_after_loading)
  self:_try_show_pass_daily_reward()
  self:_try_show_delivery_reward()
end

function M:_on_before_loading_ui_finish()
  self._pending_daily_refresh = false
  self._daily_process_done = false
end

function M:_on_daily_process_end()
  self._daily_process_done = true
  self:_try_process_transactions(self.transaction_stage.main_active_after_daily_process)
  self:_try_show_pass_daily_reward()
  self:_try_show_delivery_reward()
end

function M:_on_daily_refresh()
  if CsNetManagerUtil and CsNetManagerUtil.isReLogin then
    return
  end
  if self._is_loading or is_loading_page_showing() then
    return
  end
  self._pending_daily_refresh = true
  self:_try_start_daily_refresh_process()
end

function M:_try_start_daily_refresh_process()
  if not self._pending_daily_refresh or not UIIdleDetectManagerIns.main_active then
    return false
  end
  if self._is_loading or is_loading_page_showing() then
    return false
  end
  self._daily_process_done = false
  if not CsUIUtil.TryRequestDailyRefreshProcess() then
    self._daily_process_done = true
    return false
  end
  self._pending_daily_refresh = false
  return true
end

function M:_enqueue_transaction(transaction)
  if transaction == nil or transaction.key == nil or transaction.stage == nil or transaction.execute == nil then
    return
  end
  for _, existing_transaction in ipairs(self._transactions) do
    if existing_transaction.key == transaction.key then
      if transaction.merge then
        transaction.merge(self, existing_transaction, transaction)
      end
      self:_try_process_transactions(transaction.stage)
      return
    end
  end
  table.insert(self._transactions, transaction)
  self:_try_process_transactions(transaction.stage)
end

function M:enqueue_after_loading_transaction(key, execute)
  if not string.is_valid(key) or execute == nil then
    return
  end
  self:_enqueue_transaction({
    key = key,
    stage = self.transaction_stage.main_active_after_loading,
    loading_finish_serial = self._loading_finish_serial + 1,
    callback = execute,
    merge = M._merge_after_loading_transaction,
    execute = M._execute_after_loading_transaction
  })
end

function M:_merge_after_loading_transaction(existing_transaction, new_transaction)
  existing_transaction.loading_finish_serial = new_transaction.loading_finish_serial
  existing_transaction.callback = new_transaction.callback
end

function M:_execute_after_loading_transaction(transaction)
  if self._loading_finish_serial < transaction.loading_finish_serial then
    return false
  end
  return transaction.callback()
end

function M:enqueue_after_daily_process_transaction(key, callback)
  if not string.is_valid(key) or callback == nil then
    return
  end
  self:_enqueue_transaction({
    key = key,
    stage = self.transaction_stage.main_active_after_daily_process,
    callback = callback,
    merge = M._merge_callback_transaction,
    execute = M._execute_callback_transaction
  })
end

function M:_merge_callback_transaction(existing_transaction, new_transaction)
  existing_transaction.callback = new_transaction.callback
end

function M:_execute_callback_transaction(transaction)
  return transaction.callback()
end

function M:_try_process_transactions(stage)
  if not self:_can_process_transaction_stage(stage) then
    return false
  end
  local index = 1
  local has_processed = false
  while index <= #self._transactions do
    local transaction = self._transactions[index]
    if transaction and transaction.stage == stage then
      local success = transaction.execute(self, transaction)
      if success then
        table.remove(self._transactions, index)
        has_processed = true
      else
        index = index + 1
      end
    else
      index = index + 1
    end
  end
  return has_processed
end

function M:_can_process_transaction_stage(stage)
  if stage == self.transaction_stage.main_active_after_daily_process then
    return UIIdleDetectManagerIns.main_active and self._daily_process_done and self:_is_scene_ready_for_daily_popup()
  end
  if stage == self.transaction_stage.main_active_after_main_level_loading then
    return self:_can_process_main_level_loading_transaction()
  end
  if stage == self.transaction_stage.main_active_after_loading then
    return self:_can_process_after_loading_transaction()
  end
  return false
end

function M:_is_main_page_hud_ready()
  return UIIdleDetectManagerIns.main_active and not is_loading_page_showing()
end

function M:_can_process_main_level_loading_transaction()
  if not self:_is_main_page_hud_ready() then
    return false
  end
  if GameSceneUtility == nil or not GameSceneUtility.HasScene() then
    return false
  end
  return GameSceneUtility.GetCurrentSceneType() == GameSceneType.MainLevel
end

function M:_can_process_after_loading_transaction()
  return self:_is_main_page_hud_ready() and GameSceneUtility ~= nil and GameSceneUtility.HasScene() and GameSceneUtility.IsCurrentSceneReady()
end

function M:_is_scene_ready_for_daily_popup()
  if is_loading_page_showing() then
    return false
  end
  if GameSceneUtility == nil then
    return true
  end
  if not GameSceneUtility.HasScene() then
    return false
  end
  local scene_type = GameSceneUtility.GetCurrentSceneType()
  if scene_type == GameSceneType.Login or scene_type == GameSceneType.Logo then
    return false
  end
  return GameSceneUtility.IsCurrentSceneReady()
end

function M:_try_show_pass_daily_reward()
  if CsGameStoreModuleUtil.IsNull() or not CsGameStoreModuleUtil.HasDailyRewardNotify() then
    return false
  end
  if CsNetManagerUtil and CsNetManagerUtil.isReLogin then
    return false
  end
  if not self:_can_process_transaction_stage(self.transaction_stage.main_active_after_daily_process) then
    return false
  end
  curio_emporium_module:open_daily_reward_dialog()
  return true
end

local get_item_common_dialog_cls = "UI/Item/GetItemCommonDialog"
local pass_daily_reward_dialog_cls = "UI/CurioEmporium/DailyReward/PassDailyRewardDialog"
local full_screen_video_page_cls = "UI/Video/FullScreenVideoPage"
local delivery_reward_title_text_id = "Curio_Receive_Tip"

function M:_on_delivery_reward_changed()
  self:_try_show_delivery_reward()
end

function M:_is_delivery_reward_blocked()
  if UIManagerInstance:is_singleton_window_busy(get_item_common_dialog_cls) or UIManagerInstance:is_singleton_window_busy(pass_daily_reward_dialog_cls) then
    return true
  end
  if UIManagerInstance:is_singleton_window_busy(full_screen_video_page_cls) then
    return true
  end
  if CsPerformanceManagerUtil ~= nil and CsPerformanceManagerUtil.IsPerformanceShowing() then
    return true
  end
  if CsCutsceneManagerUtil ~= nil and not CsCutsceneManagerUtil.IsNull() and not is_null(CsCutsceneManagerUtil.CurrRunningTask) then
    return true
  end
  if CsTutorialManagerUtil ~= nil and not CsTutorialManagerUtil.IsNull() and CsTutorialManagerUtil.isTutorialRunning then
    return true
  end
  return false
end

function M:_tick_delivery_reward_waiting()
  if not self._delivery_reward_waiting then
    return
  end
  if self:_is_delivery_reward_blocked() then
    return
  end
  self._delivery_reward_waiting = false
  self:_try_show_delivery_reward()
end

function M:_try_show_delivery_reward()
  if self._is_showing_delivery_reward then
    return false
  end
  if CsGameStoreModuleUtil.IsNull() or not CsGameStoreModuleUtil.HasPendingDeliveryReward() then
    return false
  end
  if CsNetManagerUtil and CsNetManagerUtil.isReLogin then
    return false
  end
  if CsGameStoreModuleUtil.IsPaying then
    return false
  end
  if not self._daily_process_done or not self:_is_scene_ready_for_daily_popup() then
    return false
  end
  if UIManagerInstance:get_is_clearing() then
    return false
  end
  if self:_is_delivery_reward_blocked() then
    self._delivery_reward_waiting = true
    return false
  end
  self._delivery_reward_waiting = false
  local reward = CsGameStoreModuleUtil.PopPendingDeliveryReward()
  if is_null(reward) then
    return false
  end
  local items = {}
  local count = reward.items and reward.items.Count or 0
  for i = 0, count - 1 do
    local entry = reward.items[i]
    local item_id = tonumber(entry.id) or 0
    local item_count = tonumber(entry.count) or 0
    if 0 < item_id and 0 < item_count then
      table.insert(items, {id = item_id, num = item_count})
    end
  end
  if #items <= 0 then
    Logger.LogWarning("[UIIdleTransactionProcessor] delivery reward has no items, configId=" .. tostring(reward.configId))
    return self:_try_show_delivery_reward()
  end
  self._is_showing_delivery_reward = true
  local guid = item_module:open_get_item_common_dialog(items, {
    title_text_id = delivery_reward_title_text_id,
    after_close_callback = function()
      self._is_showing_delivery_reward = false
      self:_try_show_delivery_reward()
    end
  })
  if guid == nil then
    Logger.LogWarning("[UIIdleTransactionProcessor] open delivery reward dialog failed, configId=" .. tostring(reward.configId))
    self._is_showing_delivery_reward = false
    return false
  end
  return true
end

function M:try_process_transaction_on_idle()
  if not UIIdleDetectManagerIns.main_idle then
    return
  end
  if CsPerformanceManagerUtil ~= nil and CsPerformanceManagerUtil.IsPerformanceShowing() then
    return
  end
  self:_try_show_social_gift_tip()
  if self:_try_show_delivery_reward() then
    return
  end
  if self:try_show_moonlet() then
    return
  end
  if self:_try_show_favour_exp_tip() then
    return
  end
  if self:_try_show_move_out_confirm() then
    return
  end
  if self:_try_show_favour_task_tip() then
    return
  end
  local success = self:_try_show_favour_level_up_tip_with_delay(1.0)
  if success then
    return
  end
  if UIIdleDetectManagerIns:has_favour_presentation() then
    return
  end
  self:_try_update_phone_call_dialog()
end

function M:try_process_transaction_on_active()
  if not UIIdleDetectManagerIns.main_active then
    return
  end
  self:_try_show_favour_exp_tip()
  self:_try_show_move_out_confirm()
  self:_try_show_favour_task_tip()
  self:try_show_app_unlock_tip()
  self:try_show_moonlet()
  self:_try_open_match_panel()
  self:_try_process_transactions(self.transaction_stage.main_active_after_daily_process)
  self:_try_process_transactions(self.transaction_stage.main_active_after_main_level_loading)
  self:_try_process_transactions(self.transaction_stage.main_active_after_loading)
  self:_try_show_pass_daily_reward()
  self:_try_show_delivery_reward()
  self:try_show_new_reaction_tips()
  self:_try_show_social_gift_tip()
end

function M:on_main_page_become_idle()
  self:try_process_transaction_on_idle()
  self:_try_tick_archpor_drop()
  self:_try_show_luka_get_perform()
  self:_try_show_foot_step_archpor_rest_tip()
  self:try_show_npc_decoration_order()
end

function M:on_main_page_become_active()
  if self:_try_start_daily_refresh_process() then
    return
  end
  self:try_process_transaction_on_active()
end

function M:on_main_page_become_non_idle()
  self:_close_phone_call_dialog()
end

function M:on_main_page_become_non_active()
  self:_close_app_unlock_tip()
end

function M:on_bubble_scene_become_active()
  self:_try_show_npc_bubble()
  self:_try_remove_npc_bubble()
end

function M:on_overhead_hint_show_state_change()
  self:_try_change_overhead_hint_show_state()
end

function M:_on_npc_favour_level_up(data)
  table.insert(self.npc_favour_level_up_data, data)
  self._can_show_level_up_tip = true
  self:_try_show_favour_level_up_tip()
end

function M:_try_show_favour_level_up_tip()
  if self._force_show_favour_level_up_pending then
    return self:_try_force_show_favour_level_up_tip()
  end
  if UIManagerInstance:get_is_clearing() or is_favour_tip_busy() then
    return false
  end
  if is_loading_page_showing() then
    return false
  end
  if not UIIdleDetectManagerIns.main_idle or not UIManagerInstance:is_main_page_in_idle() then
    return
  end
  if self._can_show_level_up_tip then
    self._is_showing_favor_level_up = false
    if #self.npc_favour_level_up_data > 0 then
      local data = {
        level_up_data = self.npc_favour_level_up_data[1],
        is_force = false
      }
      lock_move_for_dialog(self, "level_up_tip")
      local guid = UIManagerInstance:open(favour_level_tip_cls, data)
      if guid == nil then
        unlock_move_for_dialog(self, false)
        UIIdleDetectManagerIns:finish_favour_presentation(data.level_up_data)
      else
        unlock_move_for_dialog(self, true)
      end
      table.remove(self.npc_favour_level_up_data, 1)
      return guid ~= nil
    else
      self._can_show_level_up_tip = false
    end
  end
  return false
end

function M:_try_show_favour_level_up_tip_with_delay(delay)
  if is_loading_page_showing() then
    return false
  end
  if not UIIdleDetectManagerIns.main_idle then
    return false
  end
  self:_ensure_coroutine_scope()
  if self._favour_level_up_co then
    self._co_scope:cancel(self._favour_level_up_co)
  end
  if self._can_show_level_up_tip then
    if #self.npc_favour_level_up_data > 0 then
      self._favour_level_up_co = self._co_scope:invoke(delay, function()
        self:_try_show_favour_level_up_tip()
      end)
      return true
    else
      self._can_show_level_up_tip = false
    end
  end
  return false
end

function M:_try_show_favour_level_up_tip_after_loading(delay)
  if not self._can_show_level_up_tip or #self.npc_favour_level_up_data <= 0 then
    return false
  end
  self:_ensure_coroutine_scope()
  if self._favour_level_up_co then
    self._co_scope:cancel(self._favour_level_up_co)
  end
  self._favour_level_up_co = self._co_scope:invoke(delay, function()
    self:_try_show_favour_level_up_tip()
  end)
  return true
end

function M:_ensure_coroutine_scope()
  if not self._co_scope then
    self._co_scope = G.New("Common/CoroutineScope")
  end
end

function M:_clear_coroutine_scope()
  if self._co_scope then
    self._co_scope:clear()
  end
  self._favour_level_up_co = nil
end

function M:_try_force_show_favour_level_up_tip()
  if not self._force_show_favour_level_up_pending then
    return false
  end
  if self._is_loading or is_loading_page_showing() or UIManagerInstance:get_is_clearing() then
    return false
  end
  if #self.npc_favour_level_up_data <= 0 then
    self._force_show_favour_level_up_pending = false
    return false
  end
  if is_favour_tip_busy() then
    return false
  end
  local data = {
    level_up_data = self.npc_favour_level_up_data[1],
    is_force = true
  }
  lock_move_for_dialog(self, "force_level_up_tip")
  local guid = UIManagerInstance:open(favour_level_tip_cls, data)
  if guid == nil then
    unlock_move_for_dialog(self, false)
    UIIdleDetectManagerIns:finish_favour_presentation(data.level_up_data)
  else
    unlock_move_for_dialog(self, true)
  end
  table.remove(self.npc_favour_level_up_data, 1)
  self._force_show_favour_level_up_pending = false
  return guid ~= nil
end

function M:force_show_favour_level_up_tip()
  if #self.npc_favour_level_up_data <= 0 then
    return false
  end
  self._force_show_favour_level_up_pending = true
  return self:_try_force_show_favour_level_up_tip()
end

function M:_set_can_show_favour_level_up_tip()
  self._can_show_level_up_tip = true
  self:_try_show_favour_level_up_tip()
end

function M:_on_npc_favour_increase(data)
  if not UIIdleDetectManagerIns:begin_favour_presentation(data) then
    return
  end
  table.insert(self.npc_favour_data, data)
  if data.level > data.prevLevel and npc_favour_module:get_should_show_task(data.npcId, data.level, false) then
    self._is_showing_favor_level_up = true
  else
    self._is_showing_favor_level_up = false
  end
  self:_try_show_favour_exp_tip()
end

function M:_try_show_favour_exp_tip()
  if not UIIdleDetectManagerIns.main_active then
    return
  end
  if #self.npc_favour_data > 0 then
    for i, data in ipairs(self.npc_favour_data) do
      if data then
        lua_event_module:send_event(lua_event_module.event_type.show_favor_increase_effect, data)
      end
    end
    table.clear(self.npc_favour_data)
    return true
  end
end

function M:_on_npc_favour_task_tip(data)
  if is_null(data) or self:is_npc_favour_task_data_repeat(data) then
    UIIdleDetectManagerIns:finish_favour_presentation(data)
    return
  end
  if self:_is_max_level(data) then
    UIIdleDetectManagerIns:finish_favour_presentation(data)
    return
  end
  if self:_enqueue_move_out_confirm(data) then
    self:_try_show_move_out_confirm()
    return
  end
  table.insert(self.npc_favour_task_data, data)
  self:_try_show_favour_task_tip()
end

function M:_is_max_level(data)
  if data then
    return data.level == npc_favour_module:get_npc_max_lv(data.npcId)
  end
end

function M:is_npc_favour_task_data_repeat(data)
  for _, _data in ipairs(self.npc_favour_task_data) do
    if _data and data.npcId == _data.npcId and data.level == _data.level then
      return true
    end
  end
  return false
end

function M:_try_show_favour_task_tip()
  if not UIIdleDetectManagerIns.main_active then
    return
  end
  if UIManagerInstance:get_is_clearing() or is_favour_tip_busy() then
    return false
  end
  if is_loading_page_showing() then
    return false
  end
  if self._is_showing_move_out_confirm then
    return false
  end
  if #self.npc_favour_task_data > 0 then
    local data = {
      level_up_data = self.npc_favour_task_data[1],
      is_force = false
    }
    lock_move_for_dialog(self, "task_tip")
    local guid = UIManagerInstance:open(favour_task_tip_cls, data)
    if guid == nil then
      unlock_move_for_dialog(self, false)
      UIIdleDetectManagerIns:finish_favour_presentation(data.level_up_data)
    else
      unlock_move_for_dialog(self, true)
    end
    table.remove(self.npc_favour_task_data, 1)
    return guid ~= nil
  end
end

function M:_enqueue_move_out_confirm(data)
  if not CsNpcInvitationModuleUtil.IsNpcMovingOut(data.npcId) then
    return false
  end
  for _, exist_data in ipairs(self.npc_move_out_confirm_data) do
    if exist_data.npcId == data.npcId then
      UIIdleDetectManagerIns:finish_favour_presentation(data)
      return true
    end
  end
  table.insert(self.npc_move_out_confirm_data, data)
  return true
end

function M:_try_show_move_out_confirm()
  if self._is_showing_move_out_confirm then
    return false
  end
  if not UIIdleDetectManagerIns.main_active then
    return false
  end
  if UIManagerInstance:get_is_clearing() or is_favour_tip_busy() then
    return false
  end
  if is_loading_page_showing() then
    return false
  end
  while #self.npc_move_out_confirm_data > 0 do
    local data = self.npc_move_out_confirm_data[1]
    local npc_cfg = npc_module:get_npc_cfg(data.npcId)
    if not CsNpcInvitationModuleUtil.IsNpcMovingOut(data.npcId) or is_null(npc_cfg) then
      table.remove(self.npc_move_out_confirm_data, 1)
      UIIdleDetectManagerIns:finish_favour_presentation(data)
    else
      do
        local info_txt = UIUtil.get_text_by_id("NpcHouseMove_FavorFull_CancelMoveOutConfirm", npc_cfg.name)
        local popup = UIUtil.get_confirm_popup()
        popup:set_texts(info_txt, UIUtil.get_text_by_id("NpcHouseMove_FavorFull_CancelMoveOutBtn"), UIUtil.get_text_by_id("NpcHouseMove_FavorFull_ContinueMoveOutBtn"), UIUtil.get_text_by_id("NpcHouseMove_FavorFull_CancelMoveOutTitle"))
        popup:set_callbacks(function()
          self:_on_move_out_confirm_yes(data)
        end, function()
          self:_on_move_out_confirm_dismiss(data)
        end, function()
          self:_on_move_out_confirm_dismiss(data)
        end)
        EntityUtil.set_player_move(false)
        self._is_showing_move_out_confirm = true
        local guid = popup:show()
        table.remove(self.npc_move_out_confirm_data, 1)
        if guid == nil then
          self._is_showing_move_out_confirm = false
          EntityUtil.set_player_move(true)
          UIIdleDetectManagerIns:finish_favour_presentation(data)
        end
        return guid ~= nil
      end
    end
  end
  return false
end

function M:_on_move_out_confirm_yes(data)
  self._is_showing_move_out_confirm = false
  EntityUtil.set_player_move(true)
  UIIdleDetectManagerIns:finish_favour_presentation(data)
  if CsNpcInvitationModuleUtil.IsNpcMovingOut(data.npcId) then
    CsNpcInvitationModuleUtil.RequestCancelNpcMoveOut(data.npcId)
  end
  self:_try_show_favour_task_tip()
end

function M:_on_move_out_confirm_dismiss(data)
  self._is_showing_move_out_confirm = false
  EntityUtil.set_player_move(true)
  UIIdleDetectManagerIns:finish_favour_presentation(data)
  self:_try_show_favour_task_tip()
end

function M:_on_npc_residents_change_cancelled(npc_id)
  self:_try_show_favour_task_tip()
end

function M:_try_tick_archpor_drop()
  CsCompanionStarManagerUtil.TickArchporDrop()
end

function M:_try_show_luka_get_perform()
  CsCompanionStarModuleUtil.TryPlayLukaGetCS()
end

function M:_on_refresh_phone_call_effect(effect)
  self:_try_update_phone_call_dialog()
end

function M:_try_update_phone_call_dialog()
  if not UIIdleDetectManagerIns.main_idle then
    self:_close_phone_call_dialog()
    return false
  end
  local npc_id = CsPhoneCallModuleUtil.GetCurrentNpcId()
  if not npc_id or npc_id <= 0 then
    self:_close_phone_call_dialog()
    return false
  end
  if npc_id == self._current_phone_call_npc_id then
    return true
  end
  self:_close_phone_call_dialog()
  self._current_phone_call_npc_id = npc_id
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.npc_phone_call, {npc_id = npc_id})
  return true
end

function M:_close_phone_call_dialog()
  self._current_phone_call_npc_id = 0
  hud_info_module:remove_hud_info_ui(hud_info_module.hud_ui_type.npc_phone_call)
end

function M:_on_archpor_data_cached()
  if UIManagerInstance:is_main_page_in_idle() then
    self:_try_tick_archpor_drop()
  end
end

function M:_on_open_state_notify(open_state)
  if self.all_phone_app_cfg == nil then
    self.all_phone_app_cfg = {}
    local mobile_phone_cfg_dict = LocalDataUtil.get_table(typeof(PhoneAppButtonCfg)) or {}
    for _, phone_app_cfg in pairs(mobile_phone_cfg_dict) do
      if phone_app_cfg and phone_app_cfg.unlockType == PhoneAppUnlockType.BubbleTip then
        local app_cfg = {
          cfg = phone_app_cfg,
          open_state = phone_app_cfg.openStateType
        }
        table.insert(self.all_phone_app_cfg, app_cfg)
      end
    end
  end
  for _, data in ipairs(self.all_phone_app_cfg) do
    if data and data.open_state and data.open_state == open_state then
      table.insert(self.app_unlock_data, data)
    end
  end
  self:try_show_app_unlock_tip()
end

function M:_on_scene_activity_join(activity_id)
  self.join_activity_id = activity_id
  self:_try_open_match_panel()
end

function M:_try_open_match_panel()
  if not UIIdleDetectManagerIns.main_active then
    return
  end
  if self.join_activity_id <= 0 then
    return
  end
  EventCenter.Broadcast(EventID.SceneActivity.LuaOpenMatchPanel, self.join_activity_id)
  self.join_activity_id = 0
end

function M:_on_show_npc_bubble(bubble_data)
  table.insert(self.npc_bubble_data_list, bubble_data)
  self:_try_show_npc_bubble()
end

function M:_try_show_npc_bubble()
  if not UIIdleDetectManagerIns.bubble_scene_active then
    return
  end
  if #self.npc_bubble_data_list < 1 then
    return
  end
  for _, bubble_data in ipairs(self.npc_bubble_data_list) do
    EventCenter.Broadcast(EventID.LuaOpenBubblePage, bubble_data)
  end
  table.clear(self.npc_bubble_data_list)
end

function M:_on_remove_npc_bubble(guid)
  table.insert(self.remove_npc_bubble_data_list, guid)
  self:_try_remove_npc_bubble()
end

function M:_try_remove_npc_bubble()
  if not UIIdleDetectManagerIns.bubble_scene_active then
    return
  end
  if #self.remove_npc_bubble_data_list < 1 then
    return
  end
  for _, guid in ipairs(self.remove_npc_bubble_data_list) do
    EventCenter.Broadcast(EventID.LuaRemoveBubblePage, guid)
  end
  table.clear(self.remove_npc_bubble_data_list)
end

function M:_on_change_overhead_hint_show_state(is_show)
  self._overhead_hint_show_state = is_show
  self:_try_change_overhead_hint_show_state()
end

function M:on_foot_step_archpor_rest_tip()
  self._has_foot_step_archpor_rest_tip = true
  self:_try_show_foot_step_archpor_rest_tip()
end

function M:_try_show_foot_step_archpor_rest_tip()
  local page = UIManagerInstance:is_show("UI/Loading/LoadingPage")
  if page ~= nil then
    return
  end
  if not UIIdleDetectManagerIns.main_idle then
    return
  end
  if not self._has_foot_step_archpor_rest_tip then
    return
  end
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.archpo_state_change_tip, {group_id = 3})
  self._has_foot_step_archpor_rest_tip = false
end

function M:_try_change_overhead_hint_show_state()
  if not UIIdleDetectManagerIns.public_chat_active then
    return
  end
  if self._overhead_hint_show_state == nil then
    return
  end
  lua_event_module:send_event(lua_event_module.event_type.set_hint_show_state, self._overhead_hint_show_state)
  self._overhead_hint_show_state = nil
end

function M:try_show_app_unlock_tip()
  if not UIIdleDetectManagerIns.main_active then
    self:_close_app_unlock_tip()
    return false
  end
  if #self.app_unlock_data > 0 then
    local data = self.app_unlock_data[1]
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.phone_app_unlock_tip, data)
    table.remove(self.app_unlock_data, 1)
    return true
  end
  return false
end

function M:has_app_unlock_data()
  return self.app_unlock_data and #self.app_unlock_data > 0
end

function M:_close_app_unlock_tip()
  hud_info_module:remove_hud_info_ui(hud_info_module.hud_ui_type.phone_app_unlock_tip)
end

function M:on_new_moonlets_created(data)
  data.is_realtime = not is_loading_page_showing()
  friend_level_module:mark_new_moonlet_unlock(data.uid)
  table.insert(self.new_moonlet_data, data)
  self:try_show_moonlet()
end

function M:has_moonlet_data()
  return self.new_moonlet_data and #self.new_moonlet_data > 0
end

function M:try_show_moonlet()
  if not UIIdleDetectManagerIns.main_active then
    self:_close_new_moonlet_tip()
  end
  if #self.new_moonlet_data <= 0 then
    return false
  end
  if self:_is_moonlet_progress_showing() then
    return false
  end
  while #self.new_moonlet_data > 0 do
    local data = self.new_moonlet_data[1]
    if data.is_realtime then
      if not self:_can_show_moonlet_progress() then
        return false
      end
      table.remove(self.new_moonlet_data, 1)
      if self:_show_moonlet_progress(data) then
        return true
      end
    else
      if not UIIdleDetectManagerIns.main_active then
        return false
      end
      table.remove(self.new_moonlet_data, 1)
      hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.new_moonlet_create_tip, data)
      return true
    end
  end
  return false
end

function M:_can_show_moonlet_progress()
  if UIIdleDetectManagerIns.main_idle then
    return true
  end
  return UIManagerInstance:is_show(star_friend_social_page_cls) ~= nil
end

function M:_show_moonlet_progress(data)
  local uid = data and data.uid
  if uid == nil then
    return false
  end
  local friend_data = social_module:get_friend_info_by_uid(uid)
  if is_null(friend_data) then
    return false
  end
  friend_level_module:open_friend_interact_record(friend_data, true)
  return true
end

function M:_is_moonlet_progress_showing()
  return UIManagerInstance:is_show(friend_level_module.best_friend_interact_record_cls) ~= nil or UIManagerInstance:is_show(friend_level_module.good_friend_interact_record_cls) ~= nil
end

function M:_close_new_moonlet_tip()
  hud_info_module:remove_hud_info_ui(hud_info_module.hud_ui_type.new_moonlet_create_tip)
end

function M:_on_new_npc_house_order_notify(order)
  if self._pending_npc_house_order_tip then
    return
  end
  self._pending_npc_house_order_tip = true
  self:_ensure_coroutine_scope()
  self._co_scope:invoke_next_frame(function()
    self:try_show_npc_decoration_order()
  end)
end

function M:try_show_npc_decoration_order()
  if not self._pending_npc_house_order_tip then
    return false
  end
  if not UIIdleDetectManagerIns.main_idle then
    return false
  end
  if self._is_showing_favor_level_up then
    return false
  end
  self._pending_npc_house_order_tip = false
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.common_info_tip, {
    icon = "UISprite/Load/NpcHouse/MiYouZhu_TipIcon.png",
    text = UIUtil.get_text_by_id("MiYouZhuOrder_Order_Release")
  })
  return true
end

function M:_on_show_new_reaction_tip(ids)
  self.new_reaction_data = ids
  self:try_show_new_reaction_tips()
end

function M:try_show_new_reaction_tips()
  if not UIIdleDetectManagerIns.main_active then
    return false
  end
  if is_null(self.new_reaction_data) then
    return
  end
  lua_event_module:send_event(lua_event_module.event_type.on_new_get_reaction, self.new_reaction_data)
  self.new_reaction_data = nil
end

function M:_on_show_dispatch_awards_tip(args)
  if is_null(args) then
    return
  end
  self:_enqueue_transaction({
    key = "dispatch_awards_tip",
    stage = self.transaction_stage.main_active_after_daily_process,
    payload = list_to_table(args),
    merge = M._merge_dispatch_awards_tip_transaction,
    execute = M._execute_dispatch_awards_tip_transaction
  })
end

function M:_on_show_star_bay_unlock_tip(data)
  local payload = self:_build_star_bay_unlock_tip_payload(data)
  if payload == nil then
    return
  end
  self:_enqueue_transaction({
    key = "star_bay_unlock_tip",
    stage = self.transaction_stage.main_active_after_daily_process,
    payload = {payload},
    merge = M._merge_star_bay_unlock_tip_transaction,
    execute = M._execute_star_bay_unlock_tip_transaction
  })
end

function M:_build_star_bay_unlock_tip_payload(data)
  if is_null(data) or not string.is_valid(data.tipText) then
    return nil
  end
  return {
    npcId = data.npcId,
    tipText = data.tipText,
    showDuration = data.showDuration
  }
end

function M:_merge_star_bay_unlock_tip_transaction(existing_transaction, new_transaction)
  if new_transaction.payload == nil or #new_transaction.payload <= 0 then
    return
  end
  if existing_transaction.payload == nil then
    existing_transaction.payload = {}
  end
  for _, tip_data in ipairs(new_transaction.payload) do
    table.insert(existing_transaction.payload, tip_data)
  end
end

function M:_execute_star_bay_unlock_tip_transaction(transaction)
  if transaction.payload == nil or #transaction.payload <= 0 then
    return true
  end
  for _, tip_data in ipairs(transaction.payload) do
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), tip_data.npcId or 0)
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.common_info_tip, {
      icon = npc_cfg and npc_cfg.iconnamesmall or nil,
      text = tip_data.tipText
    })
  end
  return true
end

function M:_on_show_lantern_riddle_active_tip(data)
  if is_null(data) then
    return
  end
  self:_enqueue_transaction({
    key = "lantern_riddle_active_tip",
    stage = self.transaction_stage.main_active_after_daily_process,
    payload = {data},
    merge = M._merge_lantern_riddle_active_tip_transaction,
    execute = M._execute_lantern_riddle_active_tip_transaction
  })
end

function M:_merge_lantern_riddle_active_tip_transaction(existing_transaction, new_transaction)
  if new_transaction.payload == nil or #new_transaction.payload <= 0 then
    return
  end
  if existing_transaction.payload == nil then
    existing_transaction.payload = {}
  end
  for _, tip_data in ipairs(new_transaction.payload) do
    table.insert(existing_transaction.payload, tip_data)
  end
end

function M:_execute_lantern_riddle_active_tip_transaction(transaction)
  if transaction.payload == nil or #transaction.payload <= 0 then
    return true
  end
  for _, tip_data in ipairs(transaction.payload) do
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.lantern_riddle_active_tip, tip_data)
  end
  return true
end

function M:_on_show_spring_festival_corner_open_tip()
  self:_enqueue_transaction({
    key = "spring_festival_corner_open_tip",
    stage = self.transaction_stage.main_active_after_daily_process,
    execute = M._execute_spring_festival_corner_open_tip_transaction
  })
end

function M:_execute_spring_festival_corner_open_tip_transaction(transaction)
  spring_festival_activity_module:show_pending_corner_open_tips()
  return true
end

function M:_on_spring_festival_daily_refresh(logic_day)
  self:_enqueue_transaction({
    key = "spring_festival_daily_notice",
    stage = self.transaction_stage.main_active_after_daily_process,
    payload = {logic_day = logic_day},
    execute = M._execute_spring_festival_daily_notice
  })
end

function M:_execute_spring_festival_daily_notice(transaction)
  lua_event_module:send_event(lua_event_module.event_type.spring_festival_daily_notice_show, transaction.payload and transaction.payload.logic_day)
  return true
end

function M:_merge_dispatch_awards_tip_transaction(existing_transaction, new_transaction)
  if new_transaction.payload == nil then
    return
  end
  if existing_transaction.payload == nil then
    existing_transaction.payload = {}
  end
  for _, special_interaction_id in ipairs(new_transaction.payload) do
    table.insert(existing_transaction.payload, special_interaction_id)
  end
end

function M:_execute_dispatch_awards_tip_transaction(transaction)
  if transaction.payload == nil or #transaction.payload <= 0 then
    return true
  end
  for _, special_interaction_id in ipairs(transaction.payload) do
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.dispatch_awards_tip, special_interaction_id)
  end
  return true
end

function M:_on_social_gift_changed()
  self:_try_show_social_gift_tip()
end

function M:_try_show_social_gift_tip()
  if not self:_is_main_page_hud_ready() then
    return false
  end
  if theme_season_module == nil then
    return false
  end
  local gift_id = theme_season_module:get_latest_untipped_social_gift_id()
  if gift_id <= 0 then
    return false
  end
  lua_event_module:send_event(lua_event_module.event_type.show_bp_gift_tip, gift_id)
  return true
end

function M:_on_secret_santa_update()
  local current_phase = CsSecretSantaModuleUtil.GetPhase()
  if current_phase ~= ESecretSantaPhase.SecretSantaPhaseClaim then
    return
  end
  if not star_etiquette_module:is_stocking_task_complete() then
    return
  end
  local secret_santa_id = tonumber(CsSecretSantaModuleUtil.GetSecretSantaId()) or 0
  if secret_santa_id == 0 or red_point_module:is_recorded_with_id(red_point_module.red_point_type.secret_santa_claim_tip_shown, secret_santa_id) then
    return
  end
  red_point_module:record_with_id(red_point_module.red_point_type.secret_santa_claim_tip_shown, secret_santa_id)
  self:_enqueue_transaction({
    key = "secret_santa_claim_tip_" .. tostring(secret_santa_id),
    stage = self.transaction_stage.main_active_after_daily_process,
    execute = M._execute_secret_santa_claim_tip_transaction
  })
end

function M:_execute_secret_santa_claim_tip_transaction()
  UIManagerInstance:open("UI/MainActivity_y1/StarEtiquette/StarEtiquetteTipsDialog", {
    text_id = "SantaStocking_Tab_07"
  })
  return true
end

return M
