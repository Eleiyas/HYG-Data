world_editor_module = world_editor_module or {}

function world_editor_module:add_event()
  world_editor_module:remove_event()
  self._events = {
    [EventID.OnWorldTempCloseVisitFailed] = pack(self, world_editor_module._on_world_temp_close_visit_failed),
    [EventID.WorldEdit.Common.OnExitRuntimeEditModeSuccess] = pack(self, world_editor_module._on_exit_runtime_edit_mode_success)
  }
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
  self._lua_events = {
    [lua_event_module.event_type.on_world_temp_close_count_down] = pack(self, world_editor_module._on_world_temp_close_count_down)
  }
  for event_id, fun in pairs(self._lua_events) do
    lua_event_module:add_listener(event_id, fun)
  end
end

function world_editor_module:remove_event()
  if self._events ~= nil then
    for event_id, fun in pairs(self._events) do
      EventCenter.LuaRemoveListener(event_id, fun)
    end
    self._events = nil
  end
  if self._lua_events ~= nil then
    for event_id, fun in pairs(self._lua_events) do
      lua_event_module:remove_listener(event_id, fun)
    end
    self._lua_events = nil
  end
end

function world_editor_module:_on_world_temp_close_count_down()
  if not self._wait_for_temp_close_count_down then
    return
  end
  self._wait_for_temp_close_count_down = false
  if CsPlayerVisitModuleUtil.GetWorldTempCloseVisitReason() ~= player_visit_module.world_temp_close_visit_reason.island_edit and CsPlayerVisitModuleUtil.GetWorldTempCloseVisitReason() ~= player_visit_module.world_temp_close_visit_reason.room_edit and CsPlayerVisitModuleUtil.GetWorldTempCloseVisitReason() ~= player_visit_module.world_temp_close_visit_reason.npc_room_edit then
    self:unlock_enter_input()
    return
  end
  world_editor_module:process_enter_world_editor()
end

function world_editor_module:_on_world_temp_close_visit_failed()
  if not self._wait_for_temp_close_count_down then
    return
  end
  local reason = CsPlayerVisitModuleUtil.GetWorldTempCloseVisitReason()
  if reason ~= player_visit_module.world_temp_close_visit_reason.island_edit and reason ~= player_visit_module.world_temp_close_visit_reason.room_edit and reason ~= player_visit_module.world_temp_close_visit_reason.npc_room_edit then
    return
  end
  self._wait_for_temp_close_count_down = false
  self:set_pending_miyouzhu_order_entry(false)
  self:unlock_enter_input()
end

return world_editor_module or {}
