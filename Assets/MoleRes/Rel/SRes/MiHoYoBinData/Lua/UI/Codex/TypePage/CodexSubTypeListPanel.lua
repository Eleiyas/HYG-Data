local M = G.Class("CodexSubTypeListPanel", G.UIPanel)
local base = G.UIPanel
local list_item_ctl_class = "UI/Codex/TypePage/SubTypeListItem"
local set_item_ctl_class = "UI/Codex/TypePage/CodexSetListItem"
local gift_tips_item_class = "UI/Codex/Creature/CodexGiftPreviewTipsItem"
local icon_cache_class = require("UI/Codex/TypePage/CodexIconCache")
local hidden_icon_cache_tick_interval = 0.25

function M:init()
  base.init(self)
  self._sub_type_info = nil
  self._sub_type_controller = nil
  self._all_item_cls = {}
  self._all_item_objs = {}
  self._seen_new_item_ids = {}
  self._visible_new_item_candidates = {}
  self._view_strategy = nil
  self._display_mode = codex_module.CodexDisplayMode.Flat
  self._sort_mode = codex_module.CodexSortMode.Default
  self._sort_order = codex_module.CodexSortOrder.Ascending
  self._active_renderer = nil
  self._renderer_cache = {}
  self._icon_cache = G.New(icon_cache_class)
  self._is_icon_cache_visible = false
  self._icon_rebind_scroller = nil
  self._hidden_icon_cache_timer = nil
  self._hidden_icon_cache_tick = pack(self, M._on_hidden_icon_cache_tick)
  self._progress_item = nil
  self._is_gift_tips_showing = false
  self._gift_tips_package = nil
  self._gift_tips_panel = nil
  self._grouped_state_cache = {}
  self._display_mode_cache = {}
  self._reset_on_next_refresh = false
end

function M:set_progress_item(progress_item)
  self._progress_item = progress_item
end

function M:on_create()
  base.on_create(self)
  self:_init_gift_tips()
  if not_null(self._btn_fullscreen_close) then
    self:bind_callback(self._btn_fullscreen_close, pack(self, M._on_btn_fullscreen_close))
  end
end

function M:on_enable()
  self._is_icon_cache_visible = true
  self._icon_cache:resume_loading()
  self:_stop_hidden_icon_cache_timer()
  base.on_enable(self)
  self:_hide_gift_tips()
end

function M:on_disable()
  self._is_icon_cache_visible = false
  self._icon_rebind_scroller = nil
  self._icon_cache:end_rebind()
  self._icon_cache:pause_loading()
  base.on_disable(self)
  self:_hide_gift_tips()
  self:_stop_hidden_icon_cache_timer()
  if not self._icon_cache:is_empty() then
    self._hidden_icon_cache_timer = CsTimerManagerUtil.StartTimer(hidden_icon_cache_tick_interval, self._hidden_icon_cache_tick, hidden_icon_cache_tick_interval, -1)
  end
end

function M:on_close()
  self._is_icon_cache_visible = false
  self._icon_rebind_scroller = nil
  self._icon_cache:pause_loading()
  self:_stop_hidden_icon_cache_timer()
  self._icon_cache:release()
  base.on_close(self)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._is_icon_cache_visible and self._icon_cache then
    self:_complete_icon_rebind()
    self._icon_cache:update()
  end
end

function M:_complete_icon_rebind()
  if self._icon_rebind_scroller == nil then
    return
  end
  if not is_null(self._icon_rebind_scroller) and self._icon_rebind_scroller.IsFrameLoading then
    return
  end
  self._icon_rebind_scroller = nil
  self._icon_cache:end_rebind()
end

function M:_render_icon_list(renderer, init_position, collapsed_ids)
  self._icon_rebind_scroller = nil
  self._icon_cache:begin_rebind()
  local success, message = pcall(renderer.render, renderer, init_position, collapsed_ids)
  if not success then
    self._icon_cache:end_rebind()
    error(message, 0)
  end
  local scroller = self._display_mode == codex_module.CodexDisplayMode.Grouped and self:get_grouped_scroller() or nil
  if not is_null(scroller) and scroller.IsFrameLoading then
    self._icon_rebind_scroller = scroller
  else
    self._icon_cache:end_rebind()
  end
end

function M:_on_hidden_icon_cache_tick()
  if self._is_icon_cache_visible or self._icon_cache == nil then
    self:_stop_hidden_icon_cache_timer()
    return
  end
  self._icon_cache:update()
  if self._icon_cache:is_empty() then
    self:_stop_hidden_icon_cache_timer()
  end
