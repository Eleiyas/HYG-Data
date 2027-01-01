local M = G.Class("CodexTypePage", G.UIWindow)
local base = G.UIWindow
local sub_type_list_panel_class = "UI/Codex/TypePage/CodexSubTypeListPanel"
local bg_item_class_default = "UI/Codex/TypePage/CodexSubtypeBgItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Codex/CodexPage"
  self.config.type = EUIType.Page
  self.config.wait_previous_window_hide_until_show = true
  self._is_close = false
  self._pictorial_book_type = nil
  self._type_ctrl = nil
  self._sub_type_info = {}
  self._bg_item = nil
  self._progress_item = nil
  self._sub_type_list_ctl = nil
  self._curr_pos = nil
  self._can_record_pos = true
  self._selected_item_id = 0
  self._need_reset_sort = true
  self._language_type = nil
  self._needs_full_tab_rebuild = false
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self:_add_event_listener()
end

function M:on_enable()
  base.on_enable(self)
  local language_type = CsLocalizationManagerUtil.GetCurLanguageType()
  self._is_language_changed = self._language_type ~= nil and self._language_type ~= language_type
  self._language_type = language_type
  self._is_close = false
  local extra = self:get_extra_data()
  local has_focus = extra ~= nil and extra.focus_item_id ~= nil
  self._is_return_from_stack = has_focus or self._curr_pos ~= nil and self._curr_pos.position ~= nil
  self:refresh()
  self._is_language_changed = false
end

function M:on_disable()
  base.on_disable(self)
  self._can_record_pos = false
  self:_remove_scroll_red_dot_listener()
end

function M:close_self()
  if self._sub_type_list_ctl then
    self._sub_type_list_ctl:notify_page_closed()
  end
  base.close_self(self)
  self._curr_pos = nil
  self._need_reset_sort = true
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:handle_input_action(action)
  if action and not action.handled and action.type == ActionType.Act.Back then
    local consumed = false
    if self._progress_item and (self._progress_item._is_progress_tips_showing or self._progress_item._is_icon_tips_showing) then
      self._progress_item:close_tips()
      consumed = true
    end
    if self._sub_type_list_ctl and self._sub_type_list_ctl._is_gift_tips_showing then
      self._sub_type_list_ctl:close_gift_tips()
      consumed = true
    end
    if self._bg_item and self._bg_item._is_dropdown_showing then
      self._bg_item:_close_dropdown()
      consumed = true
    end
    if consumed then
      self:_update_fullscreen_visible()
      action.handled = true
      return
    end
    if self._progress_item and self._progress_item._is_expanded then
      self._progress_item:collapse()
      self:_update_fullscreen_visible()
      action.handled = true
      return
    end
  end
  base.handle_input_action(self, action)
end

function M:show_fullscreen_close()
  if self._bg_item and self._bg_item.set_fullscreen_visible then
    self._bg_item:set_fullscreen_visible(true)
  end
end

function M:hide_fullscreen_close()
  if self._bg_item and self._bg_item.set_fullscreen_visible then
    self._bg_item:set_fullscreen_visible(false)
  end
end

function M:on_fullscreen_close()
  if self._progress_item then
    self._progress_item:close_tips()
    if self._progress_item._is_expanded then
      self._progress_item:collapse()
    end
  end
  if self._sub_type_list_ctl and self._sub_type_list_ctl._is_gift_tips_showing then
    self._sub_type_list_ctl:close_gift_tips()
  end
  if self._bg_item and self._bg_item._is_dropdown_showing then
    self._bg_item:_close_dropdown()
  end
  self:_update_fullscreen_visible()
end

function M:check_fullscreen_needed()
  if self._progress_item and (self._progress_item._is_progress_tips_showing or self._progress_item._is_icon_tips_showing) then
    return true
  end
  if self._bg_item and self._bg_item._is_dropdown_showing then
    return true
  end
  return false
end

function M:_update_fullscreen_visible()
  if self._bg_item and self._bg_item.set_fullscreen_visible then
    self._bg_item:set_fullscreen_visible(self:check_fullscreen_needed())
  end
end

function M:_add_event_listener()
  self:add_lua_listener(lua_event_module.event_type.on_codex_sub_type_progress_reward_taken, pack(self, M._on_reward_taken))
  self:add_lua_listener(lua_event_module.event_type.on_theme_season_data_changed, pack(self, M._on_theme_season_data_changed))
  self:add_evt_listener(EventID.OnAllCodexDataUpdate, pack(self, M._on_all_codex_data_update))
end

function M:_on_all_codex_data_update(_)
  if not self.is_active then
    return
  end
  if self._sub_type_list_ctl and self._curr_pos and self._curr_pos.sub_type then
    self._curr_pos.position = self._sub_type_list_ctl:record_position_value()
    self._is_return_from_stack = self._curr_pos.position ~= nil
  end
  self._needs_full_tab_rebuild = true
  self:refresh()
