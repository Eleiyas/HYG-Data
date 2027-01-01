local M = G.Class("HUDSocialConfirmUI", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI
local cfg_time
local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 28)
if cfg and string.is_valid(cfg.paramstr) then
  local param_list = lua_str_split(cfg.paramstr, ",", true)
  cfg_time = param_list and param_list[2] or 10
end
local InteractType = social_module.social_multi_play_visite_interact_type
local ApplyTargetInteractTypes = {
  [InteractType.apply_visit_player_mainland] = true,
  [InteractType.apply_enter_owner_scene] = true,
  [InteractType.apply_visit_player_current_scene] = true
}
local ApplyViewInteractTypes = {
  [InteractType.apply_visit_player_mainland] = true,
  [InteractType.first_query] = true,
  [InteractType.holding_sign_visit] = true,
  [InteractType.apply_enter_owner_scene] = true,
  [InteractType.apply_visit_player_current_scene] = true,
  [InteractType.npc_confirm] = true
}
local LegacyFriendApplyInteractTypes = {
  [InteractType.apply_visit_player_mainland] = true,
  [InteractType.apply_visit_player_current_scene] = true
}
local DEFAULT_HEAD_RESPATH = "UI/CoffeeRpUI/Img_Chat_Avatar0"
local HEAD_STATE = {has_head = 0, no_head = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Social/SocialConfirmDialog"
  self._is_close = false
  self._friend_data = nil
  self._c_time_out_seconds = cfg_time
  self._interct_type = social_module.social_multi_play_visite_interact_type.apply_visit_player_mainland
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  local from_uid = self._extra_data.uid
  local is_passer_friend = CsSocialModuleUtil.IsPasserbyFriend(from_uid)
  if social_module:is_friend(from_uid) then
    self._friend_data = social_module:get_friend_info_by_uid(from_uid)
  elseif is_passer_friend then
    local passerby_info = CsSocialModuleUtil.GetPasserByBriefInfoByUid(from_uid)
    if not is_null(passerby_info) then
      self._friend_data = social_module:get_player_info(passerby_info, social_module.friend_data_type.passerby_friend)
    end
  end
  self._interct_type = self._extra_data.interact_type
  self._callback = self._extra_data.callback
  self._source = self._extra_data.source
  self._avatar_id = self._extra_data.avatar_id
  if (self._avatar_id == nil or self._avatar_id == 0) and not_null(self._friend_data) then
    self._avatar_id = self._friend_data.avatar_id
  end
  local timeout = self._extra_data.timeout_seconds
  if timeout and 0 < timeout then
    self._c_time_out_seconds = timeout
  else
    self._c_time_out_seconds = cfg_time
  end
  self._is_close = false
  if self._dt_mask_amount then
    self._dt_mask_amount:Kill()
    self._dt_mask_amount = nil
  end
  self._img_progress.fillAmount = 1
  self._img_progress_agree.fillAmount = 1
  self._dt_mask_amount = UIUtil.dt_to_anim(1, 0, self._c_time_out_seconds, function(value)
    self._img_progress.fillAmount = value
    self._img_progress_agree.fillAmount = value
  end, function()
    self._dt_mask_amount = nil
    self:_time_out()
    self:close_self()
  end)
  self._dt_mask_amount:SetEase(Ease.Linear)
  self:_refresh_view()
end

function M:on_disable()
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
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_callback(self._btn_refuse, pack(self, M._on_refuse))
  self:bind_callback(self._btn_agree, pack(self, M._on_agree))
  self:_bind_joystick_input(self._btn_agree, self._btn_refuse)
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
  UIManagerInstance:close(self.guid)
end

function M:_is_interact_type(interact_type)
  return self._interct_type == interact_type
end

function M:_is_apply_target_interact()
  return ApplyTargetInteractTypes[self._interct_type] == true
end

function M:_is_apply_view_interact()
  return ApplyViewInteractTypes[self._interct_type] == true
end

function M:_is_legacy_friend_apply_interact()
  return LegacyFriendApplyInteractTypes[self._interct_type] == true
end

function M:_refresh_view()
  if not_null(self._friend_data) then
    self:_refresh_friend_view()
  elseif self._extra_data.npc_id then
    self:_refresh_npc_view()
  elseif self._extra_data.from_name then
    self:_refresh_no_friend_view(self._extra_data.from_name)
  else
    if is_null(self._friend_data) then
      self:_refresh_no_friend_view(self._extra_data.name)
      UIUtil.set_active(self._trans_invite, self:_is_interact_type(InteractType.invite))
      UIUtil.set_active(self._trans_apply, self:_is_apply_target_interact())
      self:_refresh_feast_state()
      return
    end
    Logger.LogError("[HUDSocialConfirmUI]无法获取有效的请求拜访参�?" .. debug.traceback())
    return
  end
  Logger.Log("[HUDSocialConfirmUI] interact_type:" .. tostring(self._interct_type))
  UIUtil.set_active(self._trans_invite, self:_is_interact_type(InteractType.invite))
  UIUtil.set_active(self._trans_apply, self:_is_apply_view_interact())
  self:_refresh_feast_state()
end

function M:_refresh_feast_state()
  local is_feast = CsInteractionUtil.IsFeastInEnjoyProgress()
  if is_feast then
    UIUtil.set_text_by_id(self._txt_apply, "Feast_ApplyEnter_HostConfirm")
  end
  UIUtil.set_active(self._trans_img_inner, not is_feast)
end

function M:_get_apply_target_display()
  if self:_is_interact_type(InteractType.apply_enter_owner_scene) then
    local target_scene_id = self._extra_data.target_scene_id
    if is_null(target_scene_id) or target_scene_id == 0 then
      Logger.LogWarning("[HUDSocialConfirmUI] apply_enter_owner_scene 缺少有效的 target_scene_id")
      target_scene_id = level_module:get_cur_scene_id()
    end
    local scene_name = level_module:get_world_display_name(target_scene_id)
    if scene_name.ToStringExplicit then
      scene_name = scene_name:ToStringExplicit()
    end
    return scene_name, "social_apply_permission_1"
  end
  if self:_is_interact_type(InteractType.apply_visit_player_current_scene) then
    if not level_module:is_cur_public_scene() and level_module:cur_world_type_is_main() and player_module:is_local_player_scene_owner() then
      return player_module:get_player_data().playerServerData.MainLandName, "social_apply_permission"
    end
    local scene_name = level_module:get_world_display_name(level_module:get_cur_scene_id())
    if scene_name.ToStringExplicit then
      scene_name = scene_name:ToStringExplicit()
    end
    return scene_name, "social_apply_permission_1"
  end
  return player_module:get_player_data().playerServerData.MainLandName, "social_apply_permission"
end

function M:_refresh_apply_text(name)
  if self:_is_apply_target_interact() then
    local scene_name, text_id = self:_get_apply_target_display()
    UIUtil.set_text_by_id(self._txt_apply, text_id, scene_name, name)
  elseif self:_is_interact_type(InteractType.first_query) then
    UIUtil.set_text_by_id(self._txt_apply, "Visit_First_Guest_Request", name)
  elseif self:_is_interact_type(InteractType.holding_sign_visit) then
    UIUtil.set_text_by_id(self._txt_apply, "Signboard_Apply_New", name)
  end
end

function M:_refresh_head_icon()
  local respath = self:_get_head_respath()
  local has_head = respath ~= nil
  if not has_head then
    Logger.Log("[HUDSocialConfirmUI] 取不到头像，切无头像版。uid=" .. tostring(self._extra_data.uid) .. " avatar_id=" .. tostring(self._avatar_id))
  end
  self:_set_head_state(has_head)
  if has_head then
    UIUtil.set_image(self._img_head, respath, self:get_load_proxy())
  elseif is_null(self._ui_state_group) then
    UIUtil.set_image(self._img_head, DEFAULT_HEAD_RESPATH, self:get_load_proxy())
  end
end

function M:_get_head_respath()
  if not self._avatar_id or self._avatar_id == 0 then
    return nil
  end
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self._avatar_id)
  local respath = head_cfg and head_cfg.respath or nil
  return string.is_valid(respath) and respath or nil
