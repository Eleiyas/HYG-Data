local M = G.Class("BestieMomentEditDialog", G.UIWindow)
local base = G.UIWindow
local bestie_edit_pic_cls = "UI/BestFriend/BestieMomentEditPicture"

function M:init()
  base.init(self)
  self.config.prefab_path = "/UI/Social/PlayerIntimacyMemoriesEdit"
  self.config.type = EUIType.Page
  self._is_close = false
  self.config.input_penetrate = false
  self.friend_data = nil
  self._from_uid = nil
  self._moment_list = {}
  self._cur_index = 1
  self._moment_picture = nil
  self._comment_str = ""
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self:_add_btn_listener()
  self._moment_picture = self:add_panel(bestie_edit_pic_cls, self._trans_common_picture_socia)
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data()
  self._cur_index = extra_data.index
  self._from_uid = extra_data.uid
  self._moment_list = extra_data.moment_list
  self:refresh_view()
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:on_disable()
  base.on_disable(self)
  if self._from_uid then
    CsSocialModuleUtil.TryAutoMarkBestieAllRead(self._from_uid)
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.FriendMomentCommentAdd, function(args)
    local cur_moment = self._moment_list and self._moment_list[self._cur_index]
    local new_comment = FriendBestieMomentComment()
    new_comment.Uid = player_module:get_player_uid()
    new_comment.Content = args.Comment
    new_comment.CommentId = args.CommentId
    if not_null(cur_moment.CommentList) then
      cur_moment.CommentList:Add(new_comment)
      self._moment_picture:refresh_leave_message()
    end
  end)
  self:add_evt_listener(EventID.FriendMomentDelete, function(args)
    local cur_moment = self._moment_list and self._moment_list[self._cur_index]
    if cur_moment and args.MomentGuid == cur_moment.MomentGuid then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        self._moment_list = star_friend_social_module:get_moment_sphere_page_moments(self._from_uid) or {}
        if #self._moment_list <= 0 then
          self:close_self()
          return
        end
        if self._cur_index > #self._moment_list then
          self._cur_index = #self._moment_list
        end
        self:refresh_view()
      end)
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_close_btn(self._btn_bg)
  self:bind_callback(self._btn_more, pack(self, M._on_click_more_btn))
  self:bind_callback(self._btn_save, pack(self, M._on_click_save_btn))
  self:bind_callback(self._btn_arrow_right, pack(self, M._on_click_right_btn))
  self:bind_callback(self._btn_arrow_left, pack(self, M._on_click_left_btn))
  self:bind_callback(self._btn_comment, pack(self, M._on_click_comment_btn))
end

function M:_on_close_btn_click()
  self:close_self()
end

function M:_get_moment_capabilities(moment)
  if is_null(moment) then
    return {
      can_save = false,
      can_delete = false,
      can_report = false
    }
  end
  local has_photo = string.is_valid(moment.MomentPhotoUrl)
  local is_permanent = CsSocialModuleUtil.GetIsPermanentMoment(moment.MomentId)
  return {
    can_save = has_photo,
    can_delete = not is_permanent,
    can_report = has_photo
  }
end

