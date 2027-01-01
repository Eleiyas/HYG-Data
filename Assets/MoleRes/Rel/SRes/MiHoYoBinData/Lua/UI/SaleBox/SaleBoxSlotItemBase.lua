local M = G.Class("SaleBoxSlotItemBase", G.UIBase)
local base = G.UIBase

function M:init()
  base.init(self)
  self._item_cls = nil
end

function M:on_create()
  base.on_create(self)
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

function M:refresh(data, not_show_unit)
  self:set_ui_state(data)
  if is_null(data) or data.ItemConfigId == 0 then
    return
  end
  if not self._item_cls then
    self._item_cls = item_module:init_item_cls(UIUtil.find_trans(self._trans_item, "content"))
  end
  item_module:set_item_cls(self._item_cls, data.ItemConfigId, data.ItemCount, self:get_load_proxy(), {
    ColorVariantId = data.ColorVariantId or 0
  })
  self:_set_text_money(data, not_show_unit)
end

function M:_set_text_money(data, not_show_unit)
  local unit_price = data.UnitPrice
  if not_show_unit then
    UIUtil.set_text(self._txt_money, TextMapFormatUtil.FormatInteger(unit_price))
  else
    UIUtil.set_text(self._txt_money, TextMapFormatUtil.FormatInteger(unit_price) .. UIUtil.get_text_by_id("Salebox_Upgrade_Unit"))
  end
end

function M:set_ui_state(data)
  if is_null(data) or data.ItemConfigId == 0 then
    self._state_group_ui:SetState(2)
  elseif data.State == 0 then
    self._state_group_ui:SetState(2)
  elseif data.State == 1 then
    self._state_group_ui:SetState(0)
  elseif data.State == 2 or data.State == 3 then
    self._state_group_ui:SetState(1)
  else
    Logger.LogWarning("不支持的商品状态")
  end
end

function M:set_lock()
end

return M
