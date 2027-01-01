local M = G.Class("HairDyeingFlowerExchangePage", G.UIWindow)
local base = G.UIWindow
local bag_panel_cls = "UI/HairDyeing/HairDyeingFlowerExchangeBagPanel"
local flower_detail_panel_cls = "UI/HairDyeing/HairDyeingFlowerDetailPanel"
local sel_flower_item_cls = "UI/HairDyeing/HairDyeingSelectedFlowerItem"
local default_exchange_id = 1
local SELECT_TOTAL_TEXT_ID = "HairDyeing_FlowerExchange_SelectedTotal"
local EMPTY_TEXT_ID = "HairDyeing_UI_Text3"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/HairDyeing/HairDyeingNPCExchangePage"
  self.config.type = EUIType.Page
  self.common_bag_panel = nil
  self._flower_detail_panel = nil
  self._detail_num_panel = nil
  self._detail_num_slider = nil
  self._detail_num_text = nil
  self._detail_num_btn_add = nil
  self._detail_num_btn_subtract = nil
  self._detail_num_price = nil
  self._sel_flower_items = nil
  self._selected_counts = {}
  self._selected_item_order = {}
  self._selected_detail_guid = nil
  self._selected_detail_data = nil
  self._exchange_id = default_exchange_id
  self._consume_ranks = {}
  self._required_flower_count = 0
  self._remaining_exchange_count = 0
  self._max_exchange_count = 0
  self._reward_item_id = 0
  self._reward_item_count = 0
  self._on_exchange_success = nil
  self._is_requesting = false
  self._pending_expected_reward_count = 0
  self._config_ready = false
  self._ignore_detail_num_callback = false
  self._countdown_co = nil
  self.is_need_lock_other_item = false
end

function M:on_create()
  base.on_create(self)
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_exchange, pack(self, M._on_btn_exchange))
  self:bind_callback(self._btn_help_dark, function()
    UIManagerInstance:open("UI/CommonUI/IntroductionDialog", 55)
  end)
  if not is_null(self._trans_flower_detail) then
    self._flower_detail_panel = self:add_panel(flower_detail_panel_cls, self._trans_flower_detail)
    self._flower_detail_panel:refresh(nil)
  end
  self:_bind_detail_num_controls()
  if not is_null(self._trans_lite_common_bag) then
    self.common_bag_panel = self:add_panel(bag_panel_cls, self._trans_lite_common_bag)
    self.common_bag_panel:set_extra_data(back_bag_module.bag_main_type.normal)
    self.common_bag_panel:set_cur_item_select_type(back_bag_module.packet_item_select_type.num_multi_selected)
    self.common_bag_panel:refresh_data(back_bag_module.bag_show_type.hair_dye_flower)
  end
end

function M:_bind_detail_num_controls()
  local trans = self._trans_item_num_panel
  if is_null(trans) then
    return
  end
  local panel = self:add_panel("UIFramework/Base/UIBase", trans)
  self._detail_num_panel = panel
  self._detail_num_slider = panel._slider_num
  self._detail_num_text = panel._txt_detail_num
  self._detail_num_btn_add = panel._btn_add_deep
  self._detail_num_btn_subtract = panel._btn_minus_deep
  self._detail_num_price = panel._trans_price_parent
  panel:set_active(false)
  if not self:_is_detail_num_panel_ready() then
    Logger.LogWarning("[HairDyeExchange] embedded quantity slider/button/text binding is missing.")
    return
  end
  self._detail_num_slider.wholeNumbers = true
  self:bind_callback(self._detail_num_slider, function(value)
    if self._ignore_detail_num_callback then
      return
    end
    self:_refresh_detail_num_controls()
    self:_on_detail_num_changed(value)
  end)
  self:bind_callback(self._detail_num_btn_add, function()
    self._detail_num_slider.value = self._detail_num_slider.value + 1
  end)
  self:bind_callback(self._detail_num_btn_subtract, function()
    self._detail_num_slider.value = self._detail_num_slider.value - 1
  end)
end

function M:_is_detail_num_panel_ready()
  return not_null(self._detail_num_slider) and not_null(self._detail_num_text) and not_null(self._detail_num_btn_add) and not_null(self._detail_num_btn_subtract)
end

