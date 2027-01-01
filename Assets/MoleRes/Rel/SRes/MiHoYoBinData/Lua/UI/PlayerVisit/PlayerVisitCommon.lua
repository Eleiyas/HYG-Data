player_visit_module = player_visit_module or {}
player_visit_module.world_temp_close_visit_reason = {
  none = 0,
  island_edit = 1,
  room_edit = 2,
  npc_room_edit = 3,
  calc_score = 4,
  blueprint = 5,
  close_visit_permission = 6,
  npc_affair = 7,
  npc_visit = 8
}

function player_visit_module:is_station_poster_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseStationPoster)
end

function player_visit_module:try_block_station_poster_with_tip()
  if not self:is_station_poster_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function player_visit_module:open_edit_host_note_dialog(on_closed)
  local msg_limit = ExcelDataUtil.get_value(typeof(BMessageBoardCfg), 4).value
  local edit_data = {
    title = UIUtil.get_text_by_id("Liuyanban_Edit_Host_Message"),
    init_input_txt = CsPlayerVisitModuleUtil.DisplayHostNote or "",
    confirm_callback = pack(self, self._on_confirm_edit_host_note),
    after_close_callback = on_closed,
    confirm_btn_text = UIUtil.get_text_by_id("Common_Btn_Confirm"),
    max_char_limit = msg_limit,
    allow_empty = true
  }
  UIManagerInstance:open("UI/CommonUI/CommonInfoEditDialog", edit_data)
end

function player_visit_module:_on_confirm_edit_host_note(input_txt)
  CsPlayerVisitModuleUtil.MessageBoardNoteReq(input_txt or "")
end

return player_visit_module or {}
