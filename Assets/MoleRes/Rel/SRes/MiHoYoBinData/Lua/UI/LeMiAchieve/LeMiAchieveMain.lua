le_mi_achievement_module = le_mi_achievement_module or {}

function le_mi_achievement_module:add_event()
  le_mi_achievement_module:remove_event()
  self._events = {}
  self._events[EventID.LuaOnSyncAchievementNotify] = pack(self, le_mi_achievement_module._handle_sync_achievement_notify)
  self._events[EventID.LuaUpdateAchieveNotify] = pack(self, le_mi_achievement_module._handle_update_achieve_notify)
  self._events[EventID.LuaLeMiFinishAchieveRsp] = pack(self, le_mi_achievement_module._handle_finish_achieve_rsp)
  self._events[EventID.LuaOnFootStepDataNotify] = pack(self, le_mi_achievement_module._handle_foot_step_data_notify)
  self._events[EventID.LuaOnFootStepChangeNotify] = pack(self, le_mi_achievement_module._handle_foot_step_change_notify)
  self._events[EventID.LuaOnFootStepArchporNodeNotify] = pack(self, le_mi_achievement_module._handle_foot_step_archpor_node_notify)
  self._events[EventID.LuaOnClaimFootStepRewardRsp] = pack(self, le_mi_achievement_module._handle_claim_foot_step_reward_rsp)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function le_mi_achievement_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function le_mi_achievement_module:_handle_sync_achievement_notify()
  self._all_achieve_data = dic_to_table(CsLeMiAchievementModuleUtil.GetAllAchievementData())
end

function le_mi_achievement_module:_handle_update_achieve_notify(achievement)
  if achievement then
    if self._all_achieve_data == nil then
      return
    end
    local new_data = achievement.value1
    local id = new_data.AchieveGroupId
    local old_is_can_get = le_mi_achievement_module:achieve_is_can_get(id)
    self._all_achieve_data[id] = new_data
    lua_event_module:send_event(lua_event_module.event_type.update_achieve_ntf, id, achievement.value2)
    lua_event_module:send_event(lua_event_module.event_type.refresh_le_mi_red_point)
    if not old_is_can_get and le_mi_achievement_module:achieve_is_can_get(id) then
      le_mi_achievement_module:add_achieve_tip(id)
    end
  end
end

function le_mi_achievement_module:_handle_finish_achieve_rsp(rsp)
  if is_null(rsp) then
    return
  end
  lua_event_module:send_event(lua_event_module.event_type.finish_achieve_rsp, rsp.Retcode, rsp.AchieveGroupId)
  lua_event_module:send_event(lua_event_module.event_type.refresh_le_mi_red_point)
end

function le_mi_achievement_module:_handle_foot_step_data_notify()
  lua_event_module:send_event(lua_event_module.event_type.foot_step_data_notify)
  lua_event_module:send_event(lua_event_module.event_type.refresh_le_mi_red_point)
end

function le_mi_achievement_module:_handle_foot_step_change_notify(data)
  lua_event_module:send_event(lua_event_module.event_type.foot_step_change_notify, data)
  lua_event_module:send_event(lua_event_module.event_type.refresh_le_mi_red_point)
end

function le_mi_achievement_module:_handle_foot_step_archpor_node_notify()
  lua_event_module:send_event(lua_event_module.event_type.foot_step_archpor_node_notify)
end

function le_mi_achievement_module:_handle_claim_foot_step_reward_rsp(ret_code)
  lua_event_module:send_event(lua_event_module.event_type.claim_foot_step_reward_rsp, ret_code)
  lua_event_module:send_event(lua_event_module.event_type.refresh_le_mi_red_point)
end

function le_mi_achievement_module:send_claim_foot_step_reward_req()
  if self:try_block_achievement_with_tip() then
    return
  end
  CsLeMiAchievementModuleUtil.ClaimFootStepRewardReq()
end

function le_mi_achievement_module:send_read_foot_step_type_req()
  CsLeMiAchievementModuleUtil.ReadFootStepTypeReq()
end

return le_mi_achievement_module