end

function M:_on_theme_season_data_changed()
  if is_null(self._sub_type_list_ctl) then
    return
  end
  self._sub_type_list_ctl:refresh_for_season_change()
end

function M:_on_reward_taken()
  if self._bg_item then
    self._bg_item:refresh_red_points()
  end
  self:_refresh_scroller_red_dot(true)
end

function M:refresh()
  local success = self:_init_data()
  if success then
    self:_init_page()
  end
end

function M:_init_data()
  local data = self:get_extra_data()
  if data == nil or data.type == nil then
    return false
  end
  self._pictorial_book_type = data.type
  self._pending_focus_item_id = data.focus_item_id
  if data.sub_type and (not self._curr_pos or data.sub_type ~= self._curr_pos.sub_type) then
    self._curr_pos = {
      sub_type = data.sub_type
    }
  end
  self._type_ctrl = codex_module:get_type_ctrl(data.type)
  return self._type_ctrl ~= nil
end

function M:_init_page()
  if self._type_ctrl == nil then
    return false
  end
  local strategy = codex_module:get_type_view_strategy(self._pictorial_book_type)
  self:_ensure_bg_item(strategy)
  self:_ensure_list_panel()
  self:_ensure_progress_item(strategy)
  local has_tabs = self._bg_item == nil or self._bg_item:get_tog_item_count() > 0
  if not self._needs_full_tab_rebuild and not self._is_language_changed and has_tabs and self._is_return_from_stack and self._curr_pos and (self._curr_pos.position ~= nil or self._pending_focus_item_id ~= nil) then
    self:_restore_from_stack(strategy)
    return
  end
  local needs_full_tab_rebuild = self._needs_full_tab_rebuild
  self._needs_full_tab_rebuild = false
  if needs_full_tab_rebuild then
  end
  local focus_item_id = self._pending_focus_item_id
  self._pending_focus_item_id = nil
  if not needs_full_tab_rebuild then
    self._is_return_from_stack = false
  end
  if self._bg_item then
    self._bg_item:refresh_tabs(self._type_ctrl, strategy, self._curr_pos)
    self._sub_type_info = self._bg_item:get_sub_type_info()
  else
    self._sub_type_info = self._type_ctrl:get_all_sub_type_info()
    table.sort(self._sub_type_info, function(a, b)
      return a.priority > b.priority
    end)
  end
  if 0 >= #self._sub_type_info then
    return false
  end
  self._can_record_pos = true
  self:_focus_item(focus_item_id)
end

function M:_focus_item(focus_item_id)
  if focus_item_id == nil or self._sub_type_list_ctl == nil or not self._sub_type_list_ctl.scroll_to_item_id then
    return
  end
  if not self._sub_type_list_ctl:scroll_to_item_id(focus_item_id) then
    return
  end
  if self._curr_pos == nil then
    self._curr_pos = {}
  end
  self._curr_pos.item_id = focus_item_id
  self._curr_pos.position = self._sub_type_list_ctl:record_position_value()
end

function M:_restore_from_stack(strategy)
  local saved_sub_type = self._curr_pos.sub_type
  local saved_position = self._curr_pos.position
  local sub_type_info
  local all_info = self._type_ctrl:get_all_sub_type_info()
  for _, info in ipairs(all_info) do
    if info.sub_type == saved_sub_type then
      sub_type_info = info
      break
    end
  end
  if not sub_type_info then
    self._is_return_from_stack = false
    self._curr_pos.position = nil
    self._pending_focus_item_id = nil
    self:_init_page()
    return
  end
  local sub_type_controller = codex_module:get_sub_type_controller(sub_type_info.type, sub_type_info.sub_type)
  self:_refresh_progress_item_visible(strategy, sub_type_info, sub_type_controller)
  self._sub_type_list_ctl:refresh(sub_type_info, saved_position, true, true)
  local focus_item_id = self._pending_focus_item_id
  self._pending_focus_item_id = nil
  if focus_item_id and focus_item_id ~= self._curr_pos.item_id and self._sub_type_list_ctl.scroll_to_item_id and self._sub_type_list_ctl:scroll_to_item_id(focus_item_id) then
    self._curr_pos.item_id = focus_item_id
    self._curr_pos.position = self._sub_type_list_ctl:record_position_value()
  end
  if self._bg_item then
    self._bg_item:restore_tab_selection(saved_sub_type)
    local sort_mode, sort_order, display_mode = self._sub_type_list_ctl:get_sort_state()
    self._bg_item:init_sort_dropdown(sub_type_info, strategy, sort_mode, sort_order, display_mode)
  end
  self._is_return_from_stack = false
  self._can_record_pos = true
  self:_setup_scroll_red_dot_listener()
  self:_refresh_scroller_red_dot(true)
