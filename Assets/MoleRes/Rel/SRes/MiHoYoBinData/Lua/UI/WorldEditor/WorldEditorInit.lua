world_editor_module = world_editor_module or {}
world_editor_module._cname = "world_editor_module"
lua_module_mgr:require("UI/WorldEditor/WorldEditorUI")
lua_module_mgr:require("UI/WorldEditor/WorldEditorCommon")
lua_module_mgr:require("UI/WorldEditor/WorldEditorMain")

function world_editor_module:init()
  world_editor_module:add_event()
end

function world_editor_module:close()
  self:_finish_exit_world_editor()
  world_editor_module:remove_event()
  self:_stop_cross_day_exit_watch()
end

function world_editor_module:on_level_prepare()
  Logger.LogWarning(string.format("[WorldEditor] on_level_prepare exit_pending=%s in_editor=%s", tostring(self._exit_pending), tostring(self._is_in_world_editor)))
  if self._exit_pending then
    return
  end
  self._wait_for_temp_close_count_down = false
  self._is_in_world_editor = false
  self:_stop_cross_day_exit_watch()
  self:unlock_enter_input()
end

return world_editor_module
