quick_plant_module = quick_plant_module or {}

function quick_plant_module:add_event()
  quick_plant_module:remove_event()
  self._events = {}
  self._events[EventID.OnEnterQuickFarmingMode] = pack(self, quick_plant_module.open_quick_plant_page)
  self._events[EventID.OnExitQuickFarmingMode] = pack(self, quick_plant_module._on_exit_farming_tps_mode)
  self._events[EventID.LuaCheckIsInTpsMode] = pack(self, quick_plant_module._check_is_in_tps_mode)
  self._events[EventID.LuaOnPlayerEquipRsp] = pack(self, quick_plant_module._check_is_in_tps_mode)
  self._events[EventID.LuaCloseDialogPage] = pack(self, quick_plant_module._check_is_in_tps_mode)
  self._events[EventID.LuaPrepareShowPhotoDialog] = pack(self, quick_plant_module.close_quick_plant_page)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function quick_plant_module:_check_is_in_tps_mode()
  if CsPerformanceManagerUtil.GetCurGraph() ~= nil then
    return
  end
  if UIManagerInstance:get_is_clearing() then
    return
  end
  if CsQuickFarmingModuleUtil.LuaInQuickFarmMode then
    return
  end
  if GameplayUtilities_Farming.IsAvatarInTpsFarmMode(EntityUtil.get_player_entity_guid()) then
    if not UIManagerInstance:is_show("UI/QuickPlant/QuickPlantPage") then
      CsQuickFarmingModuleUtil.LuaInQuickFarmMode = true
      CsQuickFarmingModuleUtil.TryFillAllItemsToSlots()
      UIManagerInstance:open("UI/QuickPlant/QuickPlantPage", nil)
    end
    return
  end
end

local QUICK_PLANT_PAGE_PATH = "UI/QuickPlant/QuickPlantPage"
local HARVEST_HOLD_CHECK_INTERVAL = 0.1
local HARVEST_HOLD_GRACE = 0.3
local HARVEST_HOLD_TIMEOUT = 15

function quick_plant_module:_on_exit_farming_tps_mode()
  if self:_try_hold_page_for_harvest() then
    return
  end
  self:_clear_harvest_hold()
  quick_plant_module:close_quick_plant_page()
end

function quick_plant_module:is_holding_page_for_harvest()
  return self._harvest_hold_id ~= nil
end

function quick_plant_module:_is_quick_plant_page_active()
  local page = UIManagerInstance:is_show(QUICK_PLANT_PAGE_PATH)
  return page ~= nil and page.is_active
end

function quick_plant_module:_try_hold_page_for_harvest()
  if not CsQuickFarmingModuleUtil.IsQuickFarmSettingOn then
    return false
  end
  if not CsQuickFarmingModuleUtil.IsInCropHarvest() then
    return false
  end
  if not self:_is_quick_plant_page_active() then
    return false
  end
  self._harvest_hold_seq = (self._harvest_hold_seq or 0) + 1
  self._harvest_hold_id = self._harvest_hold_seq
  self:_tick_harvest_hold(self._harvest_hold_id, 0, 0)
  return true
end

function quick_plant_module:_clear_harvest_hold()
  self._harvest_hold_id = nil
end

function quick_plant_module:_tick_harvest_hold(hold_id, elapsed, idle_time)
  CsCoroutineManagerUtil.Invoke(HARVEST_HOLD_CHECK_INTERVAL, function()
    if self._harvest_hold_id ~= hold_id then
      return
    end
    elapsed = elapsed + HARVEST_HOLD_CHECK_INTERVAL
    if not self:_is_quick_plant_page_active() then
      self:_clear_harvest_hold()
      return
    end
    if GameplayUtilities_Farming.IsAvatarInTpsFarmMode(EntityUtil.get_player_entity_guid()) then
      self:_clear_harvest_hold()
      return
    end
    local is_busy = CsQuickFarmingModuleUtil.IsInCropHarvest() or CsQuickFarmingModuleUtil.IsToolSwitching()
    if is_busy then
      idle_time = 0
    else
      idle_time = idle_time + HARVEST_HOLD_CHECK_INTERVAL
    end
    local should_close = not CsQuickFarmingModuleUtil.IsQuickFarmSettingOn or idle_time >= HARVEST_HOLD_GRACE or elapsed >= HARVEST_HOLD_TIMEOUT
    if should_close then
      self:_clear_harvest_hold()
      quick_plant_module:close_quick_plant_page()
      return
    end
    self:_tick_harvest_hold(hold_id, elapsed, idle_time)
  end)
end

function quick_plant_module:open_quick_plant_page()
  self:_clear_harvest_hold()
  if CsQuickFarmingModuleUtil.LuaInQuickFarmMode then
    return
  end
  if not UIManagerInstance:is_show("UI/QuickPlant/QuickPlantPage") then
    self._open_by_equip = CsQuickFarmingModuleUtil.IsToolSwitching()
    CsQuickFarmingModuleUtil.LuaInQuickFarmMode = true
    CsQuickFarmingModuleUtil.TryFillAllItemsToSlots()
    quick_plant_module:init_all_select_slot()
    UIManagerInstance:open("UI/QuickPlant/QuickPlantPage", nil)
  end
end

