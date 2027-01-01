local M = G.Class("LittleCornerViewDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LittleCorner/LittleCornerViewDialog"
  self.config.type = EUIType.Dialog
  self._post_view = nil
  self._reported_view_post_id = nil
  self._btn_bg = nil
  self._btn_share = nil
  self._btn_close_01 = nil
  self._btn_like = nil
  self._common_eventpicture = nil
  self._txt_num = nil
  self._btn_menu = nil
  self._event_title_group = nil
  self._anim_pic = nil
  self._toggle_collect = nil
  self._btn_talk = nil
  self._txt_num_favorite = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  local extra = self:get_extra_data()
  if type(extra) == "table" and extra.post_view then
    self._post_view = extra.post_view
    self._show_pin = extra.show_pin or false
  else
    self._post_view = extra
    self._show_pin = false
  end
  self:_refresh_ui()
  self:_report_view_post()
  little_corner_module:clear_post_red_dot(self._post_view)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
  CsLittleCornerModuleUtil.UnloadFullSizePhotoTextures()
end

function M:close_self()
  EventCenter.Broadcast(EventID.LuaLittleCornerPostDialogClosed)
  base.close_self(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnXhsPostThumbChanged, function(post_id)
    if not_null(self._post_view) and self._post_view.PostId == post_id then
      self:_refresh_thumb_up_info()
    end
  end)
  self:add_evt_listener(EventID.OnXhsPostFavoriteChanged, function(post_id)
    if not_null(self._post_view) and self._post_view.PostId == post_id then
      self:_refresh_favorite_state()
    end
  end)
  self:add_evt_listener(EventID.OnXhsPostDeleted, function(post_id)
    if self._pending_delete_post_id and self._pending_delete_post_id == post_id then
      self._pending_delete_post_id = nil
      self:close_self()
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_bg)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_bg, pack(self, M._on_btn_bg_click))
  self:bind_callback(self._btn_share, pack(self, M._on_btn_share_click))
  self:bind_callback(self._btn_close_01, pack(self, M._on_btn_close_01_click))
  self:bind_callback(self._btn_like, pack(self, M._on_btn_like_click))
  self:bind_callback(self._btn_menu, pack(self, M._on_btn_menu))
  self:bind_callback(self._btn_talk, pack(self, M._on_btn_talk))
  self:bind_callback(self._toggle_collect, pack(self, M._on_toggle_collect))
end

function M:_on_btn_bg_click()
  self:close_self()
end

function M:_on_btn_share_click()
  if not self.event_picture_panel then
    return
  end
  local photo_data = self.event_picture_panel:get_current_photo()
  if is_null(photo_data) then
    return
  end
  if is_null(self._post_view) then
    return
  end
  UIManagerInstance:open("UI/Share/SharePhotoDialog", {
    photo_data = photo_data,
    share_mode = "xhs_post",
    uid = self._post_view.Uid,
    uname = self._post_view.Uname,
    custom_share_params = {
      title = "",
      content = "",
      topics = nil,
      url = nil,
      url_title = nil
    }
  })
end

function M:_on_btn_menu()
  if is_null(self._post_view) then
    return
  end
  local is_self_post = self._post_view.Uid == player_module:get_player_uid()
  local menus = {}
  if is_self_post then
    menus[#menus + 1] = {
      desc = UIUtil.get_text_by_id("Xhs_UI_Text15"),
      valid = true,
      close = true,
      call_back_action = pack(self, M._on_btn_delete)
    }
  else
    menus[#menus + 1] = {
      desc = UIUtil.get_text_by_id("Xhs_UI_Text16"),
      valid = true,
      close = true,
      call_back_action = pack(self, M._on_btn_report)
    }
  end
  local menus_data = {
    show_position = CsUIUtil.CalculateCanvasLocalPosition(self._btn_menu.transform, UIManagerInstance.canvas_rect, 0.5, 1),
    state = 1,
    menus = menus
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_on_btn_close_01_click()
  self:close_self()
end

function M:_on_btn_like_click(is_on)
  if is_null(self._post_view) then
    return
  end
  if little_corner_module:try_block_little_corner_with_tip() then
    self._btn_like.isOnValue = not is_on
    return
  end
  if is_on then
    self._anim_pic:SetTrigger("pressed")
  end
  CsLittleCornerModuleUtil.ThumbXhsPost(self._post_view.PostId, is_on)
end

function M:_on_btn_delete()
  if little_corner_module:try_block_little_corner_with_tip() then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Xhs_UI_Text17"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    if not_null(self.game_obj) then
      self:_request_delete_post()
    end
  end)
  popup:show()
