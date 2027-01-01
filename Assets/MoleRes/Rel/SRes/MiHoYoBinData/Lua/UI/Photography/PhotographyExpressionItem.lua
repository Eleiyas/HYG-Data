local M = G.Class("PhotographyExpressionItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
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

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._toggle, pack(self, M._on_toggle_change))
end

function M:_on_toggle_change(is_on)
  if is_on then
    self.holder:on_expression_change(self.id)
  end
end

function M:refresh(cfg, cur_select)
  UIUtil.set_image(self._icon, cfg.iconpath, self:get_load_proxy())
  UIUtil.set_text(self._text, cfg.name)
  UIUtil.set_text(self._text2, cfg.name)
  self.id = cfg.id
  self._toggle.isOnValue = self.id == cur_select
  local in_sit_state = GameplayUtilities_Avatar.UIReactionGetPlayerState() == 1
  local is_sit_can_play_action = cfg.canplaywhensit == 1
  self._toggle.interactable = true
  self._toggle.isResponse = true
  if 1 < cfg.canplaywhensit or 1 < cfg.participant then
    self._toggle.interactable = false
    self._toggle.isResponse = false
  elseif in_sit_state then
    self._toggle.interactable = is_sit_can_play_action
    self._toggle.isResponse = is_sit_can_play_action
  end
end

return M
