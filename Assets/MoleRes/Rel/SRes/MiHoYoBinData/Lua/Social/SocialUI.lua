social_module = social_module or {}

function social_module:open_friend_request_dialog()
  UIManagerInstance:open("UI/Friend/FriendRequestDialog")
end

function social_module:open_passerby_friend_find_info(tbl)
  UIManagerInstance:open("UI/Passerby/PasserbyFriendFindInfo", tbl)
end

function social_module:open_add_friend_confirm_info(uid, is_from_player_card, name)
  UIManagerInstance:open("UI/Passerby/AddFriendConfirmInfo", {
    uid = uid,
    name = name,
    is_from_player_card = is_from_player_card
  })
end

function social_module:open_passerby_friends_yoo_hoo_info(is_send, info, uid)
  UIManagerInstance:open("UI/Passerby/PasserbyFriendsYooHooInfo", {
    is_send = is_send,
    info = info,
    uid = uid
  })
end

function social_module:open_passerby_recv_signal_record_info()
  UIManagerInstance:open("UI/Passerby/PasserbyRecvSignalRecordInfo")
end

function social_module:open_friend_connect_info(uid, is_show_chat_btn)
  UIManagerInstance:open("UI/Passerby/FriendConnectInfo", {uid = uid, is_show_chat_btn = is_show_chat_btn})
end

function social_module:open_star_lv_info()
  UIManagerInstance:open("UI/Friend/StarLvInfo")
end

function social_module:close_star_lv_info()
  local info = UIManagerInstance:is_show("UI/Friend/StarLvInfo")
  if not is_null(info) then
    info:close_self()
  end
end

local star_friend_social_transition_path = "UI/Friend/StarFriendSocialTransitionPage"

function social_module:is_friend_system_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseFriendSystem)
end

function social_module:try_block_friend_system_with_tip()
  if not self:is_friend_system_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function social_module:is_friend_request_blocked()
  return self:is_friend_system_blocked() or CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseFriendRequest)
end

function social_module:try_block_friend_request_with_tip()
  if not self:is_friend_request_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function social_module:is_bestie_blocked()
  return self:is_friend_system_blocked() or CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseBestie)
end

function social_module:try_block_bestie_with_tip()
  if not self:is_bestie_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function social_module:is_bestie_comment_blocked()
  return self:is_friend_system_blocked() or CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseBestieComment)
end

function social_module:try_block_bestie_comment_with_tip()
  if not self:is_bestie_comment_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function social_module:open_star_friend_social_page(uid, view_type, sub_view_type)
  if self:try_block_friend_system_with_tip() then
    return false
  end
  star_friend_social_module:set_cur_friend_uid(uid or 0)
  UIManagerInstance:open("UI/Friend/StarFriendSocialPage", {
    view_type = view_type or social_module.open_view_type.none,
    sub_view_type = sub_view_type or social_module.open_sub_view_type.none
  })
  return true
end

function social_module:open_signal_strength_add_info(from_target, to_target, callback)
  UIManagerInstance:open("UI/Passerby/SignalStrengthAddInfo", {
    from_target = from_target,
    to_target = to_target,
    callback = callback
  })
end

return social_module
