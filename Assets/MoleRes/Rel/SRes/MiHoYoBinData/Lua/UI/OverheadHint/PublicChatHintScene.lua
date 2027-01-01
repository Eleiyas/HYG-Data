local M = G.Class("PublicChatHintScene", G.UIPanel)
local base = G.UIPanel
local chat_ui_max_distance = 8
local chat_item_cls_name = "UI/OverheadHint/ChatHintItem"
local chat_translation_wait_timeout = 15
local chat_hint_max_alive_time = 60

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/OverheadHint/PublicChatHintScene"
  self.config.type = EUIType.Scene
  self._tbl_cur_show_chat_hints = {}
  self._tbl_chat_hint_item_cache = {}
  self._tbl_cur_show_input_hints = {}
  self._tbl_input_hint_item_cache = {}
  self._last_chat_type = {}
  self._tbl_chat_hint_alive_time = {}
  self._tbl_chat_hint_owner = {}
  self._tbl_chat_hint_recycling = {}
  self._tbl_input_hint_recycling = {}
  self._pending_chat_hints = {}
  self._lifecycle_token = {is_destroyed = false}
end

function M:on_create()
  base.on_create(self)
  chat_ui_max_distance = ExcelDataUtil.get_value(typeof(BPlayerCfg), 76).value
end

function M:on_enable()
  base.on_enable(self)
  chat_module:ensure_translate_ready()
end

function M:update(deltaTime)
  if self._tbl_cur_show_chat_hints ~= nil then
    local owner_uid = player_module:get_player_uid()
    local owner_guid = player_module:get_player_guid()
    for guid, item in pairs(self._tbl_cur_show_chat_hints) do
      if not EntityUtil.is_valid(guid) or self:_is_bubble_owner_changed(guid) then
        self:_remove_hints_by_guid(guid)
      else
        item:refresh_contact(deltaTime, owner_uid, owner_guid)
        local is_remove = item:update_time(deltaTime)
        is_remove = is_remove or self:_check_chat_hint_alive_timeout(guid, deltaTime)
        if is_remove then
          self:_remove_chat_hint(guid)
        end
      end
    end
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy(...)
  if self._lifecycle_token ~= nil then
    self._lifecycle_token.is_destroyed = true
  end
  self:_clear_all_pending_chat_hints()
  self:_remove_all_chat_item()
  self:_remove_all_input_item()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_cur_chat_input_state_hide, function(chat_data)
    if is_null(chat_data) then
      return
    end
    local uid = chat_data.from_uid
    if not CsChatModuleUtil.CanReceiveChatFrom(uid) then
      return
    end
    local entity = CsSocialModuleUtil.GetPlayerSyncDataByUid(uid)
    if is_null(entity) then
      Logger.Log("Entity transform is null  guid = " .. tostring(uid))
      return
    end
    local guid = entity.Guid
    if not EntityUtil.is_valid(guid) then
      return
    end
    local is_player = EntityUtil.is_player(guid)
    if is_player and not EntityUtil.is_authority_ready(guid) then
      return
    end
    local cls
    cls = self._tbl_cur_show_input_hints[guid]
    if cls == nil then
      cls = self:_get_input_hint_item()
      self._tbl_cur_show_input_hints[guid] = cls
      overhead_hint_module:add_overhand_hint(entity, overhead_hint_module.overhead_hint_order.public_input_bubble, cls.trans, chat_ui_max_distance)
    end
    local owner_uid = player_module:get_player_uid()
    UIUtil.set_active(cls.me, owner_uid == uid)
    UIUtil.set_active(cls.other, owner_uid ~= uid)
  end)
  self:add_evt_listener(EventID.LuaHidePlayerOrNpcHint, function(guid)
    self:_remove_hints_by_guid(guid)
  end)
  self:add_evt_listener(EventID.NPCNumChange, function(entity_data)
    if not is_null(entity_data) and not entity_data.isAdd then
      self:_remove_hints_by_guid(entity_data.entity.guid)
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.set_hint_show_state, function(is_show)
    self:_set_hint_show_state(is_show)
  end)
  self:add_evt_listener(EventID.LuaOpenLoadingScene, function()
    self:_remove_all_chat_item()
    self:_remove_all_input_item()
  end)
end

