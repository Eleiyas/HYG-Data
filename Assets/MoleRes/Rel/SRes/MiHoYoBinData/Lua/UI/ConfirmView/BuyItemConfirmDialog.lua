local M = G.Class("BuyItemConfirmDialog", G.UIWindow)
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
  self._unit_price = 0
  self._total_price = 0
  self._buy_count = 1
  self._max_count = 1
  self._coin_type = 0
end

function M:on_create()
  base.on_create(self)
  self._slider_count = self._slider_price
  self._input_field_price.interactable = false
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
  self:bind_callback(self._slider_count, pack(self, M._on_slider_value_changed))
  self:bind_callback(self._btn_minus, pack(self, M._on_minus_btn_click))
  self:bind_callback(self._btn_add, pack(self, M._on_add_btn_click))
end

function M:_on_minus_btn_click()
  local new_count = self._buy_count - 1
  if new_count < 1 then
    new_count = 1
  end
  self._slider_count.value = new_count
  self._buy_count = new_count
  self:_refresh_price_display()
end

function M:_on_add_btn_click()
  local new_count = self._buy_count + 1
  if new_count > self._max_count then
    new_count = self._max_count
  end
  self._slider_count.value = new_count
  self._buy_count = new_count
  self:_refresh_price_display()
end

function M:_on_slider_value_changed(value)
  self._buy_count = math.floor(value + 0.5)
  self:_refresh_price_display()
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
  if self._close_callback then
    self._close_callback()
    self._close_callback = nil
  end
end

function M:_on_btn_right_click()
  if self._right_callback then
    self._right_callback(self._buy_count)
    self._right_callback = nil
  end
  self:_on_btn_close_click()
end

function M:_on_btn_left_click()
  if self._left_callback then
    self._left_callback()
    self._left_callback = nil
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
  self._unit_price = data.unit_price
  self._max_count = data.max_count or 1
  self._coin_type = data.coin_type or 0
  self._slider_count.maxValue = self._max_count
  self._slider_count.minValue = self._max_count == 1 and 0 or 1
  if self._max_count <= 1 then
    self._slider_count.value = 1
    self._slider_count.interactable = false
  else
    self._slider_count.value = 1
    self._slider_count.interactable = true
  end
  self._buy_count = 1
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
  self:_refresh_price_display()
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
    cls.ui_state_group_lustrous:SetState(item_module:is_lustrous(item_data) and 1 or 0)
  end
  if not is_null(cls.ui_state_group_tag) then
    if item_data.is_protected then
      cls.ui_state_group_tag:SetState(1)
    else
      cls.ui_state_group_tag:SetState(0)
    end
  end
end

function M:_refresh_price_display()
  self._total_price = math.ceil(self._unit_price * self._buy_count)
  self._input_field_price:SetTextWithoutNotify(TextMapFormatUtil.FormatInteger(self._total_price))
end

function M:get_item_data_at(index)
  local item_data = self._lst_cur_show_data[index]
  item_data.config_id = item_data.item_cfg_id
  return item_data
end

return M
