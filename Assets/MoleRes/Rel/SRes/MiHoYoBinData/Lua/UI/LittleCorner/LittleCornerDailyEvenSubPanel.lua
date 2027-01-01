local M = G.Class("LittleCornerDailyEvenSubPanel", G.UIPanel)
local base = G.UIPanel
local tab_item_cls = "UI/LittleCorner/LittleCornerDailyEvenSubPanelTabItem"
local POST_MENU_STATE_ABOVE_CENTER = 1
local FOLLOWING_PAGE_SIZE = little_corner_module.follow_tab_post_request_count_per_page
local tab_type = little_corner_module.tab_type

function M:init()
  base.init(self)
  self._btn_daily_post = nil
  self._btn_my_info = nil
  self._toggle_tab_template = nil
  self._list_item_binder = nil
  self._rect_filter_group = nil
  self._scroll_root = nil
  self._img_head = nil
  self._red_point_lv_award = nil
  self._tab_items = {}
  self._tab_cfgs = {}
  self._active_tab = nil
  self._tab_post_lists = {}
  self._tab_loading = {}
  self._tab_pending_cbs = {}
  self._tab_states = {}
  self._search_filter_panel = nil
  self._closed_tab_ids = {}
  self._handled_created_post_id = nil
end

function M:_reset_panel_state()
  self._active_tab = nil
  if self._tab_post_lists then
    for _, list in pairs(self._tab_post_lists) do
      self:remove_panel_async(list)
    end
  end
  self._tab_post_lists = {}
  self._tab_loading = {}
  self._tab_pending_cbs = {}
  self._latest_search_tab_id = nil
  self._latest_search_token = nil
  self._closed_tab_ids = {}
  if self._tab_states then
    for _, state in pairs(self._tab_states) do
      state.data_inited = false
      state.page = 0
      state.has_more = false
      state.is_loading = false
      state.keyword = ""
      state.filter_tag_id_list = {}
      state.posts = {}
      state._search_token = 0
    end
  end
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_init_search_filter_panel()
  self:_init_tabs()
end

function M:on_open()
  base.on_open(self)
  local last_created = little_corner_module:get_last_created_post()
  self._handled_created_post_id = last_created and last_created.post_id
  self:_refresh_tab_visibility()
  self:_select_default_tab()
  self:_refresh_fixed_ui()
  self:_refresh_lv_award_red_point()
end

function M:on_enable()
  base.on_enable(self)
  if self:_refresh_tab_visibility() then
    self:_select_default_tab()
  end
  self:_refresh_tab_names()
  self:_refresh_category_tabs()
  local last_created = little_corner_module:get_last_created_post()
  if last_created and last_created.post_id ~= self._handled_created_post_id then
    self:_on_create_post(last_created.post_id)
  end
  self:_refresh_lv_award_red_point()
end

function M:on_disable()
  base.on_disable(self)
  if self._tab_states then
    for _, state in pairs(self._tab_states) do
      state.is_loading = false
    end
  end
end

function M:on_close()
  base.on_close(self)
  self:_reset_panel_state()
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnXhsFeedPostsUpdated, function(category)
    self:_on_feed_posts_updated(category)
  end)
  self:add_evt_listener(EventID.OnXhsTagFeedPostsUpdated, function(tag_id)
    self:_on_tag_feed_posts_updated(tag_id)
  end)
  self:add_evt_listener(EventID.OnXhsTagFeedActivityClosed, function(tag_id)
    self:_on_festival_activity_closed(tag_id)
  end)
  self:add_evt_listener(EventID.OnXhsFollowingFeedUpdated, function()
    self:_on_following_feed_updated()
  end)
  self:add_evt_listener(EventID.OnXhsSearchResultUpdated, function(new_posts)
    self:_on_search_result_updated(new_posts)
  end)
  self:add_evt_listener(EventID.OnXhsPostCreated, function(post_id)
    self:_on_create_post(post_id)
  end)
  self:add_evt_listener(EventID.OnXhsPostDeleted, function(post_id)
    self:_on_post_deleted(post_id)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_little_corner_reward_notify_reddot_state_event, function()
    self:_refresh_lv_award_red_point()
  end)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_daily_post, pack(self, M._on_btn_daily_post))
  self:bind_callback(self._btn_my_info, pack(self, M._on_btn_my_info))
