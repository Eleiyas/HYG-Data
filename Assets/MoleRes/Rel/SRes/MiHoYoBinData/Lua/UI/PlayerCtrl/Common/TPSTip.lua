local M = G.Class("TPSTip", G.PlayerControlInputElementBase)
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
    self:refrsh_common_tps()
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
  base.update(self, deltaTime)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
end

function M:inner_refresh()
  self:refrsh_common_tps()
end

function M:refrsh_common_tps()
  if CsStarSeaUtil.IsCurrentSceneMaterialStar() or CsStarSeaUtil.IsCurrentSceneStarSea() then
    UIUtil.set_active(self.game_obj, false)
    return
  end
  local is_tps = GameplayUtilities_Avatar.IsPlayerInTpsFarmMode()
  UIUtil.set_active(self.game_obj, is_tps or CsQuickFarmingModuleUtil.CanPlayerHoldingToolEnterQuickFarmingMode())
  self._state_group:SetState(is_tps and 1 or 0)
end

return M
