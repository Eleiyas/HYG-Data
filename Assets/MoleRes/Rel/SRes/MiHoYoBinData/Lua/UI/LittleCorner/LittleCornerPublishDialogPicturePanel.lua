local M = G.Class("LittleCornerPublishDialogPicturePanel", G.UIPanel)
local base = G.UIPanel

local function get_photo_identity(photo_info)
  if not photo_info then
    return nil
  end
  if photo_info.photo_id then
    return "id:" .. tostring(photo_info.photo_id)
  end
  return "fk:" .. tostring(photo_info.file_key)
end

function M:init()
  base.init(self)
  self._post_photos = {}
  self._post_title = ""
  self._post_content = ""
  self._post_activity_id = 0
  self._post_category = little_corner_module.little_corner_category.photo
  self._cur_show_photo_index = 1
  self._tag_items = {}
  self._locked_pictures = false
  self._origin_shown_file_key = nil
  self._button_add = nil
  self._img_photo = nil
  self._btn_arrow_left = nil
  self._btn_arrow_right = nil
  self._txt_player_name = nil
  self._img_head = nil
  self._txt_photo_num = nil
  self._page_group = nil
  self._img_photo_ratio = nil
  self._btn_change = nil
  self._btn_edit = nil
  self._txt_title = nil
  self._txt_tag = nil
  self._txt_title_tips = nil
  self._inputfield = nil
  self._loading = nil
  self._icon = nil
  self._txt_input_num = nil
  self._btn_ootd = nil
  self._ui_state_share = nil
  self._btn_ootd_open = nil
  self._share_group = nil
  self._list_item_binder = nil
  self._ui_state_group_categroy = nil
  self._ui_state_group_ootd = nil
  self._ui_state_group_blueprint = nil
  self._btn_blueprint_detail = nil
  self._btn_blueprint_open = nil
  self._blueprint_num_group = nil
  self._blueprint_share_group = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  UIUtil.set_active(self._loading, false)
  UIUtil.set_active(self._txt_input_num, false)
  self:_set_on_create()
end

function M:on_open()
  self._cur_show_photo_index = 1
  self:_refresh_data()
  base.on_open(self)
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_ui()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_little_corner_draft_changed, pack(self, self._on_on_little_corner_draft_changed))
end

function M:_on_on_little_corner_draft_changed()
  self:_refresh_tags()
end

function M:_add_ui_listener()
  self:bind_callback(self._button_add, pack(self, M._on_button_add_click))
  self:bind_callback(self._btn_arrow_left, pack(self, M._on_btn_arrow_left_click))
  self:bind_callback(self._btn_arrow_right, pack(self, M._on_btn_arrow_right_click))
  if self._btn_change then
    self:bind_callback(self._btn_change, pack(self, M._on_button_add_click))
  end
  if self._btn_edit then
    self:bind_callback(self._btn_edit, pack(self, M._on_btn_edit_click))
  end
  if self._inputfield then
    self._inputfield.onValueChanged:RemoveAllListeners()
    self._inputfield.onValueChanged:AddListener(pack(self, M._on_input_field_changed))
  end
  self:bind_callback(self._btn_ootd, pack(self, M._on_btn_ootd))
  self:bind_callback(self._btn_ootd_open, pack(self, M._on_btn_ootd))
  if not_null(self._btn_blueprint_open) then
    self:bind_callback(self._btn_blueprint_open, pack(self, M._on_btn_blueprint_open))
  end
end

function M:_on_button_add_click()
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchClosePhotoAlbum) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return false
  end
  local cur_post_contain_photos = {}
  for _, photo_info in ipairs(self._post_photos) do
    local photo_id = photo_info.photo_id
    cur_post_contain_photos[photo_id] = true
  end
  local extra_data = {
    is_multiple_select_mode = true,
    multiple_mode_select_callback = pack(self, M._on_confirm_selected_photos),
    multiple_mode_max_select_num = little_corner_module:get_max_photos_in_one_post(self._post_activity_id, self._post_category),
    multiple_mode_initial_selected_photos = cur_post_contain_photos,
    multiple_mode_disable_tabs = {
      [2] = false
    },
    multiple_mode_select_condition = function(ownerUid)
      return ownerUid == 0 or ownerUid == player_module:get_player_uid()
    end
  }
  if self._post_category == little_corner_module.little_corner_category.ootd then
    function extra_data.photo_list_filter(photo)
      if not photo or not photo.photoId then
        return false
      end
      local ootd = CsAlbumManagerUtil.GetPhotoOotdData(photo.photoId)
      return ootd ~= nil and ootd ~= ""
    end
    
    extra_data.multiselect_tip_text_id = "LittleCorner_UI_Tips3"
  end
  UIManagerInstance:open("UI/LittleCorner/LittleCornerSelectPhotoDialog", extra_data)
