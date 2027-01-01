local M = G.Class("TVShoppingNewItem", G.UIBase)
local base = G.UIBase
local state = {un_select = 0, select = 1}

function M:on_create()
  base.on_create(self)
  self._scroll_rect = self:get_extra_data().scroll_rect
  self._load_proxy = self:get_extra_data().load_proxy
  self._select_item_callback = self:get_extra_data().select_item_callback
  self._animator.speed = 2
  self:bind_callback(self._btn_click, pack(self, M._on_click))
  self:bind_callback(self._btn_like, pack(self, M._on_click_btn_like))
  self:add_evt_listener(EventID.Tutorial.OnTutorialStart, function()
    if self.game_obj.activeInHierarchy then
      self:set_tutorial_dynamic_key()
    end
  end)
end

function M:refresh(data, tab_type, page_id, index)
  self._raw_data = data.raw_data
  self._tab_type = tab_type
  self._page_id = page_id
  local item_id = self._raw_data.ItemConfigId
  item_module:set_item_icon_by_cls(self, item_id, self._load_proxy, nil, true)
  UIUtil.set_text(self._txt_price, tostring(self._raw_data.Price))
  local cfg = item_module:get_cfg_by_id(item_id)
  if tvshop_module:show_btn_like(self._tab_type, self._page_id) then
    UIUtil.set_active(self._obj_icon_like, self._raw_data.IsFavorite or false)
  else
    UIUtil.set_active(self._obj_icon_like, false)
  end
  local icon_item_cfg = item_module:get_cfg_by_id(self._raw_data.CostTokenId)
  local icon_path = icon_item_cfg.icon
  UIUtil.set_image(self._img_price, icon_path, self._load_proxy)
  self:set_select(false)
  if tvshop_module:show_tag_new(self._page_id) then
    self.is_new = CsShopModuleUtil.shopData:IsTVShopGoodsNew(self._raw_data)
    UIUtil.set_active(self._obj_new, self.is_new)
    if self.is_new then
      self._red_dot:ShowRedPoint(RedPointType.NewRp)
    else
      self._red_dot:ShowRedPoint(RedPointType.None)
    end
    if self.is_new and index and index == 1 then
      self:_record_new()
    end
  else
    UIUtil.set_active(self._obj_new, false)
    self._red_dot:ShowRedPoint(RedPointType.None)
  end
  if CsShopModuleUtil.shopData:IsTVShopGoodsSoldOut(self._raw_data) then
    self._canvas_group.alpha = 0.5
    UIUtil.set_active(self._text_sell_out, true)
    UIUtil.set_active(self._price_obj, false)
  else
    self._canvas_group.alpha = 1
    UIUtil.set_active(self._text_sell_out, false)
    UIUtil.set_active(self._price_obj, true)
  end
  self:set_tutorial_dynamic_key()
  self:refresh_tracking_point_state()
end

function M:set_tutorial_dynamic_key()
  if self._raw_data and self._raw_data.ItemConfigId then
    local item_id = self._raw_data.ItemConfigId
    local dynamic_tutorial_ui_key = tutorial_module:check_tutorial_dynamic_key(GraphDynamicUIKeyType.TVShoppingItem, item_id)
    if dynamic_tutorial_ui_key and dynamic_tutorial_ui_key ~= 0 then
      self._tutorial_marker:ActiveDynamicTutorialKey(dynamic_tutorial_ui_key)
      return
    end
  end
  self._tutorial_marker:DeactiveDynamicTutorialKey()
end

function M:_on_click()
  self:_record_new()
  self._select_item_callback(self)
end

function M:_record_new()
  if self._raw_data and self.is_new then
    self.is_new = false
    tvshop_module:record_new_goods(self._raw_data.GoodsId)
    tvshop_module:clear_new_goods()
    self._red_dot:ShowRedPoint(RedPointType.None)
    lua_event_module:send_event(lua_event_module.event_type.on_tv_shopping_item_new_record)
  end
end

function M:_is_item_locked()
  if self._raw_data then
    local player_uid = player_module:get_player_uid()
    return CsShopModuleUtil.shopData:IsTVShopGoodsLocked(self._raw_data, player_uid)
  end
  return false
end

function M:_on_click_btn_like()
  if tvshop_module:try_block_tv_shop_with_tip() then
    return
  end
  if self._raw_data then
    local add = not self._raw_data.IsFavorite
    CsShopModuleUtil.shopData:MarkTVShopGoodsFavoriteLocal(self._raw_data.GoodsId, add)
    CsShopModuleUtil.TVShopFavoriteOperateReq(self._raw_data.GoodsId, add)
  end
end

function M:set_select(select)
  if select then
    self._ui_state:SetState(state.select)
  else
    self._ui_state:SetState(state.un_select)
  end
end

function M:refresh_tracking_point_state()
  if is_null(self._obj_tracking_point) then
    return
  end
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  local is_show_point = tracking_module:is_show_tracking_point_by_item_id(self._raw_data.ItemConfigId, tracking_data)
  UIUtil.set_active(self._obj_tracking_point, is_show_point)
  if is_show_point then
    local state = tracking_module:get_tracking_point_style(tracking_data.track_type, tracking_data.source_type, tracking_data.source_id)
    self._ui_state_group_hint_type:SetState(state)
  end
end

return M