function M:_get_whether_contact(chat_data)
  if chat_data and chat_data.is_npc then
    return true
  end
  local other_uid = chat_data.from_uid
  local owner_uid = player_module:get_player_uid()
  local other_entity = CsSocialModuleUtil.GetPlayerSyncDataByUid(other_uid)
  local owner_entity = CsSocialModuleUtil.GetPlayerSyncDataByUid(owner_uid)
  if is_null(other_entity) or is_null(owner_entity) then
    return false
  end
  return social_module:is_friend_and_myself(other_uid) or CsReactionModuleUtil.CanTalk(owner_entity.Guid, other_entity.Guid) or CsPlayerVisitModuleUtil.IsVisitChatPermissionAll() or CsSocialModuleUtil.IsPasserbyFriend(other_uid)
end

function M:_copy_chat_data(chat_data, content, translate_state)
  local result = {}
  for key, value in pairs(chat_data) do
    result[key] = value
  end
  result.content = content
  result.translate_state = translate_state
  return result
end

function M:_stop_pending_chat_timer(entry)
  if entry ~= nil and entry.timeout_timer ~= nil then
    CsTimerManagerUtil.StopTimer(entry.timeout_timer)
    entry.timeout_timer = nil
  end
end

function M:_clear_pending_chat_hints(guid)
  local queue = self._pending_chat_hints[guid]
  if queue ~= nil then
    for _, entry in ipairs(queue) do
      self:_stop_pending_chat_timer(entry)
    end
  end
  self._pending_chat_hints[guid] = nil
end

function M:_clear_all_pending_chat_hints()
  if self._pending_chat_hints == nil then
    return
  end
  for _, queue in pairs(self._pending_chat_hints) do
    for _, entry in ipairs(queue) do
      self:_stop_pending_chat_timer(entry)
    end
  end
  self._pending_chat_hints = {}
end

function M:_resolve_pending_chat(queue, entry, content, translate_state)
  local lifecycle_token = entry.lifecycle_token
  if lifecycle_token == nil or lifecycle_token.is_destroyed or entry.is_resolved then
    return
  end
  if self._pending_chat_hints[entry.guid] ~= queue then
    return
  end
  entry.is_resolved = true
  self:_stop_pending_chat_timer(entry)
  entry.chat_data = self:_copy_chat_data(entry.original_chat_data, content, translate_state)
  entry.is_ready = true
  self:_flush_pending_chat_hints(entry.guid)
end

function M:_flush_pending_chat_hints(guid)
  local queue = self._pending_chat_hints[guid]
  while queue ~= nil and queue[1] ~= nil and queue[1].is_ready do
    local entry = table.remove(queue, 1)
    self:_show_chat_hint(entry.chat_data, entry.uid, entry.guid)
  end
  if queue ~= nil and #queue <= 0 then
    self._pending_chat_hints[guid] = nil
  end
end

function M:_is_bubble_owner_changed(guid)
  local owner = self._tbl_chat_hint_owner[guid]
  if owner == nil then
    return false
  end
  if owner.is_npc then
    local npc_guid = GameplayUtilities_Entities.GetNpcEntityGuidByConfigId(owner.uid)
    return npc_guid ~= guid
  end
  local sync_data = CsSocialModuleUtil.GetPlayerSyncDataByUid(owner.uid)
  return is_null(sync_data) or sync_data.Guid ~= guid
end

function M:_check_chat_hint_alive_timeout(guid, deltaTime)
  local alive = (self._tbl_chat_hint_alive_time[guid] or 0) + deltaTime
  if alive < chat_hint_max_alive_time then
    self._tbl_chat_hint_alive_time[guid] = alive
    return false
  end
  self._tbl_chat_hint_alive_time[guid] = nil
  Logger.LogWarning(string.format("[PublicChatHintScene] 聊天气泡超过 %d 秒未被正常回收，已兜底强制移除。guid = %s", chat_hint_max_alive_time, tostring(guid)))
  return true
end

function M:_show_chat_hint(chat_data, uid, guid)
  if not EntityUtil.is_valid(guid) then
    return
  end
  local is_player = EntityUtil.is_player(guid)
  if is_player and not EntityUtil.is_authority_ready(guid) then
    return
  end
  local cls = self._tbl_cur_show_chat_hints[guid]
  if not cls then
    cls = self:_get_chat_hint_item()
    if not cls then
      return
    end
    self._tbl_cur_show_chat_hints[guid] = cls
    overhead_hint_module:add_overhand_hint_by_guid(guid, overhead_hint_module.overhead_hint_order.chat_bubble, cls:get_trans(), chat_ui_max_distance)
  end
  local owner_uid = player_module:get_player_uid()
  cls.is_owner = not chat_data.is_npc and owner_uid == uid
  cls:add_chat(chat_data, uid, self:_get_whether_contact(chat_data))
  Logger.LogWarning("[PublicChatHintScene] 聊天气泡添加。guid = " .. tostring(guid))
  CsOverheadHintManagerUtil.SetOverlopInfo()
  self._last_chat_type[guid] = chat_data.chat_type
  self._tbl_chat_hint_alive_time[guid] = nil
  self._tbl_chat_hint_owner[guid] = {
    is_npc = chat_data.is_npc == true,
    uid = uid
  }
