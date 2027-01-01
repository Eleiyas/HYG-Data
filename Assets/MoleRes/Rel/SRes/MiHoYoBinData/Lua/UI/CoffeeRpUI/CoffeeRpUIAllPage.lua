local M = G.Class("CoffeeRpUIAllPage", G.UIWindow)
local base = G.UIWindow
local coffee_item_cls = "UI/CoffeeRpUI/CoffeeRpCoffeeItem"
local player_item_cls = "UI/CoffeeRpUI/CoffeeRpPlayerItem"
local step_item_cls = "UI/CoffeeRpUI/CoffeeRpOrderStepItem"
local invite_confirm_panel_cls = "UI/CoffeeRpUI/CoffeeRpInviteConfirmPanel"
local invite_taste_panel_cls = "UI/CoffeeRpUI/CoffeeRpInviteTastePanel"
local config = require("UI/CoffeeRpUI/CoffeeRpUIConfig")
local SLOT_COUNT = config.SLOT_COUNT
local OPEN_CONTEXT = config.OPEN_CONTEXT
local UI_STATE = config.UI_STATE
local TASTE_VALUE = config.TASTE_VALUE
local ORDER_STATUS = config.ORDER_STATUS
local INVITE_TIMEOUT = config.INVITE_TIMEOUT
local TOGGLE_CHILD_INDEX = config.TOGGLE_CHILD_INDEX

local function set_active(node, active)
  if not_null(node) then
    UIUtil.set_active(node, active)
  end
end

local function show_tip(text_id)
  EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id(text_id))
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CoffeeRpUI/CoffeeRp_OrderPage"
  self.config.type = EUIType.Page
  self.config.is_singleton = true
  self._coffee_items = {}
  self._player_items = {}
  self._step_items = {}
  self._cur_order_list = {}
  self._cur_gpt_order_by_guid = {}
  self._drafts = {}
  self._submitted_orders_to_retain = {}
  self._selected_players = {}
  self._cur_order_index = 1
  self._order_count = 0
  self._last_ui_action = nil
  self._submit_generation = 0
  self._close_ui_on_return = false
  self._on_gpt_selection = false
  self._close_cleanup_done = false
  self._is_closing = false
  self._invite = nil
  self._invite_confirm_elapsed = 0
  self._invite_taste_elapsed = 0
  self._invite_confirm_timeout_fired = false
  self._invite_taste_timeout_fired = false
  self._is_refreshing_toggles = false
end

function M:on_create()
  base.on_create(self)
  self:_create_fixed_items()
  self:_bind_controls()
  self:_hide_all()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, pack(self, M._handle_back))
end

function M:_handle_back()
  if self._root_order_taste.activeSelf then
    self:_close_order_taste_detail()
  elseif self._invite_taste_panel.is_active then
    self:_show_state(UI_STATE.INVITE)
  elseif self._invite_confirm_panel.is_active then
    self:_on_reject(false)
  elseif self._root_player_selection.activeSelf then
    self:_on_try_selection_close()
  else
    self:_request_close()
  end
end

function M:on_open()
  base.on_open(self)
  self._is_closing = false
  self._close_cleanup_done = false
  self._last_ui_action = nil
  self:_open_from_context(self:get_extra_data() or {})
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_close()
  self:_close_with_cleanup()
  base.on_close(self)
end

function M:on_destroy()
  self._coffee_items = {}
  self._player_items = {}
  self._step_items = {}
  base.on_destroy(self)
end

function M:update(delta_time)
  base.update(self, delta_time)
  self:_update_invite_countdowns(delta_time)
end

