local M = G.Class("MagicChatTableMainPage", G.UIWindow)
local base = G.UIWindow
local UI_STATE = magic_chat_module.UI_STATE
local MAIN_PAGE_STATE = UI_STATE.MAIN_PAGE
local WRITE_CHECK_REPLY_STATE = UI_STATE.WRITE_CHECK_REPLY
local WRITE_CHECK_REPLY_FLOW = UI_STATE.WRITE_CHECK_REPLY_FLOW
local REPUTATION_STATE_BY_LEVEL = UI_STATE.REPUTATION_BY_LEVEL
local ACTIVITY_STATE = UI_STATE.ACTIVITY

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MagicChatTable/MagicChatTableMainPage"
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._panel_cls = {
    self_star_msg = "UI/MagicChatTable/MagicChatTableSelfStarMsgPanel",
    write_check_reply_star_msg = "UI/MagicChatTable/MagicChatTableWriteCheckReplyPanel"
  }
  self._prefab_path = {
    self_star_msg = self._trans_self_star_msg,
    write_check_reply_star_msg = self._trans_write_check_reply
  }
  self._panels = {self_star_msg = nil, write_check_reply_star_msg = nil}
  self._publish_tips_default_text_id = "MagicChatTableCheckPage_Text_12"
end

function M:on_enable()
  base.on_enable(self)
  social_module:get_player_title_data()
  UIUtil.set_active(self._trans_intro, false)
  self:set_panel_state(MAIN_PAGE_STATE.HOME)
  local reputation_state = REPUTATION_STATE_BY_LEVEL[CsMagicChatModuleUtil.GetReputationLevel()]
  if reputation_state ~= nil then
    self._reputation_state:SetState(reputation_state)
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.change_magic_chat_main_page_state, function(state)
    self:set_panel_state(state)
  end)
  self:add_evt_listener(EventID.AnimationEventTrigger, function(eventName)
    if eventName == "magicchat_publish_out" then
      magic_chat_module:unlock_input_for_ui_anim()
      self:set_panel_state(MAIN_PAGE_STATE.HOME)
    elseif eventName == "magicchat_floweradd_add" then
      local last_current_num, cur_current_num = magic_chat_module:get_last_current_favor_num()
      UIUtil.set_text(self._txt_good_num, cur_current_num)
    elseif eventName == "magicchat_reply_other_close" then
      self:set_reply_close_anim_state(false)
      if self._panels.write_check_reply_star_msg then
        self._panels.write_check_reply_star_msg:_set_panel_state(WRITE_CHECK_REPLY_STATE.VIEW_OTHER_STAR_MSG)
      end
    elseif eventName == "magicchat_chat_reply" then
      magic_chat_module:unlock_input_for_ui_anim()
      if self._panels.write_check_reply_star_msg then
        self._panels.write_check_reply_star_msg:refresh_ui(WRITE_CHECK_REPLY_FLOW.REFRESH_OTHER_STAR_MSG_WITHOUT_ENTER_ANIM)
      end
    end
  end)
  self:add_evt_listener(EventID.SelfStarMsgRepliesNew, function()
    if magic_chat_module:get_self_star_msg_not_read_reply_count() > 0 then
      self._red_point_self_msg:ShowNumRedPoint(magic_chat_module:get_self_star_msg_not_read_reply_count())
    else
      self._red_point_self_msg:ShowRedPoint(RedPointType.None)
    end
  end)
  self:add_evt_listener(EventID.SelfStarMsgRemove, pack(self, M._on_self_star_msg_remove))
  self:add_evt_listener(EventID.OtherPeopleStarMsgRemove, pack(self, M._on_other_people_star_msg_pull))
  self:add_evt_listener(EventID.SelfStarMsgRepliesRemove, pack(self, M._on_self_star_msg_remove))
  self:add_evt_listener(EventID.StarMessageDeskStateSitLooping, function()
    magic_chat_module:set_can_read_write(true)
    magic_chat_module:switch_next_atl()
  end)
  self:add_evt_listener(EventID.StarMessageDeskStateReadLooping, function()
  end)
  self:add_evt_listener(EventID.StarMessageDeskStateWriteLooping, function()
  end)
  self:add_evt_listener(EventID.StarMessageChangeLetterOver, function()
  end)
  self:add_evt_listener(EventID.StarMessageAddFlowerSuccess, function()
    self:play_main_page_anim("anim_magicchat_flower_add")
  end)
  self:add_lua_listener(lua_event_module.event_type.on_check_self_star_msg_replies, function(data)
    if not self._panels.write_check_reply_star_msg then
      self._panels.write_check_reply_star_msg = self:add_panel(self._panel_cls.write_check_reply_star_msg, self._prefab_path.write_check_reply_star_msg)
    end
    self:set_panel_state(MAIN_PAGE_STATE.WRITE_CHECK_REPLY, true)
    self._panels.write_check_reply_star_msg:set_active(true)
    self._panels.write_check_reply_star_msg:refresh_ui(data.type, data.guid)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_checkself_star_msg_collect_replies, function(data)
    if not self._panels.write_check_reply_star_msg then
      self._panels.write_check_reply_star_msg = self:add_panel(self._panel_cls.write_check_reply_star_msg, self._prefab_path.write_check_reply_star_msg)
    end
    self:set_panel_state(MAIN_PAGE_STATE.WRITE_CHECK_REPLY, true)
    self._panels.write_check_reply_star_msg:set_active(true)
    self._panels.write_check_reply_star_msg:refresh_ui(data.type, data.guid, data.id)
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_show_intro, pack(self, M._on_btn_show_intro_click))
  self:bind_callback(self._btn_close_intro, pack(self, M._on_btn_close_intro_click))
  self:bind_callback(self._btn_self_msg, pack(self, M._on_btn_self_msg_click))
  self:bind_callback(self._btn_other_msg, pack(self, M._on_btn_other_msg_click))
  self:bind_callback(self._btn_write_msg, pack(self, M._on_btn_write_msg_click))
  self:bind_callback(self._btn_activity_write, pack(self, M._on_btn_write_msg_click))
  self:bind_callback(self._btn_bg, pack(self, M._on_btn_bg_click))
  self:bind_callback(self._btn_title, pack(self, M._on_btn_title_click))
