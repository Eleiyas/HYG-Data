local M = G.Class("TrackingPermanentPanel", G.UIPanel)
local base = G.UIPanel
local title_states = {
  memo_no_tracking = 0,
  feature_no_tracking = 1,
  memo = 2,
  feature = 3,
  feature_complete = 4,
  memo_complete = 5,
  memo_is_expired = 6,
  memo_is_freeze = 7
}

function M:init()
  base.init(self)
  self._cur_track_type = tracking_module.track_type.none
  self._lst_text_items = nil
  self._cur_tracking_data = nil
  self._dine_invite_node = nil
  self._top_condition_item = nil
  self._lst_mat_items = nil
  self._is_show_mat_item = false
  self._is_show_tracking_mat_btn = false
  self._can_tracking_item_num = 0
  self._is_play_animation = false
  self._anim_token = 0
  self._change_type = TrackingChangeType.None
  self._tracking_lock_state = tracking_module.tracking_lock_state.none
  self._is_block_jump = false
end

function M:set_block_jump(is_block)
  self._is_block_jump = is_block == true
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_play_animation = false
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._countdown_end_time ~= nil and self._countdown_end_time ~= 0 then
    self:_update_countdown()
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_jump, pack_with_3c(self, M._on_btn_jump_click))
  self:bind_callback(self._btn_no_tracking_jump, pack_with_3c(self, M._on_btn_no_tracking_jump_click))
  self:bind_callback(self._btn_dine_invite, pack_with_3c(self, M._on_btn_dine_invite_click))
  self.binder:AddPointerChangeCallback(self._btn_tracking_mat, pack_with_3c(self, M.on_btn_tracking_mat_state_change))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.L3, pack_with_3c(self, M._on_l3_jump))
end

function M:_on_l3_jump()
  if self._btn_jump.gameObject.activeInHierarchy then
    self:_on_btn_jump_click()
  elseif self._btn_no_tracking_jump.gameObject.activeInHierarchy then
    self:_on_btn_no_tracking_jump_click()
  end
end

function M:on_btn_tracking_mat_state_change(is_down)
  if self._is_play_animation then
    return
  end
  if not self._is_show_tracking_mat_btn then
    if not is_down and not self:_tracking_data_is_valid(self._cur_tracking_data) then
      self:_on_btn_no_tracking_jump_click(true)
    end
    return
  end
  if not is_down then
    self:set_tracking_target()
  end
end

function M:_on_btn_jump_click()
  if self._is_play_animation then
    return
  end
  if self._is_block_jump then
    return
  end
  if self._cur_track_type == tracking_module.track_type.memo then
    if OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateTaskBoard) then
      memo_module:open_memo_page()
    end
  else
    tracking_module:feature_jump_by_tracking_data(self._cur_tracking_data)
  end
end

function M:_on_btn_no_tracking_jump_click(is_key)
  if self._is_play_animation then
    return
  end
  if self._is_block_jump then
    return
  end
  if self._cur_track_type == tracking_module.track_type.memo then
    if is_key then
      return
    end
    if OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateTaskBoard) then
      memo_module:open_memo_page()
    end
  else
    memo_module:open_feature_dialog()
  end
end

function M:refresh(track_type)
  self._cur_track_type = track_type
  self._change_type = TrackingChangeType.None
  if not self:is_play_animation() and self:_try_play_change_finish_anim() then
    return
  end
  if not self:is_play_animation() and self:_try_play_new_anim() then
    return
  end
  local is_valid = self:_tracking_data_is_valid(self._cur_tracking_data)
  local is_refresh_data = true
  local is_refresh_ui = true
  if is_valid and not self:is_play_animation() then
    local change_data = CsTrackingModuleUtil.GetLastChangeInfoByTrackType(self._cur_track_type)
    if not_null(change_data) then
      self._cur_tracking_data = tracking_module:create_lua_track_data(change_data.trackingData, self._cur_track_type)
      self._change_type = change_data.changeType
      self:_refresh_ui(" change_data")
      is_refresh_data = false
      is_refresh_ui = false
      if change_data.changeType == TrackingChangeType.Freeze then
        self:_play_freeze_anim()
      elseif change_data.changeType == TrackingChangeType.Unfreeze then
        self:_play_unfreeze_anim()
      elseif change_data.changeType == TrackingChangeType.Expired then
        self:_play_expired_anim()
      end
      CsTrackingModuleUtil.ClearLastChangeInfoByTrackType(self._cur_track_type)
      tracking_module:reset_cur_tracking()
    end
    if is_refresh_data then
      is_refresh_data = not self._cur_tracking_data.data:IsNeedPlayAnim()
      if is_refresh_data then
        self._cur_tracking_data.data:UpdateNodeProgress()
        is_refresh_data = not self._cur_tracking_data.data:IsNeedPlayAnim()
      end
    end
  end
  if is_refresh_data then
    self:force_update_tracking_data()
    self:_set_animator_trigger("normal")
  end
  if is_refresh_ui then
    self:_refresh_ui("  refresh")
  end
