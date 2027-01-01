local M = G.Class("OnlinePersonItem", G.UIBase)

function M:on_create()
  M.super.on_create(self)
  self:_add_ui_listener()
  self._inited = false
  self._pre_gather = false
end

function M:on_enable()
  M.super.on_enable(self)
end

function M:on_disable()
  M.super.on_disable(self)
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  local extra_data = not is_null(dialog) and dialog:get_extra_data() or nil
  if extra_data and extra_data.owner_item == self then
    dialog:close_self()
  end
end

function M:register_events()
  M.super.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.family_comment_like_changed, pack(self, M._refresh_like))
  self:add_evt_listener(EventID.MessageBoardHasUnreadMessage, pack(self, M._refresh_lighthouse))
  self:add_evt_listener(EventID.OnInviteReplyNotify, function(visit_info)
    if not is_null(visit_info) and visit_info.VisitorUid == self._visitor_info.VisitorUid then
      self:refresh(visit_info, self._is_owner_info)
    end
    self.holder:refresh_gather_count()
  end)
  self:add_evt_listener(EventID.OnGatherSuccessNtf, function(uid)
    if uid == self._visitor_info.VisitorUid then
      self:_refresh_gather_state()
    end
  end)
end

function M:_add_ui_listener()
  if not_null(self._btn_gather) then
    self:bind_callback(self._btn_gather, function()
      if self._visitor_info.IsInGather then
        self:_on_btn_cancel_click()
      else
        self:_on_btn_invite_click()
      end
    end)
  end
  if not_null(self._btn_more) then
    self:bind_callback(self._btn_more, function()
      self:_on_more_btn_click()
    end)
  end
  if not_null(self._btn_lighthouse) then
    self:bind_callback(self._btn_lighthouse, function()
      family_comment_module:open_main_page()
    end)
    self:bind_callback(self._tog_like, pack(self, M._on_tog_like_changed))
  end
end

function M:_on_tog_like_changed(is_on)
  if player_module:is_local_player_scene_owner() or self.holder:is_managing_mainland_remotely() then
    self:_refresh_like()
    return
  end
  if not family_comment_module:set_liked(is_on) then
    self:_refresh_like()
  end
end

function M:_refresh_like()
  if is_null(self._tog_like) then
    return
  end
  self._tog_like.interactable = not player_module:is_local_player_scene_owner() and not self.holder:is_managing_mainland_remotely()
  self._tog_like:SetIsOnWithoutNotify(family_comment_module:is_liked())
end

function M:_refresh_lighthouse()
  local is_public_scene = level_module:is_cur_public_scene()
  if not_null(self._btn_lighthouse) then
    UIUtil.set_active(self._btn_lighthouse, not is_public_scene)
  end
  if is_public_scene or is_null(self._red_point) then
    return
  end
  self._red_point:ShowRedPoint(CsPlayerVisitModuleUtil.IsNotReadMessage() and RedPointType.StrongRP or RedPointType.None)
end

function M:_on_more_btn_click()
  self:_show_menu_page()
end

function M:_show_menu_page()
  local menus_data = {
    show_position = UIUtil.mouse_position_to_ui(),
    owner_item = self,
    menus = {}
  }
  if self.holder:can_manage_visitors() then
    table.insert(menus_data.menus, {
      desc = UIUtil.get_text_by_id("social_kickout_visitor"),
      valid = true,
      close = true,
      call_back_action = pack(self, M._on_btn_kick_click)
    })
  end
  local player_name = self._visitor_info.NickName or self._visitor_info.Name
  local player_uid = self._visitor_info.VisitorUid or self._visitor_info.WorldId
  table.insert(menus_data.menus, {
    desc = UIUtil.get_text_by_id("Menu_Tip_Off"),
    valid = true,
    call_back_action = function()
      report_module:open_report_page({
        target = report_module.report_target.online_player,
        player_name = player_name,
        target_uid = player_uid
      })
    end
  })
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_on_btn_invite_click()
  if not (self._visitor_info and self._visitor_info.VisitorUid) or not (self._visitor_info.VisitorUid > 0) then
    return
  end
  if self._visitor_info.IsInGather then
    return
  end
  if CsSocialModuleUtil.IsGatherInvitePending(self._visitor_info.VisitorUid) then
    return
  end
  if not self.holder:can_manage_visitors() then
    UIUtil.show_tips_by_text_id("Guest_Permission_Fail")
    return
  end
  if CsSocialModuleUtil.CurInviteGatherCount >= CsSocialModuleUtil.MaxInviteGatherCount then
    UIUtil.show_tips_by_text_id("social_permission_fail")
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Visit_InviteHarvest_Confirm3", self._visitor_info.NickName), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    CsSocialModuleUtil.InviteGather(self._visitor_info.VisitorUid)
  end)
  popup:show()
end