function M:_refresh_detail_num_controls()
  local slider = self._detail_num_slider
  UIUtil.set_text(self._detail_num_text, item_module:get_item_num_str(math.modf(slider.value)))
  self._detail_num_btn_add.interactable = slider.value < slider.maxValue
  self._detail_num_btn_subtract.interactable = slider.value > slider.minValue
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:on_open()
  base.on_open(self)
  hair_dyeing_module:report_flower_exchange_page_open()
end

function M:on_enable()
  base.on_enable(self)
  self._is_requesting = false
  self:_refresh_entry_data()
  self:_setup_bag()
  self:_clear_selection()
  self:_refresh_static_texts()
  self:_refresh_remaining_count()
  self:_refresh_exchange_state()
  self:_start_countdown_timer()
end

function M:on_disable()
  self:_stop_countdown_timer()
  base.on_disable(self)
end

function M:on_destroy()
  self:_stop_countdown_timer()
  self.common_bag_panel = nil
  self._flower_detail_panel = nil
  self._detail_num_panel = nil
  self._detail_num_slider = nil
  self._detail_num_text = nil
  self._detail_num_btn_add = nil
  self._detail_num_btn_subtract = nil
  self._detail_num_price = nil
  self._sel_flower_items = nil
  self._selected_detail_data = nil
  self._on_exchange_success = nil
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.update_bag_item_selected_num, function(server_data)
    self:_on_selected_num_changed(server_data)
  end)
  self:add_evt_listener(EventID.LuaChangePacket, function()
    if not is_null(self.common_bag_panel) then
      self.common_bag_panel:refresh_bag()
    end
    self:_refresh_selection_after_inventory_change()
  end)
  self:add_evt_listener(EventID.LuaHairDyeRabbitExchangeResult, pack(self, M._on_exchange_result))
  self:add_evt_listener(EventID.LuaHairDyeRabbitExchangeInfoChanged, pack(self, M._on_exchange_info_changed))
end

function M:_refresh_entry_data()
  local data = self:get_extra_data() or {}
  self._exchange_id = data.exchange_id or default_exchange_id
  self._on_exchange_success = data.on_exchange_success
  self:_refresh_exchange_config()
end

function M:_refresh_exchange_config()
  local config = hair_dyeing_module:get_flower_exchange_config(self._exchange_id)
  self._config_ready = config ~= nil
  if config == nil then
    self._consume_ranks = {}
    self._required_flower_count = 0
    self._remaining_exchange_count = 0
    self._max_exchange_count = 0
    self._reward_item_id = 0
    self._reward_item_count = 0
    return
  end
  self._consume_ranks = config.consume_ranks
  self._required_flower_count = config.required_flower_count
  self._remaining_exchange_count = config.remaining_exchange_count
  self._max_exchange_count = config.max_exchange_count
  self._reward_item_id = config.reward_item_id
  self._reward_item_count = config.reward_item_count
end

function M:_setup_bag()
  if is_null(self.common_bag_panel) then
    return
  end
  self.common_bag_panel:clear_all_select_item_data()
  self.common_bag_panel:set_extra_data(back_bag_module.bag_main_type.normal)
  self.common_bag_panel:set_cur_item_select_type(back_bag_module.packet_item_select_type.num_multi_selected)
  self.common_bag_panel:refresh_data(back_bag_module.bag_show_type.hair_dye_flower)
  self.common_bag_panel:set_filter_tags(nil)
  self.common_bag_panel:set_filter_ranks(self._consume_ranks)
  self.common_bag_panel:refresh_ui()
end

function M:_clear_selection()
  self._selected_counts = {}
  self._selected_item_order = {}
  self._selected_detail_guid = nil
  self._selected_detail_data = nil
  if not is_null(self.common_bag_panel) then
    self.common_bag_panel._selected_guid_by_item_id = {}
    self.common_bag_panel:clear_all_select_item_data()
    self.common_bag_panel:set_select_item_index(0)
    self.common_bag_panel:refresh_bag()
    self.common_bag_panel:refresh_title()
  end
  self:_refresh_selection_ui()
end

function M:get_required_flower_count()
  return self._required_flower_count
end

function M:get_selected_flower_count()
  local total = 0
  for _, count in pairs(self._selected_counts or {}) do
    total = total + count
  end
  return total
