local M = G.Class("HUDInfoBaseUI", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:close_self()
  self.holder:close_ui(self)
end

function M:start_close_timer(duration, on_timeout)
  self._hud_close_duration = duration
  self._hud_close_cb = on_timeout
  self:_arm_hud_close_timer()
end

function M:_arm_hud_close_timer()
  if not self._hud_close_duration then
    return
  end
  CoolDownManagerIns:unregister(self)
  CoolDownManagerIns:register(self, self._hud_close_duration, function()
    if self._hud_close_cb then
      self._hud_close_cb(self)
    else
      self:close_self()
    end
  end)
end

function M:stop_close_timer()
  self._hud_close_duration = nil
  self._hud_close_cb = nil
  CoolDownManagerIns:unregister(self)
end

function M:pause_close_timer()
  CoolDownManagerIns:unregister(self)
end

function M:resume_close_timer()
  self:_arm_hud_close_timer()
end

function M:on_open()
  base.on_open(self)
  hud_info_module:set_occupant(self.holder and self.holder._area_type, true)
end

function M:on_close()
  base.on_close(self)
  hud_info_module:set_occupant(self.holder and self.holder._area_type, false)
end

function M:on_disable()
  base.on_disable(self)
  CoolDownManagerIns:unregister(self)
  self:release_focus()
end

local function joystick_func(func)
  return function()
    if InputManagerIns:is_joystick() then
      func()
      return true
    end
    return false
  end
end

function M:_bind_joystick_input(agree_btn, refuse_btn)
  self:bind_focus_action(ActionType.Act.FocusHUDInfo)
  self:bind_unfocus_action(ActionType.Act.Back)
  if not_null(agree_btn) then
    self:bind_input_and_fun(ActionType.Act.ButtonSouth, joystick_func(function()
      agree_btn.onClick:Invoke()
    end))
  end
  if not_null(refuse_btn) then
    self:bind_input_and_fun(ActionType.Act.ButtonWest, joystick_func(function()
      refuse_btn.onClick:Invoke()
    end))
  end
  self:bind_focus_bypassed_action(ActionType.Act.Bag)
  self:_refresh_joystick_hint(self:is_focused())
end

function M:_refresh_joystick_hint(focused)
  focused = focused == true
  if not_null(self._obj_joystick_longpress) then
    UIUtil.set_active(self._obj_joystick_longpress, not focused)
  end
  if not_null(self._obj_shortcut_yes) then
    UIUtil.set_active(self._obj_shortcut_yes, focused)
  end
  if not_null(self._obj_shortcut_no) then
    UIUtil.set_active(self._obj_shortcut_no, focused)
  end
end

return M
