local M = G.Class("StarExpressMainPage", G.UIWindow)
local base = G.UIWindow
local accept_order_item_cls_name = "UI/StarExpress/StarExpressAcceptOrderItem"
local complete_order_item_cls_name = "UI/StarExpress/StarExpressManagerOrderItem"
local start_working_prefab_name = "UI/StarExpress/StarExpressStartPanel"
local refresh_notify_seconds = 3
local order_enter_anim_settle_seconds = 0.2
local order_enter_anim_max_wait_seconds = 1.5

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/StarExpress/StarExpressMainPage"
  self.config.type = EUIType.Page
  self.config.wait_previous_window_hide_until_show = true
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self:_add_ui_listener()
  self._order_items = {}
  self._complete_order_items = {}
  self._order_list = {}
  if self._obj_order_item_complete ~= nil then
    UIUtil.set_active(self._obj_order_item_complete.transform, false)
  end
  self._universe_refresh_time = star_express_module:get_universe_order_refresh_second()
  self._next_refresh_seconds = 0
  self._showing_start_working_anim = true
  self._start_working_anim_count = 0
  self:load_prefab_async(start_working_prefab_name, function(obj)
    self._trans_start_working = obj.transform
  end, self.trans, false)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  star_express_module:mark_opened_main_page_today()
  self._changing_work_state = false
  self._work_state_callbacks = nil
  self._cool_down_refreshing = false
  CsStarExpressModuleUtil.RefreshExpressData()
  self._last_can_accept_num = star_express_module:get_available_accept_order_num() + star_express_module:get_cancel_order_cooldown_count()
  self._last_cool_down_count = star_express_module:get_cancel_order_cooldown_count()
  self._order_enter_anim_pending = true
  self._order_enter_anim_settle_count = 0
  self._order_enter_anim_wait_count = 0
  self._order_list = {}
  self:_update_order_data(true)
  self:_init_refresh_countdown()
  if 0 < self._next_refresh_seconds and self._next_refresh_seconds <= refresh_notify_seconds then
    UIUtil.show_tips_by_text_id("StarExpress_Order_CancelNotify")
  end
  self:_refresh_ui()
  if self._trans_start_working ~= nil then
    UIUtil.set_active(self._trans_start_working, false)
  end
end

function M:_start_welcome()
  UIUtil.set_active(self._trans_welcome, true)
  self._welcome_count = 0
  self._is_showing_welcome = true
end

function M:_refresh_ui()
  self:_refresh_rider_level_ui()
  self:_refresh_redpoint()
  self:_refresh_orders_ui(true)
end

function M:_refresh_redpoint()
  if is_null(self._redpoint) then
    return
  end
  self._redpoint:ShowRedPoint(star_express_module:get_award_red_point_type())
end

function M:_refresh_rider_level_ui()
  local rider_level = CsStarExpressModuleUtil.Level or 0
  if self._txt_lv_num ~= nil then
    UIUtil.set_text(self._txt_lv_num, TextMapFormatUtil.FormatInteger(rider_level))
  end
  if self._slider ~= nil then
    local cur_exp = star_express_module:get_history().total_count or 0
    local next_need = star_express_module:get_rider_level_required_orders(rider_level + 1)
    if next_need ~= nil and 0 < next_need then
      self._slider.value = math.min(1, math.max(0, cur_exp / next_need))
    else
      self._slider.value = 1
    end
  end
end

function M:_update_order_data(resort)
  local order_data_by_type = star_express_module:get_all_orders()
  local new_list = {}
  for _, order_type in ipairs({
    star_express_module.order_type.home,
    star_express_module.order_type.universe
  }) do
    for _, entry in ipairs(order_data_by_type[order_type] or {}) do
      entry.order_type = order_type
      table.insert(new_list, entry)
    end
  end
  local merged, has_new_order = self:_keep_order_position(self._order_list, new_list)
  if resort or has_new_order or self._order_list == nil or #self._order_list == 0 then
    self._order_list = self:_sort_by_group(merged)
  else
    self._order_list = merged
  end