end

function M:_set_head_state(has_head)
  if is_null(self._ui_state_group) then
    return
  end
  self._ui_state_group:SetState(has_head and HEAD_STATE.has_head or HEAD_STATE.no_head)
end

function M:_refresh_no_friend_view(name)
  self:_refresh_head_icon()
  UIUtil.set_text(self._txt_name, name)
  UIUtil.set_active(self._img_progress, true)
  UIUtil.set_active(self._img_progress_agree, false)
  self:_refresh_apply_text(name)
end

function M:_refresh_invite_text()
  local scene_info = self._friend_data.scene_info
  local scene_name = level_module:get_world_display_name(scene_info.scene_id)
  if scene_name.ToStringExplicit then
    scene_name = scene_name:ToStringExplicit()
  end
  if not_null(scene_info.player_scene) then
    scene_name = (self._friend_data.main_land_name or "") .. UIUtil.get_text_by_id("MainStarName_Road")
  end
  UIUtil.set_text_by_id(self._txt_invite, "social_invite_permission", scene_name)
end

function M:_refresh_friend_view()
  if is_null(self._friend_data) then
    return
  end
  self:_refresh_head_icon()
  UIUtil.set_text(self._txt_name, self._friend_data.nick_name)
  local is_best_friend = self._friend_data.is_best_friend and self._friend_data:is_best_friend() or false
  UIUtil.set_active(self._trans_intimacy, is_best_friend)
  UIUtil.set_text(self._text_intimacy, is_best_friend and self._friend_data:get_intimacy() or 0)
  UIUtil.set_active(self._img_progress, true)
  UIUtil.set_active(self._img_progress_agree, false)
  if self:_is_interact_type(InteractType.invite) then
    self:_refresh_invite_text()
  else
    self:_refresh_apply_text(self._friend_data.nick_name)
  end
