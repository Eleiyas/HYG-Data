local M = G.Class("WinterSignInPanel", "UI/ActivityCenter/SubPanel/ActivityBasePanel")
local base = G.ActivityBasePanel
local DAY_ITEM_CLS = "UI/ActivityCenter/SubPanel/WinterSignIn/WinterSignInDayItem"
local CARD_CLS = "UI/ActivityCenter/SubPanel/WinterSignIn/WinterSignInRewardCell"
local CUMULATIVE_CLS = "UI/ActivityCenter/SubPanel/WinterSignIn/WinterSignInCumulativeCard"
local TODAY_VIEW_SLOT = 3

local function get_rect_left(rect_trans, parent_width)
  return parent_width * rect_trans.anchorMin.x + rect_trans.offsetMin.x
end

local function highlight_number(value)
  return string.format("<style=TextHighlight_Light>%d</style>", value)
end

function M:init()
  base.init(self)
  self._day_items = {}
  self._day_count = 0
  self._card_states = {}
  self._item_lefts = {}
  self._item_centers = {}
  self._item_is_big = {}
  self._item_in_view = {}
  self._content_width = 0
  self._slider_left = 0
  self._slider_width = 0
  self._viewport = nil
  self._phase_card = nil
  self._phase_day = -1
  self._cumulative_cards = {}
  self._need_locate = false
  self._locate_left_day = 0
  self._locate_right_day = 0
  self._locate_left_shown = nil
  self._locate_right_shown = nil
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_active(self._obj_item_reward, false)
  self._viewport = self._scroll_days.viewport
  
  function self._on_day_clicked_func(day)
    self:_on_day_clicked(day)
  end
  
  self._phase_card = self:add_panel(CARD_CLS, self._obj_phase_reward)
  self._phase_card:set_click_callback(self._on_day_clicked_func)
  
  local function on_cumulative_clicked(days)
    self:_on_cumulative_clicked(days)
  end
  
  self._cumulative_cards[1] = self:add_panel(CUMULATIVE_CLS, self._obj_reward_7day)
  self._cumulative_cards[2] = self:add_panel(CUMULATIVE_CLS, self._obj_reward_14day)
  for _, card in ipairs(self._cumulative_cards) do
    card:set_claim_callback(on_cumulative_clicked)
  end
  self:bind_callback(self._scroll_days, function()
    self:_refresh_scroll_dependent(false)
  end)
  self:bind_callback(self._btn_left, function()
    self:_locate_day(self._locate_left_day)
  end)
  self:bind_callback(self._btn_right, function()
    self:_locate_day(self._locate_right_day)
  end)
  self:_refresh_locate_red_point(0, 0)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.onAfterLanguageChange, pack(self, M._on_language_changed))
end

function M:on_enable()
  base.on_enable(self)
  self._need_locate = true
  self._item_in_view = {}
  self:refresh()
end

function M:refresh()
  base.refresh(self)
  if not self.is_active then
    return
  end
  local data = self:get_activity_data()
  if data == nil then
    return
  end
  self:_refresh_day_items(data)
  self:_refresh_cumulative(data)
  self:_refresh_make_up_info(data)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_content)
  local need_locate = self._need_locate
  if need_locate then
    self._need_locate = false
    Canvas.ForceUpdateCanvases()
  end
  self:_cache_layout()
  if need_locate then
    self:_locate_today(data)
    self:_schedule_locate_correction()
  end
  self:_refresh_progress(data)
  self:_refresh_scroll_dependent(true)
end

function M:_get_card_state(slot, makeup_remain)
  local card_state = activity_center_module.winter_sign_in_card_state
  if slot == nil then
    return card_state.unclaimed
  end
  local slot_state = activity_center_module.calendar_signin_slot_state
  local state = slot.State
  if state == slot_state.Signed then
    return card_state.claimable
  elseif state == slot_state.Taken then
    return card_state.claimed
  elseif state == slot_state.Missed and 0 < makeup_remain then
    return card_state.make_up
  end
  return card_state.unclaimed
end

function M:_refresh_day_items(data)
  local total = data.TotalDays
  local makeup_remain = data.MakeupChancesRemain
  for day = 1, total do
    local item = self._day_items[day]
    if item == nil then
      local obj = UIUtil.load_prefab_set_parent(self._obj_item_reward, self._trans_content, "item_reward_" .. day)
      item = self:add_panel(DAY_ITEM_CLS, obj)
      item:set_click_callback(self._on_day_clicked_func)
      self._day_items[day] = item
    else
      UIUtil.set_active(item.game_obj, true)
    end
    local slot = data:GetSlotData(day)
    local card_state = self:_get_card_state(slot, makeup_remain)
    self._card_states[day] = card_state
    item:refresh(slot, card_state)
  end
  for day = total + 1, #self._day_items do
    UIUtil.set_active(self._day_items[day].game_obj, false)
  end
  self._day_count = total
end