function M:_open_from_context(context)
  local context_kind = context.context_kind or OPEN_CONTEXT.NORMAL
  local primary_order_id = context.primary_order_id or 0
  local target_guid = context.target_guid or 0
  if context_kind == OPEN_CONTEXT.GPT_SELF then
    self:open_gpt_for_self(primary_order_id, target_guid)
  elseif context_kind == OPEN_CONTEXT.GPT_TARGET then
    self:open_gpt_for_target(primary_order_id, target_guid)
  elseif context_kind == OPEN_CONTEXT.GPT_MULTI then
    self:open_gpt_for_targets(context.order_ids or {})
  elseif context_kind == OPEN_CONTEXT.INVITE_CONFIRM then
    self:open_invite_from_order(primary_order_id)
  else
    self:open_main_page()
  end
end

function M:_create_fixed_items()
  local coffee_slots = {
    self._coffee_slot_01,
    self._coffee_slot_02,
    self._coffee_slot_03,
    self._coffee_slot_04,
    self._coffee_slot_05,
    self._coffee_slot_06,
    self._coffee_slot_07,
    self._coffee_slot_08,
    self._coffee_slot_09
  }
  local player_slots = {
    self._player_slot_01,
    self._player_slot_02,
    self._player_slot_03,
    self._player_slot_04
  }
  local step_slots = {
    self._order_step_slot_01,
    self._order_step_slot_02,
    self._order_step_slot_03,
    self._order_step_slot_04
  }
  for index = 1, SLOT_COUNT.COFFEE do
    self._coffee_items[index] = self:add_panel(coffee_item_cls, coffee_slots[index])
  end
  for index = 1, SLOT_COUNT.PLAYER do
    self._player_items[index] = self:add_panel(player_item_cls, player_slots[index])
  end
  for index = 1, SLOT_COUNT.ORDER_STEP do
    self._step_items[index] = self:add_panel(step_item_cls, step_slots[index])
  end
  self._invite_confirm_panel = self:add_panel(invite_confirm_panel_cls, self._root_invite.transform)
  self._invite_confirm_panel:set_callbacks({
    on_accept = pack(self, M._on_accept_invite),
    on_reject = function()
      self:_on_reject(false)
    end
  })
  self._invite_taste_panel = self:add_panel(invite_taste_panel_cls, self._root_invite_taste.transform)
  self._invite_taste_panel:set_callbacks({
    on_confirm = pack(self, M._on_confirm_invite),
    on_close = function()
      self:_on_reject(false)
    end,
    on_taste_change = pack(self, M._on_invite_taste_change)
  })
end

function M:_bind_controls()
  self:bind_callback(self._btn_main_order, pack(self, M._show_order_for_self))
  self:bind_callback(self._btn_main_treat, pack(self, M._show_order_for_empty_list))
  self:bind_callback(self._btn_main_close, pack(self, M._request_close))
  self:bind_callback(self._btn_return_close, pack(self, M._request_close))
  self:bind_callback(self._btn_player_close, pack(self, M._on_try_selection_close))
  self:bind_callback(self._btn_player_return, pack(self, M._on_try_selection_close))
  self:bind_callback(self._btn_player_confirm, pack(self, M._on_confirm_players))
  self:bind_callback(self._btn_order_close, pack(self, M._on_order_page_close))
  self:bind_callback(self._btn_order_submit, pack(self, M._on_order_click))
  self:bind_callback(self._btn_order_edit_taste, pack(self, M._open_order_taste_detail))
  self:bind_callback(self._btn_order_edit_taste_overlay, pack(self, M._open_order_taste_detail))
  self:bind_callback(self._btn_order_taste_close, pack(self, M._close_order_taste_detail))
  self:bind_callback(self._btn_order_taste_confirm, pack(self, M._close_order_taste_detail))
  self:bind_callback(self._btn_order_taste_quick_close, pack(self, M._close_order_taste_detail))
  self:_bind_taste_toggles()
end

function M:_bind_taste_toggles()
  self:_bind_taste_toggle(self._tog_order_sweet_full, TASTE_VALUE.HIGH, true)
  self:_bind_taste_toggle(self._tog_order_sweet_half, TASTE_VALUE.NORMAL, true)
  self:_bind_taste_toggle(self._tog_order_sweet_none, TASTE_VALUE.LOW, true)
  self:_bind_taste_toggle(self._tog_order_heat_hot, TASTE_VALUE.HIGH, false)
  self:_bind_taste_toggle(self._tog_order_heat_normal, TASTE_VALUE.NORMAL, false)
  self:_bind_taste_toggle(self._tog_order_heat_cold, TASTE_VALUE.LOW, false)
