local M = G.Class("TVShoppingMainPanel", G.UIPanel)
local base = G.UIPanel
local tab_cls_name = "UI/TVShopping/TVShoppingTab"
local top_tab_cls_name = "UI/TVShopping/TVShoppingTopTab"
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local FAV_BUBBLE_DURATION = 5

function M:init()
  base.init(self)
  self._tab_list = {}
  self._top_tab_toggles = {}
  self._top_tab_data = nil
  self._on_top_tab_click = nil
  self._fav_bubble_generation = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._show_panel = self:get_extra_data().show_panel
  self._tab_type = self:get_extra_data().tab_type
  self._load_proxy = self:get_extra_data().load_proxy
  self._cur_coin_id = VirtualItemType.VirtualItemNook
  self._coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item, {
    coin_id = self._cur_coin_id,
    auto_update = true
  })
  self:add_lua_listener(lua_event_module.event_type.on_tv_shopping_item_new_record, pack(self, M._on_tv_shopping_item_new_record))
end

function M:on_enable()
  base.on_enable(self)
  self._tab_type = self:get_extra_data().tab_type
  self:_hide_fav_bubble()
end

function M:on_disable()
  base.on_disable(self)
  self:_hide_fav_bubble()
end

function M:update_coin_by_main_tab(main_tab_id)
  local coin_id = tvshop_module:get_main_tab_token_id(main_tab_id)
  self._cur_main_tab_id = main_tab_id
  if self._cur_coin_id ~= coin_id then
    self._cur_coin_id = coin_id
    self._coin_view:set_data({coin_id = coin_id, auto_update = true})
  else
    self._coin_view:refresh()
  end
end

function M:register_events()
  self:add_evt_listener(EventID.UpdateTVShopping, pack(self, M._on_update_tvshopping))
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  if not_null(self._toggle_favorite) then
    self:bind_callback(self._toggle_favorite, pack(self, M._on_favorite_tog))
  end
  if not_null(self._btn_introduction) then
    self:bind_callback(self._btn_introduction, pack(self, M._on_click_introduction))
  end
end

function M:_on_favorite_tog(is_on)
  if is_on then
    local extra_data = {}
    extra_data.page_id = -1
    self:_change_panel(TVShoppingSubPanelType.ListPanel, extra_data)
    UIUtil.set_text_by_id(self._txt_page_title, "TVShopping_btn_6")
    self:_refresh_favor_limit_text()
    if not is_null(self._btn_introduction) then
      UIUtil.set_active(self._btn_introduction, false)
      self._cur_introduction_id = nil
    end
  end
end

function M:_on_update_tvshopping(evt_str)
  self._coin_view:refresh()
  if evt_str == "TVShopEventStateChanged" then
    self:_refresh_tab()
  end
  if evt_str == "TVShopGoodsNotify" or evt_str == "TVShopGoodsDelta_GoodsRead" or evt_str == "TVShopGoodsDelta_DailyIncrementalRefresh" then
    self:_refresh_tab_red_dot()
  end
  if evt_str == "TVShopFavoriteAddLocal" then
    local count = math.min(tvshop_module:get_favorite_count() + 1, tvshop_module:get_favorite_limit())
    self:_show_fav_bubble(count)
  elseif evt_str == "TVShopFavoriteNotify" and self._fav_bubble_timer ~= nil then
    self:_refresh_fav_bubble_text(tvshop_module:get_favorite_count())
  end
  if not is_null(self._toggle_favorite) and self._toggle_favorite.isOn then
    self:_refresh_favor_limit_text()
  end
end

