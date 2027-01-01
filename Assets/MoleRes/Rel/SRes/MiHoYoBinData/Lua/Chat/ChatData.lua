chat_module = chat_module or {}
local TRANSLATE_INIT_IDLE = 0
local TRANSLATE_INIT_PENDING = 1
local TRANSLATE_INIT_READY = 2
local TRANSLATION_TRUNCATE_SUFFIX = "..."
local IS_EDITOR = CS.UnityEngine.Application.isEditor
local _editor_translation_override = false
local _editor_translation_override_ready = false

function chat_module:_load_editor_translation_override()
  if not IS_EDITOR then
    _editor_translation_override = false
  else
    _editor_translation_override = CS.miHoYo.HYG.ChatTranslationEditorTestSettings.instance.IsEffective == true
  end
  _editor_translation_override_ready = true
end

function chat_module:refresh_editor_translation_override()
  _editor_translation_override_ready = false
  self:_load_editor_translation_override()
  self:_sync_auto_translate_state()
end

function chat_module:is_translation_available()
  if not CsGameManagerUtil.gameConfig:IsCN() then
    return true
  end
  if not IS_EDITOR then
    return false
  end
  if not _editor_translation_override_ready then
    self:_load_editor_translation_override()
  end
  return _editor_translation_override
end

function chat_module:init_auto_translation()
  self._is_auto_translate_ai = true
  self._is_auto_translate_player = false
  self._translate_init_state = TRANSLATE_INIT_IDLE
  self._translate_ready_callbacks = {}
  self._ai_translate_switch_reported = false
  _editor_translation_override_ready = false
  self:_sync_auto_translate_state()
end

function chat_module:is_auto_translate_ai()
  return self:is_translation_available() and self._is_auto_translate_ai == true
end

function chat_module:is_auto_translate_player()
  return self:is_translation_available() and self._is_auto_translate_player == true
end

function chat_module:_sync_auto_translate_state()
  if CsChatModuleUtil.IsNull() then
    return false
  end
  local is_available = self:is_translation_available()
  CsChatModuleUtil.IsAutoTranslate = is_available and (self._is_auto_translate_ai == true or self._is_auto_translate_player == true)
  return is_available
end

function chat_module:_set_auto_translate(field_name, is_on)
  local was_enabled = self:is_auto_translate_ai() or self:is_auto_translate_player()
  self[field_name] = is_on == true
  local is_enabled = self:is_auto_translate_ai() or self:is_auto_translate_player()
  local is_csharp_ready = self:_sync_auto_translate_state()
  if is_csharp_ready and not was_enabled and is_enabled and self._translate_init_state == TRANSLATE_INIT_READY then
    CsChatModuleUtil.SetTranslateContext(nil)
  end
end

function chat_module:set_auto_translate_ai(is_on)
  self:_set_auto_translate("_is_auto_translate_ai", is_on)
  self._ai_translate_switch_reported = true
end

function chat_module:set_auto_translate_player(is_on)
  self:_set_auto_translate("_is_auto_translate_player", is_on)
end

function chat_module:get_ai_npc_source_language()
  return self._room_npc_language or CsGameManagerUtil.gameConfig.CurServerLanguageType
end

local function _translate_regardless_of_language(npc_id)
  return npc_id == coffee_rp_module.NA_LUO_NPC_ID
end

function chat_module:should_hide_original_translation(record, translated)
  return record.senderType == 2 and _translate_regardless_of_language(record.senderUid) and translated == record.text
end

function chat_module:is_ai_text_worth_translating(npc_id)
  if _editor_translation_override or npc_id and _translate_regardless_of_language(npc_id) then
    return true
  end
  return CsLocalizationManagerUtil.GetCurLanguageType() ~= self:get_ai_npc_source_language()
end