end

function M:_bind_taste_toggle(toggle, value, is_sweet)
  self:bind_callback(toggle, function(is_on)
    self:_refresh_taste_toggle_visual(toggle, is_on)
    if not is_on or self._is_refreshing_toggles then
      return
    end
    if self._current_coffee == nil then
      return
    end
    if is_sweet then
      self._current_coffee.sweetness = value
    else
      self._current_coffee.temperature = value
    end
    self:_refresh_current_coffee()
  end)
end

function M:_refresh_taste_toggle_visual(toggle, is_on)
  local trans = toggle.transform
  trans:GetChild(TOGGLE_CHILD_INDEX.OFF).gameObject:SetActive(not is_on)
  trans:GetChild(TOGGLE_CHILD_INDEX.ON).gameObject:SetActive(is_on)
end

function M:_hide_all()
  set_active(self._root_main_menu, false)
  set_active(self._root_player_selection, false)
  set_active(self._root_order, false)
  set_active(self._root_order_taste, false)
  set_active(self._root_order_steps, false)
  set_active(self._root_return, false)
  self._invite_confirm_panel:set_active(false)
  self._invite_taste_panel:set_active(false)
end

function M:_show_state(state)
  self:_hide_all()
  set_active(self._root_main_menu, state == UI_STATE.MAIN)
  set_active(self._root_player_selection, state == UI_STATE.PLAYERS)
  set_active(self._root_order, state == UI_STATE.ORDER)
  set_active(self._root_order_taste, state == UI_STATE.TASTE)
  set_active(self._root_order_steps, state == UI_STATE.ORDER or state == UI_STATE.TASTE)
  set_active(self._root_return, state == UI_STATE.MAIN or state == UI_STATE.PLAYERS)
  self._invite_confirm_panel:set_active(state == UI_STATE.INVITE)
  self._invite_taste_panel:set_active(state == UI_STATE.INVITE_TASTE)
end

function M:open_main_page()
  self._last_ui_action = pack(self, M.open_main_page)
  self:_show_state(UI_STATE.MAIN)
  self:_init_coffee_items()
  self:_refresh_current_coffee()
end

function M:open_gpt_for_self(order_id, guid)
  self._cur_gpt_order_by_guid = {
    [guid] = order_id
  }
  self._close_ui_on_return = true
  self:_show_order_for_self()
end

function M:open_gpt_for_target(order_id, guid)
  self._cur_gpt_order_by_guid = {
    [guid] = order_id
  }
  self._close_ui_on_return = true
  self._cur_order_list = {guid}
  self._cur_order_index = 1
  self:_show_order_page()
end

function M:open_gpt_for_targets(order_ids)
  self._cur_order_list = {}
  self._cur_gpt_order_by_guid = {}
  self._on_gpt_selection = true
  for _, order_id in ipairs(order_ids) do
    local guid = CsCoffeeRpUtil.CoffeeRpGetOrderInviteeGuid(order_id)
    if guid ~= 0 then
      table.insert(self._cur_order_list, guid)
      self._cur_gpt_order_by_guid[guid] = order_id
      self._selected_players[guid] = true
    end
  end
  self._last_ui_action = pack(self, M._show_player_selection)
  self:_show_player_selection(CsCoffeeRpUtil.CoffeeRpGetSelectablePlayerCount())
end

