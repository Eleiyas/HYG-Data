local M = G.Class("FarmingModeSwitchTip", G.PlayerControlInputElementBase)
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
  if not is_null(self.game_obj) then
    self:_update_state(0)
  end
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

function M:update(deltaTime)
  if self.is_active then
    self:_update_state(deltaTime)
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
end

function M:_update_state(delta_time)
  if player_controller_module:exist_special_tool_data() then
    UIUtil.set_active(self.game_obj, false)
  else
    UIUtil.set_active(self.game_obj, true)
  end
end

function M:set_switch_state(state)
  if self._state_group then
    self._state_group:SetState(state)
  end
end

return M