end

function M:is_flower_selected(item_id)
  self:_rebuild_selected_counts()
  return 0 < (self._selected_counts[item_id] or 0)
end

function M:get_fixed_select_num(server_data)
  if is_null(server_data) then
    return 0
  end
  self:_rebuild_selected_counts()
  return self._selected_counts[server_data.ConfigId] or 0
end

function M:_get_select_capacity(server_data, current_num)
  if is_null(server_data) then
    return 0
  end
  self:_rebuild_selected_counts()
  local item_id = server_data.ConfigId
  local current = self._selected_counts[item_id] or current_num or 0
  local owned = hair_dyeing_module:get_material_num(item_id)
  return math.max(owned, current, 0)
end

function M:_get_max_total_for_item(item_id)
  if self._required_flower_count <= 0 then
    return 0
  end
  self:_rebuild_selected_counts()
  local total_capacity = self._required_flower_count * math.max(1, self._remaining_exchange_count)
  local others = self:get_selected_flower_count() - (item_id ~= nil and (self._selected_counts[item_id] or 0) or 0)
  return math.max(0, total_capacity - others)
end

function M:_calc_default_select_num(item_id)
  local owned = hair_dyeing_module:get_material_num(item_id) or 0
  if owned <= 0 then
    return 0
  end
  if 0 >= self._required_flower_count then
    return 1
  end
  return math.min(owned, self:_get_max_total_for_item(item_id))
end

function M:_show_select_blocked_tip(text_id)
  local bag = self.common_bag_panel
  if is_null(bag) or bag.is_selecting_by_click == nil or not bag:is_selecting_by_click() then
    return
  end
  UIUtil.show_tips_by_text_id(text_id)
end

function M:get_max_select_item_num(server_data, current_num)
  if is_null(server_data) then
    return 0
  end
  if self._config_ready and 0 >= self._remaining_exchange_count then
    self:_show_select_blocked_tip("HairDyeing_FlowerExchange_CycleLimit")
    return 0
  end
  local is_initial_select = current_num == nil or current_num <= 0
  if is_initial_select and 0 < self._required_flower_count and 0 >= self:_get_max_total_for_item(server_data.ConfigId) then
    self:_show_select_blocked_tip("HairDyeing_FlowerExchange_SelectEnough")
    return 0
  end
  local max_select_num = self:_get_select_capacity(server_data, current_num)
  if max_select_num <= 0 then
    return 0
  end
  if is_initial_select then
    return self:_calc_default_select_num(server_data.ConfigId)
  end
  return math.min(current_num, max_select_num)
end

function M:subtract_select_item_num(_server_data, current_num)
  return math.max(0, (current_num or 0) - 1)
end

function M:should_show_zero_num_item_detail(server_data)
  if self._remaining_exchange_count <= 0 then
    return false
  end
  if not is_null(server_data) and 0 < self._required_flower_count and 0 >= self:_get_max_total_for_item(server_data.ConfigId) then
    return false
  end
  return true
end

function M:refresh_selected_ui(item_data)
  local server_data = item_data and item_data.server_data or nil
  self._selected_detail_guid = item_data and item_data.guid or nil
  self._selected_detail_data = server_data
  if not is_null(server_data) and self._selected_detail_guid ~= nil then
    self:_rebuild_selected_counts()
    local item_id = server_data.ConfigId
    local current = self._selected_counts[item_id] or 0
    if current <= 0 then
      local default_num = self:_calc_default_select_num(item_id)
      if 0 < default_num then
        self.common_bag_panel:change_item_num_by_guid(self._selected_detail_guid, default_num)
        self:_rebuild_selected_counts()
      else
        Logger.LogWarning(string.format("[HairDyeExchange] default selection skipped. itemId=%s, owned=%s, selected=%s, configReady=%s", tostring(item_id), tostring(hair_dyeing_module:get_material_num(item_id)), tostring(self:get_selected_flower_count()), tostring(self._config_ready)))
      end
    end
  end
  self:_refresh_selected_detail()
end

function M:bag_panel_tog_change(_cur_tog_type)
end

