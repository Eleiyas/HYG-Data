tvshop_module = tvshop_module or {}
tvshop_module.TabsType = {
  TvShopTabsNone = 0,
  TvShopTabsLuomi = 1,
  TvShopTabsGold = 2,
  TvShopTabsEvent = 3
}
tvshop_module.DefaultScenePath = "UI/UIBackgroundScene"
tvshop_module.DefaultColorTabId = 1

function tvshop_module:is_tv_shop_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseTvShop)
end

function tvshop_module:try_block_tv_shop_with_tip()
  if not self:is_tv_shop_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function tvshop_module:open_main_page(extra_data, use_bg_scene)
  if self:try_block_tv_shop_with_tip() then
    return false
  end
  extra_data = extra_data or {}
  
  local function do_open()
    UIManagerInstance:open("UI/TVShopping/TVShoppingNewPage", extra_data)
  end
  
  if use_bg_scene then
    BGSceneManagerIns:show(do_open)
  else
    do_open()
  end
  return true
end

local STAR_ANCHOR_ITEM_ID = 30200
local STAR_ANCHOR_MAX_COUNT = 10
local permanent_limit_type = 2

local function _parse_datetime(str)
  if str == nil or str == "" then
    return 0
  end
  local y, m, d, h, mi, s = string.match(str, "(%d+)-(%d+)-(%d+)%s+(%d+):(%d+):(%d+)")
  if y == nil then
    return 0
  end
  return os.time({
    year = tonumber(y),
    month = tonumber(m),
    day = tonumber(d),
    hour = tonumber(h),
    min = tonumber(mi),
    sec = tonumber(s)
  })
end

local function _parse_page_id_set(ids_str)
  local set = {}
  if ids_str == nil or ids_str == "" then
    return set
  end
  for id in string.gmatch(ids_str, "%d+") do
    set[tonumber(id)] = true
  end
  return set
end

function tvshop_module:get_tvshop_data()
  if self._server_data == nil then
    self:update_tvshop_data()
  end
  return self._server_data
end

function tvshop_module:update_tvshop_data()
  self._server_data = CsShopModuleUtil.shopData.tvShopAllData
  self._page_data = nil
end

function tvshop_module:invalidate_page_cache()
  self._server_data = CsShopModuleUtil.shopData.tvShopAllData
  self._page_data = nil
end

function tvshop_module:update_page_data(tab_type)
  local server_data = self:get_tvshop_data()
  self._page_data = {}
  if server_data == nil then
    return
  end
  for _, v in ipairs(array_to_table(server_data.PageList)) do
    if v.PageId ~= 4 then
      local cfg = self:get_page_cfg(v.PageId)
      self._page_data[v.PageId] = {
        page_type = cfg ~= nil and cfg.pagetype or "",
        page = v
      }
    end
  end
end

function tvshop_module:find_page_id_by_type(tab_type, page_type, page_id_set)
  self:update_page_data(tab_type)
  for page_id, v in pairs(self._page_data) do
    if v.page_type == page_type and (page_id_set == nil or page_id_set[page_id]) then
      return page_id
    end
  end
  return nil
end

function tvshop_module:get_main_tab_cfgs()
  if self._main_tab_cfgs == nil then
    self._main_tab_cfgs = dic_to_table(ExcelDataUtil.get_table(typeof(BTVShopMainTabCfg)))
  end
  return self._main_tab_cfgs
end

function tvshop_module:get_main_tab_cfg(main_tab_id)
  local cfgs = self:get_main_tab_cfgs()
  return cfgs[main_tab_id]
end

function tvshop_module:get_main_tab_activity_id(main_tab_id)
  local cfg = self:get_main_tab_cfg(main_tab_id)
  if cfg == nil or cfg.activityscheduleid == nil then
    return 0
  end
  return cfg.activityscheduleid
end

local function _is_activity_running(activity_id)
  local data = activity_center_module:get_activity_by_id(activity_id)
  if data == nil then
    return false
  end
  if data.State == activity_center_module.activity_state.None then
    return false
  end
  local now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
  if data.StartTimeUtcSec ~= 0 and now < data.StartTimeUtcSec then
    return false
  end
  if data.EndTimeUtcSec ~= 0 and now >= data.EndTimeUtcSec then
    return false
  end
  return true
end

