companion_star_module = companion_star_module or {}
companion_star_module._open_seq = 0
companion_star_module._open_input_locked = false

function companion_star_module:is_stellar_bay_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseStellarBay)
end

function companion_star_module:try_block_stellar_bay_with_tip()
  if not self:is_stellar_bay_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function companion_star_module:cancel_open_detail()
  self._open_seq = self._open_seq + 1
  if self._open_input_locked then
    InputManagerIns:unlock_input(input_lock_from.Common)
    self._open_input_locked = false
  end
end

function companion_star_module:add_event()
  companion_star_module:remove_event()
  self._events = {}
  self._events[EventID.LuaOpenStarMapDetail] = pack(self, companion_star_module._open_detail)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function companion_star_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function companion_star_module:_open_detail(npc_id)
  if self:try_block_stellar_bay_with_tip() then
    EventCenter.Broadcast(EventID.Performance.OnStarMapDetailEnd, 0)
    return
  end
  local star_data = self:find_star_data(npc_id)
  if star_data then
    self:cancel_open_detail()
    local seq = self._open_seq
    CsNPCSphereLandManagerUtil.LoadMap(star_data.npcstarmapid, function()
      if self._open_seq ~= seq then
        return
      end
      CsNPCSphereLandManagerUtil.ShowStar(star_data.npcstarid)
      self:set_detail_page_data(star_data, companion_star_module.open_detail_from.performance)
      UIManagerInstance:open("UI/CompanionStarDetail/StarBayPage", {reset = true})
    end)
  else
    EventCenter.Broadcast(EventID.Performance.OnStarMapDetailEnd, 0)
  end
end

function companion_star_module:open_detail_by_npc_id(npc_id)
  if not npc_id or npc_id == 0 then
    return
  end
  if self:try_block_stellar_bay_with_tip() then
    return
  end
  if not CsCompanionStarModuleUtil.ExchangedContact(npc_id) then
    return
  end
  self:refresh_all_unlock_data()
  local star_data = self:find_star_data(npc_id)
  if star_data then
    self:cancel_open_detail()
    local seq = self._open_seq
    InputManagerIns:lock_input(input_lock_from.Common)
    self._open_input_locked = true
    CsNPCSphereLandManagerUtil.LoadMap(star_data.npcstarmapid, function()
      if self._open_seq ~= seq then
        return
      end
      InputManagerIns:unlock_input(input_lock_from.Common)
      self._open_input_locked = false
      CsNPCSphereLandManagerUtil.ShowStar(star_data.npcstarid)
      self:set_detail_page_data(star_data, companion_star_module.open_detail_from.loading)
      UIManagerInstance:open("UI/CompanionStarDetail/StarBayPage", {reset = true})
    end)
  end
end

function companion_star_module:open_detail()
  if self:try_block_stellar_bay_with_tip() then
    return
  end
  companion_star_module:start_debug_timer_log()
  self:refresh_all_unlock_data()
  local detail_page_data = self:get_detail_page_data()
  local star_data
  if detail_page_data == nil or detail_page_data.star_data == nil then
    if not self.unlocked_npc or #self.unlocked_npc <= 0 then
      return
    end
    star_data = self.unlocked_npc[1]
    if not star_data then
      Logger.LogWarning("星系进入失败，无法读取到配置")
      return
    end
    self:set_detail_page_data(star_data, companion_star_module.open_detail_from.loading)
  else
    star_data = detail_page_data.star_data
  end
  self:cancel_open_detail()
  local seq = self._open_seq
  companion_star_module:debug_timer_log("开始调起星湾场景", companion_star_module.debug_log_type.Scene)
  self:_init_screen_setting_obj(function(success)
    if self._open_seq ~= seq then
      return
    end
    if not success then
      return
    end
    companion_star_module:debug_timer_log("场景-光照配置加载完成", companion_star_module.debug_log_type.Scene)
    companion_star_module:debug_timer_log("场景-开始Map加载", companion_star_module.debug_log_type.Scene)
    InputManagerIns:lock_input(input_lock_from.Common)
    self._open_input_locked = true
    CsNPCSphereLandManagerUtil.LoadMap(star_data.npcstarmapid, function()
      if self._open_seq ~= seq then
        return
      end
      companion_star_module:debug_timer_log("场景-Map加载完成", companion_star_module.debug_log_type.Scene)
      InputManagerIns:unlock_input(input_lock_from.Common)
      self._open_input_locked = false
      companion_star_module:debug_timer_log("开始调起星湾UI", companion_star_module.debug_log_type.UI)
      UIManagerInstance:open("UI/CompanionStarDetail/StarBayPage", {reset = true})
    end)
  end)
end

return companion_star_module
