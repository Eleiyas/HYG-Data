hud_info_module = hud_info_module or {}
hud_info_module._cname = "hud_info_module"

function hud_info_module:show_hud_info_ui(ui_type, ui_data)
  lua_event_module:send_event(lua_event_module.event_type.add_hud_info_ui, ui_type, ui_data)
end

function hud_info_module:remove_hud_info_ui(ui_type)
  lua_event_module:send_event(lua_event_module.event_type.remove_hud_info_ui, ui_type)
end

local DEFAULT_AREA_PAUSE_DURATION = 30

function hud_info_module:pause_area(area_type, key, duration)
  if area_type == nil or key == nil then
    return
  end
  self._area_pause_keys = self._area_pause_keys or {}
  local keys = self._area_pause_keys[area_type]
  if keys == nil then
    keys = {}
    self._area_pause_keys[area_type] = keys
  end
  keys[key] = Time.realtimeSinceStartup + (duration or DEFAULT_AREA_PAUSE_DURATION)
end

function hud_info_module:resume_area(area_type, key)
  if self._area_pause_keys == nil then
    return
  end
  local keys = self._area_pause_keys[area_type]
  if keys ~= nil then
    keys[key] = nil
  end
end

function hud_info_module:is_area_paused(area_type)
  if self._area_pause_keys == nil then
    return false
  end
  local keys = self._area_pause_keys[area_type]
  if keys == nil then
    return false
  end
  local now = Time.realtimeSinceStartup
  local is_paused = false
  for key, deadline in pairs(keys) do
    if deadline <= now then
      keys[key] = nil
      Logger.LogWarning("hud_info_module: area pause timeout, auto resume. area:" .. tostring(area_type) .. " key:" .. tostring(key))
    else
      is_paused = true
    end
  end
  return is_paused
end

function hud_info_module:set_occupant(area_type, is_show)
  if area_type == nil then
    return
  end
  self._occupied_area_type = self._occupied_area_type or {}
  local was_occupied = self:is_occupied(area_type)
  local count = self._occupied_area_type[area_type] or 0
  if is_show then
    count = count + 1
  elseif 0 < count then
    count = count - 1
  end
  self._occupied_area_type[area_type] = count
  local occupied = self:is_occupied(area_type)
  if was_occupied ~= occupied then
    lua_event_module:send_event(lua_event_module.event_type.hud_info_area_occupied_change, area_type, occupied)
  end
end

function hud_info_module:is_occupied(area_type)
  if self._occupied_area_type == nil then
    return false
  end
  if area_type ~= nil then
    return 0 < (self._occupied_area_type[area_type] or 0)
  end
  for _, count in pairs(self._occupied_area_type) do
    if 0 < count then
      return true
    end
  end
  return false
end

return hud_info_module or {}
