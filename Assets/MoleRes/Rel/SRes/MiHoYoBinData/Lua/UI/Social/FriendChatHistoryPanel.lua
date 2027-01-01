local M = G.Class("FriendChatHistoryPanel", G.UIPanel)
local base = G.UIPanel
local ChatItemCls = "UI/Social/FriendChatHistoryItem"
local RED_DOT_REFRESH_INTERVAL = 0.1

function M:init()
  base.init(self)
  self._cache_read_sequence = 0
  self._cache_request_sequence = 0
  self._height_infos = {}
  self._prefix_heights = {}
  self._last_item_count = 0
  self._claimable_gift_indexes = {}
  self._unloaded_claimable_sequence = nil
  self._pending_gift_jump_sequence = nil
  self._last_red_dot_time = 0
  self._lifecycle_token = {is_destroyed = false}
  
  function self._on_translation_done(unit)
    if self._lifecycle_token.is_destroyed then
      return
    end
    self:_on_translation_updated(unit)
  end
end

function M:on_create()
  base.on_create(self)
  self._cache_chat_item = self:add_panel(ChatItemCls, self._chat_item)
  self._chat_items = {}
  self._scroll:RegisterValueChangeAction(pack(self, M._on_scroll_value_change))
  if not_null(self._btn_scroller_red_dot) then
    self:bind_callback(self._btn_scroller_red_dot, pack(self, M._on_scroller_red_dot_up_click))
  end
  if not_null(self._btn_scroller_red_dot_down) then
    self:bind_callback(self._btn_scroller_red_dot_down, pack(self, M._on_scroller_red_dot_down_click))
  end
  if not_null(self._tog_translate) then
    self:bind_callback(self._tog_translate, pack(self, M._on_translate_toggle_changed))
  end
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_translate_toggle()
  self:rebuild_from_cache()
  self:_refresh_scroller_red_dot(true)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  if self._lifecycle_token ~= nil then
    self._lifecycle_token.is_destroyed = true
  end
  base.on_destroy(self)
  self._scroll:UnregisterValueChangeAction()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnSocialGiftInboxChanged, function()
    self:_rebuild_claimable_gift_indexes()
    self:_refresh_scroller_red_dot(true)
  end)
end

function M:set_extra_data(data)
  base.set_extra_data(self, data)
  if not self._extra_data then
    return
  end
  self._extra_data.chat_list = chat_module:build_chat_display_list(self.holder and self.holder:get_cur_uid() or 0, self._extra_data.chat_list)
  self:calc_height_infos()
  self:_rebuild_claimable_gift_indexes()
end

function M:rebuild_from_cache()
  local cur_uid = self.holder and self.holder:get_cur_uid() or nil
  if cur_uid == nil or cur_uid <= 0 then
    return
  end
  self:set_extra_data({
    chat_list = chat_module:get_chat_list(cur_uid) or {}
  })
  self:refresh_view(0 < (self._last_item_count or 0))
end

