local M = G.Class("HUDAchieveAreaPanel", "UI/HUDInfo/HUDInfoPanel/HUDInfoBasePanel")
local base = G.HUDInfoBasePanel

function M:init()
  base.init(self)
  self._area_type = hud_info_module.hud_area_type.achieve_area
  self._main_page_gate = true
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.lemi_footprint_page_show, pack(self, M._clear_lemi_achieve_tip))
end

function M:_update_ui_queue()
  if #self._ui_queue <= 0 then
    return
  end
  for _, ui_data in ipairs(self._ui_queue) do
    local state = ui_data:get_state()
    if state == hud_info_module.hud_ui_state.preparing or state == hud_info_module.hud_ui_state.showing then
      return
    end
    if state == hud_info_module.hud_ui_state.pending then
      if not self:_is_main_page_gate_open() then
        return
      end
      ui_data:change_state(hud_info_module.hud_ui_state.preparing)
      self:_create_ui(ui_data, function(panel)
        if ui_data:get_state() ~= hud_info_module.hud_ui_state.preparing then
          self:remove_panel_async(panel)
          return
        end
        ui_data:change_state(hud_info_module.hud_ui_state.showing)
        ui_data:set_panel(panel)
      end)
      return
    end
  end
end

function M:_clear_lemi_achieve_tip()
  self:remove_ui(hud_info_module.hud_ui_type.lemi_achieve_tip)
end

return M
