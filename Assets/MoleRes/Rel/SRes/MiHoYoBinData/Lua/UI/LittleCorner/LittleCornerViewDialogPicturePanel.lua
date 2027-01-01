local M = G.Class("LittleCornerViewDialogPicturePanel", G.UIPanel)
local base = G.UIPanel
local translate_util = require("Common/TranslateUtil")

function M:init()
  base.init(self)
  self._post_photos = {}
  self._post_title = ""
  self._post_activity_id = 0
  self._post_content = ""
  self._post_uid = nil
  self._post_uname = ""
  self._post_avatar_id = 0
  self._is_followed = false
  self._is_author_following_me = false
  self._post_tag_list = {}
  self._tag_items = {}
  self._post_ootd_info = {}
  self._post_category = little_corner_module.little_corner_category.photo
  self._post_blueprint_share_code = nil
  self._blueprint_query_pending = false
  self._cur_show_photo_index = 1
  self._cur_show_photo_file_key = ""
  self._show_pin = false
  self._translated_source = nil
  self._translated_text = nil
  self._translated_lang = nil
  self._translate_version = 0
  self._button_add = nil
  self._img_photo = nil
  self._btn_arrow_left = nil
  self._btn_arrow_right = nil
  self._txt_player_name = nil
  self._img_head = nil
  self._txt_photo_num = nil
  self._page_group = nil
  self._img_photo_ratio = nil
  self._txt_num = nil
  self._txt_title = nil
  self._txt_tag = nil
  self._txt_content = nil
  self._loading = nil
  self._ui_state_group_btn = nil
  self._btn_not_follow = nil
  self._btn_follow = nil
  self._ui_state_share = nil
  self._btn_change = nil
  self._btn_talk = nil
  self._btn_head = nil
  self._ootd_share_group = nil
  self._list_item_binder = nil
  self._btn_follow_group = nil
  self._img_empty = nil
  self._toggle_pin = nil
  self._ui_state_group_categroy = nil
  self._ui_state_group_blueprint = nil
  self._btn_blueprint_detail = nil
  self._blueprint_num_group = nil
  self._tog_translate = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  UIUtil.set_active(self._button_add, false)
  self._ui_state_share:SetState(0)
end

function M:on_open()
  base.on_open(self)
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_data()
  self:_refresh_ui()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  base.on_close(self)
  self._cur_show_photo_index = 1
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnXhsFollowChanged, function(data)
    if data.value1 == self._post_uid then
      self._is_followed = data.value2
      self:_refresh_follow_state()
    end
  end)
  self:add_evt_listener(EventID.OnXhsPinPostFailed, function(post_id)
    local post_view = self:get_extra_data()
    if not_null(post_view) and post_view.PostId == post_id then
      self:_refresh_pin_state()
    end
  end)
  self:add_evt_listener(EventID.WorldEdit.LuaUI.SharedBlueprintImported, function(retcode)
    self:_on_blueprint_query_result(retcode)
  end)
  self:add_evt_listener(EventID.RemoteSaveDataAllUpdate, function()
    self:_refresh_translation_if_visible()
  end)
  self:add_evt_listener(EventID.onAfterLanguageChange, function()
    self:_refresh_translation_if_visible()
  end)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_arrow_left, pack(self, M._on_btn_arrow_left_click))
  self:bind_callback(self._btn_arrow_right, pack(self, M._on_btn_arrow_right_click))
  self:bind_callback(self._btn_not_follow, pack(self, M._on_btn_not_follow))
  self:bind_callback(self._btn_follow, pack(self, M._on_btn_follow))
  self:bind_callback(self._btn_change, pack(self, M._on_btn_change))
  self:bind_callback(self._btn_head, pack(self, M._on_btn_head))
  self:bind_callback(self._toggle_pin, pack(self, M._on_toggle_pin))
  if not_null(self._btn_blueprint_detail) then
    self:bind_callback(self._btn_blueprint_detail, pack(self, M._on_btn_blueprint_detail))
  end
  if not_null(self._tog_translate) then
    self:bind_callback(self._tog_translate, pack(self, M._on_toggle_translate))
  end
end

function M:_refresh_on_btn_arrow_click()
  self:_refresh_current_show_photo()
  self:_refresh_arrow_btn()
  self:_refresh_photo_index_txt()
  self:_refresh_ootd_state()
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

function M:_on_btn_not_follow()
  if little_corner_module:try_block_little_corner_with_tip() then
    return
  end
  CsLittleCornerModuleUtil.FollowXhsUser(self._post_uid, false)
  self._is_followed = false
  self:_refresh_follow_state()
end

function M:_on_btn_follow()
  if little_corner_module:try_block_little_corner_with_tip() then
    return
  end
  CsLittleCornerModuleUtil.FollowXhsUser(self._post_uid, true)
  self._is_followed = true
  self:_refresh_follow_state()