function tvshop_module:is_main_tab_event(main_tab_id)
  local cfg = self:get_main_tab_cfg(main_tab_id)
  if cfg == nil then
    return false
  end
  if self:get_main_tab_activity_id(main_tab_id) > 0 then
    return true
  end
  local open_time = cfg.opentime
  return open_time ~= nil and open_time ~= "" and open_time ~= "0"
end

function tvshop_module:is_main_tab_active(main_tab_id)
  local cfg = self:get_main_tab_cfg(main_tab_id)
  if cfg == nil then
    return false
  end
  local activity_id = self:get_main_tab_activity_id(main_tab_id)
  if 0 < activity_id then
    return _is_activity_running(activity_id)
  end
  if not self:is_main_tab_event(main_tab_id) then
    return true
  end
  local now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
  local open_ts = _parse_datetime(cfg.opentime)
  local end_ts = _parse_datetime(cfg.endtime)
  if open_ts == 0 and end_ts == 0 then
    return true
  end
  return now >= open_ts and now <= end_ts
end

function tvshop_module:get_main_tab_remain_seconds(main_tab_id)
  local activity_id = self:get_main_tab_activity_id(main_tab_id)
  if 0 < activity_id then
    local data = activity_center_module:get_activity_by_id(activity_id)
    if data == nil or data.EndTimeUtcSec == 0 then
      return 0
    end
    local now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
    if now >= data.EndTimeUtcSec then
      return 0
    end
    return data.EndTimeUtcSec - now
  end
  local cfg = self:get_main_tab_cfg(main_tab_id)
  if cfg == nil then
    return 0
  end
  local end_time = cfg.endtime
  if end_time == nil or end_time == "" then
    return 0
  end
  local end_ts = _parse_datetime(end_time)
  if end_ts == 0 then
    return 0
  end
  local now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
  local remain = end_ts - now
  return 0 < remain and remain or 0
end

function tvshop_module:get_main_tab_pending_open_seconds(main_tab_id)
  local activity_id = self:get_main_tab_activity_id(main_tab_id)
  if 0 < activity_id then
    local data = activity_center_module:get_activity_by_id(activity_id)
    if data == nil or data.StartTimeUtcSec == 0 then
      return 0
    end
    local now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
    if now >= data.StartTimeUtcSec then
      return 0
    end
    return data.StartTimeUtcSec - now
  end
  local cfg = self:get_main_tab_cfg(main_tab_id)
  if cfg == nil then
    return 0
  end
  local open_time = cfg.opentime
  if open_time == nil or open_time == "" then
    return 0
  end
  local open_ts = _parse_datetime(open_time)
  if open_ts == 0 then
    return 0
  end
  local now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
  local remain = open_ts - now
  return 0 < remain and remain or 0
end

function tvshop_module:get_main_tab_scene_path(main_tab_id)
  local cfg = self:get_main_tab_cfg(main_tab_id)
  if cfg ~= nil and cfg.scenepath ~= nil and cfg.scenepath ~= "" then
    return cfg.scenepath
  end
  return self.DefaultScenePath
end

function tvshop_module:get_main_tab_ui_type(main_tab_id)
  local cfg = self:get_main_tab_cfg(main_tab_id)
  if cfg ~= nil and cfg.uitype ~= nil then
    return cfg.uitype
  end
  return 2
end

local function _parse_hex_color(str)
  if not string.is_valid(str) then
    return nil
  end
  local hex = string.gsub(str, "[#%s]", "")
  if #hex ~= 6 and #hex ~= 8 then
    return nil
  end
  local r = tonumber(string.sub(hex, 1, 2), 16)
  local g = tonumber(string.sub(hex, 3, 4), 16)
  local b = tonumber(string.sub(hex, 5, 6), 16)
  local a = #hex == 8 and tonumber(string.sub(hex, 7, 8), 16) or 255
  if r == nil or g == nil or b == nil or a == nil then
    return nil
  end
  return {
    r = r / 255,
    g = g / 255,
    b = b / 255,
    a = a / 255
  }
end

function tvshop_module:get_main_tab_bg_colors(main_tab_id)
  local cfg = self:get_main_tab_cfg(main_tab_id)
  local color_list = cfg ~= nil and cfg.colorlist or nil
  if not string.is_valid(color_list) then
    local default_cfg = self:get_main_tab_cfg(self.DefaultColorTabId)
    color_list = default_cfg ~= nil and default_cfg.colorlist or nil
  end
  if not string.is_valid(color_list) then
    return nil
  end
  local top_str, middle_str, bottom_str = string.match(color_list, "([^,]+),([^,]+),([^,]+)")
  local colors = {
    top = _parse_hex_color(top_str),
    middle = _parse_hex_color(middle_str),
    bottom = _parse_hex_color(bottom_str)
  }
  if colors.top == nil or colors.middle == nil or colors.bottom == nil then
    Logger.LogWarning("[TVShop] ColorList 需要三个 HEX 颜色（顶/中/底），实际为: " .. tostring(color_list))
    return nil
  end
  return colors