end

function M:_ensure_bg_item(strategy)
  if self._bg_item then
    return
  end
  local bg_class = strategy and strategy:get_bg_item_class() or bg_item_class_default
  self._bg_item = self:add_panel(bg_class, self._trans_codex_subtype_bg_item)
end

function M:_ensure_progress_item(strategy)
  if self._progress_item then
    return
  end
  local progress_class = strategy and strategy:get_progress_item_class() or nil
  if not progress_class then
    if not_null(self._trans_codex_subtype_progress_item) then
      UIUtil.set_active(self._trans_codex_subtype_progress_item, false)
    end
    return
  end
  self._progress_item = self:add_panel(progress_class, self._trans_codex_subtype_progress_item)
  if self._sub_type_list_ctl then
    self._sub_type_list_ctl:set_progress_item(self._progress_item)
  end
end

function M:_ensure_list_panel()
  if self._sub_type_list_ctl then
    return
  end
  self._sub_type_list_ctl = self:add_panel(sub_type_list_panel_class, self._trans_collection_list)
  if self._progress_item then
    self._sub_type_list_ctl:set_progress_item(self._progress_item)
  end
end

function M:_has_progress_reward_config(strategy, sub_type_controller)
  if not sub_type_controller then
    return false
  end
  local progress_style = strategy and strategy:get_progress_style(sub_type_controller) or "standard"
  if progress_style == "none" then
    return false
  end
  local sub_type_cfg = sub_type_controller:get_sub_type_cfg()
  if progress_style == "creature_tag" then
    local tag = sub_type_cfg and sub_type_cfg.contenttag or nil
    if tag then
      local reward_list = CsCodexModuleUtil.GetCreatureTagNumRewardListByTag(tag)
      if not_null(reward_list) and reward_list.Count > 0 then
        return true
      end
    end
  elseif progress_style == "tag_num" then
    local reward_type = strategy and strategy:get_tag_num_reward_type() or nil
    local tag
    if reward_type == codex_module.TagNumRewardType.PerTab then
      tag = sub_type_cfg and sub_type_cfg.contenttag or nil
    else
      local maintype = self._type_ctrl and self._type_ctrl.type or nil
      tag = maintype and codex_module:get_main_tag(maintype) or nil
    end
    if tag then
      local reward_list = CsCodexModuleUtil.GetTagNumRewardListByTag(tag)
      if not_null(reward_list) and reward_list.Count > 0 then
        return true
      end
    end
  end
  local sub_type_id = sub_type_cfg and sub_type_cfg.subtype or sub_type_controller.sub_type
  if not sub_type_id then
    return false
  end
  local reward_data = CsCodexModuleUtil.GetSubTypeRewardData(sub_type_id)
  return not_null(reward_data) and not_null(reward_data.ProgressGoalList) and 0 < reward_data.ProgressGoalList.Count
end

function M:_should_show_progress_item(strategy, sub_type_info, sub_type_controller)
  if strategy and strategy.should_show_progress_item and not strategy:should_show_progress_item(sub_type_info) then
    return false
  end
  return self:_has_progress_reward_config(strategy, sub_type_controller)
end

function M:_refresh_progress_item_visible(strategy, sub_type_info, sub_type_controller)
  if not self._progress_item then
    if not_null(self._trans_codex_subtype_progress_item) then
      UIUtil.set_active(self._trans_codex_subtype_progress_item, false)
    end
    return
  end
  local visible = self:_should_show_progress_item(strategy, sub_type_info, sub_type_controller)
  if not_null(self._trans_codex_subtype_progress_item) then
    UIUtil.set_active(self._trans_codex_subtype_progress_item, visible)
  end
  if visible then
    self._progress_item:refresh(sub_type_info, strategy, sub_type_controller, self._type_ctrl)
  else
    self._progress_item:close_tips()
    if self._progress_item._is_expanded then
      self._progress_item:collapse()
    end
  end
end

