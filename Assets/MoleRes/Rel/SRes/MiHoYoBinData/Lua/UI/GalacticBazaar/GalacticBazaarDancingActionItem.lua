local M = G.Class("GalacticBazaarDancingActionItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._appraise_timer then
    self._appraise_timer = self._appraise_timer - deltaTime
    if self._appraise_timer <= 0 then
      self._appraise_timer = nil
      self:_hide_appraise()
    end
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.SceneActivity.OnSceneActivityDanceCompetitionAppraise, function(appraise)
  end)
end

function M:set_data(cfg, callback)
  if is_null(cfg) then
    return
  end
  self._cfg = cfg
  if self._cfg.id == 1 then
    if not_null(self._action_state) then
      self._action_state:SetState(self._cfg.uistate)
    end
  elseif self._cfg.id == 2 then
    if not_null(self._action_state) then
      self._action_state:SetState(self._cfg.uistate)
    end
  elseif self._cfg.id == 3 and not_null(self._action_state) then
    self._action_state:SetState(self._cfg.uistate)
  end
  self._callback = callback
  self:bind_callback(self._btn, function()
    if self._callback then
      self._callback(self._cfg.id)
    end
  end)
end

function M:_show_appraise(appraise)
  if appraise.input == self._cfg.id then
    UIUtil.set_active(self._txt_appraise, true)
    UIUtil.set_text(self._txt_appraise, appraise.appraise)
    self._appraise_timer = 1.5
  else
    UIUtil.set_active(self._txt_appraise, false)
    UIUtil.set_text(self._txt_appraise, "")
  end
end

function M:_hide_appraise()
  UIUtil.set_active(self._txt_appraise, false)
  UIUtil.set_text(self._txt_appraise, "")
end

function M:get_btn()
  return self._state
end

function M:show_button_tips(is_show)
  if self._trans_tips then
    UIUtil.set_active(self._trans_tips, is_show)
  end
end

return M