end

function tvshop_module:get_main_tab_stamp_path(main_tab_id)
  local cfg = self:get_main_tab_cfg(main_tab_id)
  local stamp_path = cfg ~= nil and cfg.stamppath or nil
  if not string.is_valid(stamp_path) then
    return nil
  end
  return stamp_path
end

function tvshop_module:get_main_tab_id_by_activity_id(activity_id)
  if activity_id == nil or activity_id == 0 then
    return nil
  end
  local cfgs = self:get_main_tab_cfgs()
  for id, cfg in pairs(cfgs) do
    if cfg.activityscheduleid == activity_id then
      return id
    end
  end
  return nil
end

function tvshop_module:get_main_tab_token_id(main_tab_id)
  local cfg = self:get_main_tab_cfg(main_tab_id)
  if cfg ~= nil and cfg.tokenid ~= nil and cfg.tokenid > 0 then
    return cfg.tokenid
  end
  return VirtualItemType.VirtualItemNook
end

function tvshop_module:get_sub_tab_cfgs()
  if self._sub_tab_cfgs == nil then
    self._sub_tab_cfgs = dic_to_table(ExcelDataUtil.get_table(typeof(BTVShopSubTabCfg)))
  end
  return self._sub_tab_cfgs
end

function tvshop_module:get_sub_tab_cfg(sub_tab_id)
  local cfgs = self:get_sub_tab_cfgs()
  return cfgs[sub_tab_id]
end

function tvshop_module:get_sub_tabs_by_main(main_tab_id)
  local cfgs = self:get_sub_tab_cfgs()
  local result = {}
  for id, cfg in pairs(cfgs) do
    if cfg.maintabid == main_tab_id then
      table.insert(result, {
        id = id,
        page_type = cfg.pagetype or "",
        page_name = cfg.pagename or "",
        page_index = cfg.pageindex or 0,
        introduction_id = cfg.introductionid or 0,
        page_ids = _parse_page_id_set(cfg.tvshoppageids)
      })
    end
  end
  table.sort(result, function(a, b)
    return a.page_index < b.page_index
  end)
  return result
end

function tvshop_module:get_main_tab_id_for_sub(sub_tab_id)
  local cfg = self:get_sub_tab_cfg(sub_tab_id)
  if cfg ~= nil then
    return cfg.maintabid
  end
  return nil
end

function tvshop_module:get_sub_tab_introduction_id(sub_tab_id)
  local cfg = self:get_sub_tab_cfg(sub_tab_id)
  if cfg ~= nil and cfg.introductionid ~= nil then
    return cfg.introductionid
  end
  return 0
end

function tvshop_module:get_level1_tabs()
  local cfgs = self:get_main_tab_cfgs()
  local tabs = {}
  for id, cfg in pairs(cfgs) do
    local is_event = self:is_main_tab_event(id)
    if not is_event or self:is_main_tab_active(id) then
      table.insert(tabs, {
        id = id,
        name = cfg.tabname or "",
        is_event = is_event,
        tab_index = cfg.tabindex or 0,
        token_id = cfg.tokenid or 0
      })
    end
  end
  table.sort(tabs, function(a, b)
    return a.tab_index < b.tab_index
  end)
  return tabs
end

function tvshop_module:has_active_events()
  local tabs = self:get_level1_tabs()
  for _, t in ipairs(tabs) do
    if t.is_event then
      return true
    end
  end
  return false
end

function tvshop_module:is_purchase_blocked_by_time_main(main_tab_id)
  if not self:is_main_tab_event(main_tab_id) then
    return false
  end
  return not self:is_main_tab_active(main_tab_id)
end

function tvshop_module:is_purchase_blocked_by_sub_tab(sub_tab_id)
  local main_tab_id = self:get_main_tab_id_for_sub(sub_tab_id)
  if main_tab_id == nil then
    return false
  end
  return self:is_purchase_blocked_by_time_main(main_tab_id)
end

function tvshop_module:is_purchase_blocked_by_time(sub_tab_id)
  return self:is_purchase_blocked_by_sub_tab(sub_tab_id)