end

function M:_init_search_filter_panel()
  if not little_corner_module.is_search_enabled then
    UIUtil.set_active(self._rect_filter_group, false)
    return
  end
  self._search_filter_panel = self:add_panel("UI/LittleCorner/LittleCornerPostSearchOrFilterPanel", self._rect_filter_group)
  self._search_filter_panel:set_callbacks({
    on_search_submit = function(keyword)
      self:_on_sub_panel_search(keyword)
    end,
    on_filter_submit = function(tag_id_list)
      self:_on_sub_panel_filter(tag_id_list)
    end,
    on_clear = function()
      self:_on_sub_panel_clear()
    end
  })
end

function M:_on_btn_daily_post()
  if little_corner_module:try_block_post_with_tip() then
    return
  end
  self:_show_post_type_menu()
end

function M:_show_post_type_menu()
  local menus = {}
  for _, menu_cfg in ipairs(little_corner_module:get_post_menu_items()) do
    local category = menu_cfg.category
    local is_blueprint = category == little_corner_module.little_corner_category.blueprint
    table.insert(menus, {
      desc = UIUtil.get_text_by_id(menu_cfg.text_id),
      icon = menu_cfg.icon,
      valid = true,
      close = true,
      call_back_action = function()
        if is_blueprint then
          if not new_blueprint_module:is_custom_blueprint_unlocked() then
            UIUtil.show_tips_by_text_id("LittleCorner_UI_Tips2", new_blueprint_module:get_custom_unlock_architect_level())
            return
          end
          new_blueprint_module:open_select_post_page()
        else
          little_corner_module:open_post_with_category(category)
        end
      end
    })
  end
  local menu_data = {
    show_position = CsUIUtil.CalculateCanvasLocalPosition(self._btn_daily_post.transform, UIManagerInstance.canvas_rect, 0.5, 1),
    state = POST_MENU_STATE_ABOVE_CENTER,
    menus = menus
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menu_data)
end

function M:_on_btn_my_info()
  little_corner_module:open_my_info_page()
end

function M:_on_sub_panel_search(keyword)
  if little_corner_module:try_block_search_with_tip() then
    return
  end
  if not self:_current_tab_can_filter_or_search() then
    return
  end
  local tab_id = self._active_tab.id
  local state = self._tab_states[tab_id]
  state.keyword = keyword
  state.filter_tag_id_list = {}
  self:_do_search_for_active_tab()
end

function M:_on_sub_panel_filter(tag_id_list)
  if little_corner_module:try_block_search_with_tip() then
    return
  end
  if not self:_current_tab_can_filter_or_search() then
    return
  end
  local tab_id = self._active_tab.id
  local state = self._tab_states[tab_id]
  state.keyword = ""
  state.filter_tag_id_list = tag_id_list or {}
  self:_do_search_for_active_tab()
end

function M:_on_sub_panel_clear()
  if little_corner_module:try_block_little_corner_with_tip() then
    return
  end
  if not self:_current_tab_can_filter_or_search() then
    return
  end
  local tab_id = self._active_tab.id
  local state = self._tab_states[tab_id]
  state.keyword = ""
  state.filter_tag_id_list = {}
  self:_do_search_for_active_tab()
end

function M:_current_tab_can_filter_or_search()
  if not little_corner_module.is_search_enabled then
    return false
  end
  local behavior = little_corner_module:get_tab_behavior(self._active_tab)
  return behavior ~= nil and behavior.can_search
end

