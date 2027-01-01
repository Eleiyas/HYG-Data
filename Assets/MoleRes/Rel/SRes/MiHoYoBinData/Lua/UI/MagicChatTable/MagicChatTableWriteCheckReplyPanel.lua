local M = G.Class("MagicChatTableWriteCheckReplyPanel", G.UIPanel)
local base = G.UIPanel
local UI_STATE = magic_chat_module.UI_STATE
local MAIN_PAGE_STATE = UI_STATE.MAIN_PAGE
local PANEL_STATE = UI_STATE.WRITE_CHECK_REPLY
local PANEL_FLOW = UI_STATE.WRITE_CHECK_REPLY_FLOW
local ARROW_STATE = UI_STATE.ARROW
local GIFT_STATE = UI_STATE.GIFT
local COMMON_MENU_POSITION = UI_STATE.COMMON_MENU_POSITION
local ACTIVITY_TAB = UI_STATE.ACTIVITY_TAB
local TIME_STATE = UI_STATE.TIME
local ANIM_LOCK_TIMEOUT = magic_chat_module.UI_ANIM_INPUT_LOCK_TIMEOUT
local translate_util = require("Common/TranslateUtil")
local STAR_MSG_TRANSLATE_ID_PREFIX = "star_msg_"
local STAR_MSG_REPLY_TRANSLATE_ID_PREFIX = "star_msg_reply_"
local TRANSLATION_CACHE_LIMIT = 64
local STAR_MSG_TRANSLATE_DEFAULT_ON = true
local REPLY_TXT_ANIM_TIMEOUT = 1
local PUBLISH_REQ_GUARD_TIMEOUT = 1

local function is_write_to_self_tab(tab_state)
  return tab_state == ACTIVITY_TAB.TO_SELF_NOT_JOINED or tab_state == ACTIVITY_TAB.TO_SELF_JOINED
end

local function is_normal_write_tab(tab_state)
  return tab_state == ACTIVITY_TAB.TO_OTHERS or tab_state == ACTIVITY_TAB.TO_OTHERS_LIMIT_REACHED
end

local PULL_OTHER_MSG_TIMEOUT = 5
local SWITCH_OTHER_MSG_ANIM_TIMEOUT = 1
local ACTIVITY_COUNTDOWN_REFRESH_INTERVAL = 1
local REPLY_CLOSE_ANIM_TIMEOUT = 2
local FALLBACK_CHAR_LIMIT = 100
local TEXT_ID_ACTIVITY_WRITE_TO_SELF_DESC = "NewYear_jiniangui_Tips3"
local TEXT_ID_ACTIVITY_PUBLISH_TIPS = "NewYear_jiniangui_Tips1"

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._star_msg_type_togs = {
    [1] = self._tog_first_type,
    [2] = self._tog_second_type,
    [3] = self._tog_third_type
  }
  self._cyr_star_msg_type = 1
  self._cur_activity_tab_state = ACTIVITY_TAB.NO_ACTIVITY
  self._activity_countdown_timer = 0.0
  self._is_publishing = false
  self._publish_seq = 0
  self._write_draft_to_self = ""
  self._write_draft_normal = ""
  self.show_other_people_star_msg_list = {}
  self._cur_check_other_star_msg_index = 1
  self._is_switching_other_msg = false
  self._switch_other_msg_seq = 0
  self._pending_pull_index = nil
  self._pending_pull_direction = nil
  self._translations = {}
  self._translating = {}
  self._other_msg_text_pending_anim = false
  self._cur_other_msg_translatable = false
  self._reply_text_pending_anim = false
  self._reply_text_anim_seq = 0
  self._translate_on = nil
  self._cur_check_self_star_msg_reply_index = 1
  self._cur_reply_id = 0
  self._cur_guid = 0
  self._cur_reply_uid = 0
  self._cur_reply_data = nil
  self._cur_msg_guid = nil
  self._cur_msg_type_id = 0
  self._cur_report_target = ""
end

function M:on_enable()
  base.on_enable(self)
  UIUtil.set_active(self._btn_other_left, false)
  self.cur_check_text = ""
  self._cur_report_target = ""
  self._msg_limit = self:_get_valid_char_limit(magic_chat_module:get_const_data().MessageCharacterLimit)
  self._msg_limit_reply = self:_get_valid_char_limit(magic_chat_module:get_const_data().ReplyCharacterLimit)
  self._input_write_star_msg.maxCharacters = self._msg_limit
  self._input_reply_star_msg.maxCharacters = self._msg_limit_reply
  UIUtil.set_active(self._txt_input_limit, false)
  UIUtil.set_active(self._txt_reply_input_limit, false)
  self._translate_on = nil
  self:_refresh_translate_toggle()
end

function M:set_reply_self_cur_check_text(text)
  UIUtil.set_text(self._txt_self_reply_msg, text)
  if self._txt_self_reply_msg.isTextOverflowing then
    self._second_arrow_state:SetState(ARROW_STATE.VISIBLE)
  else
    self._second_arrow_state:SetState(ARROW_STATE.HIDDEN)
  end
end

function M:set_other_cur_check_text(text)
  UIUtil.set_text(self._txt_other_star_msg, text)
  if self._txt_other_star_msg.isTextOverflowing then
    self._first_arrow_state:SetState(ARROW_STATE.VISIBLE)
  else
    self._first_arrow_state:SetState(ARROW_STATE.HIDDEN)
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  self:_tick_activity_countdown(deltaTime)
end

function M:_get_valid_char_limit(limit)
  if limit == nil or limit <= 0 then
    Logger.LogError("MagicChatTable 星念字数上限异常(" .. tostring(limit) .. ")，已退回兜底上限 " .. FALLBACK_CHAR_LIMIT)
    return FALLBACK_CHAR_LIMIT
  end
  return limit
end

function M:_set_write_input_text(text)
  text = text or ""
  if is_null(self._input_write_star_msg) then
    return
  end
  self._input_write_star_msg.text = text
end

function M:_store_write_draft(tab_state)
  if is_null(self._input_write_star_msg) then
    return
  end
  local text = self._input_write_star_msg.text or ""
  if is_write_to_self_tab(tab_state) then
    self._write_draft_to_self = text
  else
    self._write_draft_normal = text
  end
end

function M:_restore_write_draft(tab_state)
  local text
  if is_write_to_self_tab(tab_state) then
    text = self._write_draft_to_self
  else
    text = self._write_draft_normal
  end
  self:_set_write_input_text(text)
end

