local M = G.Class("BestieMomentPicture", "UI/BestFriend/CommonPicture")
local base = G.UIPanel
local message_item_cls = "UI/BestFriend/MomentLeaveMessageItem"

function M:init()
  base.init(self)
  self._cur_moment_photo = nil
  self._cur_moment_data = nil
  self._carousel_mode = false
  self._moment_leave_messages = {}
  self._carousel_interval = 3
  self._carousel_timer = 0
  self._carousel_page = 0
  self._is_hide_close_listener = false
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:register_events()
  self:add_evt_listener(EventID.FriendMomentEditPhotoComplete, function(args)
    if self._cur_moment_data and self._cur_moment_data.MomentGuid == args.MomentGuid then
      self._cur_moment_data.MomentPhotoUrl = args.MomentPhotoUrl
      local pre_moment_photo = self._cur_moment_photo
      self._cur_moment_photo = nil
      self._cur_moment_photo = CsAlbumManagerUtil.GetOrCreateMomentPhoto(args.MomentPhotoUrl)
      if self._cur_moment_photo then
        self._cur_moment_photo:LoadPhotoTextureAsync(function(result)
          if result and not_null(self._img_photo) then
            UIUtil.set_image(self._img_photo, self._cur_moment_photo.photoSprite)
          end
        end)
      end
    end
  end)
  self:add_evt_listener(EventID.FriendMomentCommentAdd, function(args)
    if self._cur_moment_data and self._cur_moment_data.MomentGuid == args.MomentGuid then
      CsCoroutineManagerUtil.InvokeNextFrame(function(args)
        self:refresh_leave_message()
      end)
    end
  end)
  self:add_evt_listener(EventID.FriendMomentCommentChange, function(args)
    if self._cur_moment_data and self._cur_moment_data.MomentGuid == args.MomentGuid then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        self:refresh_leave_message()
      end)
    end
  end)
end

function M:on_disable()
  base.on_disable(self)
  if self._cur_moment_photo ~= nil then
    self._cur_moment_photo:ClearPhoto()
  end
end

function M:refresh_view(moment_data, uid)
  self._cur_moment_data = moment_data
  local url = moment_data.MomentPhotoUrl
  if string.is_valid(url) then
    local photo_data = CsAlbumManagerUtil.GetOrCreateMomentPhoto(url)
    self._cur_moment_photo = photo_data
    photo_data:LoadPhotoTextureAsync(function(result)
      if result then
        UIUtil.set_image(self._img_photo, photo_data.photoSprite)
        self._aspect_ratio_fitter.aspectRatio = photo_data.photoSprite.rect.width / photo_data.photoSprite.rect.height
      end
    end)
  else
  end
  self:refresh_leave_message()
end

function M:set_carousel_mode(enabled, interval)
  self._carousel_mode = enabled
  self._carousel_interval = interval or 3
  self._carousel_timer = 0
  self._carousel_page = 0
  if enabled then
    self:refresh_leave_message()
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if not (self._carousel_mode and self._message_list) or #self._message_list <= 2 then
    return
  end
  self._carousel_timer = self._carousel_timer + deltaTime
  if self._carousel_timer >= self._carousel_interval then
    self._carousel_timer = 0
    self._carousel_page = self._carousel_page + 1
    local total_pages = math.ceil(#self._message_list / 2)
    if total_pages <= self._carousel_page then
      self._carousel_page = 0
    end
    self:_show_page(self._carousel_page)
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
  self._message_list = {}
  for _, comment in ipairs(raw_list) do
    if self:_is_comment_visible(comment, self_uid) then
      table.insert(self._message_list, comment)
    end
  end
  local has_message = #self._message_list >= 1
  UIUtil.set_active(self._trans_comment_scroll, has_message)
  if self._carousel_mode then
    self._carousel_page = 0
    self._carousel_timer = 0
    self:_show_page(0)
  else
    local start = math.max(#self._message_list - 1, 1)
    local index_count = 0
    for i = start, #self._message_list do
      index_count = index_count + 1
      local message = self._message_list[i]
      local item = self:get_item(index_count)
      UIUtil.set_active(item.trans, true)
      local is_new = self._cur_moment_data.LastReadCommentId < message.CommentId
      item:refresh_view(message.Uid, message.Content, is_new, self._cur_moment_data.MomentGuid, message.CommentId)
    end
  end
end

function M:_show_page(page)
  if self._moment_leave_messages then
    for i, v in pairs(self._moment_leave_messages) do
      UIUtil.set_active(v.trans, false)
    end
  end
  local list = self._message_list
  if not list or #list == 0 then
    return
  end
  local from = page * 2 + 1
  local to = math.min(from + 1, #list)
  local index_count = 0
  for i = from, to do
    index_count = index_count + 1
    local message = list[i]
    local item = self:get_item(index_count)
    UIUtil.set_active(item.trans, true)
    local is_new = self._cur_moment_data.LastReadCommentId < message.CommentId
    item:refresh_view(message.Uid, message.Content, is_new, self._cur_moment_data.MomentGuid, message.CommentId)
  end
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
