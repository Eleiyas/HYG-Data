local M = G.Class("NpcFavourIncreaseHintScene", "UI/OverheadHint/HintSceneBase")
local base = G.HintSceneBase
local loading_page_paths = {
  "UI/Loading/LoadingPage",
  "UI/Loading/SimpleLoadingPage",
  "UI/Loading/StarExploreLoadingPage"
}

local function is_loading_page_showing()
  for _, page_path in ipairs(loading_page_paths) do
    if UIManagerInstance:is_show(page_path) ~= nil then
      return true
    end
  end
  return false
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/NpcFavour/NpcFavourTipScene"
  self.config.type = EUIType.Scene
  self.distance = 3
  self.hint_order = overhead_hint_module.overhead_hint_order.npc_favor_increase
  self.hint_item_cls_name = "UI/OverheadHint/NpcFavourIncreaseHintItem"
  self._transactions = {}
  self._wait_popup_transactions = {}
  self._pending_remove_hint_items = {}
  self._delay_remove_scheduled = false
  self._loading_timer_generation = 0
  self._move_lock_count = 0
  self._is_loading_state = false
  self._loading_state_listener = nil
  self:add_evt_listener(EventID.OnHintHideEvent, pack(self, M.on_hint_remove))
end

function M:on_destroy()
  if self._loading_state_listener ~= nil then
    EventCenter.LuaRemoveListener(EventID.LuaSetLoadingState, self._loading_state_listener)
    self._loading_state_listener = nil
  end
  self:_flush_delay_remove_items()
  self:_end_all_playing_visuals()
  self:_drain_popup_queue()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaSetOverheadHintShowState, pack(self, M._on_overhead_hint_show_state))
  if self._loading_state_listener ~= nil then
    EventCenter.LuaRemoveListener(EventID.LuaSetLoadingState, self._loading_state_listener)
  end
  self._loading_state_listener = pack(self, M._on_loading_state_changed)
  EventCenter.LuaAddListener(EventID.LuaSetLoadingState, self._loading_state_listener)
end

function M:_on_overhead_hint_show_state(is_show)
  if is_show then
    return
  end
  if self:_end_all_playing_visuals() then
    self:_schedule_popup_pump()
  end
  self:remove_all_hint()
end

function M:_on_loading_state_changed(is_loading)
  if not self.is_active then
    return
  end
  self._is_loading_state = is_loading
  if is_loading then
    self._loading_timer_generation = self._loading_timer_generation + 1
    if self:_end_all_playing_visuals() then
      self:_schedule_popup_pump()
    end
  elseif #self._wait_popup_transactions > 0 then
    self:_schedule_waiting_popup_retry()
  end
end

function M:_add_hint(tip_data)
  if self:_can_merge_lock_hint(tip_data) then
    UIIdleDetectManagerIns:finish_favour_presentation(tip_data)
    return
  end
  if EntityUtil.is_valid(tip_data.npcGuid) then
    self:_start_play_transaction(tip_data)
  else
    Logger.Log("_add_hint_item err guid = " .. tostring(tip_data.npcGuid))
    self:_start_popup_transaction(tip_data)
  end
end

function M:_start_play_transaction(tip_data)
  local guid = tip_data.npcGuid
  self:_supersede_playing_transaction(guid)
  local transaction = {
    data = tip_data,
    guid = guid,
    item = nil,
    state = "playing",
    owns_move_lock = false,
    paused_npc_guid = nil
  }
  self._transactions[guid] = transaction
  if self:_will_show_dialog(tip_data) then
    self:_acquire_move_lock(transaction)
  end
  EntityUtil.pause_npc_ai(guid)
  transaction.paused_npc_guid = guid
  self._pending_remove_hint_items[guid] = nil
  local item = self:add_hint_item(guid, {tip_data = tip_data})
  if transaction.state ~= "playing" then
    return
  end
  if is_null(item) then
    self:_end_transaction_visual(transaction)
    transaction.state = "popup"
    self:_enqueue_popup(transaction)
    return
  end
  transaction.item = item
  
  local function on_play_ended()
    self:_on_item_play_ended(transaction)
  end
  
  item:refresh(tip_data, on_play_ended, on_play_ended)
end

