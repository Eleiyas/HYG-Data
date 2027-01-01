photo_module = photo_module or {}
photo_module._cname = "photo_module"
photo_module._record_photo_num = {}
photo_module._album_tab_record_pos = {}
photo_module.PreviewMode = {
  CameraPhoto = 1,
  AlbumPhoto = 2,
  DinePhoto = 3,
  SharePhoto = 4,
  WorldEditorCameraPhoto = 5,
  MainlineCameraPhoto = 6,
  RabbitTakePhoto = 7,
  RabbitPhotoExhibition = 8,
  SelectPhoto = 9
}

function photo_module:is_camera_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchClosePhotoCamera)
end

function photo_module:try_block_camera_with_tip()
  if not self:is_camera_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function photo_module:check_can_enter_camera_with_tip()
  if self:try_block_camera_with_tip() then
    return false
  end
  if not GameplayUtilities_Avatar.PhotographyUIValidateState() then
    UIUtil.show_tips_by_text_id("Common_Page_Lock_Tip")
    return false
  end
  return true
end

function photo_module:is_album_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchClosePhotoAlbum)
end

function photo_module:try_block_album_with_tip()
  if not self:is_album_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function photo_module:try_block_preview_action_with_tip(preview_mode)
  if preview_mode == self.PreviewMode.CameraPhoto then
    return self:try_block_camera_with_tip()
  end
  if preview_mode == self.PreviewMode.AlbumPhoto or preview_mode == self.PreviewMode.SelectPhoto then
    return self:try_block_album_with_tip()
  end
  return false
end

function photo_module:on_favorite_failed(error_code)
  if error_code == CS.miHoYo.HYG.Album.FavoriteErrorCode.LimitExceeded then
    UIUtil.show_tips_by_text_id("RetPhotoLikeLimitExceeded")
  end
end

local album_tab_type = {
  album_local = 1,
  album_share = 2,
  album_like = 3
}

function photo_module:open_album_page(extra_data)
  if self:try_block_album_with_tip() then
    return false
  end
  UIManagerInstance:open("UI/PhotoAlbum/PhotoAlbumPage", extra_data)
  return true
end

function photo_module:open_photo_share_dialog(photo_list)
  local extra_data = {photos = photo_list}
  UIManagerInstance:open("UI/PhotoShare/PhotoShareDialog", extra_data)
end

function photo_module:test_share_dialog()
  CsAlbumManagerUtil.SyncPhotoDataWithFolder()
  local all_photo_data = dic_to_list_table(CsAlbumManagerUtil.photoDataDic)
  photo_module:open_photo_share_dialog(all_photo_data)
end

function photo_module:record_photo_num(type)
  CsAlbumManagerUtil.SyncPhotoDataWithFolder()
  local all_photo_data = dic_to_list_table(CsAlbumManagerUtil.photoDataDic)
  self._record_photo_num[album_tab_type.album_local] = #all_photo_data
  self._record_photo_num[album_tab_type.album_like] = #all_photo_data
end

function photo_module:record_album_tab_pos(type, photo_id)
  self._album_tab_record_pos[type] = photo_id
end

function photo_module:get_album_tab_pos(type)
  return self._album_tab_record_pos[type] or 0
end

function photo_module:refresh_album()
  local page = UIManagerInstance:get_window_by_class("UI/PhotoAlbum/PhotoAlbumPage")
  page:refresh_album()
end

function photo_module:show_rabbit_take_photo(photo, npc_id, message)
  if not_null(photo) then
    EventCenter.Broadcast(EventID.LuaPrepareShowPhotoDialog, nil)
    photo.photoCommentNpcId = npc_id
    photo.photoComment = message
    CsAlbumModuleUtil.AddPhotoNpcComment(photo.photoId, photo.photoCommentNpcId, photo.photoComment)
    UIManagerInstance:open("UI/PhotoShare/PhotoShareDialog", {
      photos = {photo},
      preview_mode = photo_module.PreviewMode.RabbitTakePhoto
    })
  end
end

function photo_module:show_rabbit_photo_exhibition(photo, npc_id, message)
  if not_null(photo) then
    EventCenter.Broadcast(EventID.LuaPrepareShowPhotoDialog, nil)
    photo.photoCommentNpcId = npc_id
    photo.photoComment = message
    UIManagerInstance:open("UI/PhotoShare/PhotoShareDialog", {
      photos = {photo},
      preview_mode = photo_module.PreviewMode.RabbitPhotoExhibition
    })
  end
end

return photo_module or {}
