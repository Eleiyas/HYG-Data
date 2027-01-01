local M = G.Class("AdvanceNoticePage", G.UIWindow)
local base = G.UIWindow
local move_speed = 10
local source_type = {
  Announce = 0,
  Banner = 1,
  ActivityCfg = 2
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/AdvanceNotice/AdvanceNoticeTop"
  self.config.type = EUIType.Top
end

function M:on_create()
  base.on_create(self)
  self._is_moving = false
  self._content_width = 0
  self._notice_width = 0
  self._start_pos_x = 0
  self._end_pos_x = 0
  self._cur_data = nil
end

function M:on_enable()
  base.on_enable(self)
  self._cur_data = self:get_extra_data()
  if self._cur_data == nil then
    self:_close()
    return
  end
  CsAdvanceNoticeModuleUtil.OnUIShow(self._cur_data.ClientId)
  self:_refresh_ui()
  self:_start_move()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._is_moving then
    self._trans_notice:SubPositionX(move_speed * deltaTime)
    local current_x = self._trans_notice.localPosition.x
    if current_x <= self._end_pos_x then
      self._is_moving = false
      local next_data = CsAdvanceNoticeModuleUtil.OnUINoticeFinished()
      if next_data ~= nil then
        self._cur_data = next_data
        CsAdvanceNoticeModuleUtil.OnUIShow(self._cur_data.ClientId)
        self:_refresh_ui()
        self:_start_move()
      else
        self:_close()
      end
    end
  end
end

function M:_get_text(text, remain_minutes)
  if is_null(text) then
    return ""
  end
  local result = string.gsub(text, "{0}", tostring(remain_minutes))
  return result
end

function M:_refresh_ui()
  if self._cur_data == nil then
    return
  end
  local end_time = self._cur_data.EndTime
  local remain_minutes = math.max(1, math.ceil((end_time - TimeUtil.ServerUtcTimeSeconds) / 60))
  local text_id = self._cur_data.TextID
  if not is_null(text_id) and text_id ~= "" then
    UIUtil.set_text_by_id(self._txt_notice, text_id, remain_minutes)
  else
    local txt = self:_get_text(self._cur_data.Text, remain_minutes)
    UIUtil.set_text(self._txt_notice, txt)
  end
end

function M:_start_move()
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_notice)
  self._content_width = self._trans_content:GetWidth()
  self._notice_width = self._trans_notice:GetWidth()
  self._start_pos_x = self._content_width / 2 + self._notice_width / 2
  self._end_pos_x = -(self._content_width / 2 + self._notice_width / 2)
  self._trans_notice:SetLocalPositionX(self._start_pos_x)
  self._is_moving = true
end

function M:_close()
  self:close_self()
end

function M:on_disable()
  base.on_disable(self)
  self._is_moving = false
  self._cur_data = nil
  CsAdvanceNoticeModuleUtil.OnUIDisable()
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaSetLoadingState, function(is_loading)
    if is_loading and self._cur_data ~= nil and self._cur_data.Source == source_type.ActivityCfg then
      self:_close()
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

return M