function M:_on_selected_num_changed(server_data)
  self:_rebuild_selected_counts()
  self:_update_selected_item_order(not is_null(server_data) and server_data.ConfigId or nil)
  if not is_null(server_data) and self._selected_detail_data ~= nil and server_data.ConfigId == self._selected_detail_data.ConfigId then
    self._selected_detail_data = server_data
    self._selected_detail_guid = server_data.StackGuid
  end
  self:_refresh_selection_ui()
end

function M:_update_selected_item_order(changed_item_id)
  local next_order = {}
  local included_item_ids = {}
  for _, item_id in ipairs(self._selected_item_order or {}) do
    if 0 < (self._selected_counts[item_id] or 0) then
      table.insert(next_order, item_id)
      included_item_ids[item_id] = true
    end
  end
  if changed_item_id ~= nil and 0 < (self._selected_counts[changed_item_id] or 0) and not included_item_ids[changed_item_id] then
    table.insert(next_order, changed_item_id)
  end
  self._selected_item_order = next_order
end

function M:_rebuild_selected_counts()
  local selected_counts = {}
  if not is_null(self.common_bag_panel) then
    for _, item in ipairs(self.common_bag_panel:get_all_select_item_data() or {}) do
      local server_data = item.server_data
      if not is_null(server_data) and 0 < (item.num or 0) then
        selected_counts[server_data.ConfigId] = (selected_counts[server_data.ConfigId] or 0) + item.num
      end
    end
  end
  self._selected_counts = selected_counts
end

function M:_refresh_selection_after_inventory_change()
  self:_rebuild_selected_counts()
  for item_id, count in pairs(self._selected_counts) do
    if count > hair_dyeing_module:get_material_num(item_id) then
      if self._remaining_exchange_count > 0 then
        self:_clamp_selection_to_remaining()
        self:_refresh_selection_ui()
      else
        self:_clear_selection()
        self:_refresh_exchange_state()
      end
      return
    end
  end
  self:_refresh_selection_ui()
end

function M:_clamp_selection_to_remaining()
  if is_null(self.common_bag_panel) then
    return
  end
  self:_rebuild_selected_counts()
  local remaining_capacity = self._required_flower_count * math.max(0, self._remaining_exchange_count)
  if remaining_capacity <= 0 then
    self:_clear_selection()
    return
  end
  local ordered_item_ids = {}
  local included_item_ids = {}
  for _, item_id in ipairs(self._selected_item_order or {}) do
    if 0 < (self._selected_counts[item_id] or 0) then
      table.insert(ordered_item_ids, item_id)
      included_item_ids[item_id] = true
    end
  end
  for item_id, count in pairs(self._selected_counts) do
    if 0 < count and not included_item_ids[item_id] then
      table.insert(ordered_item_ids, item_id)
    end
  end
  local changed = false
  for _, item_id in ipairs(ordered_item_ids) do
    local count = self._selected_counts[item_id] or 0
    local owned = hair_dyeing_module:get_material_num(item_id) or 0
    local target = math.min(count, owned, remaining_capacity)
    remaining_capacity = remaining_capacity - target
    if count > target then
      changed = true
      for _, guid in ipairs(self:_get_selected_guids_by_item_id(item_id)) do
        self.common_bag_panel:set_select_num_keep_focus(guid, target)
        target = 0
      end
    end
  end
  if changed then
    self:_rebuild_selected_counts()
    self:_update_selected_item_order(nil)
    self.common_bag_panel:refresh_title()
  end
end

function M:_get_selected_guids_by_item_id(item_id)
  local guids = {}
  if is_null(self.common_bag_panel) then
    return guids
  end
  local stack = self.common_bag_panel._tbl_cur_multi_stack or {}
  for guid, num in pairs(stack) do
    if 0 < (num or 0) then
      local item = self.common_bag_panel:get_item_by_guid(guid)
      if not is_null(item) and item.ConfigId == item_id then
        table.insert(guids, guid)
      end
    end
  end
  return guids
end

function M:_refresh_selection_ui()
  if not is_null(self.common_bag_panel) then
    self.common_bag_panel:refresh_title()
  end
  self:_refresh_selected_flower_list()
  self:_refresh_selected_detail()
  self:_refresh_exchange_state()
end

