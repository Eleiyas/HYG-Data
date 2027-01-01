local M = G.Class("HistoryChatPage", G.UIWindow)
local base = G.UIWindow
local HistoryChatItemCls = "UI/ChatMain/HistoryChatItem"
local record_limit = 100
local ITEM_HEIGHT = {
  SELF_FULL = 68,
  SELF_CONSECUTIVE = 63,
  OTHER_FULL = 99,
  OTHER_CONSECUTIVE = 63
}
local ITEM_WIDTH = 522
local UINavigationNormalScrollType = typeof(CS.miHoYo.HYG.Input.UINavigationNormalScroll)
local NaviDir = CS.miHoYo.HYG.Input.NaviDir
local TRANSLATE_ANIM_TRIGGER = {
  SELECT = "select",
  UNSELECT = "unselect",
  SELECTED = "selected",
  UNSELECTED = "unselected"
}

local function _report_public_chat_translate_switch(action_id, action_name, is_on)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(action_id, action_name, {
    switch = is_on and "1" or "0"
  })
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/ChatMain/HistoryChatPage"
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_active(self._trans_translata, chat_module:is_translation_available())
  self._chat_input_field_panel = self:add_panel(chat_module.chat_input_field_panel_cls_name, self._obj_chat_input_field_panel)
  self._chat_items = {}
  self._chat_records = {}
  self._cell_sizes = {}
  self:_init_calculation_bubble_refs()
  self._lifecycle_token = {is_destroyed = false}
  self._is_inited = false
  self._is_in_appraisal = false
  self._stage_countdown_time = 0
  self._tog_translate_ai:SetIsOnWithoutNotify(chat_module:is_auto_translate_ai())
  self._tog_translate_player:SetIsOnWithoutNotify(chat_module:is_auto_translate_player())
  UIUtil.set_active(self._trans_translat_node, false)
end

function M:on_enable()
  base.on_enable(self)
  UIUtil.set_active(self._trans_translat_node, false)
  self:_refresh_translate_animator(false)
  local lifecycle_token = self._lifecycle_token
  chat_module:ensure_translate_ready(function()
    if lifecycle_token == nil or lifecycle_token.is_destroyed then
      return
    end
    self:_init_refresh()
  end)
end

