local M = G.Class("PlanetNamingPageTransitionPage", G.UIWindow)
local base = G.UIWindow
local page_path = "UI/MainStarName/PlanetNamingPageTransitionPage"
local transition_wait_timeout = 10

function M:init()
  base.init(self)
  self.config.prefab_path = page_path
  self.config.type = EUIType.Info
end

function M:on_enable()
  base.on_enable(self)
  self._wait_elapsed = 0
  self:_play_trigger()
end

function M:update(delta_time)
  base.update(self, delta_time)
  if self._current_trigger ~= "loop" then
    return
  end
  self._wait_elapsed = self._wait_elapsed + delta_time
  if self._wait_elapsed < transition_wait_timeout then
    return
  end
  Logger.LogWarning("[PlanetNamingPageTransitionPage] MainStarNamePage readiness timed out; revealing after 10 seconds.")
  self:play("out")
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.main_star_name_transition_out, pack(self, M._on_main_star_name_transition_out))
end

function M:play(trigger, on_complete)
  self:set_extra_data({trigger = trigger, on_complete = on_complete})
  self:_play_trigger()
end

function M:_on_main_star_name_transition_out(transition_token)
  if transition_token == self._transition_token and self._current_trigger == "loop" then
    self:play("out")
  end
end

function M:_play_trigger()
  local extra_data = self._extra_data
  if not extra_data or not string.is_valid(extra_data.trigger) then
    self:close_self()
    return
  end
  local trigger = extra_data.trigger
  self._current_trigger = trigger
  self._wait_elapsed = 0
  if trigger == "in" then
    self._transition_token = extra_data.transition_token
  end
  self._animator_helper:SetAnimatorSpeed(1)
  if trigger == "loop" then
    self._animator_helper:SetTriggerWithCallback(trigger, nil, false)
    return
  end
  self._animator_helper:SetTriggerWithCallback(trigger, function()
    if trigger == "in" then
      if extra_data.on_complete then
        extra_data.on_complete()
      end
      self:play("loop")
      return
    end
    if extra_data.on_complete then
      extra_data.on_complete()
    end
    if trigger == "out" then
      self:close_self()
    end
  end, false)
end

return M
