local M = G.Class("CodexIconCache")
local max_unused_icons = 32
local max_overflow_icons = 32
local unused_icon_lifetime = 8
local max_release_per_frame = 4
local max_pending_loads_per_frame = 4
local visibility_check_interval = 0.25

function M:__ctor()
  self._entries = {}
  self._bindings = {}
  self._inactive_bindings = {}
  self._entry_count = 0
  self._loaded_count = 0
  self._binding_count = 0
  self._unused_count = 0
  self._unused_head = nil
  self._unused_tail = nil
  self._pending_count = 0
  self._pending_head = nil
  self._pending_tail = nil
  self._max_unused_icons = max_unused_icons
  self._max_overflow_icons = max_overflow_icons
  self._next_visibility_check = 0
  self._budget_frame = -1
  self._released_this_frame = 0
  self._loaded_this_frame = 0
  self._is_rebinding = false
  self._is_loading_enabled = true
end

local function normalize_path(path)
  if type(path) ~= "string" or path == "" then
    return nil
  end
  if path:sub(-4) ~= ".png" and path:sub(-4) ~= ".tga" then
    return path .. ".png"
  end
  return path
end

local function apply_sprite(image, sprite)
  image.sprite = sprite
  image.enabled = not is_null(sprite)
end

function M:get_proxy_limit()
  local used_count = self._entry_count - self._unused_count
  return used_count + self._max_unused_icons + self._max_overflow_icons
end

function M:set_image(image, path, defer_load)
  if is_null(image) then
    return
  end
  path = normalize_path(path)
  local image_id = image:GetInstanceID()
  self._inactive_bindings[image_id] = nil
  local binding = self._bindings[image_id]
  if binding and binding.image == image and binding.entry.path == path then
    apply_sprite(image, binding.entry.sprite)
    return
  end
  self:_unbind(image_id)
  apply_sprite(image, nil)
  if path == nil then
    return
  end
  local entry = self._entries[path]
  if entry == nil then
    entry = {path = path, ref_count = 0}
    if not defer_load and self._is_loading_enabled and self._loaded_count < self:get_proxy_limit() then
      if not self:_load_entry(entry) then
        return
      end
    else
      self:_append_pending(entry)
    end
    self._entries[path] = entry
    self._entry_count = self._entry_count + 1
  elseif entry.proxy and entry.ref_count == 0 then
    self:_remove_unused(entry)
  end
  entry.ref_count = entry.ref_count + 1
  binding = binding or {}
  binding.image = image
  binding.entry = entry
  self._bindings[image_id] = binding
  self._binding_count = self._binding_count + 1
  apply_sprite(image, entry.sprite)
end

function M:_load_entry(entry)
  local proxy = ResourcesUtil.AllocateAssetLoadProxy()
  local success, sprite = pcall(proxy.LoadSprite, proxy, entry.path)
  if not success or is_null(sprite) then
    ResourcesUtil.DeallocateAssetLoadProxy(proxy)
    if not success then
      error(sprite, 0)
    end
    return false
  end
  entry.proxy = proxy
  entry.sprite = sprite
  self._loaded_count = self._loaded_count + 1
  return true
end

function M:clear_image(image)
  if not is_null(image) then
    local image_id = image:GetInstanceID()
    self._inactive_bindings[image_id] = nil
    self:_unbind(image_id)
  end
end

function M:clear_bindings()
  for image_id, _ in pairs(self._inactive_bindings) do
    self._inactive_bindings[image_id] = nil
  end
  for image_id, _ in pairs(self._bindings) do
    self:_unbind(image_id)
  end
end

function M:_unbind(image_id)
  local binding = self._bindings[image_id]
  if binding == nil then
    return
  end
  if not is_null(binding.image) then
    apply_sprite(binding.image, nil)
  end
  self._bindings[image_id] = nil
  self._binding_count = self._binding_count - 1
  local entry = binding.entry
  entry.ref_count = entry.ref_count - 1
  if entry.ref_count == 0 then
    if entry.proxy then
      self:_append_unused(entry)
    else
      self:_remove_pending(entry)
      self._entries[entry.path] = nil
      self._entry_count = self._entry_count - 1
    end
  end
end

function M:begin_rebind()
  self._is_rebinding = true
end

function M:end_rebind()
  if self._is_rebinding then
    self._is_rebinding = false
    self._next_visibility_check = 0
  end
end

function M:pause_loading()
  self._is_loading_enabled = false
end

function M:resume_loading()
  self._is_loading_enabled = true
end

