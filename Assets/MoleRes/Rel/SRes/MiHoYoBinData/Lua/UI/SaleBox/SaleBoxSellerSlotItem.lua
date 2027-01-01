local M = G.Class("SaleBoxSellerSlotItem", "UI/SaleBox/SaleBoxSlotItemBase")
local base = G.SaleBoxSlotItemBase

function M:init()
  base.init(self)
  self._data = nil
  self._vx_item_cls = nil
  self._need_play_add_anim = false
  self._co_scope = G.New("Common/CoroutineScope")
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_get_money, pack(self, M._on_btn_get_money))
  self:bind_callback(self._btn_edit, pack(self, M._on_btn_edit))
  self:bind_callback(self._btn_add, pack(self, M._on_btn_add))
  self:bind_callback(self._btn_item, pack(self, M._on_btn_item))
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  self._co_scope:clear()
  self._need_play_add_anim = false
end

function M:register_events()
  base.register_events(self)
end

function M:_on_btn_get_money()
  CsInteractionUtil.StallCollectMoney(self:_get_guid(), self:_get_slot_index(), function(isSuccess)
    lua_event_module:send_event(lua_event_module.event_type.on_sale_box_info_changed)
    self:_play_collect_money_vx()
    EventCenter.Broadcast(EventID.StallSellerCollect)
  end)
end