end

function tvshop_module:get_sub_tab_scene_path(sub_tab_id)
  local main_tab_id = self:get_main_tab_id_for_sub(sub_tab_id)
  if main_tab_id then
    return self:get_main_tab_scene_path(main_tab_id)
  end
  return self.DefaultScenePath
end

function tvshop_module:is_event_page(sub_tab_id)
  local main_tab_id = self:get_main_tab_id_for_sub(sub_tab_id)
  if main_tab_id then
    return self:is_main_tab_event(main_tab_id)
  end
  return false
end

function tvshop_module:get_all_page_id(tab_type)
  self:update_page_data(tab_type)
  local page_ids = {}
  for k, v in pairs(self._page_data) do
    table.insert(page_ids, {
      type = v.page_type,
      id = k
    })
  end
  return page_ids
end

local _empty_page_data = {
  page_type = "",
  page = {
    GoodList = {}
  }
}

function tvshop_module:get_sub_page_data(tab_type, page_id)
  if self._page_data == nil then
    self:update_page_data(tab_type)
  end
  return self._page_data[page_id] or _empty_page_data
end

function tvshop_module:find_goods_location(tab_type, main_tab_id, item_id)
  if main_tab_id == nil or item_id == nil or item_id == 0 then
    return nil
  end
  self:update_page_data(tab_type)
  for _, sub_tab in ipairs(self:get_sub_tabs_by_main(main_tab_id)) do
    for page_id, data in pairs(self._page_data) do
      if data.page_type == sub_tab.page_type and sub_tab.page_ids[page_id] then
        for _, good in ipairs(array_to_table(data.page.GoodList)) do
          if good.ItemConfigId == item_id then
            return page_id, good.GoodsId
          end
        end
      end
    end
  end
  return nil
end

function tvshop_module:get_cart_page_data(tab_type)
  return nil
end

function tvshop_module:get_car_modify_data()
  if self._car_modify_cfgs == nil then
    local raw_table = ExcelDataUtil.get_table(typeof(BCarCustomizationOptionCfg)) or {}
    self._car_modify_cfgs = {}
    for k, v in pairs(raw_table) do
      local sub_table = {}
      for _, row in ipairs(list_to_table(v)) do
        sub_table[row.index] = row
      end
      self._car_modify_cfgs[k] = sub_table
    end
  end
  return self._car_modify_cfgs
end

function tvshop_module:get_car_can_modify_data()
  if self._car_can_modify_cfgs == nil then
    local raw_table = ExcelDataUtil.get_table(typeof(BCarCustomizationCfg)) or {}
    self._car_can_modify_cfgs = {}
    for k, v in pairs(raw_table) do
      local sub_table = {}
      for _, row in ipairs(list_to_table(v)) do
        sub_table[row.customizationid] = row
      end
      self._car_can_modify_cfgs[k] = sub_table
    end
  end
  return self._car_can_modify_cfgs
end

function tvshop_module:get_car_data()
  if self._car_cfgs == nil then
    self._car_cfgs = ExcelDataUtil.get_table(typeof(BCarCfg)) or {}
  end
  return self._car_cfgs
end

function tvshop_module:get_favorite_goods()
  local server_data = self:get_tvshop_data()
  if server_data == nil or server_data.FavoriteData == nil then
    return {}
  end
  return array_to_table(server_data.FavoriteData.GoodList)
end

function tvshop_module:get_favorite_count()
  local goods = self:get_favorite_goods()
  return #goods
end

function tvshop_module:get_favorite_limit()
  local server_data = self:get_tvshop_data()
  if server_data and server_data.FavoriteData and server_data.FavoriteData.Limit then
    return server_data.FavoriteData.Limit
  end
  return 8
end

function tvshop_module:is_favorite_full()
  return self:get_favorite_count() >= self:get_favorite_limit()
end

function tvshop_module:get_vip_lvl_details(lvl)
  local ship_cfgs = self:get_ship_cfgs()
  local cur_cfg = ship_cfgs[lvl]
  if cur_cfg ~= nil then
    return cur_cfg.desc
  end
  return ""
end

function tvshop_module:get_ship_cfgs()
  if self._ship_cfgs == nil then
    self._ship_cfgs = dic_to_table(ExcelDataUtil.get_table(typeof(BTVShopMembershipCfg)))
  end
  return self._ship_cfgs
end

