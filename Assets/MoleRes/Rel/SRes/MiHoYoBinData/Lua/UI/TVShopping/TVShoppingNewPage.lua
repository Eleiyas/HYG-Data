local M = G.Class("TVShoppingNewPage", G.UIWindow)
local base = G.UIWindow
local STAR_ANCHOR_ITEM_ID = 30200
local STAR_ANCHOR_MAX_COUNT = 10

local function _is_star_anchor_at_limit(item_id)
  return item_id == STAR_ANCHOR_ITEM_ID and (CsPacketModuleUtil.GetItemNum(STAR_ANCHOR_ITEM_ID) or 0) >= STAR_ANCHOR_MAX_COUNT
end

local get_item_panel_cls = "UI/TVShopping/TVShoppingGetItemPanel"
local bg_color_tween_time = 0.5
local bg_stamp_fade_time = bg_color_tween_time * 0.5
local backdrop_color_props = {
  {key = "top", name = "_TopColor"},
  {
    key = "middle",
    name = "_MiddleColor"
  },
  {
    key = "bottom",
    name = "_BottomColor"
  }
}
local backdrop_stamp_tex_prop = "_AddTexture"
local backdrop_stamp_color_prop = "_AddColor"

local function tabs_signature(tabs)
  local parts = {}
  for _, t in ipairs(tabs) do
    parts[#parts + 1] = tostring(t.id)
  end
  return table.concat(parts, ",")
end

local function activity_time_signature()
  local parts = {}
  for main_tab_id, _ in pairs(tvshop_module:get_main_tab_cfgs()) do
    local activity_id = tvshop_module:get_main_tab_activity_id(main_tab_id)
    if 0 < activity_id then
      local data = activity_center_module:get_activity_by_id(activity_id)
      local start_time = data ~= nil and data.StartTimeUtcSec or 0
      local end_time = data ~= nil and data.EndTimeUtcSec or 0
      parts[#parts + 1] = tostring(activity_id) .. ":" .. tostring(start_time) .. ":" .. tostring(end_time)
    end
  end
  table.sort(parts)
  return table.concat(parts, ",")
end

local unavailable_ret_codes = {
  [RetCode.RetTvShopBuyGoodsExpired] = true,
  [RetCode.RetTvShopReqFixedGoodsMismatch] = true
}

local function lerp_vector(from, to, t)
  return Vector4(from.r + (to.r - from.r) * t, from.g + (to.g - from.g) * t, from.b + (to.b - from.b) * t, from.a + (to.a - from.a) * t)
end

local function read_backdrop_colors(mat)
  local colors = {}
  for _, prop in ipairs(backdrop_color_props) do
    local v = mat:GetVector(prop.name)
    colors[prop.key] = {
      r = v.x,
      g = v.y,
      b = v.z,
      a = v.w
    }
  end
  return colors
end

local function write_backdrop_colors(mat, colors)
  for _, prop in ipairs(backdrop_color_props) do
    local v = colors[prop.key]
    mat:SetVector(prop.name, Vector4(v.r, v.g, v.b, v.a))
  end
end

local function read_backdrop_stamp_alpha(mat)
  return mat:GetVector(backdrop_stamp_color_prop).w
end

local function write_backdrop_stamp_alpha(mat, alpha)
  local c = mat:GetVector(backdrop_stamp_color_prop)
  mat:SetVector(backdrop_stamp_color_prop, Vector4(c.x, c.y, c.z, alpha))
end

local item_type_state = {
  Normal = 0,
  Recipe = 4,
  Cookbook = 2,
  AppearanceCard = 3
}
TVShoppingSubPanelType = {MainPanel = 1, ListPanel = 2}
local sub_panel_class_name = {
  [TVShoppingSubPanelType.MainPanel] = {
    "UI/TVShopping/TVShoppingMainPanel",
    "_main_panel_obj"
  },
  [TVShoppingSubPanelType.ListPanel] = {
    "UI/TVShopping/TVShoppingListPanel",
    "_list_panel_obj"
  }
}
local SceneMode = {
  None = 0,
  Default = 1,
  Custom = 2
}
local BgStyle = {Light = 0, Dark = 1}
local ShopType = {
  Normal = 0,
  Advanced = 1,
  NormalWithEvent = 2
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/TVShopping/TVShoppingPage"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self._is_close = false
  self._main_panel = nil
  self._sub_panels = {}
  self._cur_sub_panel = nil
  self._last_sub_panel = {}
  self._page_last_selected = {}
  self._page_last_position = {}
  self._select_item_id = 0
  self._level1_tabs = {}
  self._level1_tabs_signature = nil
  self._activity_time_signature = nil
  self._cur_level1_id = nil
  self._scene_mode = SceneMode.None
  self._custom_scene_obj = nil
  self._custom_scene_path = nil
  self._scene_load_pending = false
  self._scene_switch_token = 0
  self._bg_release_settle_token = nil
  self._model_refresh_deferred = false
  self._in_ui_scene = false
  self._cur_bg_style = BgStyle.Light
  self._cur_shop_type = ShopType.Normal
  self._bg_color_tween = nil
  self._bg_stamp_tween = nil
  self._pending_bg_color_tab_id = nil
  self._pending_scene_switch_tab_id = nil
  self._bg_color_from = nil
  self._bg_stamp_from = nil
  self._pending_level1_refresh = false
  self._pending_goods_followup = false
  self._pending_open_request = false
  self._pending_locate_page_id = nil
  self._pending_locate_goods_id = nil
  self._locate_item_id = nil
  self._locate_main_tab_id = nil
  self._locate_await_authoritative = false
end

function M:on_create()
  base.on_create(self)
  self._main_panel = self:_init_sub_panel(TVShoppingSubPanelType.MainPanel, {
    show_panel = pack(self, M._show_panel),
    back_last_panel = pack(self, M._back_last_panel),
    tab_type = self:get_extra_data().tab_type,
    load_proxy = self:get_load_proxy()
  })
  self._main_panel:set_active(true)
  self:_add_btn_listener()
  self.get_item_panel = self:add_panel(get_item_panel_cls, self._get_item_panel)
  self._should_refresh_avatar = true
end

function M:on_enable()
  tvshop_module:invalidate_page_cache()
  CsShopModuleUtil.TVShopQuerySelfReq()
  if self._main_panel then
    self._main_panel:set_extra_data({
      show_panel = pack(self, M._show_panel),
      tab_type = self:get_extra_data().tab_type,
      load_proxy = self:get_load_proxy()
    })
  end
  base.on_enable(self)
  if self.showing_get_item_panel then
    self:_clear_get_item_panel()
  end
  self._is_close = false
  self._returning_to_star_explore = false
  local extra_data = self:get_extra_data()
  if extra_data and extra_data.from_star_explore then
    CsBlackScreenManagerUtil.HideBlackScreen(0.5)
  end
  if self._cart_list_panel ~= nil then
    UIUtil.set_active(self._cart_list_panel.game_obj, false)
  end
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
  self._should_refresh_avatar = true
  self:_resolve_open_request()
  self._pending_level1_refresh = false
  self._pending_goods_followup = false
  if self._scene_mode == SceneMode.Custom and is_null(self._custom_scene_obj) and not self._scene_load_pending then
    self._scene_mode = SceneMode.None
    self._custom_scene_path = nil
  end
  self:_refresh_level1_tabs()
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
  self:refresh_select(self.select_raw_data, self.select_tab_type, self.select_page_id)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._show_stock_refresh_countdown and self.select_raw_data ~= nil then
    self._stock_countdown_update_elapsed = (self._stock_countdown_update_elapsed or 0) + deltaTime
    if self._stock_countdown_update_elapsed >= 1 then
      self._stock_countdown_update_elapsed = 0
      self:_refresh_stock_refresh_countdown()
    end
  end
  if self._pending_open_seconds and 0 < self._pending_open_seconds then
    self._pending_open_seconds = self._pending_open_seconds - deltaTime
    if 0 >= self._pending_open_seconds then
      self._pending_open_seconds = nil
      EventCenter.Broadcast(EventID.UpdateTVShopping, "TVShopEventStateChanged")
    end
  end
  if self._pending_level1_refresh and UIManagerInstance:is_top(self.guid) then
    local need_goods_followup = self._pending_goods_followup
    self._pending_level1_refresh = false
    self._pending_goods_followup = false
    self:_refresh_level1_tabs()
    if need_goods_followup then
      self:_followup_goods_notify()
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  EventCenter.Broadcast(EventID.Performance.OnTVShoppingNewPageEnd, 0)
  for i, panel in pairs(self._sub_panels) do
    panel.is_active = false
  end
  self:_cleanup_scene()
  self._pending_level1_refresh = false
  self._pending_goods_followup = false
  self._pending_open_request = false
  self._pending_locate_page_id = nil
  self._pending_locate_goods_id = nil
  self._locate_item_id = nil
  self._locate_main_tab_id = nil
  self._locate_await_authoritative = false
  self._cur_level1_id = nil
  self._level1_tabs_signature = nil
  self._activity_time_signature = nil
  self._page_last_selected = {}
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.TVShoppingErrorCodeRet, pack(self, M._on_error_ret))
  self:add_evt_listener(EventID.UpdateTVShopping, pack(self, M._on_update_tvshopping_newpage))
  self:add_evt_listener(EventID.OnActivityListChanged, pack(self, M._on_activity_state_changed))
  self:add_evt_listener(EventID.OnActivityDataAdded, pack(self, M._on_activity_state_changed))
  self:add_evt_listener(EventID.OnActivityDataChanged, pack(self, M._on_activity_state_changed))
  self:add_evt_listener(EventID.OnActivityRemoved, pack(self, M._on_activity_state_changed))
end

function M:_on_activity_state_changed(activity_id)
  if activity_id ~= nil and activity_id ~= 0 and tvshop_module:get_main_tab_id_by_activity_id(activity_id) == nil then
    return
  end
  local next_tabs_signature = tabs_signature(tvshop_module:get_level1_tabs())
  if next_tabs_signature == self._level1_tabs_signature then
    local next_time_signature = activity_time_signature()
    if next_time_signature ~= self._activity_time_signature then
      self._activity_time_signature = next_time_signature
      EventCenter.Broadcast(EventID.UpdateTVShopping, "TVShopEventStateChanged")
    end
    return
  end
  self:_request_level1_refresh()
end

function M:_is_covered_by_dialog()
  return not UIManagerInstance:is_top(self.guid)
end

function M:_request_level1_refresh(need_goods_followup)
  if self:_is_covered_by_dialog() then
    self._pending_level1_refresh = true
    if need_goods_followup then
      self._pending_goods_followup = true
    end
    return
  end
  self:_refresh_level1_tabs()
  if need_goods_followup then
    self:_followup_goods_notify()
  end
end

function M:_followup_goods_notify()
  local current_tab = self:_find_level1_tab(self._cur_level1_id)
  if current_tab ~= nil and current_tab.is_event then
    local server_page_id = self:_find_level1_event_page(current_tab.id)
    if server_page_id ~= nil then
      self:_on_level1_event_selected(current_tab)
    else
      self:_select_first_regular_tab()
    end
  end
end

function M:_on_update_tvshopping_newpage(evt_str)
  if evt_str == "TVShopEventStateChanged" then
    self:_request_level1_refresh()
  elseif evt_str == "TVShopGoodsNotify" then
    tvshop_module:invalidate_page_cache()
    self:_retry_locate_target()
    self:_request_level1_refresh(true)
  elseif evt_str == "TVShopFavoriteNotify" or evt_str == "TVShopGoodsDelta_FavoriteChange" or evt_str == "TVShopFavoriteGoodsRsp" then
    self:_refresh_like_state()
  end
end

function M:_refresh_like_state()
  if self.select_raw_data == nil then
    return
  end
  local show_like = tvshop_module:show_btn_like(self.select_tab_type, self.select_page_id)
  if show_like then
    local is_fav = self.select_raw_data.IsFavorite or false
    self._tog_like:SetIsOnWithoutNotify(is_fav)
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_close_btn(self._btn_close)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_buy, pack(self, M._on_click_btn_buy))
  if not_null(self._btn_buy_light) then
    self:bind_callback(self._btn_buy_light, pack(self, M._on_click_btn_buy))
  end
  self:bind_callback(self._tog_like, pack(self, M._on_tog_like_changed))
  self:bind_callback(self._btn_gacha_detail, pack(self, M._on_gacha_detail_btn))
  self:bind_callback(self._btn_show_info, function()
    if self.select_raw_data then
      tvshop_module:route_detail_dialog(self.select_raw_data)
    else
      item_module:open_item_info_dialog(self._select_item_id, 0)
    end
  end)
  self.binder:BindViewCallback(self._3d_model_touch, EventTriggerType.PointerDown, pack(self, M._on_pointer_down))
  self.binder:BindViewCallback(self._3d_model_touch, EventTriggerType.PointerUp, pack(self, M._on_pointer_up))
  self.binder:BindViewCallback(self._3d_model_touch, EventTriggerType.Drag, pack(self, M._on_drag))
end

function M:_on_gacha_detail_btn()
  local data = {
    box_id = self.select_raw_data.ItemConfigId
  }
  UIManagerInstance:open("UI/GachaGiftBox/GachaGiftBoxDialog", data)
end

function M:_on_click_btn_buy()
  if self.select_raw_data then
    if self:_check_purchase_blocked() then
      return
    end
    local raw_data = self.select_raw_data
    if _is_star_anchor_at_limit(raw_data.ItemConfigId) then
      UIUtil.show_tips_by_text_id("TVShopping_StarAnchor_LimitTip")
      return
    end
    local main_tab_id = self._cur_main_tab_id or 1
    local token_id = tvshop_module:get_main_tab_token_id(main_tab_id)
    local remain_coin = CsPacketModuleUtil.GetCoinCountById(token_id)
    if remain_coin < raw_data.Price then
      UIUtil.show_tips_by_text_id("TVShopping_no_money_tip")
      return
    end
    local max_num = tvshop_module:calc_max_buy_count(raw_data, remain_coin)
    local page_id = self.select_page_id
    local item_id = raw_data.ItemConfigId
    local show_limit = tvshop_module:should_show_limit_count(raw_data.GoodsId)
    local remain_count = show_limit and tvshop_module:get_remaining_purchase_count(raw_data) or nil
    local buy_main_tab_id = main_tab_id
    UIManagerInstance:open("UI/ConfirmView/CommonConfirmBuyItemDialog", {
      cfg_id = item_id,
      have_num = tvshop_module:get_owned_count(item_id),
      unit_price = raw_data.Price,
      max_num = max_num,
      remain_count = remain_count,
      limit_tip = tvshop_module:get_stock_limit_text(raw_data),
      coin_id = token_id,
      total_price_func = function(count)
        return tvshop_module:calc_total_buy_price(raw_data, count)
      end,
      buy_callback = function(count)
        if tvshop_module:try_block_tv_shop_with_tip() then
          return false
        end
        if buy_main_tab_id and tvshop_module:is_purchase_blocked_by_time_main(buy_main_tab_id) then
          UIUtil.show_tips_by_text_id("TVShopping_ExpireTip")
          EventCenter.Broadcast(EventID.UpdateTVShopping, "TVShopEventStateChanged")
          return
        end
        InputManagerIns:lock_input(input_lock_from.Common)
        CsShopModuleUtil.TVShopBuyReq(raw_data.GoodsId, count, function(rsp)
          InputManagerIns:unlock_input(input_lock_from.Common)
          if rsp and rsp.Retcode == 0 then
            self:_on_buy_end(true, item_id, count)
          end
        end)
      end
    })
  end
end

function M:_check_purchase_blocked()
  if tvshop_module:try_block_tv_shop_with_tip() then
    return true
  end
  local main_tab_id = self._cur_main_tab_id
  if main_tab_id and tvshop_module:is_purchase_blocked_by_time_main(main_tab_id) then
    UIUtil.show_tips_by_text_id("TVShopping_ExpireTip")
    self:_on_event_expired()
    return true
  end
  return false
end

function M:_on_event_expired()
  EventCenter.Broadcast(EventID.UpdateTVShopping, "TVShopEventStateChanged")
end

function M:_on_buy_end(succeed, item_id, count)
  if succeed then
    if self.select_page_id == 1 then
      self:clear_page_last_selected(1)
    end
    tvshop_module:invalidate_page_cache()
    self:refresh_select(self.select_raw_data, self.select_tab_type, self.select_page_id)
    EventCenter.Broadcast(EventID.UpdateTVShopping, "TVShopGoodsDelta_Buy")
    if item_module:is_clothing(item_id) and item_module:is_eyes(item_id) == false and item_module:is_hair(item_id) == false then
      UIUtil.set_active(self._canvas_group, false)
      self.get_item_panel:set_active(true)
      self.get_item_panel:refresh(item_id)
      self.showing_get_item_panel = true
    else
      common_ui_module:show_reward_dialog(nil, nil, {
        {id = item_id, num = count}
      })
    end
  end
end

function M:on_get_item_panel_close()
  self:_clear_get_item_panel()
  self:refresh_select(self.select_raw_data, self.select_tab_type, self.select_page_id)
end

function M:clear_on_relogin()
  if self.showing_get_item_panel then
    self:_clear_get_item_panel()
  end
end

function M:on_level_destroy()
  base.on_level_destroy(self)
  if self.showing_get_item_panel then
    self:_clear_get_item_panel()
  end
end

function M:_clear_get_item_panel()
  self.get_item_panel:set_active(false)
  UIUtil.set_active(self._canvas_group, true)
  ModelPreviewManagerIns:hide()
  self.showing_get_item_panel = false
end

function M:_on_tog_like_changed(is_on)
  if self.select_raw_data == nil then
    return
  end
  if tvshop_module:try_block_tv_shop_with_tip() then
    self._tog_like:SetIsOnWithoutNotify(not is_on)
    return
  end
  local add = is_on
  if add and tvshop_module:is_favorite_full() then
    UIUtil.show_tips_by_text_id("TVShopping_tips_error_9708")
    self._tog_like:SetIsOnWithoutNotify(false)
    return
  end
  if not add and self.select_page_id == -1 then
    self:clear_page_last_selected(-1)
  end
  CsShopModuleUtil.shopData:MarkTVShopGoodsFavoriteLocal(self.select_raw_data.GoodsId, add)
  CsShopModuleUtil.TVShopFavoriteOperateReq(self.select_raw_data.GoodsId, add)
  if add then
    EventCenter.Broadcast(EventID.UpdateTVShopping, "TVShopFavoriteAddLocal")
  else
    UIUtil.show_tips_by_text_id("TVShopping_FavorRemoveTip")
  end
end

function M:handle_back(action)
  base.handle_back(self, action)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  ModelPreviewManagerIns:destroy_avatar_model()
  self:close_self()
end

function M:_from_star_explore()
  local extra_data = self:get_extra_data()
  return extra_data ~= nil and extra_data.from_star_explore
end

function M:close_self()
  if self:_try_return_to_star_explore() then
    return
  end
  base.close_self(self)
end

function M:_try_return_to_star_explore()
  if not self:_from_star_explore() then
    return false
  end
  if self._returning_to_star_explore then
    return true
  end
  self._returning_to_star_explore = true
  local selected_layer_id = self:get_extra_data().selected_layer_id or 0
  local selected_npc_ids = self:get_extra_data().selected_npc_ids
  CsBlackScreenManagerUtil.ShowBlackScreen(0.15, Color.black, function()
    base.close_self(self)
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      UIManagerInstance:open("UI/StarExplore/StarExplorePage", {selected_layer_id = selected_layer_id, selected_npc_ids = selected_npc_ids})
      CsBlackScreenManagerUtil.HideBlackScreen(0.25, function()
        CsSettingManagerUtil.EnableSphereLand = false
      end, 1)
    end)
  end)
  return true