function chat_module:should_auto_translate_record(record)
  if is_null(record) then
    return false
  end
  if record.senderType == 2 then
    return self:is_auto_translate_ai() and self:is_ai_text_worth_translating(record.senderUid) and string.is_valid(record:GetDisplayContent())
  end
  if record.senderType == 0 then
    return self:is_auto_translate_player() and record.senderUid ~= player_module:get_player_uid() and record.emojiId == 0 and record.quickTextId == 0 and string.is_valid(record:GetDisplayContent())
  end
  return false
end

function chat_module:should_auto_translate_chat_data(chat_data)
  if chat_data == nil then
    return false
  end
  if chat_data.is_npc then
    return self:is_auto_translate_ai() and self:is_ai_text_worth_translating(chat_data.from_uid) and chat_data.chat_type == self.chat_type.npc_text and string.is_valid(chat_data.content)
  end
  return self:is_auto_translate_player() and chat_data.from_uid ~= player_module:get_player_uid() and chat_data.chat_type == self.chat_type.input_text and string.is_valid(chat_data.content)
end

function chat_module:truncate_translation_text(text, ratio)
  if not string.is_valid(text) then
    return text
  end
  local limit = math.floor((tonumber(self.chat_input_max_chars) or 0) * (tonumber(ratio) or 0))
  if limit <= 0 then
    return text
  end
  local truncated = CsUIUtil.TruncateStringByCount(text, limit)
  if truncated == text then
    return text
  end
  return truncated .. TRANSLATION_TRUNCATE_SUFFIX
end

function chat_module:get_bubble_translation_display_text(text)
  return self:truncate_translation_text(text, self.bubble_translation_limit_ratio)
end

function chat_module:get_history_translation_display_text(text)
  return self:truncate_translation_text(text, self.history_translation_limit_ratio)
end

chat_module.CHAT_TRANSLATE_STATE = {
  NONE = 0,
  DOING = 1,
  DONE = 2,
  FAILED = 3
}
local PRIVATE_CHAT_TRANSLATE_SCENE = "hyg_private_chat"
local PRIVATE_CHAT_TRANSLATE_TIMEOUT = 30
local PRIVATE_CHAT_TRANSLATE_RETRY_CD = 60
local _private_translate_rounds = setmetatable({}, {__mode = "k"})

local function _translate_lang()
  return CsLocalizationManagerUtil.curLanguageStr or ""
end

local _friend_detected_source_lang = {}
local _friend_translate_on
local _friend_translate_owner = 0

local function _load_friend_translate()
  local owner = player_module:get_player_uid() or 0
  if _friend_translate_on ~= nil and _friend_translate_owner == owner then
    return _friend_translate_on
  end
  _friend_translate_owner = owner
  _friend_translate_on = {}
  local raw = CsLocalSaveDataUtil.GetString(LocalSaveID.FriendChatTranslateUidList, "")
  if string.is_valid(raw) then
    for uid_str in string.gmatch(raw, "([^,]+)") do
      local uid = tonumber(uid_str)
      if uid ~= nil and 0 < uid then
        _friend_translate_on[uid] = true
      end
    end
  end
  return _friend_translate_on
end

function chat_module:is_friend_chat_translate_on(uid)
  if (uid or 0) <= 0 then
    return false
  end
  return _load_friend_translate()[uid] == true
end

function chat_module:set_friend_chat_translate(uid, is_on)
  if (uid or 0) <= 0 then
    return
  end
  local tbl = _load_friend_translate()
  if tbl[uid] == true == (is_on == true) then
    return
  end
  tbl[uid] = is_on == true or nil
  local uid_list = {}
  for saved_uid in pairs(tbl) do
    uid_list[#uid_list + 1] = tostring(saved_uid)
  end
  CsLocalSaveDataUtil.SetString(LocalSaveID.FriendChatTranslateUidList, table.concat(uid_list, ","))
  CsLocalSaveDataUtil.SaveAll()
  self:_report_private_chat_translate_switch(uid, is_on == true)
end

function chat_module:_report_private_chat_translate_switch(uid, is_on)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.private_chat_translate_switch, "PrivateChatTranslateSwitch", {
    chat_with_uid = string.format("%d", uid),
    switch = is_on and "1" or "0",
    original_lang = _friend_detected_source_lang[uid] or "",
    to_lang = _translate_lang()
  })
