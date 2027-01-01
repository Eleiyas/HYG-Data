local M = G.Class("LeMiFootprintAchievePanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LeMiAchieve/LeMiFootprintAchievePanel"
end

function M:on_create()
  base.on_create(self)
  self:_init_lemi_achieve_config()
  self._first_tab_items = {}
  self:_create_first_tab_items()
  self:_add_ui_listener()
  self._cache_height_infos = {}
  self._cache_second_tab_unlock = {}
  self._select_main_group = nil
  self._achieve_group_panel_items = {}
  self._achieve_group_tab_items = {}
  self._anim_achieve_group_tab_items = {}
  self._cache_achieve_group_tab_items = {}
  self._valid_show_datas = {}
  self._reward_achieve_id_map = {}
  self._first_tab_items[1]:select_tab()
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_view(true)
end

function M:on_disable()
  base.on_disable(self)
  self:clear_reward_achieve_id_map()
end

function M:on_destroy()
  base.on_destroy(self)
  self._grid_scroll:UnregisterValueChangeAction()
  self._grid_scroll:Close()
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.finish_achieve_rsp, function(ret_code, achieve_id)
    if ret_code == 0 then
      self._playing_reward_achieve_id = achieve_id
      self._is_playing_reward_effect = true
      self:stop_scroll_movement()
      self:_refresh_view(false)
      self._is_playing_reward_effect = false
      self._playing_reward_achieve_id = nil
      self:clear_reward_achieve_id(achieve_id)
    else
      self:clear_reward_achieve_id(achieve_id)
      self:_refresh_view(false)
    end
  end)
end

function M:_add_ui_listener()
  self._grid_scroll:RegisterValueChangeAction(pack(self, M._on_scroll_value_change))
  self:bind_callback(self._btn_position_down, pack(self, M._on_btn_position_click))
  self:bind_callback(self._btn_position_up, pack(self, M._on_btn_position_click))
end

function M:_on_scroll_value_change()
  local show_index, title_index = 0, 0
  local scroll_y = self._scroll_rect.content.anchoredPosition.y
  local offset = scroll_y + 1
  for index, height in ipairs(self._cache_height_infos) do
    if 0 < offset then
      title_index = index
    end
    offset = offset - height.y
    if offset < 0 and show_index == 0 then
      show_index = index
    end
  end
  if self._valid_show_datas[show_index] then
    local main_group_id = self._valid_show_datas[show_index].main_group_id
    local group_id = self._valid_show_datas[show_index].group_id
    for _, first_tab_item in ipairs(self._first_tab_items) do
      if first_tab_item:get_extra_data().main_group_id == main_group_id then
        first_tab_item:select_by_scroll()
        for _, group_tab_item in ipairs(self._achieve_group_tab_items) do
          if group_tab_item:get_extra_data().group_id == group_id then
            group_tab_item:select_by_scroll()
            break
          end
        end
        break
      end
    end
  end
  local show_fixed_title = 1 < scroll_y and self._valid_show_datas[title_index] ~= nil
  UIUtil.set_active(self._trans_fixed_title, show_fixed_title)
  local padding = self._scroll_mask.padding
  if show_fixed_title then
    self:_refresh_fixed_title(title_index, self._valid_show_datas[title_index])
    padding.w = self._trans_fixed_title.rect.height
  else
    padding.w = 0
  end
  self._scroll_mask.padding = padding
  self:_refresh_position_button()
end