function quick_plant_module:consume_open_by_equip()
  local val = self._open_by_equip == true
  self._open_by_equip = false
  return val
end

function quick_plant_module:close_quick_plant_page()
  self:_clear_harvest_hold()
  local page = UIManagerInstance:is_show(QUICK_PLANT_PAGE_PATH)
  if page ~= nil and page.is_active then
    hud_info_module:remove_hud_info_ui(hud_info_module.hud_ui_type.common_tip)
    UIManagerInstance:close(page.guid)
  end
end

function quick_plant_module:init_all_select_slot()
  local all_data = quick_plant_module:get_all_slots_data()
  for _, slots_data in pairs(all_data) do
    slots_data:InitSelectedSlot()
  end
end

function quick_plant_module:exit_tps_mode()
  CsQuickFarmingModuleUtil.ExitQuickFarmingModeByAbility()
end

function quick_plant_module:open_farming_bag()
  if quick_plant_module:get_cur_mode() ~= quick_plant_module.holding_mode.water_pot then
    back_bag_module:open_packet_page({
      back_bag_module.bag_show_type.farming,
      back_bag_module.bag_main_type.normal
    })
  end
end

function quick_plant_module:change_holding_mode(mode)
  local slots_data = quick_plant_module:get_slots_data_by_mode(mode)
  if slots_data ~= nil then
    slots_data:ActiveMode()
  end
end

function quick_plant_module:select_last_slot()
  local slots_data = quick_plant_module:get_current_slots_data()
  if slots_data ~= nil then
    slots_data:SelectLastCommonSlot()
  end
end

function quick_plant_module:select_next_slot()
  local slots_data = quick_plant_module:get_current_slots_data()
  if slots_data ~= nil then
    slots_data:SelectNextCommonSlot()
  end
end

function quick_plant_module:filter_bag_items(guids)
  local slots_data = quick_plant_module:get_current_slots_data()
  if slots_data == nil then
    return guids
  end
  return list_to_table(slots_data:FilterBagItems(guids))
end

function quick_plant_module:report_slot_edit()
  local mode = quick_plant_module:get_cur_mode()
  local page
  if mode == quick_plant_module.holding_mode.shovel then
    page = 0
  elseif mode == quick_plant_module.holding_mode.seed_bag then
    page = 1
  else
    return
  end
  local item_ids = {}
  local slots_data = quick_plant_module:get_current_slots_data()
  if slots_data ~= nil then
    for slot_id = 1, slots_data.SlotNum do
      if slots_data:IsCommonSlot(slot_id) then
        local slot_data = slots_data:GetSlotData(slot_id)
        if slot_data ~= nil and 0 < slot_data.ItemConfigId then
          table.insert(item_ids, slot_data.ItemConfigId)
        end
      end
    end
  end
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.quick_farming_slot_edit, "QuickFarmingSlotEdit", {
    page = page,
    item_list = "[" .. table.concat(item_ids, ",") .. "]"
  })
end

function quick_plant_module:equip_item(item, stack_guid)
  if stack_guid == nil or stack_guid == 0 then
    stack_guid = CsPacketModuleUtil.GetStackGuidByItemGuid(item.GUID)
  end
  local empty_slot_index = CsQuickFarmingModuleUtil.GetFirstEmptySlotIndex()
  if 0 < empty_slot_index then
    CsQuickFarmingModuleUtil.SetSlotData(empty_slot_index, stack_guid, item.ConFigID)
    quick_plant_module:report_slot_edit()
    return true
  else
    UIUtil.show_tips_by_text_id("QuickFarming_SlotFull_Tips")
  end
  return false
end

function quick_plant_module:unequip_item(item, stack_guid)
  if stack_guid == nil or stack_guid == 0 then
    stack_guid = CsPacketModuleUtil.GetStackGuidByItemGuid(item.GUID)
  end
  local cur_slots_data = quick_plant_module:get_current_slots_data()
  local target_slot_index = -1
  if stack_guid ~= nil and 0 < stack_guid then
    target_slot_index = cur_slots_data:GetSlotIndexForStack(stack_guid)
  end
  if target_slot_index <= 0 then
    target_slot_index = cur_slots_data:GetSlotIndexForItemId(item.ConFigID)
  end
  if 0 < target_slot_index then
    cur_slots_data:SetSlotData(target_slot_index, 0, 0)
    quick_plant_module:report_slot_edit()
  end
end

function quick_plant_module:unequip_item_by_slot_id(slot_id)
  local cur_slots_data = quick_plant_module:get_current_slots_data()
  local slot_data = cur_slots_data:GetSlotData(slot_id)
  if slot_data.ItemConfigId > 0 then
    cur_slots_data:SetSlotData(slot_id, 0, 0)
    quick_plant_module:report_slot_edit()
  end
end

function quick_plant_module:is_in_action()
  return EntityUtil.is_player_run_active() or not GameplayUtilities_Shovel.CanSwitchToolInTps() or CsQuickFarmingModuleUtil.IsHarvesting() or CsQuickFarmingModuleUtil.IsToolSwitching()
end

function quick_plant_module:get_cur_selected_index()
  return CsQuickFarmingModuleUtil.GetSelectedSlotIndex()
end

function quick_plant_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

return quick_plant_module
