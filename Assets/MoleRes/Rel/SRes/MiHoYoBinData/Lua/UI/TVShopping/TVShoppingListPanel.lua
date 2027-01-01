local M = G.Class("TVShoppingListPanel", G.UIPanel)
local base = G.UIPanel
local item_group_cls_name = "UI/TVShopping/TVShoppingListGroupPanel"
local FAVOR_INTRODUCTION_ID = 19

function M:init()
  base.init(self)
  self._need_refresh_time = false
  self._is_close = false
end

function M:on_create()
  base.on_create(self)
  self._tab_type = self:get_extra_data().tab_type
  self._page_id = self:get_extra_data().page_id
  self._load_proxy = self:get_extra_data().load_proxy
  self._back_last_panel = self:get_extra_data().back_last_panel
  UIUtil.set_active(self._obj_item_group, false)
  self._group_items = {}
  self._cur_select_item = nil
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self:apply_page_data()
end

function M:apply_page_data()
  local extra = self:get_extra_data() or {}
  self._tab_type = extra.tab_type
  self._page_id = extra.page_id
  self._main_tab_id = extra.main_tab_id
  self._locate_goods_id = extra.locate_goods_id
  self:_refresh_list(true)
end

function M:on_disable()
  base.on_disable(self)
  self._is_close = true
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self.next_refresh_second and self.next_refresh_second > 0 then
    self.next_refresh_second = self.next_refresh_second - deltaTime
  else
    self.next_refresh_second = CsUIUtil.SecondsToNext4AM()
  end
  if self._need_refresh_time then
    if self.next_refresh_second < 0 then
      self.next_refresh_second = 0
    end
    local hours = math.floor(self.next_refresh_second / 3600)
    local remainingSeconds = self.next_refresh_second % 3600
    local minutes = math.floor(remainingSeconds / 60)
    UIUtil.set_text_by_id(self._text_time, "TVShopping_time_refresh", hours, minutes)
  end
  if self._need_event_countdown then
    self._event_remain_seconds = (self._event_remain_seconds or 0) - deltaTime
    if 0 >= self._event_remain_seconds then
      self._event_remain_seconds = 0
      self._need_event_countdown = false
      EventCenter.Broadcast(EventID.UpdateTVShopping, "TVShopEventStateChanged")
    end
    self:_refresh_event_countdown_text()
  end
end

function M:_refresh_event_countdown_text()
  if is_null(self._text_time) then
    return
  end
  local secs = math.max(self._event_remain_seconds or 0, 0)
  if 86400 <= secs then
    local days = math.floor(secs / 86400)
    UIUtil.set_text_by_id(self._text_time, "TVShopping_Time_1", days)
  elseif 3600 <= secs then
    local hours = math.floor(secs / 3600)
    local minutes = math.floor(secs % 3600 / 60)
    UIUtil.set_text_by_id(self._text_time, "TVShopping_Time_2", hours, minutes)
  else
    local minutes = math.max(math.floor(secs / 60), 1)
    UIUtil.set_text_by_id(self._text_time, "TVShopping_Time_3", minutes)
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.UpdateTVShopping, pack(self, M._on_update_tvshopping))
  self:add_evt_listener(EventID.LuaChangePacket, pack(self, M._on_bag_change))
end

function M:_refresh_list(need_refresh_select)
  self._need_refresh_time = false
  self._need_event_countdown = false
  self.next_refresh_second = CsUIUtil.SecondsToNext4AM()
  local goods = {}
  if self._page_id == -1 then
    goods = tvshop_module:get_favorite_goods()
    self:_set_sub_notice_favor_mode()
  else
    local page_data = tvshop_module:get_sub_page_data(self._tab_type, self._page_id)
    goods = self:_get_page_goods(page_data)
    if page_data.page_type == "TV_SHOP_PAGE_DAILY" then
      self._need_refresh_time = true
      self:_set_sub_notice_normal_mode(true)
    else
      local main_tab_id = self._main_tab_id or tvshop_module:get_main_tab_id_by_page_id(self._page_id)
      if main_tab_id and tvshop_module:is_main_tab_event(main_tab_id) then
        self._event_remain_seconds = tvshop_module:get_main_tab_remain_seconds(main_tab_id)
        if self._event_remain_seconds > 0 then
          self._need_event_countdown = true
          self:_set_sub_notice_normal_mode(true)
          self:_refresh_event_countdown_text()
        else
          self:_set_sub_notice_normal_mode(false)
        end
      else
        self:_set_sub_notice_normal_mode(false)
      end
    end
  end
  local group_goods = self:_packet_goods(goods, self._page_id)
  if self._page_id == -1 then
    if #group_goods == 0 then
      table.insert(group_goods, {
        goods = goods or {}
      })
    end
    group_goods[1].title = UIUtil.get_text_by_id("TVShopping_FavorLimitShort", tvshop_module:get_favorite_count(), tvshop_module:get_favorite_limit())
    group_goods[1].introduction_id = FAVOR_INTRODUCTION_ID
  end
  local bg_style = self.holder and self.holder:get_bg_style() or 0
  for i, v in ipairs(group_goods) do
    if self._group_items[i] == nil then
      local obj = UIUtil.load_prefab_set_parent(self._obj_item_group, self._trans_content)
      self._group_items[i] = self:add_panel(item_group_cls_name, obj)
    end
    self._group_items[i]:set_active(true)
    self._group_items[i]:refresh(v, self._load_proxy, pack(self, M._select_item_callback), self._page_id, self._tab_type, bg_style)
  end
  for i = #group_goods + 1, #self._group_items do
    self._group_items[i]:set_active(false)
  end
  if need_refresh_select or self._page_id == -1 then
    if 0 < #group_goods then
      local target_item, pos
      local locate_goods_id = self._locate_goods_id
      self._locate_goods_id = nil
      if locate_goods_id then
        target_item = self:_find_item_in_groups(locate_goods_id)
        if target_item then
          pos = self:_calc_scroll_value_to_top(target_item)
        end
      end
      if target_item == nil then
        local last_selected_data = self.holder:get_page_last_selected(self._page_id)
        if last_selected_data then
          target_item = self:_find_item_in_groups(last_selected_data.GoodsId)
          if target_item then
            pos = self.holder:get_page_last_position(self._page_id)
          end
        end
      end
      if target_item == nil then
        target_item = self._group_items[1]:get_first()
        pos = 1
      end
      if target_item == nil or target_item._raw_data == nil then
        self:_select_item_callback(nil)
      else
        self._scroll_rect.verticalScrollbar.value = pos
        self:_select_item_callback(target_item, pos)
      end
    else
      self:_select_item_callback(nil)
    end
  else
    self:_select_item_callback(self._cur_select_item)
  end