function tvshop_module:get_page_cfgs()
  if self._page_cfgs == nil then
    self._page_cfgs = ExcelDataUtil.get_table(typeof(BTVShopPageCfg))
  end
  return self._page_cfgs
end

function tvshop_module:get_page_cfg(page_id)
  local page_cfgs = self:get_page_cfgs()
  local cfg = page_cfgs[page_id]
  return cfg
end

function tvshop_module:get_tab_group_cfgs()
  if self._tab_group_cfgs == nil then
    self._tab_group_cfgs = {}
    for _, cfg in pairs(ExcelDataUtil.get_table(typeof(BTVShopTabCfg)) or {}) do
      table.insert(self._tab_group_cfgs, cfg)
    end
    table.sort(self._tab_group_cfgs, function(a, b)
      return a.tabid < b.tabid
    end)
  end
  return self._tab_group_cfgs
end

function tvshop_module:show_btn_like(tab_type, page_id)
  if page_id == -1 then
    return true
  end
  local cfg = self:get_page_cfg(page_id)
  if cfg ~= nil and cfg.pagetype == "TV_SHOP_PAGE_DAILY" then
    return true
  end
  return false
end

function tvshop_module:show_tag_new(page_id)
  local page_cfgs = self:get_page_cfgs()
  local cfg = page_cfgs[page_id]
  if cfg ~= nil and cfg.pagetype == "TV_SHOP_PAGE_DAILY" then
    return true
  end
  local main_tab_id = self:get_main_tab_id_by_page_id(page_id)
  return main_tab_id ~= nil and self:is_main_tab_event(main_tab_id)
end

function tvshop_module:get_main_tab_id_by_page_id(page_id)
  if page_id == nil then
    return nil
  end
  local page_cfg = self:get_page_cfg(page_id)
  local page_type = page_cfg and page_cfg.pagetype or ""
  local fallback
  for _, cfg in pairs(self:get_sub_tab_cfgs()) do
    if _parse_page_id_set(cfg.tvshoppageids)[page_id] then
      if page_type ~= "" and cfg.pagetype == page_type then
        return cfg.maintabid
      end
      if fallback == nil then
        fallback = cfg.maintabid
      end
    end
  end
  return fallback
end

function tvshop_module:get_event_page_store_group(main_tab_id)
  if not self:is_main_tab_event(main_tab_id) then
    return 0
  end
  local sub_tabs = self:get_sub_tabs_by_main(main_tab_id)
  local sub_tab = sub_tabs[1]
  if sub_tab == nil then
    return 0
  end
  for page_id, _ in pairs(sub_tab.page_ids) do
    local cfg = self:get_page_cfg(page_id)
    local group_id = cfg and cfg.storegroupid or 0
    if group_id ~= 0 then
      return group_id, page_id
    end
  end
  return 0
end

function tvshop_module:get_event_store_group_map()
  local map = {}
  for main_tab_id, _ in pairs(self:get_main_tab_cfgs()) do
    local group_id = self:get_event_page_store_group(main_tab_id)
    if group_id ~= 0 then
      map[group_id] = main_tab_id
    end
  end
  return map
end

function tvshop_module:collect_goods_by_store_group(group_id)
  local result = {}
  if group_id == nil or group_id == 0 then
    return result
  end
  local server_data = self:get_tvshop_data()
  if server_data == nil then
    return result
  end
  local seen = {}
  for _, page in ipairs(array_to_table(server_data.PageList)) do
    for _, good in ipairs(array_to_table(page.GoodList)) do
      if not seen[good.GoodsId] then
        local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), good.GoodsId)
        if store_cfg ~= nil and store_cfg.groupid == group_id then
          seen[good.GoodsId] = true
          table.insert(result, good)
        end
      end
    end
  end
  return result
end

function tvshop_module:get_display_goods(page_id, main_tab_id, page_goods)
  if main_tab_id == nil then
    main_tab_id = self:get_main_tab_id_by_page_id(page_id)
  end
  if main_tab_id ~= nil and self:is_main_tab_event(main_tab_id) then
    local group_id = 0
    local page_cfg = self:get_page_cfg(page_id)
    if page_cfg ~= nil then
      group_id = page_cfg.storegroupid or 0
    end
    if group_id == 0 then
      group_id = self:get_event_page_store_group(main_tab_id)
    end
    if group_id ~= 0 then
      return self:collect_goods_by_store_group(group_id)
    end
  end
  local event_groups = self:get_event_store_group_map()
  local result = {}
  for _, good in ipairs(page_goods or {}) do
    local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), good.GoodsId)
    local group_id = store_cfg and store_cfg.groupid or 0
    if event_groups[group_id] == nil then
      table.insert(result, good)
    end
  end
  return result
