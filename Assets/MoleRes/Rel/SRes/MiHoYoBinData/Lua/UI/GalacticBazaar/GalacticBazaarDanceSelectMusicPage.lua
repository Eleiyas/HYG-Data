local M = G.Class("GalacticBazaarDanceSelectMusicPage", G.UIWindow)
local base = G.UIWindow
M.Difficulty = {
  Easy = 0,
  Normal = 1,
  Hard = 2
}
local TEXT_ID_GO_DEFAULT = "GalacticBazaarDanceSelectMusicPage_txt_2"
local TEXT_ID_MODIFY_CONFIRM = "RHYTHMSHOW_MODIFY_CONFIRM"
local TEXT_ID_OTHER_PLAYER_CREATED = "RhythmShow_OtherPlayerCreat"
local TEXT_ID_OTHER_PLAYER_CREATED_TITLE = "RHYTHMSHOW_HOST_START_TITLE"
local TEXT_ID_MODIFY_SUCCESS = "RHYTHMSHOW_MODIFY_SUCCESS"
local TEXT_ID_MODIFY_FAILED = "RHYTHMSHOW_MODIFY_FAILED"
local PREVIEW_MUSIC_EVENT = WType.event.PlayMusic_Act_DancingStage or 0
local ACTIVITY_STATUS_OPEN = 2
local PREVIEW_LOOP_MIN_INTERVAL = 1.0

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/GalacticBazaarDanceSelectMusicPage"
  self.config.type = EUIType.Page
  self._music_item_panels = {}
  self._music_data = nil
  self._music_list_inited = false
  self._scroll_to_selected_on_enable = false
  self._is_modify_mode = false
  self._modify_base_music_id = 0
  self._modify_base_diffi = 0
  self._modify_pending = false
  self._preview_seq = 0
  self._preview_music_id = 0
  self._preview_playing_id = 0
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self._music_item_cls = "UI/GalacticBazaar/GalacticBazaarDanceSelectMusicItem"
  self:_setup_music_list()
  self:_add_btn_listener()
end

function M:_setup_music_list()
  if is_null(self._music_list) then
    return
  end
  local tog_group = self._music_list:GetComponent(typeof(ToggleGroupEx))
  if not_null(tog_group) then
    tog_group.allowSwitchOff = true
  end
  self._music_list:SetRecycleItemCallback(function(go)
    if is_null(go) then
      return
    end
    local item = self._music_item_panels[go:GetInstanceID()]
    if item then
      item:set_selected(false)
    end
  end)
end

function M:on_open()
  base.on_open(self)
  self:_apply_initial_selection(self:_get_music_list())
  self._scroll_to_selected_on_enable = true
end

function M:on_enable()
  base.on_enable(self)
  local extra = self:get_extra_data()
  if extra and extra.on_result then
    self._on_result = extra.on_result
    self:set_extra_data(nil)
  end
  self._go_selected = false
  self._modify_pending = false
  self:_refresh_modify_mode()
  self:_refresh_music_list()
end

function M:_refresh_modify_mode()
  local activity_id = galactic_bazaar_module:get_cur_activity_id()
  self._is_modify_mode = CsSceneActivityModuleUtil.IsLocalPlayerDanceMatchLeader(activity_id)
  if self._is_modify_mode then
    self._modify_base_music_id = CsSceneActivityModuleUtil.GetDanceMatchMusicId(activity_id)
    self._modify_base_diffi = CsSceneActivityModuleUtil.GetDanceMatchDifficulty(activity_id)
  else
    self._modify_base_music_id = 0
    self._modify_base_diffi = 0
  end
end

local function _notify_result(self, result)
  if self._on_result then
    self._on_result(result)
    self._on_result = nil
  end
end

