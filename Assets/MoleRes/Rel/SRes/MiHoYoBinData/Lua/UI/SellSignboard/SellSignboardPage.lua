local M = G.Class("SellSignboardPage", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/SellSignboard/SellSignboardPage"
  self.config.type = EUIType.Page
  self._cur_selected_idx = 1
  self._need_refresh_sprite = true
  self._is_close = true
  self._photo_request_version = 0
  self._translation_enabled = false
  self._translation_generation = 0
  self._translation_source = nil
  self._translated_content = nil
  self._scene_id_list = {
    GameSceneCfg.MainLevelId,
    GameSceneCfg.PlayerHomeId
  }
  self._scene_id_value_map = {
    [GameSceneCfg.MainLevelId] = 0,
    [GameSceneCfg.PlayerHomeId] = 1
  }
end

function M:on_create()
  base.on_create(self)
  self._toggle_list = {
    self._toggle_sell,
    self._toggle_visit,
    self._toggle_help
  }
  self:_add_ui_listener()
  self:_refresh_dropdown_list({
    UIUtil.get_text_by_id("Signboard_Destination1"),
    UIUtil.get_text_by_id("Signboard_Destination2")
  })
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  local extra_data = self:get_extra_data()
  if is_null(extra_data) then
    self:_refresh_sprite()
    self:_refresh_btn_state()
    if not_null(self._sign_data) then
      CsHoldingSignModuleUtil.EnterEditMode()
      local guid = player_module:get_player_guid()
      CsToolUtil.EquipToolByMakeGuid(guid, self._sign_data.ConfigGuid)
    end
    return
  end
  self._is_uploading = false
  self._is_edit = extra_data and extra_data.is_edit or false
  self._sign_data = extra_data and extra_data.sign_data or nil
  self._uid = extra_data and extra_data.uid or 0
  self:set_extra_data(nil)
  if is_null(self._sign_data) then
    return
  end
  self:_refresh_ui()
  if self._is_edit then
    CsHoldingSignModuleUtil.EnterEditMode()
    local guid = player_module:get_player_guid()
    CsToolUtil.EquipToolByMakeGuid(guid, self._sign_data.ConfigGuid)
  end
end

function M:on_disable()
  base.on_disable(self)
  self._photo_request_version = self._photo_request_version + 1
  self._translation_generation = self._translation_generation + 1
  self:clear_photo_data()
  if self._is_edit then
    CsHoldingSignModuleUtil.ExitEditMode()
    if not CsHoldingSignModuleUtil.IsPublishing() then
      local guid = player_module:get_player_guid()
      CsToolUtil.UnequipToolSpecificByMakeGuid(guid, self._sign_data.ConfigGuid)
    end
  end
end

function M:on_close()
  self._translation_source = nil
  self._translated_content = nil
  base.on_close(self)
end

function M:on_destroy()
  self._input_text.onValueChanged:RemoveAllListeners()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnUpdateSellSignBoard, pack(self, M._on_update_sell_signboard))
  self:add_evt_listener(EventID.OnRemoveSellSignBoard, pack(self, M._on_remove_sell_signboard))
end

function M:_on_update_sell_signboard(guid)
  if self._is_edit or not self:_is_current_signboard_player(guid) then
    return
  end
  local sign_data = CsHoldingSignModuleUtil.GetHoldingSignData(self._uid)
  if not_null(sign_data) then
    local reuse_photo = not_null(self._cur_photo_data) and self._cur_photo_data.HasCloudFileKey and self._cur_photo_data.cloudFileKey == sign_data.PhotoUrl
    self._sign_data = sign_data
    self:_refresh_ui(reuse_photo)
  end
end

function M:_on_remove_sell_signboard(guid)
  if not self._is_edit and self:_is_current_signboard_player(guid) then
    self:close_self()
  end
end

