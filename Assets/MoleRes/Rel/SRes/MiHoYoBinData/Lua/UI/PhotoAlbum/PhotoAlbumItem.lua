local M = G.Class("PhotoAlbumItem", G.UIBase)
local base = G.UIBase

function M:on_create()
  base.on_create(self)
  self:_bind_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:refresh()
  self:_refresh_state_data()
  self:set_active(true)
  self:_none_photo()
  self:_refresh_state()
  self:try_set_photo()
  return
end

function M:_refresh_state_data()
  self._data = self:get_extra_data()
  self._is_multiple_state = self._data.is_multiple_state
  self._is_selected = self._data.is_selected
  self.is_liked = self._data.is_liked
end

function M:_refresh_state()
  if self._is_multiple_state then
    self:to_multiple_state()
  else
    self:to_normal_state()
  end
end

function M:try_set_photo()
  if self._data == nil or is_null(self._data.info) then
    return
  end
  if self._data.info.photoId then
    local timestamp = math.floor(self._data.info.photoId / 1000)
    local date = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime())
    UIUtil.set_text(self._txt_date, date)
  end
  if not_null(self._data.info) then
    self._data.info:LoadPhotoThumbnailTextureAsync(function(has_tex)
      if has_tex and not_null(self._data.info.photoThumbnailSprite) then
        UIUtil.set_image(self._img_pic, self._data.info.photoThumbnailSprite, self:get_load_proxy())
        self._aspect_ratio_fitter.aspectRatio = self._data.info.photoThumbnailSprite.rect.width / self._data.info.photoThumbnailSprite.rect.height
      end
    end)
    self:_get_photo()
  end
end

function M:to_multiple_state()
  self:_refresh_like_tog()
  UIUtil.set_active(self._obj_icon_achieve, true)
  UIUtil.set_active(self._img_select_icon, self._is_selected)
  self._is_multiple_state = true
end

function M:to_normal_state()
  self:_refresh_like_tog()
  UIUtil.set_active(self._obj_icon_achieve, false)
  UIUtil.set_active(self._img_select_icon, false)
  self._is_multiple_state = false
  self._is_selected = false
end

function M:_none_photo()
  UIUtil.set_active(self._obj_none, true)
  UIUtil.set_active(self._obj_get, false)
end

function M:_get_photo()
  UIUtil.set_active(self._obj_none, false)
  UIUtil.set_active(self._obj_get, true)
end

function M:_bind_ui_listener()
  self:bind_callback(self._tog_like, pack(self, M._on_tog_like))
  self:bind_callback(self._btn_item, pack(self, M._on_btn))
end

function M:_on_tog_like(is_on)
  if photo_module:try_block_album_with_tip() then
    self:_revert_like_tog(is_on)
    return
  end
  if is_on then
    if self._data ~= nil and is_null(self._data.info) == false then
      CsAlbumManagerUtil.FavoritePhoto(self._data.info, function(error_code, is_succeed)
        if not is_succeed then
          photo_module:on_favorite_failed(error_code)
          self:_revert_like_tog(is_on)
        end
      end)
    end
  elseif self._data ~= nil and is_null(self._data.info) == false then
    local photo = self._data.info
    if photo.ShouldKeepAfterUnfavorite then
      CsAlbumManagerUtil.UnfavoritePhoto(photo, function(error_code, is_succeed)
        if not is_succeed then
          self:_revert_like_tog(is_on)
        end
      end)
    else
      do
        local popup = UIUtil.get_confirm_popup()
        local popup_content = UIUtil.get_text_by_id("UI_PhotoAlbum_Unfavorite_Delete_Warning")
        local popup_title = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Confirm_Title")
        local popup_confirm = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Confirm_Yes")
        local popup_cancel = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Confirm_No")
        popup:set_texts(popup_content, popup_confirm, popup_cancel, popup_title)
        popup:set_callbacks(function()
          if photo_module:try_block_album_with_tip() then
            self:_revert_like_tog(is_on)
            return
          end
          CsAlbumManagerUtil.UnfavoritePhoto(photo, function(error_code, is_succeed)
            if not is_succeed then
              self:_revert_like_tog(is_on)
            end
          end)
        end)
        popup:show()
      end
    end
  end
end

function M:_revert_like_tog(is_on)
  if is_null(self._tog_like) then
    return
  end
  self._tog_like:SetIsOnWithoutNotify(not is_on)
end

function M:_on_btn()
  if photo_module:try_block_album_with_tip() then
    return
  end
  if self._is_multiple_state then
    self._is_selected = not self._is_selected
    UIUtil.set_active(self._img_select_icon, self._is_selected)
  end
  if self._data ~= nil then
    self._data.on_item_btn(self._data, self._is_selected)
  end
end

function M:_refresh_like_tog()
  local is_liked = self.is_liked or false
  UIUtil.set_active(self._obj_tog_like, is_liked)
  if is_null(self._tog_like) then
    return
  end
  self._tog_like:SetIsOnWithoutNotify(false)
  if is_liked then
    self._tog_like:SetIsOnWithoutNotify(true)
  end
end

function M:refresh_like_state(is_liked)
  if is_liked == nil then
    if self._data == nil or is_null(self._data.info) then
      return
    end
    is_liked = self._data.info.isFavorite or false
  end
  self.is_liked = is_liked
  if self._data ~= nil then
    self._data.is_liked = is_liked
  end
  self:_refresh_like_tog()
end

function M:check_photo_data(data)
  return self._data.info == data
end

function M:get_photo_id()
  if self._data and self._data.info then
    return self._data.info.photoId
  end
  return nil
end

function M:set_selected(is_selected)
  self._is_selected = is_selected
  UIUtil.set_active(self._img_select_icon, self._is_selected)
end

function M:clear()
  if self._img_pic then
    self._img_pic.sprite = nil
  end
  if self._data and self._data.info and not_null(self._data.info.photoThumbnailSprite) then
    self._data.info:ClearThumbnail()
  end
end

return M
