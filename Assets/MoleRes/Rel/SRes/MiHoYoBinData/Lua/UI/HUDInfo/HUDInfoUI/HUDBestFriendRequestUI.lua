local M = G.Class("HUDBestFriendRequestUI", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Social/PlayerIntimacyConfirmDialog"
  self._is_close = false
  self._agree_resolve_token = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  local from_uid = self._extra_data.uid
  self._friend_data = social_module:get_friend_info_by_uid(from_uid)
  if self._friend_data == nil then
    self:close_self()
    return
  end
  self._avatar_id = self._friend_data.avatar_id
  if self._avatar_id then
    local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self._avatar_id)
    if head_cfg then
      UIUtil.set_image(self._img_head, head_cfg.respath, self:get_load_proxy())
    end
  end
  local nick_name = self._friend_data.nick_name
  UIUtil.set_text(self._txt_friend_name, nick_name)
  self._is_close = false
  if self._dt_mask_amount then
    self._dt_mask_amount:Kill()
    self._dt_mask_amount = nil
  end
  self._img_progress.fillAmount = 1
  self._img_progress_agree.fillAmount = 1
  self._dt_mask_amount = UIUtil.dt_to_anim(1, 0, 10, function(value)
    self._img_progress.fillAmount = value
    self._img_progress_agree.fillAmount = value
  end, function()
    self._dt_mask_amount = nil
    self:_time_out()
    self:close_self()
  end)
  self._dt_mask_amount:SetEase(Ease.Linear)
end

function M:on_disable()
  if self._agree_resolve_token then
    self._agree_resolve_token.active = false
    self._agree_resolve_token = nil
  end
  base.on_disable(self)
  if self._dt_mask_amount then
    self._dt_mask_amount:Kill()
    self._dt_mask_amount = nil
  end
end

function M:on_destroy()
  base.on_destroy(self)
  if self._dt_mask_amount then
    self._dt_mask_amount:Kill()
    self._dt_mask_amount = nil
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.bestie_relation_apply_cancel, function(data)
    local uid = data.uid
    if uid == self._extra_data.uid then
      if self._dt_mask_amount then
        self._dt_mask_amount:Kill()
        self._dt_mask_amount = nil
      end
      self:close_self()
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:_bind_joystick_input(self._btn_agree, self._btn_refuse)
  self:bind_callback(self._btn_refuse, pack(self, M._on_refuse))
  self:bind_callback(self._btn_agree, pack(self, M._on_agree))
end

function M:on_focus_changed(focused)
  base.on_focus_changed(self, focused)
  self:_refresh_joystick_hint(focused)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
end

function M:_on_refuse()
  if self._is_close or is_null(self._friend_data) then
    return
  end
  self._is_close = true
  social_module:bestie_relation_change_req(self._friend_data.uid, FriendRelationChangeType.FriendRelationBestReject)
  if self._dt_mask_amount then
    self._dt_mask_amount:Kill()
    self._dt_mask_amount = nil
  end
  self:close_self()
end

function M:_on_agree()
  if self._is_close or is_null(self._friend_data) then
    return
  end
  if GameplayUtilities_Avatar.IsLocalPlayerInBestFriendBoating() then
    self._is_close = true
    UIUtil.show_tips_by_text_id("BEST_FRIEND_RITUAL_JOIN_BLOCKED")
    social_module:bestie_relation_change_req(self._friend_data.uid, FriendRelationChangeType.FriendRelationBestRejectByBusy)
    if self._dt_mask_amount then
      self._dt_mask_amount:Kill()
      self._dt_mask_amount = nil
    end
    self:close_self()
    return
  end
  self._is_close = true
  local friend_uid = self._friend_data.uid
  GameplayUtilities_LlmaiNpc.InterviewEndDirectly()
  local token = {active = true}
  self._agree_resolve_token = token
  if self._dt_mask_amount then
    self._dt_mask_amount:Kill()
    self._dt_mask_amount = nil
  end
  
  local function continue_accept()
    if not token.active then
      return
    end
    token.active = false
    self._agree_resolve_token = nil
    
    local function on_proceed()
      if GameplayUtilities_Avatar.IsLocalPlayerInBestFriendBoating() then
        UIUtil.show_tips_by_text_id("BEST_FRIEND_RITUAL_JOIN_BLOCKED")
        social_module:bestie_relation_change_req(friend_uid, FriendRelationChangeType.FriendRelationBestRejectByBusy)
        return
      end
      social_module:bestie_relation_change_req(friend_uid, FriendRelationChangeType.FriendRelationBestAccept)
    end
    
    local function on_cancel()
      social_module:bestie_relation_change_req(friend_uid, FriendRelationChangeType.FriendRelationBestReject)
    end
    
    if not CsGameplayUtilitiesCommonUtil.TryInterceptBeforeSceneChange(on_proceed, on_cancel) then
      on_proceed()
    end
  end
  
  local ai_queue_module_null = CsAiQueueModuleUtil.IsNull()
  if ai_queue_module_null then
    continue_accept()
  else
    CsAiQueueModuleUtil.ResolveMatchConflictsBeforeLeave(function(success)
      if not token.active then
        return
      end
      if success then
        continue_accept()
      else
        token.active = false
        self._agree_resolve_token = nil
        social_module:bestie_relation_change_req(friend_uid, FriendRelationChangeType.FriendRelationBestReject)
      end
      self:close_self()
    end)
  end
  if ai_queue_module_null then
    self:close_self()
  end
end

function M:_time_out()
  if self._is_close then
    return
  end
  self._is_close = true
  if self._extra_data.npc_id and self._extra_data.timeout_callback then
    self._extra_data.timeout_callback()
  end
  social_module:bestie_relation_change_req(self._friend_data.uid, FriendRelationChangeType.FriendRelationBestReject)
end

return M
