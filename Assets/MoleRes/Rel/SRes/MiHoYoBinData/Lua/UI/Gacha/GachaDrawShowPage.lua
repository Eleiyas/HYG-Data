local M = G.Class("GachaDrawShowPage", G.UIWindow)
local base = G.UIWindow
local item_v2_cls = item_module.item_v2_panel_cls_name
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls

function M:init()
  base.init(self)
  self._single_items = {}
  self._ten_items = {}
  self._exchangeable_items = {}
  self.exchangeable_item_index = 0
  self._is_ten = false
  self._activity_cfg = nil
  self._coin_items = {}
end

function M:on_create()
  base.on_create(self)
  if not_null(self._btn_close) then
    self:bind_callback(self._btn_close, pack(self, M._on_click_close))
    self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  end
  if not_null(self._btn_exchange) then
    self:bind_callback(self._btn_exchange, pack(self, M._on_click_exchange))
  end
  if not_null(self._btn_confirm) then
    self:bind_callback(self._btn_confirm, pack(self, M._on_click_confirm))
  end
end

function M:on_destroy()
  self:_clear_custom_layout_items(self._single_custom_layout, self._single_items)
  self:_clear_custom_layout_items(self._ten_custom_layout, self._ten_items)
  self:_destroy_item_panels(self._exchangeable_items)
  self._coin_items = {}
  base.on_destroy(self)
end

function M:get_item_cls_path()
  return GachaConst.item_path.draw_result
end

function M:refresh_item(cls, result_info, gacha_id)
  cls:refresh(result_info, gacha_id)
end

function M:_refresh_exchangeable_items(can_exchangeable_infos, can_exchangeable_item_count)
  local item_count = #self._exchangeable_items
  local info_count = math.min(GachaConst.draw_show_exchangeable_item_count, can_exchangeable_item_count)
  local max_count = math.max(item_count, info_count)
  for i = 1, max_count do
    local item = self._exchangeable_items[i]
    if i <= info_count then
      item = self:_create_exchangeable_item(item, can_exchangeable_infos[i])
      self._exchangeable_items[i] = item
      item:set_active(true)
    elseif item then
      item:set_active(false)
    end
  end
end

function M:_create_exchangeable_item(cls, info)
  if cls == nil then
    local obj = self._exchangeable_item_binder:AddItem(0)
    cls = self:add_panel(item_v2_cls, obj)
    local item_btn = cls:get_btn()
    if not_null(item_btn) then
      item_btn.interactable = false
    end
  end
  cls:set_item_data(info.item_id, 1)
  return cls
end

function M:_refresh_items(draw_rsp_lua, custom_layout, items)
  self:_destroy_item_panels(items)
  if is_null(custom_layout) then
    self:on_items_refreshed(items)
    return
  end
  local result_item_cls = self:get_item_cls_path()
  local result_infos = draw_rsp_lua.result_infos
  custom_layout:ReLoad(function(item, index)
    local data = result_infos[index + 1]
    if is_null(data) then
      UIUtil.set_active(item, false)
      return
    end
    local cls = self:add_panel(result_item_cls, item)
    table.insert(items, cls)
    self:refresh_item_active(cls)
    self:refresh_item(cls, data, draw_rsp_lua.gacha_id)
  end)
  self:on_items_refreshed(items)
end

function M:refresh_item_active(cls)
  cls:set_active(true)
end

function M:on_items_refreshed(items)
end

function M:_clear_custom_layout_items(custom_layout, items)
  self:_destroy_item_panels(items)
  if is_null(custom_layout) then
    return
  end
  custom_layout:Clear()
end

function M:_destroy_item_panels(items)
  for k, cls in pairs(items) do
    if cls ~= nil then
      self:remove_panel(cls)
    end
    items[k] = nil
  end
end

function M:refresh()
  local last_draw_rsp_lua = gacha_module:get_last_draw_rsp_lua()
  if last_draw_rsp_lua == nil or last_draw_rsp_lua.result_infos == nil then
    self:_on_click_close()
    return
  end
  self._gacha_id = last_draw_rsp_lua.gacha_id
  self._activity_cfg = gacha_module:get_activity_cfg(self._gacha_id)
  if self._activity_cfg == nil then
    self:_on_click_close()
    return
  end
  local results = last_draw_rsp_lua.result_infos
  local is_ten = 1 < #results
  self._is_ten = is_ten
  if is_ten then
    self:_refresh_items(last_draw_rsp_lua, self._ten_custom_layout, self._ten_items)
  else
    self:_refresh_items(last_draw_rsp_lua, self._single_custom_layout, self._single_items)
  end
  UIUtil.set_active(self._ten_custom_layout, is_ten)
  UIUtil.set_active(self._single_custom_layout, not is_ten)
  self:_refresh_coin(self._activity_cfg)
  self:_refresh_exchange()
  self:_refresh_extend()
  self:_check_all_collect()
end