end

function M:force_update_tracking_data()
  self._cur_tracking_data = self.holder:get_cur_tracking_data()
end

function M:bag_item_change()
  if not self:_tracking_data_is_valid(self._cur_tracking_data) then
    return
  end
  if self._is_show_mat_item then
    self:_play_mat_item_finish_anim()
  else
    self:_refresh_txt_condition_plan()
    self:_play_txt_item_finish_anim()
  end
end

function M:_refresh_ui(value)
  Logger.Log("TrackingPermanentPanel:_refresh_ui() : " .. (value or "00000000000000"))
  if self._is_play_animation then
    return
  end
  local is_no_tracking = not self:_tracking_data_is_valid(self._cur_tracking_data)
  self:_refresh_title_ui()
  self:_refresh_countdown_ui()
  self:_refresh_habitat_ui()
  if is_no_tracking then
    self:_refresh_lock_state()
    self:_refresh_tracking_lock_ui_state()
    self:_refresh_btn_tracking_mat_state()
    self:_refresh_btn_cut_feature_state()
    self:_refresh_btn_dine_invite_state()
    UIUtil.set_active(self._rect_condition_parent, false)
    UIUtil.set_active(self._trans_mat_item_parent, false)
    return
  end
  self:_show_track_failure_tips()
  local style_type = tracking_module:get_tracking_point_style(self._cur_track_type, self._cur_tracking_data.source_type, self._cur_tracking_data.source_id)
  local npc_id = tracking_module:get_npc_id_by_source_type_and_id(self._cur_tracking_data.source_type, self._cur_tracking_data.source_id)
  self._ui_state_group_track_icon:SetState(style_type)
  if style_type == tracking_module.tracking_point_style.npc then
    if 0 < npc_id then
      self._ui_state_group_npc_icon:SetState(0)
      npc_module:set_npc_icon_by_id(self._img_npc_icon, npc_id, self:get_load_proxy())
    else
      self._ui_state_group_npc_icon:SetState(1)
    end
  end
  local is_show = self:_is_show_hud_item()
  self._is_show_mat_item = tracking_module:condition_style_is_item(self._cur_tracking_data)
  UIUtil.set_active(self._rect_condition_parent, not self._is_show_mat_item and is_show)
  UIUtil.set_active(self._trans_mat_item_parent, self._is_show_mat_item and is_show)
  self:_refresh_tracking_lock_ui_state()
  self:_refresh_btn_tracking_mat_state()
  self:_refresh_btn_cut_feature_state()
  self:_refresh_btn_dine_invite_state()
  if is_show then
    self:_refresh_condition_items()
  end
end

function M:_is_show_hud_item()
  self:_refresh_lock_state()
  local is_complete = self._change_type == TrackingChangeType.Finish or self._cur_tracking_data.data:IsFinish() and not self._cur_tracking_data.data:IsNeedPlayAnim()
  local can_track_when_frozen = not_null(self._cur_tracking_data) and not_null(self._cur_tracking_data.data) and self._cur_tracking_data.data:CanTrackWhenFrozen()
  return self._tracking_lock_state ~= tracking_module.tracking_lock_state.all_lock and (self._tracking_lock_state ~= tracking_module.tracking_lock_state.freeze or can_track_when_frozen) and not self:_is_habitat_and_hide_hud() and not is_complete and self._tracking_lock_state ~= tracking_module.tracking_lock_state.freeze
end

function M:_refresh_lock_state()
  self._tracking_lock_state = tracking_module:get_tracking_lock_state(self._cur_tracking_data)
end

function M:_refresh_countdown_ui()
  if self._cur_track_type == tracking_module.track_type.feature and self._cur_tracking_data ~= nil and self._cur_tracking_data.data ~= nil and self._cur_tracking_data.data.OrderEndTime ~= nil and not self._cur_tracking_data.data:IsFinish() then
    self._countdown_end_time = self._cur_tracking_data.data.OrderEndTime
    UIUtil.set_active(self._trans_countdown, true)
    return
  end
  self._countdown_end_time = 0
  UIUtil.set_active(self._trans_countdown, false)
end