end

function M:_stop_hidden_icon_cache_timer()
  if self._hidden_icon_cache_timer ~= nil then
    CsTimerManagerUtil.StopTimer(self._hidden_icon_cache_timer)
    self._hidden_icon_cache_timer = nil
  end
end

function M:set_item_icon(image, item_id)
  local item_cfg = item_module:get_cfg_by_id(item_id)
  self._icon_cache:set_image(image, not is_null(item_cfg) and item_cfg.tooltableicon or nil)
end

function M:clear_item_icon(image)
  if self._icon_cache then
    self._icon_cache:clear_image(image)
  end
end

function M:on_destroy()
  self._is_icon_cache_visible = false
  self._icon_rebind_scroller = nil
  self._icon_cache:pause_loading()
  self:_stop_hidden_icon_cache_timer()
  self:_clear_seen_new_items(true)
  base.on_destroy(self)
  self._icon_cache:release()
  self._icon_cache = nil
  for _, renderer in pairs(self._renderer_cache) do
    renderer:close()
  end
  self._active_renderer = nil
  self._renderer_cache = {}
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:record_curr_position(focus_item_id)
  local position = self._active_renderer and self._active_renderer:record_position() or nil
  self.holder:record_curr_position(position, focus_item_id)
end

function M:refresh(sub_type_info, init_position, keep_sort, preserve_seen_new)
  if not preserve_seen_new then
    self:_clear_seen_new_items()
  end
  self:_reset_visible_new_item_candidates()
  local is_reopen = self._reset_on_next_refresh == true
  self._reset_on_next_refresh = false
  if is_reopen then
    if self._active_renderer then
      self._active_renderer:stop_movement()
    end
    self._grouped_state_cache = {}
    init_position = nil
  else
    self:_save_current_grouped_state()
  end
  if keep_sort then
    self:_save_current_display_mode()
  end
  if not self:_init_data(sub_type_info) then
    return false
  end
  self._view_strategy = codex_module:get_type_view_strategy(sub_type_info.type)
  if not keep_sort then
    self._display_mode_cache = {}
    self._display_mode = self._view_strategy:get_default_display_mode(sub_type_info)
    self._sort_mode = self._view_strategy:get_default_sort_mode()
    self._sort_order = self._view_strategy:get_default_sort_order()
    if self._view_strategy:supports_sorting(sub_type_info) and self._sub_type_controller then
      self._sub_type_controller:set_sort_params(self._sort_mode, self._sort_order)
    end
  else
    local cached = self._display_mode_cache[sub_type_info.sub_type]
    if cached ~= nil then
      self._display_mode = cached
    else
      self._display_mode = self._view_strategy:get_default_display_mode(sub_type_info)
    end
    if not self._view_strategy:supports_grouping(sub_type_info) and self._display_mode == codex_module.CodexDisplayMode.Grouped then
      self._display_mode = self._view_strategy:get_default_display_mode(sub_type_info)
    end
    local is_set = self._display_mode == codex_module.CodexDisplayMode.SetFlat
    local expected_mode = self._view_strategy:get_default_display_mode(sub_type_info)
    local should_be_set = expected_mode == codex_module.CodexDisplayMode.SetFlat
    if is_set ~= should_be_set then
      self._display_mode = expected_mode
    end
    if self._view_strategy:supports_sorting(sub_type_info) and self._sub_type_controller then
      self._sub_type_controller:set_sort_params(self._sort_mode, self._sort_order)
    end
  end
  if self._active_renderer then
    self._active_renderer:stop_movement()
  end
  local renderer = self:_get_or_create_renderer()
  self:_switch_renderer(renderer)
  local cached_state = not init_position and self._grouped_state_cache[sub_type_info.sub_type] or nil
  if cached_state then
    self:_render_icon_list(renderer, cached_state.scroll_position, cached_state.collapsed_ids)
  else
    self:_render_icon_list(renderer, init_position)
  end
end

function M:refresh_for_season_change()
  if not self._sub_type_info then
    return
  end
  self:refresh(self._sub_type_info, nil, true, true)
end

function M:scroll_to(position)
  if self._active_renderer and self._active_renderer.scroll_to then
    self._active_renderer:scroll_to(position)
  end
end

function M:scroll_to_item_id(id)
  if self._active_renderer and self._active_renderer.scroll_to_item_id then
    return self._active_renderer:scroll_to_item_id(id)
  end
  return false
