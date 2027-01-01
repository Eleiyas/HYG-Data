social_module = social_module or {}
social_module._cname = "social_module"

function social_module:register_cmd_handler()
  social_module:un_register_cmd_handler()
  self._tbl_rep = {}
  self._tbl_rep[FriendListNotify] = pack(self, social_module._handle_friend_list_notify)
  self._tbl_rep[FriendChangeNotify] = pack(self, social_module._handle_friend_change_notify)
  self._tbl_rep[FriendRequestOpRsp] = pack(self, social_module._handle_friend_request_op_rsp)
  self._tbl_rep[FriendRequestListNotify] = pack(self, social_module._handle_friend_request_list_notify)
  self._tbl_rep[FriendRequestChangeNotify] = pack(self, social_module._handle_friend_request_change_notify)
  self._tbl_rep[DelFriendRsp] = pack(self, social_module._handle_del_friend_rsp)
  self._tbl_rep[FriendRecommendRsp] = pack(self, social_module._handle_friend_recommend_rsp)
  self._tbl_rep[FriendVisitResultNotify] = pack(self, social_module._handle_friend_visit_result_notify)
  self._tbl_rep[FriendVisitNotify] = pack(self, social_module._handle_friend_visit_notify)
  self._tbl_rep[FriendOperateRsp] = pack(self, social_module._handle_friend_operate_rsp)
  for k, v in pairs(self._tbl_rep) do
    NetHandlerIns:register_cmd_handler(k, v)
  end
end

function social_module:un_register_cmd_handler()
  if self._tbl_rep == nil then
    return
  end
  for k, v in pairs(self._tbl_rep) do
    NetHandlerIns:unregister_cmd_handler(k)
  end
end

function social_module:add_friend_req(uid, source_type, add_type, letter_text)
  if self:try_block_friend_request_with_tip() then
    return false
  end
  CsSocialModuleUtil.AddFriendReq(uid, source_type, add_type, letter_text)
  return true
end

function social_module:del_friend_req(uid)
  if self:try_block_friend_system_with_tip() then
    return
  end
  local data = {TargetUid = uid}
  NetHandlerIns:send_data(DelFriendReq, data)
  print("[social_net]del_friend_req uid:" .. tostring(uid))
end

function social_module:friend_request_op_req(uid, friend_request_op)
  if self:try_block_friend_request_with_tip() then
    return
  end
  local data = {TargetUid = uid, Op = friend_request_op}
  print("[social_net]friend_request_op_req uid:" .. tostring(uid) .. " op:" .. tostring(friend_request_op) .. "opvalue:" .. tostring(friend_request_op))
  NetHandlerIns:send_data(FriendRequestOpReq, data)
end

function social_module:find_player_req(uid)
  if self:try_block_friend_system_with_tip() then
    return
  end
  CsSocialModuleUtil.FindPlayerReq(uid)
end

function social_module:_send_friend_relation_change_req(uid, relation)
  local data = {TargetUid = uid, RelationChange = relation}
  print("[social_net]friend_relation_change_req uid:" .. tostring(uid) .. " RelationChange:" .. tostring(relation))
  NetHandlerIns:send_data(FriendOperateReq, data)
  return true
end

function social_module:friend_relation_change_req(uid, relation)
  if self:try_block_friend_system_with_tip() then
    return false
  end
  return self:_send_friend_relation_change_req(uid, relation)
end

function social_module:bestie_relation_change_req(uid, relation)
  if self:try_block_bestie_with_tip() then
    return false
  end
  return self:_send_friend_relation_change_req(uid, relation)
end

function social_module:friend_remark_name_change_req(uid, nick_name)
  if self:try_block_friend_system_with_tip() then
    return
  end
  local data = {TargetUid = uid, RemarkName = nick_name}
  print("[social_net]friend_remark_name_change_req uid:" .. tostring(uid) .. " nick_name:" .. tostring(nick_name))
  NetHandlerIns:send_data(FriendOperateReq, data)
end