function M:_refresh_fixed_title(index, show_data)
  if self._cache_fixed_group_id == show_data.group_id then
    return
  end
  self._cache_fixed_group_id = show_data.group_id
  UIUtil.set_text(self._txt_fixed_index, string.format("%02d", index))
  local first_achieve_id = show_data.achieve_ids[1]
  local cfg = le_mi_achievement_module:get_achieve_group_cfg_by_id(first_achieve_id)
  UIUtil.set_text_by_id(self._txt_fixed_title, cfg.groupidname)
  UIUtil.set_text_by_id(self._txt_fixed_sub_title, cfg.maingroupname)
  UIUtil.set_image(self._img_fixed_icon, cfg.tabicon, self:get_load_proxy())
  local finish_num, total_num = 0, 0
  for _, achieve_id in ipairs(show_data.achieve_ids) do
    local achieve_cfgs = dic_to_list_table(ExcelDataUtil.get_value(typeof(BLeMiAchieveCfg), achieve_id))
    total_num = total_num + #achieve_cfgs
    local achieve_data = le_mi_achievement_module:get_cur_achieve_data_by_id(achieve_id)
    if achieve_data.IsAllRewardTaken then
      finish_num = finish_num + #achieve_cfgs
    else
      finish_num = finish_num + (achieve_data.GroupStepId - 1)
    end
  end
  UIUtil.set_text(self._txt_fixed_finish_num, finish_num)
  UIUtil.set_text(self._txt_fixed_total_num, "/" .. total_num)
end

function M:_on_btn_position_click()
  if self._reward_position_y then
    self:stop_scroll_movement()
    self._grid_scroll._grid:DOAnchorPosY(self._reward_position_y, 0.5):SetEase(Ease.OutQuad):OnComplete(function()
      self:_refresh_position_button()
    end)
    return
  end
  UIUtil.show_tips_by_text_id("Lemi_CannotOperate")
end

function M:_index_to_position(index)
  local res = 0
  for i = 1, index - 1 do
    res = res + self._cache_height_infos[i].y + self._grid_scroll._spacing.y
  end
  return res
end

function M:_create_first_tab_items()
  local main_group_ids = {}
  for main_group, _ in pairs(self._achieve_config) do
    table.insert(main_group_ids, main_group)
  end
  table.sort(main_group_ids)
  self._main_group_ids = main_group_ids
  for index, id in ipairs(main_group_ids) do
    local go = UIUtil.load_prefab_set_parent(self._rect_first_tab_item, self._rect_first_tab_parent)
    local item = self:add_panel("UI/LeMiAchieve/LeMiFootprintAchieveFirstTabItem", go, {index = index, main_group_id = id})
    table.insert(self._first_tab_items, item)
  end
end

function M:change_first_tab_selected(index, force_refresh)
  if not (self._select_main_group ~= self._main_group_ids[index] or force_refresh) or #self._valid_show_datas == 0 then
    return
  end
  self._select_main_group = self._main_group_ids[index]
  for _, item in ipairs(self._achieve_group_tab_items) do
    if not self._is_playing_reward_effect then
      item:play_hide_anim()
      table.insert(self._anim_achieve_group_tab_items, item)
    else
      self:on_group_tab_hide_complete(item)
    end
  end
  table.clear(self._achieve_group_tab_items)
  self:_refresh_group_tab_items(index)
end

function M:change_second_tab_selected(index)
  local first_group_tab_data = self._achieve_group_tab_items[index] and self._achieve_group_tab_items[index]:get_extra_data()
  if first_group_tab_data then
    self:move_to_index(self._select_main_group, first_group_tab_data.group_id)
  end
end