end

function M:_sort_by_group(order_list)
  local ongoing_orders = {}
  local open_orders = {}
  local complete_orders = {}
  for _, entry in ipairs(order_list) do
    if entry.is_complete then
      table.insert(complete_orders, entry)
    elseif entry.is_accepted then
      table.insert(ongoing_orders, entry)
    else
      table.insert(open_orders, entry)
    end
  end
  local sorted_list = {}
  for _, group in ipairs({
    ongoing_orders,
    open_orders,
    complete_orders
  }) do
    for _, entry in ipairs(group) do
      table.insert(sorted_list, entry)
    end
  end
  return sorted_list
end

function M:_keep_order_position(old_list, new_list)
  if old_list == nil or #old_list == 0 then
    return new_list, true
  end
  local new_by_id = {}
  for _, entry in ipairs(new_list) do
    new_by_id[tostring(entry.order_data.OrderId)] = entry
  end
  local sorted_list = {}
  for _, old_entry in ipairs(old_list) do
    local order_id = tostring(old_entry.order_data.OrderId)
    if new_by_id[order_id] ~= nil then
      table.insert(sorted_list, new_by_id[order_id])
      new_by_id[order_id] = nil
    end
  end
  local has_new_order = false
  for _, entry in ipairs(new_list) do
    if new_by_id[tostring(entry.order_data.OrderId)] ~= nil then
      table.insert(sorted_list, entry)
      has_new_order = true
    end
  end
  return sorted_list, has_new_order
end

function M:_get_order_item(is_complete, index)
  local items = is_complete and self._complete_order_items or self._order_items
  if items[index] ~= nil then
    return items[index]
  end
  local template = is_complete and self._obj_order_item_complete or self._obj_order_item
  local cls_name = is_complete and complete_order_item_cls_name or accept_order_item_cls_name
  local go = index == 1 and template or UIUtil.load_prefab_set_parent(template, self._trans_order_parent)
  local item_cls = self:add_panel(cls_name, go.transform)
  items[index] = item_cls
  return item_cls
end

