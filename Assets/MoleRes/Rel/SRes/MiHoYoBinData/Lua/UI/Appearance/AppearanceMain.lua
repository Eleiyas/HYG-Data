appearance_module = appearance_module or {}
appearance_module.temp_player_owner = {
  appearance = "appearance",
  hair_dyeing = "hair_dyeing"
}

function appearance_module:add_event()
  appearance_module:remove_event()
  self._events = {}
  self._events[EventID.OnWearingClothExpiredNotify] = pack(self, self.on_wearing_cloth_expired_notify)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function appearance_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function appearance_module:on_wearing_cloth_expired_notify()
  if UIManagerInstance:is_show("UI/PacketView/NewPacketPage") or UIManagerInstance:is_show("UI/Appearance/AppearancePage") then
    return
  end
  UIUtil.show_tips_by_text_id("ChangeClothes_Time_Tips1")
end

function appearance_module:save_all()
  return CsAppearanceManagerUtil.SaveAll()
end

function appearance_module:save_all_not_init()
  return CsAppearanceManagerUtil.SaveAllNotInit()
end

function appearance_module:set_image_by_color_block_id(img_color, img_icon, color_block_id, proxy)
  local color_lst = CsDyeingModuleUtil.GetColorByColorBlockId(color_block_id)
  local color_tb = list_to_table(color_lst)
  local has_texture = CsDyeingModuleUtil.ColorBlockHasTexture(color_block_id)
  local icon_path = CsDyeingModuleUtil.GetColorBlockIconPath(color_block_id)
  if icon_path then
    UIUtil.set_active(img_color, false)
    UIUtil.set_active(img_icon, true)
    if string.is_valid(icon_path) then
      UIUtil.set_image(img_icon, icon_path, proxy)
    end
    return
  end
  UIUtil.set_active(img_color, true)
  UIUtil.set_active(img_icon, false)
  local color = CsDyeingModuleUtil.GetDisplayColorByColorBlockId(color_block_id)
  UIUtil.set_image_color(img_color, color)
end

function appearance_module:set_image_color_by_id(img, unlockId)
  UIUtil.set_active(img, true)
  CsAppearanceManagerUtil.SetImageColorById(img, unlockId)
end

function appearance_module:update_player_euler_angles_y(euler_angle_y)
  CsAppearanceManagerUtil.UpdatePlayerEulerAnglesY(euler_angle_y)
end

function appearance_module:get_player_all_cloth_make_guid_and_num()
  return CsAppearanceModuleUtil.GetPlayerAllClothMakeGuidAndNum()
end

function appearance_module:change_pose_by_tag(tag, callback)
  CsAppearanceManagerUtil.ChangePoseByTag(tag, callback)
end

function appearance_module:play_change_clothes_perform()
  CsAppearanceManagerUtil.PlayChangeClothesPerformOnScenePlayer()
end

function appearance_module:play_dress_up_pose(display_tag, idle_tag)
  CsAppearanceManagerUtil.PlayDressUpPose(display_tag or "", idle_tag or "")
end

function appearance_module:is_holding_dress_up_holdable()
  return CsAppearanceManagerUtil.IsHoldingDressupHoldable()
end

function appearance_module:is_preset_same_as_current_cache(preset_id)
  return CsAppearanceManagerUtil.IsPresetSameAsCurrentCache(preset_id)
end

function appearance_module:get_suit_data_list()
  return list_to_table(CsAppearanceManagerUtil.GetSuitDataList()) or {}
end

function appearance_module:is_complete_suit_by_suit_id(suit_id)
  return CsAppearanceManagerUtil.IsCompleteSuitBySuitId(suit_id)
end

function appearance_module:get_clothing_guids(tags, sort_type)
  return list_to_table(CsAppearanceManagerUtil.GetClothingGuids(tags, sort_type)) or {}
end

function appearance_module:clothing_is_worn_by_guid(guid)
  return CsAppearanceManagerUtil.ClothingIsWornByGuid(guid)
end

function appearance_module:create_temp_player(player_root, owner)
  self._temp_player_owner = owner
  local skip_dressup_holdable = owner == self.temp_player_owner.hair_dyeing
  CsAppearanceManagerUtil.CreateTempPlayer(player_root, true, skip_dressup_holdable)
end

function appearance_module:destroy_temp_player(owner)
  if owner ~= nil and self._temp_player_owner ~= owner then
    return
  end
  self._temp_player_owner = nil
  CsAppearanceManagerUtil.DestroyTempPlayer()
end

function appearance_module:put_on_cloth_by_guid(guid)
  return CsAppearanceManagerUtil.PutOnClothByGuid(guid)
end

function appearance_module:take_off_cloth_by_guid(guid)
  return CsAppearanceManagerUtil.TakeOffClothByGuid(guid)
end

function appearance_module:reset_cloth()
  return CsAppearanceManagerUtil.ResetCloth()
