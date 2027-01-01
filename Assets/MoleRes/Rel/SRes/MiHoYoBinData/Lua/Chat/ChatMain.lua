chat_module = chat_module or {}
local ROOM_NPC_LANGUAGE_EVENT = 9552

function chat_module:add_event()
  chat_module:remove_event()
  self._events = {}
  self._events[EventID.OnChatRecordChanged] = pack(self, chat_module._on_chat_record_changed)
  self._events[EventID.OnChannelChatNotify] = pack(self, chat_module._on_channel_chat_notify)
  self._events[ROOM_NPC_LANGUAGE_EVENT] = function(language)
    self._room_npc_language = language
  end
  self._events[EventID.LuaPlayerEnterWorld] = pack(self, chat_module._on_player_enter_world)
  self._events[EventID.LuaPlayerLeaveWorld] = pack(self, chat_module._on_player_leave_world)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function chat_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function chat_module:_on_chat_record_changed(record)
  self._latest_channel_chat_record = record
end

function chat_module:_on_player_enter_world(data)
  chat_module:_enqueue_player_world_hint(chat_module.chat_type.player_enter_world, data)
end

function chat_module:_on_player_leave_world(data)
  chat_module:_enqueue_player_world_hint(chat_module.chat_type.player_leave_world, data)
end

function chat_module:_should_show_player_world_hint()
  return CsGameplayUtilitiesPlayerUtil.IsLocalPlayerWorldOwner()
end

function chat_module:_enqueue_player_world_hint(chat_type, data)
  if is_null(data) then
    return
  end
  local uid = data.value1 or 0
  if uid == 0 or uid == player_module:get_player_uid() then
    return
  end
  if not chat_module:_should_show_player_world_hint() then
    return
  end
  local name = data.value2
  if not string.is_valid(name) then
    name = CsUIUtil.GetPlayerNameByPlayerUid(uid)
  end
  if not string.is_valid(name) then
    return
  end
  local avatar_id = chat_module:_resolve_sys_hint_avatar_id(uid, data.value3)
  if self._sys_hint_queue == nil then
    self._sys_hint_queue = {}
  end
  table.insert(self._sys_hint_queue, {
    chat_type = chat_type,
    name = name,
    uid = uid,
    avatar_id = avatar_id
  })
  chat_module:check_sys_hint_queue()
end

function chat_module:_resolve_sys_hint_avatar_id(uid, notify_avatar_id)
  if (uid or 0) == 0 then
    return notify_avatar_id or 0
  end
  local avatar_id = notify_avatar_id or 0
  if avatar_id == 0 then
    local friend_info = social_module:get_friend_info_by_uid(uid)
    if friend_info ~= nil and 0 < (friend_info.avatar_id or 0) then
      avatar_id = friend_info.avatar_id
    elseif CsSocialModuleUtil.IsPasserbyFriend(uid) then
      local passerby_info = CsSocialModuleUtil.GetPasserByBriefInfoByUid(uid)
      if not is_null(passerby_info) then
        avatar_id = passerby_info.AvatarId or 0
      end
    end
  end
  if avatar_id == 0 then
    local sync_data = CsSocialModuleUtil.GetPlayerSyncDataByUid(uid)
    if not is_null(sync_data) and not is_null(sync_data.AvatarInfo) then
      avatar_id = sync_data.AvatarInfo.AvatarId or 0
    end
  end
  self._sys_hint_avatar_cache = self._sys_hint_avatar_cache or {}
  if 0 < avatar_id then
    self._sys_hint_avatar_cache[uid] = avatar_id
  else
    avatar_id = self._sys_hint_avatar_cache[uid] or 0
  end
  return avatar_id
end