end

function chat_module:should_translate_private_chat(chat_unit)
  if chat_unit == nil then
    return false
  end
  if not self:is_translation_available() then
    return false
  end
  if chat_unit.from_uid == player_module:get_player_uid() then
    return false
  end
  if chat_unit.chat_type ~= self.chat_type.input_text then
    return false
  end
  if not string.is_valid(chat_unit.content) then
    return false
  end
  return self:is_friend_chat_translate_on(chat_unit.from_uid)
end

function chat_module:get_chat_unit_translation(chat_unit)
  if not self:should_translate_private_chat(chat_unit) then
    return self.CHAT_TRANSLATE_STATE.NONE, nil
  end
  local lang = _translate_lang()
  if not string.is_valid(lang) then
    return self.CHAT_TRANSLATE_STATE.NONE, nil
  end
  if chat_unit.translate_lang ~= lang then
    return self.CHAT_TRANSLATE_STATE.DOING, nil
  end
  if chat_unit.translate_state == self.CHAT_TRANSLATE_STATE.DONE and string.is_valid(chat_unit.translate_text) then
    return self.CHAT_TRANSLATE_STATE.DONE, chat_unit.translate_text
  end
  if chat_unit.translate_state == self.CHAT_TRANSLATE_STATE.FAILED then
    return self.CHAT_TRANSLATE_STATE.FAILED, nil
  end
  return self.CHAT_TRANSLATE_STATE.DOING, nil
end

function chat_module:_finish_chat_unit_translation(chat_unit, round, translated)
  if _private_translate_rounds[chat_unit] ~= round then
    return
  end
  _private_translate_rounds[chat_unit] = nil
  if _translate_lang() ~= round.lang then
    if chat_unit.translate_lang == round.lang then
      chat_unit.translate_lang = nil
      chat_unit.translate_state = nil
      chat_unit.translate_text = nil
    end
  elseif translated ~= nil then
    chat_unit.translate_text = translated
    chat_unit.translate_state = self.CHAT_TRANSLATE_STATE.DONE
  else
    chat_unit.translate_text = nil
    chat_unit.translate_state = self.CHAT_TRANSLATE_STATE.FAILED
    chat_unit.translate_retry_at = Time.realtimeSinceStartup + PRIVATE_CHAT_TRANSLATE_RETRY_CD
  end
  for _, callback in ipairs(round.callbacks) do
    callback(chat_unit)
  end
end

function chat_module:request_chat_unit_translation(chat_unit, callback)
  if not self:should_translate_private_chat(chat_unit) then
    return
  end
  local lang = _translate_lang()
  if not string.is_valid(lang) then
    return
  end
  local round = _private_translate_rounds[chat_unit]
  if round ~= nil then
    if Time.realtimeSinceStartup <= round.deadline then
      if callback ~= nil and not table.contains(round.callbacks, callback) then
        table.insert(round.callbacks, callback)
      end
      return
    end
    _private_translate_rounds[chat_unit] = nil
  end
  if chat_unit.translate_lang == lang then
    if chat_unit.translate_state == self.CHAT_TRANSLATE_STATE.DONE then
      return
    end
    if chat_unit.translate_state == self.CHAT_TRANSLATE_STATE.FAILED and Time.realtimeSinceStartup < (chat_unit.translate_retry_at or 0) then
      return
    end
  end
  local text = chat_unit.content
  chat_unit.translate_lang = lang
  chat_unit.translate_text = nil
  chat_unit.translate_state = self.CHAT_TRANSLATE_STATE.DOING
  round = {
    lang = lang,
    deadline = Time.realtimeSinceStartup + PRIVATE_CHAT_TRANSLATE_TIMEOUT,
    callbacks = callback ~= nil and {callback} or {}
  }
  _private_translate_rounds[chat_unit] = round
  self:ensure_translate_ready(function(success)
    if not success then
      self:_finish_chat_unit_translation(chat_unit, round, nil)
      return
    end
    CsChatModuleUtil.RequestTranslateText(text, "", lang, PRIVATE_CHAT_TRANSLATE_SCENE, false, true, function(result)
      local ok = result ~= nil and result.Success == true
      local translated = ok and string.is_valid(result.TranslatedText) and result.TranslatedText or nil
      if ok and string.is_valid(result.DetectedSourceLanguage) then
        _friend_detected_source_lang[chat_unit.from_uid] = result.DetectedSourceLanguage
      end
      self:_finish_chat_unit_translation(chat_unit, round, translated)
    end)
  end)