function M:_cache_layout()
  local content_width = self._trans_content.rect.width
  self._content_width = content_width
  for day = 1, self._day_count do
    local item = self._day_items[day]
    local rect_trans = item.rect_trans
    local left = get_rect_left(rect_trans, content_width)
    self._item_lefts[day] = left
    self._item_centers[day] = left + rect_trans.rect.width * 0.5
    self._item_is_big[day] = item:is_big()
  end
  local slider_rect = self._slider_process.transform
  self._slider_left = get_rect_left(slider_rect, content_width)
  self._slider_width = slider_rect.rect.width
end

function M:_get_visible_range()
  local viewport_width = self._viewport.rect.width
  local scrollable = self._content_width - viewport_width
  local visible_left = 0
  if 0 < scrollable then
    visible_left = self._scroll_days.horizontalNormalizedPosition * scrollable
  end
  return visible_left, visible_left + viewport_width, scrollable
end

function M:_locate_today(data)
  if self._day_count <= 0 then
    return
  end
  local today = data.TodayIndex
  if today > self._day_count then
    self:_scroll_to_left(math.huge)
  else
    self:_scroll_to_left(self:_get_locate_left(today))
  end
end

function M:_locate_day(day)
  if day <= 0 or day > self._day_count then
    return
  end
  self:_scroll_to_left(self:_get_locate_left(day))
end

function M:_get_locate_left(day)
  local first_visible_day = day - (TODAY_VIEW_SLOT - 1)
  if 1 < first_visible_day then
    return self._item_lefts[first_visible_day]
  end
  return 0
end

function M:_scroll_to_left(target_left)
  local _, _, scrollable = self:_get_visible_range()
  if scrollable <= 0 then
    return
  end
  self._scroll_days:StopMovement()
  self._scroll_days.horizontalNormalizedPosition = math.max(0, math.min(1, target_left / scrollable))
end

function M:_schedule_locate_correction()
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if is_null(self.game_obj) or not self.is_active then
      return
    end
    local data = self:get_activity_data()
    if data == nil then
      return
    end
    self:_cache_layout()
    self:_locate_today(data)
    self:_refresh_progress(data)
    self:_refresh_scroll_dependent(false)
  end)
end

function M:_refresh_progress(data)
  local today = data.TodayIndex
  local value = 0
  if 0 < self._day_count and today > self._day_count then
    value = 1
  elseif 0 < today and today <= self._day_count and 0 < self._slider_width then
    value = math.max(0, math.min(1, (self._item_centers[today] - self._slider_left) / self._slider_width))
  end
  self._slider_process.value = value
end

function M:_refresh_scroll_dependent(force_phase)
  if self._day_count <= 0 then
    self:_refresh_locate_red_point(0, 0)
    return
  end
  local claimable = activity_center_module.winter_sign_in_card_state.claimable
  local visible_left, visible_right = self:_get_visible_range()
  local item_lefts = self._item_lefts
  local item_is_big = self._item_is_big
  local card_states = self._card_states
  local item_in_view = self._item_in_view
  local phase_day = 0
  local left_day = 0
  local right_day = 0
  for day = 1, self._day_count do
    local left = item_lefts[day]
    local in_view = visible_left <= left and visible_right >= left
    if in_view ~= item_in_view[day] then
      item_in_view[day] = in_view
      if in_view then
        self._day_items[day]:on_enter_viewport()
      else
        self._day_items[day]:on_exit_viewport()
      end
    end
    if phase_day == 0 and visible_right < left and item_is_big[day] then
      phase_day = day
    end
    if card_states[day] == claimable then
      if visible_left > left then
        left_day = day
      elseif right_day == 0 and visible_right < left then
        right_day = day
      end
    end
  end
  self:_refresh_phase_card(phase_day, force_phase)
  self:_refresh_locate_red_point(left_day, right_day)
end

function M:_refresh_phase_card(day, force)
  if day == self._phase_day and not force then
    return
  end
  self._phase_day = day
  UIUtil.set_active(self._obj_phase_reward, 0 < day)
  if 0 < day then
    local data = self:get_activity_data()
    if data ~= nil then
      self._phase_card:refresh(data:GetSlotData(day), self._card_states[day])
    end
  end
end

function M:_refresh_locate_red_point(left_day, right_day)
  self._locate_left_day = left_day
  self._locate_right_day = right_day
  local show_left = 0 < left_day
  if show_left ~= self._locate_left_shown then
    self._locate_left_shown = show_left
    UIUtil.set_active(self._btn_left, show_left)
  end
  local show_right = 0 < right_day
  if show_right ~= self._locate_right_shown then
    self._locate_right_shown = show_right
    UIUtil.set_active(self._btn_right, show_right)
  end
end

function M:_refresh_cumulative(data)
  local signed_days = data.SignedDayCount
  for index, card in ipairs(self._cumulative_cards) do
    local cumulative_slot = data:GetCumulativeSlot(index - 1)
    UIUtil.set_active(card.game_obj, cumulative_slot ~= nil)
    card:refresh(cumulative_slot, signed_days)
  end
  local first = data:GetCumulativeSlot(0)
  local first_taken = first ~= nil and first.State == activity_center_module.calendar_signin_cumulative_state.Taken
  local top_card = first_taken and self._cumulative_cards[2] or self._cumulative_cards[1]
  top_card.trans:SetAsLastSibling()