function M:_refresh_tab(main_tab_id, prefer_page_id)
  main_tab_id = main_tab_id or self._cur_main_tab_id or 1
  local sub_tabs = tvshop_module:get_sub_tabs_by_main(main_tab_id)
  local valid_count = 0
  for i, v in ipairs(sub_tabs) do
    local server_page_id = tvshop_module:find_page_id_by_type(self._tab_type, v.page_type, v.page_ids)
    if server_page_id then
      valid_count = valid_count + 1
      if self._tab_list[valid_count] == nil then
        self._tab_list[valid_count] = self:add_panel(tab_cls_name, GameObject.Instantiate(self._tab_obj, self._trans_tog_parent), {
          binder = self.binder,
          load_proxy = self._load_proxy
        })
      end
      self._tab_list[valid_count]:set_active(true)
      self._tab_list[valid_count]:refresh_data(self._tab_type, v.page_type, server_page_id, pack(self, M._on_click_tab))
    end
  end
  for i = valid_count + 1, #self._tab_list do
    self._tab_list[i]:set_active(false)
  end
  if 0 < valid_count and self._tab_list[1] ~= nil then
    local select_idx = 1
    if prefer_page_id ~= nil then
      for i = 1, valid_count do
        if self._tab_list[i]:get_page_id() == prefer_page_id then
          select_idx = i
          break
        end
      end
    end
    for i = 1, #self._tab_list do
      self._tab_list[i]:set_toggle_ison_without_notify(false)
    end
    self._tab_list[select_idx]:set_toggle_ison(true)
    self:_on_click_tab(self._tab_list[select_idx]:get_page_id(), true)
  end
  self._toggle_favorite.transform:SetAsLastSibling()
end

function M:hide_level2_tabs()
  if not is_null(self._trans_tog_parent) then
    UIUtil.set_active(self._trans_tog_parent.gameObject, false)
  end
  if not is_null(self._toggle_favorite) then
    self._toggle_favorite:SetIsOnWithoutNotify(false)
    UIUtil.set_active(self._toggle_favorite.gameObject, false)
  end
  self:_hide_favor_info()
end

function M:show_level2_tabs(main_tab_id, prefer_page_id)
  self._cur_main_tab_id = main_tab_id
  if not is_null(self._trans_tog_parent) then
    UIUtil.set_active(self._trans_tog_parent.gameObject, true)
  end
  if not is_null(self._toggle_favorite) then
    UIUtil.set_active(self._toggle_favorite.gameObject, true)
  end
  self:_refresh_tab(main_tab_id, prefer_page_id)
end

function M:show_top_tabs(level1_tabs, on_click)
  if is_null(self._trans_top_tabs_root) or is_null(self._trans_tab_tog) then
    return
  end
  self._top_tab_data = level1_tabs
  self._on_top_tab_click = on_click
  UIUtil.set_active(self._trans_top_tabs_root.gameObject, true)
  for i, tab_data in ipairs(level1_tabs) do
    local top_tab = self._top_tab_toggles[i]
    if top_tab == nil then
      local tog_obj = GameObject.Instantiate(self._trans_tab_tog.gameObject, self._trans_top_tabs_root)
      top_tab = self:add_panel(top_tab_cls_name, tog_obj, {
        binder = self.binder
      })
      self._top_tab_toggles[i] = top_tab
    end
    top_tab:set_active(true)
    top_tab:refresh_data(self._tab_type, tab_data, function(clicked)
      if self._on_top_tab_click then
        self._on_top_tab_click(clicked)
      end
    end)
  end
  for i = #level1_tabs + 1, #self._top_tab_toggles do
    self._top_tab_toggles[i]:set_active(false)
  end
  UIUtil.set_active(self._trans_tab_tog.gameObject, false)
end

function M:hide_top_tabs()
  if not is_null(self._trans_top_tabs_root) then
    UIUtil.set_active(self._trans_top_tabs_root.gameObject, false)
  end
end

function M:select_top_tab(index)
  if self._top_tab_toggles[index] then
    self._top_tab_toggles[index]:set_toggle_ison(true)
  end
end

function M:refresh_introduction_btn_from_sub_tab(sub_tab_id)
  local intro_id = tvshop_module:get_sub_tab_introduction_id(sub_tab_id)
  if is_null(self._btn_introduction) then
    return
  end
  local show = intro_id ~= nil and 0 < intro_id
  UIUtil.set_active(self._btn_introduction, show)
  if show then
    self._cur_introduction_id = intro_id
  end
end

function M:_on_tv_shopping_item_new_record()
  self:_refresh_tab_red_dot()
end

function M:_refresh_tab_red_dot()
  for i = 1, #self._tab_list do
    self._tab_list[i]:refresh_red_dot()
  end
  for i = 1, #self._top_tab_toggles do
    if self._top_tab_toggles[i].is_active then
      self._top_tab_toggles[i]:refresh_red_dot()
    end
  end
