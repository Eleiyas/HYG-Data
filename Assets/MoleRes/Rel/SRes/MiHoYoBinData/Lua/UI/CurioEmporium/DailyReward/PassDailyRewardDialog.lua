local M = G.Class("PassDailyRewardDialog", G.UIWindow)
local base = G.UIWindow
local monthly_pass_panel_cls = "UI/CurioEmporium/DailyReward/MonthlyPassDailyRewardPanel"
local battle_pass_panel_cls = "UI/CurioEmporium/DailyReward/BattlePassDailyRewardPanel"
local reward_state = {
  monthly_pass = 0,
  battle_pass = 1,
  both = 2
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CurioEmporium/PassDailyRewardDialog"
  self.config.type = EUIType.Dialog
  self.config.input_lock_type = input_lock_type.lock_all
end

function M:on_create()
  base.on_create(self)
  self:bind_close_btn(self._btn_bg)
  self._monthly_pass_panel = self:add_panel(monthly_pass_panel_cls, self._obj_monthly_pass)
  self._battle_pass_panel = self:add_panel(battle_pass_panel_cls, self._obj_battle_pass)
end

function M:on_open()
  base.on_open(self)
end

function M:on_enable()
  base.on_enable(self)
  self._notify_version = nil
  self._reward_items = nil
  self:_refresh_reward_state()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  base.on_close(self)
end

function M:close_self()
  local notify_version = self._notify_version
  local items = self._reward_items or {}
  base.close_self(self)
  
  local function clear_notify()
    if CsGameStoreModuleUtil.IsNull() then
      return
    end
    if notify_version then
      CsGameStoreModuleUtil.TryClearDailyRewardNotify(notify_version)
    end
  end
  
  if #items <= 0 then
    clear_notify()
    return
  end
  local guid = item_module:open_get_item_common_dialog(items, {after_close_callback = clear_notify})
  if guid == nil then
    Logger.LogWarning("[PassDailyRewardDialog] open GetItemCommonDialog failed, clear notify directly")
    clear_notify()
  end
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_refresh_reward_state()
  if not CsGameStoreModuleUtil.HasDailyRewardNotify() then
    Logger.LogWarning("[PassDailyRewardDialog] DailyRewardNotify is not cached")
    return
  end
  local notify = CsGameStoreModuleUtil.GetDailyRewardNotify()
  if not notify then
    Logger.LogWarning("[PassDailyRewardDialog] DailyRewardNotify is nil")
    return
  end
  self._notify_version = CsGameStoreModuleUtil.GetDailyRewardNotifyVersion()
  self._reward_items = self:_collect_merged_reward_items()
  local has_monthly_pass = not is_null(notify.VipCardReward)
  local has_battle_pass = not is_null(notify.BpReward)
  if has_monthly_pass and self._monthly_pass_panel then
    self._monthly_pass_panel:refresh(notify.VipCardReward)
  end
  if has_battle_pass and self._battle_pass_panel then
    self._battle_pass_panel:refresh(notify.BpReward)
  end
  if has_monthly_pass and has_battle_pass then
    self._ui_state_group:SetState(reward_state.both)
  elseif has_monthly_pass then
    self._ui_state_group:SetState(reward_state.monthly_pass)
  elseif has_battle_pass then
    self._ui_state_group:SetState(reward_state.battle_pass)
  else
    Logger.LogWarning("[PassDailyRewardDialog] DailyRewardNotify contains no reward data")
  end
end

function M:_collect_merged_reward_items()
  local items = {}
  local notify = CsGameStoreModuleUtil.HasDailyRewardNotify() and CsGameStoreModuleUtil.GetDailyRewardNotify() or nil
  if is_null(notify) then
    return items
  end
  local index_by_id = {}
  
  local function append(item_list)
    local count = is_null(item_list) and 0 or item_list.Count
    for i = 0, count - 1 do
      local item = item_list[i]
      local item_id = tonumber(item.ItemId) or 0
      local item_count = tonumber(item.ItemCount) or 0
      if 0 < item_id and 0 < item_count then
        local idx = index_by_id[item_id]
        if idx then
          items[idx].num = items[idx].num + item_count
        else
          table.insert(items, {id = item_id, num = item_count})
          index_by_id[item_id] = #items
        end
      end
    end
  end
  
  if not is_null(notify.VipCardReward) then
    append(notify.VipCardReward.ItemList)
  end
  if not is_null(notify.BpReward) then
    append(notify.BpReward.ItemList)
  end
  return items
end

return M