function M:_is_tab_in_search_mode(tab_id)
  local state = self._tab_states[tab_id]
  if not state then
    return false
  end
  return state.keyword and state.keyword ~= "" or state.filter_tag_id_list and #state.filter_tag_id_list > 0
end

function M:_is_feed_tab(tab_cfg)
  local behavior = little_corner_module:get_tab_behavior(tab_cfg)
  return behavior ~= nil and behavior.is_feed
end

function M:_get_tab_feed_category(tab_cfg)
  local behavior = little_corner_module:get_tab_behavior(tab_cfg)
  if behavior == nil then
    return nil
  end
  if behavior.category_source == "all" then
    return 0
  elseif behavior.category_source == "config" then
    return tab_cfg:categoryids(0) or 0
  end
  return nil
end

function M:_collect_tab_category_id_list(tab_cfg)
  local list = {}
  local behavior = little_corner_module:get_tab_behavior(tab_cfg)
  if behavior == nil or behavior.category_source ~= "config" then
    return list
  end
  local len = tab_cfg.categoryidsLength or 0
  for i = 0, len - 1 do
    local id = tab_cfg:categoryids(i)
    if id and id ~= 0 then
      table.insert(list, id)
    end
  end
  return list
end

function M:_request_search_for_tab(tab_cfg, state)
  if not little_corner_module.is_search_enabled then
    return
  end
  state._search_token = (state._search_token or 0) + 1
  self._latest_search_tab_id = tab_cfg.id
  self._latest_search_token = state._search_token
  CsLittleCornerModuleUtil.SearchXhsPost(state.keyword, state.page, state.filter_tag_id_list, self:_collect_tab_category_id_list(tab_cfg))
end

function M:_request_feed_for_tab(tab_cfg, is_first)
  if little_corner_module:is_festival_tab(tab_cfg) then
    local tag_id = little_corner_module:get_festival_tab_tag_id(tab_cfg)
    if tag_id == 0 then
      return false
    end
    return CsLittleCornerModuleUtil.GetXhsTagPost(is_first, tag_id) ~= false
  end
  local category = self:_get_tab_feed_category(tab_cfg)
  return CsLittleCornerModuleUtil.GetXhsPost(is_first, category) ~= false
end

function M:_select_default_tab()
  if #self._tab_cfgs == 0 then
    return
  end
  self._active_tab = nil
  local category = self.holder and self.holder.take_tab_category and self.holder:take_tab_category()
  if category ~= nil and self:select_tab_by_category(category) then
    return
  end
  for _, cfg in ipairs(self._tab_cfgs) do
    if self:_is_tab_visible(cfg) then
      self:on_tab_selected(cfg)
      return
    end
  end
end

function M:_is_tab_visible(tab_cfg)
  return not self._closed_tab_ids[tab_cfg.id] and little_corner_module:is_tab_available(tab_cfg)
end

function M:_refresh_tab_visibility()
  local active_hidden = false
  for i, cfg in ipairs(self._tab_cfgs) do
    local visible = self:_is_tab_visible(cfg)
    local item = self._tab_items[i]
    if item and not_null(item.game_obj) then
      UIUtil.set_active(item.game_obj, visible)
    end
    if not visible and self._active_tab and self._active_tab.id == cfg.id then
      active_hidden = true
    end
  end
  return active_hidden
end

function M:select_tab_by_category(category)
  if category == nil then
    return false
  end
  for _, cfg in ipairs(self._tab_cfgs) do
    if self:_is_feed_tab(cfg) and self:_get_tab_feed_category(cfg) == category and self:_is_tab_visible(cfg) then
      self:on_tab_selected(cfg)
      return true
    end
  end
  return false
end

function M:_refresh_category_tabs()
  local active_id = self._active_tab and self._active_tab.id
  for i, item in ipairs(self._tab_items) do
    if not_null(item) then
      local cfg = self._tab_cfgs[i]
      item:set_tab_on(cfg and cfg.id == active_id)
    end
  end