function chat_module:_on_channel_chat_notify(notify)
  local chat_record = self._latest_channel_chat_record
  self._latest_channel_chat_record = nil
  if not is_null(notify.Channel) and not is_null(notify.Channel.System) then
    return
  end
  if not is_null(notify.ChatUnit.SystemHint) then
    return
  end
  local uid = 0
  if not is_null(notify.Channel.PublicScene) then
    uid = notify.Channel.PublicScene.SceneId + chat_module.public_chat_value
  elseif not is_null(notify.Channel.World) then
    uid = notify.Channel.World.OwnerUid + chat_module.public_chat_value
  end
  if self._public_chat_tbl[uid] == nil then
    self._public_chat_tbl[uid] = {}
  end
  local data = chat_module:_get_chat_uint_data(notify.ChatUnit, true)
  local matched_chat_record = chat_module:is_chat_record_matching(chat_record, data) and chat_record or nil
  if data.chat_type ~= chat_module.chat_type.public_end_input and data.chat_type ~= chat_module.chat_type.public_start_input then
    table.insert(self._public_chat_tbl[uid], data)
    if #self._public_chat_tbl[uid] > chat_module.chat_data_max_num then
      table.remove(self._public_chat_tbl[uid], 1)
    end
  end
  lua_event_module:send_event(lua_event_module.event_type.on_public_chat_ntf, data, matched_chat_record)
end

function chat_module:remove_chat_cache(uid)
  if self._chat_tbl[uid] then
    self._chat_tbl[uid] = nil
  end
  chat_module:remove_gift_records(uid)
  chat_module:clear_history_exhausted(uid)
end

function chat_module:clear_private_chat()
  for uid, _ in pairs(self._chat_tbl) do
    if is_null(social_module:get_friend_info_by_uid(uid)) then
      self:remove_chat_cache(uid)
    end
  end
end

function chat_module:is_personal_chat_message_enabled()
  return CsChatModuleUtil.CanSendChat()
end

function chat_module:is_friend_chat_message_enabled(uid)
  if uid == nil or uid <= 0 then
    return true
  end
  local friend_data = social_module:get_friend_info_by_uid(uid)
  if not is_null(friend_data) and friend_data.chat_permission == ChatPermissionType.Forbid then
    return false
  end
  return true
end

function chat_module:_on_set_loading_state(state)
  if state then
    chat_module:close_public_chat_cache()
  elseif player_module:get_player_count() > 1 then
    if self._sys_hint_queue == nil then
      return
    end
    chat_module:check_sys_hint_queue()
  else
    self._sys_hint_queue = nil
  end
end

function chat_module:send_npc_chat(npc_id, chat_str)
  if self._tbl_all_npc_chat == nil then
    self._tbl_all_npc_chat = {}
  end
  if self._tbl_all_npc_chat[npc_id] == nil then
    self._tbl_all_npc_chat[npc_id] = {}
  end
  chat_module:check_npc_chat_num_by_id(npc_id)
  local send_data = {is_player = true, chat_str = chat_str}
  local reply_data = {
    is_reply_late = false,
    is_player = false,
    chat_str = nil,
    guid = 0
  }
  table.insert(self._tbl_all_npc_chat[npc_id], send_data)
  table.insert(self._tbl_all_npc_chat[npc_id], reply_data)
  local index = #self._tbl_all_npc_chat[npc_id]
  local guid = CsNLPModuleUtil.GetNLPResult(chat_str, chat_module.npc_chat_time_out, function(nlp_data)
    chat_module:_npc_chat_reply(npc_id, index, nlp_data)
  end)
  reply_data.guid = guid
  self._tbl_all_npc_chat_call_back_guid[guid] = 1
end

function chat_module:_npc_chat_reply(npc_id, index, nlp_data)
  local chat_data = chat_module:get_one_npc_chat_by_index(npc_id, index)
  if chat_data == nil then
    return
  end
  local guid = chat_data.guid
  self._tbl_all_npc_chat_call_back_guid[guid] = nil
  chat_data.is_reply_late = true
  if not is_null(nlp_data) then
    chat_data.chat_str = nlp_data.result
  else
    chat_data.chat_str = UIUtil.get_text_by_id("OnlineTalkTips1")
  end
  lua_event_module:send_event(lua_event_module.event_type.on_npc_chat_reply)
end

function chat_module:on_sys_hint_tip_closed()
  self._is_show_sys_tips = false
  chat_module:check_sys_hint_queue()