function M:_on_btn_cancel_click()
  if not (self._visitor_info and self._visitor_info.VisitorUid) or not (self._visitor_info.VisitorUid > 0) then
    return
  end
  if not self._visitor_info.IsInGather then
    return
  end
  if not self.holder:can_manage_visitors() and self._visitor_info.VisitorUid ~= player_module:get_player_uid() then
    return
  end
  if self.holder:can_manage_visitors() then
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("Visit_CancelledPermission_Confirm1", self._visitor_info.NickName), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
    popup:set_callbacks(function()
      CsSocialModuleUtil.CancelGather(self._visitor_info.VisitorUid)
      self._btn_gather_state:SetState(0)
    end)
    popup:show()
  else
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("Visit_CancelledPermission_Confirm2"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
    popup:set_callbacks(function()
      CsSocialModuleUtil.LeaveGather()
    end)
    popup:show()
  end
end

function M:_on_btn_kick_click()
  if not (self._visitor_info and self._visitor_info.VisitorUid) or not (self._visitor_info.VisitorUid > 0) then
    return
  end
  if self.holder:can_manage_visitors() then
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("Visit_Expel_Confirm1", self._visitor_info.NickName), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
    popup:set_callbacks(function()
      CsSocialModuleUtil.KickOutVisitor(self._visitor_info.VisitorUid)
    end)
    popup:show()
  end
end

function M:_add_firend()
  if not self._visitor_info.VisitorUid then
    return
  end
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  if not social_module:is_friend(self._visitor_info.VisitorUid) then
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.add_friend_request, "AddFriendRequest", {
      friend_uid = self._visitor_info.VisitorUid,
      method = "OnlinePersonItem"
    })
    social_module:add_friend_req(self._visitor_info.VisitorUid, AddFriendSourceType.None, FriendAddType.Normal, "")
    local tips_info = {}
    tips_info.txt = UIUtil.get_text_by_id("Add_Friends_Notice")
    tips_info.duration = 3
    EventCenter.Broadcast(EventID.LuaShowTips, tips_info)
  end
end

function M:refresh(data, is_owner_info)
  self._visitor_info = data
  self._is_owner_info = is_owner_info
  self:_refresh_lighthouse()
  if is_owner_info then
    self:_refresh_like()
    if self.holder:is_managing_mainland_remotely() then
      UIUtil.set_text(self._txt_owner_name, data.Name)
      UIUtil.set_text_by_id(self._txt_mainland, "Visit_host_name", player_module:get_player_data().playerServerData.MainLandName)
      self._galaxy_id = player_module:get_player_data().playerServerData.GalaxyType
    else
      local world_info = CsPlayerVisitModuleUtil.GetWorldInfo()
      local owner_info = CsPlayerVisitModuleUtil.GetOwnerInfo()
      if owner_info then
        UIUtil.set_text(self._txt_owner_name, owner_info.Name)
      else
        UIUtil.set_text(self._txt_owner_name, world_info.OwnerName)
      end
      UIUtil.set_text_by_id(self._txt_mainland, "Visit_host_name", CsGuideBoardLuaBridgeUtil.HostMainlandName or "")
      self._galaxy_id = CsStarExplorePrepareModuleUtil.GetLocalPlayerGalaxyId()
    end
    if self._galaxy_id == 0 then
      self._galaxy_id = 1
    end
    self._galaxy_cfg = ExcelDataUtil.get_value(typeof(BStellarSeaGalaxyCfg), self._galaxy_id)
    if self._galaxy_cfg then
      UIUtil.set_image(self._img_planet, self._galaxy_cfg.smallicon, self:get_load_proxy())
    end
    local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), data.CurAvatarId)
    if head_cfg then
      UIUtil.set_image(self._image, head_cfg.respath, self:get_load_proxy())
    end
    self._ui_state:SetState(self.holder:can_manage_visitors() and 0 or 1)
    self._owner_state:SetState(data.Status)
    return
  end
  UIUtil.set_text(self._txt_owner_name, self._visitor_info.NickName)
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), data.AvatarId)
  if head_cfg then
    UIUtil.set_image(self._image, head_cfg.respath, self:get_load_proxy())
  end
  local state
  if self.holder:can_manage_visitors() then
    if self._visitor_info.IsInGather then
      state = 1
    else
      state = 0
    end
  elseif self._visitor_info.VisitorUid == player_module:get_player_uid() then
    if self._visitor_info.IsInGather then
      state = 2
    else
      state = 3
    end
  elseif self._visitor_info.IsInGather then
    state = 4
  else
    state = 5
  end
  self._ui_state:SetState(state)
  self:_refresh_gather_state()
  self._inited = true
  self._pre_gather = self._visitor_info.IsInGather
end

function M:_refresh_gather_state()
  local is_pending = not self._visitor_info.IsInGather and CsSocialModuleUtil.IsGatherInvitePending(self._visitor_info.VisitorUid)
  self._btn_gather.interactable = self.holder:can_manage_visitors() or self._visitor_info.VisitorUid == player_module:get_player_uid()
  self._btn_gather_canvas.alpha = is_pending and 0.5 or 1
  self._btn_gather_state:SetState((self._visitor_info.IsInGather or is_pending) and 1 or 0)
end

return M