end

function M:_refresh_tab_names()
  for _, item in ipairs(self._tab_items) do
    if not_null(item) then
      item:refresh_name()
    end
  end
end

function M:_init_tabs()
  self._tab_cfgs = little_corner_module:get_sorted_tab_cfgs()
  for i, cfg in ipairs(self._tab_cfgs) do
    self._tab_states[cfg.id] = {
      page = 0,
      has_more = false,
      is_loading = false,
      keyword = "",
      filter_tag_id_list = {},
      posts = {},
      data_inited = false
    }
    local index = i
    local template = little_corner_module.tab_item_template
    local template_index = little_corner_module:is_festival_tab(cfg) and template.festival or template.normal
    local obj = self._list_item_binder:AddItem(template_index)
    if not_null(obj) then
      local tab_item = self:add_panel(tab_item_cls, obj, {tab_cfg = cfg, panel = self})
      self._tab_items[index] = tab_item
      UIUtil.set_active(obj, true)
      tab_item:force_refresh()
    end
  end
end

function M:on_tab_selected(tab_cfg)
  if not tab_cfg then
    return
  end
  if self._active_tab and self._active_tab.id == tab_cfg.id then
    return
  end
  self._active_tab = tab_cfg
  local tab_id = tab_cfg.id
  local state = self._tab_states[tab_id]
  for id, list in pairs(self._tab_post_lists) do
    list:change_state(id == tab_id and EUIState.Show or EUIState.Hide)
  end
  local show_filter = self:_current_tab_can_filter_or_search()
  UIUtil.set_active(self._rect_filter_group, show_filter)
  if show_filter and self._search_filter_panel then
    self._search_filter_panel:restore_state(state.keyword or "", state.filter_tag_id_list or {})
  end
  if not state.data_inited then
    if little_corner_module:try_block_little_corner_with_tip() then
      return
    end
    self:_ensure_post_list(tab_cfg, function(post_list)
      state.data_inited = true
      local ok = self:_request_tab_data(tab_cfg, true)
      if not ok then
        state.data_inited = false
      end
    end)
  end
end

function M:_ensure_post_list(tab_cfg, callback)
  local tab_id = tab_cfg.id
  if self._tab_post_lists[tab_id] then
    if callback then
      callback(self._tab_post_lists[tab_id])
    end
    return
  end
  if self._tab_loading[tab_id] then
    if callback then
      self._tab_pending_cbs[tab_id] = self._tab_pending_cbs[tab_id] or {}
      table.insert(self._tab_pending_cbs[tab_id], callback)
    end
    return
  end
  self._tab_loading[tab_id] = true
  self._tab_pending_cbs[tab_id] = callback and {callback} or {}
  self:add_panel_async("UI/LittleCorner/LittleCornerPostList", nil, self._scroll_root, function(pl)
    if is_null(self.game_obj) or not self._tab_loading[tab_id] then
      self:remove_panel_async(pl)
      return
    end
    local captured_cfg = tab_cfg
    pl:set_posts_provider(function()
      return self:_get_posts_for_tab_fast(tab_id, captured_cfg)
    end)
    pl:set_on_reach_bottom(function()
      self:_on_reach_bottom_for_tab(tab_id)
    end)
    pl:set_on_reach_top(function()
      self:_on_reach_top_for_tab(tab_id)
    end)
    self._tab_post_lists[tab_id] = pl
    self._tab_loading[tab_id] = false
    if not_null(self._active_tab) and self._active_tab.id == tab_id then
      pl:change_state(EUIState.Show)
    end
    local cbs = self._tab_pending_cbs[tab_id]
    self._tab_pending_cbs[tab_id] = nil
    if cbs then
      for _, cb in ipairs(cbs) do
        cb(pl)
      end
    end
  end)
end