function social_module:apply_visit(uid)
  uid = uid or 0
  if uid <= 0 then
    uid = self._target_uid
  end
  local data = {TargetUid = uid, ApplyToVisit = true}
  NetHandlerIns:send_data(FriendOperateReq, data)
  Logger.Log("[SocialNet] ApplyVisit UID:" .. tostring(uid))
end

function social_module:invite_visit(uid)
  local data = {TargetUid = uid, InviteToVisit = true}
  NetHandlerIns:send_data(FriendOperateReq, data)
  Logger.Log("[SocialNet] InviteVisit UID:" .. tostring(uid))
end

function social_module:accept_apply(uid)
  local data = {TargetUid = uid, AcceptVisitApply = true}
  NetHandlerIns:send_data(FriendOperateReq, data)
  Logger.Log("[SocialNet] AcceptVisit UID:" .. tostring(uid))
end

function social_module:reject_apply(uid)
  local data = {TargetUid = uid, RejectVisitApply = true}
  NetHandlerIns:send_data(FriendOperateReq, data)
  Logger.Log("[SocialNet] RejectVisit UID:" .. tostring(uid))
end

function social_module:accept_invite(uid)
  local data = {TargetUid = uid, AcceptVisitInvite = true}
  NetHandlerIns:send_data(FriendOperateReq, data)
  Logger.Log("[SocialNet] AcceptInvite UID:" .. tostring(uid))
end

function social_module:reject_invite(uid)
  local data = {TargetUid = uid, RejectVisitInvite = true}
  NetHandlerIns:send_data(FriendOperateReq, data)
  Logger.Log("[SocialNet] RejectInvite UID:" .. tostring(uid))
end

function social_module:friend_recommend_req()
  NetHandlerIns:send_data(FriendRecommendReq, {})
  Logger.Log("[SocialNet] FriendRecommendReq")
end

function social_module:friend_bestie_all_moment_req(uid)
  CsSocialModuleUtil.SendFriendBestieAllMomentsReq(uid, function(rsp)
    star_friend_social_module:refresh_all_photo_new_state(uid)
  end)
end

function social_module:_handle_lua_on_add_friend_rsp(data)
  if data == nil then
    return
  end
  if data.Retcode ~= 0 then
    if data.Retcode == 7001 then
      UIUtil.show_tips_by_text_id("Friend_Full_Text")
    elseif data.Retcode == 7007 then
      UIUtil.show_tips_by_text_id("Friend_Full_Text_otherside")
    elseif data.Retcode == 7064 then
      UIUtil.show_tips_by_text_id("WeiChengNianHeGui_HaoYou_2")
    elseif data.Retcode == 7065 then
      UIUtil.show_tips_by_text_id("WeiChengNianHeGui_HaoYou_3")
    end
    return
  end
  if data.Req ~= nil and data.Req.SourceType ~= AddFriendSourceType.Scene then
    UIUtil.show_tips_by_text_id("PASSER_FRIEND_ADD_APPLY")
  end
  lua_event_module:send_event(lua_event_module.event_type.on_send_add_friend_succ)
end

function social_module:_handle_friend_request_op_rsp(data)
  if data == nil then
    return
  end
  if data.Retcode == 7001 then
    UIUtil.show_tips_by_text_id("Friend_Full_Text")
  elseif data.Retcode == 7007 then
    UIUtil.show_tips_by_text_id("Friend_Full_Text_otherside")
  end
end

function social_module:_handle_friend_list_notify(server_data)
  if server_data == nil then
    return
  end
  EventCenter.Broadcast(EventID.OnFriendListNotify, server_data)
  friend_level_module:init_summary_storage()
  self._friend_info_tbl = {}
  for _, v in ipairs(array_to_table(server_data.FriendList)) do
    table.insert(self._friend_info_tbl, social_module:get_friend_info(v))
  end
  self._friend_info_update = true
  lua_event_module:send_event(lua_event_module.event_type.on_friend_infos_update)
end