end

function chat_module:is_chat_record_matching(record, chat_data)
  if is_null(record) or chat_data == nil then
    return false
  end
  local sender_type = chat_data.is_npc and 2 or 0
  local record_content = chat_data.record_content or chat_data.content
  if record.senderUid ~= chat_data.from_uid or record.senderType ~= sender_type or record:GetDisplayContent() ~= record_content then
    return false
  end
  return true
end

function chat_module:_finish_translate_init(success, msg)
  self._translate_init_state = success and TRANSLATE_INIT_READY or TRANSLATE_INIT_IDLE
  if success then
    self:_report_ai_translate_auto_on()
  end
  local callbacks = self._translate_ready_callbacks or {}
  self._translate_ready_callbacks = {}
  for _, callback in ipairs(callbacks) do
    callback(success, msg)
  end
end

function chat_module:_report_ai_translate_auto_on()
  if self._ai_translate_switch_reported then
    return
  end
  if not self:is_auto_translate_ai() or not self:is_ai_text_worth_translating() then
    return
  end
  self._ai_translate_switch_reported = true
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.public_chat_ai_translate_switch, "PublicChatAiTranslateSwitch", {switch = "1"})
end

function chat_module:ensure_translate_ready(callback)
  if not_null(callback) then
    table.insert(self._translate_ready_callbacks, callback)
  end
  if not self:is_translation_available() then
    self:_sync_auto_translate_state()
    self:_finish_translate_init(false, "Translation is disabled in CN")
    return
  end
  if CsChatModuleUtil.IsNull() then
    self:_finish_translate_init(false, "ChatModule is not initialized")
    return
  end
  self:_sync_auto_translate_state()
  if self._translate_init_state == TRANSLATE_INIT_READY and CsChatModuleUtil.IsTranslateInitialized then
    self:_finish_translate_init(true, "")
    return
  end
  if self._translate_init_state == TRANSLATE_INIT_PENDING then
    return
  end
  self._translate_init_state = TRANSLATE_INIT_PENDING
  if CsChatModuleUtil.IsTranslateInitialized then
    CsChatModuleUtil.SetTranslateContext(nil)
    self:_finish_translate_init(true, "")
    return
  end
  CsChatModuleUtil.InitTranslateModule(function(success, msg)
    if success then
      CsChatModuleUtil.SetTranslateContext(nil)
    end
    self:_finish_translate_init(success, msg)
  end)
end

function chat_module:get_read_sequence(uid)
  if is_null(self._read_sequence_tbl[uid]) then
    return 0
  end
  return self._read_sequence_tbl[uid]
end

function chat_module:get_chat_list(uid)
  if uid == 0 then
    local owner_uid = player_module:get_scene_owner_uid()
    if owner_uid <= 0 then
      owner_uid = level_module:get_cur_scene_id()
    end
    uid = owner_uid + chat_module.public_chat_value
    return self._public_chat_tbl[uid] or {}
  end
  if is_null(self._chat_tbl[uid]) then
    return nil
  end
  return self._chat_tbl[uid]
end

function chat_module:_set_last_update_reason(uid, reason)
  self._last_update_reason = self._last_update_reason or {}
  self._last_update_reason[uid] = reason
end