function M:open_invite_from_order(order_id)
  if order_id == 0 then
    self:open_main_page()
    return
  end
  self._invite = {
    order_id = order_id,
    inviter_guid = CsCoffeeRpUtil.CoffeeRpGetOrderInviterGuid(order_id),
    invitee_guid = CsCoffeeRpUtil.CoffeeRpGetOrderInviteeGuid(order_id),
    coffee_config_id = CsCoffeeRpUtil.CoffeeRpGetOrderCoffeeConfigId(order_id),
    sweetness = CsCoffeeRpUtil.CoffeeRpGetOrderSweetness(order_id),
    temperature = CsCoffeeRpUtil.CoffeeRpGetOrderTemperature(order_id)
  }
  self._invite_confirm_elapsed = 0
  self._invite_taste_elapsed = 0
  self._invite_confirm_timeout_fired = false
  self._invite_taste_timeout_fired = false
  self:_show_state(UI_STATE.INVITE)
  local coffee_name = CsCoffeeRpUtil.CoffeeRpGetCoffeeName(self._invite.coffee_config_id)
  local invite_template = UIUtil.get_text_by_id("CoffeeRp_BeInvited")
  local player_name = CsCoffeeRpUtil.CoffeeRpGetPlayerName(self._invite.inviter_guid)
  self._invite_confirm_panel:refresh({
    player_name = player_name,
    coffee_message = TextMapFormatUtil.FormatString(invite_template, self:_sweet_name(self._invite.sweetness), self:_heat_name(self._invite.temperature), coffee_name)
  })
  self._invite_taste_panel:refresh({
    player_name = UIUtil.get_text_by_id("CoffeeRp_InvitedByPlayerMsg", player_name),
    coffee_name = coffee_name,
    coffee_icon_path = CsCoffeeRpUtil.CoffeeRpGetCoffeeIconPath(self._invite.coffee_config_id)
  })
end

function M:_init_coffee_items()
  local count = CsCoffeeRpUtil.CoffeeRpGetCoffeeCount()
  if count > SLOT_COUNT.COFFEE then
    Logger.LogError("[CoffeeRpUIAllPage] Coffee config exceeds fixed nine-slot contract: " .. tostring(count))
  end
  local visible_count = math.min(count, SLOT_COUNT.COFFEE)
  for index = 1, SLOT_COUNT.COFFEE do
    local item = self._coffee_items[index]
    if index <= visible_count then
      local config_id = CsCoffeeRpUtil.CoffeeRpGetCoffeeConfigIdAt(index - 1)
      item:refresh({
        config_id = config_id,
        name = CsCoffeeRpUtil.CoffeeRpGetCoffeeName(config_id),
        icon_path = CsCoffeeRpUtil.CoffeeRpGetCoffeeIconPath(config_id),
        price = CsCoffeeRpUtil.CoffeeRpGetCoffeePrice(config_id),
        sweetness = CsCoffeeRpUtil.CoffeeRpGetCoffeeDefaultSweetness(config_id),
        temperature = CsCoffeeRpUtil.CoffeeRpGetCoffeeDefaultTemperature(config_id)
      }, pack(self, M._on_coffee_selected))
      item:set_active(true)
    else
      item:set_active(false)
    end
  end
  if 0 < visible_count then
    self:_on_coffee_selected(CsCoffeeRpUtil.CoffeeRpGetCoffeeConfigIdAt(0))
  end
end

function M:_on_coffee_selected(config_id)
  self._current_coffee = {
    config_id = config_id,
    price_value = CsCoffeeRpUtil.CoffeeRpGetCoffeePrice(config_id),
    sweetness = CsCoffeeRpUtil.CoffeeRpGetCoffeeDefaultSweetness(config_id),
    temperature = CsCoffeeRpUtil.CoffeeRpGetCoffeeDefaultTemperature(config_id)
  }
  for _, item in ipairs(self._coffee_items) do
    if item.is_active then
      item:set_selected(item.config_id == config_id)
    end
  end
  self:_refresh_current_coffee()
end