end

function M:_find_item_in_groups(goods_id)
  for _, group in ipairs(self._group_items) do
    if group.is_active then
      local item = group:find_item(goods_id)
      if item and item.is_active then
        return item
      end
    end
  end
  return nil
end

function M:_calc_scroll_value_to_top(item)
  local content = self._trans_content
  local viewport = self._scroll_rect.viewport
  if item == nil or is_null(content) or is_null(viewport) or is_null(item.rect_trans) then
    return 1
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(content)
  local scrollable = content.rect.height - viewport.rect.height
  if scrollable <= 0 then
    return 1
  end
  local item_rect = item.rect_trans
  local pivot_y = content:InverseTransformPoint(item_rect.position).y
  local item_top = pivot_y + item_rect.rect.height * item_rect.pivot.y
  local offset = math.max(0, math.min(content.rect.yMax - item_top, scrollable))
  return 1 - offset / scrollable
end

function M:_packet_goods(goods, page_id)
  local good_group = {}
  local cfg = tvshop_module:get_page_cfg(page_id)
  if cfg and string.is_valid(cfg.pagetype) then
    local page_type = cfg.pagetype
    local all_tab_group_cfgs = tvshop_module:get_tab_group_cfgs()
    for _, group_cfg in ipairs(all_tab_group_cfgs) do
      if group_cfg and page_type == group_cfg.shoppage then
        local data = self:_build_packet_goods_data(goods, group_cfg)
        if data then
          table.insert(good_group, data)
        end
      end
    end
  end
  if #good_group == 0 and goods and 0 < #goods then
    table.insert(good_group, {goods = goods})
  end
  local main_tab_id = self._main_tab_id or tvshop_module:get_main_tab_id_by_page_id(page_id)
  if main_tab_id and tvshop_module:is_main_tab_event(main_tab_id) then
    local page_name = cfg and cfg.pagename or ""
    if page_name == nil or page_name == "" then
      page_name = UIUtil.get_text_by_id("tvshoppagecfg_pagename_" .. tostring(page_id))
    end
    if page_name ~= nil and page_name ~= "" and page_name ~= "tvshoppagecfg_pagename_" .. tostring(page_id) then
      for _, group in ipairs(good_group) do
        if group.cfg and string.is_valid(group.cfg.goodstag) then
          group.title = page_name
        end
      end
    end
  end
  return good_group
end

function M:_get_page_goods(page_data)
  local raw_goods = {}
  if page_data and page_data.page then
    raw_goods = array_to_table(page_data.page.GoodList)
  end
  local main_tab_id = self._main_tab_id or tvshop_module:get_main_tab_id_by_page_id(self._page_id)
  return tvshop_module:get_display_goods(self._page_id, main_tab_id, raw_goods)
end

function M:_build_packet_goods_data(goods, cfg)
  if not cfg then
    return nil
  end
  if cfg.goodsid == 0 and string.is_valid(cfg.goodstag) == false then
    if 0 < #goods then
      return {cfg = cfg, goods = goods}
    end
    return nil
  end
  local group_goods
  for i = #goods, 1, -1 do
    local good = goods[i]
    if cfg.goodsid ~= 0 and good.ItemConfigId == cfg.goodsid then
      group_goods = group_goods or {
        cfg = cfg,
        goods = {}
      }
      table.insert(group_goods.goods, 1, good)
      table.remove(goods, i)
    elseif string.is_valid(cfg.goodstag) and self:_goods_match_tag(good.ItemConfigId, cfg.goodstag) then
      group_goods = group_goods or {
        cfg = cfg,
        goods = {}
      }
      table.insert(group_goods.goods, 1, good)
      table.remove(goods, i)
    end
  end
  return group_goods