end

function M:_refresh_npc_view()
  local npc_cfg = npc_module:get_npc_cfg(self._extra_data.npc_id)
  if is_null(npc_cfg) then
    return
  end
  self:_set_head_state(true)
  UIUtil.set_image(self._img_head, npc_cfg.iconnamesmall, self:get_load_proxy())
  UIUtil.set_text(self._txt_name, npc_cfg.name)
  UIUtil.set_active(self._trans_intimacy, false)
  UIUtil.set_text(self._text_intimacy, false)
  UIUtil.set_active(self._img_progress, true)
  UIUtil.set_active(self._img_progress_agree, false)
  local scene_name = UIUtil.get_text_by_id("SocialConfirmDialog_Txt_Apply_2")
  UIUtil.set_text(self._txt_apply, scene_name)
end

function M:_on_refuse()
  if self._is_close then
    return
  end
  self._is_close = true
  if self._source == "player_visit" then
    self._callback(self._extra_data.uid, false)
    self:close_self()
    return
  end
  if not_null(self._friend_data) then
    local uid = self._friend_data.uid
    if self:_is_interact_type(InteractType.invite) then
      social_module:reject_invite(uid)
    elseif self:_is_legacy_friend_apply_interact() then
      social_module:reject_apply(uid)
    end
  elseif self._extra_data.npc_id and self._extra_data.refuse_callback then
    self._extra_data.refuse_callback()
  end
  self:close_self()
end

function M:_on_agree()
  if self._is_close then
    return
  end
  if self:_is_interact_type(InteractType.invite) and not_null(self._friend_data) then
    local uid = self._friend_data.uid
    self._is_close = true
    GameplayUtilities_LlmaiNpc.InterviewEndDirectly()
    self:close_self()
    
    local function accept_invite()
      if CsNPCManagerUtil.GetInvitedNpcId() ~= 0 then
        npc_module:show_release_following_npc_tip(2, function()
          CsPlayerVisitModuleUtil.AcceptFriendVisitInvite(uid)
        end)
      else
        CsPlayerVisitModuleUtil.AcceptFriendVisitInvite(uid)
      end
    end
    
    if CsAiQueueModuleUtil.IsNull() then
      accept_invite()
      return
    end
    CsAiQueueModuleUtil.ResolveMatchConflictsBeforeLeave(function(success)
      if success then
        accept_invite()
      end
    end)
    return
  end
  self._is_close = true
  if self._source == "player_visit" then
    self._callback(self._extra_data.uid, true)
    self:close_self()
    return
  end
  if not_null(self._friend_data) then
    local uid = self._friend_data.uid
    if self:_is_interact_type(InteractType.invite) then
      if CsNPCManagerUtil.GetInvitedNpcId() ~= 0 then
        npc_module:show_release_following_npc_tip(2, pack(self, function()
          CsPlayerVisitModuleUtil.AcceptFriendVisitInvite(uid)
        end))
      else
        CsPlayerVisitModuleUtil.AcceptFriendVisitInvite(uid)
      end
    elseif self:_is_legacy_friend_apply_interact() then
      social_module:accept_apply(uid)
    end
  elseif self._extra_data.npc_id and self._extra_data.agree_callback then
    self._extra_data.agree_callback()
  end
  self:close_self()
end

function M:_time_out()
  if self._is_close then
    return
  end
  self._is_close = true
  if self._extra_data.npc_id and self._extra_data.timeout_callback then
    self._extra_data.timeout_callback()
  end
end

return M
