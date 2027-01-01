local M = G.Class("WeatherClockTimeSetPanel", G.UIPanel)
local base = G.UIPanel
local DEFAULT_HOUR_MIN = 0
local DEFAULT_HOUR_MAX = 24
local SNAP_VELOCITY_THRESHOLD = 200
local SNAP_DURATION = 0.2
local SNAP_EPSILON = 0.01
local OUT_OF_RANGE_TIPS_CD = 1

function M:init()
  base.init(self)
  self._items = {}
  self._cur_hour = nil
  self._hour_min = DEFAULT_HOUR_MIN
  self._hour_max = DEFAULT_HOUR_MAX
  self._limit_min = DEFAULT_HOUR_MIN
  self._limit_max = DEFAULT_HOUR_MAX
  self._is_dragging = false
  self._tips_cd = 0
  self._snap_from = nil
  self._snap_to = nil
  self._snap_hour = nil
  self._snap_pos = nil
  self._snap_time = 0
end

function M:on_create()
  base.on_create(self)
  local data = self:get_extra_data() or {}
  self._hour_min = data.hour_min or DEFAULT_HOUR_MIN
  self._hour_max = data.hour_max or DEFAULT_HOUR_MAX
  self._limit_min = self._hour_min
  self._limit_max = self._hour_max
  UIUtil.set_active(self._trans_height_item, false)
  self:_create_items()
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:refresh_pos()
end

function M:on_disable()
  base.on_disable(self)
  self:_stop_snap()
  self._is_dragging = false
  self._tips_cd = 0
end

function M:on_destroy()
  base.on_destroy(self)
  self:_stop_snap()
  self._scroll_rect.onValueChanged:RemoveListener(self._scroll_callback)
end

function M:update(delta_time)
  base.update(self, delta_time)
  if self._tips_cd > 0 then
    self._tips_cd = self._tips_cd - delta_time
  end
  if not self.game_obj.activeInHierarchy then
    return
  end
  self:_clamp_to_limit()
  self:_update_snap(delta_time)
  self:_try_start_snap()
end

function M:_clamp_to_limit()
  if self._snap_to ~= nil then
    return
  end
  local hour = self:_get_center_hour_raw()
  local limited = self:_clamp_hour(hour)
  if math.abs(limited - hour) < SNAP_EPSILON then
    return
  end
  self:_set_normalized_pos(limited)
  self:_refresh_select_state(limited, true)
  self:_notify_out_of_range(hour > limited)
end

function M:_try_start_snap()
  if self._is_dragging or self._snap_to ~= nil then
    return
  end
  if math.abs(self._scroll_rect.velocity.y) > SNAP_VELOCITY_THRESHOLD then
    return
  end
  local raw = self:_get_center_hour_raw()
  local hour = self:_clamp_hour(math.floor(raw + 0.5))
  if math.abs(raw - hour) < SNAP_EPSILON then
    return
  end
  self:_snap_to_hour(hour)
end

function M:_add_ui_listener()
  self.binder:BindViewCallback(self._trans_scroll_rect, EventTriggerType.BeginDrag, pack(self, M._on_begin_drag))
  self.binder:BindViewCallback(self._trans_scroll_rect, EventTriggerType.Drag, pack(self, M._on_drag))
  self.binder:BindViewCallback(self._trans_scroll_rect, EventTriggerType.EndDrag, pack(self, M._on_end_drag))
  self.binder:BindViewCallback(self._trans_scroll_rect, EventTriggerType.Scroll, pack(self, M._on_scroll))
  self._scroll_callback = pack(self, M._on_scroll_value_change)
  self._scroll_rect.onValueChanged:AddListener(self._scroll_callback)
end

function M:_create_items()
  for hour = self._hour_min, self._hour_max do
    local item = UIUtil.load_prefab_set_parent(self._trans_height_item, self._trans_height_list)
    UIUtil.set_text(item, string.format("%02d:00", hour))
    local binder = UIUtil.get_mono_binder_field(item)
    binder._state_group:SetState(1)
    self._items[hour] = binder
  end
  self:_refresh_spacing_height()
  self._trans_spacing_up:SetAsFirstSibling()
  self._trans_spacing_down:SetAsLastSibling()
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_height_list)
end

function M:_refresh_spacing_height()
  local frame_height = self._trans_img_frame.rect.height
  local num_height = self._trans_txt_num.rect.height
  local spacing_height = math.max(0, (frame_height - num_height) * 0.5)
  local up_size = self._trans_spacing_up.sizeDelta
  up_size.y = spacing_height
  self._trans_spacing_up.sizeDelta = up_size
  local down_size = self._trans_spacing_down.sizeDelta
  down_size.y = spacing_height
  self._trans_spacing_down.sizeDelta = down_size
end

function M:_on_begin_drag()
  self._is_dragging = true
  self:_stop_snap()
end

function M:_on_end_drag()
  self._is_dragging = false
end

function M:_on_scroll(evt)
  local delta = evt.scrollDelta.y
  if delta == 0 then
    return
  end
  local from = self._snap_pos or self:_hour_to_normalized_pos(self:get_hour())
  local base_hour = self._snap_hour or self:get_hour()
  local step = delta < 0 and 1 or -1
  local target_hour = self:_clamp_hour(base_hour + step)
  if target_hour == base_hour then
    self:_notify_out_of_range(0 < step)
  end
  self:_snap_to_hour(target_hour, from)
