local M = G.Class("GalacticBazaarActivityMatchDialog", G.UIWindow)
local base = G.UIWindow
local galactic_bazaar_activity_match_person_cls = "UI/GalacticBazaar/GalacticBazaarActivityMatchPersonItem"
local DANCE_ACTIVITY_ID = 1
local APPRAISAL_ACTIVITY_ID = 2
local dance_select_music_page_cls = "UI/GalacticBazaar/GalacticBazaarDanceSelectMusicPage"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/GalacticBazaarActivityMatchDialog"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._person_pool = {
    pool = {},
    active = {}
  }
end

function M:on_open()
  base.on_open(self)
  local extra_data = self:get_extra_data()
  self._activity_id = extra_data and extra_data.activity_id or 0
  if self._activity_id == 0 then
    Logger.LogWarning("[SceneActivity] GalacticBazaarActivityMatchDialog missing activity_id")
    self:close_self()
    return
  end
end

function M:on_enable()
  base.on_enable(self)
  if self._activity_id == 0 or not CsSceneActivityModuleUtil.IsLocalPlayerInActivityMatchPlayerList(self._activity_id) then
    self:close_self()
    return
  end
  self:refresh_view()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.SceneActivity.OnSceneActivityPlayerChanged, function(activity_id)
    if not CsSceneActivityModuleUtil.IsLocalPlayerInActivityMatchPlayerList(self._activity_id) then
      self:close_self()
      return
    end
    if activity_id == self._activity_id then
      self:refresh_view()
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:close_self()
  end)
  self:bind_callback(self._btn_start, pack(self, M._on_btn_start))
  self:bind_callback(self._btn_quit, pack(self, M._on_btn_quit))
  self:bind_callback(self._btn_change_song, pack(self, M._on_btn_change_song))
end

function M:_on_btn_change_song()
  if not CsSceneActivityModuleUtil.IsLocalPlayerDanceMatchLeader(self._activity_id) then
    return
  end
  UIManagerInstance:open(dance_select_music_page_cls)
end

function M:_on_btn_start()
  galactic_bazaar_module:set_match_state(false)
  local status = CsSceneActivityModuleUtil.GetActivityScheduleStatus(self._activity_id)
  if status then
    if status == 4 or status == 3 then
      UIUtil.show_tips_by_text_id("RhythmShow_StartInAdvance_StartTips5")
      return
    elseif status == 5 or status == 6 or status == 7 then
      UIUtil.show_tips_by_text_id("RhythmShow_StartInAdvance_StartTips6")
      return
    end
  end
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("RhythmShow_StartInAdvance_Tips1"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    CsSceneActivityModuleUtil.SceneActivityAgreeRunningReq(1)
    local match_list = CsSceneActivityModuleUtil.GetActivityMatchPlayerInfoList(self._activity_id)
    if match_list and 1 < match_list.Count then
      UIUtil.show_tips_by_text_id("RhythmShow_StartInAdvance_StartTips2")
    end
  end)
  popup:show()
end

function M:_on_btn_quit()
  CsSceneActivityModuleUtil.SceneActivityPlayerCancelJoinReq(self._activity_id)
  EventCenter.Broadcast(EventID.SceneActivity.LuaCloseGalacticBazaarMatchingDialog, nil)
  galactic_bazaar_module:set_match_state_to_open_tool(false)
  galactic_bazaar_module:set_match_state(false)
end

function M:refresh_view()
  if self._activity_id == DANCE_ACTIVITY_ID then
    self._activity_type_state:SetState(0)
  elseif self._activity_id == APPRAISAL_ACTIVITY_ID then
    self._activity_type_state:SetState(1)
  end
  local raw_person_list = CsSceneActivityModuleUtil.GetActivityMatchPlayerInfoList(self._activity_id)
  local person_list = {}
  if raw_person_list then
    for i = 0, raw_person_list.Count - 1 do
      table.insert(person_list, raw_person_list[i])
    end
  end
  local total_count = 0
  for _, person in ipairs(person_list) do
    if person.PlayerUid then
      total_count = total_count + 1
    end
  end
  local player_capacity = galactic_bazaar_module:get_activity_player_max_count(self._activity_id)
  if player_capacity <= 0 then
    Logger.LogWarning("[SceneActivity] GalacticBazaarActivityMatchDialog invalid player capacity: activity_id=" .. tostring(self._activity_id))
    self:close_self()
    return
  end
  UIUtil.set_text(self._tst_matching, TextMapFormatUtil.FormatInteger(total_count) .. "/" .. TextMapFormatUtil.FormatInteger(player_capacity))
  local match_leader_uid = 0
  if self._activity_id == DANCE_ACTIVITY_ID then
    match_leader_uid = CsSceneActivityModuleUtil.GetDanceMatchLeaderUid(self._activity_id)
  end
  self:_refresh_activity_dynamic_info()
  local person_count = #person_list
  if player_capacity > person_count then
    for i = person_count + 1, player_capacity do
      table.insert(person_list, "fake")
    end
  end
  galactic_bazaar_module:generate_and_refreshitems(self, self._person_pool, person_list, self._trans_item, self._trans_content, galactic_bazaar_activity_match_person_cls, function(item, data)
    item:_refresh_view(data, self._activity_id, match_leader_uid)
  end)
end

function M:_refresh_activity_dynamic_info()
  if self._activity_id == DANCE_ACTIVITY_ID then
    self:_refresh_dance_song_info()
    return
  end
  UIUtil.set_active(self._btn_change_song, false)
  if self._activity_id == APPRAISAL_ACTIVITY_ID then
    self:_refresh_appraisal_theme_info()
  end
end

function M:_refresh_appraisal_theme_info()
  UIUtil.set_text_with_dynamic_sprite(self._txt_dynamic, CsSceneActivityModuleUtil.GetCurAppraisalCompetitionTitle())
end

function M:_refresh_dance_song_info()
  local music_id = CsSceneActivityModuleUtil.GetDanceMatchMusicId(self._activity_id)
  local music_cfg = galactic_bazaar_module:get_dance_music_diffi_cfg(music_id, 0)
  UIUtil.set_text(self._txt_dynamic, galactic_bazaar_module:get_dance_music_name(music_id))
  if music_cfg and string.is_valid(music_cfg.theme) then
    UIUtil.set_image(self._img_song, music_cfg.theme, self:get_load_proxy())
  end
  self._txt_song_diffcult_state:SetState(CsSceneActivityModuleUtil.GetDanceMatchDifficulty(self._activity_id))
  UIUtil.set_active(self._btn_change_song, CsSceneActivityModuleUtil.IsLocalPlayerDanceMatchLeader(self._activity_id))
end

return M
