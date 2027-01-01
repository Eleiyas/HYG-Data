local M = G.Class("PhotoPreviewPanel", G.UIPanel)
local base = G.UIPanel
local translate_util = require("Common/TranslateUtil")
local PreviewMode = photo_module.PreviewMode
local start_vector = Vector2.left
local max_length = 300
local rotation_angle_x = 1
local rotation_angle_y = 1
local rotation_speed = 60
local rotation_angle_x_addition = 0

function M:init()
  base.init(self)
  self.config.input_penetrate = false
  self._is_close = false
  self._hide_delete = false
  self._hide_favorite = false
  self._start_ratio = -0.7
  self._cur_index = 1
  self._max_photo_count = 1
  self._cur_photo_data = nil
  self._displayed_photo_data = nil
  self._photo_list = nil
  self._need_refresh_sprite = true
  self._cancel_save_camera_photo = false
  self._is_retake = false
  self._is_confirmed = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._is_confirmed = false
  local player_uid = player_module:get_player_uid()
  local player_name = player_module:get_player_name()
  UIUtil.set_text(self._txt_uid, "UID: " .. tostring(player_uid))
  UIUtil.set_text(self._txt_name, player_name)
  self.data = self:get_extra_data()
  if self.data == nil then
    return
  end
  self._preview_mode = self.data.mode
  self._hide_delete = self.data.hide_delete == true
  self._hide_favorite = self.data.hide_favorite == true
  if self._preview_mode == PreviewMode.DinePhoto or self._preview_mode == PreviewMode.CameraPhoto or self._preview_mode == PreviewMode.MainlineCameraPhoto or self._preview_mode == PreviewMode.WorldEditorCameraPhoto then
    if not_null(self.data.sprite) and not is_null(self.data.sprite.texture) then
      UIUtil.set_image(self._img_photo, self.data.sprite, self:get_load_proxy())
      self._img_aspect_fitter.aspectRatio = self.data.sprite.rect.width / self.data.sprite.rect.height
    else
      self._img_photo.sprite = nil
    end
    self._need_refresh_sprite = false
    self._cur_photo_data = nil
    self._cancel_save_camera_photo = false
    self._is_retake = false
    if self._txt_num_title then
      UIUtil.set_active(self._txt_num_title, false)
    end
    if self._txt_total then
      UIUtil.set_active(self._txt_total, self._preview_mode ~= PreviewMode.WorldEditorCameraPhoto)
    end
    if self._txt_date then
      UIUtil.set_text(self._txt_date, TextMapFormatUtil.FormatDateYMD(DateTime.Now))
    end
    if not_null(self._trans_sharer_content) then
      UIUtil.set_active(self._trans_sharer_content, false)
    end
  else
    self._cur_index = self.data.index
    self._photo_list = self.data.photo_list
    self._max_photo_count = #self._photo_list
    self:_refresh_cur_photo()
    if self._txt_num_title then
      UIUtil.set_active(self._txt_num_title, true)
    end
    if not_null(self._trans_sharer_content) then
      UIUtil.set_active(self._trans_sharer_content, true)
    end
  end
  self._cur_angle = 0
  self._start_ratio = -0.7
  self:_refresh_btn()
  self:_refresh_arrow()
end