function M:on_disable()
  base.on_disable(self)
  self:_end_publish_guard()
  self._other_msg_text_pending_anim = false
  self._reply_text_pending_anim = false
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.TodayPublishStarMsgLimit, function()
    if is_normal_write_tab(self._cur_activity_tab_state) then
      self:_set_activity_tab_state(self:_get_normal_write_tab_state())
    elseif self._cur_activity_tab_state == ACTIVITY_TAB.NO_ACTIVITY then
      self:_set_activity_tab_state(ACTIVITY_TAB.NO_ACTIVITY)
    else
      self:_refresh_today_write_limit()
    end
  end)
  self:add_evt_listener(EventID.SelfStarMsgActivityDataChanged, function()
    if self._cur_activity_tab_state == ACTIVITY_TAB.TO_SELF_NOT_JOINED or self._cur_activity_tab_state == ACTIVITY_TAB.TO_SELF_JOINED then
      self:_set_activity_tab_state(self:_get_write_to_self_tab_state())
    end
  end)
  self:add_evt_listener(EventID.SelfStarMsgRepliesChanged, function(eventName)
    if self._cur_msg_guid then
      self._self_star_msg_replies = magic_chat_module:get_self_star_msg_replies_by_guid(self._cur_msg_guid)
    end
  end)
  self:add_evt_listener(EventID.StarMessageReplyOtherSuccess, function(eventName)
    magic_chat_module:lock_input_for_ui_anim(ANIM_LOCK_TIMEOUT.REPLY)
    self._reply_other_anim:SetTrigger("reply")
    self._input_reply_star_msg.text = ""
    magic_chat_module:set_next_atl_state(magic_chat_module.ATL_STATE.READ)
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.SEND_MESSAGE)
  end)
  self:add_evt_listener(EventID.StarMessageWriteSuccess, function(is_activity_publish)
    self:_end_publish_guard()
    magic_chat_module:lock_input_for_ui_anim(ANIM_LOCK_TIMEOUT.PUBLISH)
    self:_set_write_input_text("")
    self:_store_write_draft(self._cur_activity_tab_state)
    self.holder:set_publish_tips_text_id(is_activity_publish == true and TEXT_ID_ACTIVITY_PUBLISH_TIPS or nil)
    self.holder:set_panel_state(MAIN_PAGE_STATE.PUBLISH_CONFIRM)
    self.holder:play_main_page_anim("anim_magicchat_publish_tips_show")
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.SEND_MESSAGE)
    CsCoroutineManagerUtil.Invoke(3.5, function()
      if self.holder == nil or is_null(self.trans) then
        return
      end
      self.holder:play_main_page_anim("anim_magicchat_publish_tips_hide")
      self.holder:set_panel_state(MAIN_PAGE_STATE.HOME)
    end)
  end)
  self:add_evt_listener(EventID.StarMessageFavorSuccess, function(eventName)
    if not self._cur_msg_guid then
      return
    end
    self._self_star_msg_replies = magic_chat_module:get_self_star_msg_replies_by_guid(self._cur_msg_guid)
    if self._self_star_msg_replies[self._cur_self_msg_reply_index] then
      self._cur_reply_id = self._self_star_msg_replies[self._cur_self_msg_reply_index].Id
      self._cur_reply_data = self._self_star_msg_replies[self._cur_self_msg_reply_index]
    end
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if self._cur_panel_state == PANEL_STATE.VIEW_FAVORITE_REPLY then
        self.holder:refresh_self_star_msg_panel(false)
        magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.SIT)
      end
    end)
  end)
  self:add_evt_listener(EventID.OtherPeopleStarMsgPull, function()
    local index = self._pending_pull_index
    if not self._is_switching_other_msg or index == nil then
      return
    end
    local direction = self._pending_pull_direction
    self._pending_pull_index = nil
    self._pending_pull_direction = nil
    self:_refresh_other_star_msg_list()
    if self:_has_new_other_star_msg(index) then
      self:_do_switch_other_star_msg(index, direction)
    else
      self:_end_switch_other_star_msg()
    end
  end)
  self:add_evt_listener(EventID.AnimationEventTrigger, function(eventName)
    if eventName == "magicchat_other_start" then
      self._btn_other_right.interactable = false
      self._btn_other_left.interactable = false
    elseif eventName == "magicchat_other_txt" then
      self._other_msg_text_pending_anim = false
      self:set_other_cur_check_text(self:_get_other_star_msg_display_text())
    elseif eventName == "magicchat_other_end" then
      self:_end_switch_other_star_msg()
    elseif eventName == "magicchat_in_end" then
      if self._cur_panel_state == PANEL_STATE.WRITE_SELF_STAR_MSG then
        self:play_write_check_reply_panel_anim("anui_magicchattablewritecheckreplypanel_togtype_in")
      end
    elseif eventName == "magicchat_reply_txt" then
      self._reply_text_pending_anim = false
      self:set_reply_self_cur_check_text(self:_get_self_reply_display_text())
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_publish, pack(self, M._on_btn_publish_click))
  self:bind_callback(self._btn_change_type, pack(self, M._on_btn_change_type_click))
  if not_null(self._btn_close_type) then
    self:bind_callback(self._btn_close_type, pack(self, M._on_btn_close_type_click))
  end
  self:bind_callback(self._tog_activity_write, pack(self, M._on_tog_activity_write_click))
  self:bind_callback(self._tog_normal_write, pack(self, M._on_tog_normal_write_click))
  self._input_write_star_msg.onSelect:RemoveAllListeners()
  self._input_write_star_msg.onSelect:AddListener(pack(self, M._on_input_field_select))
  self:bind_callback(self._btn_other_left, pack(self, M._on_btn_other_prev_click))
  self:bind_callback(self._btn_other_right, pack(self, M._on_btn_other_next_click))
  self:bind_callback(self._btn_reply_other, pack(self, M._on_btn_reply_other_click))
  self:bind_callback(self._btn_other_more, pack(self, M._on_btn_other_more_click))
  self:bind_callback(self._btn_confirm_reply, pack(self, M._on_btn_confirm_reply_click))
  if not_null(self._tog_transtion) then
    self:bind_callback(self._tog_transtion, pack(self, M._on_tog_translate_click))
  end
  self:bind_callback(self._tog_gift_for_thanks, pack(self, M._on_tog_gift_for_thanks_click))
  self:bind_callback(self._btn_self_more, pack(self, M._on_btn_self_more_click))
  self:bind_callback(self._tog_favour, pack(self, M._on_tog_favour_click))
  self:bind_callback(self._btn_gift_for_thanks, pack(self, M._on_btn_gift_for_thanks))
end

function M:_on_tog_favour_click(is_on)
  if self:_check_expire_for_favorite_editable_op() then
    return
  end
  if not self._cur_reply_data then
    return
  end
  if not is_on then
    if not self._cur_reply_data.IsInFavorites then
      return
    end
    local data = {
      infoTxt = UIUtil.get_text_by_id("MagicChatTable_Type1_FavoritesDeleteTips"),
      yesTxt = UIUtil.get_text_by_id("MainStarNameConfirmDialog_txt_donate_title_4"),
      noTxt = UIUtil.get_text_by_id("StellarSea_Cancel"),
      titleTxt = UIUtil.get_text_by_id(""),
      style = ConfirmPopupStyle.Normal,
      yesAction = function()
        CsMagicChatModuleUtil.StarMessageReplyFavoriteOpReq(self._cur_reply_id, self._cur_msg_guid, is_on)
      end,
      noAction = function()
        self:_set_favour_toggle_without_notify(true)
      end,
      closeAction = function()
        self:_set_favour_toggle_without_notify(true)
      end
    }
    EventCenter.Broadcast(EventID.LuaOpenConfirmPopup, data)
  else
    if self._cur_panel_state == PANEL_STATE.VIEW_FAVORITE_REPLY then
      return
    end
    if self._cur_reply_data.IsInFavorites then
      return
    end
    magic_chat_module:all_self_star_msg_reply_favour_datas()
    local favour_list = magic_chat_module:get_self_star_msg_reply_favour_data_and_guid_list()
    if #favour_list >= magic_chat_module:get_const_data().FavoriteReplyLimit then
      self:_set_favour_toggle_without_notify(false)
      UIUtil.show_tips_by_text_id("MagicChatTable_Too_Much_Letter")
      return
    end
    CsMagicChatModuleUtil.StarMessageReplyFavoriteOpReq(self._cur_reply_id, self._cur_msg_guid, is_on)
  end
end