function M:_is_current_signboard_player(guid)
  return not is_null(self._sign_data) and EntityUtil.get_player_entity_guid_by_uid(self._uid) == guid
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_save, pack(self, M._on_btn_save_click))
  self:bind_callback(self._btn_request, pack(self, M._on_btn_request_click))
  self:bind_callback(self._btn_delete, pack(self, M._on_btn_delete_click))
  self:bind_callback(self._btn_switch, pack(self, M._on_btn_switch_click))
  self:bind_callback(self._btn_report, pack(self, M._on_btn_report_click))
  self:bind_callback(self._btn_upload, pack(self, M._on_btn_upload_click))
  self:bind_callback(self._toggle_translate, pack(self, M._on_toggle_translate_changed))
  for i, toggle in ipairs(self._toggle_list) do
    self:bind_callback(toggle, function(is_on)
      if is_on then
        self:_refresh_toggle_list(i)
        self:_refresh_bubble()
      end
    end)
  end
  self._input_text.onValueChanged:RemoveAllListeners()
  self._input_text.onValueChanged:AddListener(function(text)
    UIUtil.set_active(self._trans_edit_hint, not string.is_valid(text))
    self:_refresh_bubble()
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
end

function M:_on_btn_save_click()
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseHoldingSign) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  if not string.is_valid(self._input_text.text) then
    UIUtil.show_tips_by_text_id("Signboard_Tips_1")
    return
  end
  if CsUIUtil.IsTextValid(self._input_text.text) ~= 0 then
    UIUtil.show_tips_by_text_id("Name_Illegal_Character")
    return
  end
  if is_null(self._cur_photo_data) then
    UIUtil.show_tips_by_text_id("Signboard_Tips_1")
    return
  end
  if self._is_uploading then
    return
  end
  self._is_uploading = true
  local sign_data = CsHoldingSignModuleUtil.GetEditSignData()
  sign_data.ResId = self._cur_selected_idx
  sign_data.Desc = self._input_text.text
  sign_data.TargetSceneId = self._scene_id_list[self._dropdown.value + 1]
  if not self._cur_photo_data.HasCloudFileKey or self._cur_photo_data.cloudFileKey ~= self._sign_data.PhotoUrl then
    CsAlbumManagerUtil.UploadSellSignboardPhoto(self._cur_photo_data, function(success, albumPhoto)
      if self._is_close then
        if success and not_null(albumPhoto) then
          CsAlbumManagerUtil.ReleasePhoto(albumPhoto)
        end
        return
      end
      if success then
        sign_data.PhotoUrl = albumPhoto.cloudFileKey
        CsAlbumManagerUtil.ReleasePhoto(albumPhoto)
        self:_publish_sign_data(sign_data)
      else
        UIUtil.show_tips_by_text_id("Signboard_Photo_Failed")
        self._is_uploading = false
      end
    end)
    return
  end
  sign_data.PhotoUrl = self._cur_photo_data and self._cur_photo_data.cloudFileKey or ""
  self:_publish_sign_data(sign_data)
end

function M:_publish_sign_data(sign_data)
  CsHoldingSignModuleUtil.PublishHoldingSignData(sign_data, function(success)
    if success then
      CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.publish_sell_signboard, "Signboard_Edit", {
        brand_type = sign_data.ResId,
        text = sign_data.Desc,
        location = self._dropdown.value + 1
      })
      self._is_close = true
      self:close_self()
    end
    self._is_uploading = false
  end)
end

function M:_on_btn_request_click()
  local player_guid = EntityUtil.get_player_entity_guid_by_uid(self._uid)
  if player_guid == 0 or not CsHoldingSignModuleUtil.IsHolding(player_guid) then
    UIUtil.show_tips_by_text_id("Signboard_Tips_3")
    return
  end
  social_module:request_visit_signboard_scene(social_module.social_transport_entry_source.sell_signboard, self._uid, self._sign_data.ConfigGuid)
end

function M:_on_btn_delete_click()
  if is_null(self._cur_photo_data) then
    return
  end
  self:clear_photo_data()
  self:_refresh_normal_sprite()
  self:_refresh_btn_state()
end

function M:_on_btn_switch_click()
  self:_on_btn_upload_click()
end

function M:_on_btn_report_click()
  if is_null(self._cur_photo_data) or not self._cur_photo_data.HasCloudFileKey then
    return
  end
  local menus = {
    {
      desc = UIUtil.get_text_by_id("Menu_Tip_Off"),
      valid = true,
      close = true,
      call_back_action = pack(self, M._on_menu_report)
    }
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", {
    show_position = CsUIUtil.CalculateCanvasLocalPosition(self._btn_report.transform, UIManagerInstance.canvas_rect, 0.5, 1),
    state = 1,
    menus = menus
  })
end

function M:_on_menu_report()
  if is_null(self._cur_photo_data) then
    return
  end
  if not self._cur_photo_data.HasCloudFileKey then
    return
  end
  report_module:open_report_page({
    target = report_module.report_target.sell_signboard,
    target_uid = self._uid,
    target_message = self._sign_data.Desc,
    file_key = self._cur_photo_data.cloudFileKey,
    content_version = self._sign_data.ContentVersion
  })
end

function M:_on_toggle_translate_changed(is_on)
  self._translation_enabled = is_on
  self._translation_generation = self._translation_generation + 1
  local content = self._sign_data and self._sign_data.Desc or ""
  self._input_text.text = content
  if not is_on or not string.is_valid(content) then
    return
  end
  if self._translation_source == content and string.is_valid(self._translated_content) then
    self._input_text.text = self._translated_content
    return
  end
  local generation = self._translation_generation
  CsChatModuleUtil.TranslateOnce(content, function(success, result, _)
    if not (success and string.is_valid(result) and not is_null(self.trans) and not self._is_close and not self._is_edit and self._translation_enabled) or generation ~= self._translation_generation or is_null(self._sign_data) or self._sign_data.Desc ~= content then
      return
    end
    self._translation_source = content
    self._translated_content = result
    self._input_text.text = result
  end)
end

