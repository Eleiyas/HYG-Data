local M = G.Class("NpcWalkTogetherPanel", G.UIPanel)
local base = G.UIPanel
local view_state = {
  fold = 1,
  layout = 2,
  options = 3,
  lock = 4,
  enter = 5,
  exit = 6
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/NpcWalkTogetherPanel"
  self.config.type = EUIType.Tip
  self._parent_trans = nil
  self._instruction_callbacks = {
    [CS.Proto.NpcPartnerStatus.Idel] = M._instruction_free,
    [CS.Proto.NpcPartnerStatus.FollowPlayer] = M._instruction_follow,
    [CS.Proto.NpcPartnerStatus.Wait] = M._instruction_standby,
    [CS.Proto.NpcPartnerStatus.HelpCollect] = M._instruction_collect
  }
  self._view_sm = G.New("Common/SimpleStateMachine")
  self:_init_view_sm()
  self._curr_npc_id = nil
  self._set_parent_retry_count = 30
  self._is_click_instruction = false
end

function M:_init_view_sm()
  self._view_sm:register_state(view_state.fold, pack(self, M._on_fold_state_enter), pack(self, M._on_fold_state_exit))
  self._view_sm:register_state(view_state.layout, pack(self, M._on_layout_state_enter), nil)
  self._view_sm:register_state(view_state.options, pack(self, M._on_options_state_enter), nil)
  self._view_sm:register_state(view_state.lock, pack(self, M._on_lock_state_enter), nil)
  self._view_sm:register_state(view_state.enter, pack(self, M._on_enter_state_enter), nil)
  self._view_sm:register_state(view_state.exit, nil, nil)
  self._view_sm:register_transition(view_state.options, view_state.fold, pack(self, M._on_options_to_fold_transition))
  self._view_sm:register_transition(view_state.options, view_state.layout, pack(self, M._on_options_to_layout_transition))
  self._view_sm:register_transition(view_state.enter, view_state.fold, pack(self, M._on_enter_or_layout_to_fold_transition))
  self._view_sm:register_transition(view_state.layout, view_state.fold, pack(self, M._on_enter_or_layout_to_fold_transition))
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_bar_view, pack(self, M._on_btn_click))
  self:_ensure_trans()
end

function M:on_enable()
  base.on_enable(self)
  self._set_parent_retry_count = 30
  self:_ensure_trans()
  self._curr_npc_id = CsNPCManagerUtil.GetInvitedNpcId()
  local sm_arg = {
    npc_id = self._curr_npc_id
  }
  self:_update_view_state_on_enable(sm_arg)
end

function M:on_disable()
  base.on_disable(self)
  self._view_sm:change_state(view_state.exit)
end

function M:_on_btn_click()
  if self._view_sm:get_state() == view_state.lock then
    UIUtil.show_tips_by_text_id("Partner_CantOperate")
    return
  end
  if self._view_sm:get_state() ~= view_state.fold then
    self._view_sm:change_state(view_state.fold)
    return
  end
  self._view_sm:change_state(view_state.options)
end

function M:on_invite_shortcut()
  if self._view_sm:get_state() == view_state.lock then
    UIUtil.show_tips_by_text_id("Partner_CantOperate")
    return
  end
  if self._view_sm:get_state() == view_state.options then
    return
  end
  self._view_sm:change_state(view_state.options)
end

function M:_instruction_free()
  self._is_click_instruction = true
  self:_send_instruction(CS.Proto.NpcPartnerStatus.Idel, function()
    self._is_click_instruction = false
    self._view_sm:change_state(view_state.layout)
  end)
end

function M:_instruction_follow()
  self._is_click_instruction = true
  self:_send_instruction(CS.Proto.NpcPartnerStatus.FollowPlayer, function()
    self._is_click_instruction = false
    self._view_sm:change_state(view_state.layout)
  end)
end

function M:_instruction_standby()
  self._is_click_instruction = true
  self:_send_instruction(CS.Proto.NpcPartnerStatus.Wait, function()
    self._is_click_instruction = false
    self._view_sm:change_state(view_state.layout)
  end)
end

function M:_instruction_collect()
  self._is_click_instruction = true
  self:_send_instruction(CS.Proto.NpcPartnerStatus.HelpCollect, function()
    self._is_click_instruction = false
    self._view_sm:change_state(view_state.layout)
  end)
end

function M:_send_instruction(instruction_type, callback)
  if CsNpcPartnerModuleUtil.GetCurrentInvitedNpcStatus() == instruction_type then
    if callback then
      callback()
    end
    return
  end
  CsNpcPartnerModuleUtil.SetPartnerStatus(self._curr_npc_id, instruction_type, callback)
end

function M:_update_view_state_on_enable(sm_arg)
  local can_show = GameplayUtilities_Npc.CanShowInvitedNpcInThisScene()
  if not can_show then
    self._view_sm:change_state(view_state.lock, sm_arg)
  else
    self._view_sm:change_state(view_state.enter, sm_arg)
  end
end

function M:_update_view_state_on_refresh(sm_arg)
  local can_show = GameplayUtilities_Npc.CanShowInvitedNpcInThisScene()
  if not can_show then
    self._view_sm:change_state(view_state.lock, sm_arg, true)
    return
  end
  if self._view_sm:get_state() == view_state.lock then
    self._view_sm:change_state(view_state.enter, sm_arg, true)
    return
  end
  self:_refresh_all_view()
end

function M:refresh()
  self._curr_npc_id = CsNPCManagerUtil.GetInvitedNpcId()
  local sm_arg = {
    npc_id = self._curr_npc_id
  }
  self:_update_view_state_on_refresh(sm_arg)
end

function M:_is_lock_state()
  return self._view_sm:get_state() == view_state.lock
