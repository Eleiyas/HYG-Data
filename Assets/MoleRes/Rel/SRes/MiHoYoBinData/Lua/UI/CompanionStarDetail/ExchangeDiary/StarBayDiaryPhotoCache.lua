local M = G.Class("StarBayDiaryPhotoCache")

function M:__ctor()
  self._photo_cache = {}
end

local function is_texture_ready(album_photo)
  return not is_null(album_photo) and not is_null(album_photo.photoThumbnailSprite) and album_photo.photoThumbnailSprite.texture ~= nil
end

function M:prepare_photo(file_key, callback)
  if not string.is_valid(file_key) then
    callback(nil)
    return
  end
  local cache_data = self._photo_cache[file_key]
  if cache_data and cache_data.state == "ready" then
    callback(cache_data.photo)
    return
  end
  if cache_data and cache_data.state == "loading" then
    table.insert(cache_data.callbacks, callback)
    return
  end
  local raw_photo = CsAlbumManagerUtil.GetPhotoByCloudFileKey(file_key)
  if not_null(raw_photo) then
    self._photo_cache[file_key] = {
      state = "ready",
      photo = raw_photo,
      owned = false,
      texture_state = is_texture_ready(raw_photo) and "ready" or nil
    }
    callback(raw_photo)
    return
  end
  self._photo_cache[file_key] = {
    state = "loading",
    callbacks = {callback},
    photo = nil,
    owned = true,
    texture_state = nil
  }
  CsAlbumManagerUtil.PrepareTemporaryCloudPhotoForPreview(file_key, function(success, album_photo)
    local prepared = self._photo_cache[file_key]
    if prepared == nil then
      if success and not is_null(album_photo) then
        CsAlbumManagerUtil.ReleaseTemporaryCloudPhotoForPreview(album_photo)
      end
      return
    end
    prepared.state = not (not success or is_null(album_photo)) and "ready" or "failed"
    prepared.photo = success and album_photo or nil
    prepared.texture_state = success and is_texture_ready(album_photo) and "ready" or nil
    local callbacks = prepared.callbacks or {}
    prepared.callbacks = nil
    for _, cb in ipairs(callbacks) do
      cb(prepared.photo)
    end
  end)
end

function M:ensure_texture_ready(file_key, album_photo, callback)
  if not string.is_valid(file_key) or is_null(album_photo) then
    callback(false, album_photo)
    return
  end
  local cache_data = self._photo_cache[file_key]
  if cache_data == nil then
    callback(false, album_photo)
    return
  end
  if is_texture_ready(album_photo) then
    cache_data.texture_state = "ready"
    callback(true, album_photo)
    return
  end
  if cache_data.texture_state == "ready" then
    cache_data.texture_state = nil
  elseif cache_data.texture_state == "failed" then
    cache_data.texture_state = nil
  end
  cache_data.texture_callbacks = cache_data.texture_callbacks or {}
  if cache_data.texture_state == "loading" then
    table.insert(cache_data.texture_callbacks, callback)
    return
  end
  cache_data.texture_state = "loading"
  table.insert(cache_data.texture_callbacks, callback)
  album_photo:LoadPhotoThumbnailTextureAsync(function(success)
    local latest_cache = self._photo_cache[file_key]
    if latest_cache == nil then
      return
    end
    local texture_ready = success and is_texture_ready(album_photo)
    latest_cache.texture_state = texture_ready and "ready" or "failed"
    local callbacks = latest_cache.texture_callbacks or {}
    latest_cache.texture_callbacks = nil
    for _, cb in ipairs(callbacks) do
      cb(texture_ready, album_photo)
    end
  end)
end

function M:invalidate_texture(file_key)
  local cache_data = self._photo_cache[file_key]
  if cache_data == nil then
    return
  end
  cache_data.texture_state = nil
  cache_data.texture_callbacks = nil
end

function M:release()
  for _, cache_data in pairs(self._photo_cache) do
    if cache_data and cache_data.owned and cache_data.photo and not is_null(cache_data.photo) then
      CsAlbumManagerUtil.ReleaseTemporaryCloudPhotoForPreview(cache_data.photo)
    end
  end
  self._photo_cache = {}
end

return M