function M:_refresh_habitat_ui()
  if self._cur_track_type ~= tracking_module.track_type.feature or self._cur_tracking_data == nil or self._cur_tracking_data.source_type ~= tracking_module.data_source_type.habitat_restore then
    if self._habitat_item_cls ~= nil then
      self._habitat_item_cls:set_active(false)
    end
    return
  end
  if self._habitat_item_cls == nil then
    self._habitat_item_cls = self:add_panel(blueprint_habitat_module.habitat_tracking_item_cls, self._trans_habitat_item)
  end
  self._habitat_item_cls:refresh()
  if blueprint_habitat_module:should_show_tracking_item() then
    UIUtil.set_active(self._txt_tracking_title, false)
  end
end

function M:_is_habitat_and_hide_hud()
  if self._habitat_item_cls == nil then
    return false
  end
  if self._cur_tracking_data == nil or self._cur_tracking_data.source_type ~= tracking_module.data_source_type.habitat_restore then
    return false
  end
  return not blueprint_habitat_module:should_show_tracking_condition_des()
end

function M:_refresh_title_ui()
  local track_data = self._cur_tracking_data
  local is_no_tracking = not self:_tracking_data_is_valid(self._cur_tracking_data)
  local ui_state = title_states.memo
  local is_complete_state = false
  if self._cur_track_type == tracking_module.track_type.memo then
    if is_no_tracking then
      ui_state = title_states.memo_no_tracking
    elseif track_data.data:IsFinish() and not track_data.data:IsNeedPlayAnim() then
      ui_state = title_states.memo_complete
      is_complete_state = true
    else
      ui_state = title_states.memo
    end
  elseif is_no_tracking then
    ui_state = title_states.feature_no_tracking
  else
    local is_complete = self._change_type == TrackingChangeType.Finish
    if not is_complete then
      is_complete = true
      for _, info in ipairs(track_data.tracking_tree.node_infos) do
        if not info:IsFinish() or info.isPlayFinishAnim then
          is_complete = false
          break
        end
      end
    end
    if is_complete then
      ui_state = title_states.feature_complete
      is_complete_state = true
    else
      ui_state = title_states.feature
    end
  end
  self._ui_state_group_title:SetState(ui_state)
  if is_complete_state then
    self:_refresh_complete_title(track_data.source_type)
  end
  if not self:_tracking_data_is_valid(self._cur_tracking_data) then
    return
  end
  UIUtil.set_active(self._img_feature_icon, tracking_module:set_tracking_ui_title(track_data, self._img_feature_icon, self._txt_tracking_title, self:get_load_proxy()))
end

function M:_refresh_complete_title(source_type)
  local title = CsTrackingModuleUtil.GetTrackingReachedTitle(source_type)
  UIUtil.set_text(self._txt_tracking_complete, title)
  UIUtil.set_text(self._txt_tracking_complete_vx, title)
end

function M:_in_expired()
  UIUtil.set_active(self._rect_condition_parent, false)
  UIUtil.set_active(self._trans_mat_item_parent, false)
  self._ui_state_group_title:SetState(title_states.memo_is_expired)
end

function M:_refresh_condition_items()
  if self._is_show_mat_item then
    self:_refresh_mat_items()
  else
    self:_refresh_text_items()
  end
  if #self._cur_tracking_data.tracking_tree.node_infos > 1 then
    self._ui_state_group_condition_num:SetState(1)
  else
    self._ui_state_group_condition_num:SetState(0)
  end
end

function M:get_select_index()
  if not self:_tracking_data_is_valid(self._cur_tracking_data) or self._can_tracking_item_num <= 0 then
    return -2
  end
  return self._cur_tracking_data.data.CurTrackingIndex
end

function M:_refresh_item_condition_plan(is_refresh)
  local is_change = false
  local show_num = 0
  if self:_tracking_data_is_valid(self._cur_tracking_data) then
    show_num = math.min(#self._lst_mat_items, #self._cur_tracking_data.tracking_tree.node_infos)
  end
  for _, cls in ipairs(self._lst_mat_items) do
    if cls:refresh_plan_data() then
      is_change = true
      show_num = show_num - 1
    end
    cls:refresh_plan()
  end
  if is_change or is_refresh then
    tracking_module:reset_cur_tracking()
    self:_refresh_mat_item_parent_height(show_num)
  end
  return is_change
end

function M:_refresh_txt_condition_plan()
  local is_change = false
  local height = 0
  for _, cls in ipairs(self._lst_text_items) do
    is_change = is_change or cls:refresh_plan()
    height = cls:get_height() + height
  end
  self._rect_condition_parent:SetSizeDeltaY(height)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._rect_condition_parent)
  if is_change then
    tracking_module:reset_cur_tracking()
    self.holder:rebuild_content()
  end
  return is_change