end

function tvshop_module:record_new_goods(goods_id)
  if self._new_goods_id == nil then
    self._new_goods_id = {}
  end
  self._new_goods_id[goods_id] = true
  CsShopModuleUtil.shopData:MarkTVShopGoodsSeenLocal(goods_id)
end

function tvshop_module:clear_new_goods()
  if self._new_goods_id == nil then
    return
  end
  local req_goods_id = {}
  for k, v in pairs(self._new_goods_id) do
    table.insert(req_goods_id, k)
  end
  CsShopModuleUtil.TVShopGoodsReadReq(req_goods_id)
  self._new_goods_id = nil
end

function tvshop_module:check_enough_coin(main_tab_id, need_num)
  local token_id = self:get_main_tab_token_id(main_tab_id)
  local remain_coin = CsPacketModuleUtil.GetCoinCountById(token_id)
  return need_num <= remain_coin
end

function tvshop_module:get_owned_count(item_id)
  if item_id == nil or item_id == 0 then
    return 0
  end
  local bag_num = back_bag_module:get_item_num(item_id) or 0
  if item_module:is_clothing(item_id) or item_module:is_hair(item_id) or item_module:is_eyes(item_id) then
    local codex_data = codex_module:get_data_by_id(item_id)
    if codex_data ~= nil then
      return codex_data.IsUnlocked and math.max(bag_num, 1) or bag_num
    end
    local unlock_cfg = ExcelDataUtil.get_value(typeof(BColorUnlockCfg), item_id)
    if unlock_cfg ~= nil then
      local style_id = unlock_cfg.styleid or 0
      if 0 < style_id and CsAppearanceModuleUtil.IsStyleUnlocked(style_id) then
        return math.max(bag_num, 1)
      end
    end
    return bag_num
  end
  if item_module:is_unlock_appearance_card(item_id) then
    local unlock_cfg = ExcelDataUtil.get_value(typeof(BColorUnlockCfg), item_id)
    if unlock_cfg ~= nil then
      local style_id = unlock_cfg.styleid or 0
      if 0 < style_id and CsAppearanceModuleUtil.IsStyleUnlocked(style_id) then
        return math.max(bag_num, 1)
      end
    end
    return bag_num
  end
  if item_module:item_is_recipe(item_id) then
    if CsRecipeManagerUtil.RecipeIsLearn(item_id) then
      return math.max(bag_num, 1)
    end
    return bag_num
  end
  local count = CsPacketModuleUtil.GetCoinCountById(item_id)
  if count and 0 < count then
    return count
  end
  return bag_num
end

function tvshop_module:is_item_sold_out(goods)
  if goods == nil then
    return false
  end
  local limit_num = goods.LimitNum or 0
  if limit_num == 0 then
    return false
  end
  local sold_num = goods.SoldNum or 0
  return limit_num <= sold_num
end

function tvshop_module:get_remaining_purchase_count(goods)
  if goods == nil then
    return 0
  end
  local limit_num = goods.LimitNum or 0
  if limit_num == 0 then
    return 999
  end
  if CsShopModuleUtil.shopData:IsTVShopGoodsSoldOut(goods) then
    return 0
  end
  local sold_num = goods.SoldNum or 0
  return math.max(limit_num - sold_num, 0)
end

function tvshop_module:should_show_limit_count(goods_id)
  local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), goods_id)
  if store_cfg == nil then
    return false
  end
  return (store_cfg.islimitshow or 0) == 1
end

function tvshop_module:is_permanent_limit_goods(goods_id)
  local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), goods_id)
  return store_cfg ~= nil and store_cfg.limittype == permanent_limit_type
end

function tvshop_module:is_item_permanently_sold_out(goods)
  if goods == nil or self:get_remaining_purchase_count(goods) > 0 then
    return false
  end
  if self:is_permanent_limit_goods(goods.GoodsId) then
    return true
  end
  return goods.LimitNum == 1 and CsShopModuleUtil.shopData:IsTVShopGoodsBought(goods.GoodsId)
end