end

function M:_on_click_cart(is_on)
  if self._cart_list_panel == nil then
    self._cart_list_panel = self:_init_sub_panel(TVShoppingSubPanelType.CartListPanel, {
      show_panel = pack(self, M._show_panel),
      back_last_panel = pack(self, M._back_last_panel),
      tab_type = self:get_extra_data().tab_type,
      load_proxy = self:get_load_proxy(),
      cart_toggle = self._cart_toggle
    })
  else
    self._cart_list_panel:set_extra_data({
      show_panel = pack(self, M._show_panel),
      tab_type = self:get_extra_data().tab_type,
      load_proxy = self:get_load_proxy(),
      cart_toggle = self._cart_toggle
    })
  end
  self._cart_list_panel:set_active(is_on)
end

function M:_get_regular_main_tab_id()
  for _, tab_data in ipairs(tvshop_module:get_level1_tabs()) do
    if not tab_data.is_event then
      return tab_data.id
    end
  end
  return nil
end

function M:_resolve_open_request()
  local extra_data = self:get_extra_data() or {}
  local activity_id = extra_data.activity_id
  local main_tab_id = extra_data.main_tab_id or tvshop_module:get_main_tab_id_by_activity_id(activity_id)
  self._pending_main_tab_id = main_tab_id
  self._pending_open_request = extra_data.main_tab_id ~= nil or activity_id ~= nil and activity_id ~= 0
  self._pending_locate_page_id = nil
  self._pending_locate_goods_id = nil
  self._locate_item_id = extra_data.item_id ~= 0 and extra_data.item_id or nil
  self._locate_main_tab_id = main_tab_id or self:_get_regular_main_tab_id()
  self._locate_await_authoritative = self._locate_item_id ~= nil
  self:_try_resolve_locate_target()
