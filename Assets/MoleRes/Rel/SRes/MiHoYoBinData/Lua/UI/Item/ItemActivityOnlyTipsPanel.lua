local M = G.Class("ItemActivityOnlyTipsPanel", G.UIPanel)
local base = G.UIPanel
local REFRESH_INTERVAL_SECONDS = 5
local TIPS_STATE_BELOW = 1
local ACTIVITY_TIPS_TEXT_ID = "ItemInfoDialog_AcitivityTips"

function M:init()
  base.init(self)
  self._activity_id = 0
  self._refresh_countdown = REFRESH_INTERVAL_SECONDS
end

function M:on_create()
  base.on_create(self)
  if not_null(self._state_group) then
    self._state_group:SetState(TIPS_STATE_BELOW)
  end
  if not_null(self._btn_closearea) then
    self:bind_callback(self._btn_closearea, pack(self, M._on_btn_close_click))
  end
end

function M:on_enable()
  base.on_enable(self)
  self._refresh_countdown = REFRESH_INTERVAL_SECONDS
  self:_refresh_view()
end

function M:update(delta_time)
  base.update(self, delta_time)
  self._refresh_countdown = self._refresh_countdown - delta_time
  if self._refresh_countdown <= 0 then
    self:_refresh_view()
    self._refresh_countdown = REFRESH_INTERVAL_SECONDS
  end
end

function M:show(activity_id)
  self._activity_id = tonumber(activity_id) or 0
  self:set_active(true)
end

function M:_on_btn_close_click()
  self:set_active(false)
end

function M:_refresh_view()
  local ui_cfg = ExcelDataUtil.get_value(typeof(BActivityUICfg), self._activity_id)
  local activity_name = ui_cfg ~= nil and ui_cfg.activityname or ""
  local remain_seconds = 0
  local range = activity_center_module:get_activity_time_range(self._activity_id)
  if range ~= nil and 0 < range.end_time then
    remain_seconds = range.end_time - TimeUtil.ServerUtcTimeSeconds
  end
  local left_time = UIUtil.format_left_time(remain_seconds)
  local info = UIUtil.get_text_by_id(ACTIVITY_TIPS_TEXT_ID, activity_name, left_time)
  UIUtil.set_text(self._txt_info, info)
end

return M