function chat_module:consume_last_update_reason(uid)
  local tbl = self._last_update_reason
  if not tbl then
    return nil
  end
  local r = tbl[uid]
  if r then
    tbl[uid] = nil
  end
  return r
end

function chat_module:get_all_npc_chat_by_id(npc_id)
  if npc_id == nil or npc_id <= 0 or self._tbl_all_npc_chat == nil or self._tbl_all_npc_chat[npc_id] == nil then
    return {}
  end
  return self._tbl_all_npc_chat[npc_id]
end

function chat_module:get_one_npc_chat_by_index(npc_id, index)
  local tbl_data = chat_module:get_all_npc_chat_by_id(npc_id)
  return tbl_data[index]
end

function chat_module:check_npc_chat_num_by_id(npc_id)
  if #self._tbl_all_npc_chat[npc_id] >= chat_module.npc_chat_data_max_num then
    table.remove(self._tbl_all_npc_chat[npc_id], 1)
    local rem_data = self._tbl_all_npc_chat[npc_id][1]
    local rem_guid = rem_data.guid
    chat_module:_remove_npc_chat_call_back_by_guid(rem_guid)
    table.remove(self._tbl_all_npc_chat[npc_id], 1)
  end
end

function chat_module:_remove_npc_chat_call_back_by_guid(rem_guid)
  if rem_guid and self._tbl_all_npc_chat_call_back_guid[rem_guid] then
    CsNLPModuleUtil.ClearCb(rem_guid)
    self._tbl_all_npc_chat_call_back_guid[rem_guid] = nil
  end
end

function chat_module:_get_chat_uint_data(data, is_public)
  local content = ""
  local record_content = ""
  local chat_type = 0
  local is_npc = false
  local form_id = data.FromUid
  local name = ""
  local chat_state = 0
  if not is_null(data.PlayerContent) or not is_null(data.NpcContent) then
    is_npc = is_null(data.PlayerContent)
    local content_data
    if is_npc then
      content_data = data.NpcContent
      if string.is_valid(content_data.NpcText) then
        record_content = content_data.NpcText
        content = string.gsub(record_content, "{WorldOwnerName}", player_module:get_player_name())
        form_id = content_data.NpcId
        chat_type = chat_module.chat_type.npc_text
        local npc_cfg = npc_module:get_npc_cfg(form_id)
        if npc_cfg then
          name = npc_cfg.name
        end
      end
    else
      content_data = data.PlayerContent
      chat_state = data.SenderStatus
      name = EntityUtil.get_player_name_by_player_uid(form_id)
      if string.is_valid(content_data.InputText) then
        record_content = content_data.InputText
        content = record_content
        chat_type = chat_module.chat_type.input_text
      elseif 0 < content_data.EmojiId then
        content = content_data.EmojiId
        chat_type = chat_module.chat_type.emoji_id
      elseif 0 < content_data.QuickTextId then
        local quick_chat_cfg = chat_module:get_def_chat_cfg_by_id(content_data.QuickTextId)
        if quick_chat_cfg ~= nil then
          content = quick_chat_cfg.content
        else
          content = "quick text error! id = " .. content_data.QuickTextId
        end
        chat_type = chat_module.chat_type.quick_text_id
      elseif content_data.SpecialHint == ChatSpecialHintType.ChatSpecialHintStartInput then
        chat_type = chat_module.chat_type.public_start_input
      elseif content_data.SpecialHint == ChatSpecialHintType.ChatSpecialHintEndInput then
        chat_type = chat_module.chat_type.public_end_input
      end
    end
  end
  local ret_data = {
    time = data.Time,
    from_uid = form_id,
    sequence = data.Sequence,
    content = content,
    record_content = record_content,
    chat_type = chat_type,
    is_public = is_public,
    is_npc = is_npc,
    name = name,
    chat_state = chat_state
  }
  return ret_data
end

