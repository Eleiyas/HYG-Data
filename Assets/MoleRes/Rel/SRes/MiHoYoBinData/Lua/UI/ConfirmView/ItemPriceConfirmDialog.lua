local M = G.Class("ItemPriceConfirmDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/ConfirmView/ItemPriceConfirmDialog"
  self.config.type = EUIType.Dialog
  self._is_close = false
  self._is_init = true
  self._item = nil
  self._title_str = nil
  self._item_data = nil
  self._left_txt = nil
  self._left_callback = nil
  self._right_txt = nil
  self._right_callback = nil
  self._is_show_close_btn = false
  self._close_callback = nil
  self._final_price = 0
  self._base_price = 0
  self._current_price = 0
  self._sale_cfg = nil
  self._min_price = nil
  self._max_price = nil
  self._coin_type = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self:refresh_data(self:get_extra_data())
  self:refresh_ui()
end

function M:on_disable()
  base.on_disable(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_right, pack(self, M._on_btn_right_click))
  self:bind_callback(self._btn_left, pack(self, M._on_btn_left_click))
  self:bind_callback(self._slider_price, pack(self, M._on_slider_value_changed))
  self:bind_callback(self._btn_minus, pack(self, M._on_minus_btn_click))
  self:bind_callback(self._btn_add, pack(self, M._on_add_btn_click))
  self:bind_callback(self._input_field_price, pack(self, M._on_price_changed))
  self.bind_value_change_action(self._input_field_price, pack(self, M._on_price_changed))
end

function M:_on_price_changed(value)
  local new_val = tonumber(value)
  if new_val == nil then
    self:refresh_final_price()
    return
  end
  if new_val < self._min_price then
    new_val = self._min_price
    self._input_field_price.text = tostring(self._min_price)
    return
  end
  if new_val > self._max_price then
    new_val = self._max_price
    self._input_field_price.text = tostring(self._max_price)
    return
  end
  self._slider_price.value = new_val
  self._final_price = new_val
  self:refresh_final_price()
end

function M:_get_slider_value_by_price(price)
  local range = self._max_price - self._min_price
  local value = (price - self._min_price) / range
  return value
end

function M:_on_minus_btn_click()
  local offset = math.ceil(self._max_price / 10)
  local new_price = self._final_price - offset
  if new_price < self._min_price then
    new_price = self._min_price
  end
  self._slider_price.value = new_price
  self._final_price = new_price
end

function M:_on_add_btn_click()
  local offset = math.ceil(self._max_price / 10)
  local new_price = self._final_price + offset
  if new_price > self._max_price then
    new_price = self._max_price
  end
  self._slider_price.value = new_price
  self._final_price = new_price
end

function M:_on_slider_value_changed(value)
  self._final_price = value
  self:refresh_final_price()
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
  if self._close_callback then
    self._close_callback()
  end
end

function M:_on_btn_right_click()
  if self._right_callback then
    self._right_callback(self._final_price)
  end
  self:_on_btn_close_click()
end

function M:_on_btn_left_click()
  if self._left_callback then
    self._left_callback()
  end
  self:_on_btn_close_click()
end

function M:refresh_data(data)
  self._title_str = data.title_txt
  self._lst_cur_show_data = {
    data.item
  }
  self._left_txt = data.left_txt
  self._left_callback = data.left_callback
  self._right_txt = data.right_txt
  self._right_callback = data.right_callback
  self._is_show_close_btn = data.is_show_close_btn
  self._close_callback = data.close_callback
  self._base_price = data.all_price
  self._current_price = data.current_price
  self._sale_cfg = data.item_sale_cfg
  self._coin_type = data.coin_type or 0
  local price_parameter = data.item_sale_cfg.priceparameter
  self._max_price = math.floor((1 + price_parameter) * data.all_price)
  self._min_price = math.ceil((1 - price_parameter) * data.all_price)
  self._slider_price.maxValue = self._max_price
  if self._max_price == self._min_price then
    self._slider_price.minValue = self._min_price - 1
    self._slider_price.value = self._max_price
    self._slider_price.interactable = false
  else
    self._slider_price.minValue = self._min_price
    self._slider_price.value = self._current_price or self._min_price
    self._slider_price.interactable = true
  end
  self._final_price = self._slider_price.value
  self:refresh_final_price()
end

function M:refresh_ui()
  UIUtil.set_text(self._txt_title, self._title_str)
  UIUtil.set_active(self._btn_left, string.is_valid(self._left_txt))
  UIUtil.set_active(self._btn_right, string.is_valid(self._right_txt))
  UIUtil.set_active(self._btn_close, self._is_show_close_btn)
  if string.is_valid(self._left_txt) then
    UIUtil.set_text(self._txt_btn_left_title, self._left_txt)
  end
  if string.is_valid(self._right_txt) then
    UIUtil.set_text(self._txt_btn_right_title, self._right_txt)
  end
  self:refresh_grid_scroller(#self._lst_cur_show_data)
  self:_refresh_coin_icon()
end

function M:_refresh_coin_icon()
  if is_null(self._img_coin) then
    return
  end
  if self._coin_type and self._coin_type > 0 then
    UIUtil.set_active(self._img_coin, true)
    item_module:set_item_icon(self._img_coin, self._coin_type, nil, nil, self:get_load_proxy())
  else
    UIUtil.set_active(self._img_coin, false)
  end
end

function M:refresh_grid_scroller(item_count)
  if self._is_init then
    self._tbl_items = {}
    self._grid_scroller:Init(pack(self, M.refresh_item), item_count)
    self._is_init = false
  else
    self._grid_scroller:MoveTo(0)
    self._grid_scroller:ReLoad(pack(self, M.refresh_item), item_count)
  end
end

function M:refresh_item(trans, index)
  index = index + 1
  local item_id = trans:GetInstanceID()
  local cls = self._tbl_items[item_id]
  if cls == nil then
    cls = item_module:init_item_cls(UIUtil.find_trans(trans, "content"), item_module.quality_ui_type.def)
    cls.ui_state_group_tag = UIUtil.find_cmpt(cls.trans, "ui_state_group_tag", typeof(UIStateChangeGroup))
    self._tbl_items[item_id] = cls
  end
  local item_data = self:get_item_data_at(index)
  item_module:set_item_cls_no_server_data(cls, item_data.config_id, item_data.num, self:get_load_proxy())
  if not_null(cls.ui_state_group_lustrous) then
    local first_item = not_null(item_data.server_data) and item_data.server_data.firstItem or nil
    cls.ui_state_group_lustrous:SetState(item_module:is_lustrous(first_item) and 1 or 0)
  end
  if not is_null(cls.ui_state_group_tag) then
    if item_data.is_protected then
      cls.ui_state_group_tag:SetState(1)
    else
      cls.ui_state_group_tag:SetState(0)
    end
  end
end

function M:refresh_final_price()
  self._input_field_price:SetTextWithoutNotify(string.format("%d", self._final_price))
end

function M:get_item_data_at(index)
  local item_data = self._lst_cur_show_data[index]
  item_data.config_id = item_data.item_cfg_id
  return item_data
end

return M
