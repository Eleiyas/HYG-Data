loading_tips_module = loading_tips_module or {}
loading_tips_module._cname = "loading_tips_module"
lua_module_mgr:require("UI/Loading/LoadingTipsData")

function loading_tips_module:init()
  self:add_event()
end

function loading_tips_module:add_event()
  self:remove_event()
  self._events = {
    [EventID.OnAllTaskInfoInited] = pack(self, self.init_tips_data),
    [EventID.OnFinishedTaskListAdd] = pack(self, self.on_tasks_finished)
  }
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function loading_tips_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function loading_tips_module:clear_on_disconnect()
end

function loading_tips_module:close()
  self:remove_event()
  self:reset_scene_cache()
  self._show_by_scene = nil
  self._show_by_tag = nil
  self._blockonly_tips = nil
  self._common_tips = nil
  self._tip_block = nil
  self._used_tags = nil
  self._locked_tasks = nil
  self._intervals = nil
  self._persist_enabled = nil
  self._gm_tip_queue = nil
end

return loading_tips_module or {}