function M:_refresh_current_order()
  local guid = self._cur_order_list[self._cur_order_index]
  if guid == nil then
    return
  end
  local order_id = self._cur_gpt_order_by_guid[guid] or CsCoffeeRpUtil.CoffeeRpGetOrderIdForTargetWithStatus(guid, ORDER_STATUS.WAIT_INIT)
  if order_id ~= 0 and CsCoffeeRpUtil.CoffeeRpOrderExists(order_id) then
    self:_on_coffee_selected(CsCoffeeRpUtil.CoffeeRpGetOrderCoffeeConfigId(order_id))
    self._current_coffee.sweetness = CsCoffeeRpUtil.CoffeeRpGetOrderSweetness(order_id)
    self._current_coffee.temperature = CsCoffeeRpUtil.CoffeeRpGetOrderTemperature(order_id)
  end
  local for_self = guid == CsCoffeeRpUtil.CoffeeRpGetSelfGuid()
  local free_used = self:_get_draft_self_order_count()
  for _, item in ipairs(self._coffee_items) do
    if item.is_active then
      item:set_free_price(for_self and CsCoffeeRpUtil.CoffeeRpCheckFreeCoffee(free_used))
    end
  end
  self:_refresh_current_coffee()
  self:_refresh_order_steps()
end

function M:_refresh_current_coffee()
  if self._current_coffee == nil then
    return
  end
  local current_guid = self._cur_order_list[self._cur_order_index]
  local price = self._current_coffee.price_value
  if current_guid == CsCoffeeRpUtil.CoffeeRpGetSelfGuid() and CsCoffeeRpUtil.CoffeeRpCheckFreeCoffee(self:_get_draft_self_order_count()) then
    price = 0
  end
  local coffee_name = CsCoffeeRpUtil.CoffeeRpGetCoffeeName(self._current_coffee.config_id)
  UIUtil.set_text(self._txt_current_coffee_name, coffee_name)
  UIUtil.set_text(self._txt_current_coffee_name_edit_taste, coffee_name)
  UIUtil.set_image(self._img_current_coffee_icon, CsCoffeeRpUtil.CoffeeRpGetCoffeeIconPath(self._current_coffee.config_id), self:get_load_proxy())
  UIUtil.set_text(self._txt_current_cost, tostring(price) .. "/" .. tostring(self:_get_current_money()))
  UIUtil.set_text(self._txt_current_sweet, self:_sweet_name(self._current_coffee.sweetness))
  UIUtil.set_text(self._txt_current_heat, self:_heat_name(self._current_coffee.temperature))
end

function M:_get_draft_self_order_count()
  local self_guid = CsCoffeeRpUtil.CoffeeRpGetSelfGuid()
  local count = 0
  for _, draft in ipairs(self._drafts) do
    if draft.invitee_guid == self_guid then
      count = count + 1
    end
  end
  return count
end

function M:_refresh_order_steps()
  for index = 1, SLOT_COUNT.ORDER_STEP do
    local item = self._step_items[index]
    local guid = self._cur_order_list[index]
    if guid ~= nil then
      item:refresh({
        guid = guid,
        name = CsCoffeeRpUtil.CoffeeRpGetPlayerName(guid),
        icon_path = CsCoffeeRpUtil.CoffeeRpGetPlayerIconPath(guid),
        current = index == self._cur_order_index
      })
      item:set_active(true)
    else
      item:set_active(false)
    end
  end
end

function M:_show_order_for_self()
  self._cur_order_list = {
    CsCoffeeRpUtil.CoffeeRpGetSelfGuid()
  }
  self._cur_order_index = 1
  self:_show_order_page()
end

function M:_show_order_for_empty_list()
  local player_count = CsCoffeeRpUtil.CoffeeRpGetSelectablePlayerCount()
  if player_count <= 1 then
    show_tip("CoffeeRp_NoOtherPlayer")
    return
  end
  self._cur_order_list = {}
  self._cur_gpt_order_by_guid = {}
  self._selected_players = {}
  self._last_ui_action = pack(self, M.open_main_page)
  self:_show_player_selection(player_count)
end

