local M = G.Class("TVShoppingConfirmDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/TVShopping/TVShoppingConfirmDialog"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._item = self:add_panel(item_module.item_v2_panel_cls_name, self._trans_item_v2_basic)
end

function M:on_enable()
  base.on_enable(self)
  local content = self:get_extra_data()
  local raw_data = content.data
  self._buy_count = 1
  if raw_data then
    local item_id = raw_data.ItemConfigId
    if item_id == nil or item_id == 0 then
      item_id = raw_data.itemid
    end
    self._item:set_item_data(item_id)
    local cfg = item_module:get_cfg_by_id(item_id)
    if not is_null(self._txt_item_name) and cfg then
      UIUtil.set_text(self._txt_item_name, cfg.name)
    end
    if not is_null(self._txt_own_count) then
      local owned = tvshop_module:get_owned_count(item_id)
      UIUtil.set_text(self._txt_own_count, string.format("已拥有: %d", owned))
    end
    if not is_null(self._txt_total_price) then
      UIUtil.set_text(self._txt_total_price, tostring(raw_data.Price))
    end
    if not is_null(self._txt_limit_hint) then
      local remain = tvshop_module:get_remaining_purchase_count(raw_data)
      local show_limit = tvshop_module:should_show_limit_count(raw_data.GoodsId)
      if show_limit and remain < 999 then
        UIUtil.set_active(self._txt_limit_hint, true)
        UIUtil.set_text(self._txt_limit_hint, string.format("限购剩余: %d", remain))
      else
        UIUtil.set_active(self._txt_limit_hint, false)
      end
    end
    self:_refresh_quantity_ui(raw_data)
  end
end

function M:_refresh_quantity_ui(raw_data)
  if is_null(self._slider_quantity) then
    return
  end
  local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), raw_data.GoodsId)
  local max_count = 99
  if store_cfg then
    local avail = store_cfg.availcount or 0
    local limit = store_cfg.limitperpurchase or 0
    if 0 < avail and 0 < limit then
      max_count = math.min(avail, limit)
    elseif 0 < avail then
      max_count = avail
    elseif 0 < limit then
      max_count = limit
    end
  end
  local price = raw_data.Price or 0
  if 0 < price then
    local coin_id = raw_data.CostTokenId or 0
    local own_coin = tvshop_module:get_owned_count(coin_id)
    local affordable = math.floor(own_coin / price)
    max_count = math.min(max_count, affordable)
  end
  self._max_buy_count = math.max(max_count, 1)
  self._buy_count = 1
  self._slider_quantity.minValue = 1
  self._slider_quantity.maxValue = self._max_buy_count
  self._slider_quantity.value = 1
  self:_update_quantity_display()
end

function M:_update_quantity_display()
  if not is_null(self._txt_quantity) then
    UIUtil.set_text(self._txt_quantity, tostring(self._buy_count))
  end
  if not is_null(self._txt_total_price) then
    local content = self:get_extra_data()
    local price = content.data and content.data.Price or 0
    UIUtil.set_text(self._txt_total_price, tostring(price * self._buy_count))
  end
  if not is_null(self._btn_minus) then
    self._btn_minus.interactable = self._buy_count > 1
  end
  if not is_null(self._btn_plus) then
    self._btn_plus.interactable = self._buy_count < (self._max_buy_count or 1)
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._close_button)
end

function M:_add_ui_listener()
  self:bind_callback(self._yes_button, pack(self, M._on_yes_button_click))
  self:bind_callback(self._no_button, pack(self, M._on_no_button_click))
  self:bind_callback(self._close_button, pack(self, M._on_close_button_click))
  self:bind_callback(self._mask_button, pack(self, M._on_mask_button_click))
  if not is_null(self._btn_minus) then
    self:bind_callback(self._btn_minus, pack(self, M._on_minus_click))
  end
  if not is_null(self._btn_plus) then
    self:bind_callback(self._btn_plus, pack(self, M._on_plus_click))
  end
  if not is_null(self._slider_quantity) then
    self.binder:BindViewCallback(self._slider_quantity, function(val)
      self._buy_count = math.floor(val)
      self:_update_quantity_display()
    end)
  end
end

function M:_on_minus_click()
  self._buy_count = math.max((self._buy_count or 1) - 1, 1)
  if not is_null(self._slider_quantity) then
    self._slider_quantity.value = self._buy_count
  end
  self:_update_quantity_display()
end

function M:_on_plus_click()
  self._buy_count = math.min((self._buy_count or 1) + 1, self._max_buy_count or 1)
  if not is_null(self._slider_quantity) then
    self._slider_quantity.value = self._buy_count
  end
  self:_update_quantity_display()
end

function M:_on_yes_button_click()
  if tvshop_module:try_block_tv_shop_with_tip() then
    return
  end
  local content = self:get_extra_data()
  local page_id = content.page_id
  if page_id and tvshop_module:is_purchase_blocked_by_time(page_id) then
    UIUtil.show_tips_by_text_id("TVShopping_item_off_shelf")
    self:close_self()
    EventCenter.Broadcast(EventID.UpdateTVShopping, "TVShopEventStateChanged")
    return
  end
  local raw_data = content.data
  if raw_data then
    local item_id = raw_data.ItemConfigId
    local count = self._buy_count or 1
    InputManagerIns:lock_input(input_lock_from.Common)
    CsShopModuleUtil.TVShopBuyReq(raw_data.GoodsId, count, function(rsp)
      InputManagerIns:unlock_input(input_lock_from.Common)
      self:close_self()
      if rsp and rsp.Retcode == 0 then
        content.buy_callback(true, item_id)
      end
    end)
  end
end

function M:_on_no_button_click()
  self:close_self()
end

function M:_on_close_button_click()
  self:close_self()
end

function M:_on_mask_button_click()
  self:close_self()
end

return M
