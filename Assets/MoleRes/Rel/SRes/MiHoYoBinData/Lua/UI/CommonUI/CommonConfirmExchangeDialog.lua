local M = G.Class("CommonConfirmExchangeDialog", G.UIWindow)
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local item_v2_cls = item_module.item_v2_panel_cls_name

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CommonUI/CommonConfirmExchangeDialog"
  self.config.type = EUIType.Dialog
  self._coin_items = {}
  self._target_coin_id = 0
  self._const_coin_id = 0
  self._cost_step = 1
  self._target_per_step = 1
  self._max_num = 0
  self._cur_num = 0
  self._target_item_panel = nil
  self._const_item_panel = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  if not is_null(self._obj_target_item) then
    self._target_item_panel = self:add_panel(item_v2_cls, self._obj_target_item.transform)
  end
  if not is_null(self._obj_const_item) then
    self._const_item_panel = self:add_panel(item_v2_cls, self._obj_const_item.transform)
  end
end

function M:on_open()
  base.on_open(self)
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_view()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  base.on_close(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_cancel)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_exchange, pack(self, M._on_btn_exchange_click))
  self:bind_callback(self._btn_add, pack(self, M._on_btn_add_click))
  self:bind_callback(self._btn_reduce, pack(self, M._on_btn_reduce_click))
  self:bind_callback(self._slider_num, pack(self, M._on_slider_num_value_changed))
  self:bind_callback(self._btn_cancel, pack(self, M._on_btn_cancel_click))
  self:bind_callback(self._btn_bg, pack(self, M._on_btn_bg_click))
  self:bind_callback(self._btn_max, pack(self, M._on_btn_max_click))
end

function M:_on_btn_exchange_click()
  if not self._target_coin_id or not self._const_coin_id then
    return
  end
  local owned_cost_coin_num = back_bag_module:get_coin_or_item_num(self._const_coin_id) or 0
  if self._cur_num == 0 or owned_cost_coin_num < self._cur_num then
    local not_enough_text_id = self._extra_data and self._extra_data.not_enough_text_id
    if not_enough_text_id then
      UIUtil.show_tips_by_text_id(not_enough_text_id, table.unpack(self._extra_data.not_enough_text_args or {}))
      return
    end
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("Gacha_Common_NoCoin_TopUp"), UIUtil.get_text_by_id("Gacha_T0_Confirm_Yes"), UIUtil.get_text_by_id("Gacha_T0_CoinExchange_No"), UIUtil.get_text_by_id("Gacha_T0_Confirm_Title"))
    popup:set_callbacks(function()
      curio_emporium_module:open_curio_emporium_page(curio_emporium_module.entrance_tag_type.top_up_mall)
      lua_event_module:send_event(lua_event_module.event_type.on_coin_exchange_not_enough_confirm)
    end)
    popup:show()
  else
    local target_coin_num = self:_calc_target_num(self._cur_num)
    if self._extra_data and type(self._extra_data.exchange_callback) == "function" then
      local is_ok, result = pcall(self._extra_data.exchange_callback, self._cur_num, target_coin_num)
      if not is_ok then
        Logger.LogError("[CommonConfirmExchangeDialog] exchange_callback failed: " .. tostring(result))
        return
      end
      if result == false then
        return
      end
    else
      gacha_module:request_coin_exchange({
        self._target_coin_id,
        target_coin_num,
        self._const_coin_id
      })
    end
  end
  self:_on_btn_cancel_click()
end

function M:_on_btn_add_click()
  self._slider_num.value = self._cur_num + self._cost_step
end

function M:_on_btn_reduce_click()
  self._slider_num.value = self._cur_num - self._cost_step
end

function M:_on_btn_max_click()
  self._slider_num.value = self._max_num
end

function M:_set_add_and_reduce_btn_state()
  if not self._cur_num or not self._max_num then
    return
  end
  local step = self._cost_step
  self._btn_add.interactable = self._cur_num + step <= self._max_num
  self._btn_reduce.interactable = step <= self._cur_num - step
  self._btn_max.interactable = self._cur_num < self._max_num
end

function M:_on_btn_cancel_click()
  self:close_self()
end

function M:_on_btn_bg_click()
  self:close_self()
end

