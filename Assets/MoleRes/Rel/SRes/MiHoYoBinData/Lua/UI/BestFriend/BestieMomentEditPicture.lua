local M = G.Class("BestieMomentEditPicture", "UI/BestFriend/CommonPicture")
local base = G.UIPanel
local message_item_cls = "UI/BestFriend/MomentLeaveMessageItem"

function M:init()
  base.init(self)
  self._cur_moment_photo = nil
  self._moment_leave_messages = {}
end

function M:on_create()
  base.on_create(self)
  self:_bind_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.FriendMomentEditPhotoComplete, function(args)
    if self._uid == args.Uid and self._cur_moment_data.MomentGuid == args.MomentGuid then
      self._cur_moment_data.MomentPhotoUrl = args.MomentPhotoUrl
      local photo = self._cur_moment_photo
      self._cur_moment_photo = nil
      self._cur_moment_photo = CsAlbumManagerUtil.GetOrCreateMomentPhoto(args.MomentPhotoUrl)
      if self._cur_moment_photo then
        self._cur_moment_photo:LoadPhotoTextureAsync(function(result)
          if result then
            UIUtil.set_image(self._img_photo, self._cur_moment_photo.photoSprite)
            self._aspect_ratio_fitter.aspectRatio = self._cur_moment_photo.photoSprite.rect.width / self._cur_moment_photo.photoSprite.rect.height
            star_friend_social_module:switch_moment_photo_url(self._cur_moment_data, args.MomentPhotoUrl, args.Uid)
          end
        end)
      end
    end
  end)
  self:add_evt_listener(EventID.FriendMomentEditTitleComplete, function(args)
    if self._uid == args.Uid and self._cur_moment_data.MomentGuid == args.MomentGuid then
      self:refresh_title(self._cur_moment_data)
    end
  end)
  self:add_evt_listener(EventID.FriendMomentCommentChange, function(args)
    if self._uid == args.Uid and self._cur_moment_data and self._cur_moment_data.MomentGuid == args.MomentGuid then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        self:refresh_leave_message()
      end)
    end
  end)
  self:add_evt_listener(EventID.FriendMomentEditPinComplete, function(args)
    local friend_data = social_module:get_friend_info_by_uid(args.Uid)
    if not friend_data then
      return
    end
    friend_data:change_moment_pin_state(args.MomentGuid, args.IsPin)
    local text_id = args.IsPin and "BEST_FRIEND_EDIT_PIN_SUCCESS" or "BEST_FRIEND_EDIT_PIN_CANCLE"
    UIUtil.show_tips_by_text_id(text_id)
  end)
end

function M:on_disable()
  base.on_disable(self)
  if self._moment_leave_messages then
    for i, v in pairs(self._moment_leave_messages) do
      UIUtil.set_active(v.trans, false)
    end
  end
end

function M:_bind_ui_listener()
  self:bind_callback(self._btn_switch, pack(self, M._on_switch_moment_photo))
  self:bind_callback(self._btn_edit, pack(self, M._on_edit_btn_click))
  self:bind_callback(self._tog_pin, pack(self, M._on_tog_pin_changed))
end

function M:_on_tog_pin_changed(isOn)
  if social_module:try_block_bestie_with_tip() then
    self._tog_pin:SetIsOnWithoutNotify(not isOn)
    return
  end
  if CsSocialModuleUtil.GetIsPermanentMoment(self._cur_moment_data.MomentId) then
    if not isOn then
      self._tog_pin:SetIsOnWithoutNotify(true)
    end
    UIUtil.show_tips_by_text_id("BEST_FRIEND_EDIT_PIN_FAIL")
    return
  end
  local friend_data = social_module:get_friend_info_by_uid(self._uid)
  if friend_level_module:check_is_reach_pin_limit(friend_data) and isOn then
    self._tog_pin:SetIsOnWithoutNotify(false)
    UIUtil.show_tips_by_text_id("BEST_FRIEND_PIN_LIMIT_WARN")
    return
  end
  CsSocialModuleUtil.SendFriendEditMomentPinReq(self._uid, self._cur_moment_data.MomentGuid, self._cur_moment_data.MomentCustomName, self._cur_moment_data.MomentPhotoUrl, isOn)
end

function M:_on_pin_moment_click()
  if social_module:try_block_bestie_with_tip() then
    return
  end
  if CsSocialModuleUtil.GetIsPermanentMoment(self._cur_moment_data.MomentId) then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_EDIT_PIN_FAIL")
    return
  end
  local friend_data = social_module:get_friend_info_by_uid(self._uid)
  if friend_level_module:check_is_reach_pin_limit(friend_data) then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_PIN_LIMIT_WARN")
    return
  end
  CsSocialModuleUtil.SendFriendEditMomentPinReq(self._uid, self._cur_moment_data.MomentGuid, self._cur_moment_data.MomentCustomName, self._cur_moment_data.MomentPhotoUrl, not self._cur_moment_data.IsPin)
end

function M:_on_switch_moment_photo()
  local extra_data = {
    is_single_select_mode = true,
    single_select_callback = pack(self, M._switch_moment_photo_cb)
  }
  photo_module:open_album_page(extra_data)
end

function M:_switch_moment_photo_cb(photo_data)
  if photo_data == nil then
    return
  end
  if social_module:try_block_bestie_with_tip() then
    return
  end
  local is_pin = self._cur_moment_data.IsPin
  local title = self._cur_moment_data.MomentCustomName
  CsAlbumManagerUtil.SwitchAlbumPhoto2MomentPhoto(photo_data, function(result, url)
    if result then
      if social_module:try_block_bestie_with_tip() then
        return
      end
      CsSocialModuleUtil.SendFriendEditMomentPhotoUrlReq(self._uid, self._cur_moment_data.MomentGuid, title, url, is_pin)
    end
  end)