end

function M:record_position_value()
  if self._active_renderer and self._active_renderer.record_position then
    return self._active_renderer:record_position()
  end
  return nil
end

function M:has_package_reward()
  if self._display_mode ~= codex_module.CodexDisplayMode.Grouped and self._display_mode ~= codex_module.CodexDisplayMode.SetFlat then
    return false
  end
  if not self._sub_type_controller then
    return false
  end
  local all_data = self._sub_type_controller._item_id_to_data_tbl
  if not all_data then
    return false
  end
  for _, data in pairs(all_data) do
    if data.IsPackage then
      local suite_data = data.ServerData.Suite
      if not_null(suite_data) and suite_data.CompleteTime > 0 and not suite_data.IsCompleteRewardTaken then
        return true
      end
    end
  end
  return false
end

function M:scroll_to_first_reward_package()
  if self._active_renderer and self._active_renderer.scroll_to_first_reward_package then
    return self._active_renderer:scroll_to_first_reward_package()
  end
  return false
end

function M:get_reward_directions()
  if self._display_mode ~= codex_module.CodexDisplayMode.Grouped and self._display_mode ~= codex_module.CodexDisplayMode.SetFlat then
    return false, false
  end
  if self._active_renderer and self._active_renderer.get_reward_directions then
    return self._active_renderer:get_reward_directions()
  end
  return false, false
end

function M:scroll_to_nearest_reward(direction)
  if self._active_renderer and self._active_renderer.scroll_to_nearest_reward then
    return self._active_renderer:scroll_to_nearest_reward(direction)
  end
  return false
end

function M:get_active_scroll_rect()
  if self._display_mode == codex_module.CodexDisplayMode.Grouped then
    return self._scrollrect_grouped
  elseif self._display_mode == codex_module.CodexDisplayMode.SetFlat then
    return self._scrollrect_set
  end
  return self._scrollrect_flat
end

function M:get_flat_scroller()
  return self._scrolllist_flat
end

function M:get_flat_scroll_rect()
  return self._scrollrect_flat
end

function M:get_grouped_scroller()
  return self._scrolllist_grouped
end

function M:get_grouped_scroll_rect()
  return self._scrollrect_grouped
end

function M:get_grouped_root()
  return self._scrolllist_grouped
end

function M:get_set_scroller()
  return self._scrolllist_set
end

function M:get_set_scroll_rect()
  return self._scrollrect_set
end

function M:_get_or_create_renderer()
  local cls = self._view_strategy:get_list_renderer_class(self._display_mode)
  if not self._renderer_cache[cls] then
    self._renderer_cache[cls] = G.New(cls, self)
  end
  return self._renderer_cache[cls]
end

function M:_switch_renderer(renderer)
  if self._active_renderer == renderer then
    return
  end
  if self._active_renderer then
    self._active_renderer:deactivate()
  end
  self._active_renderer = renderer
end

function M:_save_current_grouped_state()
  if not self._active_renderer or not self._sub_type_info then
    return
  end
  if not self._active_renderer.save_grouped_state then
    return
  end
  local state = self._active_renderer:save_grouped_state()
  if state then
    self._grouped_state_cache[self._sub_type_info.sub_type] = state
  end
end

function M:_save_current_display_mode()
  if not self._sub_type_info then
    return
  end
  self._display_mode_cache[self._sub_type_info.sub_type] = self._display_mode
end

function M:clear_grouped_state_cache()
  self._grouped_state_cache = {}
  self._display_mode_cache = {}
end

function M:notify_page_closed()
  self:_clear_seen_new_items()
  self:_reset_visible_new_item_candidates()
  if self._active_renderer then
    self._active_renderer:stop_movement()
  end
  self._grouped_state_cache = {}
  self._display_mode_cache = {}
  self._reset_on_next_refresh = true
end

function M:register_visible_new_item_candidate(data, trans)
  if is_null(trans) then
    return
  end
  local obj_id = trans:GetInstanceID()
  self._visible_new_item_candidates[obj_id] = nil
  if is_null(data) or is_null(data.IdCfg) then
    return
  end
  local item_id = data.IdCfg.id
  if 0 < item_id and codex_module:is_new_item(item_id) then
    self._visible_new_item_candidates[obj_id] = {data = data, trans = trans}
    self:track_current_visible_new_items()
  end
end