function M:_on_click_more_btn()
  local cur_moment = self._moment_list and self._moment_list[self._cur_index] or nil
  local capabilities = self:_get_moment_capabilities(cur_moment)
  local menus = {}
  if capabilities.can_delete then
    table.insert(menus, {
      desc = UIUtil.get_text_by_id("BEST_FRIEND_EDIT_DELETE"),
      valid = true,
      call_back_action = pack(self, M._delete_moment)
    })
  end
  if capabilities.can_report then
    table.insert(menus, {
      desc = UIUtil.get_text_by_id("BEST_FRIEND_EDIT_REPORT"),
      valid = true,
      call_back_action = pack(self, M._report_moment)
    })
  end
  if #menus == 0 then
    return
  end
  local pos = CsUIUtil.CalculateCanvasLocalPosition(self._btn_more.transform, UIManagerInstance.canvas_rect, 0.5, 1)
  local menus_data = {
    show_position = pos,
    state = 1,
    menus = menus
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_delete_moment()
  local cur_moment = self._moment_list and self._moment_list[self._cur_index]
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  if not cur_moment then
    return
  end
  if CsSocialModuleUtil.GetIsPermanentMoment(cur_moment.MomentId) then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_MOMENT_CAN_NOT_DELETE")
    return
  end
  if social_module:try_block_bestie_with_tip() then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Photo_Delete_Check2"), UIUtil.get_text_by_id("Photo_Delete_Check4"), UIUtil.get_text_by_id("Photo_Delete_Check3"), UIUtil.get_text_by_id("Photo_Delete_Check1"))
  popup:set_callbacks(function()
    if social_module:try_block_bestie_with_tip() then
      return
    end
    CsSocialModuleUtil.SendFriendDeleteMomentReq(self._from_uid, cur_moment.MomentGuid)
  end)
  popup:show()
end

function M:_report_moment()
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  local cur_moment = self._moment_list and self._moment_list[self._cur_index]
  if not cur_moment then
    return
  end
  if not string.is_valid(cur_moment.MomentPhotoUrl) then
    return
  end
  report_module:open_report_page({
    target = report_module.report_target.bestie_space_photo,
    target_uid = self._from_uid or 0,
    file_key = cur_moment.MomentPhotoUrl,
    moment_guid = cur_moment.MomentGuid
  })
end

function M:_on_click_save_btn()
  local cur_moment = self._moment_list and self._moment_list[self._cur_index]
  if not cur_moment then
    return
  end
  if not string.is_valid(cur_moment.MomentPhotoUrl) then
    return
  end
  local moment_photo = CsAlbumManagerUtil.GetOrCreateMomentPhoto(cur_moment.MomentPhotoUrl)
  CsAlbumManagerUtil.SaveMomentPhoto(moment_photo, function(success)
    if success then
      UIUtil.show_tips_by_text_id("BEST_FRIEND_EDIT_SAVE_SUCCESS")
    else
      UIUtil.show_tips_by_text_id("UI_PhotoAlbum_Save_Error_Tip")
    end
  end)
end

function M:_on_click_comment_btn()
  if social_module:try_block_bestie_comment_with_tip() then
    return
  end
  local edit_data = {
    title = UIUtil.get_text_by_id("BEST_FRIEND_EDIT_COMMENT_TITLE"),
    place_holder = UIUtil.get_text_by_id("BEST_FRIEND_EDIT_COMMENT_DEFALT"),
    confirm_callback = pack(self, M._confirm_comment),
    confirm_btn_text = UIUtil.get_text_by_id("BEST_FRIEND_EDIT_COMMENT_CONFIRM"),
    empty_txt_tips = UIUtil.get_text_by_id("BEST_FRIEND_COMMENT_EMPTY"),
    init_input_txt = ""
  }
  UIManagerInstance:open("UI/CommonUI/CommonInfoEditDialog", edit_data)
end

function M:_confirm_comment(comment_str)
  if social_module:try_block_bestie_comment_with_tip() then
    return
  end
  if not string.is_valid(comment_str) then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_COMMENT_EMPTY")
    return
  end
  local cur_moment = self._moment_list and self._moment_list[self._cur_index]
  if not cur_moment then
    return
  end
  CsSocialModuleUtil.FriendLeaveMessageOnMoment(self._from_uid, cur_moment.MomentGuid, comment_str)
  self._comment_str = comment_str
end

function M:_on_click_left_btn()
  self._cur_index = self._cur_index - 1
  if self._cur_index <= 0 then
    self._cur_index = 1
  end
  self:refresh_arrow_btn_state()
  self:refresh_view()
end

function M:_on_click_right_btn()
  self._cur_index = self._cur_index + 1
  local max_count = self._moment_list and #self._moment_list or 0
  if max_count <= self._cur_index then
    self._cur_index = max_count
  end
  self:refresh_arrow_btn_state()
  self:refresh_view()
end

function M:_on_click_edit_btn()
  local cur_moment = self._moment_list and self._moment_list[self._cur_index]
  local cur_title_desc = cur_moment and cur_moment.desc or ""
  local edit_data = {
    title = UIUtil.get_text_by_id("BEST_FRIEND_EDIT_TEXT_TITLE"),
    confirm_callback = pack(self, M._confirm_edit_title),
    confirm_btn_text = UIUtil.get_text_by_id("BEST_FRIEND_EDIT_TEXT_CONFIRM"),
    empty_txt_tips = UIUtil.get_text_by_id("BEST_FRIEND_COMMENT_EMPTY"),
    init_input_txt = cur_title_desc
  }
  UIManagerInstance:open("UI/CommonUI/CommonInfoEditDialog", edit_data)
end

function M:refresh_arrow_btn_state()
  local max_count = self._moment_list and #self._moment_list or 0
  local need_show_right = max_count > self._cur_index
  local need_show_left = self._cur_index > 1
  UIUtil.set_active(self._btn_arrow_left, need_show_left)
  UIUtil.set_active(self._btn_arrow_right, need_show_right)
end

function M:refresh_view()
  self:refresh_index()
  if self._moment_list and self._cur_index and self._moment_list[self._cur_index] then
    local moment = self._moment_list[self._cur_index]
    self._moment_picture:refresh_view(moment, self._from_uid)
    local has_photo = string.is_valid(moment.MomentPhotoUrl)
    if has_photo then
      self._ui_state_group:SetState(0)
    else
      self._ui_state_group:SetState(1)
    end
    local capabilities = self:_get_moment_capabilities(moment)
    UIUtil.set_active(self._btn_save, capabilities.can_save)
    UIUtil.set_active(self._btn_more, capabilities.can_delete or capabilities.can_report)
    self:_mark_moment_read(moment)
  end
  self:refresh_arrow_btn_state()
end

function M:_mark_moment_read(moment)
  if not self._from_uid or not moment then
    return
  end
  local uid = self._from_uid
  local guid = moment.MomentGuid
  if CsSocialModuleUtil.HasMomentNewComment(uid, guid) then
    CsSocialModuleUtil.MarkMomentAllCommentsRead(uid, guid)
  elseif CsSocialModuleUtil.IsMomentUnread(uid, guid) then
    CsSocialModuleUtil.SendFriendBestieMomentReadReq(uid, guid, 0)
  end
end

function M:refresh_index()
  local str = "<size=46>%d</size>/%d"
  UIUtil.set_text(self._txt_num, string.format(str, self._cur_index, #self._moment_list))
  self:get_extra_data().index = self._cur_index
end

function M:_set_head_icon()
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self.friend_data.avatar_id)
  if head_cfg then
    UIUtil.set_image(self._img_friend_head, head_cfg.respath, self:get_load_proxy())
  end
end

return M
