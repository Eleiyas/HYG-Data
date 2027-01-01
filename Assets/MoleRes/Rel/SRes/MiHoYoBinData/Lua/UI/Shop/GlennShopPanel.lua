local M = G.Class("GlennShopPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._shop_items = {}
  self._tbl_tog_cls = {}
  self._is_close = false
  self._cur_tab_info = nil
  self._view_condition_panel = nil
  self._tracking_nodes = nil
  self._last_item_snapshot = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._coin_panel = self.holder:add_panel(back_bag_module.coin_panel_cls, self._trans_coin_parent)
end

function M:on_enable()
  base.on_enable(self)
  self:_create_togs()
  self._is_close = false
  self._coin_panel:set_coin_data({
    coin_types = {
      back_bag_module.coin_type.gold
    },
    is_auto_update = true,
    coin_anim_time = 0.5
  })
  for _, cls in ipairs(self._tbl_tog_cls) do
    if cls:is_show() then
      cls:get_tog().isOn = true
      cls:get_tog().onValueChanged:Invoke(true)
      break
    end
  end
  self:init_tracking_node()
  self:_refresh_tog_tracking_state()
  self:_refresh_condition_panel()
  self:_refresh_limit()
end

function M:on_disable()
  base.on_disable(self)
  self._is_close = true
  self:_cancel_refresh()
end

function M:on_destroy()
  self:_cancel_refresh()
  self._grid_scroll:Close()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.ShopDataChange, pack(self, M._on_shop_data_change))
  self:add_evt_listener(EventID.LuaChangePacket, pack(self, M._on_bag_change))
end

function M:_create_togs()
  local shop_level = 0
  local is_has, shop_data = CsShopModuleUtil.TryGetNpcShopData(3)
  if is_has then
    shop_level = shop_data.ShopLevel
  end
  local cfg = LocalDataUtil.get_value(typeof(StoreUICfg), 1)
  local tog_infos = list_to_table(cfg.packetTabInfos)
  for index, info in ipairs(tog_infos) do
    local cls = self._tbl_tog_cls[index]
    if is_null(self._tbl_tog_cls[index]) then
      local go = self._list_item_tog:AddItem(0)
      cls = self:add_panel("UI/Shop/ShopTabTogItem", go)
      self._tbl_tog_cls[index] = cls
    end
    cls:refresh(info, function(is_on)
      self:_on_tog_click(info, is_on)
    end)
  end
end

function M:_on_tog_click(info, is_on)
  if is_on then
    self._cur_tab_info = info
    self._last_item_snapshot = {}
    self:_refresh_grid_scroll(info)
    self:_refresh_limit()
  end
end

function M:_is_same_structure(items)
  if #items ~= #self._last_item_snapshot then
    return false
  end
  for i, item in ipairs(items) do
    if item.GUID ~= self._last_item_snapshot[i].GUID then
      return false
    end
  end
  return true
end

function M:_is_same_data(items)
  if not self:_is_same_structure(items) then
    return false
  end
  for i, item in ipairs(items) do
    local old = self._last_item_snapshot[i]
    local sold_out_changed = item.ItemCount <= 0 ~= (old.ItemCount <= 0)
    if item.ItemID ~= old.ItemID or sold_out_changed or item.Price ~= old.Price or item.Discount ~= old.Discount or item.SellType ~= old.SellType or item.CAmount ~= old.CAmount or item.CTypepage ~= old.CTypepage or item.CItemtype ~= old.CItemtype or item.CP1 ~= old.CP1 or item.CCondition ~= old.CCondition or item.ConfIndex ~= old.ConfIndex or item.IsHostOnly ~= old.IsHostOnly or item.CloseTime ~= old.CloseTime or item.IsHot ~= old.IsHot or item.LockReason ~= old.LockReason or item.OpenTime ~= old.OpenTime then
      return false
    end
  end
  return true
end

