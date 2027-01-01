social_module = social_module or {}

function social_module:add_event()
  social_module:remove_event()
  self._lua_events = {
    [lua_event_module.event_type.social_apply_visite] = pack(self, social_module._on_social_apply_visite),
    [lua_event_module.event_type.social_player_visite] = pack(self, social_module._on_social_player_visite),
    [lua_event_module.event_type.social_invite_visite] = pack(self, social_module._on_social_invite_visite),
    [lua_event_module.event_type.player_enter_world] = pack(self, social_module._on_player_enter_world)
  }
  for event_id, fun in pairs(self._lua_events) do
    lua_event_module:add_listener(event_id, fun)
  end
  self._events = {}
  self._events[EventID.OnInviteGatherNotify] = pack(self, social_module._on_invite_gather_notify)
  self._events[EventID.OnInviteReplyNotify] = pack(self, social_module._on_invite_reply_notify)
  self._events[EventID.OnCancelGatherNotify] = pack(self, social_module._on_cancel_gather_notify)
  self._events[EventID.OnLeaveGatherNotify] = pack(self, social_module._on_leave_gather_notify)
  self._events[EventID.LuaShowOnlineItemTip] = pack(self, social_module._on_show_online_item_tip)
  self._events[EventID.LuaOnFindPlayerRsp] = pack(self, social_module._handle_find_player_rsp)
  self._events[EventID.OnPasserByRequestListNotify] = pack(self, social_module._handle_passerby_request_list_notify)
  self._events[EventID.OnPasserByRequestChangeNotify] = pack(self, social_module._handle_passerby_request_change_notify)
  self._events[EventID.LuaOnAddFriendRsp] = pack(self, social_module._handle_lua_on_add_friend_rsp)
  self._events[EventID.FriendRelationChangeNotify] = pack(self, social_module.handle_friend_relation_notify)
  self._events[EventID.OnSocialPlayerInfoChangeNotify] = pack(self, social_module._handle_player_info_change_notify)
  self._events[EventID.FriendForwardOperateNotify] = pack(self, social_module.handle_friend_forward_notify)
  self._events[EventID.FriendAddFriendshipNotify] = pack(self, social_module.friend_add_friendship_notify)
  self._events[EventID.FriendBestieAllMomentsRsp] = pack(self, social_module.friend_bestie_all_moment_rsp)
  self._events[EventID.FriendMomentCommentChange] = pack(self, social_module.friend_moment_comment_change)
  self._events[EventID.LuaHoldingSignVisitNotify] = pack(self, social_module._on_holding_sign_visit_notify)
  self._events[EventID.OnPasserByChangeNotify] = pack(self, social_module._on_passerby_change_notify)
  self._events[EventID.ShowRecvSignalRecordTips] = pack(self, social_module._on_show_recv_signal_record_tips)
  self._events[EventID.OnSocialGiftInboxChanged] = pack(self, social_module._on_social_gift_inbox_changed)
  self._events[EventID.LuaOpenGatherPermissionTips] = pack(self, social_module.open_gather_permission_tips)
  self._events[EventID.LuaOnPlayerAvatarNewUnlocked] = pack(self, social_module._on_player_avatar_new_unlocked)
  self._events[EventID.LuaOnPlayerTitleNewUnlocked] = pack(self, social_module._on_player_title_new_unlocked)
  self._events[EventID.LuaOnPlayerTitleChange] = pack(self, social_module._on_player_title_changed)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function social_module:_on_player_title_changed()
  UIUtil.show_tips_by_text_id("PLAYER_TITLE_SUCCESS")
end

function social_module:_on_player_title_new_unlocked(title_id)
  title_id = tonumber(title_id) or 0
  local title_cfg = ExcelDataUtil.get_value(typeof(BPlayerTitleCfg), title_id)
  if title_cfg == nil then
    Logger.LogError("称号解锁提示：PlayerTitleCfg 里没有 id " .. title_id)
    return
  end
  local item_id = title_cfg.itemid or 0
  if item_id == 0 then
    Logger.LogWarning("称号解锁提示：称号 " .. title_id .. " 没配 ItemID，获得物品提示无法展示")
    return
  end
  local item_data = CS.Proto.Item()
  item_data.ConFigID = item_id
  item_data.Count = 1
  item_module:show_get_item_tip(item_data)
end

function social_module:_on_player_avatar_new_unlocked(avatar_id)
  avatar_id = tonumber(avatar_id) or 0
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if head_cfg == nil then
    Logger.LogError("头像解锁提示：PlayerHeadCfg 里没有 id " .. avatar_id)
    return
  end
  local item_id = head_cfg.itemid or 0
  if item_id == 0 then
    Logger.LogWarning("头像解锁提示：头像 " .. avatar_id .. " 没配 ItemID，获得物品提示无法展示")
    return
  end
  local item_data = CS.Proto.Item()
  item_data.ConFigID = item_id
  item_data.Count = 1
  item_module:show_get_item_tip(item_data)
end