end

function M:_refresh_on_btn_arrow_click()
  self:_refresh_current_show_photo()
  self:_refresh_arrow_btn()
  self:_refresh_photo_index_txt()
end

function M:_on_btn_arrow_left_click()
  if self._cur_show_photo_index > 1 then
    self._cur_show_photo_index = self._cur_show_photo_index - 1
    self:_refresh_on_btn_arrow_click()
  end
end

function M:_on_btn_arrow_right_click()
  if self._cur_show_photo_index < #self._post_photos then
    self._cur_show_photo_index = self._cur_show_photo_index + 1
    self:_refresh_on_btn_arrow_click()
  end
end

function M:_on_btn_edit_click()
  local title_max_char = little_corner_module:get_max_character_count_cfg()
  local edit_data = {
    title = UIUtil.get_text_by_id("Xhs_UI_Text1"),
    place_holder = UIUtil.get_text_by_id("Xhs_UI_Text2", title_max_char),
    confirm_callback = pack(self, M._confirm_edit_title),
    confirm_btn_text = UIUtil.get_text_by_id("Xhs_UI_Text3"),
    max_char_limit = title_max_char,
    txt_character_limit = UIUtil.get_text_by_id("Xhs_UI_Tips1"),
    init_input_txt = self._post_title
  }
  UIManagerInstance:open("UI/CommonUI/CommonInfoEditDialog", edit_data)
end

function M:_refresh_data()
  local extra_data = self:get_extra_data()
  self._post_activity_id = extra_data.activity_id or 0
  self._locked_pictures = extra_data.locked_pictures or false
  local draft = little_corner_module:get_post_draft() or {}
  self._post_photos = draft.photos or {}
  self._post_title = draft.title or ""
  self._post_content = draft.content or ""
  self._post_activity_id = draft.activity_id or 0
  self._post_category = draft.category or little_corner_module.little_corner_category.photo
end

function M:_refresh_ui()
  self:_refresh_category_layout()
  self:_refresh_photo()
  self:_refresh_title()
  self:_refresh_activity_theme()
  self:_refresh_head()
  self:_refresh_content()
  self:_refresh_tags()
end

function M:_refresh_category_layout()
  UIUtil.set_active(self._share_group, little_corner_module:is_share_group_visible(self._post_category))
  if not_null(self._ui_state_group_categroy) then
    self._ui_state_group_categroy:SetState(little_corner_module:get_post_layout_state(self._post_category))
  end
  self:_refresh_ootd_share_state()
  self:_refresh_blueprint_share_state()
end

function M:_refresh_ootd_share_state()
  if not_null(self._ui_state_share) then
    self._ui_state_share:SetState(little_corner_module.share_btn_state.enabled)
  end
end

function M:_refresh_blueprint_share_state()
  local draft = little_corner_module:get_post_draft()
  local segments = draft and draft.extra_segments
  local share_code = segments and segments[little_corner_module.post_extra_segment_key.blueprint_code]
  local share_btn_state = little_corner_module.share_btn_state
  if not_null(self._ui_state_group_blueprint) then
    self._ui_state_group_blueprint:SetState(string.is_valid(share_code) and share_btn_state.enabled or share_btn_state.action)
  end
  UIUtil.set_active(self._blueprint_num_group, false)
end

function M:_refresh_photo()
  local show_photo = #self._post_photos > 0
  UIUtil.set_active(self._img_photo, show_photo)
  UIUtil.set_active(self._page_group, show_photo and not self._locked_pictures)
  UIUtil.set_active(self._btn_change, show_photo and not self._locked_pictures)
  UIUtil.set_active(self._button_add, not self._locked_pictures)
  if show_photo then
    self:_refresh_current_show_photo()
    self:_refresh_arrow_btn()
    self:_refresh_photo_index_txt()
  end