function M:_show_player_selection(player_count)
  self:_show_state(UI_STATE.PLAYERS)
  local count = player_count or CsCoffeeRpUtil.CoffeeRpGetSelectablePlayerCount()
  if count > SLOT_COUNT.PLAYER then
    Logger.LogError("[CoffeeRpUIAllPage] Player count exceeds fixed four-slot contract: " .. tostring(count))
  end
  local visible_count = math.min(count, SLOT_COUNT.PLAYER)
  for index = 1, SLOT_COUNT.PLAYER do
    local item = self._player_items[index]
    if index <= visible_count then
      local guid = CsCoffeeRpUtil.CoffeeRpGetSelectablePlayerGuidAt(index - 1)
      local order_id = self._cur_gpt_order_by_guid[guid] or 0
      item:refresh({
        guid = guid,
        order_id = order_id,
        name = CsCoffeeRpUtil.CoffeeRpGetPlayerName(guid),
        icon_path = CsCoffeeRpUtil.CoffeeRpGetPlayerIconPath(guid),
        can_order = CsCoffeeRpUtil.CoffeeRpCanOrderFor(guid, order_id),
        selected = self._selected_players[guid] == true
      }, pack(self, M._on_player_selected))
      item:set_active(true)
    else
      item:set_active(false)
    end
  end
end

function M:_on_player_selected(guid, selected)
  self._selected_players[guid] = selected
end

function M:_on_confirm_players()
  self._cur_order_list = {}
  self._cur_order_index = 1
  for _, item in ipairs(self._player_items) do
    if item.is_active then
      local guid = item.guid
      local order_id = self._cur_gpt_order_by_guid[guid] or 0
      if self._selected_players[guid] and CsCoffeeRpUtil.CoffeeRpCanOrderFor(guid, order_id) then
        table.insert(self._cur_order_list, guid)
      end
    end
  end
  if #self._cur_order_list == 0 then
    show_tip("CoffeeRp_Select_Empty")
    return
  end
  self:_show_order_page()
end

function M:_show_order_page()
  self._drafts = {}
  self:_show_state(UI_STATE.ORDER)
  self:_init_coffee_items()
  self:_refresh_current_order()
end

function M:_get_current_money()
  local money = CsCoffeeRpUtil.CoffeeRpGetCurrentGold()
  local free_count = 0
  local self_guid = CsCoffeeRpUtil.CoffeeRpGetSelfGuid()
  for _, draft in ipairs(self._drafts) do
    local price = CsCoffeeRpUtil.CoffeeRpGetCoffeePrice(draft.coffee_config_id)
    if draft.invitee_guid == self_guid and CsCoffeeRpUtil.CoffeeRpCheckFreeCoffee(free_count) then
      free_count = free_count + 1
      price = 0
    end
    money = money - price
  end
  return money
end

function M:_on_order_click()
  if self._order_count ~= 0 or self._current_coffee == nil then
    return
  end
  if CsCoffeeRpUtil.CoffeeRpIsNaLuoLeaving() then
    show_tip("CoffeeRp_NaLuoLeaved")
    return
  end
  local invitee_guid = self._cur_order_list[self._cur_order_index]
  local order_price = self._current_coffee.price_value
  if invitee_guid == CsCoffeeRpUtil.CoffeeRpGetSelfGuid() and CsCoffeeRpUtil.CoffeeRpCheckFreeCoffee(self:_get_draft_self_order_count()) then
    order_price = 0
  end
  if order_price > self:_get_current_money() then
    show_tip("CoffeeRp_Not_Enough_Money")
    return
  end
  if not CsCoffeeRpUtil.CoffeeRpIsEntityValid(invitee_guid) then
    show_tip("CoffeeRp_PlayerLeaved")
    return
  end
  table.insert(self._drafts, {
    order_id = self._cur_gpt_order_by_guid[invitee_guid] or 0,
    invitee_guid = invitee_guid,
    coffee_config_id = self._current_coffee.config_id,
    sweetness = self._current_coffee.sweetness,
    temperature = self._current_coffee.temperature
  })
  self._cur_order_index = self._cur_order_index + 1
  if self._cur_order_index <= #self._cur_order_list then
    self:_refresh_current_order()
    return
  end
  self._submit_generation = self._submit_generation + 1
  local submit_generation = self._submit_generation
  self._order_count = #self._drafts
  for _, draft in ipairs(self._drafts) do
    table.insert(self._submitted_orders_to_retain, draft)
    CsCoffeeRpUtil.CoffeeRpRequestOrder(draft.order_id, draft.invitee_guid, draft.coffee_config_id, draft.sweetness, draft.temperature, function(retcode)
      self:_on_order_response(submit_generation, retcode)
    end)
  end