function M:on_disable()
  base.on_disable(self)
  self._img_photo.sprite = nil
  if not_null(self._displayed_photo_data) and self._displayed_photo_data ~= self._cur_photo_data then
    self._displayed_photo_data:ClearPhoto()
  end
  self._displayed_photo_data = nil
  local is_camera_mode = self._preview_mode == PreviewMode.CameraPhoto or self._preview_mode == PreviewMode.MainlineCameraPhoto or self._preview_mode == PreviewMode.WorldEditorCameraPhoto
  local should_discard_camera_photo = is_camera_mode and self.data and self.data.guid and not self._is_retake and self._cancel_save_camera_photo and is_null(self._cur_photo_data)
  if should_discard_camera_photo then
    CsCameraManagerUtil.DiscardPhotoTexture(self.data.guid)
    self.data.guid = nil
  end
  if is_camera_mode and self._is_retake then
    self._is_retake = false
  elseif is_camera_mode and not self._cancel_save_camera_photo then
    local data = self.data
    local need_save_to_album = self._need_save_to_album
    local holder = self.holder
    local panel_ref = self
    self:_save_photo_async(function(photo_id)
      local is_session_valid = data == nil or data.is_session_valid == nil or data.is_session_valid()
      if photo_id and photo_id ~= 0 and data then
        CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.save_photo, "save_photo", {
          player_expression_id = data.bp_player_expression_id or 0,
          photography_mode = data.bp_photography_mode or 0,
          invite_npc = data.bp_invite_npc or "",
          trans_no = tostring(photo_id),
          player_info = data.bp_player_info or ""
        })
      end
      if is_session_valid and holder and holder.fly_save_photo_item then
        holder:fly_save_photo_item(photo_id)
      end
      if need_save_to_album and photo_id and photo_id ~= 0 then
        local photo_data = CsAlbumManagerUtil.GetPhoto(photo_id)
        if not_null(photo_data) then
          M._save_photo_to_album(panel_ref, photo_data)
        end
      end
      if data and data.action then
        data.action(photo_id)
        data.action = nil
      end
    end)
  elseif is_camera_mode and self._cancel_save_camera_photo and not_null(self._cur_photo_data) then
    local photo_data = self._cur_photo_data
    local photo_id = photo_data.photoId
    if self.holder and self.holder.fly_save_photo_item then
      self.holder:fly_save_photo_item(photo_id)
    end
    if self._need_save_to_album and photo_id and photo_id ~= 0 then
      self:_save_photo_to_album(photo_data)
    end
    if self.data and self.data.action then
      self.data.action(photo_id)
      self.data.action = nil
    end
  else
    if self._preview_mode == PreviewMode.AlbumPhoto and self._cur_photo_data then
      self._cur_photo_data:ClearPhoto()
    end
    if self.data and self.data.action then
      self.data.action(0)
      self.data.action = nil
    end
  end
  if self.data and self.data.confirm_action and self._is_confirmed then
    self.data.confirm_action()
    self.data.confirm_action = nil
  end
  self._need_save_to_album = false
  self._is_confirmed = false
  local is_transient_sprite_mode = is_camera_mode or self._preview_mode == PreviewMode.DinePhoto
  if is_transient_sprite_mode then
    self.data = nil
    self:set_extra_data(nil)
    self._preview_mode = nil
  end
end

function M:reset_after_parent_disable()
  if not self.is_active then
    return
  end
  self._img_photo.sprite = nil
  self:_inner_set_active(false)
end

function M:on_destroy()
  base.on_destroy(self)
  if self._photo_view then
    self._photo_view:DOKill(true)
  end
  if self.is_active then
    CsHYGGlobalPostProcessManagerUtil.DisableBlur()
  end
end

function M:update(deltaTime)
  if self._photo_view == nil or self.is_active == false or self._is_close then
    return
  end
  if self._preview_mode and self._preview_mode == PreviewMode.AlbumPhoto then
    return
  end
  if self._need_refresh_sprite then
    self:_refresh_sprite()
  end
  if self._start_ratio < 1 then
    self._start_ratio = self._start_ratio + deltaTime
    if self._start_ratio > 1 then
      self._start_ratio = 1
    end
  end
  local point = Vector2(InputUtil.mousePosition.x, InputUtil.mousePosition.y)
  if RectTransformUtility.RectangleContainsScreenPoint(self._photo_view, point, UIManagerInstance.ui_camera) then
    point.x = point.x - Screen.width / 2
    point.y = point.y - Screen.height / 2
    local length = point.magnitude
    point = point.normalized
    local angle = Vector2.Angle(point, start_vector)
    if point.y < 0 then
      angle = 180 + (180 - angle)
    end
    self._cur_angle = angle
    self._photo_view.rotation = self:_get_quaternion_by_angle(angle, length / max_length * self._start_ratio)
  else
    self._cur_angle = self._cur_angle - deltaTime * rotation_speed
    if 0 > self._cur_angle then
      self._cur_angle = 360 + self._cur_angle
    end
    self._photo_view.rotation = self:_get_quaternion_by_angle(self._cur_angle, self._start_ratio)
  end
end

