local M = G.Class("CommonTransitionPage_1", G.UIWindow)
local base = G.UIWindow
local page_path = "UI/VX/CommonTransitionPage_1"

function M:init()
  base.init(self)
  self.config.prefab_path = page_path
  self.config.type = EUIType.Info
  self._is_playing_out = false
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self:play_in_anim()
end

function M:play_in_anim()
  if is_null(self._anim_helper) then
    return
  end
  self._is_playing_out = false
  self._anim_helper:SetTriggerWithCallback("in", nil, false)
  EventCenter.Broadcast(EventID.LuaSetTransitionLoadingState, true)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaShowCommonTransitionOut, function()
    self:_play_out_anim()
  end)
end

function M:_play_out_anim()
  if self._is_playing_out then
    return
  end
  self._is_playing_out = true
  self._anim_helper:SetAnimatorSpeed(1)
  self._anim_helper:SetTriggerWithCallback("out", function()
    EventCenter.Broadcast(EventID.LuaSetTransitionLoadingState, false)
    self:close_self()
  end, false)
end

return M