end

function M:_try_resolve_locate_target()
  if self._locate_item_id == nil then
    return
  end
  local page_id, goods_id = tvshop_module:find_goods_location(self:get_extra_data().tab_type, self._locate_main_tab_id, self._locate_item_id)
  if goods_id == nil then
    return
  end
  self._pending_locate_page_id = page_id
  self._pending_locate_goods_id = goods_id
  if self._pending_main_tab_id == nil then
    self._pending_main_tab_id = self._locate_main_tab_id
    self._pending_open_request = true
  end
end

function M:_retry_locate_target()
  if not self._locate_await_authoritative then
    return
  end
  self._locate_await_authoritative = false
  self._pending_locate_page_id = nil
  self._pending_locate_goods_id = nil
  self:_try_resolve_locate_target()
  self._locate_item_id = nil
end

function M:_refresh_level1_tabs()
  local requested_main_tab_id = self._pending_main_tab_id
  local had_open_request = self._pending_open_request
  self._pending_main_tab_id = nil
  self._pending_open_request = false
  local current_main_tab_id = self._cur_level1_id
  local has_events = tvshop_module:has_active_events()
  local level1_tabs = tvshop_module:get_level1_tabs()
  self._level1_tab_data = level1_tabs
  self._level1_tabs_signature = tabs_signature(level1_tabs)
  self._activity_time_signature = activity_time_signature()
  self:_schedule_pending_open()
  
  local function find_regular()
    for _, t in ipairs(level1_tabs) do
      if not t.is_event then
        return t
      end
    end
    return nil
  end
  
  if not has_events then
    if self._main_panel then
      self._main_panel:hide_top_tabs()
    end
    local regular = find_regular()
    if regular then
      self._cur_level1_id = regular.id
      self:_on_level1_regular_selected(regular)
    end
    return
  end
  if self._main_panel then
    self._main_panel:show_top_tabs(level1_tabs, pack(self, M._on_level1_tab_toggle))
    local first_event_idx, first_regular_idx, requested_idx, current_idx
    for i, t in ipairs(level1_tabs) do
      if first_event_idx == nil and t.is_event then
        first_event_idx = i
      end
      if first_regular_idx == nil and not t.is_event then
        first_regular_idx = i
      end
      if requested_main_tab_id ~= nil and t.id == requested_main_tab_id then
        requested_idx = i
      end
      if current_main_tab_id ~= nil and t.id == current_main_tab_id then
        current_idx = i
      end
    end
    local select_idx = requested_idx
    if select_idx == nil and had_open_request then
      select_idx = first_regular_idx
    end
    if select_idx == nil and current_main_tab_id ~= nil then
      select_idx = current_idx or first_regular_idx
    end
    select_idx = select_idx or first_event_idx or first_regular_idx or 1
    self._main_panel:select_top_tab(select_idx)
    local target = level1_tabs[select_idx]
    if target and (self._cur_level1_id ~= target.id or self._pending_locate_goods_id ~= nil) then
      self:_on_level1_tab_click(target)
    elseif target then
      if target.is_event then
        self._main_panel:hide_level2_tabs()
        self:_apply_shop_type(ShopType.Advanced)
      else
        self:_apply_shop_type(ShopType.NormalWithEvent)
      end
    end
  end