function social_module:_on_social_gift_inbox_changed()
  lua_event_module:send_event(lua_event_module.event_type.refresh_chat_red_state)
end

function social_module:remove_event()
  if self._lua_events ~= nil then
    for event_id, fun in pairs(self._lua_events) do
      lua_event_module:remove_listener(event_id, fun)
    end
    self._lua_events = nil
  end
  if self._events ~= nil then
    for event_id, fun in pairs(self._events) do
      EventCenter.LuaRemoveListener(event_id, fun)
    end
    self._events = nil
  end
end

function social_module:_on_holding_sign_visit_notify(content)
  UIUtil.show_tips_by_text_id("Signboard_Tips_4", content.FromPlayerNickname)
end

function social_module:_on_social_apply_visite(from_uid, avatar_id, is_start_multi_world)
  if is_start_multi_world == nil or not is_start_multi_world then
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.social_confirm_popup, {
      uid = from_uid,
      avatar_id = avatar_id,
      interact_type = social_module.social_multi_play_visite_interact_type.apply_visit_player_current_scene
    })
  else
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.social_confirm_popup, {
      uid = from_uid,
      avatar_id = avatar_id,
      interact_type = social_module.social_multi_play_visite_interact_type.first_query,
      source = "player_visit",
      callback = function(from_uid, accept)
        if is_null(from_uid) then
          Logger.LogWarning("PlayerVisitMain: apply visit callback - from_uid is null")
          return
        end
        CsPlayerVisitModuleUtil.SocialPlayerGotoSelfWorldoperateReq(from_uid, accept)
      end
    })
  end
end

function social_module:_on_social_player_visite(from_uid, from_player_name, avatar_id)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.social_confirm_popup, {
    uid = from_uid,
    avatar_id = avatar_id,
    player_name = from_player_name,
    interact_type = social_module.social_multi_play_visite_interact_type.apply_visit_player_mainland
  })
end

function social_module:_on_social_invite_visite(from_uid, avatar_id)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.social_confirm_popup, {
    uid = from_uid,
    avatar_id = avatar_id,
    interact_type = social_module.social_multi_play_visite_interact_type.invite
  })
end

function social_module:_on_player_enter_world(uid)
  UIManagerInstance:open("UI/Social/SocialMultiPlayerTipsDialog", {uid = uid})
end

function social_module:_on_invite_gather_notify(uid)
  if goodman_interview_module:is_active() then
    return
  end
  UIManagerInstance:open("UI/Social/GatherInviteConfirmDialog", {uid = uid})
end

function social_module:_on_invite_reply_notify(visitor_info)
  if visitor_info.IsInGather then
    UIUtil.show_tips_by_text_id("Visit_InviteHarvest_Tips2", visitor_info.NickName)
  else
    UIUtil.show_tips_by_text_id("Visit_InviteHarvest_Tips2.1", visitor_info.NickName)
  end
end

function social_module:_on_cancel_gather_notify(uid)
  local owner_name
  local owner_info = CsPlayerVisitModuleUtil.GetOwnerInfo()
  if owner_info then
    owner_name = owner_info.Name
  else
    local world_info = CsPlayerVisitModuleUtil.GetWorldInfo()
    owner_name = world_info and world_info.OwnerName or ""
  end
  if not string.is_valid(owner_name) then
    return
  end
  UIUtil.show_tips_by_text_id("Visit_CancelledPermission_Tips1", owner_name)
end

function social_module:_on_leave_gather_notify(visitor_info)
  UIUtil.show_tips_by_text_id("Visit_CancelledPermission_Tips2", visitor_info.NickName)
end

function social_module:_on_show_online_item_tip(data)
  if not CsCreatePlayerManagerUtil.IsNull() and CsCreatePlayerManagerUtil.creatingPlayer then
    return
  end
  if is_null(data) then
    return
  end
  if item_module:filter_item_tip_by_data(data) then
    return
  end
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.online_get_item_tip, data)
end

function social_module:_on_passerby_change_notify(notify)
  if notify.ChangeType == PasserByChangeType.PasserByExchangeTypeAdd then
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.passerby_tip, {
      name = notify.BriefInfo.Nickname,
      avatar_id = notify.BriefInfo.AvatarId,
      change_type = PasserByChangeType.PasserByExchangeTypeAdd,
      use_starring_tips = false
    })
  end
end

function social_module:_on_show_recv_signal_record_tips(notify)
  local brief_info = notify.BriefInfo or notify
  local by_send = notify.SignalChangeReasonType == PasserBySingalChangeReasonType.PasserBySignalChangeReasonBySend
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.passerby_tip, {
    name = brief_info.Nickname,
    avatar_id = brief_info.AvatarId,
    change_type = PasserByChangeType.PasserByExchangeTypeChange,
    use_starring_tips = self:is_starring_friend_activity_running() and not by_send
  })
end

local function _create_social_transport_context(entry_source, action, target_kind, request_uid, scene_id)
  return {
    entry_source = entry_source,
    action = action,
    target_kind = target_kind,
    request_uid = request_uid,
    target_uid = request_uid,
    scene_id = scene_id or 0,
    redirect_reason = social_module.social_transport_redirect_reason.none
  }