local function _send_join_request(music_id, difficulty)
  local activity_id = galactic_bazaar_module:get_cur_activity_id()
  if CsSceneActivityModuleUtil.IsLocalPlayerInActivityMatchPlayerList(activity_id) then
    CsSceneActivityModuleUtil.ChangeDanceCompetitionJoinInfo(activity_id, music_id, difficulty)
  else
    CsSceneActivityModuleUtil.JoinDanceCompetition(activity_id, music_id, difficulty)
  end
end

function M:close_self()
  if not self._go_selected then
    _notify_result(self, 0)
  end
  base.close_self(self)
end

function M:on_disable()
  self._modify_pending = false
  self:_stop_music_preview()
  base.on_disable(self)
end

function M:on_close()
  self:_stop_music_preview()
  base.on_close(self)
end

function M:on_destroy()
  self:_stop_music_preview()
  if not_null(self._music_list) then
    self._music_list:Close()
  end
  self._music_item_panels = {}
  self._music_data = nil
  self._music_list_inited = false
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.SceneActivity.OnSceneActivityChangeJoinInfoResult, pack(self, M._on_change_join_info_result))
  self:add_evt_listener(EventID.SceneActivity.OnSceneActivityPlayerChanged, function(activity_id)
    if activity_id ~= galactic_bazaar_module:get_cur_activity_id() then
      return
    end
    self:_refresh_modify_mode()
    self:_refresh_go_button()
    self:_refresh_music_preview()
  end)
  self:add_evt_listener(EventID.onAfterLanguageChange, function()
    if not self:is_showing() then
      return
    end
    galactic_bazaar_module:_clear_dance_music_cache()
    self:_refresh_music_list()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_btn_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._tog_easy, function(is_on)
    if is_on then
      self:_on_diffi_toggle(M.Difficulty.Easy)
    end
  end)
  self:bind_callback(self._tog_mid, function(is_on)
    if is_on then
      self:_on_diffi_toggle(M.Difficulty.Normal)
    end
  end)
  self:bind_callback(self._tog_hard, function(is_on)
    if is_on then
      self:_on_diffi_toggle(M.Difficulty.Hard)
    end
  end)
  self:bind_callback(self._btn_tutorial, function()
    tutorial_module:open_tutorial_handbook_page_with_tutorial_id(5, 5, 1)
  end)
  self:bind_callback(self._btn_go, pack(self, M._on_btn_go))
end

function M:_on_diffi_toggle(diffi)
  galactic_bazaar_module:set_dance_music_diffi(diffi)
  self:_refresh_hostory_score()
  self:_refresh_go_button()
end

function M:_refresh_go_button()
  local text_id = TEXT_ID_GO_DEFAULT
  if self._is_modify_mode and self:_has_modified_selection() then
    text_id = TEXT_ID_MODIFY_CONFIRM
  end
  UIUtil.set_text_by_id(self._btn_go, text_id)
end

function M:_has_modified_selection()
  return galactic_bazaar_module:get_dance_music_id() ~= self._modify_base_music_id or galactic_bazaar_module:get_dance_music_diffi() ~= self._modify_base_diffi
end

function M:_on_btn_go()
  if self._modify_pending then
    return
  end
  if self._is_modify_mode then
    self:_on_btn_confirm_modify()
    return
  end
  local activity_id = galactic_bazaar_module:get_cur_activity_id()
  local match_music_id = CsSceneActivityModuleUtil.GetDanceMatchMusicId(activity_id)
  if match_music_id ~= 0 and not CsSceneActivityModuleUtil.IsLocalPlayerDanceMatchLeader(activity_id) then
    self:_show_other_player_created_popup(match_music_id, CsSceneActivityModuleUtil.GetDanceMatchDifficulty(activity_id))
    return
  end
  self:_confirm_and_close(galactic_bazaar_module:get_dance_music_id(), galactic_bazaar_module:get_dance_music_diffi())
end