end

function M:_goods_match_tag(item_config_id, tag_str)
  if string.find(tag_str, ",") then
    for tag in string.gmatch(tag_str, "[^,]+") do
      if string.is_valid(tag) and TagUtil.config_has_tag_by_string(item_config_id, tag) then
        return true
      end
    end
    return false
  end
  return TagUtil.config_has_tag_by_string(item_config_id, tag_str)
end

function M:_select_item_callback(item, pos)
  if self._cur_select_item ~= nil then
    self._cur_select_item:set_select(false)
  end
  self._cur_select_item = item
  if item then
    local position = pos or self._scroll_rect.verticalScrollbar.value
    self._cur_select_item:set_select(true)
    self.holder:refresh_select(item._raw_data, item._tab_type, item._page_id, position)
  else
    self.holder:clear_select(self._page_id == -1)
  end
end

function M:_on_btn_back_click()
  self._back_last_panel()
end

function M:_on_update_tvshopping(evt_str)
  tvshop_module:invalidate_page_cache()
  if evt_str == "TVShopEventStateChanged" then
    self:_refresh_list(true)
    return
  end
  if evt_str == "TVShopGoodsNotify" then
    self:_refresh_list(true)
    return
  end
  if evt_str == "TVShopBuyRsp" then
    self:_refresh_visible_items()
    return
  end
  if evt_str == "TVShopFavoriteNotify" or evt_str == "TVShopGoodsDelta_FavoriteChange" or evt_str == "TVShopFavoriteGoodsRsp" then
    if self._page_id == -1 then
      self:_refresh_list(true)
    else
      self:_refresh_visible_items()
    end
    return
  end
  if evt_str == "TVShopGoodsDelta_Buy" or evt_str == "TVShopGoodsDelta_GoodsRead" then
    self:_refresh_visible_items()
  elseif evt_str == "TVShopGoodsDelta_DailyIncrementalRefresh" or evt_str == "TVShopGoodsDelta_TrackerUpdate" then
    self:_refresh_list(true)
  end
end

function M:_refresh_visible_items()
  if self._is_close then
    return
  end
  local fresh_map = self:_build_fresh_goods_map()
  for _, group in pairs(self._group_items) do
    if group.is_active then
      group:refresh_items_in_place(self._tab_type, self._page_id, fresh_map)
    end
  end
  if self._cur_select_item and self._cur_select_item.is_active then
    self._cur_select_item:set_select(true)
    self.holder:refresh_select(self._cur_select_item._raw_data, self._cur_select_item._tab_type, self._cur_select_item._page_id, self._scroll_rect.verticalScrollbar.value)
  end
end

function M:_build_fresh_goods_map()
  local goods
  if self._page_id == -1 then
    goods = tvshop_module:get_favorite_goods()
  else
    goods = self:_get_page_goods(tvshop_module:get_sub_page_data(self._tab_type, self._page_id))
  end
  local map = {}
  if goods then
    for _, g in ipairs(goods) do
      map[g.GoodsId] = g
    end
  end
  return map
end

function M:_on_bag_change(change_data)
  if self._is_close then
    return
  end
  for _, cls in pairs(self._group_items) do
    cls:refresh_tracking_point_state()
  end
end

function M:_content_size_fitter(num)
  local padding = self._grid_layout_group.padding
  local cell_size = self._grid_layout_group.cellSize
  local spacing = self._grid_layout_group.spacing
  local left = padding.left
  local right = padding.right
  local width = self._item_root_trans.rect.width
  local item_width = cell_size.x
  local item_height = cell_size.y
  local spacing_x = spacing.x
  local spacing_y = spacing.y
  local col = math.floor((width - left - right + spacing_x) / (item_width + spacing_x))
  local line = 1
  if col ~= 0 then
    line = math.ceil(num / col)
  end
  local content_height = line * (item_height + spacing_y) + spacing_y
  self._item_root_trans:SetSizeDeltaY(content_height)
end

function M:_set_sub_notice_normal_mode(show_time)
  if not is_null(self._ui_state_group_layout_sub_notice) then
    self._ui_state_group_layout_sub_notice:SetState(0)
  end
  if not is_null(self._text_time) then
    UIUtil.set_active(self._text_time, show_time)
  end
  if not is_null(self._trans_icon) then
    UIUtil.set_active(self._trans_icon, show_time)
  end
end

function M:_set_sub_notice_favor_mode()
  if not is_null(self._ui_state_group_layout_sub_notice) then
    self._ui_state_group_layout_sub_notice:SetState(1)
  end
  if not is_null(self._trans_icon) then
    UIUtil.set_active(self._trans_icon, false)
  end
  if not is_null(self._text_time) then
    UIUtil.set_active(self._text_time, false)
  end
end

return M
