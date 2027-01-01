local M = G.Class("HUDCountdownTip", G.UIPanel)
local base = G.UIPanel
local RESUME_MIN_REMAIN_SEC = 0.5

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/HUDInfo/HUDCountdownTip"
  self._data = nil
  self._last_remain = nil
  self._show_remain = nil
  self._content_visible = false
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.hud_info_area_occupied_change, pack(self, M._on_hud_area_occupied_change))
end

function M:on_enable()
  base.on_enable(self)
  self:refresh()
end

function M:on_disable()
  base.on_disable(self)
  self:_pause_show_timing()
end

function M:set_data(data)
  if not_null(self._data) and (is_null(data) or self._data.ClientId ~= data.ClientId) then
    self:_pause_show_timing()
  end
  self._data = data
  self:refresh()
end

function M:_is_hud_info_occupied()
  return hud_info_module:is_occupied(hud_info_module.hud_area_type.common_tip_area)
end

function M:_on_hud_area_occupied_change(area_type, occupied)
  if area_type ~= hud_info_module.hud_area_type.common_tip_area then
    return
  end
  self:_refresh_content_visible()
end

function M:_refresh_content_visible()
  local visible = not_null(self._data) and not self:_is_expired() and not self:_is_hud_info_occupied()
  self._content_visible = visible
  UIUtil.set_active(self._tips_item_obj, visible)
  if visible then
    self:_start_show_timing()
  else
    self:_pause_show_timing()
  end
end

function M:_is_expired()
  return self._data.TargetTime <= TimeUtil.ServerUtcTimeSeconds
end

function M:_is_timed_interval(data)
  return not data.ShowCountdown and data.HideDuration > 0
end

function M:_start_show_timing()
  local data = self._data
  if self._show_remain ~= nil or not self:_is_timed_interval(data) then
    return
  end
  local remain = CsAdvanceNoticeModuleUtil.GetHudTipRemain(data.ClientId)
  if remain <= 0 then
    return
  end
  local interrupted = remain < data.ShowDuration
  if interrupted and remain <= RESUME_MIN_REMAIN_SEC then
    CsAdvanceNoticeModuleUtil.ReportHudTipFinished(data.ClientId)
    return
  end
  self._show_remain = remain
end

function M:_pause_show_timing()
  if self._show_remain == nil then
    return
  end
  CsAdvanceNoticeModuleUtil.ReportHudTipPause(self._data.ClientId, self._show_remain)
  self._show_remain = nil
end

function M:_update_show_timing(deltaTime)
  if self._show_remain == nil then
    return
  end
  self._show_remain = self._show_remain - deltaTime
  if self._show_remain > 0 then
    return
  end
  self._show_remain = nil
  CsAdvanceNoticeModuleUtil.ReportHudTipFinished(self._data.ClientId)
end

function M:refresh()
  self._last_remain = nil
  self:_refresh_content_visible()
  local data = self._data
  if is_null(data) then
    return
  end
  local remain_sec = math.max(data.TargetTime - TimeUtil.ServerUtcTimeSeconds, 0)
  local remain_min = math.ceil(remain_sec / 60)
  UIUtil.set_text_by_id(self._txt_title, data.TextID, remain_min)
  local has_icon = string.is_valid(data.Icon)
  self._state_group:SetState(has_icon and 1 or 0)
  if has_icon then
    UIUtil.set_image(self._img_icon, data.Icon, self:get_load_proxy())
  end
  UIUtil.set_active(self._txt_time, data.ShowCountdown)
  self:_refresh_countdown()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._content_visible and self:_is_expired() then
    self:_refresh_content_visible()
  end
  self:_update_show_timing(deltaTime)
  self:_refresh_countdown()
end

function M:_refresh_countdown()
  local data = self._data
  if is_null(data) or not data.ShowCountdown then
    return
  end
  local remain = data.TargetTime - TimeUtil.ServerUtcTimeSeconds
  if remain <= 0 then
    if self._content_visible then
      self:_refresh_content_visible()
    end
    return
  end
  if remain == self._last_remain then
    return
  end
  self._last_remain = remain
  local hours = remain // 3600
  local minutes = remain % 3600 // 60
  local seconds = remain % 60
  if 0 < hours then
    UIUtil.set_text(self._txt_time, string.format("%02d:%02d:%02d", hours, minutes, seconds))
  else
    UIUtil.set_text(self._txt_time, string.format("%02d:%02d", minutes, seconds))
  end
end

return M