end

function M:_is_current_scene_owner()
  local player_uid = player_module:get_player_uid()
  local scene_owner_uid = player_module:get_scene_owner_uid()
  return player_uid == scene_owner_uid
end

function M:_ensure_trans()
  local parent_trans = self.holder:get_panel(MainPanelType.EntranceButton):get_npc_walk_together_btn_trans()
  if not_null(parent_trans) then
    self._parent_trans = parent_trans
    self.trans:SetParent(parent_trans)
    self.trans.anchoredPosition = Vector2(0, 0)
    return
  end
  if 0 < self._set_parent_retry_count then
    self._set_parent_retry_count = self._set_parent_retry_count - 1
    CsCoroutineManagerUtil.Invoke(0.1, function()
      self:_ensure_trans()
    end)
  end
end

function M:_on_lock_state_enter(ctx)
  self._lock_state_group:SetState(1)
  UIUtil.set_active(self._trans_bubble, false)
  self:_set_npc_head_icon()
  self:play_anim("anim_npcwalktogetherpanel_in_1")
end

function M:_on_enter_state_enter(ctx)
  self._lock_state_group:SetState(0)
  UIUtil.set_active(self._trans_bubble, true)
  UIUtil.set_active(self._img_state, false)
  self:_refresh_all_view()
  self:play_anim("anim_npcwalktogetherpanel_in_2")
  CsCoroutineManagerUtil.Invoke(3.0, function()
    if self._view_sm:get_state() == view_state.enter then
      self._view_sm:change_state(view_state.fold)
    end
  end)
end

function M:_on_fold_state_enter(ctx)
  self:_set_npc_head_icon()
  self:_set_npc_state_icon()
end

function M:_on_enter_or_layout_to_fold_transition(ctx)
  self:play_anim("anim_npcwalktogetherpanel_switch_1")
  UIUtil.set_active(self._img_state, true)
end

function M:_set_npc_head_icon()
  local npc_id = self._curr_npc_id
  local npc_cfg = npc_module:get_npc_cfg(npc_id)
  if not_null(npc_cfg) then
    UIUtil.set_image(self._img_head_icon, npc_cfg.iconnamesmall, self:get_load_proxy())
  end
end

function M:_set_npc_state_icon()
  local npc_status = CsNpcPartnerModuleUtil.GetCurrentInvitedNpcStatus()
  local instruction_cfg = LocalDataUtil.get_value(typeof(CS.NpcPartnerInstructionCfg), npc_status)
  if not_null(instruction_cfg) then
    UIUtil.set_image(self._img_state, instruction_cfg.iconPath, self:get_load_proxy())
  end
end

function M:_on_fold_state_exit(ctx)
  UIUtil.set_active(self._img_state, false)
end

function M:_on_layout_state_enter(ctx)
  self:_set_npc_follow_tip()
  self:_set_npc_head_icon()
  local curr_state_id = ctx.new_id
  CsCoroutineManagerUtil.Invoke(3.0, function()
    if self._view_sm:get_state_id() == curr_state_id then
      self._view_sm:change_state(view_state.fold)
    end
  end)
end

function M:_on_options_to_layout_transition(ctx)
  self:play_anim("anim_npcwalktogetherpanel_switch_2")
  UIUtil.set_active(self._img_state, false)
  UIUtil.set_active(self._trans_bubble, true)
end

function M:_set_npc_follow_tip()
  local npc_status = CsNpcPartnerModuleUtil.GetCurrentInvitedNpcStatus()
  local instruction_cfg = LocalDataUtil.get_value(typeof(CS.NpcPartnerInstructionCfg), npc_status)
  if not_null(instruction_cfg) then
    UIUtil.set_text(self._txt_num, instruction_cfg.instructionState)
  end
end

function M:_get_dialog_show_position()
  local btn_world_pos = self._trans_menu.position
  local screen_point = RectTransformUtility.WorldToScreenPoint(UIManagerInstance.ui_camera, btn_world_pos)
  local _, local_point = RectTransformUtility.ScreenPointToLocalPointInRectangle(UIManagerInstance.canvas_rect, screen_point, UIManagerInstance.ui_camera)
  return local_point
end

function M:_build_menus_items()
  local menus = {}
  local cfgs = LocalDataUtil.get_table(typeof(CS.NpcPartnerInstructionCfg))
  for _, cfg in pairs(cfgs) do
    if cfg.isUnlock.Value then
      table.insert(menus, {
        desc = cfg.instructionName,
        icon = cfg.instructionIconPath,
        valid = true,
        selected = CsNpcPartnerModuleUtil.CheckNpcPartnerStatusEqualsTo(cfg.instructionType),
        call_back_action = pack(self, self._instruction_callbacks[cfg.instructionType]),
        close = true
      })
    end
  end
  return menus
end

function M:_on_options_state_enter(ctx)
  self:play_anim("anim_npcwalktogetherpanel_lockbg_out")
  self:_open_instruction_dialog()
end

function M:_on_options_to_fold_transition(ctx)
  self:play_anim("anim_npcwalktogetherpanel_lockbg_in")
  UIUtil.set_active(self._img_state, true)
end

function M:_open_instruction_dialog()
  local local_point = self:_get_dialog_show_position()
  local menus = self:_build_menus_items()
  local menu_data = {
    show_position = local_point,
    close_callback = function()
      if not self._is_click_instruction and self._view_sm:get_state() == view_state.options then
        self._view_sm:change_state(view_state.fold)
      end
    end,
    menus = menus
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menu_data)
end

function M:_refresh_all_view()
  self:_set_npc_head_icon()
  self:_set_npc_follow_tip()
  self:_set_npc_state_icon()
end

return M