function M:_refresh_orders_ui(show_order_enter_anim)
  local is_working = star_express_module:is_working()
  local normal_count = 0
  local complete_count = 0
  local ordered_items = {}
  local play_enter_anim = show_order_enter_anim and not self._order_enter_anim_pending
  for i, entry in ipairs(self._order_list) do
    local item_cls
    if entry.is_complete and self._obj_order_item_complete ~= nil then
      complete_count = complete_count + 1
      item_cls = self:_get_order_item(true, complete_count)
      item_cls:set_extra_data({
        order_type = entry.order_type,
        order_data = entry.order_data,
        is_working = is_working
      })
    else
      normal_count = normal_count + 1
      item_cls = self:_get_order_item(false, normal_count)
      item_cls:set_extra_data({
        order_type = entry.order_type,
        order_data = entry.order_data,
        is_accepted = entry.is_accepted,
        is_working = is_working
      })
    end
    item_cls:refresh(play_enter_anim)
    item_cls.trans:SetSiblingIndex(i - 1)
    ordered_items[i] = item_cls
  end
  if self._trans_order_parent ~= nil then
    UIUtil.set_active(self._trans_order_parent, not self._order_enter_anim_pending)
  end
  if play_enter_anim then
    for _, item_cls in ipairs(ordered_items) do
      item_cls:play_order_enter_anim()
    end
  end
  for i = normal_count + 1, #self._order_items do
    self._order_items[i]:set_extra_data(nil)
    self._order_items[i]:refresh()
  end
  for i = complete_count + 1, #self._complete_order_items do
    self._complete_order_items[i]:set_extra_data(nil)
    self._complete_order_items[i]:refresh()
  end
  self._state_group:SetState(#self._order_list ~= 0 and 0 or 1)
  local can_accept_num = star_express_module:get_available_accept_order_num() + star_express_module:get_cancel_order_cooldown_count()
  if self._txt_info_num ~= nil then
    UIUtil.set_text_by_id(self._txt_info_num, "StarExpress_TakeOrder_OrderNum", can_accept_num)
  end
  self._last_can_accept_num = can_accept_num
  self:_refresh_working_btn(is_working)
end

function M:_refresh_working_btn(is_working)
  if self._state_working_btn ~= nil then
    self._state_working_btn:SetState(is_working and 1 or 0)
  end
  if self._animator_helper_btn ~= nil then
    self._animator_helper_btn:SetTriggerWithCallback(is_working and "started" or "stopped")
  end
end

function M:_on_btn_change_work_state_click()
  star_express_module:change_working_state(function()
    local is_working = star_express_module:is_working()
    if is_working then
      if self._animator_helper_btn ~= nil then
        self._animator_helper_btn:SetTriggerWithCallback("press_start", function()
          self._animator_helper_btn:SetTriggerWithCallback("started")
        end)
      end
      self:_set_start_working_anim(true)
    else
      if self._animator_helper_btn ~= nil then
        self._animator_helper_btn:SetTriggerWithCallback("press_stop", function()
          self._animator_helper_btn:SetTriggerWithCallback("stopped")
        end)
      end
      star_express_module:clear_delay_put_on_express_clothes()
      star_express_module:take_off_express_clothes()
    end
    self:_refresh_orders_ui(false)
  end)
end

function M:_set_start_working_anim(show)
  self._showing_start_working_anim = show
  self._start_working_anim_count = 0
  if self._trans_start_working ~= nil then
    UIUtil.set_active(self._trans_start_working, show)
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._is_showing_welcome then
    self:_update_welcome(deltaTime)
  end
  if self._showing_start_working_anim then
    self._start_working_anim_count = self._start_working_anim_count + deltaTime
    if self._start_working_anim_count > star_express_module:get_start_work_anim_time() then
      self:_set_start_working_anim(false)
    end
  end
  self:_update_refresh_countdown(deltaTime)
  self:_update_accept_quota()
  self:_update_order_enter_anim(deltaTime)
end

function M:_update_order_enter_anim(deltaTime)
  if not self._order_enter_anim_pending then
    return
  end
  self._order_enter_anim_settle_count = self._order_enter_anim_settle_count + deltaTime
  self._order_enter_anim_wait_count = self._order_enter_anim_wait_count + deltaTime
  if self._order_enter_anim_settle_count < order_enter_anim_settle_seconds and self._order_enter_anim_wait_count < order_enter_anim_max_wait_seconds then
    return
  end
  self._order_enter_anim_pending = false
  self:_refresh_orders_ui(true)
end

function M:_update_accept_quota()
  local cool_down_count = star_express_module:get_cancel_order_cooldown_count()
  if cool_down_count >= self._last_cool_down_count then
    self._last_cool_down_count = cool_down_count
    return
  end
  self._last_cool_down_count = cool_down_count
  self:on_accept_cool_down_finish()
end

function M:on_disable()
  base.on_disable(self)
  self._extra_data = nil
  star_express_module:flush_pending_finish_tips()
end

function M:on_destroy()
  base.on_destroy(self)
  star_express_module:clear_cache()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnStarExpressOpenOrderUpdate, function()
    self:_on_order_data_update()
  end)
  self:add_evt_listener(EventID.OnStarExpressPlayerDataUpdate, function()
    CsStarExpressModuleUtil.RefreshNpcHouseInteraction()
    self:_on_order_data_update()
  end)
  self:add_lua_listener(lua_event_module.event_type.refresh_star_express_red_point, function()
    self:_refresh_redpoint()
  end)
end

function M:_on_order_data_update()
  self._cool_down_refreshing = false
  self:_update_order_data(false)
  self:_refresh_rider_level_ui()
  self:_refresh_redpoint()
  self:_init_refresh_countdown()
  self:_refresh_orders_ui(false)
  if self._order_enter_anim_pending then
    self._order_enter_anim_settle_count = 0
  end
  if self:_has_ongoing_order() then
    self:_ensure_working()
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  UIUtil.set_active(self._btn_manage, false)
  if self._btn_state_working ~= nil then
    self:bind_callback(self._btn_state_working, pack(self, M._on_btn_change_work_state_click))
  end
  if self._btn_lv_page ~= nil then
    self:bind_callback(self._btn_lv_page, pack(self, M._on_btn_lv_page_click))
  end
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
end