function tvshop_module:is_daily_refresh_goods(goods_id)
  local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), goods_id)
  if store_cfg == nil or store_cfg.limittype == permanent_limit_type then
    return false
  end
  local policy_id = store_cfg.refreshpolicyid or 0
  if policy_id == 0 then
    return true
  end
  local policy_cfg = ExcelDataUtil.get_value(typeof(BRefreshPolicyCfg), policy_id)
  return policy_cfg ~= nil and policy_cfg.typestr == "REFRESH_POLICY_TYPE_DAILY"
end

function tvshop_module:get_stock_limit_text(raw_data)
  if raw_data == nil or not self:should_show_limit_count(raw_data.GoodsId) then
    return nil
  end
  local remain = self:get_remaining_purchase_count(raw_data)
  if self:is_item_permanently_sold_out(raw_data) then
    return nil
  end
  local text_id = self:is_daily_refresh_goods(raw_data.GoodsId) and "TVShopping_DailyLimit" or "TVShopping_PeriodLimit"
  return UIUtil.get_text_by_id(text_id, remain)
end

function tvshop_module:get_daily_stock_refresh_seconds()
  return math.max(tonumber(CsUIUtil.SecondsToNext4AM()) or 0, 0)
end

local function _get_dynamic_price_info(raw_data)
  local goods_id = raw_data and raw_data.GoodsId
  local price_cfg = goods_id and ExcelDataUtil.get_value(typeof(BStoreGoodsPriceCfg), goods_id) or nil
  if price_cfg == nil or price_cfg.pricetype ~= "SHOP_GOODS_PRICE_TYPE_DAILY_COUNT" then
    return nil
  end
  local price_by_count = {}
  local max_price_count = -1
  for sold_count_str, price_str in string.gmatch(price_cfg.paramstr or "", "(%d+):(%d+)") do
    local sold_count = tonumber(sold_count_str)
    price_by_count[sold_count] = tonumber(price_str)
    max_price_count = math.max(max_price_count, sold_count)
  end
  if max_price_count < 0 then
    return nil
  end
  local fallback_price = price_by_count[max_price_count]
  local current_price = tonumber(raw_data and raw_data.Price) or 0
  local start_sold_count = math.max(math.floor(tonumber(raw_data.SoldNum) or 0), 0)
  if (price_by_count[start_sold_count] or fallback_price) ~= current_price then
    start_sold_count = nil
    for sold_count, price in pairs(price_by_count) do
      if price == current_price and (start_sold_count == nil or sold_count < start_sold_count) then
        start_sold_count = sold_count
      end
    end
    if start_sold_count == nil then
      return nil
    end
  end
  return price_by_count, fallback_price, start_sold_count
end

function tvshop_module:calc_max_buy_count(raw_data, remain_coin)
  local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), raw_data.GoodsId)
  local max_count = 99
  if store_cfg then
    local limit_per = store_cfg.limitperpurchase or 0
    if 0 < limit_per then
      max_count = limit_per
    end
  end
  local remain = self:get_remaining_purchase_count(raw_data)
  if max_count > remain then
    max_count = remain
  end
  if raw_data.ItemConfigId == STAR_ANCHOR_ITEM_ID then
    local hold = CsPacketModuleUtil.GetItemNum(STAR_ANCHOR_ITEM_ID) or 0
    max_count = math.min(max_count, math.max(STAR_ANCHOR_MAX_COUNT - hold, 0))
  end
  local balance = math.max(tonumber(remain_coin) or 0, 0)
  local price_by_count, fallback_price, start_sold_count = _get_dynamic_price_info(raw_data)
  if price_by_count == nil then
    local current_price = tonumber(raw_data and raw_data.Price) or 0
    if 0 < current_price then
      max_count = math.min(max_count, math.floor(balance / current_price))
    end
  else
    local total_price = 0
    local affordable = 0
    for offset = 0, max_count - 1 do
      total_price = total_price + (price_by_count[start_sold_count + offset] or fallback_price)
      if balance < total_price then
        break
      end
      affordable = offset + 1
    end
    max_count = math.min(max_count, affordable)
  end
  return math.max(max_count, 1)
end

function tvshop_module:calc_total_buy_price(raw_data, buy_count)
  local count = math.max(math.floor(tonumber(buy_count) or 0), 0)
  local current_price = tonumber(raw_data and raw_data.Price) or 0
  if count <= 0 then
    return 0
  end
  local price_by_count, fallback_price, start_sold_count = _get_dynamic_price_info(raw_data)
  if price_by_count == nil then
    return current_price * count
  end
  local total_price = 0
  for offset = 0, count - 1 do
    total_price = total_price + (price_by_count[start_sold_count + offset] or fallback_price)
  end
  return total_price