function chat_module:_parse_gift_record(server_record)
  if is_null(server_record) then
    return nil
  end
  local gift_id = server_record.GiftId or 0
  if gift_id <= 0 then
    return nil
  end
  local msg_type = server_record.MsgType
  if msg_type == chat_module.gift_msg_type.none then
    msg_type = chat_module.gift_msg_type.sent
  end
  local item_id = 0
  local item_num = 0
  local item_list = server_record.ItemList
  if not is_null(item_list) and 0 < item_list.Count then
    local first_item = item_list[0]
    item_id = first_item.ConFigID
    item_num = first_item.Count
  end
  return {
    gift_id = gift_id,
    sequence = server_record.Sequence,
    social_gift_type = server_record.SocialGiftType,
    msg_type = msg_type,
    chat_type = chat_module.GIFT_MSG_TYPE_TO_CHAT_TYPE[msg_type] or chat_module.chat_type.social_gift_sent,
    item_id = item_id,
    item_num = item_num,
    send_time = server_record.SendTime
  }
end

function chat_module:_store_gift_record(uid, record)
  if record == nil then
    return
  end
  self._gift_record_tbl[uid] = self._gift_record_tbl[uid] or {}
  self._gift_record_tbl[uid][record.sequence] = record
  if (record.send_time or 0) <= 0 or CsSocialModuleUtil.GetSocialGiftSendTime(record.gift_id) ~= record.send_time then
    return
  end
  local msg_type = record.msg_type
  if chat_module.GIFT_MSG_TYPE_MEANS_CLAIMED[msg_type] then
    CsSocialModuleUtil.MarkSocialGiftClaimed(record.gift_id)
    return
  end
  local removed_reason = chat_module.GIFT_MSG_TYPE_TO_REMOVED_REASON[msg_type]
  if removed_reason ~= nil then
    CsSocialModuleUtil.MarkSocialGiftRemoved(record.gift_id, removed_reason)
  end
end

function chat_module:merge_gift_records(uid, server_records)
  if uid == nil then
    return
  end
  self._gift_record_tbl[uid] = self._gift_record_tbl[uid] or {}
  if is_null(server_records) then
    return
  end
  for _, server_record in ipairs(array_to_table(server_records)) do
    self:_store_gift_record(uid, self:_parse_gift_record(server_record))
  end
end

function chat_module:add_gift_record(uid, server_record)
  if uid == nil then
    return
  end
  self:_store_gift_record(uid, self:_parse_gift_record(server_record))
end

function chat_module:get_gift_record(uid, sequence)
  local records = self._gift_record_tbl[uid]
  if records == nil or sequence == nil then
    return nil
  end
  return records[sequence]
end

function chat_module:remove_gift_records(uid)
  self._gift_record_tbl[uid] = nil
end

function chat_module:_mark_history_exhausted(uid, chat_list, from_sequence)
  local count = chat_list and #chat_list or 0
  if count <= 0 then
    self._history_exhausted_tbl[uid] = true
    return
  end
  if (from_sequence or 0) <= 0 then
    return
  end
  local min_sequence = chat_list[1].sequence
  for i = 2, count do
    if min_sequence > chat_list[i].sequence then
      min_sequence = chat_list[i].sequence
    end
  end
  if from_sequence < min_sequence then
    self._history_exhausted_tbl[uid] = true
  end
end

function chat_module:is_history_exhausted(uid)
  return self._history_exhausted_tbl[uid] == true
end

function chat_module:clear_history_exhausted(uid)
  self._history_exhausted_tbl[uid] = nil
end

function chat_module:gift_is_claimable_by_id(gift_id, sender_uid, send_time)
  if (gift_id or 0) <= 0 or (sender_uid or 0) <= 0 then
    return false
  end
  if CsSocialModuleUtil.GetSocialGiftSenderUid(gift_id) ~= sender_uid then
    return false
  end
  if CsSocialModuleUtil.GetSocialGiftSendTime(gift_id) ~= (send_time or 0) then
    return false
  end
  return CsSocialModuleUtil.GetSocialGiftState(gift_id) == chat_module.SOCIAL_GIFT_STATE.PENDING