end

function M:_on_edit_btn_click()
  local cur_moment = self._cur_moment_data
  if CsSocialModuleUtil.GetIsPermanentMoment(cur_moment.MomentId) then
    return
  end
  local cur_title_desc = cur_moment and cur_moment.MomentCustomName
  if not string.is_valid(cur_title_desc) then
    local desc = CsSocialModuleUtil.GetSharedMomentKeepingGroupDesc(cur_moment.MomentId)
    if desc then
      cur_title_desc = CsSocialModuleUtil.FormatDesc(desc:ToStringExplicit(), cur_moment.LogData)
    end
  end
  local edit_data = {
    title = UIUtil.get_text_by_id("BEST_FRIEND_EDIT_TEXT_TITLE"),
    confirm_callback = pack(self, M._confirm_edit_title),
    confirm_btn_text = UIUtil.get_text_by_id("BEST_FRIEND_EDIT_TEXT_CONFIRM"),
    init_input_txt = cur_title_desc
  }
  UIManagerInstance:open("UI/CommonUI/CommonInfoEditDialog", edit_data)
end

function M:refresh_view(moment_data, uid)
  self._uid = uid
  self._cur_moment_data = moment_data
  self:refresh_title(moment_data)
  local moment_time = moment_data.MomentTime
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(moment_time)
  local moment_time_str = TextMapFormatUtil.FormatDateYMD(date_time)
  UIUtil.set_text(self._txt_time, moment_time_str)
  UIUtil.set_text(self._txt_time_log, moment_time_str)
  self:refresh_leave_message()
  local is_permanent = CsSocialModuleUtil.GetIsPermanentMoment(moment_data.MomentId)
  UIUtil.set_active(self._btn_edit, not is_permanent)
  UIUtil.set_active(self._btn_switch, not is_permanent)
  self._tog_pin:SetIsOnWithoutNotify(is_permanent or self._cur_moment_data.IsPin)
end

function M:refresh_title(moment_data)
  local moment_id = moment_data.MomentId
  local url = moment_data.MomentPhotoUrl
  local title_desc = moment_data.MomentCustomName
  if not string.is_valid(title_desc) then
    local desc = CsSocialModuleUtil.GetSharedMomentKeepingGroupDesc(moment_id)
    if desc then
      title_desc = CsSocialModuleUtil.FormatDesc(desc:ToStringExplicit(), moment_data.LogData)
    end
  end
  CsSocialModuleUtil.SetTextWithEmoji(self._txt_title, title_desc)
  if string.is_valid(url) then
    local photo_data = CsAlbumManagerUtil.GetOrCreateMomentPhoto(url)
    self._cur_moment_photo = photo_data
    photo_data:LoadPhotoTextureAsync(function(result)
      if result then
        UIUtil.set_image(self._img_photo, photo_data.photoSprite)
        self._aspect_ratio_fitter.aspectRatio = photo_data.photoSprite.rect.width / photo_data.photoSprite.rect.height
      end
    end)
    if title_desc then
      CsSocialModuleUtil.SetTextWithEmoji(self._txt_tag, title_desc)
      CsSocialModuleUtil.SetTextWithEmoji(self._txt_tag_title, title_desc)
    end
  else
    CsSocialModuleUtil.SetTextWithEmoji(self._txt_details, title_desc)
  end
end

function M:refresh_leave_message()
  if not self._cur_moment_data then
    return
  end
  if self._moment_leave_messages then
    for i, v in pairs(self._moment_leave_messages) do
      UIUtil.set_active(v.trans, false)
    end
  end
  local self_uid = player_module:get_player_uid()
  local raw_list = list_to_table(self._cur_moment_data.CommentList)
  local message_list = {}
  for _, comment in ipairs(raw_list) do
    if self:_is_comment_visible(comment, self_uid) then
      table.insert(message_list, comment)
    end
  end
  local has_message = 1 <= #message_list
  UIUtil.set_active(self._trans_comment_scroll, has_message)
  local start = math.max(#message_list - 1, 1)
  local index_count = 0
  for i = start, #message_list do
    index_count = index_count + 1
    local message = message_list[i]
    local item = self:get_item(index_count)
    UIUtil.set_active(item.trans, true)
    item:refresh_view(message.Uid, message.Content, false, self._cur_moment_data.MomentGuid, message.CommentId)
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
end

function M:get_item(index)
  if index <= #self._moment_leave_messages then
    return self._moment_leave_messages[index]
  end
  local item_obj = UIUtil.load_prefab_set_parent(self._trans_comment_item, self._trans_content, "message" .. index)
  local item_cls_item = self.holder:add_panel(message_item_cls, item_obj)
  table.insert(self._moment_leave_messages, item_cls_item)
  return item_cls_item
end

function M:_confirm_edit_title(title)
  if social_module:try_block_bestie_with_tip() then
    return
  end
  self._cur_moment_data.MomentCustomName = title
  CsSocialModuleUtil.SendFriendEditMomentTitleReq(self._uid, self._cur_moment_data.MomentGuid, title, self._cur_moment_data.MomentPhotoUrl, self._cur_moment_data.IsPin)
  CsSocialModuleUtil.SetTextWithEmoji(self._txt_title, title)
end

function M:_is_comment_visible(comment, self_uid)
  if comment == nil then
    return false
  end
  local status = comment.ReviewStatus or 0
  if comment.Uid == self_uid then
    return status ~= 3
  end
  return status == 0 or status == 1
end

return M