function M:_refresh_selected_flower_list()
  self:_refresh_empty_state(self:get_selected_flower_count() <= 0)
  if is_null(self._list_binder_select_flower) then
    return
  end
  local flower_items = {}
  for item_id, count in pairs(self._selected_counts or {}) do
    if 0 < count then
      table.insert(flower_items, {item_id = item_id, count = count})
    end
  end
  table.sort(flower_items, function(left, right)
    return left.item_id < right.item_id
  end)
  self._sel_flower_items = self._sel_flower_items or {}
  local max_num = math.max(#self._sel_flower_items, #flower_items)
  for i = 1, max_num do
    local entry = flower_items[i]
    local item = self._sel_flower_items[i]
    if item == nil and entry then
      local go = self._list_binder_select_flower:AddItem(0)
      if is_null(go) then
        break
      end
      item = self:add_panel(sel_flower_item_cls, go)
      item:set_on_click(pack(self, M._on_selected_flower_click))
      self._sel_flower_items[i] = item
    end
    if item then
      if entry then
        item:set_active(true)
        item:refresh({
          item_id = entry.item_id,
          show_num = entry.count
        })
      else
        item:set_active(false)
      end
    end
  end
  if not is_null(self._txt_select_num) then
    UIUtil.set_text_by_id(self._txt_select_num, SELECT_TOTAL_TEXT_ID, self:get_selected_flower_count())
  end
end

function M:_on_selected_flower_click(item_id)
  if item_id == nil or is_null(self.common_bag_panel) then
    return
  end
  local selected_guids = self:_get_selected_guids_by_item_id(item_id)
  if #selected_guids == 0 then
    return
  end
  for _, guid in ipairs(selected_guids) do
    self.common_bag_panel:set_select_num_keep_focus(guid, 0)
  end
  self:_rebuild_selected_counts()
  self:_update_selected_item_order(item_id)
  if not is_null(self._selected_detail_data) and self._selected_detail_data.ConfigId == item_id then
    self.common_bag_panel:set_select_item_index(0)
  end
  self:_refresh_selection_ui()
end

function M:_refresh_empty_state(is_empty)
  if not is_null(self._ui_state_group_empty_right) then
    self._ui_state_group_empty_right:SetState(is_empty and 0 or 1)
  end
  if is_empty and not is_null(self._txt_empty) then
    UIUtil.set_text_by_id(self._txt_empty, EMPTY_TEXT_ID, self._required_flower_count)
  end
end

function M:_refresh_selected_detail()
  local server_data = self._selected_detail_data
  if not is_null(self._flower_detail_panel) then
    self._flower_detail_panel:refresh({
      item_id = not is_null(server_data) and server_data.ConfigId or 0,
      server_data = server_data,
      show_color_num = false
    })
  end
  if is_null(server_data) then
    if self._detail_num_panel then
      self._detail_num_panel:set_active(false)
    end
    return
  end
  if not self:_is_detail_num_panel_ready() then
    return
  end
  local current = self._selected_counts[server_data.ConfigId] or 0
  local max_num = current
  if 0 < self._remaining_exchange_count then
    max_num = self:_get_select_capacity(server_data, current)
    if 0 < self._required_flower_count then
      max_num = math.min(max_num, self:_get_max_total_for_item(server_data.ConfigId))
    end
    max_num = math.max(max_num, current)
  end
  local slider = self._detail_num_slider
  self._ignore_detail_num_callback = true
  slider.minValue = 0
  slider.maxValue = max_num
  slider.value = current
  slider.interactable = 0 < self._remaining_exchange_count and 0 < max_num
  self:_refresh_detail_num_controls()
  self._ignore_detail_num_callback = false
  if not is_null(self._detail_num_price) then
    UIUtil.set_active(self._detail_num_price, false)
  end
  self._detail_num_panel:set_active(true)
end

function M:_on_detail_num_changed(value)
  if self._ignore_detail_num_callback then
    return
  end
  if is_null(self.common_bag_panel) or self._selected_detail_guid == nil then
    return
  end
  local target = math.max(0, math.floor((value or 0) + 0.5))
  self.common_bag_panel:set_select_num_keep_focus(self._selected_detail_guid, target)
  self:_rebuild_selected_counts()
  self:_update_selected_item_order(not is_null(self._selected_detail_data) and self._selected_detail_data.ConfigId or nil)
  if target <= 0 then
    self.common_bag_panel:set_select_item_index(0)
  end
  self.common_bag_panel:refresh_title()
  self:_refresh_selected_flower_list()
  self:_refresh_exchange_state()
end

function M:_refresh_static_texts()
  self:_refresh_countdown_text()
end

local COUNTDOWN_TEXT_ID = "HairDyeing_UI_Text2"

function M:_start_countdown_timer()
  self:_stop_countdown_timer()
  self:_schedule_countdown_refresh()
end

function M:_schedule_countdown_refresh()
  self._countdown_co = CsCoroutineManagerUtil.InvokeRealtime(1, function()
    self._countdown_co = nil
    if is_null(self.game_obj) or not self.is_active then
      return
    end
    self:_refresh_countdown_text()
    if not is_null(self.game_obj) and self.is_active then
      self:_schedule_countdown_refresh()
    end
  end)
end

function M:_stop_countdown_timer()
  if self._countdown_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._countdown_co)
    self._countdown_co = nil
  end