local function get_world_rect(rect_trans)
  local corners = CsUIUtil.GetWorldCorners(rect_trans)
  if is_null(corners) or corners.Count < 4 then
    return nil
  end
  local min_x, max_x = corners[0].x, corners[0].x
  local min_y, max_y = corners[0].y, corners[0].y
  for i = 1, corners.Count - 1 do
    local corner = corners[i]
    min_x = math.min(min_x, corner.x)
    max_x = math.max(max_x, corner.x)
    min_y = math.min(min_y, corner.y)
    max_y = math.max(max_y, corner.y)
  end
  return min_x, min_y, max_x, max_y
end

function M:track_current_visible_new_items()
  local scroll_rect = self:get_active_scroll_rect()
  if is_null(scroll_rect) or is_null(scroll_rect.viewport) then
    return
  end
  local view_min_x, view_min_y, view_max_x, view_max_y = get_world_rect(scroll_rect.viewport)
  if view_min_x == nil then
    return
  end
  for obj_id, candidate in pairs(self._visible_new_item_candidates) do
    local trans = candidate.trans
    if is_null(trans) then
      self._visible_new_item_candidates[obj_id] = nil
    elseif trans.gameObject.activeInHierarchy then
      local item_id = candidate.data.IdCfg.id
      if not codex_module:is_new_item(item_id) then
        self._visible_new_item_candidates[obj_id] = nil
      else
        local item_min_x, item_min_y, item_max_x, item_max_y = get_world_rect(trans)
        local is_visible = item_min_x ~= nil and view_min_x <= item_max_x and view_max_x >= item_min_x and view_min_y <= item_max_y and view_max_y >= item_min_y
        if is_visible then
          self._seen_new_item_ids[item_id] = true
          self._visible_new_item_candidates[obj_id] = nil
        end
      end
    end
  end
end

function M:_reset_visible_new_item_candidates()
  table.clear(self._visible_new_item_candidates)
end

function M:_clear_seen_new_items(skip_ui_refresh)
  local has_cleared = false
  for item_id, _ in pairs(self._seen_new_item_ids) do
    if codex_module:is_new_item(item_id) then
      red_point_module:record_with_id(codex_module.red_point_type_data, item_id)
      has_cleared = true
    end
  end
  table.clear(self._seen_new_item_ids)
  self:_reset_visible_new_item_candidates()
  if not skip_ui_refresh and has_cleared and self.holder and self.holder._bg_item then
    self.holder._bg_item:refresh_red_points()
  end
end

function M:_init_data(sub_type_info)
  if sub_type_info == nil then
    return false
  end
  self._sub_type_info = sub_type_info
  self._sub_type_controller = codex_module:get_sub_type_controller(sub_type_info.type, sub_type_info.sub_type)
  return self._sub_type_controller ~= nil
end

function M:_refresh_item(trans, index)
  index = index + 1
  local data = self._sub_type_controller:get_data_by_sequence(index)
  local group_index, local_sequence = self._sub_type_controller:global_to_group_sequence(index)
  local item_obj_id = trans:GetInstanceID()
  local item_data = {
    item_obj_id = item_obj_id,
    data = data,
    sequence = local_sequence,
    group_index = group_index
  }
  local ctl_item
  if self._all_item_cls[item_obj_id] ~= nil then
    ctl_item = self._all_item_cls[item_obj_id]
  else
    local item_class = self:_get_item_class()
    ctl_item = self:add_panel(item_class, trans)
    self._all_item_cls[item_obj_id] = ctl_item
  end
  ctl_item:refresh(item_data)
  self:register_visible_new_item_candidate(data, trans)
end

function M:_get_item_class()
  if self._display_mode == codex_module.CodexDisplayMode.SetFlat then
    return set_item_ctl_class
  end
  return list_item_ctl_class
end

function M:_refresh_group_header(trans, group_index)
  UIUtil.set_active(trans, false)
end

function M:set_list_mode(display_mode, sort_mode, sort_order)
  if not self._view_strategy or not self._view_strategy:supports_sorting(self._sub_type_info) then
    return
  end
  local display_changed = display_mode ~= nil and display_mode ~= self._display_mode
  local sort_changed = sort_mode ~= nil and sort_mode ~= self._sort_mode
  local order_changed = sort_order ~= nil and sort_order ~= self._sort_order
  if not display_changed and not sort_changed and not order_changed then
    return
  end
  self:_clear_seen_new_items()
  if sort_mode ~= nil then
    self._sort_mode = sort_mode
  end
  if sort_order ~= nil then
    self._sort_order = sort_order
  end
  if display_mode ~= nil then
    self._display_mode = display_mode
  end
  if self._sub_type_controller and (sort_changed or order_changed or display_changed) then
    self._sub_type_controller:set_sort_params(self._sort_mode, self._sort_order, display_changed)
  end
  if self._active_renderer then
    self._active_renderer:stop_movement()
  end
  local renderer = self:_get_or_create_renderer()
  self:_switch_renderer(renderer)
  self:_render_icon_list(renderer)
