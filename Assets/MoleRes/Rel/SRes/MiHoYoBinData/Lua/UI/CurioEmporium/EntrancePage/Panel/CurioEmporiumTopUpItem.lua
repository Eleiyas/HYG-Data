local M = G.Class("CurioEmporiumTopUpItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  self:_stop_ftc_node()
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_buy, pack(self, M._on_buy_click))
end

function M:refresh(cfg, goods_data)
  self._cfg = cfg
  self._goods_data = goods_data
  if not cfg:icon_is_empty() then
    UIUtil.set_image(self._img_icon, cfg.icon, self:get_load_proxy())
  end
  if not goods_data then
    return
  end
  UIUtil.set_text(self._txt_name, cfg.goodsname or "")
  if not is_null(goods_data.price) then
    UIUtil.set_text(self._txt_price, goods_data.price.amountDisplay)
  end
  if not is_null(goods_data.virtualCurrency) then
    local vc = goods_data.virtualCurrency
    local has_double = vc.bonusOnceEligible and vc.countBonus > 0
    local has_add = not has_double and vc.countBonus > 0
    UIUtil.set_active(self._obj_double_rebate, has_double)
    UIUtil.set_active(self._obj_add_part, has_add)
    if has_double then
      UIUtil.set_text(self._txt_double_num, "+" .. tostring(vc.countBonus))
    elseif has_add then
      UIUtil.set_text(self._txt_bonus_num, "+" .. tostring(vc.countBonus))
    end
  else
    UIUtil.set_active(self._obj_double_rebate, false)
    UIUtil.set_active(self._obj_add_part, false)
  end
  self:_refresh_ftc_node()
end

function M:_on_buy_click()
  if curio_emporium_module:try_block_store_with_tip() or curio_emporium_module:try_block_recharge_with_tip() then
    return
  end
  if not self._cfg or self._cfg:goodsid_is_empty() then
    return
  end
  CsGameStoreModuleUtil.PayGoods(self._cfg.goodsid, function(ret, msg)
    if ret == 0 then
      Logger.Log("[CurioEmporiumTopUpItem] Pay success, goodsId=" .. self._cfg.goodsid)
    else
      Logger.LogWarning("[CurioEmporiumTopUpItem] Pay failed, ret=" .. tostring(ret) .. " msg=" .. tostring(msg))
    end
    if is_null(self.game_obj) then
      return
    end
    local goods_data = CsGameStoreModuleUtil.GetGoods(self._cfg.goodsid)
    self:refresh(self._cfg, goods_data)
  end, self._cfg.goodsname)
end

function M:_refresh_ftc_node()
  if is_null(self._ftc_node_controll) then
    return
  end
  local is_us_country = UIUtil.is_us_country()
  UIUtil.set_active(self._ftc_node_controll, is_us_country)
  if not is_us_country then
    return
  end
  local is_double = false
  if not is_null(self._goods_data.virtualCurrency) then
    local vc = self._goods_data.virtualCurrency
    is_double = vc.bonusOnceEligible and vc.countBonus > 0
  end
  local ftc_currency_descs = {
    curio_emporium_module:get_ftc_currency_desc(self._cfg, curio_emporium_module.ftc_currency_type.GachaT0, is_double),
    curio_emporium_module:get_ftc_currency_desc(self._cfg, curio_emporium_module.ftc_currency_type.GachaT1, is_double),
    curio_emporium_module:get_ftc_currency_desc(self._cfg, curio_emporium_module.ftc_currency_type.Tint, is_double)
  }
  self._ftc_node_controll:StartMarquee(ftc_currency_descs)
end

function M:_stop_ftc_node()
  if is_null(self._ftc_node_controll) then
    return
  end
  self._ftc_node_controll:StopMarquee()
end

return M
