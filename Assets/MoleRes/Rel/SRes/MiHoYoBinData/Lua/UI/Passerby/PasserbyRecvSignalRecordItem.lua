local M = G.Class("PasserbyRecvSignalRecordItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._info = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:_add_ui_listener()
end

function M:_on_btn_click_click()
  if red_point_module:is_recorded_with_id(red_point_module.red_point_type.passerby_recv_signal_record, self._info.TargetUid) then
    return
  end
  red_point_module:record_with_id(red_point_module.red_point_type.passerby_recv_signal_record, self._info.TargetUid)
  lua_event_module:send_event(lua_event_module.event_type.refresh_passerby_recv_signal_record_red)
  self:_refresh_red_point()
end

function M:_on_btn_give_click()
  if social_module:try_block_friend_request_with_tip() then
    return
  end
  red_point_module:record_with_id(red_point_module.red_point_type.passerby_recv_signal_record, self._info.TargetUid)
  CsSocialModuleUtil.PasserBySendSignalReq(self._info.TargetUid)
  lua_event_module:send_event(lua_event_module.event_type.refresh_passerby_recv_signal_record_red)
  self:_refresh_red_point()
end

function M:refresh(info)
  self._info = info
  local year, month, day, hour, min = LuaTimeUtil.get_date_time_from_timestamp(info.LastRecvTime)
  UIUtil.set_text_by_id(self._txt_detail, "PASSER_FRIEND_SEND_STARLIGH_TIME", string.format("%02d", month), string.format("%02d", day), string.format("%02d", hour), string.format("%02d", min), info.Nickname)
  self._btn_click.interactable = not CsSocialModuleUtil.IsInDailySignal(info.TargetUid)
  self:_refresh_red_point()
end

function M:_refresh_red_point()
  if red_point_module:is_recorded_with_id(red_point_module.red_point_type.passerby_recv_signal_record, self._info.TargetUid) then
    self._red_point:ShowRedPoint(RedPointType.None)
  else
    self._red_point:ShowRedPoint(RedPointType.StrongRP)
  end
end

return M