function M:_on_btn_confirm_modify()
  if not self:_has_modified_selection() then
    self:close_self()
    return
  end
  self._modify_pending = true
  CsSceneActivityModuleUtil.ChangeDanceCompetitionJoinInfo(galactic_bazaar_module:get_cur_activity_id(), galactic_bazaar_module:get_dance_music_id(), galactic_bazaar_module:get_dance_music_diffi())
end

function M:_on_change_join_info_result(data)
  if not self._modify_pending or data == nil then
    return
  end
  local activity_id = galactic_bazaar_module:get_cur_activity_id()
  if data.value1 ~= 0 and data.value1 ~= activity_id then
    return
  end
  self._modify_pending = false
  local success = data.value2 == 1
  self._go_selected = success
  UIUtil.show_tips_by_text_id(success and TEXT_ID_MODIFY_SUCCESS or TEXT_ID_MODIFY_FAILED)
  if success then
    _notify_result(self, 1)
  end
  self:close_self()
end

function M:_show_other_player_created_popup(music_id, difficulty)
  local diffi_cfg = galactic_bazaar_module:get_dance_music_diffi_cfg(music_id, difficulty)
  local popup = UIUtil.get_confirm_popup()
  popup:set_style(ConfirmPopupStyle.ForcedPopup)
  popup:set_texts(UIUtil.get_text_by_id(TEXT_ID_OTHER_PLAYER_CREATED, galactic_bazaar_module:get_dance_music_name(music_id), diffi_cfg and diffi_cfg.leveldesc or ""), UIUtil.get_text_by_id("Common_Confirm"), nil, UIUtil.get_text_by_id(TEXT_ID_OTHER_PLAYER_CREATED_TITLE))
  popup:set_callbacks(function()
    if not self:is_showing() then
      return
    end
    self:_confirm_and_close(music_id, difficulty)
  end)
  popup:show()
end

function M:_confirm_and_close(music_id, difficulty)
  self._go_selected = true
  _notify_result(self, 1)
  _send_join_request(music_id, difficulty)
  base.close_self(self)
end

function M:_get_music_list()
  return galactic_bazaar_module:get_dance_music_list()
end

function M:_find_music_cfg_in_list(music_id, music_list)
  if not music_id or not music_list then
    return nil, nil
  end
  for i, row in ipairs(music_list) do
    if row.id == music_id then
      return row, i - 1
    end
  end
  return nil, nil
end

function M:_update_music_detail_ui(cfg)
  if is_null(cfg) then
    return
  end
  UIUtil.set_image(self._img_music, cfg.theme, self:get_load_proxy())
  UIUtil.set_text(self._txt_music, cfg.name)
  self:_refresh_hostory_score()
end

function M:_refresh_hostory_score()
  local music_id = galactic_bazaar_module:get_dance_music_id()
  local diffi = galactic_bazaar_module:get_dance_music_diffi()
  local diffi_to_score = galactic_bazaar_module:get_dance_music_history_best_score(music_id)
  local best_score = 0
  if not_null(diffi_to_score) then
    if diffi_to_score.TryGetValue then
      local ok, score = diffi_to_score:TryGetValue(diffi)
      if ok then
        best_score = score or 0
      end
    else
      best_score = diffi_to_score[diffi] or 0
    end
  end
  UIUtil.set_text(self._txt_score, best_score)
  local appraise = galactic_bazaar_module:get_dance_appraise_by_score(best_score, music_id, diffi)
  UIUtil.set_text(self._txt_evaluate, appraise)
  self:_set_diffi_state(diffi)
end

function M:_on_circular_item_update(go, index)
  if is_null(go) or not self._music_data then
    return
  end
  local data = self._music_data[index + 1]
  if not data then
    return
  end
  local instance_id = go:GetInstanceID()
  local item = self._music_item_panels[instance_id]
  if not item then
    item = self:add_panel(self._music_item_cls, go)
    self._music_item_panels[instance_id] = item
  end
  item:set_active(true)
  item:set_data(data, function(cfg)
    self:_on_music_selected(cfg)
  end)
  local was_on = item:is_toggle_on()
  local is_selected = galactic_bazaar_module:get_dance_music_id() == data.id
  item:set_selected(is_selected)
  if was_on and not is_selected then
    self:_sync_selected_item_toggle()
  end
