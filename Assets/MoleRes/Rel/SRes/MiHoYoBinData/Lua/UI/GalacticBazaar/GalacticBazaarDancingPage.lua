local M = G.Class("GalacticBazaarDancingPage", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/GalacticBazaarDancingPage"
  self.config.type = EUIType.Page
  self.config.is_always_cache = true
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._trans_panel_items = {
    dancing_panel = self._trans_dancing_panel,
    dance_finished = self._trans_dance_finished
  }
  self._panel_cls = {
    dancing_panel = "UI/GalacticBazaar/GalacticBazaarDancingPanel",
    dance_finished = "UI/GalacticBazaar/GalacticBazaarDanceFinishPanel"
  }
  self._panels = {}
  for panel_name, trans in pairs(self._trans_panel_items) do
    self._panels[panel_name] = self:add_panel(self._panel_cls[panel_name], trans)
    if self._panels[panel_name] then
      self._panels[panel_name]:set_active(false)
    end
  end
end

function M:on_enable()
  base.on_enable(self)
  if self:get_extra_data() == "dancing_close_pending" then
    UIManagerInstance:close(self.guid)
    return
  end
  self._extra_data = self:get_extra_data()
  if self._extra_data == "dancing" then
    local context = galactic_bazaar_module.dancing_context
    if not is_null(context) then
      galactic_bazaar_module:_apply_dancing_context(context)
      self:_open_dancing_panel(galactic_bazaar_module.dancing_action)
    end
  elseif self._extra_data == "dance_finished" then
    self:open_dance_finished_panel()
  elseif self._extra_data == "cheer_showcase" then
    local cheer = galactic_bazaar_module._pending_cheer
    if is_null(cheer) then
      cheer = self._cheer_score
    end
    self:show_cheer_score_showcase(cheer)
    galactic_bazaar_module._pending_cheer = nil
  end
end

function M:close_when_ready()
  self:set_extra_data("dancing_close_pending")
  self._dancing_context = nil
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:show_cheer_score_showcase(cheer)
  self._cheer_score = cheer
  self:set_extra_data("cheer_showcase")
  self._dancing_context = nil
  if is_null(self._ui_state) then
    galactic_bazaar_module._pending_cheer = cheer
    self:set_extra_data("cheer_showcase")
    return
  end
  self._ui_state:SetState(1)
  if self._panels.dancing_panel then
    self._panels.dancing_panel:set_active(false)
  end
  self._panels.dance_finished:set_active(true)
  self._panels.dance_finished:show_cheer_score(cheer)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:close_self()
  end)
end

function M:is_dancing_panel_ready(context)
  local panel = self._panels and self._panels.dancing_panel
  return not is_null(context) and self.is_active and not is_null(self.binder) and not is_null(self._ui_state) and not is_null(panel) and panel.is_active and self._dancing_context == context and panel._is_touch == InputManagerIns.is_touch()
end

function M:_open_dancing_panel(callback)
  self:set_extra_data("dancing")
  self._dancing_context = nil
  if is_null(self._ui_state) or is_null(self._panels) or is_null(self._panels.dancing_panel) then
    return
  end
  self._ui_state:SetState(0)
  self._panels.dancing_panel:set_active(true)
  self._panels.dancing_panel:refresh_view(callback)
  self._dancing_context = galactic_bazaar_module.dancing_context
end

function M:open_dance_finished_panel(player_uid)
  self:set_extra_data("dance_finished")
  self._dancing_context = nil
  if is_null(self._ui_state) or is_null(self._panels) or is_null(self._panels.dance_finished) then
    self:set_extra_data("dance_finished")
    return
  end
  self._ui_state:SetState(1)
  if self._panels.dancing_panel then
    self._panels.dancing_panel:set_active(false)
  end
  self._panels.dance_finished:set_active(true)
  self._panels.dance_finished:refresh_view()
end

return M