function M:_on_btn_self_more_click()
  if self:_check_expire_for_favorite_editable_op() then
    return
  end
  local menus_data = {
    show_position = CsUIUtil.CalculateCanvasLocalPosition(self._btn_self_more.transform, UIManagerInstance.canvas_rect, 0.5, 1),
    state = COMMON_MENU_POSITION.ABOVE_CENTER,
    menus = {
      {
        desc = UIUtil.get_text_by_id("ReportPage_txt_title_ai_4"),
        valid = true,
        call_back_action = pack(self, M._report)
      }
    }
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_on_tog_gift_for_thanks_click()
  if self:_check_self_star_msg_expire_time() then
    return
  end
end

function M:_on_btn_gift_for_thanks()
  if self:_check_self_star_msg_expire_time() then
    return
  end
  if not self._cur_reply_data then
    return
  end
  if not self._cur_reply_data.IsLiked then
    UIUtil.show_tips_by_text_id("MagicChatTableCheckPage_txt_tip_9")
    CsMagicChatModuleUtil.StarMessageReplyFavorReq(self._cur_msg_guid, self._cur_reply_id)
  end
  self._ui_gift_state:SetState(GIFT_STATE.GIVEN)
end

function M:_on_btn_confirm_reply_click()
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseStarMsgReply) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  if self:_is_input_only_whitespace(self._input_reply_star_msg) then
    UIUtil.show_tips_by_text_id("Liuyanban_Input_Empty")
    return
  end
  if not string.is_valid(self._input_reply_star_msg.text) then
    UIUtil.show_tips_by_text_id("MagicChatTable_Type1_NoEnoughWords")
    return
  end
  local reply_target_guid = self.show_other_people_star_msg_list[self._cur_check_other_star_msg_index]
  if not reply_target_guid then
    Logger.LogError("MagicChatTable 回复目标 guid 为空，取消发送，保留输入内容")
    return
  end
  CsMagicChatModuleUtil.StarMessageReplyReq(reply_target_guid, self._input_reply_star_msg.text)
  if #self.show_other_people_star_msg_list < magic_chat_module:get_show_other_people_star_msg_limit() then
    CsMagicChatModuleUtil.StarMessagePullFromOthersReq()
  end
  self._input_reply_star_msg.text = ""
end

function M:_refresh_other_star_msg_list()
  magic_chat_module:show_other_people_star_msg_datas()
  local latest = magic_chat_module:get_show_other_people_star_msg_datas()
  local alive = {}
  for _, data in ipairs(latest) do
    alive[tostring(data.Guid)] = data.Guid
  end
  local merged = {}
  local taken = {}
  for _, old_guid in ipairs(self.show_other_people_star_msg_list) do
    local key = tostring(old_guid)
    if alive[key] and not taken[key] then
      taken[key] = true
      table.insert(merged, alive[key])
    end
  end
  for _, data in ipairs(latest) do
    local key = tostring(data.Guid)
    if not taken[key] then
      taken[key] = true
      table.insert(merged, data.Guid)
    end
  end
  self.show_other_people_star_msg_list = merged
  return merged
end

function M:_has_new_other_star_msg(index)
  local guid = self.show_other_people_star_msg_list[index]
  return guid ~= nil and self._cur_guid ~= guid
end

function M:_begin_switch_other_star_msg()
  self._is_switching_other_msg = true
  self._switch_other_msg_seq = (self._switch_other_msg_seq or 0) + 1
  return self._switch_other_msg_seq
end

function M:_arm_switch_other_star_msg_timeout(seq, timeout)
  CsCoroutineManagerUtil.Invoke(timeout, function()
    if self._switch_other_msg_seq == seq then
      self:_end_switch_other_star_msg()
    end
  end)
end

function M:_end_switch_other_star_msg()
  self._switch_other_msg_seq = (self._switch_other_msg_seq or 0) + 1
  self._is_switching_other_msg = false
  self._pending_pull_index = nil
  self._pending_pull_direction = nil
  if not is_null(self._btn_other_right) then
    self._btn_other_right.interactable = true
  end
  if not is_null(self._btn_other_left) then
    self._btn_other_left.interactable = true
  end
  if self._other_msg_text_pending_anim then
    self._other_msg_text_pending_anim = false
    if self._cur_guid ~= nil and not is_null(self._txt_other_star_msg) and self._cur_panel_state == PANEL_STATE.VIEW_OTHER_STAR_MSG then
      self:set_other_cur_check_text(self:_get_other_star_msg_display_text())
    end
  end
end

function M:_do_switch_other_star_msg(index, direction)
  local seq = self:_begin_switch_other_star_msg()
  self:_arm_switch_other_star_msg_timeout(seq, SWITCH_OTHER_MSG_ANIM_TIMEOUT)
  magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.CHANGE_READ)
  self:_set_other_star_msg(index, true, direction)
end

function M:_begin_pull_other_star_msg(index, direction)
  local seq = self:_begin_switch_other_star_msg()
  self._pending_pull_index = index
  self._pending_pull_direction = direction
  self._btn_other_right.interactable = false
  self._btn_other_left.interactable = false
  self:_arm_switch_other_star_msg_timeout(seq, PULL_OTHER_MSG_TIMEOUT)
  CsMagicChatModuleUtil.StarMessagePullFromOthersReq()
end

function M:_request_switch_other_star_msg(new_index, direction)
  if self._is_switching_other_msg then
    return
  end
  if self:_check_expire_next_4am() then
    return
  end
  self:_refresh_other_star_msg_list()
  if #self.show_other_people_star_msg_list == 0 then
    return
  end
  if new_index < 1 or new_index > magic_chat_module:get_show_other_people_star_msg_limit() then
    return
  end
  if self:_has_new_other_star_msg(new_index) then
    self:_do_switch_other_star_msg(new_index, direction)
  elseif new_index > #self.show_other_people_star_msg_list and #self.show_other_people_star_msg_list < magic_chat_module:get_show_other_people_star_msg_limit() then
    self:_begin_pull_other_star_msg(new_index, direction)
  end
end

function M:_on_btn_other_prev_click()
  if self._cur_panel_state == PANEL_STATE.VIEW_OTHER_STAR_MSG then
    self:_request_switch_other_star_msg(self._cur_check_other_star_msg_index - 1, "left")
  elseif self._cur_panel_state == PANEL_STATE.VIEW_SELF_STAR_MSG_REPLIES then
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.CHANGE_READ)
    if #self._self_star_msg_replies == 0 then
      return
    end
    local old_index = self._cur_check_self_star_msg_reply_index
    self._cur_check_self_star_msg_reply_index = self._cur_check_self_star_msg_reply_index - 1
    if 1 > self._cur_check_self_star_msg_reply_index then
      self._cur_check_self_star_msg_reply_index = 1
      self:_set_other_star_msg_btn_state(1)
    else
      self:_set_other_star_msg_btn_state(self._cur_check_self_star_msg_reply_index)
    end
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if old_index ~= self._cur_check_self_star_msg_reply_index then
        self:play_write_check_reply_panel_anim("anim_magicchat_reply_left")
        self:_set_self_msg_reply(self._cur_check_self_star_msg_reply_index, true)
      end
    end)
  end
end

function M:_on_btn_other_next_click()
  if self._cur_panel_state == PANEL_STATE.VIEW_OTHER_STAR_MSG then
    self:_request_switch_other_star_msg(self._cur_check_other_star_msg_index + 1, "right")
  elseif self._cur_panel_state == PANEL_STATE.VIEW_SELF_STAR_MSG_REPLIES then
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.CHANGE_READ)
    if #self._self_star_msg_replies == 0 then
      return
    end
    local old_index = self._cur_check_self_star_msg_reply_index
    self._cur_check_self_star_msg_reply_index = self._cur_check_self_star_msg_reply_index + 1
    if self._cur_check_self_star_msg_reply_index > #self._self_star_msg_replies then
      self._cur_check_self_star_msg_reply_index = #self._self_star_msg_replies
      self:_set_other_star_msg_btn_state(#self._self_star_msg_replies)
    else
      self:_set_other_star_msg_btn_state(self._cur_check_self_star_msg_reply_index)
    end
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if old_index ~= self._cur_check_self_star_msg_reply_index then
        self:play_write_check_reply_panel_anim("anim_magicchat_reply_right", function()
        end)
        self:_set_self_msg_reply(self._cur_check_self_star_msg_reply_index, true)
      end
    end)
  end
