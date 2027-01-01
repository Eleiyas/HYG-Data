local M = G.Class("AvatarItem", G.UIPanel)
local base = G.UIPanel
local ITEM_STATE = {
  locked = 0,
  unlocked = 1,
  applied = 2
}

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:set_data(cfg, is_applied)
  self._cfg = cfg
  UIUtil.set_image(self._img_select, cfg.respath, self:get_load_proxy())
  UIUtil.set_image(self._img_unselect, cfg.respath, self:get_load_proxy())
  self:refresh_state(is_applied)
end

function M:refresh_state(is_applied)
  if self._cfg == nil then
    return
  end
  local state = ITEM_STATE.locked
  if is_applied then
    state = ITEM_STATE.applied
  elseif CsSocialModuleUtil.IsUnlockAvatarId(self._cfg.id) then
    state = ITEM_STATE.unlocked
  end
  self._state:SetState(state)
end

function M:get_toggle()
  return self._toggle
end

return M
