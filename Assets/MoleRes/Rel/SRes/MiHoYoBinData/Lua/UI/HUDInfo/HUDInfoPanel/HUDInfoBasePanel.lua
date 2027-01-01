local M = G.Class("HUDInfoBasePanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._ui_queue = {}
  self._main_page_gate = false
end

function M:register_events()
  base.register_events(self)
  if self._main_page_gate then
    self:add_lua_listener(lua_event_module.event_type.main_page_stable_open_change, pack(self, M._on_main_page_stable_open_change))
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if hud_info_module:is_area_paused(self._area_type) then
    return
  end
  self:_update_ui_queue()
end

function M:_is_main_page_gate_open()
  return UIIdleDetectManagerIns.main_stable_open
end

function M:_on_main_page_stable_open_change(is_stable_open)
  if is_stable_open then
    return
  end
  self:_abort_pending_ui()
end

function M:_abort_pending_ui()
  for i = #self._ui_queue, 1, -1 do
    local ui_data = self._ui_queue[i]
    local state = ui_data:get_state()
    if state == hud_info_module.hud_ui_state.pending or state == hud_info_module.hud_ui_state.preparing then
      ui_data:change_state(hud_info_module.hud_ui_state.closed)
      ui_data:set_panel(nil)
      table.remove(self._ui_queue, i)
    end
  end
end

function M:_update_ui_queue()
  error("not implement")
end

function M:_create_ui(hud_info_data, callback)
  local ui_type = hud_info_data.ui_type
  local ui_data = hud_info_data.ui_data
  local ui_class = hud_info_module.ui_type_to_ui_class[ui_type]
  if not ui_class then
    error("ui_class not found, ui_type:" .. ui_type)
  end
  local panel = self:add_panel_async(ui_class, ui_data, self.trans, function(panel)
    if callback then
      callback(panel)
    end
  end)
  panel:change_state(EUIState.Show)
end

function M:close_ui(instance)
  for i = #self._ui_queue, 1, -1 do
    local ui_data = self._ui_queue[i]
    if ui_data:get_panel() == instance then
      ui_data:change_state(hud_info_module.hud_ui_state.closed)
      ui_data:set_panel(nil)
      table.remove(self._ui_queue, i)
      break
    end
  end
  self:remove_panel_async(instance)
end

function M:handle_ui(data)
  if not self:_check_handle_ui(data.ui_type) then
    return false
  end
  local ui_type = data.ui_type
  local ui_data = data.ui_data
  for index, item in ipairs(self._ui_queue) do
    if self._ui_priority_map[item.ui_type] < self._ui_priority_map[ui_type] then
      table.insert(self._ui_queue, index, data)
      return true
    end
  end
  table.insert(self._ui_queue, data)
  return true
end

function M:remove_ui(ui_type)
  if not self:_check_handle_ui(ui_type) then
    return false
  end
  for i = #self._ui_queue, 1, -1 do
    local ui_data = self._ui_queue[i]
    if ui_data.ui_type == ui_type then
      if ui_data:get_panel() then
        self:remove_panel_async(ui_data:get_panel())
      end
      ui_data:change_state(hud_info_module.hud_ui_state.closed)
      ui_data:set_panel(nil)
      table.remove(self._ui_queue, i)
    end
  end
end

function M:_check_handle_ui(ui_type)
  if not self._area_type then
    return false
  end
  if not self._ui_priority_map then
    self._ui_priority_map = hud_info_module.area_type_to_ui_priority[self._area_type]
  end
  return (self._ui_priority_map and self._ui_priority_map[ui_type]) ~= nil
end

function M:get_showing_panel()
  for _, ui_data in ipairs(self._ui_queue) do
    if ui_data:get_state() == hud_info_module.hud_ui_state.showing then
      return ui_data:get_panel()
    end
  end
  return nil
end

return M
