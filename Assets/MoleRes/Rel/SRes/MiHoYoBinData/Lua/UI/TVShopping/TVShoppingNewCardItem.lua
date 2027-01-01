local M = G.Class("TVShoppingNewCardItem", G.UIBase)
local base = G.UIBase
local STAR_ANCHOR_ITEM_ID = 30200
local STAR_ANCHOR_MAX_COUNT = 10

function M:on_create()
  base.on_create(self)
  self._scroll_rect = self:get_extra_data().scroll_rect
  self._load_proxy = self:get_extra_data().load_proxy
  self._select_item_callback = self:get_extra_data().select_item_callback
  self._animator.speed = 2
  self:_init_item_cls()
  self:bind_callback(self._btn_click, pack(self, M._on_click))
  self:bind_callback(self._btn_buy, pack(self, M._on_btn_buy_click))
  self.binder:BindViewCallback(self.trans, EventTriggerType.PointerExit, pack(self, M._on_pointer_exit))
  self.binder:BindViewCallback(self.trans, EventTriggerType.BeginDrag, pack(self, M._on_begin_drag))
  self.binder:BindViewCallback(self.trans, EventTriggerType.Drag, pack(self, M._on_drag))
  self.binder:BindViewCallback(self.trans, EventTriggerType.EndDrag, pack(self, M._on_end_drag))
  local icon_item_cfg = item_module:get_cfg_by_id(VirtualItemType.VirtualItemNook)
  local icon_path = icon_item_cfg.icon
  UIUtil.set_image(self._img_price, icon_path, self._load_proxy)
end

function M:_init_item_cls()
  self._item_cls = {
    trans = self.trans,
    img_icon = self._img_icon,
    img_quality = self._img_quality,
    img_recipe_icon = self._img_recipe_icon,
    img_recipe_bg = self._img_recipe_bg,
    quality_ui_type = item_module.quality_ui_type.def
  }
end

function M:refresh(data)
  self._raw_data = data.raw_data
  local item_id = self._raw_data.ItemConfigId
  item_module:set_item_cls(self._item_cls, item_id, 0, self._load_proxy, nil, true)
  if item_module:item_is_recipe(item_id) then
    local recipe_cfg = recipe_module:get_recipe_cfg_by_id(item_id)
    if not is_null(recipe_cfg) then
      local group_cfg = recipe_module:get_group_cfg_by_recipe_cfg(recipe_cfg)
      if not is_null(group_cfg) then
        UIUtil.set_image(self._img_recipe_bg, group_cfg.cardpath, self._load_proxy)
      end
    end
  end
  local price = self._raw_data.Price
  local original_price = self._raw_data.OriginalPrice
  UIUtil.set_text(self._txt_price, tostring(price))
  if price < original_price then
    UIUtil.set_active(self._obj_discount, true)
    UIUtil.set_text_by_id(self._txt_discount_details, "txt_discount_details")
    UIUtil.set_text(self._txt_discount, math.floor(price / original_price))
  else
    UIUtil.set_active(self._obj_discount, false)
    UIUtil.set_text(self._txt_discount_details, "")
  end
  local cfg = item_module:get_cfg_by_id(item_id)
  if cfg ~= nil then
    UIUtil.set_text(self._txt_name, cfg.name)
  end
  if CsShopModuleUtil.shopData:IsTVShopGoodsSoldOut(self._raw_data) then
    self._btn_buy.interactable = false
    UIUtil.set_image_color(self._img_recipe_icon, ColorUtil.C.shop_item_sell_out_img)
    UIUtil.set_image_color(self._img_icon, ColorUtil.C.shop_item_sell_out_img)
    UIUtil.set_active(self._obj_soldout, true)
  else
    self._btn_buy.interactable = true
    UIUtil.set_image_color(self._img_recipe_icon, ColorUtil.C.white)
    UIUtil.set_image_color(self._img_icon, ColorUtil.C.white)
    UIUtil.set_active(self._obj_soldout, false)
  end
  self:set_select(false)
  if self:_is_item_locked() then
    self._btn_buy_transition:SetState(1)
  else
    self._btn_buy_transition:SetState(0)
  end
end

function M:_on_click()
  self._select_item_callback(self)
end

function M:_on_btn_buy_click()
  if tvshop_module:try_block_tv_shop_with_tip() then
    return
  end
  if self._raw_data and self._raw_data.ItemConfigId == STAR_ANCHOR_ITEM_ID and (CsPacketModuleUtil.GetItemNum(STAR_ANCHOR_ITEM_ID) or 0) >= STAR_ANCHOR_MAX_COUNT then
    UIUtil.show_tips_by_text_id("TVShopping_StarAnchor_LimitTip")
    return
  end
  if self:_is_item_locked() then
    UIUtil.show_tips_by_text_id("Shopping_Item_Locked_Tip")
    return
  end
  if not tvshop_module:check_enough_coin(nil, self._raw_data.Price) then
    UIUtil.show_tips_by_text_id("no_enough_lemi")
    return
  end
  local item_id = self._raw_data.ItemConfigId
  local cfg = item_module:get_cfg_by_id(item_id)
  if cfg ~= nil and cfg.idCfg ~= nil and (item_module:is_expansion_ticket(0, cfg.idCfg) or item_module:is_function_unlock(0, cfg.idCfg)) then
    item_module:set_auto_learn_secretly(true)
  end
  CsShopModuleUtil.TVShopBuyReq(self._raw_data.GoodsId, 1, function(rsp)
    if not rsp or rsp.Retcode == 0 then
    end
  end)
end

function M:_is_item_locked()
  if self._raw_data then
    local player_uid = player_module:get_player_uid()
    return CsShopModuleUtil.shopData:IsTVShopGoodsLocked(self._raw_data, player_uid)
  end
  return false
end

function M:set_select(select)
end

function M:_on_pointer_exit()
  self._btn_click:ResetState()
end

function M:_on_begin_drag(evt)
  self._scroll_rect:OnBeginDrag(evt)
end

function M:_on_drag(evt)
  self._scroll_rect:OnDrag(evt)
end

function M:_on_end_drag(evt)
  self._scroll_rect:OnEndDrag(evt)
end

return M