function M:_get_quaternion_by_angle(angle, ratio)
  angle = angle % 360
  local radians = math.rad(angle)
  local sin_value = math.sin(radians)
  local cos_value = math.cos(radians)
  if ratio == nil then
    ratio = 1
  end
  if ratio < 0 then
    ratio = 0
  elseif 1 < ratio then
    ratio = 1
  end
  return Quaternion.Euler(sin_value * rotation_angle_x * ratio + rotation_angle_x_addition, cos_value * rotation_angle_y * ratio, 0)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaPhotoFavoriteStateChanged, function(photo_id)
    if self._is_close or is_null(self._toggle_like) or not self._toggle_like.gameObject.activeSelf then
      return
    end
    if is_null(self._cur_photo_data) or self._cur_photo_data.photoId ~= photo_id then
      return
    end
    self._toggle_like.isOnValue = self._cur_photo_data.isFavorite
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_try_block_preview_action()
  return photo_module:try_block_preview_action_with_tip(self._preview_mode)
end

function M:_is_current_photo_displayed()
  return not_null(self._cur_photo_data) and self._displayed_photo_data == self._cur_photo_data and not is_null(self._img_photo) and not_null(self._img_photo.sprite)
end

function M:_can_use_current_photo()
  if self._preview_mode == PreviewMode.AlbumPhoto or self._preview_mode == PreviewMode.SelectPhoto then
    return self:_is_current_photo_displayed()
  end
  return true
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._btn_retake, function()
    if self:_try_block_preview_action() then
      return
    end
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("UI_PhotoPreview_Retake_Confirm_Content"), UIUtil.get_text_by_id("UI_PhotoPreview_Retake_Confirm_Yes"), UIUtil.get_text_by_id("UI_PhotoPreview_Retake_Confirm_No"), UIUtil.get_text_by_id("UI_PhotoPreview_Retake_Confirm_Title"))
    popup:set_callbacks(function()
      self._cancel_save_camera_photo = true
      self._is_retake = true
      self:_on_btn_close_click()
    end)
    popup:show()
  end)
  self:bind_callback(self._btn_save, function()
    if not self:_can_use_current_photo() then
      return
    end
    if self:_try_block_preview_action() then
      return
    end
    if self._preview_mode == PreviewMode.AlbumPhoto then
      self:_save_photo_to_album()
    elseif self._preview_mode == PreviewMode.DinePhoto then
      self:_save_photo(true)
    elseif self._preview_mode == PreviewMode.CameraPhoto or self._preview_mode == PreviewMode.MainlineCameraPhoto or self._preview_mode == PreviewMode.WorldEditorCameraPhoto then
      self._need_save_to_album = true
      self:_on_btn_close_click()
    end
  end)
  self:bind_callback(self._toggle_like, function(is_on)
    if not self:_can_use_current_photo() then
      if not_null(self._cur_photo_data) then
        self._toggle_like.isOnValue = self._cur_photo_data.isFavorite
      end
      return
    end
    if self:_try_block_preview_action() then
      self._toggle_like.isOnValue = not is_on
      return
    end
    if self._cur_photo_data then
      if self._cur_photo_data.IsFavoriteOperationInProgress then
        self._toggle_like.isOnValue = not is_on
        return
      end
      if is_on then
        CsAlbumManagerUtil.FavoritePhoto(self._cur_photo_data, function(error_code, is_succeed)
          if not is_succeed then
            photo_module:on_favorite_failed(error_code)
            self:_refresh_cur_photo()
          end
        end)
      else
        local photo = self._cur_photo_data
        if photo.ShouldKeepAfterUnfavorite then
          CsAlbumManagerUtil.UnfavoritePhoto(photo, function(error_code, is_succeed)
            if is_succeed then
              self:_on_unfavorite_succeed()
            else
              self:_refresh_cur_photo()
            end
          end)
        else
          self._toggle_like.isOnValue = true
          do
            local popup = UIUtil.get_confirm_popup()
            local popup_content = UIUtil.get_text_by_id("UI_PhotoAlbum_Unfavorite_Delete_Warning")
            local popup_title = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Confirm_Title")
            local popup_confirm = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Confirm_Yes")
            local popup_cancel = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Confirm_No")
            popup:set_texts(popup_content, popup_confirm, popup_cancel, popup_title)
            popup:set_callbacks(function()
              CsAlbumManagerUtil.UnfavoritePhoto(photo, function(error_code, is_succeed)
                if is_succeed then
                  if self._displayed_photo_data == photo then
                    self._displayed_photo_data = nil
                  end
                  if self._cur_photo_data == photo then
                    self._cur_photo_data = nil
                  end
                  self:_on_unfavorite_succeed()
                else
                  self:_refresh_cur_photo()
                end
              end)
            end)
            popup:show()
          end
        end
      end
    end
  end)
  self:bind_callback(self._btn_delete, function()
    if self:_try_block_preview_action() then
      return
    end
    self:_on_btn_del_click()
  end)
  self:bind_callback(self._btn_arrow_left, function()
    if self._cur_index > 1 then
      self._cur_index = self._cur_index - 1
    end
    self:_refresh_cur_photo()
    self:_refresh_arrow()
  end)
  self:bind_callback(self._btn_arrow_right, function()
    if self._cur_index < self._max_photo_count then
      self._cur_index = self._cur_index + 1
    end
    self:_refresh_cur_photo()
    self:_refresh_arrow()
  end)
  self:bind_callback(self._btn_share, function()
    if not self:_can_use_current_photo() then
      return
    end
    if self:_try_block_preview_action() then
      return
    end
    if self._preview_mode == PreviewMode.AlbumPhoto then
      UIManagerInstance:open("UI/Share/ShareAlbumPhotoDialog", self._cur_photo_data)
    elseif self._preview_mode == PreviewMode.CameraPhoto or self._preview_mode == PreviewMode.WorldEditorCameraPhoto then
      if not_null(self._cur_photo_data) then
        UIManagerInstance:open("UI/Share/SharePhotoDialog", self._cur_photo_data)
      else
        self._cancel_save_camera_photo = true
        self:_save_photo_async(function(photo_id)
          if photo_id and photo_id ~= 0 then
            local photo_data = CsAlbumManagerUtil.GetPhoto(photo_id)
            UIManagerInstance:open("UI/Share/SharePhotoDialog", photo_data)
            self._cur_photo_data = photo_data
            self:_refresh_sprite()
          end
        end)
      end
    end
  end)
  self:bind_callback(self._btn_transport, function()
    if not self:_can_use_current_photo() then
      return
    end
    if self:_try_block_preview_action() then
      return
    end
    if self._preview_mode == PreviewMode.AlbumPhoto then
      self:set_active(false)
      photo_module:share_photo_single(self._cur_photo_data)
    elseif self._preview_mode == PreviewMode.CameraPhoto or self._preview_mode == PreviewMode.MainlineCameraPhoto then
      if not_null(self._cur_photo_data) then
        self._cancel_save_camera_photo = true
        local photo_data = self._cur_photo_data
        self:set_active(false)
        photo_module:share_photo_single(photo_data)
      else
        self._cancel_save_camera_photo = true
        self:_save_photo_async(function(photo_id)
          if photo_id and photo_id ~= 0 then
            local photo_data = CsAlbumManagerUtil.GetPhoto(photo_id)
            self._cur_photo_data = photo_data
            self:set_active(false)
            photo_module:share_photo_single(photo_data)
          end
        end)
      end
    end
  end)
  if not_null(self._btn_confirm) then
    self:bind_callback(self._btn_confirm, function()
      if not self:_can_use_current_photo() then
        return
      end
      if self:_try_block_preview_action() then
        return
      end
      if self._preview_mode == PreviewMode.SelectPhoto then
        self._is_confirmed = true
        self:set_active(false)
      end
    end)
  end
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:_play_angle_exit_tween()
  self.binder:PlayAnimation("Eff_Ani_UI_CameraPicPage_Close", function()
    self:set_active(false)
  end)