function M:_refresh_coin()
  local coins = {
    self._const_coin_id,
    self._target_coin_id
  }
  local cur_coin_num = math.max(#self._coin_items, #coins)
  for i = 1, cur_coin_num do
    if coins[i] then
      if self._coin_items[i] == nil then
        self._coin_items[i] = self:_create_coin_item(coins[i])
      end
      self._coin_items[i]:set_coin_id(coins[i])
      self._coin_items[i]:set_active(true)
    elseif self._coin_items[i] then
      self._coin_items[i]:set_active(false)
    end
  end
end

function M:_create_coin_item(coin_type)
  local obj = UIUtil.load_prefab_set_parent(self._obj_coin_item, self._right_layout_group.transform, coin_item_view_cls)
  local coin_item = self:add_panel(coin_item_view_cls, obj, {
    coin_id = coin_type,
    auto_update = true,
    show_detail = true
  })
  return coin_item
end

function M:_refresh_view()
  if not self._extra_data then
    return
  end
  self._target_coin_id = self._extra_data.coin_id or 0
  self._const_coin_id = self._extra_data.const_coin_id or 0
  local cost_step = self._extra_data.cost_step or 0
  local target_per_step = self._extra_data.target_per_step or 0
  if cost_step <= 0 or target_per_step <= 0 then
    cost_step, target_per_step = UIUtil.get_coin_exchange_ratio(self._target_coin_id, self._const_coin_id)
  end
  if cost_step <= 0 or target_per_step <= 0 then
    return
  end
  self._cost_step = cost_step
  self._target_per_step = target_per_step
  if not is_null(self._target_item_panel) then
    self._target_item_panel:set_item_data(self._target_coin_id, self._target_per_step)
    self._target_item_panel:bind_item_info_btn(self._target_coin_id)
  end
  if not is_null(self._const_item_panel) then
    self._const_item_panel:set_item_data(self._const_coin_id, self._cost_step)
    self._const_item_panel:bind_item_info_btn(self._const_coin_id)
  end
  if not_null(self._txt_target_name) then
    UIUtil.set_text(self._txt_target_name, item_module:get_item_name_by_id(self._target_coin_id))
  end
  if not_null(self._txt_const_name) then
    UIUtil.set_text(self._txt_const_name, item_module:get_item_name_by_id(self._const_coin_id))
  end
  local prefix_text = self._extra_data.content_prefix
  if not string.is_valid(prefix_text) then
    local prefix_key = self._extra_data.content_prefix_key or "Gacha_T0_CoinExchange_Content"
    prefix_text = UIUtil.get_text_by_id(prefix_key)
  end
  self._show_num_prefix = prefix_text .. ": "
  self:_refresh_coin()
  local owned_cost_coin_num = math.max(back_bag_module:get_coin_or_item_num(self._const_coin_id) or 0, 0)
  self:_refresh_slider_ui(owned_cost_coin_num)
end

function M:_refresh_slider_ui(owned_num)
  local step = self._cost_step
  local max_num = math.floor((owned_num or 0) / step) * step
  local limit_num = self._extra_data and self._extra_data.max_num or 0
  if 0 < limit_num then
    max_num = math.min(max_num, math.floor(limit_num / step) * step)
  end
  local min_num = step
  if step >= max_num then
    self._slider_num.minValue = 0
  else
    self._slider_num.minValue = step
  end
  self._cur_num = min_num
  self._max_num = math.max(max_num, min_num)
  self._slider_num.wholeNumbers = true
  self._slider_num.maxValue = self._max_num
  self._slider_num.value = min_num
  self._slider_num.interactable = step < max_num
  self:_refresh_num_text()
  self:_set_add_and_reduce_btn_state()
end

function M:_calc_target_num(cost_num)
  local step = self._cost_step
  if step <= 0 then
    return 0
  end
  return math.floor(cost_num / step) * self._target_per_step
end

function M:_refresh_num_text()
  if is_null(self._txt_num) then
    return
  end
  UIUtil.set_text(self._txt_num, self._show_num_prefix .. tostring(self:_calc_target_num(self._cur_num)))
end

function M:_on_slider_num_value_changed(value)
  local step = self._cost_step
  local snapped = math.floor(value / step + 0.5) * step
  local min_num = step <= self._max_num and step or 0
  snapped = math.max(math.min(snapped, self._max_num), min_num)
  if snapped ~= value then
    self._slider_num.value = snapped
    return
  end
  if self._cur_num == snapped then
    return
  end
  self._cur_num = snapped
  self:_refresh_num_text()
  self:_set_add_and_reduce_btn_state()
end

return M