function M:_request_tab_data(tab_cfg, is_first)
  local tab_id = tab_cfg.id
  local state = self._tab_states[tab_id]
  if state.is_loading then
    return false
  end
  state.is_loading = true
  local is_dispatched = true
  if self:_is_feed_tab(tab_cfg) then
    if is_first then
      state.page = 0
    end
    if self:_is_tab_in_search_mode(tab_id) then
      self:_request_search_for_tab(tab_cfg, state)
    else
      is_dispatched = self:_request_feed_for_tab(tab_cfg, is_first)
    end
  elseif tab_cfg.type == tab_type.following then
    local page = is_first and 0 or state.page
    CsLittleCornerModuleUtil.GetXhsFollowingFeed(page, FOLLOWING_PAGE_SIZE, is_first)
  end
  if not is_dispatched then
    state.is_loading = false
  end
  return is_dispatched
end

function M:_on_reach_top_for_tab(tab_id)
  if not self._active_tab or self._active_tab.id ~= tab_id then
    return
  end
  if self.holder and self.holder.on_post_list_reach_top then
    self.holder:on_post_list_reach_top()
  end
end

function M:_on_reach_bottom_for_tab(tab_id)
  if not self._active_tab or self._active_tab.id ~= tab_id then
    return
  end
  local tab_cfg = self._active_tab
  local state = self._tab_states[tab_id]
  if not state then
    return
  end
  if self:_is_feed_tab(tab_cfg) then
    if self:_is_tab_in_search_mode(tab_id) then
      if not state.has_more or state.is_loading then
        return
      end
      state.is_loading = true
      state.page = state.page + 1
      self:_request_search_for_tab(tab_cfg, state)
    else
      state.is_loading = true
      local ok = self:_request_feed_for_tab(tab_cfg, false)
      if not ok then
        state.is_loading = false
      end
    end
  elseif tab_cfg.type == tab_type.following then
    if not state.has_more or state.is_loading then
      return
    end
    state.is_loading = true
    CsLittleCornerModuleUtil.GetXhsFollowingFeed(state.page, FOLLOWING_PAGE_SIZE, false)
  end
end

function M:_do_search_for_active_tab()
  if not self:_current_tab_can_filter_or_search() then
    return
  end
  self:_request_tab_data(self._active_tab, true)
end

function M:_get_posts_for_tab_fast(tab_id, tab_cfg)
  local state = self._tab_states[tab_id]
  if not state or not tab_cfg then
    return nil, false
  end
  if self:_is_feed_tab(tab_cfg) then
    if self:_is_tab_in_search_mode(tab_id) then
      return state.posts, true
    end
    if little_corner_module:is_festival_tab(tab_cfg) then
      local tag_id = little_corner_module:get_festival_tab_tag_id(tab_cfg, true)
      return CsLittleCornerModuleUtil.GetTagFeedPosts(tag_id), false
    end
    local category = self:_get_tab_feed_category(tab_cfg)
    return CsLittleCornerModuleUtil.GetCategoryFeedPosts(category), false
  elseif tab_cfg.type == tab_type.following then
    return CsLittleCornerModuleUtil.FollowingFeedPosts, false
  end
  return nil, false
end

function M:_on_feed_posts_updated(category)
  local owner_tab_cfg
  if category ~= nil then
    for _, cfg in ipairs(self._tab_cfgs) do
      if self:_is_feed_tab(cfg) and self:_get_tab_feed_category(cfg) == category then
        owner_tab_cfg = cfg
        break
      end
    end
  else
    owner_tab_cfg = self._active_tab
  end
  if not owner_tab_cfg or not self:_is_feed_tab(owner_tab_cfg) then
    return
  end
  local owner_tab_id = owner_tab_cfg.id
  if self:_is_tab_in_search_mode(owner_tab_id) then
    return
  end
  local state = self._tab_states[owner_tab_id]
  if not state then
    return
  end
  state.is_loading = false
  self:_refresh_tab_post_list(owner_tab_id)
end