end

function chat_module:get_unloaded_claimable_gift_sequence(uid, min_displayed_sequence)
  local records = self._gift_record_tbl[uid]
  if records == nil or min_displayed_sequence == nil then
    return nil
  end
  local target
  for sequence, record in pairs(records) do
    if sequence < min_displayed_sequence and (target == nil or sequence > target) and self:gift_is_claimable_by_id(record.gift_id, uid, record.send_time) then
      target = sequence
    end
  end
  return target
end

function chat_module:build_chat_display_list(uid, chat_list)
  if chat_list == nil then
    return {}
  end
  local display_list = {}
  for _, chat_unit in ipairs(chat_list) do
    local record = chat_module:get_gift_record(uid, chat_unit.sequence)
    if record ~= nil then
      chat_unit.gift = record
      chat_unit.chat_type = record.chat_type
    elseif chat_unit.gift ~= nil then
      chat_unit.gift = nil
      chat_unit.chat_type = 0
    end
    if chat_unit.chat_type ~= 0 then
      table.insert(display_list, chat_unit)
    end
  end
  if self:is_history_exhausted(uid) then
    local min_sequence = display_list[1] and display_list[1].sequence or nil
    local pruned_units = self:_build_pruned_gift_chat_units(uid, min_sequence)
    for i = #pruned_units, 1, -1 do
      table.insert(display_list, 1, pruned_units[i])
    end
  end
  return display_list
end

function chat_module:_build_pruned_gift_chat_units(uid, min_loaded_sequence)
  local result = {}
  local records = self._gift_record_tbl[uid]
  if records == nil then
    return result
  end
  for sequence, record in pairs(records) do
    if (min_loaded_sequence == nil or sequence < min_loaded_sequence) and self:gift_is_claimable_by_id(record.gift_id, uid, record.send_time) then
      table.insert(result, {
        time = record.send_time,
        from_uid = uid,
        sequence = sequence,
        content = "",
        chat_type = record.chat_type,
        is_public = false,
        is_npc = false,
        name = "",
        chat_state = 0,
        is_virtual = true,
        gift = record
      })
    end
  end
  table.sort(result, function(a, b)
    return a.sequence < b.sequence
  end)
  return result
end

function chat_module:get_cur_chat_uid()
  return self._cur_chat_uid or -1
end

function chat_module:set_cur_chat_uid(chat_uid)
  self._cur_chat_uid = chat_uid or -1
end

function chat_module:close_public_chat_cache()
  self._public_chat_tbl = {}
end

function chat_module:get_chat_record_count()
  return CsChatModuleUtil.GetChatRecordCount()
end

function chat_module:GetAllChatRecords()
  local records = list_to_table(CsChatModuleUtil.GetAllChatRecords()) or {}
  return records
end

function chat_module:open_history_chat()
  if rabbit_tabletop_module:is_in_game() then
    UIManagerInstance:open("UI/ChatMain/HistoryChatDialog")
  else
    UIManagerInstance:open("UI/ChatMain/HistoryChatPage")
  end
end

function chat_module:close_history_chat()
  local page = UIManagerInstance:is_show("UI/ChatMain/HistoryChatPage")
  if page then
    page:close_self()
    return
  end
  local dialog = UIManagerInstance:is_show("UI/ChatMain/HistoryChatDialog")
  if dialog then
    dialog:close_self()
  end
end

local _npc_bubble_decor_cfg_cache = {}

function chat_module:get_npc_bubble_decor_cfg_by_id(config_id)
  if config_id == nil or config_id <= 0 then
    return nil
  end
  local cached = _npc_bubble_decor_cfg_cache[config_id]
  if cached ~= nil then
    if cached == false then
      return nil
    end
    return cached
  end
  local cfg = ExcelDataUtil.get_value(typeof(BNPCBubbleDecorCfg), config_id)
  _npc_bubble_decor_cfg_cache[config_id] = cfg or false
  return cfg
end

return chat_module