function M:_init_refresh()
  self._cur_end_index = 0
  self._chat_records = chat_module:GetAllChatRecords()
  self:_refresh_content()
  self:_refresh_goend_btn()
  self:_on_btn_goend_click()
  UIUtil.set_active(self._txt_ai_note, CsChatModuleUtil.HasAIChatRecord())
  self._is_in_appraisal = CsSceneActivityModuleUtil.IsInActivityPlayerList(2)
  if self._is_in_appraisal then
    self._model_state:SetState(1)
    self._stage_data = galactic_bazaar_module:get_cur_stage_info()
    galactic_bazaar_module:sync_chat_type_to_panel(self._chat_input_field_panel, self._stage_data)
    self:setup_appraisal_chat()
    UIUtil.set_text_with_dynamic_sprite(self._txt_topic, CsSceneActivityModuleUtil.GetCurAppraisalCompetitionTitle())
    if self._stage_data.Stage == galactic_bazaar_module.AppraisalUIStage.Ready then
      self._chat_input_field_panel:set_ai_help_state(3)
    else
      galactic_bazaar_module:sync_ai_helper_to_panel(self._chat_input_field_panel)
    end
    UIUtil.set_active(self._txt_countdown, self._stage_data.Stage == galactic_bazaar_module.AppraisalUIStage.SpeakingSolo or self._stage_data.Stage == galactic_bazaar_module.AppraisalUIStage.SpeakingMixed)
  elseif rabbit_tabletop_module:is_in_game() then
    self._chat_input_field_panel:set_chat_type(0)
    self._model_state:SetState(2)
  else
    self._chat_input_field_panel:set_chat_type(0)
    CsGameplayUtilitiesCameraUtil.PushState("ChatHistory")
    self._camera_state_pushed = true
    self._model_state:SetState(0)
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if not self._is_in_appraisal then
    return
  end
  if self._stage_countdown_time > 0 then
    self._stage_countdown_time = self._stage_data.TargetTime - TimeUtil.ServerUtcTimeSeconds
    if self._stage_countdown_time <= 0 then
      self._stage_countdown_time = 0
    end
    local total_seconds = math.ceil(self._stage_countdown_time)
    if self._stage == galactic_bazaar_module.AppraisalUIStage.SpeakingSolo then
      self._countdown_state:SetState(total_seconds <= galactic_bazaar_module:get_appraisal_time_const().solo_countdown and 1 or 0)
    elseif self._stage == galactic_bazaar_module.AppraisalUIStage.SpeakingMixed then
      self._countdown_state:SetState(total_seconds <= galactic_bazaar_module:get_appraisal_time_const().mixed_countdown and 1 or 0)
    end
    local hours = math.floor(total_seconds / 3600)
    local minutes = math.floor(total_seconds % 3600 / 60)
    local seconds = total_seconds % 60
    if 0 < hours then
      UIUtil.set_text(self._txt_countdown, string.format("%02d:%02d:%02d", hours, minutes, seconds))
    else
      UIUtil.set_text(self._txt_countdown, string.format("%02d:%02d", minutes, seconds))
    end
  end
  if not_null(self._stage_data) and self._stage_data.Stage == galactic_bazaar_module.AppraisalUIStage.Ready then
    return
  end
  local ai_state_change, ai_cd, ai_cd_fill = galactic_bazaar_module:update_ai_helper(deltaTime)
  if ai_state_change ~= nil then
    self._chat_input_field_panel:set_ai_help_state(ai_state_change)
  end
  if ai_cd ~= nil then
    self._chat_input_field_panel:set_ai_cd(ai_cd, ai_cd_fill)
  end
end

function M:on_disable()
  base.on_disable(self)
  local report_page = UIManagerInstance:is_show("UI/Report/ReportPage")
  if report_page then
    report_page:close_self()
  end
end

function M:on_destroy()
  if self._lifecycle_token ~= nil then
    self._lifecycle_token.is_destroyed = true
  end
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnChatRecordChanged, function(record)
    if record == nil then
      return
    end
    UIUtil.set_active(self._txt_ai_note, CsChatModuleUtil.HasAIChatRecord())
    local player_uid = player_module:get_player_uid()
    table.insert(self._chat_records, record)
    local n = #self._chat_records
    local prev_rec = self._chat_records[n - 1]
    local is_consecutive = prev_rec ~= nil and prev_rec.senderUid == record.senderUid
    local is_self = record.senderUid == player_uid
    local height, width = self:_get_item_height(is_self, is_consecutive, n)
    table.insert(self._cell_sizes, Vector2(width, height))
    local remove_count = 0
    while #self._chat_records > record_limit do
      local old_first = self._chat_records[1]
      local new_first = self._chat_records[2]
      table.remove(self._chat_records, 1)
      table.remove(self._cell_sizes, 1)
      if old_first.senderUid == new_first.senderUid then
        local is_self_new_first = new_first.senderUid == player_uid
        local height, width = self:_get_item_height(is_self_new_first, false, 1)
        self._cell_sizes[1] = Vector2(width, height)
      end
      remove_count = remove_count + 1
    end
    local follow_end = self._grid_scroll:IsEndInView()
    self._grid_scroll:UpdateItemCountIncremental(#self._chat_records, self._cell_sizes, remove_count)
    if follow_end then
      self:_on_btn_goend_click()
    end
  end)
  self:add_evt_listener(EventID.OnGridScrollerVerticalSpecialScrollChanged, function()
    self:_refresh_goend_btn()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_ai_helper_option_req, function()
    galactic_bazaar_module:on_ai_helper_option_req()
    self._chat_input_field_panel:set_ai_help_state(2)
  end)
  self:add_evt_listener(EventID.SceneActivity.AIHelpChatReturned, function(retcode)
    if (retcode or 0) ~= 0 then
      self._chat_input_field_panel:set_option_loading_state(0)
      return
    end
    local chats = list_to_table(CsSceneActivityModuleUtil.GetAIHelpChatList()) or {}
    self._chat_input_field_panel:gene_options_content(chats)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_ai_helper_option_select, function(option)
    if string.is_valid(option) then
      self._chat_input_field_panel:set_input_text(option)
      self._chat_input_field_panel:set_options_content_active(false)
    end
  end)
  self:add_evt_listener(EventID.OnChatTranslationComplete, function(res)
    if res == nil or not res.Success then
      return
    end
    for i, rec in ipairs(self._chat_records) do
      if rec.senderUid == res.SenderUid and rec.sendTime == res.SendTime then
        self:on_chat_item_translation_complete(i - 1)
        break
      end
    end
  end)
  self:add_evt_listener(EventID.AnimationEventTrigger, function(event)
    if event == "historychat_out_start" and self._camera_state_pushed then
      CsGameplayUtilitiesCameraUtil.PopState("ChatHistory")
      self._camera_state_pushed = false
    end
  end)