end

function M:_play_angle_exit_tween()
  self._photo_view:DOKill(true)
  self._photo_view:DORotateQuaternion(Quaternion.Euler(0, 0, 0), 0.2)
end

function M:_on_btn_del_click()
  if self._hide_delete then
    return
  end
  if not self:_can_use_current_photo() then
    return
  end
  local deleting_photo = self._cur_photo_data
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Photo_Delete_Check2"), UIUtil.get_text_by_id("Photo_Delete_Check4"), UIUtil.get_text_by_id("Photo_Delete_Check3"), UIUtil.get_text_by_id("Photo_Delete_Check1"))
  popup:set_callbacks(function()
    if not self:_can_use_current_photo() or self._cur_photo_data ~= deleting_photo then
      return
    end
    if self._preview_mode == PreviewMode.AlbumPhoto then
      if not_null(deleting_photo) then
        CsAlbumManagerUtil.DeletePhoto(deleting_photo, function(is_succeed)
          if is_succeed then
            if self._displayed_photo_data == deleting_photo then
              self._displayed_photo_data = nil
            end
            local deleting_index
            for index, photo_data in ipairs(self._photo_list) do
              if photo_data == deleting_photo then
                deleting_index = index
                break
              end
            end
            if deleting_index == nil then
              return
            end
            table.remove(self._photo_list, deleting_index)
            self._max_photo_count = #self._photo_list
            if self._max_photo_count == 0 then
              self._cur_photo_data = nil
              self:set_active(false)
            else
              if deleting_index < self._cur_index then
                self._cur_index = self._cur_index - 1
              end
              if self._cur_index > self._max_photo_count then
                self._cur_index = self._max_photo_count
              end
              self:_refresh_cur_photo()
            end
            self:_refresh_arrow()
            photo_module:refresh_album()
          else
          end
        end)
      end
    elseif self._preview_mode == PreviewMode.CameraPhoto or self._preview_mode == PreviewMode.MainlineCameraPhoto or self._preview_mode == PreviewMode.WorldEditorCameraPhoto then
      self._cancel_save_camera_photo = true
      self:_on_btn_close_click()
    end
  end)
  popup:show()