end

function M:_find_level1_tab(main_tab_id)
  if main_tab_id == nil then
    return nil
  end
  for _, tab_data in ipairs(self._level1_tab_data or {}) do
    if tab_data.id == main_tab_id then
      return tab_data
    end
  end
  return nil
end

function M:_select_first_regular_tab()
  for index, tab_data in ipairs(self._level1_tab_data or {}) do
    if not tab_data.is_event then
      if self._main_panel then
        self._main_panel:select_top_tab(index)
      end
      if self._cur_level1_id ~= tab_data.id then
        self:_on_level1_tab_click(tab_data)
      end
      return true
    end
  end
  return false
end

function M:_find_level1_event_page(main_tab_id)
  local sub_tabs = tvshop_module:get_sub_tabs_by_main(main_tab_id)
  if #sub_tabs == 0 then
    return nil, sub_tabs
  end
  local first_sub = sub_tabs[1]
  local tab_type = self:get_extra_data().tab_type
  local server_page_id = tvshop_module:find_page_id_by_type(tab_type, first_sub.page_type, first_sub.page_ids)
  if server_page_id == nil then
    local _, cfg_page_id = tvshop_module:get_event_page_store_group(main_tab_id)
    server_page_id = cfg_page_id
  end
  return server_page_id, sub_tabs
end

function M:_schedule_pending_open()
  self._pending_open_seconds = nil
  local cfgs = tvshop_module:get_main_tab_cfgs()
  local min_seconds
  for id, _ in pairs(cfgs) do
    local secs = tvshop_module:get_main_tab_pending_open_seconds(id)
    if 0 < secs and (min_seconds == nil or min_seconds > secs) then
      min_seconds = secs
    end
  end
  self._pending_open_seconds = min_seconds
end

function M:_on_level1_tab_toggle(tab_data)
  if tab_data == nil then
    return
  end
  if self._cur_level1_id == tab_data.id then
    return
  end
  self:_on_level1_tab_click(tab_data)
end

function M:_on_level1_tab_click(tab_data)
  if tab_data == nil then
    return
  end
  self._cur_level1_id = tab_data.id
  self._cur_main_tab_id = tab_data.id
  if tab_data.is_event then
    self:_on_level1_event_selected(tab_data)
  else
    self:_on_level1_regular_selected(tab_data)
  end
end

function M:_on_level1_event_selected(tab_data)
  local main_tab_id = tab_data.id
  self:_switch_scene_and_bg_color(main_tab_id)
  if self._main_panel then
    self._main_panel:set_active(true)
    self._main_panel:hide_level2_tabs()
    self._main_panel:update_coin_by_main_tab(main_tab_id)
  end
  local server_page_id, sub_tabs = self:_find_level1_event_page(main_tab_id)
  if server_page_id then
    local extra_data = {page_id = server_page_id, main_tab_id = main_tab_id}
    self:_show_panel(TVShoppingSubPanelType.ListPanel, extra_data)
  end
  if not is_null(self._name_group_obj) then
    UIUtil.set_active(self._name_group_obj, true)
  end
  if not is_null(self._txt_page_title) then
    UIUtil.set_text(self._txt_page_title, tab_data.name)
  end
  if self._main_panel and 0 < #sub_tabs then
    self._main_panel:refresh_introduction_btn_from_sub_tab(sub_tabs[1].id)
  end
  self:_apply_bg_style_from_config(main_tab_id)
  self:_apply_shop_type(ShopType.Advanced)
  self:_flush_deferred_model_refresh()
end

function M:_on_level1_regular_selected(tab_data)
  local main_tab_id = tab_data and tab_data.id or 1
  self._cur_main_tab_id = main_tab_id
  self:_switch_scene_and_bg_color(main_tab_id)
  if self._main_panel then
    self._main_panel:set_active(true)
    self._main_panel:show_level2_tabs(main_tab_id, self._pending_locate_page_id)
    self._main_panel:update_coin_by_main_tab(main_tab_id)
  end
  self:_apply_bg_style_from_config(main_tab_id)
  local shop_type = tvshop_module:has_active_events() and ShopType.NormalWithEvent or ShopType.Normal
  self:_apply_shop_type(shop_type)
  self:_flush_deferred_model_refresh()
end

function M:_apply_bg_style(bg_style)
  self._cur_bg_style = bg_style
  if not_null(self._ui_state_group_state_bg_style) then
    self._ui_state_group_state_bg_style:SetState(bg_style)
  end
end

function M:_apply_bg_style_from_config(main_tab_id)
  local ui_type = tvshop_module:get_main_tab_ui_type(main_tab_id)
  local style = ui_type == 1 and BgStyle.Dark or BgStyle.Light
  self:_apply_bg_style(style)
end

