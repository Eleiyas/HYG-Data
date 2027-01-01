local M = G.Class("PlayerCardDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Dialogue/PlayerCardDialog"
  self.config.type = EUIType.Dialog
  self.config.player_ctrl_cfg = {
    ctrl_cfg = {
      move = false,
      camera = false,
      ability = false
    }
  }
end

function M:on_create()
  base.on_create(self)
  self:add_btn_listener()
  UIUtil.set_active(self._btn_card, false)
end

function M:on_enable()
  base.on_enable(self)
  local player_data = self:get_extra_data()
  if is_null(player_data) then
    return
  end
  self._player_data = player_data
  self:_refresh_view()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:add_btn_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_friend, pack(self, M._on_btn_friend_click))
  self:bind_callback(self._btn_interactive, pack(self, M._on_btn_interactive_click))
  self:bind_callback(self._btn_invitealong, pack(self, M._on_btn_invitealong_click))
end

function M:is_filtered_by_companion()
  if CsGameplayUtilitiesReactionUtil.IsInMutualBenefitTrain() then
    UIUtil.show_tips_by_text_id("FRIEND_COMPANION_HOST_IN_COMPANION")
    return true
  end
  if not_null(self._player_data) and CsGameplayUtilitiesReactionUtil.IsTargetInMutualBenefitTrain(self._player_data.PlayerGuid) then
    UIUtil.show_tips_by_text_id("FRIEND_COMPANION_IN_COMPANION")
    return true
  end
  return false
end

function M:_on_btn_invitealong_click()
  local is_friend = CsSocialModuleUtil.IsFirend(self._player_data.PlayerUid)
  if not is_friend then
    UIUtil.show_tips_by_text_id("FRIEND_COMPANION_UNLOCK_CONDITION")
    return
  end
  if not self:is_filtered_by_companion() then
    CsGameplayUtilitiesReactionUtil.StartMutualBenefitTrain(self._player_data.PlayerGuid)
  end
  self:close_self()
end

function M:_on_btn_friend_click()
  if self:is_filtered_by_companion() then
    self:close_self()
    return
  end
  if CsSocialModuleUtil.IsPasserbyFriend(self._player_data.PlayerUid) then
    if CsSocialModuleUtil.IsFriendRequestingByUid(self._player_data.PlayerUid) then
      UIUtil.show_tips_by_text_id("PASSER_BY_FRIEND_WAIT")
      return
    end
    if #social_module:get_friend_info_tbl() >= social_module.friend_num_upper_limmt then
      UIUtil.show_tips_by_text_id("Friend_Full_Text")
      return
    end
    if CsSocialModuleUtil.PasserbySignalStrengthIsMax(self._player_data.PlayerUid) then
      CsSocialModuleUtil.SendFlowerToFriend(player_module:get_player_uid(), self._player_data.PlayerUid)
    else
      social_module:open_add_friend_confirm_info(self._player_data.PlayerUid, true, self._player_data.Nickname)
    end
    self:close_self()
  elseif CsSocialModuleUtil.IsFirend(self._player_data.PlayerUid) then
    return
  else
    CsSocialModuleUtil.ScanPasserByQrCode(player_module:get_player_uid(), self._player_data.PlayerUid)
    self:close_self()
  end
end

function M:_on_btn_interactive_click()
  self:close_self()
  if not self:is_filtered_by_companion() then
    UIManagerInstance:open("UI/ChatAction/ChatActionDialog", {
      player_data = self._player_data
    })
  end
end

function M:_on_btn_close_click()
  self:close_self()
end

function M:_refresh_view()
  UIUtil.set_text(self._txt_name, self._player_data.Nickname)
  local avatar_info = self._player_data.AvatarInfo
  local avatar_id = avatar_info and avatar_info.AvatarId or 1
  local avatar_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if not_null(avatar_cfg) then
    UIUtil.set_image(self._img_head, avatar_cfg.respath, self:get_load_proxy())
  end
  local is_passerby_friend = CsSocialModuleUtil.IsPasserbyFriend(self._player_data.PlayerUid)
  local is_friend = CsSocialModuleUtil.IsFirend(self._player_data.PlayerUid)
  UIUtil.set_active(self._btn_friend, is_passerby_friend or not is_friend)
  if is_passerby_friend then
    UIUtil.set_text_by_id(self._txt_friend, "PASSER_ADD_FRIEND")
  elseif not is_friend then
    UIUtil.set_text_by_id(self._txt_friend, "Action_Button_Text1")
  end
end

return M