function M:_save_item_snapshot(items)
  self._last_item_snapshot = {}
  for i, item in ipairs(items) do
    self._last_item_snapshot[i] = {
      GUID = item.GUID,
      ItemID = item.ItemID,
      ItemCount = item.ItemCount,
      Price = item.Price,
      Discount = item.Discount,
      SellType = item.SellType,
      CAmount = item.CAmount,
      CTypepage = item.CTypepage,
      CItemtype = item.CItemtype,
      CP1 = item.CP1,
      CCondition = item.CCondition,
      ConfIndex = item.ConfIndex,
      IsHostOnly = item.IsHostOnly,
      CloseTime = item.CloseTime,
      IsHot = item.IsHot,
      LockReason = item.LockReason,
      OpenTime = item.OpenTime
    }
  end
end

function M:_refresh_grid_scroll(info, is_refresh)
  if is_null(info) then
    return
  end
  local items = list_to_table(info:GetShopItems())
  self._cur_show_datas = items
  if not is_refresh then
    self._grid_scroll:Init(pack(self, M._refresh_shop_item), #items)
    self:_save_item_snapshot(items)
  elseif self:_is_same_data(items) then
    return
  elseif self:_is_same_structure(items) then
    self._grid_scroll:RefreshCurrent()
    self:_save_item_snapshot(items)
  else
    self._grid_scroll:ReLoad(pack(self, M._refresh_shop_item), #items)
    self:_save_item_snapshot(items)
  end
end

function M:_refresh_shop_item(trans, index)
  index = index + 1
  local trans_id = trans:GetInstanceID()
  local data = self._cur_show_datas[index]
  local shop_item = self._shop_items[trans_id]
  if not shop_item then
    shop_item = self:add_panel("UI/Shop/GlennShopItem", trans)
    self._shop_items[trans_id] = shop_item
  end
  shop_item:set_extra_data(data)
  shop_item:refresh_view()
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, function()
    lua_event_module:send_event(lua_event_module.event_type.hide_packet_page)
  end)
  self:bind_callback(self._btn_info_dark, function()
    common_ui_module:show_introduction_dialog(common_ui_module.introduction_dialog_type.shop)
  end)
end

function M:_get_latest_item(guid)
  for _, item in ipairs(self._cur_show_datas or {}) do
    if item.GUID == guid then
      return item
    end
  end
  return nil
end

function M:show_num_panel(data)
  if shop_module:try_block_glenn_shop_with_tip() then
    return
  end
  local latest = self:_get_latest_item(data.GUID) or data
  local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), data.GUID)
  local unit_price = math.ceil(data.Price * data.Discount * 0.01)
  local max_num = math.min(latest.ItemCount, store_cfg.limitperpurchase)
  if max_num <= 0 then
    return
  end
  shop_module:open_buy_item_dialog({
    cfg_id = data.cfg.id,
    unit_price = unit_price,
    max_num = max_num,
    coin_id = back_bag_module.coin_type.gold,
    buy_callback = function(num, total_coin)
      if shop_module:try_block_glenn_shop_with_tip() then
        return false
      end
      local cost = total_coin or unit_price * num
      if cost > back_bag_module:get_coin(back_bag_module.coin_type.gold) then
        UIUtil.show_tips_by_text_id("Item_CoinIsDeficiency")
        return false
      end
      if not CsPacketModuleUtil.BagIsCanAddItem({
        [data.ItemID] = num
      }, nil) then
        UIUtil.show_tips_by_text_id("Stock_BagNoSpace")
        return false
      end
      if not is_null(NetHandlerIns.net_handler) then
        NetHandlerIns.net_handler:Request_NpcShopBuyReq(3, data.GUID, num)
      end
    end
  })
end

function M:init_tracking_node()
  self._tracking_nodes = {}
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  if is_null(tracking_data) or is_null(tracking_data.tracking_tree) or #tracking_data.tracking_tree.node_infos <= 0 then
    return
  end
  self._tracking_nodes = list_to_table(CsShopModuleUtil.GetTrackingNodesByStoreUICfgId(1))
end

function M:_on_shop_data_change()
  if self._is_close then
    return
  end
  self._is_shop_data_dirty = true
  self:_schedule_refresh()