function M:_append_unused(entry)
  entry.unused_time = CS.UnityEngine.Time.realtimeSinceStartup
  entry.prev = self._unused_tail
  entry.next = nil
  if self._unused_tail then
    self._unused_tail.next = entry
  else
    self._unused_head = entry
  end
  self._unused_tail = entry
  self._unused_count = self._unused_count + 1
end

function M:_remove_unused(entry)
  if entry.prev then
    entry.prev.next = entry.next
  else
    self._unused_head = entry.next
  end
  if entry.next then
    entry.next.prev = entry.prev
  else
    self._unused_tail = entry.prev
  end
  entry.prev, entry.next = nil, nil
  self._unused_count = self._unused_count - 1
end

function M:_release_unused(entry)
  self:_remove_unused(entry)
  self._entries[entry.path] = nil
  self._entry_count = self._entry_count - 1
  self._loaded_count = self._loaded_count - 1
  entry.sprite = nil
  ResourcesUtil.DeallocateAssetLoadProxy(entry.proxy)
  entry.proxy = nil
end

function M:_append_pending(entry)
  entry.is_pending = true
  entry.pending_prev = self._pending_tail
  if self._pending_tail then
    self._pending_tail.pending_next = entry
  else
    self._pending_head = entry
  end
  self._pending_tail = entry
  self._pending_count = self._pending_count + 1
end

function M:_remove_pending(entry)
  if not entry.is_pending then
    return
  end
  if entry.pending_prev then
    entry.pending_prev.pending_next = entry.pending_next
  else
    self._pending_head = entry.pending_next
  end
  if entry.pending_next then
    entry.pending_next.pending_prev = entry.pending_prev
  else
    self._pending_tail = entry.pending_prev
  end
  entry.is_pending = false
  entry.pending_prev, entry.pending_next = nil, nil
  self._pending_count = self._pending_count - 1
end

function M:_load_pending()
  while self._pending_head and self._loaded_this_frame < max_pending_loads_per_frame and self._loaded_count < self:get_proxy_limit() do
    local entry = self._pending_head
    self:_remove_pending(entry)
    self._loaded_this_frame = self._loaded_this_frame + 1
    local ok, success = pcall(self._load_entry, self, entry)
    for image_id, binding in pairs(self._bindings) do
      if binding.entry == entry then
        if ok and success then
          if not is_null(binding.image) then
            apply_sprite(binding.image, entry.sprite)
          end
        else
          self:_unbind(image_id)
        end
      end
    end
    if not ok then
      error(success, 0)
    end
  end
end

function M:_trim_unused(now)
  while self._unused_head and self._released_this_frame < max_release_per_frame do
    local entry = self._unused_head
    if self._unused_count <= self._max_unused_icons and now - entry.unused_time < unused_icon_lifetime then
      break
    end
    self:_release_unused(entry)
    self._released_this_frame = self._released_this_frame + 1
  end
end

function M:update()
  if self._is_rebinding then
    return
  end
  local frame = CS.UnityEngine.Time.frameCount
  if frame ~= self._budget_frame then
    self._budget_frame = frame
    self._released_this_frame = 0
    self._loaded_this_frame = 0
  end
  local now = CS.UnityEngine.Time.realtimeSinceStartup
  if now >= self._next_visibility_check or 0 < self._pending_count then
    self._next_visibility_check = now + visibility_check_interval
    for image_id, binding in pairs(self._bindings) do
      if is_null(binding.image) then
        self:_unbind(image_id)
      elseif not binding.image.gameObject.activeInHierarchy then
        self:_unbind(image_id)
        binding.path = binding.entry.path
        binding.entry = nil
        self._inactive_bindings[image_id] = binding
      end
    end
  end
  for image_id, binding in pairs(self._inactive_bindings) do
    if is_null(binding.image) then
      self._inactive_bindings[image_id] = nil
    elseif self._is_loading_enabled and binding.image.gameObject.activeInHierarchy then
      self:set_image(binding.image, binding.path, true)
    end
  end
  self:_trim_unused(now)
  if self._is_loading_enabled then
    self:_load_pending()
  end
end

function M:get_unused_lifetime()
  return unused_icon_lifetime
end

function M:is_empty()
  return self._entry_count == 0
end

function M:release()
  self:clear_bindings()
  while self._unused_head do
    self:_release_unused(self._unused_head)
  end
  self._is_rebinding = false
  self._next_visibility_check = 0
  self._budget_frame = -1
  self._released_this_frame = 0
  self._loaded_this_frame = 0
end

return M
