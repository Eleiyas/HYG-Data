local M = G.Class("GalacticBazaarDanceShopItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:set_data(cfg, callback)
  if is_null(cfg) then
    return
  end
  self._id = cfg.itemid
  if item_module:is_appearance_color_unlock_card(cfg.itemid) then
    self._ui_state:SetState(2)
    item_module:set_appearance_unlock_card(self._img_unlock_color_bg, cfg.itemid, self:get_load_proxy())
    item_module:set_appearance_unlock_color(self._img_unlock_color, cfg.itemid)
  else
    if item_module:item_is_recipe(cfg.itemid) then
      self._ui_state:SetState(0)
    else
      self._ui_state:SetState(1)
    end
    local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), cfg.itemid)
    if item_cfg then
      UIUtil.set_image(self._img_icon, item_cfg.tooltableicon, self:get_load_proxy())
      UIUtil.set_image(self._img_icon_card, item_cfg.tooltableicon, self:get_load_proxy())
    end
  end
  local item_price = 0
  local money_type = item_module.money_type[cfg.moneytype]
  if galactic_bazaar_module:check_good_locked(cfg.id) then
    item_price = cfg.price
  elseif money_type == VirtualItemType.VirtualItemBazzarCoin then
    item_price = CsSceneActivityModuleUtil.GetBazzarGoodsPrice(cfg.id)
  else
    item_price = cfg.price
  end
  UIUtil.set_text(self._txt_price, item_price)
  local coin_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), money_type)
  if coin_cfg then
    UIUtil.set_image(self._img_price, coin_cfg.icon, self:get_load_proxy())
  end
  self._toggle.isOn = false
  self:bind_callback(self._toggle, function(is_on)
    if is_on and callback then
      callback(cfg)
    end
  end)
  local can_buy = true
  if item_module:is_reaction_card(cfg.itemid) then
    local reaction_card_cfg = ExcelDataUtil.get_value(typeof(BReactionCardCfg), cfg.itemid)
    if reaction_card_cfg ~= nil then
      local reaction_id = reaction_card_cfg.unlockreactionid
      if CsGameplayUtilitiesReactionUtil.CheckReactionUnlock(reaction_id) then
        can_buy = false
      end
    end
  end
  if galactic_bazaar_module:check_good_sold_out(cfg.id) or not can_buy then
    self._ui_state_sold_out:SetState(1)
  else
    self._ui_state_sold_out:SetState(0)
  end
  self._state_group_lock:SetState(galactic_bazaar_module:check_good_locked(cfg.id) and 1 or 0)
end

function M:get_toggle()
  return self._toggle
end

return M