end

function M:_sync_selected_item_toggle()
  local cur_id = galactic_bazaar_module:get_dance_music_id()
  local selected_item
  for _, item in pairs(self._music_item_panels) do
    if not_null(item.game_obj) and item.game_obj.activeSelf then
      local cfg = item:get_cfg()
      if cfg and cfg.id == cur_id then
        selected_item = item
      else
        item:set_selected(false)
      end
    end
  end
  if selected_item then
    selected_item:set_selected(true)
  end
end

function M:_refresh_music_list()
  if is_null(self._music_list) then
    return
  end
  local music_list = self:_get_music_list()
  self._music_data = music_list
  local sel_cfg, sel_index = self:_find_music_cfg_in_list(galactic_bazaar_module:get_dance_music_id(), music_list)
  local should_scroll = self._scroll_to_selected_on_enable
  self._scroll_to_selected_on_enable = false
  
  local function on_update(go, index)
    self:_on_circular_item_update(go, index)
  end
  
  if not self._music_list_inited then
    self._music_list:Init(#music_list, on_update, sel_index or 0)
    self._music_list_inited = true
  else
    self._music_list:Reload(#music_list, on_update)
    if should_scroll and sel_index then
      self._music_list:ScrollTo(sel_index)
    end
  end
  if sel_cfg then
    self:_apply_diffi_toggle(galactic_bazaar_module:get_dance_music_diffi())
    self:_update_music_detail_ui(sel_cfg)
  end
  self:_refresh_go_button()
  self:_refresh_music_preview()
end

function M:_apply_initial_selection(music_list)
  local activity_id = galactic_bazaar_module:get_cur_activity_id()
  local match_music_id = CsSceneActivityModuleUtil.GetDanceMatchMusicId(activity_id)
  if match_music_id ~= 0 and self:_find_music_cfg_in_list(match_music_id, music_list) then
    galactic_bazaar_module:set_dance_music_id(match_music_id)
    galactic_bazaar_module:set_dance_music_diffi(CsSceneActivityModuleUtil.GetDanceMatchDifficulty(activity_id))
    return
  end
  if music_list[1] then
    galactic_bazaar_module:set_dance_music_id(music_list[1].id)
  end
  galactic_bazaar_module:set_dance_music_diffi(M.Difficulty.Easy)
end

function M:_apply_diffi_toggle(diffi)
  local diffi_togs = {
    [M.Difficulty.Easy] = self._tog_easy,
    [M.Difficulty.Normal] = self._tog_mid,
    [M.Difficulty.Hard] = self._tog_hard
  }
  local tog = diffi_togs[diffi]
  if is_null(tog) then
    diffi = M.Difficulty.Easy
    tog = self._tog_easy
  end
  galactic_bazaar_module:set_dance_music_diffi(diffi)
  if not_null(tog) then
    tog.isOn = true
  end
end

function M:_on_music_selected(cfg)
  if is_null(cfg) then
    return
  end
  local id_changed = galactic_bazaar_module:get_dance_music_id() ~= cfg.id
  galactic_bazaar_module:set_dance_music_id(cfg.id)
  if id_changed then
    self:_apply_diffi_toggle(M.Difficulty.Easy)
  end
  self:_update_music_detail_ui(cfg)
  self:_refresh_go_button()
  self:_refresh_music_preview()
  if not id_changed then
    return
  end
  self:_sync_selected_item_toggle()
end

function M:_set_diffi_state(diffi)
  if not_null(self._diffi_state) then
    self._diffi_state:SetState(diffi)
  end
end

function M:get_cur_music_diffi_cfg(level)
  return galactic_bazaar_module:get_dance_music_diffi_cfg(galactic_bazaar_module:get_dance_music_id(), level)
end

local function _parse_preview_music(str)
  if not string.is_valid(str) then
    return nil
  end
  local group_str, state_str = string.match(str, "^%s*(%d+)%s*,%s*(%d+)%s*$")
  if group_str then
    local group, state = tonumber(group_str), tonumber(state_str)
    if group and state and group ~= 0 and state ~= 0 then
      return {
        event_id = PREVIEW_MUSIC_EVENT,
        state_group = group,
        state = state
      }
    end
    return nil
  end
  local trimmed = string.match(str, "^%s*(.-)%s*$") or str
  local event_id = string.match(trimmed, "^%d+$") and tonumber(trimmed) or WType.event[trimmed]
  if event_id and event_id ~= 0 then
    return {event_id = event_id}
  end
  return nil
end

function M:_can_preview_music()
  local status = CsSceneActivityModuleUtil.GetActivityScheduleStatus(galactic_bazaar_module:get_cur_activity_id())
  return status == nil or status <= ACTIVITY_STATUS_OPEN
end

function M:_refresh_music_preview()
  if not self:is_showing() or not self:_can_preview_music() then
    self:_stop_music_preview()
    return
  end
  local music_id = galactic_bazaar_module:get_dance_music_id()
  if music_id == self._preview_music_id then
    return
  end
  local preview_str = galactic_bazaar_module:get_dance_music_preview_music(music_id)
  local audio = _parse_preview_music(preview_str)
  if not audio then
    if string.is_valid(preview_str) then
      Logger.LogWarning(string.format("[DanceSelectMusic] 歌曲 %s 的 previewmusic 无法解析：%s", tostring(music_id), preview_str))
    end
    self:_stop_music_preview()
    return
  end
  self:_start_music_preview(music_id, audio)
end

function M:_start_music_preview(music_id, audio)
  if not audio.event_id or audio.event_id == 0 then
    Logger.LogWarning("[DanceSelectMusic] 预览音乐事件为空，WwiseTypeGuid 里没有 PlayMusic_Act_DancingStage？")
    self:_stop_music_preview()
    return
  end
  self:_stop_music_preview()
  self._preview_music_id = music_id
  self._preview_seq = self._preview_seq + 1
  self:_post_music_preview(audio, self._preview_seq)
end

function M:_post_music_preview(audio, seq)
  if audio.state_group then
    CsAudioManagerUtil.SetState(audio.state_group, audio.state)
  end
  local post_time = Time.realtimeSinceStartup
  CsAudioManagerUtil.PostEvent(audio.event_id, nil, nil, function(asset)
    if asset == nil then
      return
    end
    if seq ~= self._preview_seq then
      CsAudioManagerUtil.StopByPlayingID(asset.playingID)
      return
    end
    self._preview_playing_id = asset.playingID
  end, function()
    if seq ~= self._preview_seq then
      return
    end
    self._preview_playing_id = 0
    if not self:is_in_show_state() or not self:_can_preview_music() then
      self:_stop_music_preview()
      return
    end
    if Time.realtimeSinceStartup - post_time < PREVIEW_LOOP_MIN_INTERVAL then
      Logger.LogWarning(string.format("[DanceSelectMusic] 歌曲 %s 的预览刚起播就结束了，不再循环；检查 previewmusic 配置是否映射到了内容", tostring(self._preview_music_id)))
      return
    end
    self:_post_music_preview(audio, seq)
  end)
end

function M:_stop_music_preview()
  if self._preview_music_id == 0 then
    return
  end
  self._preview_seq = self._preview_seq + 1
  if self._preview_playing_id ~= 0 then
    CsAudioManagerUtil.StopByPlayingID(self._preview_playing_id)
    self._preview_playing_id = 0
  end
  self._preview_music_id = 0
end

return M
