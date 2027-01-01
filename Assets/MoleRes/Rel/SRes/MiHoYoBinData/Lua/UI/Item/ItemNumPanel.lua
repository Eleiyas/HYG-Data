local M = G.Class("ItemNumPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Item/ItemNumPanel"
  self._cur_discount = 1
  self._price = 0
  self._cur_num = 0
  self._max_num = 0
  self._min_num = nil
  self._server_data = nil
  self._num_change_callback = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_subtract, pack(self, M._on_btn_subtract_click))
  self:bind_callback(self._btn_add, pack(self, M._on_btn_add_click))
  self:bind_callback(self._slider, pack(self, M._on_slider_value_changed))
end

function M:_on_btn_subtract_click()
  self._slider.value = self._cur_num - 1
end

function M:_on_btn_add_click()
  self._slider.value = self._cur_num + 1
end

function M:_on_slider_value_changed(value)
  self._cur_num = value
  if self._price > 0 then
    self:_refresh_coin()
  end
  if self._num_change_callback then
    self._num_change_callback(self._cur_num)
  end
  UIUtil.set_text(self._txt_cur_num, item_module:get_item_num_str(math.modf(self._cur_num)))
  self:_refresh_point_angle_z()
  self:_refresh_slider_handle_pos()
  self:_set_add_and_reduce_btn_state()
end

function M:show(show_data)
  if is_null(show_data) then
    self:hide()
    return
  end
  self._cur_num = show_data.cur_num
  self._max_num = show_data.max_num
  self._min_num = show_data.min_num
  self._server_data = show_data.server_data
  self._cur_discount = show_data.cur_discount or 1
  self._num_change_callback = show_data.num_change_callback
  if type(show_data.price) == "number" then
    self._price = show_data.price
  elseif not is_null(self._server_data) and self._server_data.GUID ~= nil then
    self._price = CsPacketModuleUtil.GetItemPrice(self._server_data.GUID)
  else
    self._price = 0
  end
  self:set_active(true)
  self:_refresh_slider()
end

function M:hide()
  self:set_active(false)
end

function M:_refresh_slider()
  local cur_num = self._cur_num
  local min_num
  if self._min_num ~= nil then
    min_num = self._min_num
  elseif self._max_num == 1 then
    min_num = 0
  else
    min_num = 1
  end
  self._slider.minValue = min_num
  self._slider.maxValue = self._max_num
  self._slider.interactable = min_num < self._max_num
  self._slider.value = cur_num
  self:_on_slider_value_changed(self._cur_num)
  if 0 >= self._price then
    self:_refresh_coin()
  end
end

function M:_refresh_coin()
  UIUtil.set_active(self._obj_price_parent, self._price > 0)
  if self._price <= 0 then
    return
  end
  local exp_coin = math.modf(math.ceil(self._price * self._cur_discount) * self._cur_num)
  UIUtil.set_text(self._txt_price_num, exp_coin)
end

function M:_refresh_point_angle_z()
  local max_angle = 50
  local min_num = self._slider.minValue or 0
  local range = self._max_num - min_num
  local coefficient = 1
  if 0 < range then
    coefficient = (self._cur_num - min_num) / range
  end
  if coefficient < 0 then
    coefficient = 0
  elseif 1 < coefficient then
    coefficient = 1
  end
  local cur_angle = max_angle * coefficient
  self._rect_point_parent:SetLocalEulerAnglesZ(cur_angle)
end

function M:_refresh_slider_handle_pos()
  self._rect_slider_handle:SetPosition(self._rect_point:GetPosition())
end

function M:_set_add_and_reduce_btn_state()
  local min_num = self._min_num ~= nil and self._min_num or self._max_num > 1 and 1 or 0
  self._btn_add.interactable = self._cur_num < self._max_num and min_num < self._max_num
  self._btn_subtract.interactable = min_num < self._cur_num
end

return M
