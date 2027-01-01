local M = G.Class("PhotoShareDialog", G.UIWindow)
local base = G.UIWindow
local translate_util = require("Common/TranslateUtil")
local start_vector = Vector2.left
local max_length = 300
local rotation_angle_x = 1
local rotation_angle_y = 1
local rotation_speed = 60
local rotation_angle_x_addition = 0

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Photography/PhotoShareDialog"
  self.config.type = EUIType.Dialog
  self._is_close = false
  self.config.input_penetrate = false
  self._cur_angle = 0
  self._start_ratio = 0.7
  self._cur_index = 1
  self._max_photo_count = 1
  self._cur_photo_data = nil
  self._displayed_photo_data = nil
  self._photo_list = nil
  self._need_refresh_sprite = false
  self._extra_data_consumed = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:set_extra_data(extra_data)
  self:_release_rabbit_take_photo()
  self._extra_data_consumed = false
  base.set_extra_data(self, extra_data)
  if self.is_active then
    self:_apply_extra_data()
  end
end

function M:on_enable()
  base.on_enable(self)
  self:_apply_extra_data()
end

function M:_apply_extra_data()
  self._is_close = false
  self._extra_data_consumed = true
  self:_release_rabbit_take_photo()
  self._cur_photo_data = nil
  self:_clear_previous_displayed_photo()
  local data = self:get_extra_data()
  self._photo_list = list_to_table(data.photos)
  self._preview_mode = data.preview_mode or photo_module.PreviewMode.SharePhoto
  self._cur_index = 1
  self._cur_angle = 0
  self._max_photo_count = #self._photo_list
  self._cur_photo_data = self._photo_list[self._cur_index]
  self:_refresh_arrow()
  self:_refresh_cur_photo()
  self:_refresh_btn()
  self._reported = false
end

function M:on_destroy()
  self:_release_rabbit_take_photo()
  base.on_destroy(self)
end

function M:on_disable()
  self:_clear_previous_displayed_photo()
  self:_release_rabbit_take_photo()
  base.on_disable(self)
end

function M:_clear_previous_displayed_photo()
  local displayed_photo = self._displayed_photo_data
  if not is_null(self._img_photo) then
    self._img_photo.sprite = nil
  end
  self._displayed_photo_data = nil
  if not_null(displayed_photo) and displayed_photo ~= self._cur_photo_data then
    displayed_photo:ClearPhoto()
  end
end

function M:_release_rabbit_take_photo()
  if self._preview_mode == photo_module.PreviewMode.RabbitTakePhoto and not_null(self._cur_photo_data) then
    if self._displayed_photo_data == self._cur_photo_data then
      self._displayed_photo_data = nil
    end
    CsAlbumManagerUtil.ReleasePhoto(self._cur_photo_data)
    self._cur_photo_data = nil
  end
  if not self._extra_data_consumed and self._extra_data and self._extra_data.preview_mode == photo_module.PreviewMode.RabbitTakePhoto then
    local pending_photos = list_to_table(self._extra_data.photos)
    if pending_photos then
      for _, photo in ipairs(pending_photos) do
        if not_null(photo) then
          CsAlbumManagerUtil.ReleasePhoto(photo)
        end
      end
    end
    self._extra_data_consumed = true
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnLlmaiBazzarPhotoCommentRefreshed, function()
    self:_on_bazzar_photo_refreshed()
  end)
end