function M:_get_backdrop_material()
  if is_null(self._custom_scene_obj) then
    return nil
  end
  local scene_binder = UIUtil.get_mono_binder_field(self._custom_scene_obj)
  local renderer = scene_binder._mesh_backdrop
  if is_null(renderer) then
    return nil
  end
  local mat = renderer.material
  if is_null(mat) or not mat:HasProperty(backdrop_color_props[1].name) then
    return nil
  end
  return mat
end

function M:_capture_backdrop_color()
  local mat = self:_get_backdrop_material()
  if mat == nil then
    return nil
  end
  return read_backdrop_colors(mat)
end

function M:_set_backdrop_color(main_tab_id, duration, from_colors)
  self:_kill_bg_color_tween()
  local target_colors = tvshop_module:get_main_tab_bg_colors(main_tab_id)
  if target_colors == nil then
    return
  end
  local mat = self:_get_backdrop_material()
  if mat == nil then
    return
  end
  if duration <= 0 then
    write_backdrop_colors(mat, target_colors)
    return
  end
  local start_colors = from_colors or read_backdrop_colors(mat)
  write_backdrop_colors(mat, start_colors)
  self._bg_color_tween = UIUtil.dt_to_anim(0, 1, duration, function(t)
    if is_null(mat) then
      return
    end
    for _, prop in ipairs(backdrop_color_props) do
      mat:SetVector(prop.name, lerp_vector(start_colors[prop.key], target_colors[prop.key], t))
    end
  end, function()
    self._bg_color_tween = nil
  end)
end

function M:_get_backdrop_stamp_material()
  local mat = self:_get_backdrop_material()
  if mat == nil or not mat:HasProperty(backdrop_stamp_color_prop) then
    return nil
  end
  return mat
end

function M:_capture_backdrop_stamp()
  local mat = self:_get_backdrop_stamp_material()
  if mat == nil then
    return nil
  end
  return {
    texture = mat:GetTexture(backdrop_stamp_tex_prop),
    alpha = read_backdrop_stamp_alpha(mat)
  }
end

function M:_get_stamp_texture(main_tab_id)
  local stamp_path = tvshop_module:get_main_tab_stamp_path(main_tab_id)
  if stamp_path == nil then
    return nil
  end
  local sprite = UIUtil.get_sprite(stamp_path, self:get_load_proxy())
  if is_null(sprite) then
    return nil
  end
  return sprite.texture
end

function M:_set_backdrop_stamp(main_tab_id, duration, from_stamp)
  self:_kill_bg_stamp_tween()
  local mat = self:_get_backdrop_stamp_material()
  if mat == nil then
    return
  end
  local target_texture = self:_get_stamp_texture(main_tab_id)
  local target_alpha = is_null(target_texture) and 0 or 1
  if duration <= 0 then
    mat:SetTexture(backdrop_stamp_tex_prop, target_texture)
    write_backdrop_stamp_alpha(mat, target_alpha)
    return
  end
  local start_texture, start_alpha
  if from_stamp ~= nil then
    start_texture = from_stamp.texture
    start_alpha = from_stamp.alpha
  else
    start_texture = mat:GetTexture(backdrop_stamp_tex_prop)
    start_alpha = read_backdrop_stamp_alpha(mat)
  end
  mat:SetTexture(backdrop_stamp_tex_prop, start_texture)
  write_backdrop_stamp_alpha(mat, start_alpha)
  
  local function tween_alpha(from_alpha, to_alpha, dur, on_done)
    self._bg_stamp_tween = UIUtil.dt_to_anim(from_alpha, to_alpha, dur, function(a)
      if is_null(mat) then
        return
      end
      write_backdrop_stamp_alpha(mat, a)
    end, function()
      self._bg_stamp_tween = nil
      if on_done ~= nil then
        on_done()
      end
    end)
  end
  
  local half = duration * 0.5
  if is_null(start_texture) or start_alpha <= 0 then
    mat:SetTexture(backdrop_stamp_tex_prop, target_texture)
    write_backdrop_stamp_alpha(mat, 0)
    if 0 < target_alpha then
      tween_alpha(0, target_alpha, half)
    end
    return
  end
  if start_texture == target_texture then
    tween_alpha(start_alpha, target_alpha, duration)
    return
  end
  tween_alpha(start_alpha, 0, half, function()
    if is_null(mat) then
      return
    end
    mat:SetTexture(backdrop_stamp_tex_prop, target_texture)
    if target_alpha <= 0 then
      return
    end
    tween_alpha(0, target_alpha, half)
  end)
end

function M:_fade_out_backdrop_stamp(duration, on_done)
  self:_kill_bg_stamp_tween()
  local mat = self:_get_backdrop_stamp_material()
  if mat == nil then
    if on_done ~= nil then
      on_done()
    end
    return
  end
  self._bg_stamp_tween = UIUtil.dt_to_anim(read_backdrop_stamp_alpha(mat), 0, duration, function(a)
    if is_null(mat) then
      return
    end
    write_backdrop_stamp_alpha(mat, a)
  end, function()
    self._bg_stamp_tween = nil
    if on_done ~= nil then
      on_done()
    end
  end)
end

function M:_need_stamp_fade_out_before_switch(main_tab_id)
  if self._scene_mode ~= SceneMode.Custom or is_null(self._custom_scene_obj) then
    return false
  end
  if tvshop_module:get_main_tab_scene_path(main_tab_id) == self._custom_scene_path then
    return false
  end
  local stamp = self:_capture_backdrop_stamp()
  if stamp == nil or is_null(stamp.texture) or stamp.alpha <= 0 then
    return false
  end
  return stamp.texture ~= self:_get_stamp_texture(main_tab_id)
end

function M:_kill_bg_stamp_tween()
  if self._bg_stamp_tween ~= nil then
    self._bg_stamp_tween:Kill()
    self._bg_stamp_tween = nil
  end
end

function M:_switch_scene_and_bg_color(main_tab_id)
  if self:_need_stamp_fade_out_before_switch(main_tab_id) then
    self._pending_scene_switch_tab_id = main_tab_id
    self:_fade_out_backdrop_stamp(bg_stamp_fade_time, function()
      if self._pending_scene_switch_tab_id ~= main_tab_id then
        return
      end
      self._pending_scene_switch_tab_id = nil
      self:_do_switch_scene_and_bg_color(main_tab_id)
      self:_flush_deferred_model_refresh()
    end)
    return
  end
  self._pending_scene_switch_tab_id = nil
  self:_do_switch_scene_and_bg_color(main_tab_id)
end

function M:_is_model_display_blocked()
  return self._scene_load_pending or self._pending_scene_switch_tab_id ~= nil or self._bg_release_settle_token ~= nil
end

function M:_flush_deferred_model_refresh()
  if not self._model_refresh_deferred or self:_is_model_display_blocked() then
    return
  end
  self._model_refresh_deferred = false
  if self.select_raw_data == nil then
    return
  end
  self:refresh_select(self.select_raw_data, self.select_tab_type, self.select_page_id)
end

function M:_do_switch_scene_and_bg_color(main_tab_id)
  self:_kill_bg_color_tween()
  self:_kill_bg_stamp_tween()
  self._bg_color_from = self:_capture_backdrop_color()
  self._bg_stamp_from = self:_capture_backdrop_stamp()
  self._pending_bg_color_tab_id = main_tab_id
  local scene_reloading = self:_try_switch_scene(main_tab_id)
  if scene_reloading or self._pending_bg_color_tab_id == nil then
    return
  end
  self._pending_bg_color_tab_id = nil
  self._bg_color_from = nil
  self._bg_stamp_from = nil
  self:_set_backdrop_color(main_tab_id, bg_color_tween_time)
  self:_set_backdrop_stamp(main_tab_id, bg_color_tween_time)