end

function M:_on_click_tab(page_id, is_on)
  if self._show_panel == nil then
    return
  end
  if is_on then
    self._cur_page_id = page_id
    local extra_data = {
      page_id = page_id,
      main_tab_id = self._cur_main_tab_id
    }
    self:_change_panel(TVShoppingSubPanelType.ListPanel, extra_data)
    self:_hide_favor_info()
  end
  local page_cfg = tvshop_module:get_page_cfg(page_id)
  local page_type = page_cfg and page_cfg.pagetype or ""
  local sub_tab = self:_find_sub_tab_by_page_type(page_type)
  local name = sub_tab and sub_tab.page_name or page_cfg and page_cfg.pagename or ""
  UIUtil.set_text(self._txt_page_title, name)
  if sub_tab then
    self:refresh_introduction_btn_from_sub_tab(sub_tab.id)
  end
  self:_refresh_tab_red_dot()
end

function M:_find_sub_tab_by_page_type(page_type)
  if page_type == nil or page_type == "" then
    return nil
  end
  local sub_tabs = tvshop_module:get_sub_tabs_by_main(self._cur_main_tab_id or 1)
  for _, v in ipairs(sub_tabs) do
    if v.page_type == page_type then
      return v
    end
  end
  return nil
end

function M:_on_click_introduction()
  if self._cur_introduction_id ~= nil and self._cur_introduction_id > 0 then
    UIManagerInstance:open("UI/CommonUI/IntroductionDialog", self._cur_introduction_id)
  end
end

function M:_change_panel(panel_type, extra_data)
  if self._show_panel == nil then
    return
  end
  self._show_panel(panel_type, extra_data)
end

function M:show_info(panel_type, page_id)
end

function M:_hide_favor_info()
  if not is_null(self._txt_favor_limit) then
    UIUtil.set_active(self._txt_favor_limit, false)
  end
  if not is_null(self._txt_favor_empty) then
    UIUtil.set_active(self._txt_favor_empty, false)
  end
  if not is_null(self._trans_emptystate) then
    UIUtil.set_active(self._trans_emptystate, false)
  end
end

function M:_refresh_favor_limit_text()
end

function M:_show_fav_bubble(count)
  if is_null(self._obj_bag_type) or is_null(self._toggle_favorite) then
    return
  end
  if not self._toggle_favorite.gameObject.activeInHierarchy then
    return
  end
  local is_showing = self._fav_bubble_timer ~= nil and self._obj_bag_type.activeSelf
  self:_stop_fav_bubble_timer()
  self._fav_bubble_generation = self._fav_bubble_generation + 1
  local generation = self._fav_bubble_generation
  self:_refresh_fav_bubble_text(count)
  if not is_showing then
    UIUtil.set_active(self._obj_bag_type, false)
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if generation ~= self._fav_bubble_generation or self._fav_bubble_timer == nil or is_null(self._obj_bag_type) then
        return
      end
      UIUtil.set_active(self._obj_bag_type, true)
    end)
  end
  self._fav_bubble_timer = CsTimerManagerUtil.StartTimer(FAV_BUBBLE_DURATION, function()
    if generation ~= self._fav_bubble_generation then
      return
    end
    self._fav_bubble_timer = nil
    self:_hide_fav_bubble()
  end)
end

function M:_refresh_fav_bubble_text(count)
  if is_null(self._txt_fav_count) then
    return
  end
  UIUtil.set_text_by_id(self._txt_fav_count, "TVShopping_FavorLimitShort", count, tvshop_module:get_favorite_limit())
end

function M:_hide_fav_bubble()
  self._fav_bubble_generation = self._fav_bubble_generation + 1
  self:_stop_fav_bubble_timer()
  if not_null(self._obj_bag_type) then
    UIUtil.set_active(self._obj_bag_type, false)
  end
end

function M:_stop_fav_bubble_timer()
  if self._fav_bubble_timer == nil then
    return
  end
  CsTimerManagerUtil.StopTimer(self._fav_bubble_timer)
  self._fav_bubble_timer = nil
end

function M:set_favor_empty_visible(visible)
  if is_null(self._trans_emptystate) then
    return
  end
  UIUtil.set_active(self._trans_emptystate, visible)
end

return M
