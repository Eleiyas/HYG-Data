le_mi_achievement_module = le_mi_achievement_module or {}

function le_mi_achievement_module:is_achievement_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseAchievement)
end

function le_mi_achievement_module:try_block_achievement_with_tip()
  if not self:is_achievement_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function le_mi_achievement_module:open_le_mi_achieve_page(data)
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateMilestone) then
    return false
  end
  if self:try_block_achievement_with_tip() then
    return false
  end
  UIManagerInstance:open("UI/LeMiAchieve/LeMiFootprintPage", data)
  return true
end

function le_mi_achievement_module:add_achieve_tip(id)
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateMilestone) then
    return
  end
  if UIManagerInstance:is_show("UI/LeMiAchieve/LeMiFootprintPage") then
    return
  end
  local server_data = self:get_cur_achieve_data_by_id(id)
  if not server_data then
    return
  end
  local step_id = server_data.GroupStepId
  if self.last_tip_id == id and self.last_tip_step_id == step_id then
    return
  end
  self.last_tip_id = id
  self.last_tip_step_id = step_id
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.lemi_achieve_tip, {id = id})
end

return le_mi_achievement_module