function M:calc_height_infos()
  UIUtil.set_active(self._obj_hide_parent, true)
  local chat_list = self._extra_data.chat_list
  self._last_total_height = self._prefix_heights[#self._prefix_heights]
  table.clear(self._height_infos)
  table.clear(self._prefix_heights)
  local accum = -self._scroll._spacing.y
  for index = 1, #chat_list do
    local height_vector = self:_measure_item(index)
    table.insert(self._height_infos, height_vector)
    accum = accum + self._scroll._spacing.y + height_vector.y
    table.insert(self._prefix_heights, accum)
  end
  self._cache_chat_item:clear()
  UIUtil.set_active(self._obj_hide_parent, false)
end

function M:_measure_item(index)
  local chat_list = self._extra_data.chat_list
  self._cache_chat_item:set_extra_data({
    chat_unit = chat_list[index],
    pre_chat_unit = 1 < index and chat_list[index - 1] or nil
  })
  return self._cache_chat_item:calc_height_info()
end

function M:refresh_view(keep_position)
  local count = #self._height_infos
  self._is_refreshing = true
  self:_refresh_translate_toggle()
  local cur_uid = self.holder and self.holder:get_cur_uid() or nil
  local reason = cur_uid and chat_module:consume_last_update_reason(cur_uid) or nil
  if reason == "gift_record_update" and 0 < count and count == (self._last_item_count or 0) and self._prefix_heights[count] == self._last_total_height then
    self._scroll:RefreshCurrent()
    self._is_refreshing = false
    self:_refresh_scroller_red_dot(true)
    return
  end
  if (reason == "pull_history" or reason == "gift_record_update" or keep_position) and 0 < count then
    local old_count = self._last_item_count or 0
    local added = count - old_count
    local old_pos_y = self._content_trans and self._content_trans.anchoredPosition.y or 0
    self._scroll:Init(pack(self, M._refresh_chat_item), count, self._height_infos)
    local restored_y = old_pos_y
    if 0 < added then
      restored_y = old_pos_y + self._prefix_heights[added] + self._scroll._spacing.y
    end
    if self._content_trans then
      local pos = self._content_trans.anchoredPosition
      pos.y = restored_y
      self._content_trans.anchoredPosition = pos
    end
  else
    self._scroll:Init(pack(self, M._refresh_chat_item), count, self._height_infos)
    self._scroll:MoveToEnd()
  end
  self._scroll:RefreshCurrent()
  self._is_refreshing = false
  self._last_item_count = count
  self:_try_consume_pending_gift_jump()
  self:_refresh_scroller_red_dot(true)
end

function M:_refresh_chat_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local item = self._chat_items[instance_id]
  if not item then
    item = self:add_panel(ChatItemCls, trans)
    self._chat_items[instance_id] = item
  end
  local cur_uid = self.holder:get_cur_uid()
  item:set_extra_data({
    chat_unit = self._extra_data.chat_list[index],
    pre_chat_unit = 1 < index and self._extra_data.chat_list[index - 1] or nil,
    context = self._extra_data.chat_list,
    index = index,
    peer_uid = cur_uid
  })
  local read_sequence = chat_module:get_read_sequence(cur_uid)
  local cur_sequence = self._extra_data.chat_list[index].sequence
  local is_read = read_sequence >= cur_sequence
  local was_refreshing = self._is_refreshing
  self._is_refreshing = true
  self:_request_translation(self._extra_data.chat_list[index])
  self._is_refreshing = was_refreshing
  item:refresh_view(not is_read)
end

function M:_refresh_translate_toggle()
  if is_null(self._tog_translate) then
    return
  end
  UIUtil.set_active(self._tog_translate, chat_module:is_translation_available())
  local cur_uid = self.holder and self.holder:get_cur_uid() or nil
  self._tog_translate:SetIsOnWithoutNotify(chat_module:is_friend_chat_translate_on(cur_uid or 0))
end

function M:_on_translate_toggle_changed(is_on)
  local cur_uid = self.holder and self.holder:get_cur_uid() or nil
  if cur_uid == nil or cur_uid <= 0 then
    return
  end
  chat_module:set_friend_chat_translate(cur_uid, is_on)
  self:rebuild_from_cache()
end

function M:_request_translation(chat_unit)
  if chat_unit == nil then
    return
  end
  chat_module:request_chat_unit_translation(chat_unit, self._on_translation_done)
end

function M:_on_translation_updated(chat_unit)
  if self._is_refreshing then
    return
  end
  local chat_list = self._extra_data and self._extra_data.chat_list or nil
  if chat_list == nil or #self._height_infos ~= #chat_list or #self._height_infos ~= (self._last_item_count or 0) then
    return
  end
  local index
  for i = 1, #chat_list do
    if chat_list[i] == chat_unit then
      index = i
      break
    end
  end
  if index == nil then
    return
  end
  UIUtil.set_active(self._obj_hide_parent, true)
  local new_size = self:_measure_item(index)
  self._cache_chat_item:clear()
  UIUtil.set_active(self._obj_hide_parent, false)
  local delta = new_size.y - self._height_infos[index].y
  self._height_infos[index] = new_size
  for i = index, #self._prefix_heights do
    self._prefix_heights[i] = self._prefix_heights[i] + delta
  end
  local item_index = index - 1
  local anchor_index = self._scroll:GetCurrentStartIndex()
  local use_center_anchor = false
  if item_index >= anchor_index and item_index <= self._scroll:GetCurrentEndIndex() then
    anchor_index = item_index
    use_center_anchor = true
  end
  self._is_refreshing = true
  self._scroll:ReloadCellSizesPreserveView(self._height_infos, anchor_index, use_center_anchor)
  self._scroll:RefreshItem(item_index)
  self._is_refreshing = false
  self:_refresh_scroller_red_dot(true)
end

function M:_on_scroll_value_change(move_dis)
  if not self._extra_data then
    return
  end
  if is_null(move_dis) then
    return
  end
  local cur_uid = self.holder:get_cur_uid()
  local read_sequence = chat_module:get_read_sequence(cur_uid)
  local cur_index = self:_get_index_by_position(move_dis)
  local cur_sequence = self._extra_data.chat_list[cur_index] and self._extra_data.chat_list[cur_index].sequence or 0
  if read_sequence < cur_sequence and cur_sequence > self._cache_read_sequence then
    self._cache_read_sequence = cur_sequence
    chat_module:read_private_chat_req(cur_uid, cur_sequence)
  end
  if self._is_refreshing then
    return
  end
  if 0 > self._content_trans.anchoredPosition.y then
    self:_try_pull_history()
  end
  self:_refresh_scroller_red_dot()
end

function M:_try_pull_history()
  local cur_uid = self.holder and self.holder:get_cur_uid() or nil
  local chat_list = self._extra_data and self._extra_data.chat_list or nil
  local first_chat = chat_list and chat_list[1] or nil
  if cur_uid == nil or first_chat == nil then
    return false
  end
  if chat_module:is_history_exhausted(cur_uid) then
    return false
  end
  local request_sequence = first_chat.sequence - 1
  if request_sequence <= 0 or request_sequence == self._cache_request_sequence then
    return false
  end
  self._cache_request_sequence = request_sequence
  chat_module:pull_private_chat_req(cur_uid, request_sequence, chat_module.MaxPullChatInfoCount)
  return true
end

function M:_get_index_by_position(position)
  if #self._prefix_heights <= 0 then
    return 0
  end
  local offset = self._content_trans.anchoredPosition.y + self._scroll.transform.rect.height
  local low, high = 1, #self._prefix_heights
  while low <= high do
    local mid = math.floor((low + high) / 2)
    if offset > self._prefix_heights[mid] then
      low = mid + 1
    else
      high = mid - 1
    end
  end
  return math.min(low, #self._prefix_heights)
end

function M:clear_cache_read()
  self._cache_read_sequence = 0
  self._cache_request_sequence = 0
  self._last_item_count = 0
  self._pending_gift_jump_sequence = nil
  self._last_red_dot_time = nil
end

function M:_rebuild_claimable_gift_indexes()
  table.clear(self._claimable_gift_indexes)
  self._unloaded_claimable_sequence = nil
  local chat_list = self._extra_data and self._extra_data.chat_list or nil
  if chat_list == nil then
    return
  end
  for index, chat_unit in ipairs(chat_list) do
    if chat_module:chat_gift_is_claimable(chat_unit) then
      self._claimable_gift_indexes[#self._claimable_gift_indexes + 1] = index
    end
  end
  local cur_uid = self.holder and self.holder:get_cur_uid() or nil
  local first_chat = chat_list[1]
  if cur_uid ~= nil and first_chat ~= nil then
    self._unloaded_claimable_sequence = chat_module:get_unloaded_claimable_gift_sequence(cur_uid, first_chat.sequence)
  end
end

function M:_get_viewport_range()
  local view_top = self._content_trans.anchoredPosition.y
  return view_top, view_top + self._scroll.transform.rect.height
end

function M:_get_item_range(index)
  local item_bottom = self._prefix_heights[index]
  if item_bottom == nil then
    return nil, nil
  end
  local prev_bottom = self._prefix_heights[index - 1]
  local item_top = prev_bottom and prev_bottom + self._scroll._spacing.y or 0
  return item_top, item_bottom
end

function M:_get_claimable_gift_directions()
  local has_above, has_below = self._unloaded_claimable_sequence ~= nil, false
  if #self._claimable_gift_indexes <= 0 then
    return has_above, has_below
  end
  local view_top, view_bottom = self:_get_viewport_range()
  for _, index in ipairs(self._claimable_gift_indexes) do
    local item_top, item_bottom = self:_get_item_range(index)
    if item_bottom ~= nil then
      if view_top > item_bottom then
        has_above = true
      elseif view_bottom < item_top then
        has_below = true
      end
      if has_above and has_below then
        break
      end
    end
  end
  return has_above, has_below
end

function M:_refresh_scroller_red_dot(force)
  if is_null(self._btn_scroller_red_dot) and is_null(self._btn_scroller_red_dot_down) then
    return
  end
  if not force then
    local now = Time.realtimeSinceStartup
    if self._last_red_dot_time and now - self._last_red_dot_time < RED_DOT_REFRESH_INTERVAL then
      return
    end
    self._last_red_dot_time = now
  end
  local has_above, has_below = self:_get_claimable_gift_directions()
  if not_null(self._btn_scroller_red_dot) then
    UIUtil.set_active(self._btn_scroller_red_dot, has_above)
  end
  if not_null(self._btn_scroller_red_dot_down) then
    UIUtil.set_active(self._btn_scroller_red_dot_down, has_below)
  end
end

function M:_scroll_to_nearest_claimable_gift(is_above)
  local view_top, view_bottom = self:_get_viewport_range()
  local target_index
  for _, index in ipairs(self._claimable_gift_indexes) do
    local item_top, item_bottom = self:_get_item_range(index)
    if item_bottom ~= nil then
      if is_above then
        if view_top > item_bottom then
          target_index = index
        end
      elseif view_bottom < item_top then
        target_index = index
        break
      end
    end
  end
  if target_index == nil then
    return false
  end
  self._scroll:MoveTo(target_index - 1)
  self:_refresh_scroller_red_dot(true)
  return true
end

function M:_try_consume_pending_gift_jump()
  local target_sequence = self._pending_gift_jump_sequence
  if target_sequence == nil then
    return
  end
  self._pending_gift_jump_sequence = nil
  local chat_list = self._extra_data and self._extra_data.chat_list or nil
  if chat_list == nil then
    return
  end
  for index, chat_unit in ipairs(chat_list) do
    if chat_unit.sequence == target_sequence then
      self._scroll:MoveTo(index - 1)
      return
    end
  end
end

function M:_on_scroller_red_dot_up_click()
  if self:_scroll_to_nearest_claimable_gift(true) then
    return
  end
  local target_sequence = self._unloaded_claimable_sequence
  if target_sequence == nil then
    return
  end
  if self:_try_pull_history() then
    self._pending_gift_jump_sequence = target_sequence
  end
end

function M:_on_scroller_red_dot_down_click()
  self:_scroll_to_nearest_claimable_gift(false)
end

return M