end

function M:set_creature_list_mode(display_mode, sort_mode, sort_order)
  self:set_list_mode(display_mode, sort_mode, sort_order)
end

function M:on_sort_changed(sort_mode, sort_order)
  self:set_list_mode(nil, sort_mode, sort_order)
end

function M:on_display_mode_changed(display_mode)
  self:set_list_mode(display_mode, nil, nil)
end

function M:get_sort_state()
  return self._sort_mode, self._sort_order, self._display_mode
end

function M:toggle_progress_tips(cfg, anchor_rect)
  if self._progress_item then
    self._progress_item:toggle_progress_tips(cfg, anchor_rect)
  end
end

function M:toggle_creature_tag_reward_tips(reward_data, anchor_rect)
  if self._progress_item then
    self._progress_item:toggle_creature_tag_reward_tips(reward_data, anchor_rect)
  end
end

function M:toggle_gift_tips(package_data, anchor_trans)
  if self._is_gift_tips_showing and self._gift_tips_package == package_data then
    self:_hide_gift_tips()
  else
    self:_show_gift_tips(package_data, anchor_trans)
  end
end

function M:claim_all_progress_rewards()
  if self._progress_item then
    self._progress_item:claim_all_progress_rewards()
  end
end

function M:_close_progress_tips()
  if self._progress_item then
    self._progress_item:_close_progress_tips()
  end
end

function M:_init_gift_tips()
  if is_null(self._gift_preview_tips) then
    return
  end
  self._gift_tips_panel = self:add_panel(gift_tips_item_class, self._gift_preview_tips)
  UIUtil.set_active(self._gift_preview_tips, false)
end

function M:_show_gift_tips(package_data, anchor_trans)
  if is_null(self._gift_preview_tips) or not self._gift_tips_panel then
    return
  end
  self._is_gift_tips_showing = true
  self._gift_tips_package = package_data
  if not_null(anchor_trans) then
    local world_pos = anchor_trans.position
    local tips_parent = self._gift_preview_tips.parent
    local local_pos = tips_parent:InverseTransformPoint(world_pos)
    self._gift_preview_tips.localPosition = Vector3(local_pos.x, local_pos.y - 50, 0)
  end
  local reward_pool_id = package_data.CodexCfg and package_data.CodexCfg.suiterewardpoolid or 0
  self._gift_tips_panel:refresh(reward_pool_id)
  UIUtil.set_active(self._gift_preview_tips, true)
  self:_update_fullscreen_close_visible()
end

function M:_hide_gift_tips()
  self._is_gift_tips_showing = false
  self._gift_tips_package = nil
  if not_null(self._gift_preview_tips) then
    UIUtil.set_active(self._gift_preview_tips, false)
  end
  self:_update_fullscreen_close_visible()
end

function M:_is_sort_dropdown_showing()
  local bg_item = self.holder and self.holder._bg_item
  return bg_item and bg_item._is_dropdown_showing or false
end

function M:_update_fullscreen_close_visible()
  if is_null(self._btn_fullscreen_close) then
    return
  end
  local needed = self._is_gift_tips_showing or self._progress_item and (self._progress_item._is_progress_tips_showing or self._progress_item._is_icon_tips_showing) or self._progress_item and self._progress_item._is_expanded or self:_is_sort_dropdown_showing()
  UIUtil.set_active(self._btn_fullscreen_close, needed)
end

function M:close_gift_tips()
  self:_hide_gift_tips()
end

function M:_on_btn_fullscreen_close()
  local bg_item = self.holder and self.holder._bg_item
  local has_tips = not (not self._is_gift_tips_showing and self._progress_item) or self._progress_item._is_progress_tips_showing or self._progress_item._is_icon_tips_showing
  if has_tips then
    self:_hide_gift_tips()
    self:_close_progress_tips()
  elseif self:_is_sort_dropdown_showing() then
    if bg_item then
      bg_item:_close_dropdown()
    end
  elseif self._progress_item and self._progress_item._is_expanded then
    self._progress_item:collapse()
  end
  self:_update_fullscreen_close_visible()
end

return M