end

function M:_get_currency_name(data)
  if data.MakeupCostCount <= 0 then
    return ""
  end
  return item_module:get_item_name_by_id(data:GetMakeupCostItemId(0)) or ""
end

function M:_on_language_changed()
  if not self.is_active then
    return
  end
  local data = self:get_activity_data()
  if data == nil then
    return
  end
  self:_refresh_make_up_info(data)
end

function M:_refresh_make_up_info(data)
  local total = data.MakeupChancesTotal
  local cost = data.MakeupCostCount > 0 and data:GetMakeupCostItemCount(0) or 0
  UIUtil.set_active(self._txt_make_up_dynamic, 0 < total)
  UIUtil.set_active(self._txt_make_up_info, 0 < total and 0 < cost)
  if total <= 0 then
    return
  end
  UIUtil.set_text(self._txt_make_up_dynamic, UIUtil.get_text_by_id("WinterBreak_CheckIn7", tostring(data.MakeupChancesRemain), tostring(total)))
  if 0 < cost then
    UIUtil.set_text(self._txt_make_up_info, UIUtil.get_text_by_id("WinterBreak_CheckIn8", tostring(cost), self:_get_currency_name(data)))
  end
end

function M:_on_day_clicked(day)
  local data = self:get_activity_data()
  if data == nil then
    return
  end
  local slot = data:GetSlotData(day)
  if slot == nil then
    return
  end
  local card_state = activity_center_module.winter_sign_in_card_state
  local state = self:_get_card_state(slot, data.MakeupChancesRemain)
  if state == card_state.claimable then
    if data:CanRequest() then
      data:RequestClaimAllDaily(function()
        self:_show_last_rewards(data)
      end)
    end
  elseif state == card_state.make_up then
    self:_on_make_up_card_clicked(data, day)
  else
    self:_open_first_reward_detail(slot)
  end
end

function M:_open_first_reward_detail(slot)
  local rewards = slot.Rewards
  if rewards == nil or rewards.Count <= 0 then
    return
  end
  local reward = rewards[0]
  item_module:open_item_or_gift_info_dialog(reward.ConfigId, reward.Count)
end

function M:_on_cumulative_clicked(days)
  local data = self:get_activity_data()
  if data == nil or not data:CanRequest() then
    return
  end
  data:RequestClaimCumulative(days, function()
    self:_show_last_rewards(data)
  end)
end

function M:_on_make_up_card_clicked(data, day)
  if not data:CanRequest() then
    return
  end
  if data.MakeupCostCount <= 0 then
    self:_request_make_up(data, day)
    return
  end
  if self:_try_tip_coin_lack(data) then
    return
  end
  self:_show_make_up_confirm(data, day)
end

function M:_try_tip_coin_lack(data)
  for i = 0, data.MakeupCostCount - 1 do
    local item_id = data:GetMakeupCostItemId(i)
    if back_bag_module:get_coin_or_item_num(item_id) < data:GetMakeupCostItemCount(i) then
      UIUtil.show_tips(item_module:get_coin_lack_tip(item_id))
      return true
    end
  end
  return false
end

function M:_show_make_up_confirm(data, day)
  local info = UIUtil.get_text_by_id("WinterBreak_CheckIn10", data:GetMakeupCostItemCount(0), self:_get_currency_name(data), tostring(data.MakeupChancesRemain), tostring(data.MakeupChancesTotal))
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(info, UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), UIUtil.get_text_by_id("WinterBreak_CheckIn9"))
  popup:set_currency_type(data:GetMakeupCostItemId(0))
  popup:set_callbacks(function()
    self:_on_make_up_confirmed(day)
  end)
  popup:show()
end

function M:_on_make_up_confirmed(day)
  local data = self:get_activity_data()
  if data == nil or not data:CanRequest() then
    return
  end
  local state = self:_get_card_state(data:GetSlotData(day), data.MakeupChancesRemain)
  if state ~= activity_center_module.winter_sign_in_card_state.make_up then
    return
  end
  if self:_try_tip_coin_lack(data) then
    return
  end
  self:_request_make_up(data, day)
end

function M:_request_make_up(data, day)
  data:RequestMakeUp(day, function()
    self:_show_last_rewards(data)
  end)
end

function M:_show_last_rewards(data)
  local items = {}
  for i = 0, data.LastRewardCount - 1 do
    table.insert(items, {
      id = data:GetLastRewardItemId(i),
      num = data:GetLastRewardItemCount(i)
    })
  end
  data:ClearLastRewards()
  if is_null(self.game_obj) or #items <= 0 then
    return
  end
  common_ui_module:show_reward_dialog(nil, nil, items)
end

return M
