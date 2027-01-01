local M = G.Class("LeMiFootprintAchieveItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._stage_items = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._btn_track.enabled = false
  self._play_claim_effect = false
  local reward_cls = "UI/LeMiAchieve/LeMiFootprintAchieveRewardItem"
  self._reward_main_item = self:add_panel(reward_cls, self._reward_main)
  self._reward_main_sub_item = self:add_panel(reward_cls, self._reward_main_sub)
  self._reward_unfinish_item = self:add_panel(reward_cls, self._reward_unfinish)
  self._reward_unfinish_sub_item = self:add_panel(reward_cls, self._reward_unfinish_sub)
  local luca_bottle_id = planet_tree_module:get_upgrade_cost_item_id()
  self._reward_main_item:set_item_id(back_bag_module.coin_type.lishu)
  self._reward_main_sub_item:set_item_id(luca_bottle_id)
  self._reward_unfinish_item:set_item_id(back_bag_module.coin_type.lishu)
  self._reward_unfinish_sub_item:set_item_id(luca_bottle_id)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  self._btn_track.enabled = false
  self._play_claim_effect = false
  self:clear_coroutine()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaTrackingChange, pack(self, M._refresh_tracking))
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_click, pack(self, M._on_btn_receive_click))
  self:bind_callback(self._btn_track, pack(self, M._on_btn_track_click))
end

function M:_on_btn_receive_click()
  if not self._extra_data or self.holder.holder:get_reward_achieve_id(self._extra_data.achieve_id) or self._play_claim_effect then
    return
  end
  if le_mi_achievement_module:try_block_achievement_with_tip() then
    return
  end
  if le_mi_achievement_module:achieve_is_can_get(self._extra_data.achieve_id) then
    if not le_mi_achievement_module:finish_achieve_req(self._extra_data.achieve_id) then
      return
    end
    self.holder.holder:set_reward_achieve_id(self._extra_data.achieve_id)
    tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.lemi_achievement, self._extra_data.achieve_id, false, true)
  else
    print("[sirius debug] 无法领取奖励", self._extra_data.achieve_id)
  end
end

function M:_on_btn_track_click(is_on)
  tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.lemi_achievement, self._extra_data.achieve_id, is_on, true)
  if is_on then
    tracking_module:set_cur_track_type(tracking_module.track_type.feature)
    CsTrackingModuleUtil.RefreshDicTrackData(TrackType.Feature)
    UIUtil.show_tips_by_text_id("Memo_SettingTacking")
  else
    UIUtil.show_tips_by_text_id("Memo_NoSettingTacking")
  end
end

function M:_refresh_tracking()
  local achieve_id = self._extra_data and self._extra_data.achieve_id
  if not achieve_id then
    return
  end
  self._btn_track.isOnValue = tracking_module:is_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.lemi_achievement, achieve_id)
end

function M:refresh_view()
  local achieve_id = self._extra_data and self._extra_data.achieve_id
  local panel = self.holder.holder
  local can_play_reward_effect = achieve_id and panel:can_play_reward_effect(achieve_id)
  if achieve_id and self._view_achieve_id == achieve_id then
    local is_waiting_reward = panel:get_reward_achieve_id(achieve_id) and not can_play_reward_effect
    if self._play_claim_effect or is_waiting_reward then
      return
    end
  end
  self:clear_coroutine()
  self._play_claim_effect = false
  self._view_achieve_id = achieve_id
  self:set_active(self._extra_data ~= nil)
  if not self._extra_data or not self._extra_data.server_data then
    if self._extra_data and not self._extra_data.server_data then
      print("[sirius debug] 无法获取服务器数据", self._extra_data.achieve_id)
      self._state_group:SetState(3)
    end
    return
  end
  self.game_obj.name = self._extra_data.achieve_id
  local server_data = self._extra_data.server_data
  if not (server_data.IsAllRewardTaken or server_data.IsDisplay) or le_mi_achievement_module:achieve_is_hide(self._extra_data.achieve_id) then
    self._state_group:SetState(3)
    return
  end
  local achieve_cfg = le_mi_achievement_module:get_achieve_cfg_by_id_index(self._extra_data.achieve_id, server_data.GroupStepId)
  UIUtil.set_text_by_id(self._txt_title, achieve_cfg.achievetitle)
  UIUtil.set_text_by_id(self._txt_detail, achieve_cfg.achievedesc)
  local step_num = #le_mi_achievement_module:get_achieve_cfg_list_by_id(self._extra_data.achieve_id)
  for i = 1, step_num do
    local stage_item = self._stage_items[i]
    if not stage_item then
      local stage_game_obj
      if i <= self._rect_stage_parent.childCount then
        stage_game_obj = UIUtil.get_child(self._rect_stage_parent, i - 1)
      else
        stage_game_obj = UIUtil.load_prefab_set_parent(self._rect_stage_item, self._rect_stage_parent)
      end
      stage_item = {
        game_obj = stage_game_obj,
        ui_state_group = UIUtil.find_ui_state_group(stage_game_obj),
        color_state_group = UIUtil.find_ui_state_group(stage_game_obj, "ui_state_group"),
        animator = UIUtil.find_animator(stage_game_obj),
        can_claim = false
      }
      self._stage_items[i] = stage_item
    end
    UIUtil.set_active(stage_item.game_obj, true)
  end
  for i = step_num + 1, self._rect_stage_parent.childCount do
    local stage_item = self._stage_items[i]
    UIUtil.set_active(stage_item and stage_item.game_obj or UIUtil.get_child(self._rect_stage_parent, i - 1), false)
  end
  UIUtil.set_text(self._txt_progress, TextMapFormatUtil.FormatInteger(server_data.CurrentProgress))
  UIUtil.set_text(self._txt_target, "/" .. TextMapFormatUtil.FormatInteger(server_data.TargetProgress))
  self:_refresh_reward(achieve_cfg)
  local last_achieve_cfg = le_mi_achievement_module:get_achieve_cfg_by_id_index(self._extra_data.achieve_id, server_data.GroupStepId - 1)
  UIUtil.set_text(self._txt_reward_num_vx, TextMapFormatUtil.FormatInteger(last_achieve_cfg and last_achieve_cfg.leminum or 0))
  local finish_date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(server_data.FinishTimestamp)
  UIUtil.set_text(self._txt_finish_date, TextMapFormatUtil.FormatDateYMD(finish_date_time))
  UIUtil.set_active(self._btn_track, not server_data.IsAllRewardTaken)
  self:_refresh_tracking()
  self._btn_track.enabled = true
  if can_play_reward_effect then
    self._play_claim_effect = true
    panel:clear_reward_achieve_id(achieve_id)
    self:_check_play_effect(server_data)
  else
    self:_refresh_state(server_data)
  end
