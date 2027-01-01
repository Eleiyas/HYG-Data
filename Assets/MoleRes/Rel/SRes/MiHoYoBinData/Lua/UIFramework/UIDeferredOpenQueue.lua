local M = G.Class("UIDeferredOpenQueue")

function M:__ctor(ui_manager)
  self._ui_manager = ui_manager
  self._gate = nil
  self._entries = {}
  self._last_open_guid = nil
  self._releasing_entry = nil
  self._is_releasing = false
end

function M:set_gate(gate)
  self._gate = gate
end

function M:clear()
  self._entries = {}
  self._last_open_guid = nil
  self._releasing_entry = nil
  self._is_releasing = false
end

function M:get_count()
  return #self._entries
end

function M:try_intercept(class_name, extra_data)
  if self:_consume_releasing_entry(class_name, extra_data) then
    return false
  end
  local gate = self._gate
  if gate == nil then
    return false
  end
  local filter = gate.filters[class_name]
  if filter == nil or not filter(extra_data) then
    return false
  end
  if self._ui_manager:get_is_clearing() then
    return false
  end
  if not self:_should_queue() then
    return false
  end
  table.insert(self._entries, {class_name = class_name, extra_data = extra_data})
  Logger.Log("[UIDeferredOpenQueue] defer open " .. class_name)
  return true
end

function M:update()
  if #self._entries <= 0 then
    return
  end
  if not self:_can_release_head() then
    return
  end
  self:_release_head()
end

function M:_consume_releasing_entry(class_name, extra_data)
  local entry = self._releasing_entry
  if entry == nil then
    return false
  end
  if entry.class_name ~= class_name or entry.extra_data ~= extra_data then
    return false
  end
  self._releasing_entry = nil
  return true
end

function M:_should_queue()
  if #self._entries > 0 or self._is_releasing or self:_is_last_open_busy() then
    return true
  end
  return self._gate.is_blocking()
end

function M:_is_last_open_busy()
  if self._last_open_guid == nil then
    return false
  end
  if self._ui_manager:is_window_busy_by_guid(self._last_open_guid) then
    return true
  end
  self._last_open_guid = nil
  return false
end

function M:_can_release_head()
  if self:_is_last_open_busy() or self._ui_manager:get_is_clearing() then
    return false
  end
  if self._ui_manager:is_singleton_window_busy(self._entries[1].class_name) then
    return false
  end
  local gate = self._gate
  if gate == nil then
    return true
  end
  if gate.is_blocking() then
    return false
  end
  return gate.can_release == nil or gate.can_release()
end

function M:_release_head()
  local entry = table.remove(self._entries, 1)
  self._releasing_entry = entry
  self._is_releasing = true
  local ok, result = xpcall(function()
    return self._ui_manager:open(entry.class_name, entry.extra_data)
  end, debug.traceback)
  self._releasing_entry = nil
  self._is_releasing = false
  if not ok then
    self._last_open_guid = nil
    pcall(Logger.LogError, "[UIDeferredOpenQueue] release open error, entry dropped: " .. entry.class_name .. "\n" .. tostring(result))
    return
  end
  self._last_open_guid = result
  if result == nil then
    Logger.LogWarning("[UIDeferredOpenQueue] release open failed, entry dropped: " .. entry.class_name)
  end
end

return M
