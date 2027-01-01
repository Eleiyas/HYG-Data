photo_module = photo_module or {}
photo_module._cname = "photo_module"

function photo_module:is_face_to_face_share_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseFaceToFacePhoto)
end

function photo_module:can_show_face_to_face_share_button()
  return not self:is_face_to_face_share_blocked()
end

function photo_module:try_block_face_to_face_share_with_tip()
  if not self:is_face_to_face_share_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function photo_module:share_photo_multiple(share_photo_list, uid)
  if is_null(share_photo_list) then
    return
  end
  if self:try_block_face_to_face_share_with_tip() then
    return
  end
  local share_max_count = self:get_share_photo_max_num()
  if share_max_count < #share_photo_list then
    UIUtil.show_tips_by_text_id("Photo_Share_Tips2", share_max_count)
    return
  end
  for i, v in pairs(share_photo_list) do
    local params = {}
    params.trans_no = v.photoId
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.try_share_photo, "try_share_photo", params)
  end
  UIManagerInstance:close_all_stack_window_without_main_page()
  EventCenter.Broadcast(EventID.CameraControl.ClosePhotographCamera, 0)
  if uid == nil then
    CsGameplayUtilitiesReactionUtil.StartSharePhoto(share_photo_list)
  else
    CsGameplayUtilitiesReactionUtil.StartSharePhoto(share_photo_list, uid)
  end
end

function photo_module:share_photo_single(share_photo)
  if is_null(share_photo) then
    return
  end
  if self:try_block_face_to_face_share_with_tip() then
    return
  end
  local params = {}
  params.trans_no = share_photo.photoId
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.try_share_photo, "try_share_photo", params)
  UIManagerInstance:close_all_stack_window_without_main_page()
  EventCenter.Broadcast(EventID.CameraControl.ClosePhotographCamera, 0)
  CsGameplayUtilitiesReactionUtil.StartSharePhoto({share_photo})
end

function photo_module:get_share_photo_max_num()
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 137)
  return cfg.value
end

function photo_module:check_share_channel_enable(share_cfg)
  if is_null(share_cfg) then
    return false
  end
  if not share_cfg.show then
    return false
  end
  local is_block = CsShareManagerUtil.GetChannelIsBlockByChannelStr(share_cfg.shareplatform)
  if is_block then
    return false
  end
  local type = share_cfg.type
  local cur_type = CsGameManagerUtil.gameConfig:IsCN() and "Domestic" or "Foreign"
  if cur_type ~= type then
    return false
  end
  return true
end

return photo_module or {}