end

function appearance_module:restore_scene_appearance()
  CsAppearanceManagerUtil.RestoreSceneAppearanceToEntity()
end

function appearance_module:refresh_temp_player_from_cache()
  CsAppearanceManagerUtil.RefreshTempPlayerFromCache()
end

function appearance_module:is_current_same_as_ori_player_info()
  return CsAppearanceManagerUtil.IsCurrentSameAsOriPlayerInfo()
end

function appearance_module:take_off_all_cloth()
  return CsAppearanceManagerUtil.TakeOffAllCloth()
end

function appearance_module:cloth_can_undo()
  return CsAppearanceManagerUtil.ClothCanUndo()
end

function appearance_module:cloth_can_redo()
  return CsAppearanceManagerUtil.ClothCanRedo()
end

function appearance_module:cloth_undo_last_action()
  return CsAppearanceManagerUtil.ClothUndoLastAction()
end

function appearance_module:cloth_redo_next_action()
  return CsAppearanceManagerUtil.ClothRedoNextAction()
end

function appearance_module:get_cloth_action_operated_cfg_id()
  return CsAppearanceManagerUtil.GetClothActionOperatedCfgId()
end

function appearance_module:cloth_is_need_save()
  return CsAppearanceManagerUtil.ClothIsNeedSave()
end

function appearance_module:set_cloth_show_state_by_part_ids(part_ids, is_show)
  return CsAppearanceManagerUtil.SetClothShowStateByPartIds(part_ids or {}, is_show)
end

function appearance_module:save_current_outfit_preset(preset_id)
  if preset_id < 0 then
    return
  end
  CsAppearanceModuleUtil.SaveCurrentOutfitPreset(preset_id)
end

function appearance_module:is_outfit_rename_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseOutfitSchemeRename)
end

function appearance_module:try_block_outfit_rename_with_tip()
  if not self:is_outfit_rename_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function appearance_module:rename_outfit_preset(preset_id, new_name)
  if self:try_block_outfit_rename_with_tip() then
    return
  end
  CsAppearanceModuleUtil.RenameOutfitPreset(preset_id, new_name)
end

function appearance_module:delete_outfit_preset(preset_id)
  CsAppearanceModuleUtil.DeleteOutfitPreset(preset_id)
end

function appearance_module:apply_outfit_preset(preset_id)
  return CsAppearanceModuleUtil.ApplyOutfitPreset(preset_id)
end

function appearance_module:get_attrib_ids(outfit_id, sort_type, is_color)
  return list_to_table(CsAppearanceManagerUtil.GetAttribIds(outfit_id, sort_type, is_color or false)) or {}
end

function appearance_module:attrib_is_active(cfg_id)
  return CsAppearanceManagerUtil.AttribIsActive(cfg_id)
end

function appearance_module:color_block_is_active(style_id, region_id, color_block_id)
  return CsAppearanceManagerUtil.ColorIsActive(style_id, region_id, color_block_id)
end

function appearance_module:get_attrib_ids_by_type(attrib_type)
  return list_to_table(CsAppearanceModuleUtil.GetAttribIdsByType(attrib_type))
end

function appearance_module:get_unlocked_color_ids_by_style_id(style_id, region_id)
  region_id = region_id or 1
  return list_to_table(CsAppearanceManagerUtil.GetUnlockedColorIdsByRegion(style_id, region_id))
end

function appearance_module:active_attrib_by_id(cfg_id)
  return CsAppearanceManagerUtil.ActiveAttribById(cfg_id)
end

function appearance_module:active_color_by_block_id(style_id, region_id, color_block_id)
  return CsAppearanceManagerUtil.ActiveAttribColorById(style_id, region_id, color_block_id)
end

function appearance_module:is_style_unlocked(style_id)
  return CsAppearanceModuleUtil.IsStyleUnlocked(style_id)
end

function appearance_module:reset_attrib()
  return CsAppearanceManagerUtil.ResetAttrib()
end

function appearance_module:inactive_all_attrib()
  return CsAppearanceManagerUtil.InactiveAllAttrib()
end

function appearance_module:attrib_can_undo()
  return CsAppearanceManagerUtil.AttribCanUndo()
end

function appearance_module:attrib_can_redo()
  return CsAppearanceManagerUtil.AttribCanRedo()
end

function appearance_module:attrib_undo_last_action()
  return CsAppearanceManagerUtil.AttribUndoLastAction()
end

function appearance_module:attrib_redo_next_action()
  return CsAppearanceManagerUtil.AttribRedoNextAction()
end

function appearance_module:get_attrib_action_operated_cfg_id()
  return CsAppearanceManagerUtil.GetAttribActionOperatedCfgId()
end

function appearance_module:attrib_is_need_save()
  return CsAppearanceManagerUtil.AttribIsNeedSave()
end

return appearance_module