function M:_on_btn_edit()
  local pos = CsUIUtil.CalculateCanvasLocalPosition(self._btn_edit.transform, UIManagerInstance.canvas_rect, 0.5, 0)
  local has_sold = self._data.HasDeal
  local remove_action = M._on_btn_remove
  if has_sold then
    remove_action = M._on_btn_remove_sold
  end
  local normal_menus = {
    {
      desc = UIUtil.get_text_by_id("Salebox_Upgrade_ChangePrice"),
      valid = true,
      close = true,
      call_back_action = pack(self, M._on_btn_edit_price)
    },
    {
      desc = UIUtil.get_text_by_id("Salebox_Upgrade_Unload"),
      valid = true,
      close = true,
      call_back_action = pack(self, remove_action)
    }
  }
  local menus_data = {
    show_position = pos,
    state = 5,
    menus = normal_menus
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_on_btn_edit_price()
  local sel_item = {}
  sel_item.num = self._data.ItemCount
  sel_item.slot_data = self._data
  sel_item.item_cfg_id = self._data.ItemConfigId
  sel_item.price = self._data.AnchorPrice / self._data.ItemCount
  sel_item.current_price = self._data.UnitPrice
  
  local function confirm_callback(final_price)
    local item = sel_item
    local num = item.num
    CsInteractionUtil.StallEdit(self:_get_guid(), self:_get_slot_index(), self._data.ItemConfigId, 0, num, final_price * num, function(is_success)
      lua_event_module:send_event(lua_event_module.event_type.on_sale_box_info_changed)
    end)
  end
  
  sale_box_module:show_item_price_confirm_dialog(confirm_callback, sel_item)
end

function M:_on_btn_remove()
  CsInteractionUtil.StallEdit(self:_get_guid(), self:_get_slot_index(), 0, 0, 0, 0, function(is_success)
    if is_success then
      lua_event_module:send_event(lua_event_module.event_type.on_sale_box_info_changed)
    else
      UIUtil.show_tips_by_text_id("Salebox_Upgrade_UnloadFail")
    end
  end)
end

function M:_on_btn_remove_sold()
  local yes_callback = pack(self, M._on_btn_remove)
  common_ui_module:show_item_common_confirm_dialog(UIUtil.get_text_by_id("Salebox_Upgrade_SureUnload1"), UIUtil.get_text_by_id("Salebox_Upgrade_SureUnload2"), {
    {
      config_id = self._data.ItemConfigId,
      num = self._data.ItemCount
    }
  }, UIUtil.get_text_by_id("Common_No"), nil, UIUtil.get_text_by_id("Common_Yes"), yes_callback, true, nil)
end

function M:_on_btn_add()
  local data = {
    [1] = back_bag_module.bag_show_type.sale_box_seller,
    [2] = back_bag_module.bag_main_type.normal,
    [3] = self:_get_slot_index(),
    [4] = self:_get_guid(),
    [5] = pack(self, M._on_add_success)
  }
  back_bag_module:open_packet_page(data)
end

function M:_on_btn_item()
  item_module:open_item_info_dialog(self._data.ItemConfigId, self._data.ItemCount, {
    ConFigID = self._data.ItemConfigId,
    Count = self._data.ItemCount,
    ColorVariantId = self._data.ColorVariantId or 0
  })
end

function M:_on_add_success()
  self._need_play_add_anim = true
  EventCenter.Broadcast(EventID.StallSellerPut)
  self._co_scope:cancel(self._add_anim_co)
  self._add_anim_co = self._co_scope:invoke(0.5, function()
    self._need_play_add_anim = false
    lua_event_module:send_event(lua_event_module.event_type.on_sale_box_info_changed)
    self:play_anim("AnimSaleboxOnSale")
  end)
end

function M:_play_collect_money_vx()
  self:play_anim("AnimSaleboxRecive")
end

function M:refresh(data)
  if self._need_play_add_anim then
    return
  end
  base.refresh(self, data)
  self._data = data
  self:_set_text_name(data)
  self:_set_text_num(data)
  self:_set_sale_num(data)
end

function M:set_ui_state(data)
  if is_null(data) or data.State == nil then
    self._state_group_ui:SetState(1)
  elseif data.State == 0 then
    self._state_group_ui:SetState(1)
  elseif data.State == 1 then
    if 0 < data.PendingTotalPrice then
      self._state_group_ui:SetState(5)
    else
      self._state_group_ui:SetState(2)
    end
  elseif data.State == 2 then
    self._state_group_ui:SetState(3)
  elseif data.State == 3 then
    self._state_group_ui:SetState(0)
  else
    Logger.LogWarning("购买页面不支持的商品状态")
  end
end

function M:_set_text_name(data)
  if is_null(data) or data.State == 0 or data.State == 3 then
    return
  end
  item_module:set_item_name(self._txt_name, data.ItemConfigId)
end

function M:_set_text_num(data)
  if is_null(data) or data.State == 0 or data.State == 3 then
    return
  end
  UIUtil.set_text_by_id(self._txt_num, "Salebox_Upgrade_HowManyLeft", data.ItemCount)
end

function M:set_text_price(data)
  if is_null(data) or data.State == 0 or data.State == 3 then
    return
  end
  UIUtil.set_text(self._txt_price, TextMapFormatUtil.FormatInteger(data.UnitPrice))
end

function M:_set_sale_num(data)
  if is_null(data) or data.PendingTotalPrice == 0 then
    return
  end
  local unit_price = data.UnitPrice
  local sale_count = math.floor(data.PendingTotalPrice / unit_price + 0.5)
  UIUtil.set_text_by_id(self._txt_sale_tips, "Salebox_Upgrade_SaleHint", sale_count)
  UIUtil.set_text(self._txt_sale_money, TextMapFormatUtil.FormatInteger(data.PendingTotalPrice))
end

function M:_get_guid()
  return self:get_extra_data().guid
end

function M:_get_slot_index()
  return self:get_extra_data().slot_id
end

function M:_try_set_vx_item(data)
  if is_null(data) or data.ItemConfigId == 0 or is_null(self._trans_vx_group) then
    return
  end
  if self._vx_item_cls == nil then
    self._vx_item_cls = sale_box_module:init_vx_group_item_cls(self._trans_vx_group)
  end
  sale_box_module:set_vx_item_cls(self._vx_item_cls, data.ItemConfigId, data.UnitPrice, self:get_load_proxy())
end

function M:set_lock()
  self._state_group_ui:SetState(4)
end

return M