function M:_start_popup_transaction(tip_data)
  local guid = tip_data.npcGuid
  self:_remove_item_by_guid(guid)
  self:_supersede_playing_transaction(guid)
  local transaction = {
    data = tip_data,
    guid = guid,
    item = nil,
    state = "popup",
    owns_move_lock = false,
    paused_npc_guid = nil
  }
  self._transactions[guid] = transaction
  self:_enqueue_popup(transaction)
end

function M:_supersede_playing_transaction(guid)
  local old_transaction = self._transactions[guid]
  if old_transaction == nil or old_transaction.state ~= "playing" then
    return
  end
  self:_end_transaction_visual(old_transaction)
  old_transaction.state = "popup"
  self:_enqueue_popup(old_transaction)
end

function M:_on_item_play_ended(transaction)
  if transaction.state ~= "playing" then
    return
  end
  self:_remove_item_by_guid(transaction.guid)
  self:_end_transaction_visual(transaction)
  transaction.state = "popup"
  self:_enqueue_popup(transaction)
end

function M:on_hint_remove(data)
  if data == nil or data.hintOrder ~= self.hint_order then
    return
  end
  local transaction = self._transactions[data.guid]
  if transaction == nil or transaction.state ~= "playing" then
    return
  end
  self:_delay_remove_item(data.guid)
  self:_end_transaction_visual(transaction)
  transaction.state = "popup"
  self:_enqueue_popup(transaction)
end

function M:_delay_remove_item(guid)
  local item = self.tbl_cur_show_hint_item and self.tbl_cur_show_hint_item[guid] or nil
  if item == nil then
    return
  end
  if self._pending_remove_hint_items[guid] ~= nil then
    return
  end
  self._pending_remove_hint_items[guid] = item
  item:stop_play()
  if self._delay_remove_scheduled then
    return
  end
  self._delay_remove_scheduled = true
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    self:_flush_delay_remove_items()
  end)
end

function M:_flush_delay_remove_items()
  self._delay_remove_scheduled = false
  local pending = self._pending_remove_hint_items
  self._pending_remove_hint_items = {}
  for guid, item in pairs(pending) do
    local cur_item = self.tbl_cur_show_hint_item and self.tbl_cur_show_hint_item[guid] or nil
    if cur_item == item then
      self:remove_hint_item(guid)
    end
  end
end

function M:_end_transaction_visual(transaction)
  local item = transaction.item
  transaction.item = nil
  if item ~= nil then
    item:stop_play()
  end
  if transaction.paused_npc_guid ~= nil then
    local npc_guid = transaction.paused_npc_guid
    transaction.paused_npc_guid = nil
    EntityUtil.resume_npc_ai(npc_guid)
  end
end

function M:_remove_item_by_guid(guid)
  local item = self.tbl_cur_show_hint_item and self.tbl_cur_show_hint_item[guid] or nil
  if item ~= nil then
    self._pending_remove_hint_items[guid] = nil
    self:remove_hint_item(guid)
  end
  return item
end

function M:_end_all_playing_visuals()
  local has_ended = false
  for _, transaction in pairs(self._transactions) do
    if transaction.state == "playing" then
      self:_end_transaction_visual(transaction)
      transaction.state = "popup"
      table.insert(self._wait_popup_transactions, transaction)
      has_ended = true
    end
  end
  return has_ended
end

function M:_will_show_dialog(tip_data)
  if tip_data.level > tip_data.prevLevel or tip_data.firstExchange then
    return npc_favour_module:get_should_show_task(tip_data.npcId, tip_data.level, false)
  elseif tip_data.hasMission and not tip_data.showLock and tip_data.level < npc_favour_module:get_npc_max_lv(tip_data.npcId) then
    return npc_favour_module:get_should_show_task(tip_data.npcId, tip_data.level, true)
  end
  return false
end

function M:_dispatch_popup(transaction)
  if transaction.state ~= "popup" then
    return
  end
  local data = transaction.data
  local dialog_shown = false
  if data.level > data.prevLevel or data.firstExchange then
    if npc_favour_module:get_should_show_task(data.npcId, data.level, false) then
      self:_acquire_move_lock(transaction)
      EventCenter.Broadcast(EventID.showFavourTip, data)
      dialog_shown = true
    end
  elseif data.hasMission and not data.showLock and data.level < npc_favour_module:get_npc_max_lv(data.npcId) and npc_favour_module:get_should_show_task(data.npcId, data.level, true) then
    self:_acquire_move_lock(transaction)
    EventCenter.Broadcast(EventID.ShowFavorTaskTips, data)
    dialog_shown = true
  end
  self:_finish_transaction(transaction, dialog_shown)