end

function M:_on_btn_title_click()
  UIManagerInstance:open("UI/MagicChatTable/MagicChatTableTitleDialog")
end

function M:_on_btn_bg_click()
  if self._panels.write_check_reply_star_msg then
    self._panels.write_check_reply_star_msg:set_type_trans_state(false)
  end
end

function M:_on_btn_close_click()
  self:close_self()
  magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.CANCEL)
end

function M:_on_btn_show_intro_click()
  common_ui_module:show_introduction_dialog(common_ui_module.introduction_dialog_type.megic_chat_table)
end

function M:_on_btn_close_intro_click()
  UIUtil.set_active(self._trans_intro, false)
end

function M:_on_btn_self_msg_click()
  if self._panels.self_star_msg then
    self:set_panel_state(MAIN_PAGE_STATE.SELF_STAR_MSG)
    self._panels.self_star_msg:set_active(true)
    self._panels.self_star_msg:refresh_ui(true)
    return
  end
  self._panels.self_star_msg = self:add_panel(self._panel_cls.self_star_msg, self._prefab_path.self_star_msg)
  self:set_panel_state(MAIN_PAGE_STATE.SELF_STAR_MSG)
  self._panels.self_star_msg:set_active(true)
  self._panels.self_star_msg:refresh_ui(true)
end

function M:_on_btn_other_msg_click()
  if CsMagicChatModuleUtil.CanReplyMessage() then
    UIUtil.show_tips_by_text_id("ReputationTooLowCantJoin")
    return
  end
  magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.READ)
  if self._panels.write_check_reply_star_msg then
    self:set_panel_state(MAIN_PAGE_STATE.WRITE_CHECK_REPLY)
    self._panels.write_check_reply_star_msg:set_active(true)
    self._panels.write_check_reply_star_msg:refresh_ui(WRITE_CHECK_REPLY_STATE.VIEW_OTHER_STAR_MSG)
    return
  end
  self._panels.write_check_reply_star_msg = self:add_panel(self._panel_cls.write_check_reply_star_msg, self._prefab_path.write_check_reply_star_msg)
  self:set_panel_state(MAIN_PAGE_STATE.WRITE_CHECK_REPLY)
  self._panels.write_check_reply_star_msg:set_active(true)
  self._panels.write_check_reply_star_msg:refresh_ui(WRITE_CHECK_REPLY_STATE.VIEW_OTHER_STAR_MSG)
end

function M:_on_btn_write_msg_click()
  if CsMagicChatModuleUtil.CanPublishMessage() then
    UIUtil.show_tips_by_text_id("ReputationTooLowCantJoin")
    return
  end
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseStarMsgPublish) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.WRITE)
  if self._panels.write_check_reply_star_msg then
    self:set_panel_state(MAIN_PAGE_STATE.WRITE_CHECK_REPLY)
    self._panels.write_check_reply_star_msg:set_active(true)
    self._panels.write_check_reply_star_msg:refresh_ui(WRITE_CHECK_REPLY_STATE.WRITE_SELF_STAR_MSG)
    return
  end
  self._panels.write_check_reply_star_msg = self:add_panel(self._panel_cls.write_check_reply_star_msg, self._prefab_path.write_check_reply_star_msg)
  self:set_panel_state(MAIN_PAGE_STATE.WRITE_CHECK_REPLY)
  self._panels.write_check_reply_star_msg:set_active(true)
  self._panels.write_check_reply_star_msg:refresh_ui(WRITE_CHECK_REPLY_STATE.WRITE_SELF_STAR_MSG)