function M:_on_btn_upload_click()
  local extra_data = {
    is_single_select_mode = true,
    single_select_callback = function(photo_data)
      if self._cur_photo_data == photo_data then
        return
      end
      self._photo_request_version = self._photo_request_version + 1
      self:clear_photo_data()
      self._cur_photo_data = photo_data
    end
  }
  photo_module:open_album_page(extra_data)
end

function M:_refresh_ui(reuse_photo)
  self._state_host:SetState(self._is_edit and 0 or 1)
  self._translation_enabled = false
  self._translation_generation = self._translation_generation + 1
  self._toggle_translate:SetIsOnWithoutNotify(false)
  UIUtil.set_active(self._toggle_translate, not self._is_edit and chat_module:is_translation_available())
  local res_id = self._toggle_list[self._sign_data.ResId] and self._sign_data.ResId or 1
  self:_refresh_toggle_list(res_id)
  self._input_text.text = self._sign_data.Desc
  self._dropdown.value = self._scene_id_value_map[self._sign_data.TargetSceneId] or 0
  self._input_text.interactable = self._is_edit
  self._dropdown.interactable = self._is_edit
  if not reuse_photo then
    self._photo_request_version = self._photo_request_version + 1
    self:clear_photo_data()
  end
  self:_refresh_sprite()
  self:_refresh_btn_state()
  if not reuse_photo and string.is_valid(self._sign_data.PhotoUrl) then
    local photo_url = self._sign_data.PhotoUrl
    local request_version = self._photo_request_version
    CsAlbumManagerUtil.PrepareSellSignboardPhotoForPreview(photo_url, function(success, albumPhoto)
      if success and not self._is_close and request_version == self._photo_request_version and self._sign_data.PhotoUrl == photo_url then
        self._cur_photo_data = albumPhoto
        self:_refresh_sprite()
        self:_refresh_btn_state()
      elseif success then
        self:_clear_photo_data(albumPhoto)
      end
    end)
  end
end

function M:_refresh_toggle_list(idx)
  self._cur_selected_idx = idx
  self._state_bg:SetState(idx - 1)
  for i, toggle in ipairs(self._toggle_list) do
    toggle:SetIsOnWithoutNotify(i == idx)
    toggle.interactable = i ~= idx
  end
  if is_null(self._cur_photo_data) then
    self:_refresh_normal_sprite()
  end
end

function M:_refresh_btn_state()
  self._is_upload = self._cur_photo_data ~= nil
  UIUtil.set_active(self._btn_report, not self._is_edit)
  UIUtil.set_active(self._btn_upload, self._is_edit and not self._is_upload)
  UIUtil.set_active(self._btn_delete, self._is_edit and self._is_upload)
  UIUtil.set_active(self._btn_switch, self._is_edit and self._is_upload)
end

function M:_refresh_sprite()
  if self._cur_photo_data then
    local photo_data = self._cur_photo_data
    photo_data:LoadPhotoTextureAsync(function(has_tex)
      if has_tex and not self._is_close and self._cur_photo_data == photo_data then
        if not_null(photo_data.photoSprite) then
          UIUtil.set_image(self._image, photo_data.photoSprite, self:get_load_proxy())
          self._aspect_ratio_fitter.aspectRatio = photo_data.photoSprite.rect.width / photo_data.photoSprite.rect.height
          self._need_refresh_sprite = false
        else
          self._need_refresh_sprite = true
        end
      end
    end)
  else
    self._need_refresh_sprite = false
    self:_refresh_normal_sprite()
  end
end

function M:_refresh_normal_sprite()
  local sign_data = ExcelDataUtil.get_value(typeof(BSellSignboardTypeCfg), self._cur_selected_idx)
  if not_null(sign_data) and string.is_valid(sign_data.viewiconpath) then
    UIUtil.set_image(self._image, sign_data.viewiconpath, self:get_load_proxy())
  end
end

function M:_refresh_dropdown_list(options)
  self._dropdown:ClearOptions()
  for _, option in ipairs(options) do
    local drop_item = Dropdown.OptionData()
    drop_item.text = option
    self._dropdown.options:Add(drop_item)
  end
  self._dropdown:RefreshShownValue()
end

function M:update(deltaTime)
  if self._cur_photo_data and is_null(self._cur_photo_data.photoSprite) then
    self._need_refresh_sprite = true
  end
  if self._need_refresh_sprite then
    self:_refresh_sprite()
  end
end

function M:_refresh_bubble()
  if self._is_edit then
    CsHoldingSignModuleUtil.UpdateEditSignData(self._cur_selected_idx, self._input_text.text)
  end
end

function M:clear_photo_data()
  if not_null(self._cur_photo_data) then
    self:_clear_photo_data(self._cur_photo_data)
    self._cur_photo_data = nil
  end
end

function M:_clear_photo_data(photo_data)
  photo_data:ClearPhoto()
  if not CsAlbumManagerUtil.photoDataDic:ContainsKey(photo_data.photoId) then
    CsAlbumManagerUtil.DeletePhoto(photo_data)
  end
end

return M