end

function M:_set_other_star_msg_btn_state(index)
  if self._cur_panel_state == PANEL_STATE.VIEW_OTHER_STAR_MSG or self._cur_panel_state == PANEL_FLOW.REFRESH_OTHER_STAR_MSG_WITHOUT_ENTER_ANIM then
    if index == 1 then
      UIUtil.set_active(self._btn_other_left, false)
    else
      UIUtil.set_active(self._btn_other_left, true)
    end
    if index == magic_chat_module:get_show_other_people_star_msg_limit() then
      UIUtil.set_active(self._btn_other_right, false)
    else
      UIUtil.set_active(self._btn_other_right, true)
    end
  elseif self._cur_panel_state == PANEL_STATE.VIEW_SELF_STAR_MSG_REPLIES then
    if index == 1 then
      UIUtil.set_active(self._btn_other_left, false)
    else
      UIUtil.set_active(self._btn_other_left, true)
    end
    if index == #self._self_star_msg_replies then
      UIUtil.set_active(self._btn_other_right, false)
    else
      UIUtil.set_active(self._btn_other_right, true)
    end
  elseif self._cur_panel_state == PANEL_STATE.VIEW_UNREPLIED_SELF_STAR_MSG or self._cur_panel_state == PANEL_STATE.VIEW_FAVORITE_REPLY then
    UIUtil.set_active(self._btn_other_left, false)
    UIUtil.set_active(self._btn_other_right, false)
  end
end

function M:_on_btn_reply_other_click()
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseStarMsgReply) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  if self:_check_expire_next_4am() then
    return
  end
  magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.WRITE)
  self:_set_panel_state(PANEL_STATE.REPLY_OTHER_STAR_MSG)
  self:_show_reply_other_star_msg()
end

function M:_on_btn_other_more_click()
  if self:_check_expire_next_4am() then
    return
  end
  local menus_data = {
    show_position = CsUIUtil.CalculateCanvasLocalPosition(self._btn_other_more.transform, UIManagerInstance.canvas_rect, 0.5, 1),
    state = COMMON_MENU_POSITION.ABOVE_CENTER,
    menus = {
      {
        desc = UIUtil.get_text_by_id("ReportPage_txt_title_ai_4"),
        valid = true,
        call_back_action = pack(self, M._report)
      }
    }
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_on_report_over()
  CsCoroutineManagerUtil.InvokeAfterFrames(1, function()
    if is_null(self.trans) or self.holder == nil then
      return
    end
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.SIT)
    self:set_active(false)
    self.holder:set_panel_state(MAIN_PAGE_STATE.HOME)
  end)
end

function M:_report()
  if self._cur_report_target == "" then
    return
  end
  if self._cur_panel_state == PANEL_STATE.VIEW_SELF_STAR_MSG_REPLIES or self._cur_panel_state == PANEL_STATE.VIEW_FAVORITE_REPLY then
    if not self._cur_reply_data then
      return
    end
    report_module:open_report_page({
      target = report_module.report_target.magic_chat_reply,
      target_uid = self._cur_reply_data.FromUid,
      target_message = self._cur_report_target,
      star_message_guid = self._cur_msg_guid,
      star_message_reply_id = self._cur_reply_id,
      over_callback = function()
        self:_on_report_over()
      end
    })
  elseif self._cur_panel_state == PANEL_STATE.VIEW_OTHER_STAR_MSG then
    if self._cur_guid == nil then
      return
    end
    report_module:open_report_page({
      target = report_module.report_target.magic_chat_received,
      target_uid = self._cur_guid >> 32,
      target_message = self._cur_report_target,
      star_message_guid = self._cur_guid,
      star_message_reply_id = 0,
      over_callback = function()
        self:_on_report_over()
      end
    })
  end
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if dialog then
    dialog:close_self()
  end
end

function M:_on_btn_change_type_click()
  self:set_type_trans_state(true)
end

function M:_on_input_field_select()
  self:set_type_trans_state(false)
end

function M:_on_btn_close_type_click()
  self:set_type_trans_state(false)
end

function M:set_type_trans_state(state)
  if state then
    UIUtil.set_active(self._trans_type, true)
  else
    UIUtil.set_active(self._trans_type, false)
  end
end

function M:_is_input_only_whitespace(input_field)
  local text = input_field.text
  if not text or text == "" then
    return true
  end
  local trimmed = string.gsub(text, "%s", "")
  return trimmed == ""
end

function M:_begin_publish_guard()
  self._publish_seq = self._publish_seq + 1
  local seq = self._publish_seq
  self._is_publishing = true
  CsCoroutineManagerUtil.Invoke(PUBLISH_REQ_GUARD_TIMEOUT, function()
    if self._publish_seq == seq then
      self._is_publishing = false
    end
  end)
end

function M:_end_publish_guard()
  self._publish_seq = (self._publish_seq or 0) + 1
  self._is_publishing = false
end

function M:_on_btn_publish_click()
  if self._is_publishing then
    return
  end
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseStarMsgPublish) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  if self:_is_input_only_whitespace(self._input_write_star_msg) then
    UIUtil.show_tips_by_text_id("Liuyanban_Input_Empty")
    return
  end
  if not string.is_valid(self._input_write_star_msg.text) then
    UIUtil.show_tips_by_text_id("MagicChatTable_Type1_NoEnoughWords")
    return
  end
  if self:_get_cur_publish_limit() < 1 then
    UIUtil.show_tips_by_text_id("MagicChatTableCheckPage_txt_day_share_uplimit_2")
    return
  end
  self:_begin_publish_guard()
  if self._cur_activity_tab_state == ACTIVITY_TAB.TO_SELF_NOT_JOINED then
    magic_chat_module:activity_publish_star_msg_req(self._input_write_star_msg.text)
  else
    CsMagicChatModuleUtil.StarMessagePublishReq(self._cyr_star_msg_type, self._input_write_star_msg.text)
  end
end

function M:_on_btn_close_click()
  if self._input_reply_star_msg.text ~= "" then
    local data = {
      infoTxt = UIUtil.get_text_by_id("MagicChatTable_Exit_WordsLeftWarning"),
      yesTxt = UIUtil.get_text_by_id("MagicChatTable_Exit_Yes"),
      noTxt = UIUtil.get_text_by_id("StellarSea_Cancel"),
      style = ConfirmPopupStyle.Normal,
      yesAction = function()
        self._input_reply_star_msg.text = ""
        magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.READ)
        if self._cur_panel_state == PANEL_STATE.REPLY_OTHER_STAR_MSG then
          self._reply_other_anim:SetTrigger("close")
          if string.is_valid(self._cur_other_star_msg_title) then
            UIUtil.set_text_by_id(self._txt_from_title, "MagicChatTable_Type1_From", self._cur_other_star_msg_title)
          else
            UIUtil.set_text(self._txt_from_title, "")
          end
        else
          self:set_active(false)
          self.holder:set_panel_state(MAIN_PAGE_STATE.HOME)
        end
      end
    }
    EventCenter.Broadcast(EventID.LuaOpenConfirmPopup, data)
  elseif self._cur_panel_state == PANEL_STATE.WRITE_SELF_STAR_MSG then
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.CANCEL_WRITE)
    self:set_active(false)
    self.holder:set_panel_state(MAIN_PAGE_STATE.HOME)
  elseif self._cur_panel_state == PANEL_STATE.REPLY_OTHER_STAR_MSG then
    if self.holder:is_reply_close_anim_playing() then
      return
    end
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.READ)
    self.holder:set_reply_close_anim_state(true)
    self:_arm_reply_close_anim_timeout()
    self._reply_other_anim:SetTrigger("close")
    if string.is_valid(self._cur_other_star_msg_title) then
      UIUtil.set_text_by_id(self._txt_from_title, "MagicChatTable_Type1_From", self._cur_other_star_msg_title)
    else
      UIUtil.set_text(self._txt_from_title, "")
    end
  elseif self._cur_panel_state == PANEL_STATE.VIEW_SELF_STAR_MSG_REPLIES then
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.SIT)
    self.holder:refresh_self_star_msg_panel(true)
  elseif self._cur_panel_state == PANEL_STATE.VIEW_FAVORITE_REPLY then
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.SIT)
    self.holder:refresh_self_star_msg_panel(false)
  elseif self._cur_panel_state == PANEL_STATE.VIEW_UNREPLIED_SELF_STAR_MSG then
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.SIT)
    self.holder:refresh_self_star_msg_panel(true)
  else
    magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.SIT)
    self:set_active(false)
    self.holder:set_panel_state(MAIN_PAGE_STATE.HOME)
  end