end

function M:_refresh_tracking_lock_ui_state()
  self._ui_state_change_tracking_lock_ui:SetState(self._tracking_lock_state)
  if self._cur_tracking_data ~= nil and self._tracking_lock_state == tracking_module.tracking_lock_state.freeze then
    UIUtil.set_text(self._txt_lock, self._cur_tracking_data.freeze_brief_title)
  end
end

function M:_refresh_btn_tracking_mat_state()
  self._is_show_tracking_mat_btn = false
  if not self:_tracking_data_is_valid(self._cur_tracking_data) or self._tracking_lock_state == tracking_module.tracking_lock_state.all_lock then
    UIUtil.set_active(self._btn_tracking_mat, false)
    return
  end
  self._can_tracking_item_num = 0
  local is_in_self_or_public_world = player_module:is_local_player_scene_owner() or level_module:is_cur_public_scene()
  for _, node in ipairs(self._cur_tracking_data.tracking_tree.node_infos) do
    if not node:IsFinish() and not is_null(node.node.trackinginfo) and (not node:OnlyInSelfWorld() or is_in_self_or_public_world) then
      self._can_tracking_item_num = self._can_tracking_item_num + 1
    end
  end
  if UIAdaptiveUtils.layoutVersion == LayoutVersion.PC then
    self._is_show_tracking_mat_btn = self._can_tracking_item_num > 1 and self._cur_tracking_data.data:GetNumTypeInt() == tracking_module.tracking_target_num_type.single and self._cur_tracking_data.source_type ~= tracking_module.data_source_type.miyouzhu
    UIUtil.set_active(self._btn_tracking_mat, self._is_show_tracking_mat_btn)
    if self._is_show_tracking_mat_btn then
      local txt_id = ""
      if self._cur_track_type == tracking_module.track_type.memo then
        txt_id = "Memo_ChangeQuestTacking"
      else
        txt_id = "Memo_ChangeMaterial"
      end
      UIUtil.set_text_by_id(self._txt_tracking_mat_des, txt_id)
    end
  else
    UIUtil.set_active(self._btn_tracking_mat, false)
  end
end

function M:_refresh_btn_cut_feature_state()
  if self._tracking_lock_state == tracking_module.tracking_lock_state.all_lock then
    return
  end
end

function M:_refresh_btn_dine_invite_state()
  self._dine_invite_node = nil
  local tracking_data = self._cur_tracking_data
  local is_npc_daily_event = self._cur_track_type == tracking_module.track_type.memo and self:_tracking_data_is_valid(tracking_data) and tracking_data.source_type == tracking_module.data_source_type.npc_daily_event
  if is_npc_daily_event then
    self._dine_invite_node = self:_find_dine_invite_node(tracking_data)
  end
  local is_in_self_world = not is_null(CsGameplayUtilitiesWorldUtil) and CsGameplayUtilitiesWorldUtil.IsSelfWorld()
  UIUtil.set_active(self._btn_dine_invite, not_null(self._dine_invite_node) and is_in_self_world)
end

function M:_find_dine_invite_node(tracking_data)
  local tracking_tree = tracking_data.tracking_tree or {}
  for _, node_info in ipairs(tracking_tree.node_infos or {}) do
    if CsGameplayUtilitiesNpcDailyEventUtil.IsShowDineInviteButton(node_info.node) then
      return node_info.node
    end
  end
  return nil
end

function M:_on_btn_dine_invite_click()
  if self._is_play_animation then
    return
  end
  local performance_id = CsGameplayUtilitiesNpcDailyEventUtil.GetDineInvitePerformanceId(self._dine_invite_node)
  if performance_id == 0 then
    Logger.LogWarning("[TrackingPermanentPanel] dine invite performance id is not configured on DineInviteTrackingNode")
    return
  end
  local tracking_data = self._cur_tracking_data
  local source_id = tracking_data ~= nil and tracking_data.source_id or 0
  local npc_id = tracking_module:get_npc_id_by_source_type_and_id(tracking_data ~= nil and tracking_data.source_type or 0, source_id)
  local lock_state = not (not (0 < npc_id) or is_null(CsStarExplorePrepareModuleUtil)) and CsStarExplorePrepareModuleUtil.CheckNpcState(npc_id) or nil
  if lock_state == NpcLockState.Gameplay then
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Tips_StarSeaSelection_InOtherGameplay"))
    return
  end
  CsGameplayUtilitiesNpcDailyEventUtil.ShowDineInvitePerformance(source_id, performance_id)
