local M = G.Class("RequestConnectBFDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "/UI/Social/PlayerIntimacyRequestConnectInfo"
  self.config.type = EUIType.Dialog
  self._is_close = false
  self.config.input_penetrate = false
  self._request_in_progress = false
  self._count_tween = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:refresh_view()
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:on_disable()
  self._request_in_progress = false
  self:_cancel_count_down()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.bestie_relation_reject, function(data)
    if data.uid == self._extra_data.uid then
      self:_cancel_count_down()
      self._state_group_friend:SetState(2)
      CsCoroutineManagerUtil.Invoke(1, function()
        self:close_self()
      end)
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.bestie_relation_receive, function(data)
    if data.uid == self._extra_data.uid then
      self:_cancel_count_down()
      self._state_group_friend:SetState(1)
      CsCoroutineManagerUtil.Invoke(1, function()
        self:close_self()
      end)
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_request, pack(self, M._on_request_btn_click))
  self:bind_callback(self._btn_cancel, pack(self, M._on_cancel_btn_click))
end

function M:refresh_view()
  self._request_in_progress = false
  self._state_group_panel:SetState(0)
  local self_name = player_module:get_player_name()
  UIUtil.set_text(self._txt_name_player, self_name)
  player_module:set_player_icon(self._img_player_head, self:get_load_proxy())
  local extra_data = self:get_extra_data()
  self.friend_data = extra_data
  self:_set_head_icon()
  UIUtil.set_text(self._txt_name_friend, extra_data.nick_name)
end

function M:_set_head_icon()
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self.friend_data.avatar_id)
  if head_cfg then
    UIUtil.set_image(self._img_friend_head, head_cfg.respath, self:get_load_proxy())
  end
end

function M:_on_request_btn_click()
  if self._request_in_progress then
    return
  end
  if GameplayUtilities_Avatar.IsLocalPlayerInBestFriendBoating() then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_RITUAL_JOIN_BLOCKED")
    return
  end
  if self.friend_data:get_bestie_remove_cd_left_seconds() > 0 then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_RITUAL_CD_WARNING")
    return
  end
  if friend_level_module:check_reach_best_friend_limit() then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_FAIL_HOST_LIMIT")
    return
  end
  local friend_uid = self.friend_data.uid
  self._request_in_progress = true
  
  local function proceed()
    if not (self._request_in_progress and self:is_showing() and self.friend_data) or self.friend_data.uid ~= friend_uid then
      return
    end
    if GameplayUtilities_Avatar.IsLocalPlayerInBestFriendBoating() then
      self._request_in_progress = false
      UIUtil.show_tips_by_text_id("BEST_FRIEND_RITUAL_JOIN_BLOCKED")
      return
    end
    self:_send_connect_bf_request()
    self._state_group_panel:SetState(1)
    self._state_group_friend:SetState(0)
    self._state_group_player:SetState(1)
    self:_do_count_down()
    self._request_in_progress = false
  end
  
  if CsAiQueueModuleUtil.IsNull() then
    proceed()
    return
  end
  CsAiQueueModuleUtil.ResolveMatchConflictsBeforeLeave(function(success)
    if success then
      proceed()
    elseif self._request_in_progress and self:is_showing() and self.friend_data and self.friend_data.uid == friend_uid then
      self._request_in_progress = false
    end
  end)
end

function M:_on_cancel_btn_click()
  if self._request_in_progress then
    return
  end
  self:close_self()
end

function M:_send_connect_bf_request()
  social_module:bestie_relation_change_req(self.friend_data.uid, FriendRelationChangeType.FriendRelationBestApply)
end

function M:_do_count_down()
  local count_down_time = 11
  self._count_tween = DOTween.To(function(value)
    self._waiting_progress.value = value
  end, 1, 0, count_down_time):OnComplete(function()
    self._state_group_friend:SetState(2)
    CsCoroutineManagerUtil.Invoke(1, function()
      self:close_self()
    end)
  end)
end

function M:_on_receive_request_confirm(is_agree)
  local friend_state = is_agree and 1 or 2
  self._state_group_friend:SetState(friend_state)
  if self._count_tween then
    self._count_tween:Kill()
  end
  CsCoroutineManagerUtil.Invoke(1, function()
    self:close_self()
    if is_agree then
      UIUtil.show_tips_by_text_id("BestFriend_Accept_Connect")
    else
      UIUtil.show_tips_by_text_id("BestFriend_Reject_Connect")
    end
  end)
end

function M:_cancel_count_down()
  if self._count_tween then
    self._count_tween:Kill()
    self._count_tween = nil
  end
end

return M