end

function M:_arm_reply_close_anim_timeout()
  CsCoroutineManagerUtil.Invoke(REPLY_CLOSE_ANIM_TIMEOUT, function()
    if self.holder ~= nil and self.holder:is_reply_close_anim_playing() then
      self.holder:set_reply_close_anim_state(false)
    end
  end)
end

function M:_check_expire_next_4am()
  local current_timestamp = TimeUtil.ServerUtcTimeSeconds
  if self._next_4am_timestamp and current_timestamp > self._next_4am_timestamp then
    self.holder:set_panel_state(MAIN_PAGE_STATE.HOME)
    self:set_active(false)
    UIUtil.show_tips_by_text_id("MagicChatTable_Type1_Refresh")
    return true
  end
  return false
end

function M:refresh_ui(panel_state, guid, reply_id)
  self:_set_panel_state(panel_state)
  self._cur_reply_id = reply_id
  self._cur_guid = guid
  if panel_state == PANEL_STATE.VIEW_OTHER_STAR_MSG then
    self:_show_check_other_star_msg(true)
    if self:_check_expire_next_4am() then
      return
    end
    self:_set_other_star_msg_btn_state(1)
  elseif panel_state == PANEL_STATE.WRITE_SELF_STAR_MSG then
    self:_show_write_self_star_msg()
  elseif panel_state == PANEL_STATE.VIEW_SELF_STAR_MSG_REPLIES then
    self:_show_check_self_star_msg_replies(guid)
    self:_set_other_star_msg_btn_state(1)
  elseif panel_state == PANEL_STATE.VIEW_FAVORITE_REPLY then
    self:_show_check_self_star_msg_favour_replies(guid, reply_id)
    self:_set_other_star_msg_btn_state(1)
  elseif panel_state == PANEL_FLOW.REFRESH_OTHER_STAR_MSG_WITHOUT_ENTER_ANIM then
    self:_show_check_other_star_msg()
    if self:_check_expire_next_4am() then
      return
    end
  end
end

function M:_set_panel_state(panel_state)
  self._cur_panel_state = panel_state
  if panel_state == PANEL_FLOW.REFRESH_OTHER_STAR_MSG_WITHOUT_ENTER_ANIM then
    return
  end
  self._state_group:SetState(panel_state)
end

function M:_set_self_title(obj, text_id)
  local title = social_module:get_self_display_title()
  if title == "" then
    title = UIUtil.get_text_by_id("MagicChatTable_NoName")
  end
  if string.is_valid(title) then
    UIUtil.set_text_by_id(obj, text_id, title)
  else
    UIUtil.set_text(obj, "")
  end
end

function M:_show_write_self_star_msg()
  self:_refresh_activity_tab_state()
  if self:_is_cur_write_tab_limit_reached() then
    self:play_write_check_reply_panel_anim("anui_magicchattablewritecheckreplypanel_in2")
  else
    self:play_write_check_reply_panel_anim("anui_magicchattablewritecheckreplypanel_in1")
  end
  self._reply_other_anim:Rebind()
  self._reply_other_anim:Update(0)
  self._reply_other_anim:SetTrigger("closed")
  self:_set_star_msg_type_icon_and_callback()
  self:_set_self_title(self._txt_title, "MagicChatTable_Type1_From")
end

function M:_refresh_activity_tab_state()
  if not magic_chat_module:is_in_activity() then
    self:_set_activity_tab_state(ACTIVITY_TAB.NO_ACTIVITY)
    return
  end
  if magic_chat_module:is_activity_joined() then
    self:_set_activity_tab_state(self:_get_normal_write_tab_state())
    self:_set_write_tab_toggle(false)
  else
    self:_set_activity_tab_state(ACTIVITY_TAB.TO_SELF_NOT_JOINED)
    self:_set_write_tab_toggle(true)
  end
end

function M:_set_write_tab_toggle(is_activity)
  self._tog_activity_write.isOn = is_activity
  self._tog_normal_write.isOn = not is_activity
end

function M:_get_write_to_self_tab_state()
  if magic_chat_module:is_activity_joined() then
    return ACTIVITY_TAB.TO_SELF_JOINED
  end
  return ACTIVITY_TAB.TO_SELF_NOT_JOINED
end

function M:_get_normal_write_tab_state()
  if magic_chat_module:get_self_publish_star_msg_limit() < 1 then
    return ACTIVITY_TAB.TO_OTHERS_LIMIT_REACHED
  end
  return ACTIVITY_TAB.TO_OTHERS
end

function M:_on_tog_activity_write_click(is_on)
  if not is_on then
    return
  end
  self:_set_activity_tab_state(self:_get_write_to_self_tab_state())
end

function M:_on_tog_normal_write_click(is_on)
  if not is_on then
    return
  end
  self:_set_activity_tab_state(self:_get_normal_write_tab_state())
end

function M:_set_activity_tab_state(tab_state)
  local prev_tab_state = self._cur_activity_tab_state
  self._cur_activity_tab_state = tab_state
  if is_write_to_self_tab(prev_tab_state) ~= is_write_to_self_tab(tab_state) then
    self:_store_write_draft(prev_tab_state)
    self:_restore_write_draft(tab_state)
  end
  local is_limit_reached = self:_is_cur_write_tab_limit_reached()
  if self._cur_panel_state == PANEL_STATE.WRITE_SELF_STAR_MSG or self._cur_panel_state == PANEL_STATE.SELF_PUBLISH_LIMIT_REACHED then
    self:_set_panel_state(is_limit_reached and PANEL_STATE.SELF_PUBLISH_LIMIT_REACHED or PANEL_STATE.WRITE_SELF_STAR_MSG)
  end
  if is_null(self._activity_tab_state) then
    Logger.LogError("MagicChatTable 写星念面板未绑定 _activity_tab_state，活动分页表现不生效")
  else
    self._activity_tab_state:SetState(tab_state)
  end
  if is_limit_reached then
    UIUtil.set_active(self._btn_publish, false)
    UIUtil.set_active(self._btn_change_type, false)
  end
  if is_limit_reached or is_write_to_self_tab(tab_state) then
    self:set_type_trans_state(false)
  end
  self:_refresh_time_state()
  self:_refresh_today_write_limit()
  self:_refresh_activity_desc(tab_state)
  if tab_state == ACTIVITY_TAB.NO_ACTIVITY then
    return
  end
  self:_refresh_activity_countdown()
  if tab_state == ACTIVITY_TAB.TO_SELF_JOINED then
    UIUtil.set_text(self._txt_activity_msg, magic_chat_module:get_activity_self_msg())
  end
end

function M:_refresh_time_state()
  local time_state
  if not magic_chat_module:is_in_activity() or not is_write_to_self_tab(self._cur_activity_tab_state) then
    time_state = TIME_STATE.NO_TIME
  elseif magic_chat_module:is_activity_joined() then
    time_state = TIME_STATE.PUBLISHED
  else
    time_state = TIME_STATE.NOT_PUBLISHED
  end
  if is_null(self._time_state) then
    Logger.LogError("MagicChatTable 写星念面板未绑定 _time_state，活动时间表现不生效")
    return
  end
  self._time_state:SetState(time_state)