end

function M:set_active(active)
  if active then
    self:_inner_set_active(true)
    self:on_enable()
    self:play_enter_anim()
  else
    self:_inner_set_active(false)
    self:on_disable()
  end
end

function M:exit_anim_call_back()
  base.exit_anim_call_back(self)
  UIManagerInstance:close(self.guid)
end

function M:_save_photo(show_tip)
  if self.data.guid then
    local photo_id = CsCameraManagerUtil.SavePhoto(self.data.guid)
    if photo_id and photo_id ~= 0 then
      self:_try_save_clothing_data(photo_id)
    end
    if show_tip then
      if photo_id and photo_id ~= 0 then
        UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Save_To_Album_Tip")
      else
        UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Save_Error_Tip")
      end
    end
    return photo_id
  end
  return 0
end

function M:_save_photo_async(callback)
  local data = self.data
  if data and data.guid then
    if data.task_id and data.task_id ~= 0 then
      CsCameraManagerUtil.SaveTaskPhotoAsync(data.guid, data.task_id, data.task_photo_index, function(photo_id)
        if photo_id and photo_id ~= 0 then
          M._try_save_clothing_data(self, photo_id, data)
        end
        if callback then
          callback(photo_id or 0)
        end
      end)
    else
      CsCameraManagerUtil.SavePhotoAsync(data.guid, function(photo_id)
        if photo_id and photo_id ~= 0 then
          M._try_save_clothing_data(self, photo_id, data)
        end
        if callback then
          callback(photo_id or 0)
        end
      end)
    end
  elseif callback then
    callback(0)
  end
end

function M:_try_save_clothing_data(photo_id, data)
  data = data or self.data
  if data and data.clothing_and_appearance_info and data.clothing_and_appearance_info ~= "" then
    CsAlbumManagerUtil.SavePhotoOotdData(photo_id, data.clothing_and_appearance_info)
  end
end

function M:_save_to_album(photo_data)
  photo_data = photo_data or self._cur_photo_data
  if not_null(photo_data) then
    local is_success = CsAlbumManagerUtil.SaveToPhotoAlbum(photo_data)
    if is_success then
      local save_path = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Save_Path")
      local runtime_platform = ApplicationUtil.GetTargetPlatform()
      if runtime_platform == CS.Proto.PlatformType.Pc then
        save_path = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Save_Path_Pc")
        save_path = save_path .. "/" .. CsAlbumManagerUtil.PhotoAlbumSavePath
      else
        save_path = UIUtil.get_text_by_id("UI_PhotoAlbum_Multiple_Select_Save_Path_Other")
      end
      UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Multiple_Select_Tips_Save_Success", save_path)
    else
      UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Save_Error_Tip")
    end
  end