end

function M:on_chat_item_translation_complete(item_index)
  if not self._grid_scroll or is_null(self._grid_scroll) then
    return
  end
  local lua_idx = item_index + 1
  if lua_idx < 1 or lua_idx > #self._chat_records then
    return
  end
  local player_uid = player_module:get_player_uid()
  local record = self._chat_records[lua_idx]
  local prev_record = self._chat_records[lua_idx - 1]
  local is_consecutive = prev_record ~= nil and prev_record.senderUid == record.senderUid
  local is_self = record.senderUid == player_uid
  local height, width = self:_get_item_height(is_self, is_consecutive, lua_idx)
  self._cell_sizes[lua_idx] = Vector2(width, height)
  self._grid_scroll:FlushPendingIncrementalUpdate()
  local anchor_index = self._grid_scroll:GetCurrentStartIndex()
  local end_index = self._grid_scroll:GetCurrentEndIndex()
  local use_center_anchor = false
  if item_index >= anchor_index and item_index <= end_index then
    anchor_index = item_index
    use_center_anchor = true
  end
  self._grid_scroll:ReloadCellSizesPreserveView(self._cell_sizes, anchor_index, use_center_anchor)
  if string.is_valid(record:GetTranslatedText(LocManagerIns:get_cur_lan_type())) then
    self._grid_scroll:RefreshItem(item_index)
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, function()
    self:close_self()
  end)
  self:bind_input_and_fun(ActionType.Act.OpenChat, function()
    if not self._chat_input_field_panel then
      return
    end
    if self._chat_input_field_panel:is_voicing() then
      self._chat_input_field_panel:_stop_voicing(true)
      return
    end
    if not self._chat_input_field_panel:is_chat_locked() and not self._chat_input_field_panel:is_input_focused() then
      self._chat_input_field_panel:on_chat_input_select()
      return
    end
    self._chat_input_field_panel:on_enter_click()
  end)
  self:bind_callback(self._btn_close, function()
    if self._chat_input_field_panel:get_option_content_active() then
      self._chat_input_field_panel:set_options_content_active(false)
      return
    end
    if CsNativeKeyboardManagerUtil.IsKeyboardActive() then
      CsNativeKeyboardManagerUtil.HideKeyboard()
      return
    end
    self:close_self()
  end)
  self:bind_callback(self._btn_goend, pack(self, M._on_btn_goend_click))
  self:bind_callback(self._tog_translate_ai, function(is_on)
    chat_module:set_auto_translate_ai(is_on)
    self:_refresh_translate_animator(true)
    _report_public_chat_translate_switch(BuriedPointReportActionEnum.public_chat_ai_translate_switch, "PublicChatAiTranslateSwitch", is_on)
    self:_refresh_content()
  end)
  self:bind_callback(self._tog_translate_player, function(is_on)
    chat_module:set_auto_translate_player(is_on)
    self:_refresh_translate_animator(true)
    _report_public_chat_translate_switch(BuriedPointReportActionEnum.public_chat_player_translate_switch, "PublicChatPlayerTranslateSwitch", is_on)
    self:_refresh_content()
  end)
  self:bind_callback(self._btn_transtion, function()
    UIUtil.set_active(self._trans_translat_node, true)
  end)
  self:bind_callback(self._btn_bgclose, function()
    UIUtil.set_active(self._trans_translat_node, false)
  end)