end

function M:_refresh_ui()
  local last_current_num, cur_current_num = magic_chat_module:get_last_current_favor_num()
  UIUtil.set_text(self._txt_good_num, last_current_num)
  if last_current_num < cur_current_num then
    CsMagicChatModuleUtil.StarMessageTotalFavorShownReq()
  end
  if magic_chat_module:get_self_star_msg_not_read_reply_count() > 0 then
    self._red_point_self_msg:ShowNumRedPoint(magic_chat_module:get_self_star_msg_not_read_reply_count())
  else
    self._red_point_self_msg:ShowRedPoint(RedPointType.None)
  end
  self:_refresh_activity_state()
end

function M:_refresh_activity_state()
  if magic_chat_module:is_in_activity() then
    self._activity_state:SetState(ACTIVITY_STATE.IN_ACTIVITY)
  else
    self._activity_state:SetState(ACTIVITY_STATE.NO_ACTIVITY)
  end
end

function M:refresh_self_star_msg_panel(is_publish)
  if self._panels.self_star_msg then
    self:set_panel_state(MAIN_PAGE_STATE.SELF_STAR_MSG, true)
    self._panels.self_star_msg:set_active(true)
    self._panels.self_star_msg:refresh_ui(is_publish)
    return
  end
  self._panels.self_star_msg = self:add_panel(self._panel_cls.self_star_msg, self._prefab_path.self_star_msg)
  self:set_panel_state(MAIN_PAGE_STATE.SELF_STAR_MSG, true)
  self._panels.self_star_msg:set_active(true)
  self._panels.self_star_msg:refresh_ui(is_publish)
end

function M:_on_self_star_msg_remove()
  local reply_panel = self._panels.write_check_reply_star_msg
  if not reply_panel or is_null(reply_panel.trans) or not reply_panel.trans.gameObject.activeInHierarchy then
    return
  end
  local panel_state = reply_panel._cur_panel_state
  if panel_state ~= WRITE_CHECK_REPLY_STATE.VIEW_SELF_STAR_MSG_REPLIES and panel_state ~= WRITE_CHECK_REPLY_STATE.VIEW_FAVORITE_REPLY and panel_state ~= WRITE_CHECK_REPLY_STATE.VIEW_UNREPLIED_SELF_STAR_MSG then
    return
  end
  self:_return_to_main_page()
end

function M:_on_other_people_star_msg_pull()
  local reply_panel = self._panels.write_check_reply_star_msg
  if not reply_panel or is_null(reply_panel.trans) or not reply_panel.trans.gameObject.activeInHierarchy then
    return
  end
  local panel_state = reply_panel._cur_panel_state
  if panel_state ~= WRITE_CHECK_REPLY_STATE.VIEW_OTHER_STAR_MSG and panel_state ~= WRITE_CHECK_REPLY_STATE.REPLY_OTHER_STAR_MSG and panel_state ~= WRITE_CHECK_REPLY_FLOW.REFRESH_OTHER_STAR_MSG_WITHOUT_ENTER_ANIM then
    return
  end
  self:_return_to_main_page()
end

function M:_return_to_main_page()
  magic_chat_module:switch_atl(magic_chat_module.ATL_STATE.SIT)
  if self._panels.write_check_reply_star_msg then
    self._panels.write_check_reply_star_msg:set_active(false)
  end
  if self._panels.self_star_msg then
    self._panels.self_star_msg:set_active(false)
  end
  self:set_panel_state(MAIN_PAGE_STATE.HOME)
end

function M:set_panel_state(panel, not_play_anim)
  if panel == MAIN_PAGE_STATE.HOME then
    self:_refresh_ui()
  end
  self._panel_state_group:SetState(panel)
  if (panel == MAIN_PAGE_STATE.WRITE_CHECK_REPLY or panel == MAIN_PAGE_STATE.SELF_STAR_MSG) and not not_play_anim then
    self._animator:SetTrigger("hide")
  end
end

function M:play_main_page_anim(anim_name, callback)
  self._animation_helper:Play(anim_name, function()
    if callback then
      callback()
    end
  end)
end

function M:set_publish_tips_text_id(text_id)
  if is_null(self._txt_publish_tips) then
    Logger.LogError("MagicChatTable 主页面未绑定 _txt_publish_tips，发布成功演出的活动文案不生效")
    return
  end
  text_id = text_id or self._publish_tips_default_text_id
  if not string.is_valid(text_id) then
    return
  end
  UIUtil.set_text_by_id(self._txt_publish_tips, text_id)
end

function M:set_reply_close_anim_state(state)
  self.__reply_close_anim_playing = state
end

function M:is_reply_close_anim_playing()
  return self.__reply_close_anim_playing
end

return M
