local M = G.Class("WeakGraphicalTutorialPanel", G.GraphicalTutorialPanel)
local base = G.GraphicalTutorialPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Tutorial/GraphicalTutorialPanel"
end

function M:on_enable()
  base.on_enable(self)
end

function M:_set_data()
  local extra = self:get_extra_data()
  if not_null(extra) then
    self:refresh(extra.data, extra.callback)
  end
  self:set_extra_data(nil)
end

function M:_consume_pending_data_for_cleanup()
  local extra = self:get_extra_data()
  if not_null(extra) then
    self._cur_data = extra.data
    if not self.on_panel_disable then
      self.on_panel_disable = extra.callback
    end
  end
  self:set_extra_data(nil)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:change_state(EUIState.Hide)
end

function M:refresh(data, on_panel_disable)
  self._weak_graphic_panel = true
  base.refresh(self, data)
  self.on_panel_disable = on_panel_disable
end

return M