function M:_on_tag_feed_posts_updated(tag_id)
  for _, cfg in ipairs(self._tab_cfgs) do
    if little_corner_module:is_festival_tab(cfg) and little_corner_module:get_festival_tab_tag_id(cfg, true) == tag_id then
      local state = self._tab_states[cfg.id]
      if state then
        state.is_loading = false
      end
      self:_refresh_tab_post_list(cfg.id)
    end
  end
end

function M:_on_festival_activity_closed(tag_id)
  for _, cfg in ipairs(self._tab_cfgs) do
    if little_corner_module:is_festival_tab(cfg) and little_corner_module:get_festival_tab_tag_id(cfg, true) == tag_id then
      self._closed_tab_ids[cfg.id] = true
      local state = self._tab_states[cfg.id]
      if state then
        state.is_loading = false
        state.data_inited = false
      end
    end
  end
  if self:_refresh_tab_visibility() then
    self:_select_default_tab()
    self:_refresh_category_tabs()
  end
end

function M:_on_following_feed_updated()
  local following_tab_cfg
  for _, cfg in ipairs(self._tab_cfgs) do
    if cfg.type == tab_type.following then
      following_tab_cfg = cfg
      break
    end
  end
  if not following_tab_cfg then
    return
  end
  local tab_id = following_tab_cfg.id
  local state = self._tab_states[tab_id]
  state.is_loading = false
  state.has_more = CsLittleCornerModuleUtil.FollowingFeedHasMore
  local posts = CsLittleCornerModuleUtil.FollowingFeedPosts
  if not_null(posts) and posts.Count > 0 then
    state.page = state.page + 1
  end
  self:_refresh_tab_post_list(tab_id)
end

function M:_on_search_result_updated(new_posts)
  local owner_tab_id = self._latest_search_tab_id
  if not owner_tab_id then
    return
  end
  local state = self._tab_states[owner_tab_id]
  if not state then
    return
  end
  if self._latest_search_token and state._search_token ~= self._latest_search_token then
    return
  end
  state.is_loading = false
  if is_null(new_posts) then
    return
  end
  state.has_more = CsLittleCornerModuleUtil.SearchHasMore
  if state.page <= 0 then
    state.posts = {}
  end
  for i = 0, new_posts.Count - 1 do
    table.insert(state.posts, new_posts[i])
  end
  self:_refresh_tab_post_list(owner_tab_id)
end

function M:_on_post_deleted(post_id)
  for tab_id, state in pairs(self._tab_states) do
    if self:_is_tab_in_search_mode(tab_id) and state.posts then
      for i = #state.posts, 1, -1 do
        local pid = state.posts[i].PostId
        if pid == post_id or pid == 0 then
          table.remove(state.posts, i)
          break
        end
      end
    end
  end
  for tab_id, _ in pairs(self._tab_post_lists) do
    self:_refresh_tab_post_list(tab_id)
  end
end

function M:_refresh_tab_post_list(tab_id)
  local post_list = self._tab_post_lists[tab_id]
  if post_list then
    post_list:refresh_list()
  end
end

function M:_on_create_post(post_id)
  self._handled_created_post_id = post_id
  for tab_id, post_list in pairs(self._tab_post_lists) do
    if not self:_is_tab_in_search_mode(tab_id) then
      post_list:insert_item_at_top(post_id)
    end
  end
end

function M:_refresh_fixed_ui()
  local avatar_id = player_module:get_player_data().playerServerData.AvatarID
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if head_cfg and string.is_valid(head_cfg.respath) and not is_null(self._img_head) then
    UIUtil.set_image(self._img_head, head_cfg.respath, self:get_load_proxy())
  end
end

function M:_refresh_lv_award_red_point()
  if is_null(self._red_point_lv_award) then
    return
  end
  local red_point_type, num = little_corner_module:get_little_corner_entrance_red_dot_state()
  little_corner_module:apply_red_point(self._red_point_lv_award, red_point_type, num)
end

return M