end

function M:_save_photo_to_album(photo_data)
  photo_data = photo_data or self._cur_photo_data
  if not_null(photo_data) then
    if CsAlbumManagerUtil.CheckAlbumPermission() then
      M._save_to_album(self, photo_data)
    else
      CsAlbumManagerUtil.RequestAlbumPermission(function(state)
        if state then
          M._save_to_album(self, photo_data)
        else
          UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Save_Error_Tip")
        end
      end)
    end
  end
end

function M:_on_unfavorite_succeed()
  if self.data.tab and self.data.tab == 3 then
    table.remove(self._photo_list, self._cur_index)
    self._max_photo_count = #self._photo_list
    if self._max_photo_count == 0 then
      self:set_active(false)
    else
      if self._cur_index > self._max_photo_count then
        self._cur_index = self._max_photo_count
      end
      self:_refresh_cur_photo()
    end
    self:_refresh_arrow()
  end
  photo_module:refresh_album()
end

function M:has_deleted_photo_by_photo_id(photo_id)
  if not (not self._is_close and self._photo_list and photo_id) or photo_id == 0 then
    return false
  end
  for i = 1, #self._photo_list do
    local photo = self._photo_list[i]
    if is_null(photo) or photo.photoId == 0 or photo.photoId == photo_id or photo == self._cur_photo_data and is_null(photo.photoSprite) then
      return true
    end
  end
  return false
end

function M:has_deleted_photo_by_file_keys(file_key_list)
  if not (not self._is_close and self._photo_list) or is_null(file_key_list) then
    return false
  end
  local file_keys = list_to_table(file_key_list)
  for i = 1, #self._photo_list do
    local photo = self._photo_list[i]
    if is_null(photo) or photo.photoId == 0 or photo == self._cur_photo_data and is_null(photo.photoSprite) then
      return true
    end
    if photo.cloudFileKey and photo.cloudFileKey ~= "" and table.contains(file_keys, photo.cloudFileKey) then
      return true
    end
  end
  return false
end

function M:_refresh_cur_photo()
  self._cur_photo_data = self._photo_list[self._cur_index]
  self:_refresh_sprite()
  local show_favorite = self._preview_mode == PreviewMode.AlbumPhoto and not self._hide_favorite
  UIUtil.set_active(self._toggle_like, show_favorite)
  if self._cur_photo_data and show_favorite then
    self._toggle_like.isOnValue = self._cur_photo_data.isFavorite
  end
  UIUtil.set_active(self._txt_total, self._preview_mode ~= PreviewMode.SelectPhoto and self._preview_mode ~= PreviewMode.WorldEditorCameraPhoto)
  if self._preview_mode ~= PreviewMode.AlbumPhoto then
    local timestamp = math.floor(self._cur_photo_data.photoId / 1000)
    local date = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime())
    if self._txt_date then
      UIUtil.set_text(self._txt_date, date)
    end
    UIUtil.set_text(self._txt_num, tostring(self._cur_index) .. "/" .. tostring(self._max_photo_count))
    UIUtil.set_active(self._trans_take_head, false)
    UIUtil.set_active(self._txt_comment, false)
    if self._preview_mode == PreviewMode.SelectPhoto and not_null(self._txt_confirm_btn) then
      local text = UIUtil.get_text_by_id("Signboard_Photoconfirm")
      UIUtil.set_text(self._txt_confirm_btn, text)
    end
  else
    local timestamp = math.floor(self._cur_photo_data.photoId / 1000)
    local date = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime())
    if self._txt_date then
      UIUtil.set_text(self._txt_date, date)
    end
    UIUtil.set_text(self._txt_num, tostring(self._cur_index))
    UIUtil.set_text(self._txt_total, "/" .. tostring(self._max_photo_count))
    if self._state_group_friend then
      local is_show_npc_comment = self._cur_photo_data.photoCommentNpcId ~= 0
      UIUtil.set_active(self._trans_take_head, is_show_npc_comment)
      UIUtil.set_active(self._txt_comment, is_show_npc_comment)
      if is_show_npc_comment then
        self._state_group_friend:SetState(0)
        local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), self._cur_photo_data.photoCommentNpcId)
        if npc_cfg then
          UIUtil.set_image(self._img_take_head, npc_cfg.iconnamesmall, self:get_load_proxy())
          UIUtil.set_text(self._txt_name, npc_cfg.name)
        end
        local comment = self._cur_photo_data.photoComment
        translate_util.apply_with_translation(comment, translate_util.SCENE_LLM_TEXT, function(display_text)
          UIUtil.set_text(self._txt_comment, display_text)
          if not is_null(self._txt_comment) and self._txt_comment.gameObject.activeInHierarchy then
            self._txt_comment:ForceMeshUpdate()
          end
        end, function()
          return not is_null(self._txt_comment) and not_null(self._cur_photo_data) and self._cur_photo_data.photoComment == comment
        end)
      else
        local uid = self._cur_photo_data.ownerUid
        local is_friend = social_module:is_friend(uid)
        local is_self = uid == 0 or uid == player_module:get_player_uid()
        self._state_group_friend:SetState((is_friend or is_self) and 0 or 1)
        if is_friend then
          local friend_info = social_module:get_friend_info_by_uid(uid)
          UIUtil.set_text(self._txt_name, friend_info:get_nick_name_with_remark_name())
        else
          UIUtil.set_text(self._txt_name, player_module:get_player_name())
        end
      end
    end
  end