end

function M:_add_chat_hint(chat_data, should_translate, chat_record)
  if not chat_data then
    return
  end
  if chat_data.chat_type ~= chat_module.chat_type.input_text and chat_data.chat_type ~= chat_module.chat_type.emoji_id and chat_data.chat_type ~= chat_module.chat_type.quick_text_id and chat_data.chat_type ~= chat_module.chat_type.npc_text then
    return
  end
  local uid = chat_data.from_uid
  if not uid then
    return
  end
  if not chat_data.is_npc and not CsChatModuleUtil.CanReceiveChatFrom(uid) then
    return
  end
  local entity
  if chat_data.is_npc then
    entity = GameplayUtilities_Entities.GetNpcByConfigId(uid)
  else
    entity = CsSocialModuleUtil.GetPlayerSyncDataByUid(uid)
  end
  if is_null(entity) then
    Logger.LogError("Entity transform is null  guid = " .. tostring(uid))
    return
  end
  local guid = entity.Guid
  self:_remove_input_hint(guid)
  if not EntityUtil.is_valid(guid) then
    return
  end
  if EntityUtil.is_player(guid) and not EntityUtil.is_authority_ready(guid) then
    return
  end
  local queue = self._pending_chat_hints[guid]
  if queue == nil then
    queue = {}
    self._pending_chat_hints[guid] = queue
  end
  local entry = {
    original_chat_data = chat_data,
    uid = uid,
    guid = guid,
    is_ready = false,
    is_resolved = false,
    lifecycle_token = self._lifecycle_token
  }
  table.insert(queue, entry)
  if should_translate ~= true then
    self:_resolve_pending_chat(queue, entry, chat_data.content, 0)
    return
  end
  if is_null(chat_record) then
    self:_resolve_pending_chat(queue, entry, chat_data.content, 0)
    return
  end
  entry.timeout_timer = CsTimerManagerUtil.StartTimer(chat_translation_wait_timeout, function()
    entry.timeout_timer = nil
    self:_resolve_pending_chat(queue, entry, chat_data.content, 0)
  end)
  local lifecycle_token = entry.lifecycle_token
  chat_module:ensure_translate_ready(function(success)
    if lifecycle_token == nil or lifecycle_token.is_destroyed then
      return
    end
    if self._pending_chat_hints[guid] ~= queue then
      return
    end
    if not success then
      self:_resolve_pending_chat(queue, entry, chat_data.content, 0)
      return
    end
    CsChatModuleUtil.RequestTranslateRecord(chat_record, LanguageType.LanguageNone, function(result)
      local translated = not is_null(result) and result.Success and result.TranslatedText or nil
      if string.is_valid(translated) and not chat_module:should_hide_original_translation(chat_record, translated) then
        self:_resolve_pending_chat(queue, entry, chat_module:get_bubble_translation_display_text(translated), 1)
      else
        self:_resolve_pending_chat(queue, entry, chat_data.content, 0)
      end
    end)
  end)
end

function M:_get_chat_hint_item()
  if #self._tbl_chat_hint_item_cache <= 0 then
    local obj = UIUtil.load_prefab_set_parent(self._item_chat_hint, self._trans_chat_parent)
    local cls = self:add_panel(chat_item_cls_name, obj.transform)
    UIUtil.set_active(obj, false)
    table.insert(self._tbl_chat_hint_item_cache, cls)
  end
  local ret_cls = self._tbl_chat_hint_item_cache[1]
  table.remove(self._tbl_chat_hint_item_cache, 1)
  return ret_cls
end

function M:_remove_hints_by_guid(guid)
  if not guid then
    return
  end
  self:_clear_pending_chat_hints(guid)
  self:_remove_chat_hint(guid)
  self:_remove_input_hint(guid)
end

function M:_remove_chat_hint(guid)
  if self._tbl_chat_hint_recycling[guid] then
    return
  end
  local cls = self._tbl_cur_show_chat_hints[guid]
  if cls == nil then
    return
  end
  Logger.LogWarning("[PublicChatHintScene] 聊天气泡移除。guid = " .. tostring(guid))
  self._tbl_cur_show_chat_hints[guid] = nil
  self._last_chat_type[guid] = nil
  self._tbl_chat_hint_alive_time[guid] = nil
  self._tbl_chat_hint_owner[guid] = nil
  self._tbl_chat_hint_recycling[guid] = true
  overhead_hint_module:remove_overhand_hint(guid, overhead_hint_module.overhead_hint_order.chat_bubble)
  cls:hide_all_item()
  table.insert(self._tbl_chat_hint_item_cache, cls)
  self._tbl_chat_hint_recycling[guid] = nil