end

function M:_refresh_activity_desc(tab_state)
  if is_null(self._txt_activity_desc) then
    return
  end
  if is_write_to_self_tab(tab_state) then
    UIUtil.set_text_by_id(self._txt_activity_desc, TEXT_ID_ACTIVITY_WRITE_TO_SELF_DESC)
    return
  end
  UIUtil.set_text_by_id(self._txt_activity_desc, "")
  UIUtil.set_text(self._txt_activity_desc, "")
end

function M:_get_cur_publish_limit()
  if self._cur_activity_tab_state == ACTIVITY_TAB.TO_SELF_NOT_JOINED then
    return magic_chat_module:get_activity_publish_limit()
  end
  return magic_chat_module:get_self_publish_star_msg_limit()
end

function M:_is_cur_write_tab_limit_reached()
  if self._cur_activity_tab_state == ACTIVITY_TAB.TO_SELF_JOINED then
    return false
  end
  return self:_get_cur_publish_limit() < 1
end

function M:_refresh_today_write_limit()
  UIUtil.set_text_by_id(self._txt_today_write_limit, "MagicChatTableCheckPage_txt_today_left_11", self:_get_cur_publish_limit())
end

function M:_refresh_activity_countdown()
  self._activity_countdown_timer = ACTIVITY_COUNTDOWN_REFRESH_INTERVAL
  UIUtil.set_text(self._txt_countdown, magic_chat_module:format_countdown(magic_chat_module:get_activity_countdown()))
end

function M:_tick_activity_countdown(deltaTime)
  if self._cur_activity_tab_state == ACTIVITY_TAB.NO_ACTIVITY then
    return
  end
  self._activity_countdown_timer = self._activity_countdown_timer - deltaTime
  if self._activity_countdown_timer > 0 then
    return
  end
  if not magic_chat_module:is_in_activity() then
    self:_set_activity_tab_state(ACTIVITY_TAB.NO_ACTIVITY)
    return
  end
  self:_refresh_activity_countdown()
end

function M:_set_star_msg_type_icon_and_callback()
  local star_msg_type_cfgs = magic_chat_module:get_star_msg_type_cfg()
  local first_type_id, first_type_cfg
  local slot = 0
  for _, entry in ipairs(star_msg_type_cfgs) do
    local type_id, cfg = entry.id, entry.cfg
    if cfg.eventid == 0 then
      slot = slot + 1
      do
        local tog = self._star_msg_type_togs[slot]
        if is_null(tog) then
          Logger.LogError("MagicChatTable 可选星念类型多于面板 toggle 数量，未展示的类型 id: " .. type_id)
          break
        end
        if first_type_id == nil then
          first_type_id = type_id
          first_type_cfg = cfg
        end
        local icon = UIUtil.find_cmpt(tog, "img_icon", typeof(ImageEx))
        local txt_type = UIUtil.find_cmpt(tog, "txt_type", typeof(TextEx))
        UIUtil.set_image(icon, cfg.viewiconpath, self:get_load_proxy())
        UIUtil.set_text(txt_type, cfg.typeicon)
        self:bind_callback(tog, function(is_on)
          if is_on then
            self._cyr_star_msg_type = type_id
            UIUtil.set_image(self._img_cur_select_type, cfg.iconpath, self:get_load_proxy())
            UIUtil.set_text(self._txt_type, cfg.typeicon)
            self:play_write_check_reply_panel_anim("anim_magicchattablewritecheckreplypanel_type_normal")
            self:set_type_trans_state(false)
          end
        end)
      end
    end
  end
  if first_type_cfg == nil then
    Logger.LogError("MagicChatTable 没有可供玩家选择的星念类型（eventid == 0）")
    return
  end
  if self._star_msg_type_togs[1].isOn then
    self._cyr_star_msg_type = first_type_id
    UIUtil.set_image(self._img_cur_select_type, first_type_cfg.iconpath, self:get_load_proxy())
    UIUtil.set_text(self._txt_type, first_type_cfg.typeicon)
  else
    self._star_msg_type_togs[1].isOn = true
  end
end

function M:_show_check_other_star_msg(is_play_anim)
  self:_end_switch_other_star_msg()
  self:_refresh_other_star_msg_list()
  local current_timestamp = TimeUtil.ServerUtcTimeSeconds
  local seconds_to_next_4am = CsUIUtil.SecondsToNext4AM()
  self._next_4am_timestamp = current_timestamp + seconds_to_next_4am
  if #self.show_other_people_star_msg_list < 1 then
    self:_set_panel_state(PANEL_STATE.OTHER_REPLY_LIMIT_REACHED)
    if is_play_anim then
      self:play_write_check_reply_panel_anim("anui_magicchattablewritecheckreplypanel_in2")
    end
    local days, hours = magic_chat_module:calculate_expiration(self._next_4am_timestamp)
    UIUtil.set_text_by_id(self._txt_day_receive_uplimit, "MagicChatTableCheckPage_txt_day_receive_uplimit_3", magic_chat_module:get_const_data().DailyPullFromOthersLimit, hours)
  else
    self:_set_panel_state(PANEL_STATE.VIEW_OTHER_STAR_MSG)
    if is_play_anim then
      self:play_write_check_reply_panel_anim("anui_magicchattablewritecheckreplypanel_in1")
    end
  end
  self._reply_other_anim:Rebind()
  self._reply_other_anim:Update(0)
  self._reply_other_anim:SetTrigger("closed")
  if #self.show_other_people_star_msg_list > 0 then
    self._cur_check_other_star_msg_index = 1
    self:_set_other_star_msg(self._cur_check_other_star_msg_index, false)
  end
end

function M:_set_other_star_msg(index, is_play_anim, direction)
  self:_refresh_other_star_msg_list()
  local guid = self.show_other_people_star_msg_list[index]
  local data = guid and magic_chat_module:get_other_people_star_msg_data_by_guid(guid)
  if not data then
    self:_end_switch_other_star_msg()
    return
  end
  if data then
    if self._cur_guid == guid then
      self:_end_switch_other_star_msg()
      return
    end
    self._cur_guid = guid
    self._cur_check_other_star_msg_index = index
    if is_play_anim then
      if direction == "right" then
        self:play_write_check_reply_panel_anim("anim_magicchat_right")
      else
        self:play_write_check_reply_panel_anim("anim_magicchat_left")
      end
    end
    if self._cur_check_other_star_msg_index > magic_chat_module:get_show_other_people_star_msg_limit() then
      self._cur_check_other_star_msg_index = magic_chat_module:get_show_other_people_star_msg_limit()
      self:_set_other_star_msg_btn_state(magic_chat_module:get_show_other_people_star_msg_limit())
    else
      self:_set_other_star_msg_btn_state(self._cur_check_other_star_msg_index)
    end
    local content = ""
    if data.ConfigId > 0 then
      local config = ExcelDataUtil.get_value(typeof(BStarMessagePullFallbackCfg), data.ConfigId)
      if config then
        content = config.content
      else
        Logger.LogError("MagicChatTable 找不到兜底星念配置，ConfigId: " .. tostring(data.ConfigId))
      end
    else
      content = data.Content
    end
    self.cur_check_text = content
    self._cur_report_target = content
    self._other_msg_text_pending_anim = is_play_anim == true
    self._cur_other_msg_translatable = data.ConfigId == 0
    if not is_play_anim then
      self:set_other_cur_check_text(self:_get_other_star_msg_display_text())
    end
    if self._cur_other_msg_translatable then
      self:_translate_other_star_msg(guid, content)
    end
    if not data.IsRead then
      CsMagicChatModuleUtil.MarkOtherPeopleStarMsgRead(guid)
    end
    local title = ""
    title = social_module:get_display_title_by_title_list(list_to_table(data.SenderTitleIdList), social_module:proto_gp_to_gender_tag(data.SenderGenderPreference))
    if title == "" then
      title = UIUtil.get_text_by_id("MagicChatTable_NoName")
    end
    UIUtil.set_text_by_id(self._txt_from_title, "MagicChatTable_Type1_From", title)
    self._cur_other_star_msg_title = title
    UIUtil.set_text(self._txt_cur_msg_index, "<size=60>" .. index .. "</size>/" .. magic_chat_module:get_show_other_people_star_msg_limit())
    local type_cfg = ExcelDataUtil.get_value(typeof(BStarMessageTypeCfg), data.TypeId)
    if type_cfg then
      UIUtil.set_image(self._img_type_icon, type_cfg.iconpath, self:get_load_proxy())
      UIUtil.set_text(self._txt_type_desc, type_cfg.typeicon)
    end
  end