end

function M:_refresh_title()
  local is_title_empty = self._post_title == ""
  UIUtil.set_active(self._txt_title, not is_title_empty)
  UIUtil.set_active(self._txt_title_tips, is_title_empty)
  if not is_title_empty then
    UIUtil.set_text(self._txt_title, self._post_title)
  end
end

function M:_refresh_activity_theme()
  UIUtil.set_active(self._txt_tag, self._post_activity_id ~= 0)
  if self._post_activity_id ~= 0 then
    local activity_cfg = little_corner_module:get_activity_cfg(self._post_activity_id)
    if not_null(activity_cfg) then
      local activity_theme = string.format("#%s", activity_cfg.theme)
      UIUtil.set_text(self._txt_tag, activity_theme)
    end
  end
end

function M:_refresh_head()
  local player_data = player_module:get_player_data()
  local server_data = player_data.playerServerData
  local avatar_id = server_data.AvatarID
  local avatar_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if not_null(avatar_cfg) then
    UIUtil.set_image(self._img_head, avatar_cfg.respath, self:get_load_proxy())
  end
  local player_name = server_data.NameID
  UIUtil.set_text(self._txt_player_name, player_name)
end

function M:_on_confirm_selected_photos(selected_photos)
  self._post_photos = {}
  for photo_id, photo_data in pairs(selected_photos) do
    table.insert(self._post_photos, {photo_id = photo_id, photo_data = photo_data})
  end
  table.sort(self._post_photos, function(a, b)
    return a.photo_id < b.photo_id
  end)
  little_corner_module:set_post_draft_photos(self._post_photos)
  self:_refresh_photo()
end

function M:_refresh_current_show_photo()
  if #self._post_photos == 0 then
    return
  end
  local cur_photo_info = self._post_photos[self._cur_show_photo_index]
  if not cur_photo_info then
    self._cur_show_photo_index = 1
    cur_photo_info = self._post_photos[1]
  end
  if cur_photo_info.photo_id then
    self:_get_and_set_photo_image(cur_photo_info)
  else
    self:_set_photo_image_by_file_key(cur_photo_info)
  end
end

function M:_set_photo_image_by_file_key(photo_info)
  local file_key = photo_info.file_key
  if not string.is_valid(file_key) then
    Logger.LogWarning("[LittleCorner] photo has neither photo_id nor file_key")
    return
  end
  local photo = CsLittleCornerModuleUtil.GetPhotoByFileKey(file_key)
  if is_null(photo) then
    return
  end
  local identity = get_photo_identity(photo_info)
  photo:LoadPhotoThumbnailTextureAsync(function(success)
    if self._origin_shown_file_key == file_key then
      return
    end
    if not success then
      return
    end
    self:_apply_photo_sprite(identity, photo.photoThumbnailSprite)
  end)
  photo:LoadPhotoTextureAsync(function(success)
    if not success or is_null(photo.photoSprite) then
      Logger.LogWarning("[LittleCorner] Load post picture failed with file key: " .. tostring(file_key))
      return
    end
    self._origin_shown_file_key = file_key
    self:_apply_photo_sprite(identity, photo.photoSprite)
  end)
end

function M:_apply_photo_sprite(identity, sprite)
  if is_null(self.game_obj) or is_null(sprite) then
    return
  end
  if get_photo_identity(self._post_photos[self._cur_show_photo_index]) ~= identity then
    return
  end
  UIUtil.set_image(self._img_photo, sprite, self:get_load_proxy())
  self._img_photo_ratio.aspectRatio = sprite.rect.width / sprite.rect.height
end

function M:_get_and_set_photo_image(photo_info)
  local photo_id = photo_info.photo_id
  local photo_data = CsAlbumManagerUtil.GetPhoto(photo_id)
  if not_null(photo_data) then
    local identity = get_photo_identity(photo_info)
    photo_data:LoadPhotoTextureAsync(function(has_tex)
      if not has_tex then
        Logger.LogWarning("[LittleCorner] Load photo failed with photo id: " .. photo_id)
        return
      end
      self:_apply_photo_sprite(identity, photo_data.photoSprite)
    end)
  else
    Logger.LogWarning("[LittleCorner] Failed to get photo data with photo id: " .. photo_id)
  end
