local M = G.Class("GalacticBazaarDanceShopConfirmDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/TVShopping/TVShoppingConfirmDialog"
  self.config.type = EUIType.Dialog
  self._is_confirm = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  UIUtil.set_active(self._trans_item, true)
  UIUtil.set_active(self._trans_item_v2_basic, false)
end

function M:on_enable()
  base.on_enable(self)
  self._is_confirm = false
  UIUtil.set_text_by_id(self._info_text, "BazzarStore_Claim_Reward")
  local content = self:get_extra_data()
  local raw_data = content.data
  if raw_data then
    local item_id = raw_data.itemid
    local cfg = item_module:get_cfg_by_id(item_id)
    if is_null(cfg) then
      return
    end
    if item_module:is_appearance_color_unlock_card(item_id) then
      item_module:set_appearance_unlock_card(self._img_unlock_card_bg, item_id, self:get_load_proxy())
      item_module:set_appearance_unlock_color(self._img_unlock_card_icon, item_id)
      UIUtil.set_active(self._icon, false)
      UIUtil.set_active(self._img_unlock_card_bg, true)
      UIUtil.set_active(self._img_unlock_card_icon, true)
    else
      item_module:set_item_icon(self._icon, 0, cfg, nil, self:get_load_proxy())
      UIUtil.set_active(self._icon, true)
      UIUtil.set_active(self._img_unlock_card_bg, false)
      UIUtil.set_active(self._img_unlock_card_icon, false)
    end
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
end

function M:_add_ui_listener()
  self:bind_callback(self._yes_button, pack(self, M._on_yes_button_click))
  self:bind_callback(self._no_button, pack(self, M._on_no_button_click))
  self:bind_callback(self._close_button, pack(self, M._on_close_button_click))
  self:bind_callback(self._mask_button, pack(self, M._on_mask_button_click))
end

function M:_on_yes_button_click()
  if self._is_confirm then
    return
  end
  local content = self:get_extra_data()
  local raw_data = content.data
  if raw_data then
    self._is_confirm = true
    self:close_self()
    CsSceneActivityModuleUtil.BazzarShopGoodsBuyReq(raw_data.id, 1)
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