end

function M:_refresh_countdown_text()
  if is_null(self._txt_countdown) then
    return
  end
  local remain_seconds = self:_calc_countdown_remain_seconds()
  if remain_seconds == nil or remain_seconds <= 0 then
    UIUtil.set_text(self._txt_countdown, "")
    return
  end
  UIUtil.set_text_by_id(self._txt_countdown, COUNTDOWN_TEXT_ID, UIUtil.format_left_time(remain_seconds))
end

function M:_calc_countdown_remain_seconds()
  return hair_dyeing_module:get_flower_exchange_refresh_remain_seconds(self._exchange_id)
end

function M:_refresh_remaining_count()
  UIUtil.set_text_by_id(self._txt_remaining_count, "HairDyeing_FlowerExchange_RemainingCount", self._remaining_exchange_count, self._max_exchange_count)
end

function M:_has_complete_exchange_materials()
  return self._required_flower_count > 0 and self:get_selected_flower_count() >= self._required_flower_count
end

function M:_can_exchange()
  return not self._is_requesting and self._config_ready and self._remaining_exchange_count > 0 and self:_has_complete_exchange_materials()
end

function M:_refresh_exchange_state()
  local can_attempt_exchange = not self._is_requesting and self._config_ready and self:_has_complete_exchange_materials()
  if not is_null(self._btn_exchange) then
    self._btn_exchange.interactable = can_attempt_exchange
  end
end

function M:_on_btn_exchange()
  if not self._config_ready then
    UIUtil.show_tips_by_text_id("HairDyeing_FlowerExchange_NotReady")
    return
  end
  if self._remaining_exchange_count <= 0 then
    UIUtil.show_tips_by_text_id("HairDyeing_FlowerExchange_CycleLimit")
    return
  end
  if not self:_has_complete_exchange_materials() then
    UIUtil.show_tips_by_text_id("HairDyeing_FlowerExchange_NotEnough", self._required_flower_count)
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("HairDyeing_FlowerExchange_ConfirmContent", self:_calc_expected_reward_count()), UIUtil.get_text_by_id("HairDyeing_FlowerExchange_Confirm"), UIUtil.get_text_by_id("HairDyeing_FlowerExchange_Cancel"), UIUtil.get_text_by_id("HairDyeing_FlowerExchange_ConfirmTitle"))
  popup:set_callbacks(pack(self, M._request_exchange_confirmed))
  popup:show()
end

function M:_calc_expected_reward_count()
  local selected_total = self:get_selected_flower_count()
  if selected_total <= 0 or 0 >= self._required_flower_count or 0 >= self._reward_item_count or 0 >= self._remaining_exchange_count then
    return 0
  end
  local times = math.floor(selected_total / self._required_flower_count)
  times = math.min(times, self._remaining_exchange_count)
  return times * self._reward_item_count
end

function M:_calc_request_flower_total()
  local selected_total = self:get_selected_flower_count()
  if selected_total <= 0 or 0 >= self._required_flower_count then
    return 0
  end
  local times = math.floor(selected_total / self._required_flower_count)
  times = math.min(times, math.max(0, self._remaining_exchange_count))
  return times * self._required_flower_count