end

function M:_confirm_edit_title(final_str)
  self._post_title = final_str
  self:_refresh_title()
  little_corner_module:set_post_draft_title(final_str)
end

function M:_refresh_photo_index_txt()
  UIUtil.set_text(self._txt_photo_num, string.format("%d/%d", self._cur_show_photo_index, #self._post_photos))
end

function M:_refresh_arrow_btn()
  local can_switch = not self._locked_pictures
  UIUtil.set_active(self._btn_arrow_left, can_switch and self._cur_show_photo_index > 1)
  UIUtil.set_active(self._btn_arrow_right, can_switch and self._cur_show_photo_index < #self._post_photos)
end

function M:_on_input_field_changed(str)
  self._post_content = str
  self:_refresh_content_indicators(str)
  little_corner_module:set_post_draft_content(str)
end

function M:_refresh_content_indicators(content)
  UIUtil.set_active(self._icon, content == "")
end

function M:_on_btn_ootd()
  local cur_photo = self._post_photos[self._cur_show_photo_index]
  local cur_photo_id = cur_photo and cur_photo.photo_id
  if not cur_photo_id then
    UIUtil.show_tips_by_text_id("Xhs_UI_Tips3")
    return
  end
  local extra_data = {
    dialog_mode = little_corner_module.share_clothing_dialog_mode.edit,
    photo_id = cur_photo_id,
    photo_sprite = self._img_photo.sprite,
    photo_index = self._cur_show_photo_index
  }
  UIManagerInstance:open("UI/LittleCorner/LittleCornerClothingShareDialog", extra_data)
end

function M:_on_btn_blueprint_open()
  local bp_guid = self:_get_draft_blueprint_guid()
  if bp_guid == nil then
    Logger.LogWarning("[LittleCorner] blueprint detail: draft has no local blueprint")
    return
  end
  new_blueprint_module:open_custom_info_page_from_post(bp_guid)
end

function M:_get_draft_blueprint_guid()
  local draft = little_corner_module:get_post_draft()
  local bp_guid = draft and draft.blueprint_guid
  if bp_guid ~= nil and bp_guid ~= 0 and new_blueprint_module:get_custom_data(bp_guid) ~= nil then
    return bp_guid
  end
  local segments = draft and draft.extra_segments
  local share_code = segments and segments[little_corner_module.post_extra_segment_key.blueprint_code]
  local blueprint_data = new_blueprint_module:find_custom_data_by_share_code(share_code)
  bp_guid = blueprint_data and blueprint_data.BpGuid
  if bp_guid ~= nil and bp_guid ~= 0 then
    return bp_guid
  end
  return nil
end

function M:_refresh_content()
  local draft = little_corner_module:get_post_draft()
  local content = draft and draft.content or ""
  if self._inputfield.ApplyTextWithoutNotify ~= nil then
    content = self._inputfield:ApplyTextWithoutNotify(content) or content
  else
    self._inputfield.text = content
  end
  self._post_content = content
  self:_refresh_content_indicators(content)
end

function M:_set_on_create()
  self._inputfield.maxCharacters = little_corner_module:get_content_chars_limit()
end

function M:_refresh_tags()
  local draft = little_corner_module:get_post_draft()
  local draft_tag_list = draft and draft.tag_list or {}
  local tag_item_cls = "UI/LittleCorner/LittleCornerTagItem"
  local tag_count = 0
  local tag_list
  if #draft_tag_list == 0 then
    tag_count = 1
    tag_list = {0}
  else
    tag_count = #draft_tag_list
    tag_list = draft_tag_list
  end
  for i = 1, tag_count do
    local item = self._tag_items[i]
    if not item then
      local obj = self._list_item_binder:AddItem(0)
      if not_null(obj) then
        item = self:add_panel(tag_item_cls, obj, tag_list[i])
        item:set_interactable(true)
        obj:SetSiblingIndex(obj.parent.childCount - 2)
        self._tag_items[i] = item
        UIUtil.set_active(obj, true)
      end
    else
      item:force_refresh(tag_list[i])
      item:set_active(true)
    end
  end
  for i = tag_count + 1, #self._tag_items do
    if self._tag_items[i] then
      self._tag_items[i]:set_active(false)
    end
  end
end

return M
