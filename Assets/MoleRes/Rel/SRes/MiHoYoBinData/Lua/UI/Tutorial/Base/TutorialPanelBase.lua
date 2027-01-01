local M = G.Class("TutorialPanelBase", G.UIPanel)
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
  self:_set_data()
end

function M:on_disable()
  base.on_disable(self)
  self:_do_panel_cleanup()
end

function M:on_close()
  base.on_close(self)
  self:_do_panel_cleanup()
end

function M:_do_panel_cleanup()
  if is_null(self._cur_data) then
    self:_consume_pending_data_for_cleanup()
  end
  if self._cur_data and self._cur_data.onEnd then
    local already_called = self.holder and self.holder._onEnd_invoked_data == self._cur_data
    if not already_called then
      if self.holder then
        self.holder._onEnd_invoked_data = self._cur_data
      end
      self._cur_data.onEnd()
    end
  end
  self._cur_data = nil
  if self.on_panel_disable then
    self.on_panel_disable()
  end
  self.on_panel_disable = nil
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:update(deltaTime)
  if not self.is_active then
    return
  end
  base.update(self, deltaTime)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
end

function M:refresh(data)
  self._cur_data = data
end

function M:close_panel(data, on_panel_disable)
  self.on_panel_disable = on_panel_disable
  self:change_state(EUIState.Close)
end

function M:force_close(on_panel_disable)
  self.on_panel_disable = on_panel_disable
  self._cur_data = nil
  self.on_panel_disable = nil
  self:change_state(EUIState.Close)
  self:set_extra_data(nil)
end

function M:_set_data()
  local data = self:get_extra_data()
  if not_null(data) then
    self:refresh(data)
  end
  self:set_extra_data(nil)
end

function M:_consume_pending_data_for_cleanup()
  local data = self:get_extra_data()
  if not_null(data) then
    self._cur_data = data
  end
  self:set_extra_data(nil)
end

return M
