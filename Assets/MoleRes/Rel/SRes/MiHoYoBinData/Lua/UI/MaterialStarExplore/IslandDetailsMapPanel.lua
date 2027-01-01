local SUPER_CLS = "UI/MaterialStarExplore/IslandDetailsPanel"
local M = G.Class("IslandDetailsMapPanel", SUPER_CLS)
local base = require(SUPER_CLS)
local panel_base = G.UIPanel

function M:init()
  base.init(self)
  self.config.enable_ui_state = false
  self.config.input_penetrate = true
end

function M:set_close_callback(callback)
  self._on_close_callback = callback
end

function M:reserve_show(data)
  self._pending_show_data = data
end

function M:on_create()
  base.on_create(self)
  if self._pending_show_data == nil then
    return
  end
  local data = self._pending_show_data
  self._pending_show_data = nil
  self:show_detail(data)
end

function M:show_detail(data)
  self._pending_hide = false
  self._pending_show_data = nil
  self:set_data(data)
  if self:get_cur_ui_state() ~= EUIState.Show then
    self:change_state(EUIState.Show)
  end
end

function M:hide_detail()
  local state = self:get_cur_ui_state()
  if state == EUIState.Show then
    self:_finish_hide()
    return
  end
  if state == EUIState.Hide or state == EUIState.Close or state == EUIState.Destroy or state == EUIState.Release then
    return
  end
  self._pending_hide = true
end

function M:_finish_hide()
  self._pending_hide = false
  self:change_state(EUIState.Hide)
  if self._on_close_callback ~= nil then
    self._on_close_callback()
  end
end

function M:_on_btn_close_click()
  self:hide_detail()
end

function M:dismiss_for_holder_close()
  self._pending_show_data = nil
  self._holder_cascade_show_state = nil
  self._holder_cascade_open_state = nil
  local state = self:get_cur_ui_state()
  if state == EUIState.Show then
    self._pending_hide = false
    self:change_state(EUIState.Hide)
    return
  end
  if state == EUIState.Hide or state == EUIState.Close or state == EUIState.Destroy or state == EUIState.Release then
    self._pending_hide = false
    return
  end
  self._pending_hide = true
end

function M:on_enable()
  panel_base.on_enable(self)
  if self._pending_hide then
    self:_finish_hide()
  end
end

function M:on_disable()
  panel_base.on_disable(self)
end

function M:on_state_enter(state)
  panel_base.on_state_enter(self, state)
end

function M:on_release()
  panel_base.on_release(self)
end

return M