function M:_on_btn_lv_page_click()
  star_express_module:open_award_page()
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  star_express_module:check_express_clothes_on_close()
  star_express_module:flush_pending_finish_tips()
  self:close_self()
end

function M:on_before_close()
  base.on_before_close(self)
  if self._is_play_anim and self:get_cur_ui_state() == EUIState.Show then
    self:stop_playing_anim(true)
  end
end

function M:close_for_order_action()
  self:_on_btn_close_click()
end

function M:on_order_accepted(item)
  self._animator:SetTrigger("accept")
  self:_ensure_working(function()
    CsStarExpressModuleUtil.RefreshExpressData()
  end)
end

function M:on_accept_cool_down_finish()
  if self._cool_down_refreshing then
    return
  end
  self._cool_down_refreshing = true
  CsStarExpressModuleUtil.RefreshExpressData()
end

function M:_has_ongoing_order()
  for _, entry in ipairs(self._order_list) do
    if entry.is_accepted and entry.order_data.CompleteTime == 0 then
      return true
    end
  end
  return false
end

function M:_ensure_working(on_done)
  if star_express_module:is_working() then
    if on_done ~= nil then
      on_done()
    end
    return
  end
  if self._changing_work_state then
    if on_done ~= nil then
      self._work_state_callbacks = self._work_state_callbacks or {}
      table.insert(self._work_state_callbacks, on_done)
    end
    return
  end
  self._changing_work_state = true
  star_express_module:change_working_state(function()
    self._changing_work_state = false
    if star_express_module:is_working() then
      if self._animator_helper_btn ~= nil then
        self._animator_helper_btn:SetTriggerWithCallback("started")
      end
      self:_refresh_orders_ui(false)
    end
    if on_done ~= nil then
      on_done()
    end
    self:_flush_work_state_callbacks()
  end)
end

function M:_flush_work_state_callbacks()
  local callbacks = self._work_state_callbacks
  if callbacks == nil then
    return
  end
  self._work_state_callbacks = nil
  for _, callback in ipairs(callbacks) do
    callback()
  end
end

function M:_update_welcome(deltaTime)
  self._welcome_count = self._welcome_count + deltaTime
  if self._welcome_count > star_express_module.welcome_duration then
    self._is_showing_welcome = false
    UIUtil.set_active(self._trans_welcome, false)
  end
end

function M:_init_refresh_countdown()
  self._requesting_refresh_data = false
  local remain = star_express_module:get_universe_order_refresh_remain()
  if remain <= 0 then
    local seconds_since_pre_4am = CsUIUtil.SecondsToPre4AM()
    local time_in_current_cycle = seconds_since_pre_4am % self._universe_refresh_time
    remain = self._universe_refresh_time - time_in_current_cycle
  end
  self._next_refresh_seconds = remain
  self:_refresh_countdown_text()
end

function M:_update_refresh_countdown(deltaTime)
  if self._next_refresh_seconds <= 0 then
    return
  end
  self._next_refresh_seconds = self._next_refresh_seconds - deltaTime
  if self._next_refresh_seconds <= 0 then
    self._next_refresh_seconds = 0
    self:_on_universe_order_refresh()
  end
  self:_refresh_countdown_text()
end

function M:_refresh_countdown_text()
  if self._txt_universe_refresh_time == nil then
    return
  end
  local minute, second = star_express_module:get_refresh_countdown_min_sec(self._next_refresh_seconds)
  UIUtil.set_text_by_id(self._txt_universe_refresh_time, "StarExpress_Space_RefreshTime", minute, second)
end

function M:_on_universe_order_refresh()
  if self._requesting_refresh_data then
    return
  end
  self._requesting_refresh_data = true
  CsStarExpressModuleUtil.RefreshExpressData()
end

return M