end

function M:set_tracking_target(select_index)
  if not self:_tracking_data_is_valid(self._cur_tracking_data) then
    return
  end
  if self._cur_tracking_data.data:GetNumTypeInt() == tracking_module.tracking_target_num_type.all then
    return
  end
  if self._can_tracking_item_num <= 0 then
    return
  end
  if self._cur_tracking_data.source_type == tracking_module.data_source_type.miyouzhu then
    return
  end
  select_index = select_index or 0
  if select_index <= 0 then
    local cur_index = self:get_select_index() + 1
    if 0 < cur_index then
      for i = cur_index + 1, #self._cur_tracking_data.tracking_tree.node_infos do
        if not self._cur_tracking_data.tracking_tree.node_infos[i]:IsFinish() then
          select_index = i
          break
        end
      end
      if select_index <= 0 and 1 < cur_index then
        for i = 1, cur_index do
          if not self._cur_tracking_data.tracking_tree.node_infos[i]:IsFinish() then
            select_index = i
            break
          end
        end
      end
    end
  end
  self._cur_tracking_data.data:ChangeCurTrackingIndex(select_index - 1)
  self:_refresh_btn_cut_feature_state()
  if not tracking_module:tracking_point_is_show(self._cur_track_type) then
    tracking_module:set_tracking_by_track_type(self._cur_tracking_data.track_type, self._cur_tracking_data.source_type, self._cur_tracking_data.source_id, true, true)
    tracking_module:set_cur_track_type(tracking_module.track_type.feature)
    return
  end
  if tracking_module:get_manager_cur_track_type() ~= tracking_module.track_type.tutorial then
    tracking_module:reset_cur_tracking()
    CsTrackingManagerUtil.SetIsShowTrackFailureReasonTips(true)
    self:_show_track_failure_tips()
  end
  if self._cur_track_type == tracking_module.track_type.memo then
    self:_refresh_txt_condition_plan()
  else
    self:refresh_mat_item_tracking()
  end
end

function M:_show_track_failure_tips()
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if not CsTrackingManagerUtil.IsShowTrackFailureReasonTips then
      return
    end
    CsTrackingManagerUtil.SetIsShowTrackFailureReasonTips(false)
    local reason = tracking_module:cur_track_failure_reason()
    if reason ~= TrackFailureReason.None then
      if tracking_module:cur_track_failure_reason() == TrackFailureReason.InTrackBlackList then
        CsTrackingManagerUtil.InitTrackFailureReason()
        EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Memo_TackingFail"))
      else
        CsTrackingManagerUtil.InitTrackFailureReason()
        local cur_node = self._cur_tracking_data.data:GetCurTrackingNodeInfo()
        if is_null(cur_node) then
          return
        end
        EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Memo_NoMaterialInScene"))
      end
    end
  end)
end

function M:refresh_tracking()
  local is_text_item = self._cur_track_type == tracking_module.track_type.memo or not self._is_show_mat_item
  if self._is_play_animation then
    if is_text_item and self._lst_text_items then
      for _, cls in ipairs(self._lst_text_items) do
        cls:refresh_tracking_state()
      end
    end
    return
  end
  if is_text_item then
    if not self._lst_text_items then
      return
    end
    for _, cls in ipairs(self._lst_text_items) do
      cls:refresh_plan()
    end
  else
    self:refresh_mat_item_tracking()
  end
  self:_refresh_tracking_lock_ui_state()
  self:_refresh_btn_tracking_mat_state()
  self:_refresh_btn_cut_feature_state()
end

function M:refresh_mat_item_select_state()
  if not self._lst_mat_items then
    return
  end
  for _, cls in ipairs(self._lst_mat_items) do
    cls:reset_is_select()
  end
end