function M:refresh_sub_type_list(id, sub_type_info)
  if sub_type_info == nil then
    return false
  end
  if self._progress_item then
    self._progress_item:close_tips()
    if self._progress_item._is_expanded then
      self._progress_item:collapse()
    end
  end
  if self._sub_type_list_ctl and self._sub_type_list_ctl._is_gift_tips_showing then
    self._sub_type_list_ctl:close_gift_tips()
  end
  self:_update_fullscreen_visible()
  local strategy = codex_module:get_type_view_strategy(sub_type_info.type)
  self:_ensure_list_panel()
  local tab_title = sub_type_info.sub_type_name
  if self._bg_item then
    self._bg_item:set_tab_title(sub_type_info.type_name, tab_title)
    self._bg_item:set_selected_item_id(id)
  elseif not_null(self._txt_tab_title) then
    UIUtil.set_text(self._txt_tab_title, tab_title)
  end
  local keep_sort = not self._need_reset_sort
  local init_position
  if self._is_return_from_stack and self._curr_pos ~= nil and self._curr_pos.sub_type == sub_type_info.sub_type then
    keep_sort = true
    init_position = self._curr_pos.position
  end
  local sub_type_controller = codex_module:get_sub_type_controller(sub_type_info.type, sub_type_info.sub_type)
  self:_refresh_progress_item_visible(strategy, sub_type_info, sub_type_controller)
  self._sub_type_list_ctl:refresh(sub_type_info, init_position, keep_sort)
  if self._bg_item then
    local sort_mode, sort_order, display_mode = self._sub_type_list_ctl:get_sort_state()
    self._bg_item:init_sort_dropdown(sub_type_info, strategy, sort_mode, sort_order, display_mode)
  end
  self._need_reset_sort = false
  self._curr_pos = {
    sub_type = sub_type_info.sub_type,
    position = init_position
  }
  self._selected_item_id = id
  self._is_return_from_stack = false
  self:_setup_scroll_red_dot_listener()
  self:_refresh_scroller_red_dot(true)
  return true
end

function M:record_curr_position(position, focus_item_id)
  if not self._can_record_pos then
    self._can_record_pos = nil
    return
  end
  if self._curr_pos == nil then
    self._curr_pos = {}
  end
  self._curr_pos.position = position
  self._curr_pos.item_id = focus_item_id
end

function M:_refresh_scroller_red_dot(force)
  if not self._bg_item then
    return
  end
  if not force then
    local now = CS.UnityEngine.Time.realtimeSinceStartup
    if self._last_red_dot_time and now - self._last_red_dot_time < 0.1 then
      return
    end
    self._last_red_dot_time = now
  end
  local has_above, has_below = false, false
  if self._sub_type_list_ctl then
    has_above, has_below = self._sub_type_list_ctl:get_reward_directions()
  end
  self._bg_item:refresh_scroller_red_dot(has_above, has_below)
end

function M:_setup_scroll_red_dot_listener()
  self:_remove_scroll_red_dot_listener()
  if not self._sub_type_list_ctl then
    return
  end
  local sr = self._sub_type_list_ctl:get_active_scroll_rect()
  if is_null(sr) then
    return
  end
  
  function self._scroll_red_dot_cb()
    self._sub_type_list_ctl:track_current_visible_new_items()
    self:_refresh_scroller_red_dot()
  end
  
  sr.onValueChanged:AddListener(self._scroll_red_dot_cb)
  self._scroll_red_dot_sr = sr
  self._sub_type_list_ctl:track_current_visible_new_items()
end

function M:_remove_scroll_red_dot_listener()
  if self._scroll_red_dot_sr and self._scroll_red_dot_cb and not_null(self._scroll_red_dot_sr) then
    self._scroll_red_dot_sr.onValueChanged:RemoveListener(self._scroll_red_dot_cb)
  end
  self._scroll_red_dot_cb = nil
  self._scroll_red_dot_sr = nil
end

function M:on_bg_close_click()
  self:_remove_scroll_red_dot_listener()
  self._need_reset_sort = true
  self:close_self()
end

function M:on_bg_scroll_to_reward(direction)
  if self._sub_type_list_ctl then
    self._sub_type_list_ctl:scroll_to_nearest_reward(direction)
  end
  self:_refresh_scroller_red_dot(true)
end

function M:on_bg_sort_changed(sort_mode, sort_order)
  self:_close_all_floating_ui()
  if self._sub_type_list_ctl then
    self._sub_type_list_ctl:on_sort_changed(sort_mode, sort_order)
  end
  self:_setup_scroll_red_dot_listener()
  self:_refresh_scroller_red_dot(true)
end

function M:on_bg_display_mode_changed(display_mode)
  self:_close_all_floating_ui()
  if self._sub_type_list_ctl then
    self._sub_type_list_ctl:on_display_mode_changed(display_mode)
  end
  self:_setup_scroll_red_dot_listener()
  self:_refresh_scroller_red_dot(true)
end

function M:_close_all_floating_ui()
  if self._progress_item then
    self._progress_item:close_tips()
    if self._progress_item._is_expanded then
      self._progress_item:collapse()
    end
  end
  if self._sub_type_list_ctl and self._sub_type_list_ctl._is_gift_tips_showing then
    self._sub_type_list_ctl:close_gift_tips()
  end
  self:_update_fullscreen_visible()
end

function M:on_progress_expanded()
  if self._bg_item and self._bg_item.set_sort_visible then
    self._bg_item:set_sort_visible(false)
  end
end

function M:on_progress_collapsed()
  if self._bg_item and self._bg_item.set_sort_visible then
    self._bg_item:set_sort_visible(true)
  end
end

return M