end

function M:_on_drag(evt)
  local pos = self._scroll_rect.verticalNormalizedPosition
  if 1 <= pos and evt.delta.y < 0 then
    if self._limit_min <= self._hour_min then
      self:_notify_out_of_range(false)
    end
  elseif pos <= 0 and evt.delta.y > 0 and self._limit_max >= self._hour_max then
    self:_notify_out_of_range(true)
  end
end

function M:_on_scroll_value_change()
  self:_refresh_select_state(self:_clamp_hour(self:_get_center_hour()), true)
  self:_notify_scroll_change()
end

function M:_get_center_hour_raw()
  local offset = (1 - self._scroll_rect.verticalNormalizedPosition) * self:_get_hour_span()
  return math.clamp(self._hour_min + offset, self._hour_min, self._hour_max)
end

function M:_get_center_hour()
  return math.floor(self:_get_center_hour_raw() + 0.5)
end

function M:_hour_to_normalized_pos(hour)
  local span = self:_get_hour_span()
  if span <= 0 then
    return 1
  end
  return 1 - (hour - self._hour_min) / span
end

function M:_get_hour_span()
  return self._hour_max - self._hour_min
end

function M:_clamp_hour(hour)
  return math.clamp(hour, self._limit_min, self._limit_max)
end

function M:_set_normalized_pos(hour)
  self._scroll_rect.velocity = Vector2.zero
  self._scroll_rect.verticalNormalizedPosition = self:_hour_to_normalized_pos(hour)
  self:_notify_scroll_change()
end

function M:_snap_to_hour(hour, from)
  local target = self:_hour_to_normalized_pos(hour)
  from = from or self._scroll_rect.verticalNormalizedPosition
  if math.abs(target - from) < 1.0E-4 then
    self:_stop_snap()
    self:_set_normalized_pos(hour)
    self:_refresh_select_state(hour, true)
    return
  end
  self._snap_from = from
  self._snap_to = target
  self._snap_hour = hour
  self._snap_pos = from
  self._snap_time = 0
  self._scroll_rect.velocity = Vector2.zero
end

function M:_update_snap(delta_time)
  if self._snap_to == nil then
    return
  end
  self._snap_time = math.min(self._snap_time + delta_time, SNAP_DURATION)
  local t = self._snap_time / SNAP_DURATION
  t = 1 - (1 - t) * (1 - t) * (1 - t)
  self._snap_pos = self._snap_from + (self._snap_to - self._snap_from) * t
  self._scroll_rect.velocity = Vector2.zero
  self._scroll_rect.verticalNormalizedPosition = self._snap_pos
  self:_notify_scroll_change()
  if self._snap_time >= SNAP_DURATION then
    local hour = self._snap_hour
    self:_stop_snap()
    self:_set_normalized_pos(hour)
    self:_refresh_select_state(hour, true)
  end
end

function M:_stop_snap()
  self._snap_from = nil
  self._snap_to = nil
  self._snap_hour = nil
  self._snap_pos = nil
  self._snap_time = 0
end

function M:_notify_out_of_range(is_over_max)
  if self._out_of_range_cb == nil or self._tips_cd > 0 then
    return
  end
  self._tips_cd = OUT_OF_RANGE_TIPS_CD
  self._out_of_range_cb(is_over_max)
end

function M:_notify_scroll_change()
  if self._scroll_change_cb then
    self._scroll_change_cb(self:get_hour_precise())
  end
end

function M:_refresh_select_state(hour, play_sfx)
  if self._cur_hour == hour then
    return
  end
  if play_sfx and self._cur_hour ~= nil then
    CsAudioManagerUtil.PlaySFX(WType.event.Play_ui_fb_weatherClockPage_wheelClick)
  end
  local last_binder = self._items[self._cur_hour]
  if last_binder then
    last_binder._state_group:SetState(1)
  end
  local cur_binder = self._items[hour]
  if cur_binder then
    cur_binder._state_group:SetState(0)
  end
  self._cur_hour = hour
  if self._hour_change_cb then
    self._hour_change_cb(hour)
  end
end

function M:get_hour()
  return self._cur_hour or self._hour_min
end

function M:get_hour_precise()
  return self:_clamp_hour(self:_get_center_hour_raw())
end

function M:set_hour(hour, immediately)
  hour = self:_clamp_hour(math.floor(hour or self._hour_min))
  if not immediately then
    self:_snap_to_hour(hour)
    return
  end
  self:_stop_snap()
  self:_set_normalized_pos(hour)
  self:_refresh_select_state(hour)
end

function M:refresh_pos()
  self:_refresh_spacing_height()
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_height_list)
  self:set_hour(self:get_hour(), true)
end

function M:set_limit(min_hour, max_hour)
  self._limit_min = math.clamp(min_hour, self._hour_min, self._hour_max)
  self._limit_max = math.clamp(max_hour, self._limit_min, self._hour_max)
  local hour = self:get_hour()
  if self:_clamp_hour(hour) ~= hour then
    self:set_hour(hour, true)
  end
end

function M:set_hour_change_callback(callback)
  self._hour_change_cb = callback
end

function M:set_scroll_change_callback(callback)
  self._scroll_change_cb = callback
end

function M:set_out_of_range_callback(callback)
  self._out_of_range_cb = callback
end

return M
