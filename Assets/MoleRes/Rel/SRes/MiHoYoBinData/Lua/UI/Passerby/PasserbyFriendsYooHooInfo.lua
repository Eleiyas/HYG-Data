local M = G.Class("PasserbyFriendsYooHooInfo", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Passerby/PasserbyFriendsYooHooInfo"
  self.config.type = EUIType.Dialog
  self._is_send = false
  self._last_uid = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._passerby_cfg = ExcelDataUtil.get_value(typeof(BPasserByConstantCfg), 1)
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh()
end

function M:on_disable()
  base.on_disable(self)
  self._last_uid = self._uid or 0
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_item_info, pack(self, M._on_btn_item_info_click))
  self:bind_callback(self._btn_send, pack(self, M._on_btn_send_click))
  self:bind_callback(self._btn_go_to_send, pack(self, M._on_btn_go_to_send_click))
  self:bind_callback(self._btn_no, pack(self, M._on_btn_no_click))
  self:bind_callback(self._btn_yes, pack(self, M._on_btn_yes_click))
  if self.binder and self._inputfield then
    self.binder:BindViewCallback(self._inputfield.transform, EventTriggerType.PointerClick, pack(self, M._on_inputfield_click))
  end
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_more, pack(self, M._on_btn_more_click))
end

function M:_on_btn_item_info_click()
end

function M:_on_inputfield_click()
  local is_blocked = social_module:is_friend_request_blocked()
  self:_refresh_inputfield_edit_state(is_blocked)
  if is_blocked then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
end

function M:_refresh_inputfield_edit_state(is_blocked)
  if not self._inputfield then
    return
  end
  self._inputfield.readOnly = is_blocked
  self._inputfield.interactable = not is_blocked
  if is_blocked and self._inputfield.DeactivateInputField ~= nil then
    self._inputfield:DeactivateInputField()
  end
end

function M:_on_btn_send_click()
  local str = self._inputfield.text
  if not string.is_valid(str) then
    UIUtil.show_tips_by_text_id("PASSER_EMPTY_CONTENT")
    return
  end
  if social_module:is_friend(self._uid) then
    UIUtil.show_tips_by_text_id("PASSER_FRIEND_ALREADY")
    return
  end
  if social_module:is_friend(self._uid) then
    UIUtil.show_tips_by_text_id("PASSER_BY_ADD_AGAIN")
    return
  end
  local is_sent
  if CsSocialModuleUtil.IsPasserbyFriend(self._uid) then
    is_sent = social_module:add_friend_req(self._uid, AddFriendSourceType.None, FriendAddType.PasserBySendLetter, str)
  else
    is_sent = social_module:add_friend_req(self._uid, AddFriendSourceType.None, FriendAddType.DirectAdd, str)
  end
  if is_sent then
    self:close_self()
  end
end

function M:_on_btn_go_to_send_click()
  local info = CsSocialModuleUtil.GetPasserByBriefInfoByUid(self._uid)
  if is_null(info) then
    return
  end
  if social_module:try_block_friend_request_with_tip() then
    return
  end
  if not CsSocialModuleUtil.PasserbySignalStrengthIsMax(self._uid) then
    CsSocialModuleUtil.PasserByFillSignalReq(self._uid)
  end
  local scene_info = info.SceneInfo
  if is_null(scene_info) then
    return
  end
  if not scene_info:InWorldByUid(self._uid) and not scene_info:InPublicWorld() then
    if not is_null(scene_info.PlayerScene) then
      social_module:request_visit_player_current_scene(social_module.social_transport_entry_source.passerby_friend_yoo_hoo, self._uid, scene_info.SceneId, scene_info.PlayerScene.OwnerUid)
    end
    return
  end
  local scene_name = ""
  if not_null(scene_info.PlayerScene) then
    scene_name = info.MainLandName .. UIUtil.get_text_by_id("MainStarName_Road")
  else
    scene_name = level_module:get_world_display_name(scene_info.SceneId)
    if scene_name.ToStringExplicit then
      scene_name = scene_name:ToStringExplicit()
    end
  end
  social_module:set_target_uid(self._uid)
  social_module:request_visit_player_current_scene(social_module.social_transport_entry_source.passerby_friend_yoo_hoo, self._uid, scene_info.SceneId, nil)
  self:close_self()
end

function M:_on_btn_no_click()
  social_module:friend_request_op_req(self._uid, FriendRequestOp.Refuse)
  self:close_self()
end

function M:_on_btn_yes_click()
  if #social_module:get_friend_info_tbl() >= social_module.friend_num_upper_limmt then
    UIUtil.show_tips_by_text_id("Friend_Full_Text")
    return
  end
  social_module:friend_request_op_req(self._uid, FriendRequestOp.Accept)
  self:close_self()
end

function M:_on_btn_more_click()
  local message = self._inputfield.text
  if self._info.letter_text ~= nil then
    message = self._info.letter_text
  end
  local menus = {
    {
      desc = UIUtil.get_text_by_id("BEST_FRIEND_EDIT_REPORT"),
      valid = true,
      close = true,
      call_back_action = function()
        report_module:open_report_page({
          target = report_module.report_target.friend_request,
          player_name = self._info.nick_name,
          target_uid = self._uid,
          target_message = message,
          over_callback = function()
            self:close_self()
          end
        })
      end
    }
  }
  local menus_data = {
    show_position = CsUIUtil.CalculateCanvasLocalPosition(self._btn_more.transform, UIManagerInstance.canvas_rect, 0.5, 1),
    menus = menus,
    state = 1
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_refresh()
  local extra_data = self:get_extra_data()
  self._is_send = extra_data.is_send
  self._info = extra_data.info
  self._uid = extra_data.uid
  self:_refresh_ui()
end

function M:_refresh_ui()
  if self._last_uid ~= self._uid then
    self._inputfield.text = UIUtil.get_text_by_id("PASSER_BY_FRIEND_REQUEST_TEXT")
  end
  UIUtil.set_active(self._btn_more, not self._is_send)
  if self._is_send then
    self:_refresh_send_ui()
  else
    self:_refresh_receive_ui()
  end
end

function M:_refresh_send_ui()
  self:_refresh_inputfield_edit_state(social_module:is_friend_request_blocked())
  local is_online = false
  local info = CsSocialModuleUtil.GetPasserByBriefInfoByUid(self._uid)
  if not_null(info) then
    is_online = info.IsOnline
  end
  self._state_group_type:SetState(0)
  UIUtil.set_active(self._btn_go_to_send, CsSocialModuleUtil.IsPasserbyFriend(self._uid) and is_online)
  UIUtil.set_text(self._txt_day, string.format(UIUtil.get_text_by_id("Passerby_Friends_Application_Deadline"), self._passerby_cfg.friendapplicationdurationdays))
end

function M:_refresh_receive_ui()
  self._state_group_type:SetState(1)
  UIUtil.set_text(self._txt_content, self._info.letter_text)
  UIUtil.set_text(self._txt_day, string.format(UIUtil.get_text_by_id("Passerby_Friends_Application_Deadline"), self._passerby_cfg.friendapplicationdurationdays))
end

return M
