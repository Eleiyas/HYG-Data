local M = G.Class("SpecialToolTip", G.PlayerControlInputElementBase)
local base = G.PlayerControlInputElementBase

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:refresh()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
end

function M:show()
  if self._state then
    self._state:SetState(0)
    lua_event_module:send_event(lua_event_module.event_type.on_special_tool_tip_changed, true)
  end
end

function M:hide()
  if self._state then
    self._state:SetState(1)
    lua_event_module:send_event(lua_event_module.event_type.on_special_tool_tip_changed, false)
  end
end

function M:disable()
  if self._state then
    self._state:SetState(1)
  end
end

function M:inner_refresh()
  if player_controller_module:exist_special_tool_data() then
    self:show()
  else
    self:hide()
  end
end

return M