function M:_on_bazzar_photo_refreshed()
  if self._preview_mode ~= photo_module.PreviewMode.RabbitPhotoExhibition then
    return
  end
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
  UIUtil.show_tips_by_text_id("Bazzar_change_photo_tip")
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:update(deltaTime)
  if self._photo_view == nil or self.is_active == false or self._is_close then
    return
  end
  if self._preview_mode and self._preview_mode == photo_module.PreviewMode.AlbumPhoto then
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

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._btn_report, function()
    self:_on_btn_report_click()
  end)
  self:bind_callback(self._btn_share, function()
    self:_on_btn_share_click()
  end)
  self:bind_callback(self._btn_delete, function()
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
  self:bind_callback(self._btn_save, function()
    self:_save_photo_to_album()
  end)
end

function M:_on_btn_close_click()
  if self._preview_mode == photo_module.PreviewMode.SharePhoto then
    if not self._reported then
      self:_save_pending_received_photos()
    else
      self:_cancel_received_photos()
    end
  else
    self:close_self()
  end
end

function M:_cancel_received_photos()
  self._displayed_photo_data = nil
  self._cur_photo_data = nil
  CsAlbumManagerUtil.CancelReceivedPhotos()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
end

function M:_save_pending_received_photos()
  CsAlbumManagerUtil.ConfirmReceivedPhotos(function(success_count, fail_count)
    if 0 < success_count then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Photo_Share_Tips1"))
    end
    if self._is_close then
      return
    end
    self._is_close = true
    self:close_self()
  end)
end

function M:_is_current_photo_displayed()
  return not_null(self._cur_photo_data) and self._displayed_photo_data == self._cur_photo_data and not is_null(self._img_photo) and not_null(self._img_photo.sprite)
end

function M:_on_btn_share_click()
  if not self:_is_current_photo_displayed() then
    return
  end
  UIManagerInstance:open("UI/Share/SharePhotoDialog", self._cur_photo_data)
end

function M:_on_btn_del_click()
  if not self:_is_current_photo_displayed() then
    return
  end
  local deleting_photo = self._cur_photo_data
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Photo_Delete_Check2"), UIUtil.get_text_by_id("Photo_Delete_Check4"), UIUtil.get_text_by_id("Photo_Delete_Check3"), UIUtil.get_text_by_id("Photo_Delete_Check1"))
  popup:set_callbacks(function()
    if not self:_is_current_photo_displayed() or self._cur_photo_data ~= deleting_photo then
      return
    end
    if not_null(deleting_photo) then
      if self._preview_mode == photo_module.PreviewMode.RabbitTakePhoto then
        CsAlbumManagerUtil.DeletePhoto(deleting_photo, function(success)
          if success and self._displayed_photo_data == deleting_photo then
            self._displayed_photo_data = nil
          end
          if success and self._cur_photo_data == deleting_photo then
            self._cur_photo_data = nil
          end
          self:_on_remove_photo(success)
        end)
      else
        local success = CsAlbumManagerUtil.RemovePendingReceivedPhoto(deleting_photo)
        if success and self._displayed_photo_data == deleting_photo then
          self._displayed_photo_data = nil
        end
        self:_on_remove_photo(success)
      end
    end
  end)
  popup:show()
end

function M:_on_btn_report_click()
  if not self:_is_current_photo_displayed() then
    return
  end
  local uid = self._cur_photo_data.ownerUid
  local nick_name = uid
  if social_module:is_friend(uid) then
    local friend_info = social_module:get_friend_info_by_uid(uid)
    nick_name = friend_info:get_nick_name_with_remark_name()
  end
  local target = report_module.report_target.share_photo
  if self._preview_mode == photo_module.PreviewMode.RabbitPhotoExhibition or self._preview_mode == photo_module.PreviewMode.RabbitTakePhoto then
    target = report_module.report_target.rabbit_photo_exhibition
  end
  local is_rabbit = self._preview_mode == photo_module.PreviewMode.RabbitTakePhoto or self._preview_mode == photo_module.PreviewMode.RabbitPhotoExhibition
  if is_rabbit and uid <= 0 then
    uid = 80003
  end
  report_module:open_report_page({
    target = target,
    target_uid = uid,
    player_name = nick_name,
    photo_data = self._cur_photo_data,
    over_callback = function()
      if is_rabbit then
        EventCenter.Broadcast(EventID.OnLlmaiBazzarPhotoReported, nil)
        self:close_self()
      end
      self._reported = true
    end
  })
end

function M:_refresh_arrow()
  UIUtil.set_active(self._btn_arrow_left, self._max_photo_count > 0 and self._cur_index > 1)
  UIUtil.set_active(self._btn_arrow_right, self._max_photo_count > 0 and self._cur_index < self._max_photo_count)
end

function M:_refresh_btn()
  UIUtil.set_active(self._btn_save, self._preview_mode == photo_module.PreviewMode.RabbitTakePhoto or self._preview_mode == photo_module.PreviewMode.RabbitPhotoExhibition)
  UIUtil.set_active(self._toggle_like, false)
  UIUtil.set_active(self._btn_delete, self._preview_mode ~= photo_module.PreviewMode.RabbitPhotoExhibition)
  local runtime_platform = ApplicationUtil.GetTargetPlatform()
  UIUtil.set_active(self._btn_share, CsShareManagerUtil.GetShareIsBlock() ~= true and self._preview_mode ~= photo_module.PreviewMode.RabbitPhotoExhibition and (runtime_platform == CS.Proto.PlatformType.Android or runtime_platform == CS.Proto.PlatformType.Ios))
  UIUtil.set_active(self._btn_report, self._preview_mode == photo_module.PreviewMode.SharePhoto or self._preview_mode == photo_module.PreviewMode.RabbitTakePhoto or self._preview_mode == photo_module.PreviewMode.RabbitPhotoExhibition)
  UIUtil.set_active(self._btn_transport, false)
end

function M:_refresh_cur_photo()
  self._cur_photo_data = self._photo_list[self._cur_index]
  self._need_refresh_sprite = false
  self:_refresh_sprite()
  self:_refresh_date()
  if self._cur_photo_data.photoCommentNpcId ~= 0 then
    self:_refresh_photographer_npc(self._cur_photo_data.photoCommentNpcId, self._cur_photo_data.photoComment)
  else
    self:_refresh_photographer(self._cur_photo_data.ownerUid or 0)
  end
  self:_refresh_index()
end

function M:_refresh_sprite()
  local photo_data = self._cur_photo_data
  if not_null(photo_data) then
    self._need_refresh_sprite = false
    photo_data:LoadPhotoTextureAsync(function(has_tex)
      if not (not self._is_close and self.is_active) or self._cur_photo_data ~= photo_data then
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

function M:_refresh_date()
  local timestamp = math.floor(self._cur_photo_data.photoId / 1000)
  local date = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime())
  UIUtil.set_text(self._txt_share_time, date)
end

function M:_refresh_image_sprite()
  UIUtil.set_image(self._img_photo, self._cur_photo_data.sprite, self:get_load_proxy())
end

function M:_refresh_photographer(uid)
  UIUtil.set_active(self._trans_sharer_content, true)
  UIUtil.set_active(self._trans_down_content, false)
  UIUtil.set_active(self._trans_take_head, false)
  UIUtil.set_active(self._txt_comment, false)
  UIUtil.set_text(self._txt_uid, "uid " .. uid)
  local is_friend = social_module:is_friend(uid)
  local is_self = uid == 0 or uid == player_module:get_player_uid()
  if is_friend then
    local friend_info = social_module:get_friend_info_by_uid(uid)
    UIUtil.set_text_by_id(self._txt_tips, "PhotoShareDialog_txt_tips_2", friend_info:get_nick_name_with_remark_name())
  elseif is_self then
    UIUtil.set_text_by_id(self._txt_tips, "PhotoShareDialog_txt_tips_2", player_module:get_player_name())
  else
    local unknown_name = UIUtil.get_text_by_id("PhotoShareDialog_txt_player_name_3")
    UIUtil.set_text_by_id(self._txt_tips_unknown, "PhotoShareDialog_txt_tips_2", unknown_name)
  end
  self._state_group_friend:SetState((is_friend or is_self) and 0 or 1)
end

function M:_refresh_photographer_npc(npc_id, comment)
  UIUtil.set_active(self._trans_sharer_content, true)
  UIUtil.set_active(self._trans_down_content, false)
  UIUtil.set_active(self._trans_take_head, true)
  UIUtil.set_active(self._txt_comment, true)
  self._state_group_friend:SetState(0)
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_id)
  if npc_cfg then
    UIUtil.set_image(self._img_take_head, npc_cfg.iconnamesmall, self:get_load_proxy())
    UIUtil.set_text_by_id(self._txt_tips, "PhotoShareDialog_txt_tips_2", npc_cfg.name)
  end
  translate_util.apply_with_translation(comment, translate_util.SCENE_LLM_TEXT, function(display_text)
    UIUtil.set_text(self._txt_comment, display_text)
    if not is_null(self._txt_comment) and self._txt_comment.gameObject.activeInHierarchy then
      self._txt_comment:ForceMeshUpdate()
    end
  end, function()
    return not is_null(self._txt_comment) and not_null(self._cur_photo_data) and self._cur_photo_data.photoComment == comment
  end)
end

function M:_refresh_index()
  UIUtil.set_active(self._txt_num_title, self._preview_mode == photo_module.PreviewMode.SharePhoto)
  UIUtil.set_text(self._txt_num, string.format("%d/%d", self._cur_index, self._max_photo_count))
end

function M:_save_photo_to_album()
  if not self:_is_current_photo_displayed() then
    return
  end
  local photo_data = self._cur_photo_data
  if not_null(photo_data) then
    if CsAlbumManagerUtil.CheckAlbumPermission() then
      self:_save_to_album(photo_data)
    else
      CsAlbumManagerUtil.RequestAlbumPermission(function(state)
        if not self.is_active or self._is_close then
          return
        end
        if state then
          self:_save_to_album(photo_data)
        else
          UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Save_Error_Tip")
        end
      end)
    end
  end
end

function M:_save_to_album(photo_data)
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

function M:_on_remove_photo(success)
  if success then
    table.remove(self._photo_list, self._cur_index)
    self._max_photo_count = #self._photo_list
    if self._max_photo_count == 0 then
      self:close_self()
    else
      if self._cur_index > self._max_photo_count then
        self._cur_index = self._max_photo_count
      end
      self:_refresh_cur_photo()
      self:_refresh_arrow()
    end
  end
end

return M