end

function M:_refresh_sprite()
  local photo_data = self._cur_photo_data
  if not_null(photo_data) then
    self._need_refresh_sprite = false
    photo_data:LoadPhotoTextureAsync(function(has_tex)
      if not (not self._is_close and self.is_active) or is_null(self._img_photo) or self._cur_photo_data ~= photo_data then
        if self._cur_photo_data ~= photo_data and self._displayed_photo_data ~= photo_data then
          photo_data:ClearPhoto()
        end
        return
      end
      if has_tex then
        if not_null(photo_data.photoSprite) then
          local previous_photo_data = self._displayed_photo_data
          UIUtil.set_image(self._img_photo, photo_data.photoSprite, self:get_load_proxy())
          self._img_aspect_fitter.aspectRatio = photo_data.photoSprite.rect.width / photo_data.photoSprite.rect.height
          self._displayed_photo_data = photo_data
          if not_null(previous_photo_data) and previous_photo_data ~= photo_data then
            previous_photo_data:ClearPhoto()
          end
          self._need_refresh_sprite = false
        else
          self._need_refresh_sprite = true
        end
      end
    end)
  end
end

function M:_refresh_btn()
  if self._btn_retake then
    UIUtil.set_active(self._btn_retake, self.data ~= nil and self.data.can_retake == true)
  end
  UIUtil.set_active(self._btn_save, self._preview_mode ~= PreviewMode.MainlineCameraPhoto and self._preview_mode ~= PreviewMode.SelectPhoto)
  UIUtil.set_active(self._toggle_like, self._preview_mode == PreviewMode.AlbumPhoto and not self._hide_favorite)
  UIUtil.set_active(self._btn_delete, (self._preview_mode == PreviewMode.AlbumPhoto or self._preview_mode == PreviewMode.CameraPhoto or self._preview_mode == PreviewMode.WorldEditorCameraPhoto) and not self._hide_delete)
  local runtime_platform = ApplicationUtil.GetTargetPlatform()
  UIUtil.set_active(self._btn_share, CsShareManagerUtil.GetShareIsBlock() ~= true and (runtime_platform == CS.Proto.PlatformType.Android or runtime_platform == CS.Proto.PlatformType.Ios) and self._preview_mode ~= PreviewMode.MainlineCameraPhoto)
  UIUtil.set_active(self._btn_transport, (self._preview_mode == PreviewMode.AlbumPhoto or self._preview_mode == PreviewMode.CameraPhoto) and photo_module:can_show_face_to_face_share_button())
  if self._btn_report then
    UIUtil.set_active(self._btn_report, false)
  end
  if not_null(self._trans_confirm) then
    UIUtil.set_active(self._trans_confirm, self._preview_mode == PreviewMode.SelectPhoto)
  end
end

function M:_refresh_arrow()
  UIUtil.set_active(self._btn_arrow_left, self._max_photo_count > 0 and self._cur_index > 1)
  UIUtil.set_active(self._btn_arrow_right, self._max_photo_count > 0 and self._cur_index < self._max_photo_count)
end

return M