end

function M:_consume_pending_bg_color()
  local main_tab_id = self._pending_bg_color_tab_id
  local from_colors = self._bg_color_from
  local from_stamp = self._bg_stamp_from
  self._pending_bg_color_tab_id = nil
  self._bg_color_from = nil
  self._bg_stamp_from = nil
  if main_tab_id == nil then
    return
  end
  self:_set_backdrop_color(main_tab_id, from_colors and bg_color_tween_time or 0, from_colors)
  self:_set_backdrop_stamp(main_tab_id, from_stamp and bg_color_tween_time or 0, from_stamp)
end

function M:_kill_bg_color_tween()
  if self._bg_color_tween ~= nil then
    self._bg_color_tween:Kill()
    self._bg_color_tween = nil
  end
end

function M:_set_buy_btn_state(interactable, text_id)
  if not_null(self._btn_buy) then
    self._btn_buy.interactable = interactable
  end
  if not_null(self._btn_buy_light) then
    self._btn_buy_light.interactable = interactable
  end
  if text_id then
    if not is_null(self._txt_btn_buy) then
      UIUtil.set_text_by_id(self._txt_btn_buy, text_id)
    end
    if not is_null(self._txt_btn_buy_light) then
      UIUtil.set_text_by_id(self._txt_btn_buy_light, text_id)
    end
  end
end

function M:_apply_shop_type(shop_type)
  self._cur_shop_type = shop_type
  if not_null(self._ui_state_group_state_shop_type) then
    self._ui_state_group_state_shop_type:SetState(shop_type)
  end
end

function M:get_bg_style()
  return self._cur_bg_style
end

function M:_enter_custom_ui_scene(go)
  self:_exit_custom_ui_scene()
  self._custom_scene_obj = go
  CsUISceneManagerUtil.EnterUIScene(go, "")
  self._in_ui_scene = true
end

function M:_exit_custom_ui_scene()
  if not self._in_ui_scene then
    return
  end
  self._in_ui_scene = false
  CsUISceneManagerUtil.ExitUIScene()
end

function M:_release_screen()
  local had_custom_scene = not is_null(self._custom_scene_obj)
  self:_unload_custom_scene()
  if had_custom_scene then
    return false
  end
  if BGSceneManagerIns:is_shown() then
    BGSceneManagerIns:hide()
    return true
  end
  return false
end

function M:_try_switch_scene(main_tab_id)
  local scene_path = tvshop_module:get_main_tab_scene_path(main_tab_id)
  local is_custom = scene_path ~= nil and scene_path ~= "" and scene_path ~= tvshop_module.DefaultScenePath
  local target_mode = is_custom and SceneMode.Custom or SceneMode.Default
  local same_target = target_mode == self._scene_mode and scene_path == self._custom_scene_path
  if same_target then
    if self._scene_load_pending then
      return true
    end
    if target_mode ~= SceneMode.Custom or not is_null(self._custom_scene_obj) then
      return false
    end
  end
  local selected_item_id = self.select_raw_data ~= nil and self.select_raw_data.ItemConfigId or nil
  if selected_item_id ~= nil and (self:_can_show_model(selected_item_id) or item_module:is_reaction_card(selected_item_id)) then
    self._model_refresh_deferred = true
  end
  ModelPreviewManagerIns:hide()
  local previous_scene_mode = self._scene_mode
  local previous_scene_path = self._custom_scene_path
  self._scene_switch_token = self._scene_switch_token + 1
  self._scene_mode = target_mode
  self._custom_scene_path = scene_path
  if target_mode == SceneMode.Custom then
    self._scene_load_pending = true
    self:_load_custom_scene(scene_path, self._scene_switch_token, previous_scene_mode, previous_scene_path)
  else
    self._scene_load_pending = false
    self:_unload_custom_scene()
    BGSceneManagerIns:show()
  end
  return target_mode == SceneMode.Custom
end

function M:_load_custom_scene(scene_path, token, previous_scene_mode, previous_scene_path)
  self:get_prefab_load_proxy():LoadPrefabAsync(scene_path, function(go)
    if is_null(go) then
      if token == self._scene_switch_token then
        Logger.LogError("load prefab is null," .. scene_path)
        self._scene_load_pending = false
        self._scene_mode = previous_scene_mode
        self._custom_scene_path = previous_scene_path
        self._pending_bg_color_tab_id = nil
        self._bg_color_from = nil
        self._bg_stamp_from = nil
        self:_flush_deferred_model_refresh()
      end
      return
    end
    if token ~= self._scene_switch_token then
      UIUtil.destroy_go(go)
      return
    end
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if token ~= self._scene_switch_token then
        if not is_null(go) then
          UIUtil.destroy_go(go)
        end
        return
      end
      if is_null(go) then
        self._scene_load_pending = false
        self._scene_mode = SceneMode.None
        self._custom_scene_path = nil
        self._pending_bg_color_tab_id = nil
        self._bg_color_from = nil
        self._bg_stamp_from = nil
        self:_flush_deferred_model_refresh()
        return
      end
      local bg_released = self:_release_screen()
      self._scene_load_pending = false
      local trans = go.transform
      trans:SetLocalPosition(0, 0, 0)
      self:_enter_custom_ui_scene(go)
      self:_consume_pending_bg_color()
      if bg_released then
        self._bg_release_settle_token = token
        CsCoroutineManagerUtil.InvokeAfterFrames(2, function()
          if self._bg_release_settle_token ~= token then
            return
          end
          self._bg_release_settle_token = nil
          self:_flush_deferred_model_refresh()
        end)
      else
        self:_flush_deferred_model_refresh()
      end
    end)
  end, self.ui_scene_root, false)
end

function M:_unload_custom_scene()
  if not is_null(self._custom_scene_obj) then
    self._custom_scene_obj:SetActive(false)
  end
  self:_exit_custom_ui_scene()
  if not is_null(self._custom_scene_obj) then
    UIUtil.destroy_go(self._custom_scene_obj)
  end
  self._custom_scene_obj = nil
end

function M:_cleanup_scene()
  ModelPreviewManagerIns:hide()
  self:_kill_bg_color_tween()
  self:_kill_bg_stamp_tween()
  self._pending_bg_color_tab_id = nil
  self._pending_scene_switch_tab_id = nil
  self._bg_color_from = nil
  self._bg_stamp_from = nil
  self._scene_switch_token = self._scene_switch_token + 1
  self._scene_load_pending = false
  self._bg_release_settle_token = nil
  self._model_refresh_deferred = false
  self:_release_screen()
  self._scene_mode = SceneMode.None
  self._custom_scene_path = nil
end

function M:_on_error_ret(ret_code)
  if unavailable_ret_codes[ret_code] then
    UIUtil.show_tips_by_text_id("TVShopping_ExpireTip")
    EventCenter.Broadcast(EventID.UpdateTVShopping, "TVShopEventStateChanged")
    return
  end
  local error_tips = UIUtil.get_text_by_id("TVShopping_tips_error_" .. ret_code)
  if error_tips == "" then
    error_tips = "TVShopping_tips_error_" .. ret_code
  end
  UIUtil.show_tips(error_tips)
