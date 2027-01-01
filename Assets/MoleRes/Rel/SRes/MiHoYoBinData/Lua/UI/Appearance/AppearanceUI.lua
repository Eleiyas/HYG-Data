appearance_module = appearance_module or {}

function appearance_module:is_dress_up_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseDressUp)
end

function appearance_module:try_block_dress_up_with_tip()
  if not self:is_dress_up_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function appearance_module:open_appearance_page()
  if self:try_block_dress_up_with_tip() then
    return
  end
  UIManagerInstance:open("UI/Appearance/AppearancePage")
end

local function _is_attrib_unlock_tips_blocked()
  if gacha_module and gacha_module.is_in_draw_show and gacha_module:is_in_draw_show() then
    return true
  end
  return false
end

function appearance_module:open_attrib_unlock_tips(data)
  if _is_attrib_unlock_tips_blocked() then
    return
  end
  UIManagerInstance:open("UI/Appearance/AttribUnlockTips", data)
end

function appearance_module:open_appearance_page_with_preset(preset_info)
  if self:try_block_dress_up_with_tip() then
    return
  end
  UIManagerInstance:open("UI/Appearance/AppearancePage", preset_info)
end

function appearance_module:open_appearance_filter_dialog(args)
  UIManagerInstance:open("UI/CommonUI/SearchFilter/CommonGroupedFilterDialog", args)
end

return appearance_module
