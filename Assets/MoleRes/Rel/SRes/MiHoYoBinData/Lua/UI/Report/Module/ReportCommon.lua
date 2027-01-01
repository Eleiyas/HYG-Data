report_module = report_module or {}
report_module.type_group = 1
report_module.reason_group = 2
report_module.type_display_order = {
  1,
  27,
  2,
  4,
  5,
  9,
  21
}
report_module.screenshot_report_types = {
  [4] = true,
  [5] = true,
  [21] = true
}
report_module.screenshot_cd = 5

local function _send_default()
  report_module:_send_report()
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
end

local function _send_friend_chat()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  CsReportModuleUtil.ReportFriendChatRecord(d.target_uid, d.chat_item_index - 1, d.report_reason, d.report_text, d.context)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_world_chat()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  CsReportModuleUtil.ReportChatRecord(d.target_uid, d.chat_item_index, d.report_reason, d.report_text, d.context)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_little_corner()
  local d = report_module:get_data()
  if d.report_reason == 0 or not d.context then
    return
  end
  CsReportModuleUtil.SendLittleCornerReportReq(d.context, d.report_type, d.report_reason, d.report_text)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_magic_chat()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  local is_reply = d.target == report_module.report_target.magic_chat_reply
  CsReportModuleUtil.SendMagicChatReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, d.star_message_guid, d.star_message_reply_id, is_reply)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_bestie_moment()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  CsReportModuleUtil.SendBestieMomentReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, d.moment_guid, d.comment_id, d.file_key)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_share_photo()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  local photo_data = d.photo_data
  if photo_data.HasCloudFileKey and string.is_valid(photo_data.cloudFileKey) then
    CsReportModuleUtil.SendReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, nil, photo_data.cloudFileKey)
  elseif photo_data and string.is_valid(photo_data.tempCloudFileKey) then
    CsReportModuleUtil.SendReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, nil, photo_data.tempCloudFileKey)
  else
    CsReportModuleUtil.SendReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, nil, d.file_key)
  end
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_blueprint()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  CsReportModuleUtil.SendBlueprintReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, d.author_bp_guid, d.content_version, d.file_key)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_little_planet()
  report_module:send_with_snapshot(function(d)
    local is_get, x, y, z, radius = star_friend_social_module:try_get_info_star_sphere(d.target_uid)
    if not is_get then
      x, y, z, radius = 0, 0, 0, 0
    end
    CsReportModuleUtil.SendLittlePlanetReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, d.snapshot_url, d.snapshot_verify_state, x, y, z, radius)
  end)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
end

local function _send_station_promo()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  CsReportModuleUtil.SendStationPromoReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, "", d.content_version, d.file_key)
  if d.content_version_2 and d.content_version_2 ~= 0 then
    local note_type = report_module.report_target_config[report_module.report_target.station_note].report_type
    CsReportModuleUtil.SendStationNoteReportReq(note_type, d.report_reason, d.report_text, d.target_uid, d.target_message, d.content_version_2)
  end
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_station_note()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  CsReportModuleUtil.SendStationNoteReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, d.content_version)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_xhs_homepage_bg()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  CsReportModuleUtil.SendXhsHomepageBgReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, d.content_version, d.file_key)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_secret_santa()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  CsReportModuleUtil.SendSecretSantaReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, d.secret_santa_id)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

local function _send_lantern_wish()
  local d = report_module:get_data()
  if d.report_reason == 0 then
    return
  end
  CsReportModuleUtil.SendLanternWishReportReq(d.report_type, d.report_reason, d.report_text, d.target_uid, d.target_message, d.content_version, d.entity_guid, d.lantern_index)
  UIUtil.show_tips_by_text_id("ReportPage_txt_tip_title_1")
  report_module:call_over_callback()
end

report_module.report_target = {
  online_player = 1,
  friend_panel = 2,
  star_friend_info = 3,
  friend_chat = 4,
  world_chat = 5,
  message_board = 7,
  little_corner_post = 8,
  magic_chat_received = 9,
  magic_chat_reply = 10,
  sell_signboard = 11,
  friend_request = 12,
  bestie_space_photo = 13,
  bestie_space_comment = 14,
  little_corner_comment = 15,
  share_photo = 16,
  rabbit_photo_exhibition = 17,
  blueprint_custom = 18,
  little_planet = 19,
  station_promo = 20,
  station_note = 21,
  xhs_homepage_bg = 22,
  secret_santa = 23,
  lantern_wish = 24
}
report_module.report_target_config = {
  [report_module.report_target.online_player] = {report_type = nil, send = _send_default},
  [report_module.report_target.friend_panel] = {report_type = nil, send = _send_default},
  [report_module.report_target.star_friend_info] = {report_type = nil, send = _send_default},
  [report_module.report_target.friend_chat] = {report_type = 3, send = _send_friend_chat},
  [report_module.report_target.world_chat] = {report_type = 3, send = _send_world_chat},
  [report_module.report_target.message_board] = {report_type = 6, send = _send_default},
  [report_module.report_target.little_corner_post] = {report_type = 11, send = _send_little_corner},
  [report_module.report_target.magic_chat_received] = {report_type = 7, send = _send_magic_chat},
  [report_module.report_target.magic_chat_reply] = {report_type = 8, send = _send_magic_chat},
  [report_module.report_target.sell_signboard] = {report_type = 17, send = _send_default},
  [report_module.report_target.friend_request] = {report_type = 13, send = _send_default},
  [report_module.report_target.bestie_space_photo] = {report_type = 14, send = _send_bestie_moment},
  [report_module.report_target.bestie_space_comment] = {report_type = 15, send = _send_bestie_moment},
  [report_module.report_target.share_photo] = {report_type = 12, send = _send_share_photo},
  [report_module.report_target.rabbit_photo_exhibition] = {report_type = 10, send = _send_share_photo},
  [report_module.report_target.blueprint_custom] = {report_type = 20, send = _send_blueprint},
  [report_module.report_target.little_planet] = {report_type = 21, send = _send_little_planet},
  [report_module.report_target.station_promo] = {report_type = 22, send = _send_station_promo},
  [report_module.report_target.station_note] = {report_type = 23, send = _send_station_note},
  [report_module.report_target.xhs_homepage_bg] = {report_type = 24, send = _send_xhs_homepage_bg},
  [report_module.report_target.secret_santa] = {report_type = 25, send = _send_secret_santa},
  [report_module.report_target.lantern_wish] = {report_type = 26, send = _send_lantern_wish}
}
report_module.report_type_config = {
  [21] = {send = _send_little_planet}
}
return report_module