end

local function stable_id_str(v)
  if type(v) == "number" then
    local i = math.tointeger(v)
    if i ~= nil then
      return tostring(i)
    end
  end
  return tostring(v)
end

function M:_other_msg_translation_key(guid)
  return "msg:" .. stable_id_str(guid)
end

function M:_self_reply_translation_key(msg_guid, reply_id)
  return "reply:" .. stable_id_str(msg_guid) .. ":" .. stable_id_str(reply_id)
end

function M:_is_translate_on()
  if not chat_module:is_translation_available() then
    return false
  end
  if self._translate_on == nil then
    self._translate_on = CsLocalSaveDataUtil.GetBool(LocalSaveID.StarMessageTranslateSwitch, STAR_MSG_TRANSLATE_DEFAULT_ON)
  end
  return self._translate_on == true
end

function M:_refresh_translate_toggle()
  if is_null(self._tog_transtion) then
    return
  end
  local available = chat_module:is_translation_available()
  UIUtil.set_active(self._tog_transtion, available)
  if available then
    self._tog_transtion:SetIsOnWithoutNotify(self:_is_translate_on())
  end
end

function M:_on_tog_translate_click(is_on)
  is_on = is_on == true
  self._translate_on = is_on
  CsLocalSaveDataUtil.SetBool(LocalSaveID.StarMessageTranslateSwitch, is_on)
  CsLocalSaveDataUtil.SaveAll()
  local state = self._cur_panel_state
  if state == PANEL_STATE.VIEW_OTHER_STAR_MSG or state == PANEL_STATE.REPLY_OTHER_STAR_MSG then
    if self._cur_guid == nil or is_null(self._txt_other_star_msg) then
      return
    end
    if not self._other_msg_text_pending_anim then
      self:set_other_cur_check_text(self:_get_other_star_msg_display_text())
    end
    if is_on and self._cur_other_msg_translatable then
      self:_translate_other_star_msg(self._cur_guid, self.cur_check_text)
    end
  elseif state == PANEL_STATE.VIEW_SELF_STAR_MSG_REPLIES or state == PANEL_STATE.VIEW_FAVORITE_REPLY then
    if self._cur_reply_data == nil or is_null(self._txt_self_reply_msg) then
      return
    end
    if not self._reply_text_pending_anim then
      self:set_reply_self_cur_check_text(self:_get_self_reply_display_text())
    end
    if is_on then
      self:_translate_self_reply(self._cur_msg_guid, self._cur_reply_id, self.cur_check_text)
    end
  end
end

function M:_get_cached_translation(key)
  local cached = self._translations[key]
  if cached == nil or cached.lang ~= (CsLocalizationManagerUtil.curLanguageStr or "") then
    return nil
  end
  return cached.text
end

function M:_request_translation(key, sdk_id, content, on_done)
  if not string.is_valid(content) or not self:_is_translate_on() then
    return
  end
  local lang = CsLocalizationManagerUtil.curLanguageStr or ""
  local cached = self._translations[key]
  if cached ~= nil and cached.lang == lang then
    return
  end
  if self._translating[key] then
    return
  end
  self._translating[key] = true
  translate_util.lite_translate_once(content, function(success, display_text, shield_type)
    self._translating[key] = nil
    if is_null(self.trans) then
      return
    end
    if (CsLocalizationManagerUtil.curLanguageStr or "") ~= lang then
      return
    end
    if table.count(self._translations) >= TRANSLATION_CACHE_LIMIT then
      self._translations = {}
    end
    if not success then
      if 0 < (shield_type or 0) then
        self._translations[key] = {lang = lang, text = nil}
      end
      return
    end
    self._translations[key] = {lang = lang, text = display_text}
    on_done()
  end, sdk_id)
end

function M:_get_other_star_msg_display_text()
  if not self:_is_translate_on() or self._cur_guid == nil then
    return self.cur_check_text
  end
  local translated = self:_get_cached_translation(self:_other_msg_translation_key(self._cur_guid))
  return translated or self.cur_check_text
end

function M:_translate_other_star_msg(guid, content)
  self:_request_translation(self:_other_msg_translation_key(guid), STAR_MSG_TRANSLATE_ID_PREFIX .. stable_id_str(guid), content, function()
    self:_apply_other_star_msg_translation(guid)
  end)
end

function M:_apply_other_star_msg_translation(guid)
  if self._cur_guid ~= guid or is_null(self._txt_other_star_msg) then
    return
  end
  if self._cur_panel_state ~= PANEL_STATE.VIEW_OTHER_STAR_MSG and self._cur_panel_state ~= PANEL_STATE.REPLY_OTHER_STAR_MSG then
    return
  end
  if self._other_msg_text_pending_anim then
    return
  end
  self:set_other_cur_check_text(self:_get_other_star_msg_display_text())
end

function M:_get_self_reply_display_text()
  if not self:_is_translate_on() or self._cur_msg_guid == nil or self._cur_reply_id == nil then
    return self.cur_check_text
  end
  local translated = self:_get_cached_translation(self:_self_reply_translation_key(self._cur_msg_guid, self._cur_reply_id))
  return translated or self.cur_check_text
end

function M:_begin_reply_text_anim(is_play_anim)
  self._reply_text_pending_anim = is_play_anim
  self._reply_text_anim_seq = (self._reply_text_anim_seq or 0) + 1
  if not is_play_anim then
    return
  end
  local seq = self._reply_text_anim_seq
  CsCoroutineManagerUtil.Invoke(REPLY_TXT_ANIM_TIMEOUT, function()
    if self._reply_text_anim_seq ~= seq or not self._reply_text_pending_anim then
      return
    end
    self._reply_text_pending_anim = false
    if is_null(self._txt_self_reply_msg) or self._cur_reply_data == nil then
      return
    end
    if self._cur_panel_state == PANEL_STATE.VIEW_SELF_STAR_MSG_REPLIES or self._cur_panel_state == PANEL_STATE.VIEW_FAVORITE_REPLY then
      self:set_reply_self_cur_check_text(self:_get_self_reply_display_text())
    end
  end)
end

function M:_translate_self_reply(msg_guid, reply_id, content)
  if msg_guid == nil or reply_id == nil then
    return
  end
  self:_request_translation(self:_self_reply_translation_key(msg_guid, reply_id), STAR_MSG_REPLY_TRANSLATE_ID_PREFIX .. stable_id_str(msg_guid) .. "_" .. stable_id_str(reply_id), content, function()
    self:_apply_self_reply_translation(msg_guid, reply_id)
  end)
end

