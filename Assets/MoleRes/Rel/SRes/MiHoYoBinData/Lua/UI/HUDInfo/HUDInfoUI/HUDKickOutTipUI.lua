local M = G.Class("HUDKickOutTipUI", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/HUDInfo/HUDKickOutTip"
end

function M:register_events()
  base.register_events(self)
end

function M:on_enable()
  base.on_enable(self)
  if not self._extra_data then
    return
  end
  self.is_unlock = false
  if self._extra_data.text then
    self._text = self._extra_data.text
    self._count_down_time = self._extra_data.time
    self.is_unlock = self._extra_data.lock
    self.is_host = self._extra_data.is_host
  else
    self._count_down_time = self._extra_data
    self._text = "SOCIAL_KICK_OUT_REMIND_TIP"
    self.is_host = false
  end
  if self.is_unlock then
    InputManagerIns:lock_input(input_lock_from.Common)
    InputManagerIns:lock_3C(self, input_lock_type.lock_all)
    if world_editor_module ~= nil then
      world_editor_module:hand_off_temp_close_notify_lock()
    end
  end
  self:_show_tips(self._count_down_time)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  local remind_time = self._count_down_time - TimeUtil.ServerUtcTimeSeconds
  if 0 < remind_time then
    UIUtil.set_text_by_id(self._tips_text, self._text, remind_time)
  else
    self:close_self()
    InputManagerIns:unlock_input(input_lock_from.Common)
    InputManagerIns:unlock_3C(self)
    if self.is_host then
      lua_event_module:send_event(lua_event_module.event_type.on_world_temp_close_count_down)
    end
  end
end

function M:_show_tips(data)
  UIUtil.set_text_by_id(self._tips_text, self._text, data - TimeUtil.ServerUtcTimeSeconds)
  self.binder:PlayAnimation("TipsInfoShowAnim")
end

return M