end

function M:_on_order_response(submit_generation, retcode)
  if submit_generation ~= self._submit_generation then
    return
  end
  if retcode ~= 0 then
    Logger.LogError("[CoffeeRpUIAllPage] order failed: " .. tostring(retcode))
  end
  if 0 >= self._order_count then
    return
  end
  self._order_count = self._order_count - 1
  if self._order_count == 0 then
    self:_request_close()
  end
end

function M:_open_order_taste_detail()
  self:_show_state(UI_STATE.TASTE)
  self:_refresh_taste_toggles()
end

function M:_close_order_taste_detail()
  self:_show_state(UI_STATE.ORDER)
  self:_refresh_current_coffee()
end

function M:_refresh_taste_toggles()
  local target = self._current_coffee
  if target == nil then
    return
  end
  self._is_refreshing_toggles = true
  self._tog_order_sweet_full.isOn = target.sweetness == TASTE_VALUE.HIGH
  self._tog_order_sweet_half.isOn = target.sweetness == TASTE_VALUE.NORMAL
  self._tog_order_sweet_none.isOn = target.sweetness == TASTE_VALUE.LOW
  self._tog_order_heat_hot.isOn = target.temperature == TASTE_VALUE.HIGH
  self._tog_order_heat_normal.isOn = target.temperature == TASTE_VALUE.NORMAL
  self._tog_order_heat_cold.isOn = target.temperature == TASTE_VALUE.LOW
  self:_refresh_taste_toggle_visual(self._tog_order_sweet_full, target.sweetness == TASTE_VALUE.HIGH)
  self:_refresh_taste_toggle_visual(self._tog_order_sweet_half, target.sweetness == TASTE_VALUE.NORMAL)
  self:_refresh_taste_toggle_visual(self._tog_order_sweet_none, target.sweetness == TASTE_VALUE.LOW)
  self:_refresh_taste_toggle_visual(self._tog_order_heat_hot, target.temperature == TASTE_VALUE.HIGH)
  self:_refresh_taste_toggle_visual(self._tog_order_heat_normal, target.temperature == TASTE_VALUE.NORMAL)
  self:_refresh_taste_toggle_visual(self._tog_order_heat_cold, target.temperature == TASTE_VALUE.LOW)
  self._is_refreshing_toggles = false
end

function M:_on_accept_invite()
  if self._invite == nil then
    return
  end
  self._invite_confirm_elapsed = 0
  self._invite_taste_elapsed = 0
  self._invite_taste_panel:set_taste(self._invite.sweetness, self._invite.temperature)
  self:_show_state(UI_STATE.INVITE_TASTE)
end

function M:_on_invite_taste_change(is_sweet, value)
  if self._invite == nil then
    return
  end
  if is_sweet then
    self._invite.sweetness = value
  else
    self._invite.temperature = value
  end
end

function M:_on_reject(is_timeout)
  if self._invite == nil then
    return
  end
  show_tip("CoffeeRp_RejectTarget")
  CsCoffeeRpUtil.CoffeeRpConfirmInvite(self._invite.order_id, false, is_timeout, 0, 0)
  self:_request_close()
end

