accompanying_module = accompanying_module or {}

function accompanying_module:_init_data()
  self._total_foot_step = 0
  self._is_in_mutual_benefit_train = false
  self._is_foot_step_opened = false
end

function accompanying_module:add_event()
  accompanying_module:remove_event()
  self._events = {}
  self._events[EventID.OnFriendCompanionSummaryNotify] = pack(self, self.on_friend_companion_summary_notify)
  self._events[EventID.LuaMutualBenefitStateChanged] = pack(self, self.on_mutual_benefit_state_changed)
  self._events[EventID.LuaOnFootStepChangeNotify] = pack(self, self.on_foot_step_change_notify)
  self._events[EventID.LuaOnFootStepOpenedByCompanion] = pack(self, self.on_foot_step_opened_by_companion)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function accompanying_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function accompanying_module:on_friend_companion_summary_notify(foot_step_value)
  accompanying_module:open_settlement_tips(foot_step_value)
end

function accompanying_module:on_mutual_benefit_state_changed(state)
  local is_in_mutual_benefit_train = CsGameplayUtilitiesReactionUtil.IsInMutualBenefitTrain()
  if self._is_in_mutual_benefit_train ~= is_in_mutual_benefit_train then
    self._is_in_mutual_benefit_train = is_in_mutual_benefit_train
    self._total_foot_step = 0
    lua_event_module:send_event(lua_event_module.event_type.on_foot_step_change_notify_companion)
  end
end

function accompanying_module:on_foot_step_change_notify(data)
  if is_null(data) or not self._is_in_mutual_benefit_train then
    return
  end
  self._total_foot_step = self._total_foot_step + (data.AddedDistance or 0)
  lua_event_module:send_event(lua_event_module.event_type.on_foot_step_change_notify_companion)
end

function accompanying_module:on_foot_step_opened_by_companion(is_opened)
  self._is_foot_step_opened = is_opened or false
  lua_event_module:send_event(lua_event_module.event_type.on_foot_step_change_notify_companion)
end

function accompanying_module:get_total_foot_step()
  return self._total_foot_step
end

function accompanying_module:get_is_foot_step_opened()
  return self._is_foot_step_opened
end

function accompanying_module:clear_foot_step_opened()
  self._is_foot_step_opened = false
end

AccompanyingConst = AccompanyingConst or {}
AccompanyingConst.play_cfg_leader = 224
AccompanyingConst.play_cfg_follower = 225
AccompanyingConst.settlement_close_duration = 2
return accompanying_module