end

function tvshop_module:route_detail_dialog(goods, page_context)
  if goods == nil then
    return
  end
  local item_use_cfg = ExcelDataUtil.get_value(typeof(BItemUseCfg), goods.ItemConfigId)
  local is_gift_box = item_use_cfg ~= nil and item_use_cfg.effecttype == "ITEM_USE_EFFECT_OPEN_RANDOM_BOX"
  if is_gift_box then
    local items = tvshop_module:_build_gift_items(goods.ItemConfigId)
    local item_cfg = item_module:get_cfg_by_id(goods.ItemConfigId)
    UIManagerInstance:open("UI/ConfirmView/CommonGiftDetailsDialog", {
      items = items,
      title = item_cfg and item_cfg.name or "",
      content_desc = UIUtil.get_text_by_id("TVShopping_gift_random_desc"),
      gift_item_id = goods.ItemConfigId,
      gift_item_num = 1,
      coin_id = goods.CostTokenId or 0,
      price = goods.Price or 0,
      is_obtained_func = function(config_id)
        return tvshop_module:_is_item_obtained(config_id)
      end,
      view_only = true
    })
  else
    UIManagerInstance:open("UI/Item/ItemInfoDialog", {
      cfg_id = goods.ItemConfigId
    })
  end
end

function tvshop_module:_build_gift_items(item_id)
  local box_cfg = ExcelDataUtil.get_value(typeof(BItemUseCfg), item_id)
  if box_cfg == nil then
    return {}
  end
  local effect_params = tonumber(box_cfg.effectparams)
  if not effect_params or effect_params <= 0 then
    return {}
  end
  local all_table = ExcelDataUtil.get_table(typeof(BRandomPoolCfg)) or {}
  local pool_list = all_table[effect_params]
  if is_null(pool_list) then
    return {}
  end
  local cfg_lst = list_to_table(pool_list)
  table.sort(cfg_lst, function(a, b)
    local ra = item_module:get_cfg_by_id(a.configid)
    local rb = item_module:get_cfg_by_id(b.configid)
    return (ra and ra.rank or 0) > (rb and rb.rank or 0)
  end)
  local result = {}
  for _, cfg in ipairs(cfg_lst) do
    table.insert(result, {
      config_id = cfg.configid,
      num = cfg.num
    })
  end
  return result
end

function tvshop_module:_is_item_obtained(item_id)
  if item_id == nil or item_id <= 0 then
    return false
  end
  return 0 < self:get_owned_count(item_id)
end

function tvshop_module:should_show_favor_btn(goods_id)
  local store_cfg = ExcelDataUtil.get_value(typeof(BStoreCfg), goods_id)
  if store_cfg == nil then
    return false
  end
  local ok, val = pcall(function()
    return store_cfg.isfavorshow
  end)
  if ok and val ~= nil then
    return val == 1
  end
  return false
end

function tvshop_module:tab_has_new_item(tab_type)
  local page_ids = tvshop_module:get_all_page_id(tab_type)
  for _, v in ipairs(page_ids) do
    if self:page_has_new_item(tab_type, v.id) then
      return true
    end
  end
  return false
end

function tvshop_module:main_tab_has_new_item(tab_type, main_tab_id)
  if main_tab_id == nil then
    return false
  end
  for _, sub_tab in ipairs(self:get_sub_tabs_by_main(main_tab_id)) do
    local page_id = self:find_page_id_by_type(tab_type, sub_tab.page_type, sub_tab.page_ids)
    if page_id == nil and self:is_main_tab_event(main_tab_id) then
      local _, cfg_page_id = self:get_event_page_store_group(main_tab_id)
      page_id = cfg_page_id
    end
    if page_id ~= nil and self:page_has_new_item(tab_type, page_id) then
      return true
    end
  end
  return false
end

function tvshop_module:page_has_new_item(tab_type, page_id)
  if self:show_tag_new(page_id) == false then
    return false
  end
  local page_data = tvshop_module:get_sub_page_data(tab_type, page_id)
  if page_data == nil or page_data.page == nil then
    return false
  end
  local goods = self:get_display_goods(page_id, self:get_main_tab_id_by_page_id(page_id), array_to_table(page_data.page.GoodList))
  local shop_data = CsShopModuleUtil.shopData
  for _, good in ipairs(goods) do
    if shop_data:IsTVShopGoodsNew(good) then
      return true
    end
  end
  return false
end

return tvshop_module