function M:_apply_self_reply_translation(msg_guid, reply_id)
  if self._cur_msg_guid == nil or self._cur_reply_id == nil or is_null(self._txt_self_reply_msg) then
    return
  end
  if stable_id_str(self._cur_msg_guid) ~= stable_id_str(msg_guid) or stable_id_str(self._cur_reply_id) ~= stable_id_str(reply_id) then
    return
  end
  if self._cur_panel_state ~= PANEL_STATE.VIEW_SELF_STAR_MSG_REPLIES and self._cur_panel_state ~= PANEL_STATE.VIEW_FAVORITE_REPLY then
    return
  end
  if self._reply_text_pending_anim then
    return
  end
  self:set_reply_self_cur_check_text(self:_get_self_reply_display_text())
end

function M:_show_reply_other_star_msg()
  self:_set_self_title(self._txt_reply_title, "MagicChatTable_Type1_From")
  if string.is_valid(self._cur_other_star_msg_title) then
    UIUtil.set_text_by_id(self._txt_from_title, "MagicChatTable_Type1_To", self._cur_other_star_msg_title)
  else
    UIUtil.set_text(self._txt_from_title, "")
  end
end

function M:_show_check_self_star_msg_replies(guid)
  self:_end_switch_other_star_msg()
  magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.READ)
  self._cur_check_self_star_msg_reply_index = 1
  UIUtil.set_text(self._guid, guid)
  self._self_star_msg_replies = magic_chat_module:get_self_star_msg_replies_by_guid(guid)
  self:play_write_check_reply_panel_anim("anui_magicchattablewritecheckreplypanel_in2")
  if 1 > #self._self_star_msg_replies then
    self:_set_panel_state(PANEL_STATE.VIEW_UNREPLIED_SELF_STAR_MSG)
  end
  self._cur_msg_guid = guid
  local msg_data = magic_chat_module:GetSelfStarMsgData(guid)
  if msg_data then
    self._cur_msg_type_id = msg_data.TypeId
    self._cur_self_star_msg_expire_time = msg_data.ExpireTime
    UIUtil.set_text(self._txt_other_star_msg, msg_data.Content)
    if self._txt_other_star_msg.isTextOverflowing then
      self._first_arrow_state:SetState(ARROW_STATE.VISIBLE)
    else
      self._first_arrow_state:SetState(ARROW_STATE.HIDDEN)
    end
    local type_cfg = ExcelDataUtil.get_value(typeof(BStarMessageTypeCfg), self._cur_msg_type_id)
    if type_cfg then
      UIUtil.set_image(self._img_type_icon, type_cfg.iconpath, self:get_load_proxy())
      UIUtil.set_text(self._txt_type_desc, type_cfg.typeicon)
    end
  end
  self:_set_self_title(self._txt_from_title, "MagicChatTable_Type1_To")
  self:_set_self_msg_reply(1)
end

function M:_set_self_msg_reply(index, is_play_anim)
  self._cur_self_msg_reply_index = index
  local data = self._self_star_msg_replies[index]
  self._cur_reply_data = data
  if data then
    self._cur_reply_id = data.Id
    if self._cur_reply_data.IsLiked then
      self._ui_gift_state:SetState(GIFT_STATE.GIVEN)
    else
      self._ui_gift_state:SetState(GIFT_STATE.CAN_GIVE)
    end
    local title = ""
    title = social_module:get_display_title_by_title_list(list_to_table(data.FromTitleIdList), social_module:proto_gp_to_gender_tag(data.SenderGenderPreference))
    if data.IsRead then
      self._red_reply_read_point:ShowRedPoint(RedPointType.None)
    else
      self._red_reply_read_point:ShowRedPoint(RedPointType.NewRp)
      CsMagicChatModuleUtil.StarMessageReplyReadReq(data.Id, self._cur_msg_guid)
    end
    if title == "" then
      title = UIUtil.get_text_by_id("MagicChatTable_NoName")
    end
    UIUtil.set_text_by_id(self._txt_reply_msg_title, "MagicChatTable_Type1_From", title)
    self.cur_check_text = data.Content
    self._cur_report_target = data.Content
    self:_begin_reply_text_anim(is_play_anim == true)
    if not is_play_anim then
      self:set_reply_self_cur_check_text(self:_get_self_reply_display_text())
    end
    self:_translate_self_reply(self._cur_msg_guid, data.Id, data.Content)
    local type_cfg = ExcelDataUtil.get_value(typeof(BStarMessageTypeCfg), self._cur_msg_type_id)
    if type_cfg then
      UIUtil.set_image(self._img_type_icon, type_cfg.iconpath, self:get_load_proxy())
    end
    UIUtil.set_text(self._txt_reply_num, index .. "/" .. #self._self_star_msg_replies)
    self:_set_favour_toggle_without_notify(data.IsInFavorites)
  end
end

function M:_show_check_self_star_msg_favour_replies(guid, reply_id)
  magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.READ)
  self._cur_msg_guid = guid
  self._cur_reply_id = reply_id
  local msg_data = magic_chat_module:GetSelfStarMsgData(guid)
  self._cur_self_star_msg_expire_time = msg_data and msg_data.ExpireTime or nil
  if msg_data then
    self._cur_msg_type_id = msg_data.TypeId
    UIUtil.set_text(self._txt_other_star_msg, msg_data.Content)
    local type_cfg = ExcelDataUtil.get_value(typeof(BStarMessageTypeCfg), self._cur_msg_type_id)
    if type_cfg then
      UIUtil.set_image(self._img_type_icon, type_cfg.iconpath, self:get_load_proxy())
    end
  end
  self:_set_self_title(self._txt_from_title, "MagicChatTable_Type1_To")
  local reply_data = magic_chat_module:get_self_star_msg_reply_favour_data_by_guid(guid)[reply_id]
  self._cur_reply_data = reply_data
  self._cur_report_target = reply_data and reply_data.Content or ""
  if reply_data then
    if self._cur_reply_data.IsLiked then
      self._ui_gift_state:SetState(GIFT_STATE.GIVEN)
    else
      self._ui_gift_state:SetState(GIFT_STATE.CAN_GIVE)
    end
    local title = ""
    title = social_module:get_display_title_by_title_list(list_to_table(reply_data.FromTitleIdList), social_module:proto_gp_to_gender_tag(reply_data.SenderGenderPreference))
    if title == "" then
      title = UIUtil.get_text_by_id("MagicChatTable_NoName")
    end
    self.cur_check_text = reply_data.Content
    self:_begin_reply_text_anim(false)
    self:set_reply_self_cur_check_text(self:_get_self_reply_display_text())
    UIUtil.set_text_by_id(self._txt_reply_msg_title, "MagicChatTable_Type1_From", title)
    self:_set_favour_toggle_without_notify(reply_data.IsInFavorites)
    self:_translate_self_reply(guid, reply_id, reply_data.Content)
  end
end

function M:_check_expire_for_favorite_editable_op()
  if self._cur_panel_state == PANEL_STATE.VIEW_FAVORITE_REPLY then
    return false
  end
  return self:_check_self_star_msg_expire_time()
end

function M:_set_favour_toggle_without_notify(is_on)
  if is_null(self._tog_favour) then
    return
  end
  if self._tog_favour.SetIsOnWithoutNotify ~= nil then
    self._tog_favour:SetIsOnWithoutNotify(is_on == true)
  else
    self._tog_favour.isOn = is_on == true
  end
end

function M:_check_self_star_msg_expire_time()
  if self._cur_self_star_msg_expire_time and self._cur_self_star_msg_expire_time < TimeUtil.ServerUtcTimeSeconds then
    self:set_active(false)
    self.holder:set_panel_state(MAIN_PAGE_STATE.HOME)
    UIUtil.show_tips_by_text_id("MagicChatTable_Type1_OutofDates")
    return true
  end
  return false
end

function M:play_write_check_reply_panel_anim(anim_name, callback)
  self._animation_helper:Play(anim_name, function()
    if callback then
      callback()
    end
  end)
end

return M