end

function M:_request_delete_post()
  if is_null(self._post_view) then
    return
  end
  self._pending_delete_post_id = self._post_view.PostId
  CsLittleCornerModuleUtil.DeleteXhsPost(self._post_view.PostId)
end

function M:_on_btn_report()
  if is_null(self._post_view) then
    return
  end
  local player_name = self._post_view.Uname
  local player_uid = self._post_view.Uid
  local post_id = self._post_view.PostId
  report_module:open_report_page({
    target = report_module.report_target.little_corner_post,
    player_name = player_name,
    target_uid = player_uid,
    context = post_id
  })
end

function M:_on_btn_talk()
end

function M:_on_toggle_collect(is_on)
  if is_null(self._post_view) then
    return
  end
  if little_corner_module:try_block_little_corner_with_tip() then
    self._toggle_collect.isOnValue = not is_on
    return
  end
  CsLittleCornerModuleUtil.FavoriteXhsPost(self._post_view.PostId, is_on)
end

function M:_report_view_post()
  if is_null(self._post_view) then
    return
  end
  if self._post_view.Uid == player_module:get_player_uid() then
    return
  end
  local post_id = self._post_view.PostId
  if self._reported_view_post_id == post_id then
    return
  end
  self._reported_view_post_id = post_id
  CsLittleCornerModuleUtil.ReportXhsViewPost(post_id)
end

function M:_refresh_ui()
  if is_null(self._post_view) then
    return
  end
  local runtime_platform = ApplicationUtil.GetTargetPlatform()
  local under_review = self._post_view.ReviewStatus == 1
  local show_share = not under_review and CsShareManagerUtil.GetShareIsBlock() ~= true and (runtime_platform == CS.Proto.PlatformType.Android or runtime_platform == CS.Proto.PlatformType.Ios)
  UIUtil.set_active(self._btn_share, show_share)
  self:_refresh_photo()
  self:_refresh_thumb_up_info()
  self:_refresh_favorite_state()
  UIUtil.set_active(self._event_title_group, self._post_view.ActivityId ~= 0)
end

function M:_refresh_thumb_up_info()
  if is_null(self._post_view) then
    return
  end
  if self._btn_like.isOn ~= self._post_view.IsLiked then
    self._btn_like.isOnValue = self._post_view.IsLiked
  end
  UIUtil.set_text(self._txt_num, TextMapFormatUtil.FormatAbbreviation(self._post_view.Thumb))
end

function M:_refresh_photo()
  if is_null(self._post_view) then
    return
  end
  local extra_data = self._post_view
  local little_corner_common_event_picture_cls = "UI/LittleCorner/LittleCornerViewDialogPicturePanel"
  if not self.event_picture_panel then
    self.event_picture_panel = self:add_panel(little_corner_common_event_picture_cls, self._common_eventpicture, extra_data)
  else
    self.event_picture_panel:set_extra_data(extra_data)
    self.event_picture_panel:force_refresh()
  end
  self.event_picture_panel:set_show_pin(self._show_pin)
end

function M:_refresh_favorite_state()
  if is_null(self._post_view) then
    return
  end
  local favorited = self._post_view.IsFavorited
  self._toggle_collect.isOnValue = favorited
  UIUtil.set_text(self._txt_num_favorite, TextMapFormatUtil.FormatAbbreviation(self._post_view.FavoriteCount))
end

return M