end

function M:_refresh_reward(achieve_cfg)
  self._reward_main_item:set_num(achieve_cfg.leminum)
  self._reward_unfinish_item:set_num(achieve_cfg.leminum)
  local show_luca = le_mi_achievement_module:is_show_luca_reward(achieve_cfg.lucabottlenum)
  self._reward_main_sub_item:set_active(show_luca)
  self._reward_unfinish_sub_item:set_active(show_luca)
  if show_luca then
    self._reward_main_sub_item:set_num(achieve_cfg.lucabottlenum)
    self._reward_unfinish_sub_item:set_num(achieve_cfg.lucabottlenum)
  end
end

function M:_refresh_state(server_data)
  self._animator:ResetTrigger("normal")
  self._animator:ResetTrigger("toclaim")
  self._animator:ResetTrigger("completed")
  self._animator:ResetTrigger("unlock")
  self._animator:ResetTrigger("claim")
  self._animator:ResetTrigger("claim2")
  self._animator:ResetTrigger("claim3")
  local can_receive = false
  if server_data.IsAllRewardTaken then
    self._state_group:SetState(2)
  elseif server_data.CurrentProgress >= server_data.TargetProgress then
    self._state_group:SetState(1)
    can_receive = true
  else
    self._state_group:SetState(0)
  end
  local step_num = #le_mi_achievement_module:get_achieve_cfg_list_by_id(self._extra_data.achieve_id)
  for i = 1, step_num do
    self:_set_stage_state(i, server_data, can_receive)
  end
end

function M:_set_stage_state(i, server_data, can_receive)
  local stage_item = self._stage_items[i]
  if not stage_item or is_null(stage_item.game_obj) then
    return
  end
  local ui_state_group = stage_item.ui_state_group
  local color_state_group = stage_item.color_state_group
  local animator = stage_item.animator
  animator:ResetTrigger("claim")
  animator:ResetTrigger("toclaim")
  animator:ResetTrigger("completed")
  animator:ResetTrigger("normal")
  if i < server_data.GroupStepId or server_data.IsAllRewardTaken then
    ui_state_group:SetState(1)
    stage_item.can_claim = false
  elseif i == server_data.GroupStepId then
    ui_state_group:SetState(2)
    stage_item.can_claim = true
  else
    ui_state_group:SetState(0)
    stage_item.can_claim = false
  end
  color_state_group:SetState(can_receive and 1 or 0)
end

function M:_check_play_effect(server_data)
  local can_receive = false
  if server_data.IsAllRewardTaken then
    self._animator:SetTrigger("claim3")
  elseif server_data.CurrentProgress >= server_data.TargetProgress then
    self._animator:SetTrigger("claim")
    can_receive = true
  else
    self._animator:SetTrigger("claim2")
  end
  local step_num = #le_mi_achievement_module:get_achieve_cfg_list_by_id(self._extra_data.achieve_id)
  for i = 1, step_num do
    local stage_item = self._stage_items[i]
    if (i < server_data.GroupStepId or server_data.IsAllRewardTaken) and stage_item.can_claim then
      stage_item.animator:SetTrigger("claim")
      stage_item.can_claim = false
    end
  end
  self._perform_poll_coroutine = CsCoroutineManagerUtil.Invoke(1, function()
    self._perform_poll_coroutine = nil
    for i = 1, step_num do
      self:_set_stage_state(i, server_data, can_receive)
    end
    self._play_claim_effect = false
  end)
end

function M:clear_coroutine()
  if not_null(self._perform_poll_coroutine) then
    CsCoroutineManagerUtil.StopCoroutine(self._perform_poll_coroutine)
    self._perform_poll_coroutine = nil
  end
end

function M:refresh_tutorial_key(group_index, index)
  local dynamic_tutorial_ui_key = tutorial_module:check_tutorial_dynamic_key_2(GraphDynamicUIKeyType.Footprint, group_index, index)
  if dynamic_tutorial_ui_key and dynamic_tutorial_ui_key ~= 0 then
    self._tutorial_marker:ActiveDynamicTutorialKey(dynamic_tutorial_ui_key)
    return true
  end
  return false
end

return M
