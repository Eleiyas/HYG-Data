local M = G.Class("GlennShopItem", G.UIBase)
local base = G.UIBase

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:refresh_view()
  if not self._extra_data then
    self:set_active(false)
    return
  end
  self:set_active(true)
  local data = self._extra_data
  local cfg = data.cfg
  UIUtil.set_text(self._txt_name, cfg.name)
  UIUtil.set_text(self._txt_price, TextMapFormatUtil.FormatInteger(math.ceil(self._extra_data.Price * self._extra_data.Discount * 0.01)))
  item_module:set_item_icon(self._img_coin_icon, back_bag_module.coin_type.gold, nil, nil, self:get_load_proxy())
  item_module:set_item_big_icon(self._img_icon, 0, cfg, self:get_load_proxy())
  self._state_quality:SetState(cfg.rank)
  if not player_module:is_local_player_scene_owner() and self._extra_data.IsHostOnly then
    self._state_sell:SetState(1)
  else
    local is_sold_out = data.ItemCount == 0
    if is_sold_out then
      self._state_sell:SetState(2)
    else
      self._state_sell:SetState(0)
    end
  end
  self:refresh_tracking_point_state()
end

function M:_add_ui_listener()
  local btn = UIUtil.find_button_ex(self.trans)
  self:bind_callback(btn, function()
    if not self._extra_data then
      return
    end
    if not player_module:is_local_player_scene_owner() and self._extra_data.IsHostOnly then
      UIUtil.show_tips_by_text_id("Shopping_Item_Locked_Tip")
      return
    end
    if self._extra_data.ItemCount == 0 then
      return
    end
    if self:_check_foreign_limit() then
      UIUtil.show_tips_by_text_id("TVShopping_foriegn_cart_limit_tip")
      return
    end
    self.holder:show_num_panel(self._extra_data)
  end)
end

function M:_check_foreign_limit()
  local player_uid = player_module:get_player_uid()
  local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), self._extra_data.GUID)
  local page_cfgs = ExcelDataUtil.get_table(typeof(BStorePageCfg))
  local page_cfg
  for _, cfg in pairs(page_cfgs) do
    if cfg.storegroupid == store_cfg.groupid then
      page_cfg = cfg
      break
    end
  end
  if page_cfg and page_cfg.isguestignorelimit == 1 then
    return false
  end
  local is_times_limit = false
  local is_has, shop_data = CsShopModuleUtil.TryGetNpcShopData(3)
  if is_has then
    is_times_limit = shop_data.TodayBuyCountAsGuest - shop_data.TodayBuyCountAsGuestInIgnorePage >= shop_data.DailyBuyLimitAsGuest
  end
  return not player_module:is_local_player_scene_owner() and is_times_limit
end

function M:_check_is_friend()
  local owner_uid = player_module:get_scene_owner_uid()
  return social_module:is_friend(owner_uid)
end

function M:refresh_tracking_point_state()
  local data = self._extra_data
  local cfg = data.cfg
  if is_null(cfg) then
    UIUtil.set_active(self._obj_tracking_point, false)
    return
  end
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  local is_show_point = tracking_module:is_show_tracking_point_by_item_id(cfg.id, tracking_data)
  UIUtil.set_active(self._obj_tracking_point, is_show_point)
  if is_show_point then
    local state = tracking_module:get_tracking_point_style(tracking_data.track_type, tracking_data.source_type, tracking_data.source_id)
    self._ui_state_group_hint_type:SetState(state)
  end
end

return M