end

function M:_show_panel(panel_type, sub_extra_data, record_last_panel)
  if record_last_panel == nil then
    record_last_panel = true
  end
  sub_extra_data = sub_extra_data or {}
  sub_extra_data.tab_type = self:get_extra_data().tab_type
  sub_extra_data.load_proxy = self:get_load_proxy()
  sub_extra_data.show_panel = pack(self, self._show_panel)
  sub_extra_data.back_last_panel = pack(self, self._back_last_panel)
  if self._pending_locate_goods_id ~= nil and panel_type == TVShoppingSubPanelType.ListPanel and sub_extra_data.page_id == self._pending_locate_page_id then
    sub_extra_data.locate_goods_id = self._pending_locate_goods_id
    self._pending_locate_page_id = nil
    self._pending_locate_goods_id = nil
  end
  local sub_panel = self._sub_panels[panel_type]
  if sub_panel == nil then
    sub_panel = self:_init_sub_panel(panel_type, sub_extra_data)
    self._sub_panels[panel_type] = sub_panel
  else
    sub_panel:set_extra_data(sub_extra_data)
  end
  if record_last_panel then
    if #self._last_sub_panel > 10 then
      table.remove(self._last_sub_panel, 1)
    end
    table.insert(self._last_sub_panel, {panel_type = panel_type, sub_extra_data = sub_extra_data})
  end
  local already_showing = self._cur_sub_panel == sub_panel and sub_panel.is_active
  if self._cur_sub_panel ~= nil and not already_showing then
    self._cur_sub_panel:set_active(false)
  end
  self._cur_sub_panel = sub_panel
  if already_showing then
    if sub_panel.apply_page_data then
      sub_panel:apply_page_data()
    else
      sub_panel:set_active(false, true)
      sub_panel:set_active(true, true)
    end
  else
    self._cur_sub_panel:set_active(true)
  end
  local page_id = sub_extra_data and sub_extra_data.page_id or 0
  self:_show_info(panel_type, page_id)
  UIUtil.set_active(self._btn_close, panel_type == TVShoppingSubPanelType.ListPanel or panel_type == TVShoppingSubPanelType.CardListPanel)
  UIUtil.set_active(self._name_group_obj, panel_type == TVShoppingSubPanelType.ListPanel or panel_type == TVShoppingSubPanelType.CardListPanel)
end