end

function M:_on_bag_change(change_data)
  if self._is_close then
    return
  end
  self._is_bag_dirty = true
  self:_schedule_refresh()
end

function M:_schedule_refresh()
  if self._refresh_timer_id ~= nil then
    return
  end
  self._refresh_timer_id = CsTimerManagerUtil.InvokeNextFrame(pack(self, M._flush_refresh), TimerTickPhase.LateUpdateBehavior, CsTimerManagerUtil.SCENE_INDEPENDENT)
end

function M:_cancel_refresh()
  if self._refresh_timer_id ~= nil then
    CsTimerManagerUtil.StopTimer(self._refresh_timer_id)
    self._refresh_timer_id = nil
  end
  self._is_shop_data_dirty = false
  self._is_bag_dirty = false
end

function M:_flush_refresh()
  local is_shop_data_dirty = self._is_shop_data_dirty
  local is_bag_dirty = self._is_bag_dirty
  self._refresh_timer_id = nil
  self._is_shop_data_dirty = false
  self._is_bag_dirty = false
  if self._is_close then
    return
  end
  if is_shop_data_dirty then
    self:_refresh_by_shop_data()
  end
  if is_bag_dirty then
    self:_refresh_by_bag(is_shop_data_dirty)
  end
end

function M:_refresh_by_shop_data()
  self:_create_togs()
  if is_null(self._cur_tab_info) or not self._cur_tab_info:IsShow() then
    self._cur_tab_info = nil
    local has_visible_tab = false
    for _, cls in ipairs(self._tbl_tog_cls) do
      if cls:is_show() then
        has_visible_tab = true
        cls:get_tog().isOn = true
        cls:get_tog().onValueChanged:Invoke(true)
        break
      end
    end
    if not has_visible_tab then
      self._cur_show_datas = {}
      self._last_item_snapshot = {}
      self._grid_scroll:ReLoad(pack(self, M._refresh_shop_item), 0)
    end
  else
    self:_refresh_grid_scroll(self._cur_tab_info, true)
  end
  self:_refresh_tog_tracking_state()
  self:init_tracking_node()
  self:_refresh_condition_panel()
  self:_refresh_limit()
end

function M:_refresh_by_bag(is_tracking_refreshed)
  for _, cls in pairs(self._shop_items) do
    cls:refresh_tracking_point_state()
  end
  if is_tracking_refreshed then
    return
  end
  self:_refresh_tog_tracking_state()
  self:init_tracking_node()
  self:_refresh_condition_panel()
end

function M:_refresh_tog_tracking_state()
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  for index, cls in ipairs(self._tbl_tog_cls) do
    cls:refresh_tracking_state(tracking_data, 1, index)
  end
end

function M:_refresh_condition_panel()
  if self._view_condition_panel == nil then
    self:add_panel_async(back_bag_module.view_condition_panel_cls_name, nil, self.trans, function(panel)
      self._view_condition_panel = panel
      self._view_condition_panel:refresh(self._tracking_nodes)
    end)
  else
    self._view_condition_panel:refresh(self._tracking_nodes)
  end
end

function M:_refresh_limit()
  if player_module:is_local_player_scene_owner() then
    UIUtil.set_active(self._trans_limit, false)
    return
  end
  if is_null(self._cur_tab_info) then
    UIUtil.set_active(self._trans_limit, false)
    return
  end
  local is_has, shop_data = CsShopModuleUtil.TryGetNpcShopData(3)
  local is_times_limit = is_has and self._cur_tab_info.isShowLimitUI
  if is_has then
    is_times_limit = is_times_limit and shop_data.DailyBuyLimitAsGuest > 0
    UIUtil.set_text_by_id(self._txt_limit, "SellPacketPage_txt_limit_1", shop_data.DailyBuyLimitAsGuest - shop_data.TodayBuyCountAsGuest + shop_data.TodayBuyCountAsGuestInIgnorePage)
  end
  UIUtil.set_active(self._trans_limit, is_times_limit)
end

return M