function social_module:_handle_friend_change_notify(server_data)
  if server_data == nil then
    return
  end
  EventCenter.Broadcast(EventID.OnFriendChangeNotify, server_data)
  local data = {
    uid = server_data.Uid,
    change_type = server_data.ChangeType,
    brief = social_module:get_friend_info(server_data.FriendInfo)
  }
  local add_uid = 0
  if data.change_type == social_module.FriendChangeType.FriendChangeAdd then
    print("[social_net]_handle_friend_change_notify FriendChangeAdd")
    local is_repeated = false
    for _, friend_info in ipairs(self._friend_info_tbl) do
      if friend_info.uid == data.uid then
        is_repeated = true
        break
      end
    end
    if not is_repeated then
      table.insert(self._friend_info_tbl, data.brief)
      add_uid = data.uid
    end
  elseif data.change_type == social_module.FriendChangeType.FriendChangeDel then
    print("[social_net]_handle_friend_change_notify FriendChangeDel")
    for index, friend_info in ipairs(self._friend_info_tbl) do
      if friend_info.uid == data.uid then
        table.remove(self._friend_info_tbl, index)
        break
      end
    end
    lua_event_module:send_event(lua_event_module.event_type.refresh_chat_red_state)
    if star_friend_social_module.cur_friend_uid == data.uid and not star_friend_social_module.is_chat_panel_open then
      star_friend_social_module:re_enter()
    end
  elseif data.change_type == social_module.FriendChangeType.FriendChangeUpdate then
    print("[social_net]_handle_friend_change_notify FriendChangeUpdate")
    for index, friend_info in ipairs(self._friend_info_tbl) do
      if friend_info.uid == data.brief.uid then
        self._friend_info_tbl[index] = data.brief
        break
      end
    end
  end
  self._friend_info_update = true
  lua_event_module:send_event(lua_event_module.event_type.on_friend_infos_update)
  if 0 < add_uid then
    lua_event_module:send_event(lua_event_module.event_type.on_friend_connect, add_uid)
  end
end