function M:_refresh_group_tab_items(first_tab_index)
  local show_datas = {}
  for index, data in ipairs(self._valid_show_datas) do
    if data.main_group_id == self._select_main_group then
      table.insert(show_datas, {
        index = index,
        local_index = #show_datas + 1,
        group_id = data.group_id
      })
    end
  end
  for i = 1, #show_datas do
    local item = self._achieve_group_tab_items[i]
    if not item then
      for anim_index = #self._anim_achieve_group_tab_items, 1, -1 do
        local anim_item = self._anim_achieve_group_tab_items[anim_index]
        local anim_data = anim_item:get_extra_data()
        if anim_data and anim_data.main_group_id == self._select_main_group and anim_data.group_id == show_datas[i].group_id then
          item = anim_item
          table.remove(self._anim_achieve_group_tab_items, anim_index)
          item:cancel_hide_anim()
          break
        end
      end
    end
    item = item or table.remove(self._cache_achieve_group_tab_items)
    if not item then
      local go = UIUtil.load_prefab_set_parent(self._rect_second_tab_item, self._rect_second_tab_parent)
      item = self:add_panel("UI/LeMiAchieve/LeMiFootprintAchieveGroupTabItem", go)
    end
    self._achieve_group_tab_items[i] = item
    item:set_extra_data({
      index = show_datas[i].index,
      local_index = show_datas[i].local_index,
      is_last = i == #show_datas,
      main_group_id = self._select_main_group,
      group_id = show_datas[i].group_id
    })
    item.trans:SetParent(self._rect_second_tab_parent)
    item:refresh_view()
  end
  for i = #self._achieve_group_tab_items, #show_datas + 1, -1 do
    self._achieve_group_tab_items[i]:set_extra_data(nil)
    self._achieve_group_tab_items[i]:refresh_view()
    table.insert(self._cache_achieve_group_tab_items, self._achieve_group_tab_items[i])
    table.remove(self._achieve_group_tab_items, i)
  end
  local sibling_index = math.huge
  for _, first_tab_item in ipairs(self._first_tab_items) do
    sibling_index = math.min(sibling_index, first_tab_item.trans:GetSiblingIndex())
  end
  for index, first_tab_item in ipairs(self._first_tab_items) do
    first_tab_item.trans:SetSiblingIndex(sibling_index)
    sibling_index = sibling_index + 1
    local main_group_id = first_tab_item:get_extra_data().main_group_id
    for _, group_tab_item in ipairs(self._anim_achieve_group_tab_items) do
      local extra_data = group_tab_item:get_extra_data()
      if extra_data and extra_data.main_group_id == main_group_id then
        group_tab_item.trans:SetSiblingIndex(sibling_index)
        sibling_index = sibling_index + 1
      end
    end
    if index == first_tab_index then
      for _, group_tab_item in ipairs(self._achieve_group_tab_items) do
        group_tab_item.trans:SetSiblingIndex(sibling_index)
        sibling_index = sibling_index + 1
      end
    end
  end
  Canvas.ForceUpdateCanvases()
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._rect_second_tab_parent)
  for _, item in ipairs(self._achieve_group_tab_items) do
    if not self._is_playing_reward_effect then
      item:play_show_anim()
    else
      item:set_enter_anim_finished()
    end
  end
end

function M:on_group_tab_hide_complete(item)
  for index = #self._anim_achieve_group_tab_items, 1, -1 do
    if self._anim_achieve_group_tab_items[index] == item then
      table.remove(self._anim_achieve_group_tab_items, index)
      break
    end
  end
  if not is_null(item.trans) and self._rect_hide_pool then
    item.trans:SetParent(self._rect_hide_pool)
  end
  table.insert(self._cache_achieve_group_tab_items, item)
end