end

function chat_module:check_sys_hint_queue()
  if not self._sys_hint_queue or #self._sys_hint_queue <= 0 then
    self._is_show_sys_tips = false
    return
  end
  if self._is_show_sys_tips then
    return
  end
  self._is_show_sys_tips = true
  local sys_hint = self._sys_hint_queue[#self._sys_hint_queue]
  table.remove(self._sys_hint_queue, #self._sys_hint_queue)
  if chat_module:chat_is_enter_world(sys_hint) then
    chat_module:show_player_arrived_tips(sys_hint)
  elseif chat_module:chat_is_exit_world(sys_hint) then
    chat_module:show_player_leave_tips(sys_hint)
  end
end

function chat_module:chat_is_emoji(chat)
  if chat then
    return chat.chat_type == chat_module.chat_type.emoji_id
  end
  return false
end

function chat_module:record_is_emoji(record)
  if is_null(record) then
    return false
  end
  return 0 < (record.emojiId or 0)
end

function chat_module:chat_is_input_txt(chat)
  if chat then
    return chat.chat_type == chat_module.chat_type.input_text
  end
  return false
end

function chat_module:chat_is_quick_txt(chat)
  if chat then
    return chat.chat_type == chat_module.chat_type.quick_text_id
  end
  return false
end

function chat_module:chat_is_enter_world(chat)
  if chat then
    return chat.chat_type == chat_module.chat_type.player_enter_world
  end
  return false
end

function chat_module:chat_is_exit_world(chat)
  if chat then
    return chat.chat_type == chat_module.chat_type.player_leave_world
  end
  return false
end

function chat_module:chat_is_start_input(chat)
  if chat then
    return chat.chat_type == chat_module.chat_type.public_start_input
  end
  return false
end

function chat_module:chat_is_end_input(chat)
  if chat then
    return chat.chat_type == chat_module.chat_type.public_end_input
  end
  return false
end

function chat_module:chat_is_npc_txt(chat)
  if chat then
    return chat.chat_type == chat_module.chat_type.npc_text
  end
  return false
end

function chat_module:chat_is_social_gift(chat)
  if chat then
    return chat.chat_type == chat_module.chat_type.social_gift_sent or chat.chat_type == chat_module.chat_type.social_gift_claim
  end
  return false
end

function chat_module:chat_gift_is_receiver(chat)
  if not self:chat_is_social_gift(chat) then
    return false
  end
  local self_uid = player_module:get_player_uid()
  if chat.chat_type == chat_module.chat_type.social_gift_claim then
    return chat.from_uid == self_uid
  end
  return chat.from_uid ~= self_uid
end

function chat_module:gift_display_state(gift_id, is_receiver, msg_type, send_time)
  if (gift_id or 0) <= 0 then
    return chat_module.SOCIAL_GIFT_STATE.NONE
  end
  if is_receiver and 0 < (send_time or 0) and CsSocialModuleUtil.GetSocialGiftSendTime(gift_id) == send_time then
    return CsSocialModuleUtil.GetSocialGiftState(gift_id)
  end
  return chat_module.GIFT_MSG_TYPE_TO_SOCIAL_GIFT_STATE[msg_type] or chat_module.SOCIAL_GIFT_STATE.PENDING
end

function chat_module:chat_gift_display_state(chat)
  local gift = chat and chat.gift or nil
  if gift == nil then
    return chat_module.SOCIAL_GIFT_STATE.NONE
  end
  return self:gift_display_state(gift.gift_id, self:chat_gift_is_receiver(chat), gift.msg_type, gift.send_time)
end

function chat_module:chat_gift_is_claimable(chat)
  local gift = chat and chat.gift or nil
  if gift == nil or gift.msg_type ~= chat_module.gift_msg_type.sent then
    return false
  end
  if chat.from_uid == player_module:get_player_uid() then
    return false
  end
  return CsSocialModuleUtil.GetSocialGiftState(gift.gift_id) == chat_module.SOCIAL_GIFT_STATE.PENDING
end

return chat_module