end

function M:_on_btn_change()
  local extra_data = {
    dialog_mode = little_corner_module.share_clothing_dialog_mode.view,
    ootd_data = self._post_ootd_info[self._cur_show_photo_index] or "",
    photo_sprite = self._img_photo.sprite
  }
  UIManagerInstance:open("UI/LittleCorner/LittleCornerClothingShareDialog", extra_data)
end

function M:_on_btn_head()
  little_corner_module:open_user_id_card(self._post_uid)
end

function M:_on_btn_blueprint_detail()
  if not new_blueprint_module:is_custom_blueprint_unlocked() then
    UIUtil.show_tips_by_text_id("Blueprint_UI_001", new_blueprint_module:get_custom_unlock_architect_level())
    return
  end
  if not string.is_valid(self._post_blueprint_share_code) then
    Logger.LogWarning("[LittleCorner] blueprint detail: empty share code")
    return
  end
  self._blueprint_query_pending = true
  if not new_blueprint_module:try_import_blueprint_by_code(self._post_blueprint_share_code) then
    self._blueprint_query_pending = false
    return
  end
end

function M:_on_blueprint_query_result(retcode)
  if not self._blueprint_query_pending then
    return
  end
  self._blueprint_query_pending = false
  if (tonumber(retcode) or 0) ~= 0 then
    return
  end
  UIManagerInstance:open("UI/BlueprintHabitat/BlueprintSharedInfoPage")
end

function M:_on_toggle_translate(is_on)
  RemoteSaveUtil.set_bool(RemoteSaveID.little_corner_post_translate, is_on)
  self:_refresh_content()
end

function M:_refresh_data()
  local post_view = self:get_extra_data()
  if is_null(post_view) then
    return
  end
  self._post_photos = list_to_table(CsLittleCornerModuleUtil.GetOrCreatePostPhotos(post_view))
  self._post_title = post_view.Title or ""
  self._post_avatar_id = post_view.AvatarId or 0
  self._post_activity_id = post_view.ActivityId or 0
  self._post_uname = post_view.Uname or ""
  self._post_content = post_view.Content or ""
  self._post_uid = post_view.Uid
  self._post_pic_key = post_view.PicKey or ""
  self._post_tag_list = list_to_table(post_view.TagIdList) or {}
  local pdata = little_corner_module:parse_post_pdata(post_view.ExtraData or "")
  self._post_ootd_info = {}
  for i, entry in ipairs(pdata) do
    local ootd_str = entry.props.ootd
    if ootd_str ~= nil then
      self._post_ootd_info[i] = ootd_str
    end
  end
  self._is_followed = post_view.IsFollowedAuthor
  self._is_author_following_me = post_view.IsAuthorFollowingMe
  self._post_category = post_view.Category or little_corner_module.little_corner_category.photo
  self._post_blueprint_share_code = little_corner_module:parse_post_extra_segment(post_view.ExtraData or "", little_corner_module.post_extra_segment_key.blueprint_code)
end

function M:_refresh_ui()
  self:_refresh_category_layout()
  self:_refresh_photo()
  self:_refresh_title()
  self:_refresh_translate_toggle()
  self:_refresh_content()
  self:_refresh_tag()
  self:_refresh_head()
  self:_refresh_follow_state()
  self:_refresh_tags()
  self:_refresh_ootd_state()
  self:_refresh_pin_state()
end

function M:_refresh_category_layout()
  if is_null(self._ui_state_group_categroy) then
    return
  end
  self._ui_state_group_categroy:SetState(little_corner_module:get_post_layout_state(self._post_category))
  self:_refresh_blueprint_share_state()
end

function M:_refresh_blueprint_share_state()
  local has_share_code = string.is_valid(self._post_blueprint_share_code)
  if not_null(self._ui_state_group_blueprint) then
    self._ui_state_group_blueprint:SetState(little_corner_module.share_btn_state.action)
  end
  if not_null(self._btn_blueprint_detail) then
    self._btn_blueprint_detail.interactable = has_share_code
  end
  UIUtil.set_active(self._blueprint_num_group, false)
end