function M:_refresh_coin(activity_cfg)
  if activity_cfg == nil then
    return
  end
  local is_t0 = gacha_module:is_t0_pool(activity_cfg)
  local coins = {
    {
      coin_id = activity_cfg.exchangeshopcoinid,
      show_add = 0
    }
  }
  local cur_draw_coin_id = 0
  local is_us_country = UIUtil.is_us_country()
  if is_t0 then
    local drw_coins = gacha_module:get_pool_show_coins(activity_cfg.pricestrategyid)
    for _, coin in pairs(drw_coins) do
      table.insert(coins, {
        coin_id = coin.coinid,
        show_add = coin.showadd
      })
    end
    local cur_draw_coin_cfg = gacha_module:get_price(activity_cfg.pricestrategyid, 1)
    cur_draw_coin_id = cur_draw_coin_cfg and cur_draw_coin_cfg.cointype or 0
  end
  local cur_coin_num = math.max(#self._coin_items, #coins)
  for i = 1, cur_coin_num do
    local coin_info = coins[i]
    if coin_info then
      local is_us_coin_add = is_us_country and cur_draw_coin_id == coin_info.coin_id
      if self._coin_items[i] == nil then
        self._coin_items[i] = self:_create_coin_item(coin_info.coin_id)
      end
      self._coin_items[i]:set_coin_id(coin_info.coin_id)
      self._coin_items[i]:set_show_add(is_us_coin_add or (coin_info.show_add or 0) == 1)
      self._coin_items[i]:set_active(true)
    elseif self._coin_items[i] then
      self._coin_items[i]:set_active(false)
    end
  end
end

function M:_create_coin_item(coin_id)
  local obj = UIUtil.load_prefab_set_parent(self._obj_coin_item, self._right_layout_trans, coin_item_view_cls)
  local coin_item = self:add_panel(coin_item_view_cls, obj, {
    coin_id = coin_id,
    auto_update = true,
    show_detail = true,
    extra_events = {
      EventID.CoinExchangeResult
    },
    on_add_click = pack(self, M._on_coin_add_click)
  })
  return coin_item
end

function M:_on_coin_add_click(coin_id, num)
  if coin_id <= 0 then
    return
  end
  local activity_cfg = self._activity_cfg
  if activity_cfg == nil then
    return
  end
  local cur_draw_coin_cfg = gacha_module:get_price(activity_cfg.pricestrategyid, 1)
  local cur_draw_coin_id = cur_draw_coin_cfg and cur_draw_coin_cfg.cointype or 0
  local is_us_coin_add = UIUtil.is_us_country() and cur_draw_coin_id == coin_id
  if is_us_coin_add then
    gacha_module:show_us_direct_purchase_popup(activity_cfg.gachaid, coin_id, nil, true)
    return
  end
  local const_coin_id = gacha_module:get_exchange_coin_id(coin_id)
  if const_coin_id <= 0 then
    return
  end
  if not common_ui_module:get_coin_exchange_cfg(coin_id, const_coin_id) then
    return
  end
  common_ui_module:show_coin_exchange_dialog(coin_id, const_coin_id)
end

function M:_close_process_page()
end

function M:_refresh_exchange()
  local cur_gacha_id = self._gacha_id
  local activity_cfg = gacha_module:get_activity_cfg(cur_gacha_id)
  if activity_cfg == nil then
    return
  end
  local is_furniture = activity_cfg.subtab == GachaConst.sub_tab.furniture
  local exchange_text_id = is_furniture and "Gacha_T0_MainScreen_Exchange_Furniture" or "Gacha_T0_MainScreen_Exchange_Cloth"
  UIUtil.set_text_by_id(self._txt_exchange, exchange_text_id)
  local progress_text_id = "Gacha_T0_ClothShop_SuitColloection"
  local is_suit = gacha_module:is_t0_pool(activity_cfg) and not is_furniture
  if is_suit then
    progress_text_id = "Gacha_Common_SuitCollection_Show"
  end
  local owned, total = gacha_module:get_collect_progress(cur_gacha_id)
  if not_null(self._txt_progress) then
    UIUtil.set_text_by_id(self._txt_progress, progress_text_id, owned, total)
  end
  if not_null(self._progress_bar) then
    local ratio = 0 < total and owned / total or 0
    self._progress_bar.value = ratio
  end
  local can_exchangeable_infos, can_exchangeable_item_count = gacha_module:get_can_exchangeable_infos(cur_gacha_id)
  local can_exchangeable = 0 < can_exchangeable_item_count
  self._state_group_exchange:SetState(can_exchangeable and 1 or 0)
  if not can_exchangeable then
    return
  end
  local exchangeable_item_info = can_exchangeable_infos[1]
  self.exchangeable_item_index = exchangeable_item_info and exchangeable_item_info.index or 0
  local show_count_text = ""
  if can_exchangeable_item_count > GachaConst.draw_show_exchangeable_item_count then
    show_count_text = UIUtil.get_text_by_id("Gacha_Common_MoreItem_Tips")
  end
  UIUtil.set_text(self._txt_exchangeable_num, show_count_text)
  UIUtil.set_active(self._img_more, 3 < can_exchangeable_item_count)
  self:_refresh_exchangeable_items(can_exchangeable_infos, can_exchangeable_item_count)
end

function M:_check_all_collect()
  local last_draw_rsp_lua = gacha_module:get_last_draw_rsp_lua()
  if last_draw_rsp_lua ~= nil and last_draw_rsp_lua.is_all_collected == true then
    gacha_module:open_all_collect_banner(last_draw_rsp_lua.gacha_id)
  end
end

function M:_on_click_exchange()
  self:_close_handler()
  gacha_module:open_exchange_page(self.exchangeable_item_index)
end

function M:_on_click_confirm()
  self:_close_handler()
end

function M:_on_click_close()
  self:_close_handler()
end

function M:_close_handler()
  self:close_self()
end

function M:_refresh_extend()
end

return M