end

local function _log_social_transport_context(context)
  Logger.Log(string.format("[SocialTransport] entry=%s action=%s target_kind=%s request_uid=%s target_uid=%s scene_id=%s redirect_reason=%s", tostring(context.entry_source), tostring(context.action), tostring(context.target_kind), tostring(context.request_uid), tostring(context.target_uid), tostring(context.scene_id), tostring(context.redirect_reason)))
end

local function _report_social_transport(context)
  local entry_config = social_module.social_transport_report_config[context.entry_source]
  local report_config = entry_config and entry_config[context.action]
  if not report_config then
    Logger.LogWarning("[SocialTransport] 缺少埋点配置 entry=" .. tostring(context.entry_source) .. " action=" .. tostring(context.action))
    return
  end
  local is_redirect = context.redirect_reason ~= social_module.social_transport_redirect_reason.none
  local report_method = is_redirect and (report_config.redirect_method or report_config.method) or report_config.method
  local report_uid = context.request_uid
  if is_redirect and report_config.redirect_uid_kind == social_module.social_transport_report_uid_kind.target_uid then
    report_uid = context.target_uid
  end
  local is_current_scene = context.action == social_module.social_transport_action.apply_visit_player_current_scene
  local report_action = not (not is_current_scene or is_redirect) and BuriedPointReportActionEnum.teleport_to_player or BuriedPointReportActionEnum.visit_player_request
  local report_name = not (not is_current_scene or is_redirect) and "TeleportToPlayer" or "VisitPlayerRequest"
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(report_action, report_name, {friend_uid = report_uid, method = report_method})
end

local function _prepare_social_transport(context)
  _log_social_transport_context(context)
  _report_social_transport(context)
end

function social_module:request_visit_player_by_code(entry_source, visit_code)
  local context = _create_social_transport_context(entry_source, social_module.social_transport_action.apply_visit_player_mainland, social_module.social_transport_target_kind.player_mainland, 0, GameSceneCfg.MainLevelId)
  _prepare_social_transport(context)
  CsPlayerVisitModuleUtil.VisitCodeEnterReq(visit_code)
end

function social_module:request_visit_player_mainland(entry_source, request_uid, callback)
  if not request_uid or request_uid == 0 then
    Logger.LogWarning("[SocialTransport] request_visit_player_mainland 缺少有效目标")
    return false
  end
  local context = _create_social_transport_context(entry_source, social_module.social_transport_action.apply_visit_player_mainland, social_module.social_transport_target_kind.player_mainland, request_uid, GameSceneCfg.MainLevelId)
  _prepare_social_transport(context)
  if callback then
    CsPlayerVisitModuleUtil.SocialGoPlayerMainlandReq_WithCallback(request_uid, callback)
  else
    CsPlayerVisitModuleUtil.SocialGoPlayerMainlandReq(request_uid)
  end
  return true
end

function social_module:request_visit_player_current_scene(entry_source, request_uid, request_scene_id, redirect_owner_uid)
  if not request_uid or request_uid == 0 then
    Logger.LogWarning("[SocialTransport] request_visit_player_current_scene 缺少有效目标")
    return false
  end
  local context = _create_social_transport_context(entry_source, social_module.social_transport_action.apply_visit_player_current_scene, social_module.social_transport_target_kind.player_current_scene, request_uid, request_scene_id)
  if redirect_owner_uid and redirect_owner_uid ~= 0 and redirect_owner_uid ~= request_uid then
    context.target_uid = redirect_owner_uid
    context.scene_id = GameSceneCfg.MainLevelId
    context.target_kind = social_module.social_transport_target_kind.player_mainland
    context.redirect_reason = social_module.social_transport_redirect_reason.target_in_other_player_world
  end
  _prepare_social_transport(context)
  if context.redirect_reason ~= social_module.social_transport_redirect_reason.none then
    CsPlayerVisitModuleUtil.SocialGoPlayerMainlandReq(context.target_uid)
  else
    CsPlayerVisitModuleUtil.ApplyToFriendAround(context.target_uid)
  end
  return true
end

function social_module:request_visit_signboard_scene(entry_source, request_uid, item_guid)
  if not request_uid or request_uid == 0 then
    Logger.LogWarning("[SocialTransport] request_visit_signboard_scene 缺少有效目标")
    return false
  end
  local context = _create_social_transport_context(entry_source, social_module.social_transport_action.holding_sign_visit, social_module.social_transport_target_kind.signboard_scene, request_uid, 0)
  _prepare_social_transport(context)
  CsHoldingSignModuleUtil.VisitHoldingSignOwner(request_uid, item_guid)
  return true
end

function social_module:open_gather_permission_tips()
  common_ui_module:show_common_info_two_line_tips(social_module:get_current_gather_load_icon_path(), social_module:get_current_gather_load_text(), UIUtil.get_text_by_id("FRIEND_PLANET_ECOLOGY_DECREASE_TIP"))
end

return social_module
