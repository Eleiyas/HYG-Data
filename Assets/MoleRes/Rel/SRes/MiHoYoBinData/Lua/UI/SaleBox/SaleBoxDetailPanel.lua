local M = G.Class("SaleBoxDetailPanel", G.UIPanel)
local base = G.UIPanel
local default_item_class_name = "UI/SaleBox/SaleBoxSellerSlotItem"
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls

function M:init()
  base.init(self)
  self._stall_slots_data = nil
  self._item_cls = {}
  self._sale_box_constant_cfg = nil
  self._item_class_name = ""
  self._sale_box_cfg = nil
end

function M:on_create()
  base.on_create(self)
  self._sale_box_constant_cfg = ExcelDataUtil.get_value(typeof(BSaleBoxConstantCfg), 1)
  self._coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item, {
    coin_id = back_bag_module.coin_type.gold,
    auto_update = true
  })
end

function M:on_enable()
  base.on_enable(self)
  self._item_class_name = self:get_extra_data().item_class_name or default_item_class_name
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
end

function M:_on_btn_close_click()
end

function M:buy_slot_good(slot_id, buy_count)
  local money = back_bag_module:get_coin(back_bag_module.coin_type.gold)
  local unit_price = self._stall_slots_data[slot_id].UnitPrice
  if money < buy_count * unit_price then
    UIUtil.show_tips_by_text_id("SaleBox_Buyer_notenough")
    return
  end
  local guid = self:get_extra_data().guid
  local item_id = self._stall_slots_data[slot_id].ItemConfigId
  local item_cls = self._item_cls[slot_id]
  CsInteractionUtil.StallBuy(guid, slot_id - 1, buy_count, function(success)
    if success then
      self.holder:has_bought()
      if item_cls ~= nil and item_cls.on_buy_success ~= nil then
        item_cls:on_buy_success(item_id)
      end
    end
  end)
end

function M:refresh()
  self:_update_data()
  self:_refresh_view()
end

function M:close_page()
  UIManagerInstance:close(self.holder.guid)
end

function M:_update_data()
  local guid = self:_get_guid()
  local info = EntityUtil.get_stall_info_by_guid(guid)
  if not_null(info) then
    self._stall_slots_data = list_to_table(info.SlotInfoList)
  end
  local sale_box_cfg_id = EntityUtil.get_cfg_id_by_guid(guid)
  if sale_box_cfg_id ~= 0 then
    self._sale_box_cfg = ExcelDataUtil.get_value(typeof(BSaleBoxCfg), sale_box_cfg_id)
  end
end

function M:_refresh_view()
  self:_refresh_title()
  self:_refresh_good_items()
  self:_refresh_count()
  self:_refresh_money()
end

function M:_refresh_title()
  local guid = self:_get_guid()
  local sale_box_cfg_id = EntityUtil.get_cfg_id_by_guid(guid)
  if sale_box_cfg_id ~= 0 then
    local sale_box_cfg = ExcelDataUtil.get_value(typeof(BSaleBoxCfg), sale_box_cfg_id)
    if not_null(sale_box_cfg) then
      UIUtil.set_text(self._txt_title, sale_box_cfg.name)
    end
  end
end

function M:_refresh_good_items()
  local current_scale_size = self._sale_box_cfg.salesize
  local max_scale_size = sale_box_module:get_sale_box_max_scale_size()
  local buy_limit_reached = self:_is_buy_limit_reached()
  for i = 1, max_scale_size do
    self:_refresh_good_item_at(i, i > current_scale_size, buy_limit_reached)
  end
end

function M:_refresh_good_item_at(index, is_lock, buy_limit_reached)
  local cls = self._item_cls[index]
  if not cls then
    local obj = index == 1 and self._trans_item or UIUtil.load_prefab_set_parent(self._trans_item, self._trans_list)
    cls = self:add_panel(self._item_class_name, obj, {slot_id = index})
    self._item_cls[index] = cls
  else
    cls:set_extra_data({slot_id = index})
  end
  if is_lock then
    cls:set_lock()
  else
    cls:refresh(self._stall_slots_data[index])
  end
  if cls.set_buy_limit_reached ~= nil then
    cls:set_buy_limit_reached(buy_limit_reached)
  end
end

function M:_is_buy_limit_reached()
  local count = CsCounterModuleUtil.GetCounterValue(CounterID.StallBoughtToday)
  return count >= self._sale_box_constant_cfg.playerpurchasenum
end

function M:_refresh_count()
  local count = CsCounterModuleUtil.GetCounterValue(CounterID.StallBoughtToday)
  local remain_count = self._sale_box_constant_cfg.playerpurchasenum - count
  local text = UIUtil.get_text_by_id("SaleBox_Buyer_howmanyleft", remain_count, self._sale_box_constant_cfg.playerpurchasenum)
  if not_null(self._txt_count) then
    UIUtil.set_text(self._txt_count, text)
  end
end

function M:_refresh_money()
  self._coin_view:refresh()
end

function M:_get_guid()
  return self:get_extra_data().guid
end

return M