end

function M:_build_material_lists()
  local material_ids = {}
  local material_counts = {}
  local included_item_ids = {}
  local remaining_total = self:_calc_request_flower_total()
  
  local function append_material(item_id, count)
    local send_count = math.min(count, remaining_total)
    if send_count <= 0 then
      return
    end
    remaining_total = remaining_total - send_count
    table.insert(material_ids, item_id)
    table.insert(material_counts, send_count)
  end
  
  for _, item_id in ipairs(self._selected_item_order or {}) do
    local count = self._selected_counts[item_id] or 0
    if 0 < count then
      append_material(item_id, count)
      included_item_ids[item_id] = true
    end
  end
  local missing_item_ids = {}
  for item_id, count in pairs(self._selected_counts or {}) do
    if 0 < count and not included_item_ids[item_id] then
      table.insert(missing_item_ids, item_id)
    end
  end
  table.sort(missing_item_ids)
  for _, item_id in ipairs(missing_item_ids) do
    append_material(item_id, self._selected_counts[item_id])
  end
  return material_ids, material_counts
end

function M:_request_exchange_confirmed()
  self:_refresh_exchange_config()
  self:_clamp_selection_to_remaining()
  self:_rebuild_selected_counts()
  if not self:_can_exchange() then
    if self._remaining_exchange_count <= 0 then
      UIUtil.show_tips_by_text_id("HairDyeing_FlowerExchange_CycleLimit")
    else
      UIUtil.show_tips_by_text_id("HairDyeing_FlowerExchange_NotEnough", self._required_flower_count)
    end
    self:_refresh_selection_ui()
    return
  end
  self._pending_expected_reward_count = self:_calc_expected_reward_count()
  self._is_requesting = true
  self:_refresh_exchange_state()
  local material_ids, material_counts = self:_build_material_lists()
  local ok, accepted = xpcall(function()
    return hair_dyeing_module:request_flower_exchange(self._exchange_id, material_ids, material_counts)
  end, debug.traceback)
  if not ok or not accepted then
    Logger.LogError("[HairDyeingFlowerExchange] request failed to send: " .. tostring(accepted))
    self._is_requesting = false
    self._pending_expected_reward_count = 0
    UIUtil.show_tips_by_text_id("HairDyeing_FlowerExchange_Failed")
    self:_refresh_exchange_state()
  end
end

function M:_on_exchange_info_changed(exchange_id)
  if exchange_id ~= 0 and exchange_id ~= self._exchange_id then
    return
  end
  self:_refresh_exchange_config()
  if 0 >= self._remaining_exchange_count then
    self:_clear_selection()
  else
    self:_clamp_selection_to_remaining()
    self:_refresh_selection_ui()
  end
  self:_refresh_remaining_count()
  self:_refresh_exchange_state()
  self:_refresh_countdown_text()
end

function M:_on_exchange_result(rsp)
  if not self._is_requesting then
    return
  end
  self._is_requesting = false
  if is_null(rsp) then
    self._pending_expected_reward_count = 0
    UIUtil.show_tips_by_text_id("HairDyeing_FlowerExchange_Failed")
    self:_refresh_exchange_state()
    return
  end
  if rsp.Retcode ~= 0 then
    self._pending_expected_reward_count = 0
    self:_refresh_exchange_state()
    return
  end
  self:_refresh_exchange_config()
  self:_refresh_remaining_count()
  if 0 < self._remaining_exchange_count then
    self:_clamp_selection_to_remaining()
    self:_refresh_selection_ui()
  else
    self:_clear_selection()
  end
  local reward_item = rsp.RewardItem
  local reward_items
  if not_null(reward_item) and 0 < reward_item.ItemId and 0 < reward_item.Count then
    reward_items = {
      {
        id = reward_item.ItemId,
        num = reward_item.Count
      }
    }
  else
    reward_items = {
      {
        id = self._reward_item_id,
        num = self._pending_expected_reward_count
      }
    }
  end
  self._pending_expected_reward_count = 0
  common_ui_module:show_reward_dialog_with_text_id("HairDyeing_FlowerExchange_RewardTitle", nil, nil, reward_items)
  if self._on_exchange_success then
    self._on_exchange_success(rsp)
  end
end

return M
