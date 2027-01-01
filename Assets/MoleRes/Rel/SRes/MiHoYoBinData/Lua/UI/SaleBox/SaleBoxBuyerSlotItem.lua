local M = G.Class("SaleBoxBuyerSlotItem", "UI/SaleBox/SaleBoxSlotItemBase")
local base = G.SaleBoxSlotItemBase

function M:init()
  base.init(self)
  self._data = nil
  self._vx_item_cls = nil
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_buy, pack(self, M._on_btn_buy))
  self:bind_callback(self._btn_item, pack(self, M._on_btn_item))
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

function M:_on_btn_buy()
  local item = {
    item_cfg_id = self._data.ItemConfigId,
    num = self._data.ItemCount,
    ColorVariantId = self._data.ColorVariantId or 0
  }
  local price = self._data.UnitPrice
  back_bag_module:show_buy_item_confirm_dialog(UIUtil.get_text_by_id("SaleBox_Buyer_purchaseconfirm1"), back_bag_module.coin_type.gold, price, self._data.ItemCount, item, sale_box_module:get_sale_rule_cfg(self._data.ItemConfigId), UIUtil.get_text_by_id("SaleBox_Seller_cancel"), nil, UIUtil.get_text_by_id("SaleBox_Seller_confirm"), function(buy_count)
    local slot_id = self:get_extra_data().slot_id
    self.holder:buy_slot_good(slot_id, buy_count)
  end, true, nil)
end

function M:_on_btn_item()
  item_module:open_item_info_dialog(self._data.ItemConfigId, self._data.ItemCount, {
    ConFigID = self._data.ItemConfigId,
    Count = self._data.ItemCount,
    ColorVariantId = self._data.ColorVariantId or 0
  })
end

function M:_play_buy_vx()
end

function M:on_buy_success(item_id)
  self:play_anim("AnimSalelboxBuy")
  CsCoroutineManagerUtil.Invoke(0.5, function()
    CsUIUtil.BroadcastEventUint32(EventID.StallBuyerBought, item_id)
    self.holder:close_page()
  end)
end

function M:refresh(data)
  base.refresh(self, data)
  if is_null(data) then
    return
  end
  self._data = data
  self:_set_text_name(data)
  self:_set_text_num(data)
end

function M:set_ui_state(data)
  if data.State == 0 or data.State == 3 then
    self._state_group_ui:SetState(2)
  elseif data.State == 1 then
    self._state_group_ui:SetState(0)
  elseif data.State == 2 then
    self._state_group_ui:SetState(1)
  else
    Logger.LogWarning("购买页面不支持的商品状态")
  end
end

function M:_set_text_name(data)
  if is_null(data) or data.ItemConfigId == 0 then
    return
  end
  item_module:set_item_name(self._txt_name, data.ItemConfigId)
end

function M:_set_text_num(data)
  UIUtil.set_text_by_id(self._txt_num, "Salebox_Upgrade_HowManyLeft", data.ItemCount)
end

function M:_try_set_vx_item(data)
  if is_null(self._trans_vx_group) then
    return
  end
  if self._vx_item_cls == nil then
    self._vx_item_cls = sale_box_module:init_vx_group_item_cls(self._trans_vx_group)
  end
  sale_box_module:set_vx_item_cls(self._vx_item_cls, data.ItemConfigId, data.TotalPrice, self:get_load_proxy())
end

function M:set_lock()
  self._state_group_ui:SetState(3)
end

function M:set_buy_limit_reached(reached)
  if is_null(self._btn_buy) then
    return
  end
  self._btn_buy.interactable = not reached
end

return M