end

function M:_remove_all_chat_item()
  local guids, clses, n = {}, {}, 0
  for guid, cls in pairs(self._tbl_cur_show_chat_hints) do
    n = n + 1
    guids[n] = guid
    clses[n] = cls
  end
  for i = 1, n do
    local guid = guids[i]
    if self._tbl_cur_show_chat_hints[guid] == clses[i] then
      self:_remove_chat_hint(guid)
    end
  end
  self:_clear_all_pending_chat_hints()
end

function M:_add_input_hint(chat_data)
  if is_null(chat_data) then
    return
  end
  local uid = chat_data.from_uid
  if not CsChatModuleUtil.CanReceiveChatFrom(uid) then
    return
  end
  local entity = CsSocialModuleUtil.GetPlayerSyncDataByUid(uid)
  if is_null(entity) then
    Logger.LogError("Entity transform is null  guid = " .. tostring(uid))
    return
  end
  local guid = entity.Guid
  if not EntityUtil.is_valid(guid) then
    return
  end
  local is_player = EntityUtil.is_player(guid)
  if is_player and not EntityUtil.is_authority_ready(guid) then
    return
  end
  local cls
  if self._tbl_cur_show_chat_hints[guid] and self._last_chat_type[guid] == 1 then
    cls = self._tbl_cur_show_chat_hints[guid]
    cls:set_input_state(true)
  else
    cls = self._tbl_cur_show_input_hints[guid]
    if cls == nil then
      cls = self:_get_input_hint_item()
      self._tbl_cur_show_input_hints[guid] = cls
      overhead_hint_module:add_overhand_hint(entity, overhead_hint_module.overhead_hint_order.public_input_bubble, cls.trans, chat_ui_max_distance)
    end
    local owner_uid = player_module:get_player_uid()
    UIUtil.set_active(cls.me, owner_uid == uid)
    UIUtil.set_active(cls.other, owner_uid ~= uid)
  end
end

function M:_get_input_hint_item()
  if #self._tbl_input_hint_item_cache <= 0 then
    local obj = UIUtil.load_prefab_set_parent(self._item_input_bubble, self._trans_input_bubble_parent)
    local cls = {
      trans = obj.transform,
      me = UIUtil.find_rect_trans(obj.transform, "Me"),
      other = UIUtil.find_rect_trans(obj.transform, "Other")
    }
    table.insert(self._tbl_input_hint_item_cache, cls)
  end
  local ret_cls = self._tbl_input_hint_item_cache[1]
  table.remove(self._tbl_input_hint_item_cache, 1)
  return ret_cls
end

function M:_remove_input_hint(guid)
  if not guid then
    return
  end
  if self._tbl_input_hint_recycling[guid] then
    return
  end
  local show_cls = self._tbl_cur_show_chat_hints[guid]
  if show_cls ~= nil and show_cls.set_input_state ~= nil then
    show_cls:set_input_state(false)
  end
  local cls = self._tbl_cur_show_input_hints[guid]
  if cls == nil then
    return
  end
  self._tbl_cur_show_input_hints[guid] = nil
  self._tbl_input_hint_recycling[guid] = true
  overhead_hint_module:remove_overhand_hint(guid, overhead_hint_module.overhead_hint_order.public_input_bubble)
  if cls.hide_all_item ~= nil then
    cls:hide_all_item()
  end
  table.insert(self._tbl_input_hint_item_cache, cls)
  self._tbl_input_hint_recycling[guid] = nil
end

function M:_remove_all_input_item()
  local guids, clses, n = {}, {}, 0
  for guid, cls in pairs(self._tbl_cur_show_input_hints) do
    n = n + 1
    guids[n] = guid
    clses[n] = cls
  end
  for i = 1, n do
    local guid = guids[i]
    if self._tbl_cur_show_input_hints[guid] == clses[i] then
      self:_remove_input_hint(guid)
    end
  end
end

function M:_set_hint_show_state(is_show)
  UIUtil.set_active(self._trans_chat_parent, is_show)
  UIUtil.set_active(self._trans_input_bubble_parent, is_show)
end

function M:is_idle()
  return table.count(self._tbl_cur_show_chat_hints) <= 0 and 0 >= table.count(self._tbl_cur_show_input_hints) and 0 >= table.count(self._pending_chat_hints)
end

return M