end

function M:_get_navi_scroll()
  if self._navi_scroll ~= nil then
    return not is_null(self._navi_scroll) and self._navi_scroll or nil
  end
  if not self._grid_scroll or is_null(self._grid_scroll) then
    return nil
  end
  self._navi_scroll = self._grid_scroll:GetComponent(UINavigationNormalScrollType)
  return not is_null(self._navi_scroll) and self._navi_scroll or nil
end

function M:_on_gamepad_scroll(action)
  if self._chat_input_field_panel and self._chat_input_field_panel:is_input_focused() then
    return
  end
  if self._chat_input_field_panel and self._chat_input_field_panel:get_option_content_active() then
    return
  end
  local navi = self:_get_navi_scroll()
  if not navi then
    return
  end
  if InputActionUtil.is_up(action) then
    navi:TryMove(NaviDir.Up)
  elseif InputActionUtil.is_down(action) then
    navi:TryMove(NaviDir.Down)
  end
end

function M:_on_btn_goend_click()
  local item_count = chat_module:get_chat_record_count()
  if item_count <= 0 then
    return
  end
  self._grid_scroll:MoveToEnd(0.2)
end

function M:_refresh_goend_btn()
  local show = self._grid_scroll:HasMoreItemsBelow() and self._grid_scroll:GetCurrentEndIndex() + 2 < #self._chat_records
  UIUtil.set_active(self._btn_goend, show)
end

function M:_is_any_translate_on()
  return chat_module:is_auto_translate_ai() or chat_module:is_auto_translate_player()
end

function M:_refresh_translate_animator(play_anim)
  local animator = self._translate_animator
  if is_null(animator) or not animator.gameObject.activeInHierarchy then
    return
  end
  local is_on = self:_is_any_translate_on()
  if play_anim and self._translate_anim_on == is_on then
    return
  end
  self._translate_anim_on = is_on
  for _, trigger in pairs(TRANSLATE_ANIM_TRIGGER) do
    animator:ResetTrigger(trigger)
  end
  local trigger
  if is_on then
    trigger = play_anim and TRANSLATE_ANIM_TRIGGER.SELECT or TRANSLATE_ANIM_TRIGGER.SELECTED
  else
    trigger = play_anim and TRANSLATE_ANIM_TRIGGER.UNSELECT or TRANSLATE_ANIM_TRIGGER.UNSELECTED
  end
  animator:SetTrigger(trigger)
end