function M:_back_last_panel()
  self._cur_sub_panel:set_active(false)
  if #self._last_sub_panel > 1 then
    local sub_panel = self._last_sub_panel[#self._last_sub_panel - 1]
    table.remove(self._last_sub_panel, #self._last_sub_panel)
    self:_show_panel(sub_panel.panel_type, sub_panel.sub_extra_data, false)
    if self._main_panel then
      self._main_panel:refresh_foreign_shop_limit(sub_panel.panel_type)
    end
  end
end

function M:_init_sub_panel(panel_type, sub_extra_data)
  local sub_panel_cfg = sub_panel_class_name[panel_type]
  local sub_panel_cls = sub_panel_cfg[1]
  local sub_panel_trans = self[sub_panel_cfg[2]]
  if sub_panel_trans == nil then
    Logger.LogError("panel trans is nil,sub_panel_type:" .. panel_type)
    return nil
  end
  local sub_panel = self:add_panel(sub_panel_cls, sub_panel_trans, sub_extra_data)
  return sub_panel
end

function M:_show_info(panel_type, page_id)
  UIUtil.set_active(self._top_right, panel_type == TVShoppingSubPanelType.ListPanel or panel_type == TVShoppingSubPanelType.CardListPanel or panel_type == TVShoppingSubPanelType.CartPaymentPanel or panel_type == TVShoppingSubPanelType.PaySuccessPanel)
  UIUtil.set_active(self._top_left, panel_type == TVShoppingSubPanelType.ListPanel or panel_type == TVShoppingSubPanelType.CardListPanel)
  if panel_type ~= TVShoppingSubPanelType.ListPanel then
    self:clear_select()
  end
end

function M:refresh_select(raw_data, tab_type, page_id, position)
  UIUtil.set_active(self._obj_right, true)
  self:_set_favor_empty_state(false)
  self.select_raw_data = raw_data
  self.select_tab_type = tab_type
  self.select_page_id = page_id
  if self.showing_get_item_panel then
    return
  end
  self._select_item_id = 0
  if raw_data and page_id and position then
    self._page_last_selected[page_id] = {
      GoodsId = raw_data.GoodsId
    }
    self._page_last_position[page_id] = position
  end
  if self._is_play_anim then
    return
  end
  if raw_data then
    UIUtil.set_active(self._3d_model_root, true)
    local item_id = raw_data.ItemConfigId
    local item_cfg = item_module:get_cfg_by_id(item_id)
    self._model_refresh_deferred = false
    if self:_is_model_display_blocked() and (self:_can_show_model(item_id) or item_module:is_reaction_card(item_id)) then
      self._model_refresh_deferred = true
      ModelPreviewManagerIns:hide()
      UIUtil.set_active(self._3d_model_image, false)
      UIUtil.set_active(self._obj_ui_change_group_icon, false)
    elseif self:_can_show_model(item_id) then
      if item_module:is_clothing(item_id) then
        ModelPreviewManagerIns:show_item_by_id(self._3d_cloth_model_preview, item_id, nil, {
          view_name = self.__cname
        })
      else
        ModelPreviewManagerIns:show_item_by_id(self._3d_model_preview, item_id, nil, {
          view_name = self.__cname
        })
      end
      UIUtil.set_active(self._3d_model_image, false)
      UIUtil.set_active(self._obj_ui_change_group_icon, false)
    elseif item_module:is_reaction_card(item_id) then
      ModelPreviewManagerIns:show_react_item_by_id(self._3d_model_preview, self._should_refresh_avatar, item_id)
      UIUtil.set_active(self._3d_model_image, false)
      UIUtil.set_active(self._obj_ui_change_group_icon, false)
      self._should_refresh_avatar = false
    else
      UIUtil.set_active(self._3d_model_image, false)
      UIUtil.set_active(self._obj_ui_change_group_icon, true)
      self:set_item_icon(item_id)
      ModelPreviewManagerIns:hide()
    end
    self._select_item_id = item_id
    self:_refresh_select_quality(item_cfg)
    local show_like = tvshop_module:show_btn_like(self.select_tab_type, self.select_page_id)
    if show_like then
      local favor_visible = tvshop_module:should_show_favor_btn(raw_data.GoodsId)
      if favor_visible or self.select_page_id == -1 then
        UIUtil.set_active(self._tog_like, true)
        self._tog_like:SetIsOnWithoutNotify(raw_data.IsFavorite or false)
      else
        UIUtil.set_active(self._tog_like, false)
      end
    else
      UIUtil.set_active(self._tog_like, false)
    end
    local cfg = item_module:get_cfg_by_id(item_id)
    if cfg ~= nil then
      UIUtil.set_active(self._text_item_name, true)
      UIUtil.set_text(self._text_item_name, cfg.name)
    else
      UIUtil.set_active(self._text_item_name, false)
    end
    UIUtil.set_active(self._btn_gacha_detail, false)
    local has_num = tvshop_module:get_owned_count(item_id)
    if not_null(self._node_owned) then
      UIUtil.set_active(self._node_owned, true)
    end
    UIUtil.set_active(self._text_own, true)
    UIUtil.set_text(self._text_own, has_num)
    self:_refresh_size_txt(raw_data)
    local is_sold_out = CsShopModuleUtil.shopData:IsTVShopGoodsSoldOut(raw_data) or tvshop_module:is_item_sold_out(raw_data)
    self:_set_buy_btn_state(not is_sold_out, is_sold_out and "TVShopping_sold_out" or "TVShopping_buy")
    self:_refresh_remain_count(raw_data)
  else
    self:clear_select()
  end
end

function M:set_item_icon(item_id)
  local cfg = item_module:get_cfg_by_id(item_id)
  if cfg == nil then
    return
  end
  local need_set_img = true
  local icon_style = item_type_state.Normal
  if item_module:item_is_recipe(item_id) then
    icon_style = item_type_state.Recipe
    if is_null(self._state_group_quality) and not_null(self._obj_ui_change_group_icon) then
      self._state_group_quality = UIUtil.find_ui_state_group(self._obj_ui_change_group_icon.transform, "img_recipe_bg/state_group_quality")
    end
    if not_null(self._state_group_quality) then
      self._state_group_quality:SetState(cfg.rank or 0)
    end
  elseif item_module:item_is_cooking_recipe(item_id) then
    icon_style = item_type_state.Cookbook
    item_module:set_cooking_recipe_card(self._img_item_bg, item_id, self:get_load_proxy())
  elseif item_module:is_unlock_appearance_card(item_id) then
    icon_style = item_type_state.AppearanceCard
    item_module:set_appearance_unlock_card(self._img_item_bg, item_id, self:get_load_proxy())
    need_set_img = item_module:set_appearance_unlock_icon(self._img_item_icon, item_id, self:get_load_proxy())
  end
  self._ui_state_group_icon:SetState(icon_style)
  if need_set_img then
    UIUtil.set_image_color(self._img_item_icon, Color(1, 1, 1, 1))
    item_module:set_item_big_icon(self._img_item_icon, 0, cfg, self:get_load_proxy())
  end
end

function M:_can_show_model(item_id)
  local model_path = EntityUtil.get_display_preview_asset_path(item_id)
  if string.is_valid(model_path) then
    if item_module:item_is_recipe(item_id) then
      return false
    end
    return true
  end
  return false
end

function M:clear_select(show_favor_empty)
  self.select_raw_data = nil
  self._model_refresh_deferred = false
  ModelPreviewManagerIns:hide()
  self:_set_buy_btn_state(false, nil)
  show_favor_empty = show_favor_empty == true
  UIUtil.set_active(self._obj_right, show_favor_empty)
  self:_set_favor_empty_state(show_favor_empty)
  UIUtil.set_active(self._tog_like, false)
  UIUtil.set_active(self._txt_remain_cout, false)
  self:_reset_stock_refresh_countdown()
end

function M:_set_favor_empty_state(is_empty)
  if self._trans_right_detail == nil and not_null(self._obj_right) then
    self._trans_right_detail = UIUtil.find_trans(self._obj_right, "ani_right")
  end
  if not_null(self._trans_right_detail) then
    UIUtil.set_active(self._trans_right_detail, not is_empty)
  end
  if self._main_panel then
    self._main_panel:set_favor_empty_visible(is_empty)
  end
end

function M:get_page_last_selected(page_id)
  return self._page_last_selected[page_id]
end

function M:get_page_last_position(page_id)
  return self._page_last_position[page_id]
end

function M:set_page_last_position(page_id, position)
  self._page_last_position[page_id] = position
end

function M:clear_page_last_selected(page_id)
  self._page_last_selected[page_id] = nil
end

function M:clear_page_last_position(page_id)
  self._page_last_position[page_id] = nil
end

function M:_refresh_size_txt(raw_data)
  local item_cfg = item_module:get_cfg_by_id(raw_data.ItemConfigId)
  local entity_cfg = item_cfg and item_cfg.idCfg and item_cfg.idCfg.entityCfg
  local show_size = item_cfg ~= nil and item_cfg.bagtype == 2 and entity_cfg ~= nil
  if not_null(self._node_info_size) then
    UIUtil.set_active(self._node_info_size, show_size)
  end
  if show_size then
    local size_x = entity_cfg.sizex / 2
    local size_z = entity_cfg.sizez / 2
    UIUtil.set_active(self._obj_info_size, true)
    UIUtil.set_text(self._txt_size, string.format(UIUtil.get_text_by_id("multiplication_sign_fur"), size_x, size_z))
    if not is_null(self._trans_floor_area) then
      UIUtil.set_active(self._trans_floor_area, true)
      self._trans_floor_area.localScale = Vector3(math.min(size_x, 3), math.min(size_z, 3), 1)
    end
  else
    UIUtil.set_active(self._obj_info_size, false)
    if not is_null(self._trans_floor_area) then
      UIUtil.set_active(self._trans_floor_area, false)
    end
  end
end

function M:_refresh_remain_count(raw_data)
  if is_null(self._txt_remain_cout) then
    return
  end
  self:_reset_stock_refresh_countdown()
  local show_limit = tvshop_module:should_show_limit_count(raw_data.GoodsId)
  if show_limit then
    local remain = tvshop_module:get_remaining_purchase_count(raw_data)
    if tvshop_module:is_item_permanently_sold_out(raw_data) then
      UIUtil.set_active(self._txt_remain_cout, false)
      return
    end
    UIUtil.set_active(self._txt_remain_cout, true)
    if remain <= 0 and tvshop_module:is_daily_refresh_goods(raw_data.GoodsId) then
      self._show_stock_refresh_countdown = true
      self._stock_countdown_update_elapsed = 0
      local now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
      self._stock_refresh_deadline = now + tvshop_module:get_daily_stock_refresh_seconds()
      self:_refresh_stock_refresh_countdown()
    else
      UIUtil.set_text(self._txt_remain_cout, tvshop_module:get_stock_limit_text(raw_data) or "")
    end
  else
    UIUtil.set_active(self._txt_remain_cout, false)
  end
end

function M:_refresh_stock_refresh_countdown()
  if is_null(self._txt_remain_cout) or self._stock_refresh_deadline == nil then
    return
  end
  local now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
  local secs = math.max(self._stock_refresh_deadline - now, 0)
  local time_text = UIUtil.format_left_time(secs)
  if self._last_stock_refresh_text ~= time_text then
    self._last_stock_refresh_text = time_text
    UIUtil.set_text_by_id(self._txt_remain_cout, "TVShopping_RefreshCountdown", time_text)
  end
  if secs <= 0 then
    self:_reset_stock_refresh_countdown()
    CsShopModuleUtil.TVShopQuerySelfReq()
  end
end

function M:_reset_stock_refresh_countdown()
  self._show_stock_refresh_countdown = false
  self._last_stock_refresh_text = nil
  self._stock_countdown_update_elapsed = nil
  self._stock_refresh_deadline = nil
end

function M:_on_pointer_down(evt)
  ModelPreviewManagerIns:on_pointer_down_on_model(evt)
end

function M:_on_drag(evt)
  ModelPreviewManagerIns:on_drag_model(evt)
end

function M:_on_pointer_up(evt)
  ModelPreviewManagerIns:on_pointer_up_on_model(evt)
end

function M:_refresh_select_quality(cfg)
  if is_null(self._ui_state_group_quality) then
    return
  end
  if cfg == nil then
    self._ui_state_group_quality:SetState(0)
    return
  end
  self._ui_state_group_quality:SetState(cfg.rank or 0)
end

return M