function M:_on_confirm_invite()
  if self._invite == nil then
    return
  end
  if not CsCoffeeRpUtil.CoffeeRpOrderExists(self._invite.order_id) then
    show_tip("CoffeeRp_Treat_Leave")
    self:_request_close()
    return
  end
  local invite = self._invite
  self:_request_close()
  CsCoffeeRpUtil.CoffeeRpConfirmInvite(invite.order_id, true, false, invite.sweetness, invite.temperature)
end

function M:_update_invite_countdowns(delta_time)
  if self._invite == nil then
    return
  end
  if self._invite_confirm_panel.is_active and not self._invite_confirm_timeout_fired then
    self._invite_confirm_elapsed = self._invite_confirm_elapsed + delta_time
    self._invite_confirm_panel:set_countdown_fill(self._invite_confirm_elapsed / INVITE_TIMEOUT.CONFIRM)
    if self._invite_confirm_elapsed >= INVITE_TIMEOUT.CONFIRM then
      self._invite_confirm_timeout_fired = true
      self:_on_reject(true)
    end
  elseif self._invite_taste_panel.is_active and not self._invite_taste_timeout_fired then
    self._invite_taste_elapsed = self._invite_taste_elapsed + delta_time
    local remain_time = math.max(0, math.ceil(INVITE_TIMEOUT.TASTE - self._invite_taste_elapsed))
    self._invite_taste_panel:set_countdown(remain_time)
    if self._invite_taste_elapsed >= INVITE_TIMEOUT.TASTE then
      self._invite_taste_timeout_fired = true
      self:_on_reject(true)
    end
  end
end

function M:_on_order_page_close()
  if self._last_ui_action then
    self._last_ui_action()
  end
  if self._close_ui_on_return then
    self:_request_close()
  end
end

function M:_on_try_selection_close()
  if self._last_ui_action then
    self._last_ui_action()
  else
    self:open_main_page()
  end
  if self._close_ui_on_return or self._on_gpt_selection then
    self:_request_close()
  end
end

function M:_request_close()
  if self._is_closing then
    return
  end
  self._is_closing = true
  self:close_self()
end

function M:_close_with_cleanup()
  if self._close_cleanup_done then
    return
  end
  self._close_cleanup_done = true
  self._is_closing = true
  self._submit_generation = self._submit_generation + 1
  self._order_count = 0
  self._close_ui_on_return = false
  self._on_gpt_selection = false
  CsCoffeeRpUtil.CoffeeRpBeginCloseUI()
  for _, draft in ipairs(self._submitted_orders_to_retain) do
    local order_id = draft.order_id
    if order_id == 0 then
      order_id = CsCoffeeRpUtil.CoffeeRpGetOrderIdForTargetWithStatus(draft.invitee_guid, ORDER_STATUS.WAIT_INIT)
    end
    if order_id ~= 0 then
      CsCoffeeRpUtil.CoffeeRpRetainCloseOrder(order_id)
    end
  end
  CsCoffeeRpUtil.CoffeeRpFinishCloseUI()
  self._drafts = {}
  self._submitted_orders_to_retain = {}
  self._invite = nil
  self._cur_order_list = {}
  self._cur_gpt_order_by_guid = {}
  self._selected_players = {}
end

function M:_sweet_name(value)
  if value == TASTE_VALUE.HIGH then
    return UIUtil.get_text_by_id("CoffeeRp_Sugger_Full")
  end
  if value == TASTE_VALUE.LOW then
    return UIUtil.get_text_by_id("CoffeeRp_Sugger_No")
  end
  return UIUtil.get_text_by_id("CoffeeRp_Sugger_Half")
end

function M:_heat_name(value)
  if value == TASTE_VALUE.HIGH then
    return UIUtil.get_text_by_id("CoffeeRp_Heat_Hot")
  end
  if value == TASTE_VALUE.LOW then
    return UIUtil.get_text_by_id("CoffeeRp_Heat_Cold")
  end
  return UIUtil.get_text_by_id("CoffeeRp_Heat_Normal")
end

return M