function M:_refresh_photo()
  local show_photo = #self._post_photos > 0
  UIUtil.set_active(self._img_photo, show_photo)
  UIUtil.set_active(self._page_group, #self._post_photos > 1)
  if show_photo then
    self:_refresh_current_show_photo()
    self:_refresh_arrow_btn()
    self:_refresh_photo_index_txt()
  end
end

function M:_refresh_title()
  local is_title_empty = self._post_title == ""
  UIUtil.set_active(self._txt_title, not is_title_empty)
  if not_null(self._txt_title_tips) then
    UIUtil.set_active(self._txt_title_tips, is_title_empty)
  end
  if not is_title_empty then
    UIUtil.set_text(self._txt_title, self._post_title)
  end
end

function M:_refresh_content()
  if not_null(self._txt_content) then
    if little_corner_module.debug_mode then
      local post_view = self:get_extra_data()
      local tag_list_str = ""
      if not_null(post_view) and not_null(post_view.TagIdList) then
        local tags = list_to_table(post_view.TagIdList)
        tag_list_str = table.concat(tags, ",")
      end
      local debug_info = string.format("[DEBUG]\n" .. "PostId: %s\n" .. "Uid: %s\n" .. "Uname: %s\n" .. "AvatarId: %s\n" .. "PicKey: %s\n" .. "Title: %s\n" .. "Content: %s\n" .. "Time: %s\n" .. "Tag: %s\n" .. "Thumb: %s\n" .. "ActivityId: %s\n" .. "IsLiked: %s\n" .. "TagIdList: [%s]\n" .. "Category: %s\n" .. "ExtraData: %s\n" .. "FavoriteCount: %s\n" .. "IsFavorited: %s\n" .. "IsFollowedAuthor: %s\n" .. "IsAuthorFollowingMe: %s", tostring(post_view and post_view.PostId or ""), tostring(post_view and post_view.Uid or ""), tostring(post_view and post_view.Uname or ""), tostring(post_view and post_view.AvatarId or ""), tostring(post_view and post_view.PicKey or ""), tostring(post_view and post_view.Title or ""), tostring(post_view and post_view.Content or ""), tostring(post_view and post_view.Time or ""), tostring(post_view and post_view.Tag or ""), tostring(post_view and post_view.Thumb or ""), tostring(post_view and post_view.ActivityId or ""), tostring(post_view and post_view.IsLiked or ""), tag_list_str, tostring(post_view and post_view.Category or ""), tostring(post_view and post_view.ExtraData or ""), tostring(post_view and post_view.FavoriteCount or ""), tostring(post_view and post_view.IsFavorited or ""), tostring(post_view and post_view.IsFollowedAuthor or ""), tostring(post_view and post_view.IsAuthorFollowingMe or ""))
      UIUtil.set_text(self._txt_content, debug_info)
    else
      self:_apply_content_text()
    end
  end
  UIUtil.set_active(self._img_empty, self._post_content == "")
end

function M:_is_translate_toggle_visible()
  return not little_corner_module.debug_mode and self._post_content ~= "" and chat_module:is_translation_available()
end

function M:_refresh_translation_if_visible()
  if is_null(self.trans) or not self.trans.gameObject.activeInHierarchy then
    return
  end
  self:_refresh_translate_toggle()
  self:_refresh_content()
end

function M:_refresh_translate_toggle()
  if is_null(self._tog_translate) then
    return
  end
  local visible = self:_is_translate_toggle_visible()
  UIUtil.set_active(self._tog_translate, visible)
  if visible then
    self._tog_translate.isOnValue = RemoteSaveUtil.get_bool(RemoteSaveID.little_corner_post_translate)
  end
end

function M:_apply_content_text()
  self._translate_version = self._translate_version + 1
  local source = self._post_content
  local translate_on = self:_is_translate_toggle_visible() and RemoteSaveUtil.get_bool(RemoteSaveID.little_corner_post_translate)
  if not translate_on then
    UIUtil.set_text(self._txt_content, source)
    return
  end
  local lang = CsLocalizationManagerUtil.curLanguageStr or ""
  if self._translated_source == source and self._translated_lang == lang and self._translated_text ~= nil then
    UIUtil.set_text(self._txt_content, self._translated_text)
    return
  end
  UIUtil.set_text(self._txt_content, source)
  local version = self._translate_version
  local post_view = self:get_extra_data()
  local id = not_null(post_view) and tostring(post_view.PostId) or nil
  translate_util.lite_translate_once(source, function(success, display_text)
    if is_null(self.trans) or version ~= self._translate_version or not success then
      return
    end
    if (CsLocalizationManagerUtil.curLanguageStr or "") ~= lang then
      return
    end
    self._translated_source = source
    self._translated_text = display_text
    self._translated_lang = lang
    UIUtil.set_text(self._txt_content, display_text)
  end, id, true)
end

function M:_refresh_tag()
  if not_null(self._txt_tag) then
    local activity_theme = ""
    local activity_cfg = little_corner_module:get_activity_cfg(self._post_activity_id)
    if not_null(activity_cfg) then
      activity_theme = string.format("#%s", activity_cfg.theme)
    end
    UIUtil.set_text(self._txt_tag, activity_theme)
    UIUtil.set_active(self._txt_tag.rectTransform, activity_theme ~= "")
  end
end

function M:_refresh_head()
  local avatar_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self._post_avatar_id)
  if not_null(avatar_cfg) then
    UIUtil.set_image(self._img_head, avatar_cfg.respath, self:get_load_proxy())
  end
  UIUtil.set_text(self._txt_player_name, self._post_uname)