end

function M:_finish_transaction(transaction, dialog_shown)
  transaction.state = "ended"
  if dialog_shown then
    self:_release_move_lock(transaction, true)
  else
    self:_release_move_lock(transaction, false)
    UIIdleDetectManagerIns:finish_favour_presentation(transaction.data)
  end
  if self._transactions[transaction.guid] == transaction then
    self._transactions[transaction.guid] = nil
  end
end

function M:_acquire_move_lock(transaction)
  if transaction.owns_move_lock then
    return
  end
  transaction.owns_move_lock = true
  self._move_lock_count = self._move_lock_count + 1
  if self._move_lock_count == 1 then
    EntityUtil.set_player_move(false)
    InputManagerIns:lock_input(input_lock_from.Common)
  end
end

function M:_release_move_lock(transaction, transfer_to_popup)
  if not transaction.owns_move_lock then
    return
  end
  transaction.owns_move_lock = false
  self._move_lock_count = math.max(0, self._move_lock_count - 1)
  InputManagerIns:unlock_input(input_lock_from.Common)
  if self._move_lock_count > 0 or transfer_to_popup then
    return
  end
  EntityUtil.set_player_move(true)
end

function M:_enqueue_popup(transaction)
  table.insert(self._wait_popup_transactions, transaction)
  self:_schedule_popup_pump()
end

function M:_schedule_popup_pump()
  if self:_is_loading_blocked() then
    self:_schedule_waiting_popup_retry()
    return
  end
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    self:_pump_popup_queue()
  end)
end

function M:_pump_popup_queue()
  if #self._wait_popup_transactions <= 0 then
    return
  end
  local is_scene_alive = not is_null(self.game_obj)
  if is_scene_alive and self:_is_loading_blocked() then
    self:_schedule_waiting_popup_retry()
    return
  end
  self:_drain_popup_queue()
end

function M:_drain_popup_queue()
  self._loading_timer_generation = self._loading_timer_generation + 1
  local transactions = self._wait_popup_transactions
  self._wait_popup_transactions = {}
  for _, transaction in ipairs(transactions) do
    self:_dispatch_popup(transaction)
  end
end

function M:_schedule_waiting_popup_retry()
  self._loading_timer_generation = self._loading_timer_generation + 1
  local generation = self._loading_timer_generation
  local try_show
  
  function try_show()
    if generation ~= self._loading_timer_generation then
      return
    end
    if #self._wait_popup_transactions <= 0 then
      return
    end
    if self:_is_loading_blocked() then
      CsTimerManagerUtil.StartTimer(0.5, try_show, 0, 1)
      return
    end
    self:_pump_popup_queue()
  end
  
  CsTimerManagerUtil.StartTimer(2, try_show, 0, 1)
end

function M:_is_loading_blocked()
  return self._is_loading_state or is_loading_page_showing()
end

function M:_can_merge_lock_hint(tip_data)
  if not (tip_data.showLock and tip_data.hasMission) or tip_data.delta ~= 0 then
    return false
  end
  if tip_data.level ~= tip_data.prevLevel or tip_data.exp ~= tip_data.prevExp then
    return false
  end
  local transaction = self._transactions[tip_data.npcGuid]
  if transaction == nil or transaction.state ~= "playing" then
    return false
  end
  local item = transaction.item
  if not (item ~= nil and item.is_showing) or is_null(item.game_obj) then
    return false
  end
  local current_data = transaction.data
  if is_null(current_data) then
    return false
  end
  if current_data.npcId ~= tip_data.npcId or current_data.npcGuid ~= tip_data.npcGuid or current_data.level ~= tip_data.level or current_data.exp ~= tip_data.exp then
    return false
  end
  if not (not current_data.showLock and current_data.hasMission) or current_data.firstExchange or current_data.delta <= 0 or current_data.level ~= current_data.prevLevel or current_data.exp <= current_data.prevExp then
    return false
  end
  local max_level = npc_favour_module:get_npc_max_lv(current_data.npcId)
  if max_level <= current_data.level then
    return false
  end
  local level_cfg = npc_favour_module:get_npc_favour_level_cfg(current_data.level, current_data.npcId)
  if is_null(level_cfg) then
    return false
  end
  if current_data.exp < level_cfg.favorupexp then
    return false
  end
  return true
end

return M