function M:_refresh_content()
  self._cell_sizes = self:_calc_cell_sizes()
  if not self._is_inited then
    self._grid_scroll:Init(pack(self, M._refresh_item), #self._chat_records, self._cell_sizes)
    self._grid_scroll:SetScrollEventId(EventID.OnGridScrollerVerticalSpecialScrollChanged)
    self._is_inited = true
  else
    self._grid_scroll:ReLoad(pack(self, M._refresh_item), #self._chat_records, self._cell_sizes)
  end
end

function M:_calc_cell_sizes()
  local cell_sizes = {}
  local player_uid = player_module:get_player_uid()
  for i, record in ipairs(self._chat_records) do
    local prev_record = self._chat_records[i - 1]
    local is_consecutive = prev_record ~= nil and prev_record.senderUid == record.senderUid
    local is_self = record.senderUid == player_uid
    local height, width = self:_get_item_height(is_self, is_consecutive, i)
    table.insert(cell_sizes, Vector2(width, height))
  end
  return cell_sizes
end

function M:_get_item_height(is_self, is_consecutive, index)
  local chat_record = self._chat_records[index]
  if chat_record.senderType == 0 then
    UIUtil.set_text(self._calculation_player_name, chat_record.senderName)
    self._calculation_name_state:SetState(0)
  elseif chat_record.senderType == 1 then
    UIUtil.set_text(self._calculation_npc_name, chat_record.senderName)
    self._calculation_name_state:SetState(1)
  elseif chat_record.senderType == 2 then
    UIUtil.set_text(self._calculation_npc_name, chat_record.senderName)
    self._calculation_name_state:SetState(2)
  end
  local is_emoji = chat_module:record_is_emoji(chat_record)
  self:_set_calculation_bubble(is_self, is_emoji)
  if is_self then
    if not is_emoji then
      UIUtil.set_text(self._calculation_self_txt, chat_record:GetDisplayContent())
    end
    self._calculation_height_state:SetState(is_consecutive and 2 or 0)
  else
    if not is_emoji then
      UIUtil.set_text(self._calculation_other_txt, chat_record:GetDisplayContent())
    end
    self._calculation_height_state:SetState(is_consecutive and 3 or 1)
  end
  if chat_module:should_auto_translate_record(chat_record) then
    local cur_lan_type = LocManagerIns:get_cur_lan_type()
    local res = chat_record:GetTranslatedText(cur_lan_type)
    if not string.is_valid(res) then
      self._calculation_translation_state:SetState(1)
    elseif chat_module:should_hide_original_translation(chat_record, res) then
      self._calculation_translation_state:SetState(0)
    else
      UIUtil.set_text(self._calculation_txt_translation, chat_module:get_history_translation_display_text(res))
      self._calculation_translation_state:SetState(2)
    end
  else
    UIUtil.set_text(self._calculation_txt_translation, chat_record:GetDisplayContent())
    self._calculation_translation_state:SetState(0)
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._obj_calculation)
  return self._obj_calculation.rect.height, self._obj_calculation.rect.width
end

function M:_init_calculation_bubble_refs()
  local refs = UIUtil.get_mono_binder_field(self._obj_calculation)
  self._calculation_bubble_refs = refs
  if is_null(refs._obj_right_txt) or is_null(refs._obj_left_txt) or is_null(refs._obj_right_emoji) or is_null(refs._obj_left_emoji) then
    Logger.LogError("HistoryChatPage 测高模板缺少 _obj_*_txt / _obj_*_emoji 绑定，表情消息高度会算错")
  end
end

function M:_set_calculation_bubble(is_self, is_emoji)
  local refs = self._calculation_bubble_refs
  if refs == nil then
    return
  end
  local txt_obj = is_self and refs._obj_right_txt or refs._obj_left_txt
  local emoji_obj = is_self and refs._obj_right_emoji or refs._obj_left_emoji
  if not_null(txt_obj) then
    UIUtil.set_active(txt_obj, not is_emoji)
  end
  if not_null(emoji_obj) then
    UIUtil.set_active(emoji_obj, is_emoji)
  end
end

function M:_refresh_item(trans, index)
  index = index + 1
  local item_id = trans:GetInstanceID()
  local cls = self._chat_items[item_id]
  if cls == nil then
    cls = self:add_panel(HistoryChatItemCls, trans)
    self._chat_items[item_id] = cls
  end
  local chat_record = self._chat_records[index]
  local prev_record = self._chat_records[index - 1]
  local is_same_sender = prev_record ~= nil and prev_record.senderUid == chat_record.senderUid
  cls:set_data(chat_record, is_same_sender, index - 1)
end

function M:setup_appraisal_chat()
  self._chat_input_field_panel:show(-1)
  self._chat_input_field_panel:set_options_content_active(false)
  self._chat_input_field_panel:set_option_loading_state(0)
  self._chat_input_field_panel:set_chat_range_state(0)
  self._stage_countdown_time = self._stage_data.TargetTime - TimeUtil.ServerUtcTimeSeconds
end

return M