end

function M:_refresh_follow_state()
  UIUtil.set_active(self._btn_follow_group, player_module:get_player_uid() ~= self._post_uid)
  self._ui_state_group_btn:SetState(self._is_followed and 1 or 0)
  if self._is_followed then
    self:_refresh_not_follow_btn_text()
  end
end

function M:_refresh_not_follow_btn_text()
  local is_mutual = self._is_followed and self._is_author_following_me
  local text_ids = little_corner_module.follow_btn_text_id
  local text_id = is_mutual and text_ids.mutual_follow or text_ids.unfollow
  UIUtil.set_text_by_id(self._btn_not_follow, text_id)
end

function M:_refresh_current_show_photo()
  if #self._post_photos == 0 then
    return
  end
  local photo_data = self._post_photos[self._cur_show_photo_index]
  if not photo_data then
    self._cur_show_photo_index = 1
    photo_data = self._post_photos[1]
  end
  self._cur_show_photo_file_key = photo_data.cloudFileKey
  self:_get_and_set_photo_image(photo_data)
end

function M:_get_and_set_photo_image(photo_data)
  UIUtil.set_active(self._img_photo, false)
  UIUtil.set_active(self._loading, true)
  photo_data:LoadPhotoTextureAsync(function(success, file_key)
    if is_null(self.game_obj) then
      return
    end
    if success and self._cur_show_photo_file_key == file_key then
      if not_null(photo_data.photoSprite) then
        UIUtil.set_image(self._img_photo, photo_data.photoSprite, self:get_load_proxy())
        self._img_photo_ratio.aspectRatio = photo_data.photoSprite.rect.width / photo_data.photoSprite.rect.height
        UIUtil.set_active(self._img_photo, true)
      end
    else
      Logger.LogWarning("[LittleCorner] Load photo failed with photo file_key: " .. file_key)
    end
  end)
end

function M:_refresh_photo_index_txt()
  UIUtil.set_text(self._txt_photo_num, string.format("%d/%d", self._cur_show_photo_index, #self._post_photos))
end

function M:_refresh_arrow_btn()
  UIUtil.set_active(self._btn_arrow_left, self._cur_show_photo_index > 1)
  UIUtil.set_active(self._btn_arrow_right, self._cur_show_photo_index < #self._post_photos)
end

function M:_refresh_tags()
  local tag_item_cls = "UI/LittleCorner/LittleCornerTagItem"
  local tag_count = #self._post_tag_list
  local tag_list = self._post_tag_list
  for i = 1, tag_count do
    local item = self._tag_items[i]
    if not item then
      local obj = self._list_item_binder:AddItem(0)
      if not_null(obj) then
        item = self:add_panel(tag_item_cls, obj, tag_list[i])
        item:set_interactable(false)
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

function M:_refresh_ootd_state()
  local cur_photo_ootd_data = self._post_ootd_info[self._cur_show_photo_index]
  UIUtil.set_active(self._ootd_share_group, cur_photo_ootd_data and cur_photo_ootd_data ~= "")
  if cur_photo_ootd_data and not_null(self._ui_state_share) then
    self._ui_state_share:SetState(little_corner_module.share_btn_state.action)
  end
end

function M:force_refresh()
  self:_refresh_data()
  self:_refresh_ui()
end

function M:set_show_pin(flag)
  self._show_pin = flag or false
  self:_refresh_pin_state()
end

function M:get_current_photo()
  if #self._post_photos == 0 then
    return nil
  end
  return self._post_photos[self._cur_show_photo_index]
end

function M:_refresh_pin_state()
  local post_view = self:get_extra_data()
  local visible = self._show_pin and not_null(post_view) and self._post_uid == player_module:get_player_uid()
  UIUtil.set_active(self._toggle_pin, visible)
  if visible then
    self._toggle_pin.isOnValue = CsLittleCornerModuleUtil.IsPinnedPost(post_view.PostId)
  end
end

function M:_on_toggle_pin(is_on)
  if self._is_pin_pending then
    return
  end
  if little_corner_module:try_block_little_corner_with_tip() then
    self._toggle_pin.isOnValue = not is_on
    return
  end
  local post_view = self:get_extra_data()
  if not_null(post_view) then
    if is_on then
      local pinned_posts = CsLittleCornerModuleUtil.ProfilePinnedPosts
      local pinned_count = not_null(pinned_posts) and pinned_posts.Count or 0
      local max_count = little_corner_module:get_pinned_post_max_count()
      if pinned_count >= max_count then
        self._toggle_pin.isOnValue = false
        UIUtil.show_tips_by_text_id("Xhs_UI_Text20")
        return
      end
    end
    CsLittleCornerModuleUtil.PinXhsPost(post_view.PostId, is_on)
  end
end

return M