function M:_refresh_view(is_init)
  self:_check_data_valid()
  self:_calc_height_infos()
  local first_tab_index = 1
  if not is_init and self._select_main_group then
    for index, main_group_id in ipairs(self._main_group_ids) do
      if main_group_id == self._select_main_group then
        first_tab_index = index
        break
      end
    end
  end
  self:change_first_tab_selected(first_tab_index, not is_init)
  if is_init then
    self._grid_scroll:Init(pack(self, M._refresh_achieve_type), #self._cache_height_infos, self._cache_height_infos)
  else
    self._grid_scroll:RefreshCurrent()
  end
  self:_refresh_tab_red_point()
  if is_init and self._pending_move_achieve_id then
    local pending_id = self._pending_move_achieve_id
    self._pending_move_achieve_id = nil
    self:move_to_achieve(pending_id)
  end
end

function M:_check_data_valid()
  table.clear(self._valid_show_datas)
  for _, main_group_id in ipairs(self._main_group_ids) do
    for group_id, achieve_ids in pairs(self._achieve_config[main_group_id]) do
      local show_achieve_ids = {}
      for _, achieve_id in ipairs(achieve_ids) do
        local server_data = le_mi_achievement_module:get_cur_achieve_data_by_id(achieve_id)
        if server_data and (server_data.IsAllRewardTaken or server_data.IsDisplay) and not le_mi_achievement_module:achieve_is_hide(achieve_id) then
          table.insert(show_achieve_ids, achieve_id)
        end
      end
      if 0 < #show_achieve_ids then
        table.insert(self._valid_show_datas, {
          main_group_id = main_group_id,
          group_id = group_id,
          achieve_ids = show_achieve_ids
        })
      end
    end
  end
  table.sort(self._valid_show_datas, function(a, b)
    if a.main_group_id ~= b.main_group_id then
      return a.main_group_id < b.main_group_id
    end
    return a.group_id < b.group_id
  end)
end

function M:_calc_height_infos()
  table.clear(self._cache_height_infos)
  local layout = self._achieve_layout
  local column_count = math.max(1, math.floor((layout.transform.rect.width - layout.padding.horizontal + layout.spacing.x) / (layout.cellSize.x + layout.spacing.x)))
  for _, data in ipairs(self._valid_show_datas) do
    local achieve_ids = data.achieve_ids
    local count = #achieve_ids
    local height = math.ceil(count / column_count) * (layout.cellSize.y + layout.spacing.y) - layout.spacing.y + layout.padding.vertical - layout.transform.anchoredPosition.y
    table.insert(self._cache_height_infos, Vector2(layout.transform.rect.width, height))
  end
end

function M:_refresh_achieve_type(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local item = self._achieve_group_panel_items[instance_id]
  if not item then
    item = self:add_panel("UI/LeMiAchieve/LeMiFootprintAchieveGroupPanel", trans)
    self._achieve_group_panel_items[instance_id] = item
  end
  local show_data = self._valid_show_datas[index]
  item:set_extra_data({
    index = index,
    main_group_id = show_data.main_group_id,
    group_id = show_data.group_id,
    achieve_ids = show_data.achieve_ids
  })
  item:refresh_view()
end

function M:_init_lemi_achieve_config()
  self._achieve_config = le_mi_achievement_module:get_all_achieve_dict()
end

function M:set_init_achieve(achieve_id)
  self._pending_move_achieve_id = achieve_id
end

function M:move_to_achieve(achieve_id)
  if not achieve_id then
    return
  end
  local data = le_mi_achievement_module:get_achieve_group_cfg_by_id(achieve_id)
  if data then
    self:change_first_tab_selected(data.maingroup)
    for index, show_data in ipairs(self._valid_show_datas) do
      for achieve_index, aid in ipairs(show_data.achieve_ids) do
        if aid == achieve_id then
          self:stop_scroll_movement()
          local position_y = self:_index_to_position(index)
          local _, item = next(self._achieve_group_panel_items)
          local offset = item:get_offset_by_index(achieve_index)
          local pos = self._grid_scroll._grid.anchoredPosition
          self._grid_scroll._grid.anchoredPosition = Vector2(pos.x, position_y + offset)
          return
        end
      end
    end
  end
end

function M:move_to_index(main_group_id, group_id)
  self:stop_scroll_movement()
  for index, data in ipairs(self._valid_show_datas) do
    if data.main_group_id == main_group_id and data.group_id == group_id then
      self._grid_scroll:MoveTo(index - 1)
      break
    end
  end
end

function M:_refresh_tab_red_point()
  self._reward_position_y, self._reward_item_position_list, self._reward_item_height = self:_get_reward_position_info()
  self:_refresh_position_button()
  for _, item in ipairs(self._first_tab_items) do
    item:refresh_red_point()
  end
  for _, item in ipairs(self._achieve_group_tab_items) do
    item:refresh_red_point()
  end
end

function M:_get_reward_position_info()
  local _, item = next(self._achieve_group_panel_items)
  if not item then
    return nil
  end
  local position_list = {}
  local reward_position_y
  local grid_offset_y = -self._achieve_layout.transform.anchoredPosition.y
  for index, data in ipairs(self._valid_show_datas) do
    for achieve_index, achieve_id in ipairs(data.achieve_ids) do
      if le_mi_achievement_module:achieve_is_can_get(achieve_id) then
        local position_y = self:_index_to_position(index) + item:get_offset_by_index(achieve_index)
        reward_position_y = reward_position_y or position_y
        table.insert(position_list, position_y + grid_offset_y)
      end
    end
  end
  return reward_position_y, position_list, self._achieve_layout.cellSize.y
end

function M:_refresh_position_button()
  local show_redpoint = self._reward_position_y ~= nil
  local scroll_y = self._grid_scroll._grid.anchoredPosition.y
  local visible_top = scroll_y + self._scroll_mask.padding.w
  local visible_bottom = scroll_y + self._scroll_rect.viewport.rect.height - self._scroll_mask.padding.y
  local nearest_position_y
  local nearest_distance = math.huge
  if show_redpoint then
    for _, position_y in ipairs(self._reward_item_position_list) do
      if visible_top < position_y + self._reward_item_height and position_y < visible_bottom then
        show_redpoint = false
        break
      end
      local distance = math.max(visible_top - position_y - self._reward_item_height, position_y - visible_bottom, 0)
      if nearest_distance > distance then
        nearest_distance = distance
        nearest_position_y = position_y
      end
    end
  end
  if show_redpoint and nearest_position_y then
    self._reward_position_y = nearest_position_y + self._achieve_layout.transform.anchoredPosition.y
  end
  local is_up = show_redpoint and nearest_position_y ~= nil and visible_top > nearest_position_y
  UIUtil.set_active(self._btn_position_up, is_up)
  UIUtil.set_active(self._btn_position_down, show_redpoint and not is_up)
  self._position_redpoint_up:ShowRedPoint(is_up and RedPointType.GiftRP or RedPointType.None)
  self._position_redpoint_down:ShowRedPoint(not (not show_redpoint or is_up) and RedPointType.GiftRP or RedPointType.None)
end

function M:stop_scroll_movement()
  UIUtil.find_scroll_rect(self._grid_scroll):StopMovement()
end

function M:set_reward_achieve_id(achieve_id)
  self._reward_achieve_id_map[achieve_id] = true
end

function M:clear_reward_achieve_id_map()
  table.clear(self._reward_achieve_id_map)
end

function M:clear_reward_achieve_id(achieve_id)
  self._reward_achieve_id_map[achieve_id] = nil
end

function M:get_reward_achieve_id(achieve_id)
  return self._reward_achieve_id_map[achieve_id]
end

function M:can_play_reward_effect(achieve_id)
  return self._is_playing_reward_effect and self._playing_reward_achieve_id == achieve_id and self._reward_achieve_id_map[achieve_id] == true
end

function M:ensure_need_offset(min, max)
  local offset = -self._tab_scroll_rect.content.anchoredPosition.y
  local viewport_height = self._tab_scroll_rect.viewport.rect.height
  if min <= offset and max >= offset - viewport_height then
    return
  end
  if min > offset then
    local anchored_pos = self._tab_scroll_rect.content.anchoredPosition
    anchored_pos.y = -min
    self._tab_scroll_rect.content.anchoredPosition = anchored_pos
  else
    local anchored_pos = self._tab_scroll_rect.content.anchoredPosition
    anchored_pos.y = -max - viewport_height
    self._tab_scroll_rect.content.anchoredPosition = anchored_pos
  end
end

return M
