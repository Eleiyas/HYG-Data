local M = G.Class("TVShoppingTab", G.UIBase)
local base = G.UIBase

function M:on_create()
  base.on_create(self)
  self._parent_binder = self:get_extra_data().binder
  self._load_proxy = self:get_extra_data().load_proxy
  self._toggle_ex = UIUtil.find_toggle_ex(self.trans, "")
  self._parent_binder:BindViewCallback(self._toggle_ex, pack(self, M._on_toggle_changed))
end

function M:_on_toggle_changed(is_on)
  self:_refresh_event_badge()
  if self._call_back ~= nil then
    self._call_back(self._page_id, is_on)
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.UpdateTVShopping, pack(self, M._on_update_tvshopping))
end

function M:refresh_red_dot()
  if is_null(self._red_dot) then
    return
  end
  self._has_red = tvshop_module:page_has_new_item(self._tab_type, self._page_id)
  if self._has_red then
    self._red_dot:ShowRedPoint(RedPointType.NewRp)
  else
    self._red_dot:ShowRedPoint(RedPointType.None)
  end
  self:_refresh_event_badge()
end

function M:refresh_data(tab_type, page_type, page_id, call_back)
  self._tab_type = tab_type
  self._page_type = page_type
  self._page_id = page_id
  local page_cfgs = tvshop_module:get_page_cfgs()
  local cfg = page_cfgs[page_id]
  UIUtil.set_image(self._img_select, cfg.icon, self._load_proxy)
  UIUtil.set_image(self._img_unselect, cfg.icon, self._load_proxy)
  self:refresh_tracking_point_state()
  self:_refresh_event_badge()
  self._call_back = call_back
end

function M:_refresh_event_badge()
  if is_null(self._obj_event_badge) then
    return
  end
  local main_tab_id = tvshop_module:get_main_tab_id_by_page_id(self._page_id)
  local is_event = main_tab_id ~= nil and tvshop_module:is_main_tab_event(main_tab_id)
  local is_selected = self._toggle_ex ~= nil and self._toggle_ex.isOn
  UIUtil.set_active(self._obj_event_badge, is_event and not is_selected and not self._has_red)
end

function M:set_toggle_ison(is_on)
  UIUtil.set_toggle_ison(self._toggle_ex, is_on)
end

function M:set_toggle_ison_without_notify(is_on)
  if not_null(self._toggle_ex) then
    self._toggle_ex:SetIsOnWithoutNotify(is_on)
  end
end

function M:get_page_id()
  return self._page_id
end

function M:refresh_tracking_point_state()
  if is_null(self._trans_tracking_point) then
    return
  end
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  local is_show_point = self:check_has_tracking_item()
  UIUtil.set_active(self._trans_tracking_point, is_show_point)
  if is_show_point then
    local state = tracking_module:get_tracking_point_style(tracking_data.track_type, tracking_data.source_type, tracking_data.source_id)
    self._ui_state_group_hint_type:SetState(state)
  end
end

function M:check_has_tracking_item()
  local page_data = tvshop_module:get_sub_page_data(self._tab_type, self._page_id)
  if not page_data or not page_data.page then
    return false
  end
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  local goods = array_to_table(page_data.page.GoodList)
  for _, v in pairs(goods) do
    local is_show_point = tracking_module:is_show_tracking_point_by_item_id(v.ItemConfigId, tracking_data)
    if is_show_point then
      return true
    end
  end
  return false
end

function M:_on_update_tvshopping(evt_str)
  if evt_str == "TVShopGoodsNotify" or evt_str == "TVShopFavoriteNotify" or evt_str == "TVShopGoodsDelta_DailyIncrementalRefresh" or evt_str == "TVShopGoodsDelta_TrackerUpdate" then
    self:refresh_tracking_point_state()
  end
end

return M
