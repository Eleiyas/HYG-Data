local M = G.Class("StarMapNodeDetailPanel", G.UIPanel)
local base = G.UIPanel
local RECEIVE_STATE = {
  INCOMPLETE = 0,
  CLAIMABLE = 1,
  CLAIMED = 2
}

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  self.node_item = nil
  self.node_data = nil
  self._reward_guard:cancel()
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self._reward_guard = G.New("UI/CompanionStarDetail/RequestTimeoutGuard")
  self:bind_callback(self._btn_back, pack(self, M.close_popup))
  self:bind_callback(self._btn_get_reward, pack(self, M.get_reward))
  self:bind_callback(self._btn_mask, pack(self, M.close_popup))
end

function M:get_reward()
  if not self.node_item then
    return
  end
  if companion_star_module:try_block_stellar_bay_with_tip() then
    return
  end
  if not CsGameplayUtilitiesWorldUtil.IsSelfWorld() then
    UIUtil.show_tips_by_text_id("NpcStar_Online_ProhibitedReceive")
    return
  end
  if not self._reward_guard:handle_click("NpcStar_Online_WaitResponse") then
    return
  end
  local gen = self._reward_guard:begin()
  CsCompanionStarModuleUtil.TakeStarMapReward(self.node_item.npc_id, self.node_item.node_id, function(rsp)
    self._reward_guard:finish(gen)
    if rsp and rsp.Retcode == 0 then
      self.holder:refresh_node(self.node_item)
      self.holder.holder:refresh_handicon_red_point()
      self.holder.holder:refresh_star_map_red_point()
      self:refresh(self.node_item, self.npc_id)
    end
  end)
end

function M:close_popup()
  self:set_active(false)
  self.holder:clear_select()
  self.holder:set_camera()
  self.holder.holder:play_animation("anim_starbaypage_in")
end

function M:refresh(data, npc_id)
  self.node_item = data
  self.node_data = data.node_data
  self.npc_id = npc_id
  local is_achieved = self.node_item.is_achieved
  local is_completed = self.node_item.is_completed
  local receive_state = RECEIVE_STATE.INCOMPLETE
  if is_completed then
    receive_state = RECEIVE_STATE.CLAIMED
  elseif is_achieved then
    receive_state = RECEIVE_STATE.CLAIMABLE
  end
  self._state_group_receive:SetState(receive_state)
  local npc_name = npc_module:get_npc_name_by_id(npc_id)
  local title_str = self.node_data.title:ToStringExplicitWithParams(npc_name, self.node_data.goal)
  UIUtil.set_text(self._txt_title, title_str)
  if self.node_item.is_achieved then
    local content = self.node_data.completedDes:ToStringExplicitWithParams(npc_name, self.node_data.goal)
    UIUtil.set_text(self._txt_detail, content)
  else
    local content = self.node_data.unLockedDes:ToStringExplicitWithParams(npc_name, self.node_data.goal)
    UIUtil.set_text(self._txt_detail, content)
  end
  UIUtil.set_active(self._obj_reward_group, not is_completed)
  UIUtil.set_active(self._obj_incomplete_tip, not is_achieved)
  UIUtil.set_active(self._btn_get_reward, not is_completed and is_achieved)
  UIUtil.set_active(self._obj_complete_tip, is_completed)
  if is_completed then
    local timestamp = CsCompanionStarModuleUtil.GetStarMapDataUnlockTime(npc_id, data.node_id)
    if timestamp and 0 < timestamp then
      local time_str = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime())
      UIUtil.set_text(self._txt_complete_date, time_str)
      UIUtil.set_active(self._txt_complete_date, true)
    else
      UIUtil.set_active(self._txt_complete_date, false)
    end
  else
    UIUtil.set_active(self._txt_complete_date, false)
  end
  if not is_completed and is_achieved then
    local timestamp = CsCompanionStarModuleUtil.GetStarMapDataUnlockTime(npc_id, data.node_id)
    if timestamp and 0 < timestamp then
      local time_str = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime())
      UIUtil.set_text(self._txt_get_reward_date, time_str)
      UIUtil.set_active(self._txt_get_reward_date, true)
    else
      UIUtil.set_active(self._txt_get_reward_date, false)
    end
  else
    UIUtil.set_active(self._txt_get_reward_date, false)
  end
  if not is_completed then
    UIUtil.set_text(self._txt_reward_num, tostring(self.node_data.count))
    local image_path = item_module:get_item_icon(self.node_data.configId)
    if image_path then
      UIUtil.set_image(self._img_reward_icon, image_path, self:get_load_proxy())
    else
      UIUtil.set_active(self._obj_reward_group, false)
    end
  end
  if not is_achieved then
    local trigger_count = CsCompanionStarModuleUtil.GetTrackerTriggerCount(npc_id, self.node_data.trackId)
    UIUtil.set_text(self._txt_incomplete_progress, tostring(trigger_count) .. "/" .. tostring(self.node_data.goal))
  end
end

return M