function social_module:_handle_friend_request_list_notify(server_data)
  if server_data == nil then
    return
  end
  local brief_list = {}
  local request_list = array_to_table(server_data.RequestList)
  if 0 < #request_list then
    for _, v in ipairs(request_list) do
      table.insert(brief_list, social_module:get_friend_request_entry_info(v))
    end
  else
    for _, v in ipairs(array_to_table(server_data.PlayerList)) do
      table.insert(brief_list, social_module:get_player_info(v))
    end
  end
  self._friend_request_tbl = {}
  for _, brief_info in ipairs(brief_list) do
    table.insert(self._friend_request_tbl, brief_info)
    SocialSaveData.AddFriendRequestRedPointUID(brief_info.uid)
  end
  lua_event_module:send_event(lua_event_module.event_type.on_friend_request_infos_update)
  print("[social_net]_handle_friend_request_list_notify count:" .. tostring(#brief_list))
end

function social_module:_handle_friend_request_change_notify(server_data)
  if server_data == nil then
    return
  end
  local player_data = self:get_player_info(server_data.PlayerInfo)
  if not is_null(player_data) then
    player_data.is_direct_add = server_data.AddType == FriendAddType.FRIEND_ADD_TYPE_DIRECT_ADD or server_data.IsDirectAdd
    player_data.letter_text = server_data.LetterText or ""
    player_data.add_type = server_data.AddType
  end
  local data = {
    uid = server_data.Uid,
    change_type = server_data.ChangeType,
    brief = player_data
  }
  if data.change_type == FriendRequestChangeType.FriendRequestChangeAdd then
    table.insert(self._friend_request_tbl, data.brief)
    lua_event_module:send_event(lua_event_module.event_type.on_new_friend_request)
    SocialSaveData.AddFriendRequestRedPointUID(data.brief.uid)
    AudioManagerIns:post_event(WType.event.Play_ui_fb_friend_newMessage, nil, nil, nil, nil)
  elseif data.change_type == FriendRequestChangeType.FriendRequestChangeAcceptDel or data.change_type == FriendRequestChangeType.FriendRequestChangeRejectDel or data.change_type == FriendRequestChangeType.FriendRequestChangeReportDel then
    for index, friend_info in ipairs(self._friend_request_tbl) do
      if friend_info.uid == data.uid then
        table.remove(self._friend_request_tbl, index)
        break
      end
    end
    SocialSaveData.DeleteFriendRequestRedPointUID(data.uid)
  elseif data.change_type == FriendRequestChangeType.FriendRequestChangeUpdate then
    for index, friend_info in ipairs(self._friend_request_tbl) do
      if friend_info.uid == data.uid then
        self._friend_request_tbl[index] = data.brief
      end
    end
  end
  lua_event_module:send_event(lua_event_module.event_type.on_friend_request_infos_update, data)
end

function social_module:_handle_del_friend_rsp(data)
end

function social_module:_handle_find_player_rsp(server_data)
  if server_data == nil then
    UIUtil.show_tips_by_text_id("SOCIAL_CAN_NOT_FOUND_PLAYER")
    return
  end
  if server_data.Retcode ~= 0 then
    if server_data.Retcode == 7002 then
      UIUtil.show_tips_by_text_id("SOCIAL_CAN_NOT_FOUND_PLAYER")
    elseif server_data.Retcode == 7064 then
      UIUtil.show_tips_by_text_id("WeiChengNianHeGui_HaoYou_2")
    elseif server_data.Retcode == 7065 then
      UIUtil.show_tips_by_text_id("WeiChengNianHeGui_HaoYou_3")
    end
    return
  end
  if server_data.PlayerInfo == nil then
    UIUtil.show_tips_by_text_id("SOCIAL_CAN_NOT_FOUND_PLAYER")
    return
  end
  self._find_player_info = self:get_player_info(server_data.PlayerInfo)
  Logger.Log("socialNet Test Server FindPlayerInfo.Uid" .. tostring(server_data.PlayerInfo.Uid) .. " self._find_player_info.uid:" .. tostring(self._find_player_info.uid))
  lua_event_module:send_event(lua_event_module.event_type.on_find_player_rsp)
  if is_null(self._find_player_info) then
    UIUtil.show_tips_by_text_id("SOCIAL_CAN_NOT_FOUND_PLAYER")
  end
end

function social_module:_handle_friend_recommend_rsp(server_data)
  if server_data.Retcode > 0 then
    local ret_str = CsUIUtil.GetEnumStr(typeof(RetCode), server_data.Retcode)
    UIUtil.show_tips_by_text_id(ret_str)
    return
  end
  self:_refresh_recommend_friends(server_data.PlayerList)
  lua_event_module:send_event(lua_event_module.event_type.on_friend_recommend_infos_update)
end

function social_module:_handle_friend_visit_notify(server_data)
  if server_data.Apply then
    lua_event_module:send_event(lua_event_module.event_type.social_apply_visite, server_data.FromUid, server_data.AvatarId, server_data.IsStartMultiWorld)
  end
  if server_data.Invite then
    lua_event_module:send_event(lua_event_module.event_type.social_invite_visite, server_data.FromUid, server_data.AvatarId)
  end
end

function social_module:_handle_player_visit_notify(server_data)
  lua_event_module:send_event(lua_event_module.event_type.social_player_visite, server_data.FromUid, server_data.FromPlayerName, server_data.AvatarId)
end

function social_module:_handle_friend_visit_result_notify(server_data)
  Logger.Log("[SocialNet] HandleFriendResultVisitNotify:" .. tostring(server_data.Apply) .. "   " .. tostring(server_data.Invite))
  local uid = server_data.TargetUid
  local nick_name = self:_get_nick_name(uid)
  if server_data.Apply == true then
    if server_data.Reject then
      UIUtil.show_tips_by_text_id("ApplyReject", nick_name)
    end
    if server_data.Timeout then
      UIUtil.show_tips_by_text_id("social_apply_timeout_faile", nick_name)
    end
  elseif server_data.Invite == true then
    if server_data.Reject then
      UIUtil.show_tips_by_text_id("InviteReject", nick_name)
    end
    if server_data.Timeout then
      UIUtil.show_tips_by_text_id("social_apply_timeout_faile", nick_name)
    end
  end
end

function social_module:_get_nick_name(uid)
  local friend_info = social_module:get_friend_info_by_uid(uid)
  local passer_info = CsSocialModuleUtil.GetPasserByBriefInfoByUid(uid)
  local star_friend_info = CsFriendPlanetManagerUtil.GetSocialPlayerInfo(uid)
  if not_null(friend_info) then
    return friend_info:get_nick_name_with_remark_name()
  elseif not_null(passer_info) then
    return passer_info.Nickname
  elseif not_null(star_friend_info) then
    return star_friend_info.Nickname
  else
    local guid = EntityUtil.get_player_entity_guid_by_uid(uid)
    if EntityUtil.is_valid(guid) then
      return EntityUtil.get_display_name_by_guid(guid)
    end
  end
  return ""
end

function social_module:_handle_friend_operate_rsp(server_data)
  if server_data.Retcode == RetCode.RetFriendBestieRemoveInCd and not_null(server_data.Req) and server_data.Req.RelationChange == FriendRelationChangeType.FriendRelationBestApply then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_RITUAL_CD_WARNING")
    lua_event_module:send_event(lua_event_module.event_type.bestie_relation_reject, {
      uid = server_data.Req.TargetUid
    })
    return
  end
  if not_null(server_data.Req) and (server_data.Retcode == RetCode.RetTeleportOutWhenInBestieRitual or server_data.Retcode == RetCode.RetBestieRitualSelfAlreadyInRitual or server_data.Retcode == RetCode.RetBestieRitualTargetAlreadyInRitual) and not server_data.Req.ApplyToVisit and not server_data.Req.InviteToVisit and not server_data.Req.AcceptVisitApply and not server_data.Req.RejectVisitApply and not server_data.Req.AcceptVisitInvite and not server_data.Req.RejectVisitInvite then
    local target_uid = server_data.Req.TargetUid
    local relation_change = server_data.Req.RelationChange
    if relation_change == FriendRelationChangeType.FriendRelationBestApply then
      UIUtil.show_tips_by_text_id("BEST_FRIEND_RITUAL_JOIN_BLOCKED")
      lua_event_module:send_event(lua_event_module.event_type.bestie_relation_reject, {uid = target_uid})
      return
    elseif relation_change == FriendRelationChangeType.FriendRelationBestAccept then
      UIUtil.show_tips_by_text_id("BEST_FRIEND_RITUAL_JOIN_BLOCKED")
      social_module:_send_friend_relation_change_req(target_uid, FriendRelationChangeType.FriendRelationBestRejectByBusy)
      return
    end
  end
  if server_data.Retcode == 9255 then
    UIUtil.show_tips_by_text_id("Visit_full")
  end
  if server_data.Retcode == 9259 then
    UIUtil.show_tips_by_text_id("Visit_full_host")
  end
end

function social_module:_handle_player_info_change_notify(server_data)
  if is_null(server_data) or is_null(server_data.PlayerInfo) then
    return
  end
  local uid = server_data.Uid
  local new_player_info = server_data.PlayerInfo
  local friend_data = social_module:get_friend_info_by_uid(uid)
  if friend_data then
    friend_data:update_player_info(new_player_info)
  end
  self._friend_info_update = true
  lua_event_module:send_event(lua_event_module.event_type.on_friend_infos_update)
end

function social_module:handle_friend_relation_notify(server_data)
  local uid = server_data.TargetUid
  local friend_data = social_module:get_friend_info_by_uid(uid)
  if not friend_data or not friend_data.friend then
    return
  end
  local pre_relation = friend_data.friend
  local new_relation = server_data.Relation
  if new_relation.Intimacy > friend_data:get_intimacy() then
  end
  local pre_moonlet_count = pre_relation.Moonlets.Count
  local new_moonlet_count = new_relation.Moonlets.Count
  local has_new_moonlet = pre_moonlet_count < new_moonlet_count
  local pre_is_bestie = friend_data:is_best_friend()
  local cur_is_bestie = not is_null(new_relation.Best)
  if not cur_is_bestie or not pre_is_bestie then
  end
  if pre_is_bestie and not cur_is_bestie and star_friend_social_module.cur_friend_uid == uid then
    star_friend_social_module:create_moonlets_on_planet(uid)
  end
  local pre_moment = friend_data:get_bestie_brief_moment_list()
  local cur_moment = not_null(new_relation.Best) and new_relation.Best.BriefMomentList
  if cur_moment and cur_moment.Count > (pre_moment and pre_moment.Count or 0) then
    local pre_ids = {}
    if pre_moment then
      for i = 0, pre_moment.Count - 1 do
        pre_ids[pre_moment[i].MomentId] = true
      end
    end
    for i = 0, cur_moment.Count - 1 do
      local moment = cur_moment[i]
      if not pre_ids[moment.MomentId] then
        red_point_module:record_with_two_ids(red_point_module.red_point_type.bestie_new_moment_unlock, uid, moment.MomentId)
      end
    end
  end
  friend_data:update_friend_relation(new_relation)
  lua_event_module:send_event(lua_event_module.event_type.friend_relation_change_refresh)
  if has_new_moonlet then
    EventCenter.Broadcast(EventID.FriendNewMoonletCreate, {uid = uid, level = new_moonlet_count})
  end
end

function social_module:get_bestie_friend_count()
end

function social_module:handle_friend_forward_notify(notify)
  local from_uid = notify.FromUid
  local req = notify.Req
  local req_type = req.RelationChange
  if req_type == FriendRelationChangeType.FriendRelationBestApply then
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.bestie_request_tip, {uid = from_uid})
  elseif req_type == FriendRelationChangeType.FriendRelationBestCancel then
    lua_event_module:send_event(lua_event_module.event_type.bestie_relation_apply_cancel, {uid = from_uid})
  elseif req_type == FriendRelationChangeType.FriendRelationBestReject then
    lua_event_module:send_event(lua_event_module.event_type.bestie_relation_reject, {uid = from_uid})
  elseif req_type == FriendRelationChangeType.FriendRelationBestAccept then
    lua_event_module:send_event(lua_event_module.event_type.bestie_relation_receive, {uid = from_uid})
  elseif req_type == FriendRelationChangeType.FriendRelationBestFinish then
  elseif req_type == FriendRelationChangeType.FriendRelationBestRemove then
  elseif req_type == FriendRelationChangeType.FriendRelationBestRejectByBusy then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_REJECT_BY_BUSY")
    lua_event_module:send_event(lua_event_module.event_type.bestie_relation_reject, {uid = from_uid})
  elseif req_type == FriendRelationChangeType.FriendRelationBestRejectByFull then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_FAIL_GUEST_LIMIT")
    lua_event_module:send_event(lua_event_module.event_type.bestie_relation_reject, {uid = from_uid})
  end
end

function social_module:friend_add_friendship_notify(notify)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.friendship_increase_tip, {
    uid = notify.OtherUid,
    use_max_tips = self:is_starring_friend_activity_running()
  })
  lua_event_module:send_event(lua_event_module.event_type.friend_ship_add, {
    uid = notify.OtherUid
  })
end

function social_module:friend_bestie_all_moment_rsp(rsp)
  local target_uid = rsp.TargetUid
  local friend_data = social_module:get_friend_info_by_uid(target_uid)
  friend_data:sync_bestie_moment_list(rsp.MomentList)
  lua_event_module:send_event(lua_event_module.event_type.friend_bestie_all_moment_rsp, target_uid)
  star_friend_social_module:refresh_all_photo_new_state(target_uid)
end

function social_module:friend_moment_comment_change(args)
  local friend_data = social_module:get_friend_info_by_uid(args.Uid)
  if is_null(friend_data) then
    return
  end
  friend_data:update_moment_comment(args.MomentGuid, args.CommentId, args.Comment, args.ReviewStatus, args.CommentUid, args.Reason)
end

return social_module or {}