function M:_refresh_text_items()
  local node_infos = self._cur_tracking_data.tracking_tree.node_infos
  local is_and = self._cur_tracking_data.tracking_tree.is_and
  if self._lst_text_items == nil then
    self._lst_text_items = {}
  end
  local max_num = math.max(#self._lst_text_items, #node_infos)
  local height = 0
  local is_expired = self._cur_tracking_data.data:IsExpired() or self._change_type == TrackingChangeType.Expired
  for i = 1, max_num do
    local cls = self._lst_text_items[i]
    local node_info = node_infos[i]
    if cls == nil then
      local trans = self._rect_condition_parent:AddChildFromPrefab(self._trans_item_condition)
      cls = self:add_panel(memo_module.memo_hud_condition_item_cls_name, trans)
      self:bind_callback(cls:get_btn(), function()
        if self:get_select_index() == -1 or self:get_select_index() == i - 1 then
          if self._is_block_jump then
            return
          end
          cls:jump_to()
          return
        end
        self:set_tracking_target(i)
      end)
      self._lst_text_items[i] = cls
    end
    cls:refresh(node_info, not is_and and i < #node_infos, i, is_expired)
    cls:refresh_left_icon(#node_infos)
    height = cls:get_height() + height
  end
  self._rect_condition_parent:SetSizeDeltaY(height)
  self.holder:rebuild_content()
  if self._cur_tracking_data.data:IsValid() then
    self:_play_txt_item_finish_anim()
  end
end

function M:_refresh_mat_items()
  local node_infos = self._cur_tracking_data.tracking_tree.node_infos
  if self._lst_mat_items == nil then
    self._lst_mat_items = {}
  end
  local max_num = math.max(#self._lst_mat_items, #node_infos)
  for i = 1, max_num do
    local cls = self._lst_mat_items[i]
    local node_info = node_infos[i]
    if cls == nil then
      local trans = self._trans_mat_item_content:AddChildFromPrefab(self._trans_tracking_mat_item)
      cls = self:add_panel(item_module.tracking_mat_item_cls_name, trans)
      self._lst_mat_items[i] = cls
    end
    cls:refresh(node_info, i)
  end
  self:_refresh_item_condition_plan(true)
  self:refresh_mat_item_tracking()
  self:_play_mat_item_finish_anim()
end

function M:_refresh_mat_item_parent_height(show_num)
  local y = 0
  if 0 < show_num then
    if show_num <= 4 then
      y = 130
    else
      y = 255
    end
  end
  self._trans_mat_item_parent:SetSizeDeltaY(y)
end

function M:refresh_mat_item_tracking()
  if not self._lst_mat_items then
    return
  end
  local select_index = self:get_select_index()
  local has_tracking_target = self:has_tracking_target()
  local cls = self._lst_mat_items[select_index + 1]
  local is_show = not is_null(cls) and self._cur_tracking_data.data:GetNumTypeInt() ~= tracking_module.tracking_target_num_type.all and self._cur_tracking_data.source_type ~= tracking_module.data_source_type.miyouzhu and tracking_module:tracking_point_is_show(self._cur_track_type) and self._can_tracking_item_num > 0
  UIUtil.set_active(self._trans_tracking, is_show)
  if cls then
    if has_tracking_target then
      self._ui_state_group_tracking:SetState(0)
    else
      self._ui_state_group_tracking:SetState(1)
    end
    if is_show then
      cls:set_tracking_ui_pos(self._trans_tracking)
    end
  end
end

function M:has_tracking_target()
  local select_index = self:get_select_index()
  local has_tracking_target = true
  if 0 <= select_index then
    has_tracking_target = self:_get_live_track_data().hasTrackingTarget
  end
  return has_tracking_target
end

function M:_get_live_track_data()
  local data = self._cur_tracking_data.data
  local live = CsTrackingModuleUtil.GetTrackDataByTrackType(self._cur_track_type)
  if not is_null(live) and live.sourceType == data.sourceType and live.sourceId == data.sourceId then
    return live
  end
  return data
end

function M:_set_animator_trigger(trigger_name, call_back)
  if not_null(self._animator_helper) and string.is_valid(trigger_name) then
    self._animator_helper:SetTriggerWithCallback(trigger_name, call_back, false)
  end
end

function M:is_play_animation()
  return self._is_play_animation
end

function M:interrupt_animation_and_refresh(track_type)
  self._anim_token = self._anim_token + 1
  self._is_play_animation = false
  self._cur_track_type = track_type
  self:_set_animator_trigger("normal")
  self:force_update_tracking_data()
  self:_refresh_ui(" interrupt_animation_and_refresh")
end

function M:_tracking_data_is_valid(tracking_data)
  return not is_null(tracking_data) and tracking_data.data:IsValid()
end

function M:_play_txt_item_finish_anim()
  local finish_end_cls
  for _, cls in ipairs(self._lst_text_items) do
    if cls:is_finish() and cls:is_need_play_finish_anim() then
      finish_end_cls = cls
    end
  end
  for _, cls in ipairs(self._lst_text_items) do
    if cls:is_finish() and cls:is_need_play_finish_anim() and finish_end_cls ~= cls then
      cls:play_finish_anim()
    end
  end
  if is_null(finish_end_cls) then
    return
  end
  local token = self._anim_token
  finish_end_cls:play_finish_anim(function()
    if self._anim_token ~= token then
      return
    end
    self:_play_finish_anim()
  end)
  self._is_play_animation = true
end

function M:_play_mat_item_finish_anim()
  local finish_end_cls
  for _, cls in ipairs(self._lst_mat_items) do
    if cls:is_finish() and cls:is_need_play_finish_anim() then
      finish_end_cls = cls
    end
  end
  for _, cls in ipairs(self._lst_mat_items) do
    if cls:is_finish() and cls:is_need_play_finish_anim() and finish_end_cls ~= cls then
      cls:play_finish_anim()
    end
  end
  if is_null(finish_end_cls) then
    return
  end
  local token = self._anim_token
  finish_end_cls:play_finish_anim(function()
    if self._anim_token ~= token then
      return
    end
    self:_play_finish_anim()
  end)
  self._is_play_animation = true
end

function M:_play_finish_anim()
  self._is_play_animation = false
  if self._cur_tracking_data.data:IsFinish() then
    self:_refresh_ui(" _play_finish_anim")
    self._is_play_animation = true
    local token = self._anim_token
    if self._is_show_mat_item then
      self:_set_animator_trigger("mat_completed", function()
        if self._anim_token ~= token then
          return
        end
        self._is_play_animation = false
        self.holder:set_tracking_type_by_cache()
      end)
    else
      self:_set_animator_trigger("completed", function()
        if self._anim_token ~= token then
          return
        end
        self.holder:refresh_data_by_finish()
        self:force_update_tracking_data()
        self._is_play_animation = false
        if not_null(self._cur_tracking_data) then
          self:_refresh_ui(" _play_finish_anim_callback")
          self._is_play_animation = true
          self:_set_animator_trigger("new", function()
            if self._anim_token ~= token then
              return
            end
            self._is_play_animation = false
            self.holder:set_tracking_type_by_cache()
          end)
        else
          lua_event_module:send_event(lua_event_module.event_type.tracking_completed_anim_play_over)
        end
      end)
    end
  else
    self._is_play_animation = false
    if self._is_show_mat_item then
      self:_refresh_item_condition_plan()
    else
      self:refresh_tracking()
    end
  end
end

function M:_try_play_change_finish_anim()
  local change_data = CsTrackingModuleUtil.GetLastChangeInfoByTrackType(self._cur_track_type)
  if is_null(change_data) or change_data.changeType ~= TrackingChangeType.Finish then
    return false
  end
  CsTrackingModuleUtil.ClearLastChangeInfoByTrackType(self._cur_track_type)
  self._cur_tracking_data = tracking_module:create_lua_track_data(change_data.trackingData, self._cur_track_type)
  self._change_type = change_data.changeType
  self:_set_animator_trigger("normal")
  self:_refresh_ui(" change_finish")
  self:_play_change_finish_anim()
  return true
end

function M:_try_play_new_anim()
  local change_data = CsTrackingModuleUtil.GetLastChangeInfoByTrackType(self._cur_track_type)
  if is_null(change_data) or change_data.changeType ~= TrackingChangeType.New then
    return false
  end
  CsTrackingModuleUtil.ClearLastChangeInfoByTrackType(self._cur_track_type)
  self._cur_tracking_data = tracking_module:create_lua_track_data(change_data.trackingData, self._cur_track_type)
  self._change_type = change_data.changeType
  self:_refresh_ui(" change_new")
  self:_play_text_items_new_anim()
  tracking_module:reset_cur_tracking()
  return true
end

function M:_play_change_finish_anim()
  self._is_play_animation = true
  local token = self._anim_token
  self:_set_animator_trigger("completed", function()
    if self._anim_token ~= token then
      return
    end
    self.holder:refresh_data_by_finish()
    self:force_update_tracking_data()
    self._is_play_animation = false
    if self:_tracking_data_is_valid(self._cur_tracking_data) then
      self._change_type = TrackingChangeType.None
      self:_refresh_ui(" _play_change_finish_anim")
      self._is_play_animation = true
      self:_set_animator_trigger("new", function()
        if self._anim_token ~= token then
          return
        end
        self._is_play_animation = false
        self.holder:set_tracking_type_by_cache()
      end)
    else
      lua_event_module:send_event(lua_event_module.event_type.tracking_completed_anim_play_over)
    end
  end)
end

function M:_play_expired_anim()
  self._is_play_animation = true
  local token = self._anim_token
  for i, cls in ipairs(self._lst_text_items) do
    if i ~= #self._lst_text_items then
      cls:play_anim_by_name("expired")
    else
      cls:play_anim_by_name("expired", function()
        if self._anim_token ~= token then
          return
        end
        self:_in_expired()
        self:_set_animator_trigger("expired", function()
          if self._anim_token ~= token then
            return
          end
          UIUtil.show_tips_by_text_id("Memo_Time_ExpiredTips")
          EventCenter.Broadcast(EventID.ResetTrackingTask, nil)
          self.holder:refresh_data_by_finish()
          self:force_update_tracking_data()
          self._is_play_animation = false
          if self:_tracking_data_is_valid(self._cur_tracking_data) then
            self:_refresh_ui(" _play_expired_anim_2")
            self._is_play_animation = true
            self:_set_animator_trigger("new", function()
              if self._anim_token ~= token then
                return
              end
              self._is_play_animation = false
            end)
          else
            lua_event_module:send_event(lua_event_module.event_type.tracking_completed_anim_play_over)
          end
        end)
      end)
    end
  end
end

function M:_play_text_items_anim(anim_name, call_back)
  local last_cls
  for _, cls in ipairs(self._lst_text_items or {}) do
    if cls.game_obj.activeInHierarchy then
      last_cls = cls
    end
  end
  if last_cls == nil then
    call_back()
    return
  end
  for _, cls in ipairs(self._lst_text_items) do
    if cls ~= last_cls then
      cls:play_anim_by_name(anim_name)
    end
  end
  last_cls:play_anim_by_name(anim_name, call_back)
end

function M:_play_freeze_anim()
  self._is_play_animation = true
  local token = self._anim_token
  self:_set_animator_trigger("lock", function()
    if self._anim_token ~= token then
      return
    end
    self.holder:refresh_data_by_finish()
    self:force_update_tracking_data()
    self._is_play_animation = false
    if self:_tracking_data_is_valid(self._cur_tracking_data) then
      self:_refresh_ui(" _play_freeze_anim")
    else
      lua_event_module:send_event(lua_event_module.event_type.tracking_completed_anim_play_over)
    end
  end)
end

function M:_play_unfreeze_anim()
  self._is_play_animation = true
  local token = self._anim_token
  
  local function fun()
    if self._anim_token ~= token then
      return
    end
    EventCenter.Broadcast(EventID.ResetTrackingTask, nil)
    self.holder:refresh_data_by_finish()
    self:force_update_tracking_data()
    self._is_play_animation = false
    if self:_tracking_data_is_valid(self._cur_tracking_data) then
      self:_refresh_ui(" _play_unfreeze_anim")
    else
      lua_event_module:send_event(lua_event_module.event_type.tracking_completed_anim_play_over)
    end
  end
  
  if self._lst_text_items == nil or #self._lst_text_items <= 0 or not self:_is_show_hud_item() then
    fun()
  else
    self:_play_text_items_anim("new", fun)
  end
end

function M:_play_text_items_new_anim()
  self._is_play_animation = true
  local token = self._anim_token
  
  local function finish()
    if self._anim_token ~= token then
      return
    end
    self._is_play_animation = false
    self:_refresh_ui(" _play_text_items_new_anim")
  end
  
  if self._lst_text_items == nil or #self._lst_text_items <= 0 or not self:_is_show_hud_item() then
    finish()
    return
  end
  for i, cls in ipairs(self._lst_text_items) do
    if i ~= #self._lst_text_items then
      cls:play_anim_by_name("new")
    else
      cls:play_anim_by_name("new", function()
        if self._anim_token ~= token then
          return
        end
        finish()
      end)
    end
  end
end

function M:_update_countdown()
  if self._countdown_end_time == nil or self._countdown_end_time == 0 then
    return
  end
  self._remain_time = self._countdown_end_time - TimeUtil.ServerUtcTimeSeconds
  if 0 >= self._remain_time then
    UIUtil.set_text_by_id(self._txt_countdown, "StarExpress_Manage_OutTime")
    self._countdown_end_time = 0
    self._remain_time = nil
    self._h = nil
    self._m = nil
    self._s = nil
    self._str_m = nil
    self._str_s = nil
    self._str_h = nil
    return
  end
  _, self._h, self._m, self._s = LuaTimeUtil.split_time(self._remain_time)
  self._str_m = self._m >= 10 and tostring(self._m) or "0" .. tostring(self._m)
  self._str_s = self._s >= 10 and tostring(self._s) or "0" .. tostring(self._s)
  if self._h == 0 then
    UIUtil.set_text(self._txt_countdown, self._str_m .. ":" .. self._str_s)
    return
  end
  self._str_h = self._h >= 10 and tostring(self._h) or "0" .. tostring(self._h)
  UIUtil.set_text(self._txt_countdown, self._str_h .. ":" .. self._str_m .. ":" .. self._str_s)
end

return M
