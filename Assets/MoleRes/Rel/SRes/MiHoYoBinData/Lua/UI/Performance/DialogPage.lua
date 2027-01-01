local M = G.Class("DialogPage", G.UIWindow)
local base = G.UIWindow
local option_dialog_cls_default = "UI/Performance/DialogOptionDialog"
local option_dialog_cls_mini_game_style = "UI/Performance/DialogOptionDialogMiniGameStyle"
local option_panel_style = {Default = 0, MiniGameStyle = 1}
local HIDE_DIALOG_CONTENT_VISIBILITY_MODE = "HideDialogContent"
local bg_state = {
  state_none = 0,
  state_normal = 1,
  state_amazing = 2
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Dialogue/DialogPage"
  self.config.type = EUIType.Dialog
  self._is_back_btn_enable = false
  self._dialog_index = 0
  self._dialog_list = {}
  self._option_list = {}
  self._option_items = {}
  self._complete_callback = nil
  self._single_dialog_complete = false
  self._bg_state = bg_state.state_none
  self._cur_dialog = nil
  self._aqi_panel = nil
  self._gelian_food_market_panel = nil
  self._should_show_gelian_food_market_panel = false
  self._option_panel_style = option_panel_style.Default
  self._option_panel_cls = option_dialog_cls_default
  self._hide_dialog_content = false
  self._visibility_modes = {}
  self._visibility_mode = nil
  self._visibility_mode_active_states = nil
  self._pause_time = 0
  self._voice_playing_ids = {}
  self._cur_lip_guids = {}
  self._data_initialized = false
  self._frame_style_id = 0
end

function M:set_extra_data(data)
  base.set_extra_data(self, data)
  self._data_initialized = false
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_back, function()
    if self._is_back_btn_enable then
      self:_touch_next()
    end
  end)
  if CsGameManagerUtil.gameConfig.channelName ~= "Release" and CsGameManagerUtil.gameConfig.channelName ~= "CE" and CsGameManagerUtil.gameConfig.channelName ~= "NONCE" then
    self:bind_callback(self._debug_continue_btn, pack(self, M._click_debug_continue_btn))
  else
    UIUtil.set_active(self._debug_continue_btn.gameObject, false)
  end
end

function M:on_open()
  base.on_open(self)
  self:_prepare()
  self:_refresh_coin_panel()
  self:_refresh_aqi_panel()
  self:_refresh_item_panel()
  if self._open_callback then
    self._open_callback()
  end
end

function M:on_enable()
  base.on_enable(self)
  self._is_enable = true
  if not self._data_initialized then
    self:_prepare()
    self:_refresh_coin_panel()
    self:_refresh_aqi_panel()
    self:_refresh_item_panel()
    if self._open_callback then
      self._open_callback()
    end
  end
  if self._extra_data.show and not table.is_null(self._option_list) then
    self:_show_options(self._option_list)
  end
  lua_event_module:send_event(lua_event_module.event_type.dialog_page_enable)
  self:_set_debug_continue_btn(false)
end

function M:_prepare()
  self:_init_data()
  self:_show_prepare(self._dialog_list[1])
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
  if not self._extra_data.show then
    self:_start()
  end
end

function M:play_exit_anim()
  if self._gelian_food_market_panel then
    self._gelian_food_market_panel:set_active(false)
  end
  base.play_exit_anim(self)
end

function M:on_disable()
  self._content_request_id = (self._content_request_id or 0) + 1
  base.on_disable(self)
  self:_close_options_dialog()
  if self._cur_dialog ~= nil and self._cur_dialog.textGuid ~= nil and 0 < self._cur_dialog.textGuid then
    CsPerformanceManagerUtil.EndDialogScope(self._cur_dialog.textGuid)
  end
  self:_stop_voice()
  self:_hide_phone()
  self:_clear_video()
  UIUtil.set_active(self._obj_call_video, false)
  self:_reset_frame_style()
  self._typewriter_npc:ShowAllText()
  self._typewriter_player:ShowAllText()
  self._typewriter_narrotor:ShowAllText()
  self._typewriter = nil
  self._is_enable = false
  lua_event_module:send_event(lua_event_module.event_type.dialog_page_disable)
  if self._strength_panel then
    self._strength_panel:change_state(EUIState.Hide)
  end
end

function M:on_destroy()
  base.on_destroy(self)
  self._show_bs = nil
  self._typewriter = nil
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.DialogSpeedUp, M._handle_interaction)
end

function M:handle_back(action)
end

function M:_init_data()
  self._pause_time = 0
  self._data_initialized = true
  local extra_data = self._extra_data.context
  self._option_panel_style = extra_data.optionPanelStyle or option_panel_style.Default
  self._hide_dialog_content = extra_data.hideDialogContent == true
  self:_apply_option_dialog_visibility_mode()
  if extra_data.dialogList then
    self._dialog_list = list_to_table(extra_data.dialogList)
    self._is_back_btn_enable = true
  else
    self._dialog_list = {}
  end
  if extra_data.optionList then
    self._option_list = list_to_table(extra_data.optionList)
    self._favor_data = extra_data.favorTitleData
    self._favor_lock_data = extra_data.favorLockData
    self._is_back_btn_enable = false
    self._is_show_online_buy_limit = extra_data.isShowOnlineBuyLimitInfo
  else
    self._option_list = {}
  end
  self._complete_callback = extra_data.onComplete
  self._open_callback = extra_data.onOpen
  UIUtil.set_active(self._obj_tips_ai, extra_data.isShowAITips)
end

function M:_refresh_item_panel(item_context)
  if self._item_panel == nil then
    self._item_panel = self:add_panel(back_bag_module.item_panel_cls, self._root_item)
  end
  local item_data = {
    item_types = item_context and list_to_table(item_context.itemIdList),
    custom_icon_path = item_context and item_context.customIconPath,
    is_auto_update = true,
    item_anim_time = 0
  }
  self._item_panel:set_item_data(item_data)
end

function M:_refresh_coin_panel(coin_types)
  if self._coin_panel == nil then
    self._coin_panel = self:add_panel(back_bag_module.coin_panel_cls, self._root_coin)
  end
  local coin_data = {
    coin_types = coin_types and list_to_table(coin_types),
    is_auto_update = true,
    coin_anim_time = 0
  }
  self._coin_panel:set_coin_data(coin_data)
end

function M:_show_coin_panel_with_anim(coin_context)
  if is_null(coin_context) then
    return
  end
  if self._coin_panel == nil then
    self._coin_panel = self:add_panel(back_bag_module.coin_panel_cls, self._root_coin)
  end
  local coin_types = list_to_table(coin_context.coinIdList)
  local origins = list_to_table(coin_context.originalCoinNumList)
  self._coin_panel:set_coin_data({
    coin_types = coin_types,
    is_auto_update = false,
    coin_anim_time = 0
  })
  local coin_origins = {}
  for i, coin_type in ipairs(coin_types or {}) do
    coin_origins[coin_type] = origins and origins[i] or 0
  end
  self._coin_panel:play_gain_and_hide(coin_origins, coin_context.animTime, coin_context.stasisTime)
end

function M:_refresh_aqi_panel(aqi_datas)
  if self._aqi_panel == nil then
    self._aqi_panel = self:add_panel(companion_star_module.aqi_panel_cls, self._rect_archpor_root, true)
  end
  self._aqi_panel:show_aqi(list_to_table(aqi_datas))
end

function M:_open_gelian_food_market_simple_panel()
  if self._gelian_food_market_panel == nil then
    self:load_prefab_async("UI/GeLianFoodMarket/GeLianFoodMarketInfoDialog", function(go)
      if not_null(go) then
        self._gelian_food_market_panel = self:add_panel("UI/GeLianMarket/New/GeLianFoodMarketSimplePanel", go, {
          callback = pack(self, M._mark_show_gelian_food_market_simple_panel)
        })
        self._gelian_food_market_panel:refresh()
      end
    end, self.trans, true)
  else
    self._gelian_food_market_panel:set_active(true)
    self._gelian_food_market_panel:refresh()
  end
end

function M:_close_gelian_food_market_simple_panel()
  if self._gelian_food_market_panel == nil then
    return
  end
  self._gelian_food_market_panel:set_active(false)
end

function M:_show_strength()
  if self._strength_panel == nil then
    self._strength_panel = self:add_panel_async("UI/MainPage/StrengthPanel", {
      show_time = math.huge
    }, self.trans)
  end
  self._strength_panel:change_state(EUIState.Show)
end

function M:_mark_show_gelian_food_market_simple_panel()
  self._should_show_gelian_food_market_panel = true
end

function M:_show_prepare(dialog_info)
  if dialog_info then
    self:set_visibility_mode(nil)
    UIUtil.set_active(self._obj_npc_root, dialog_info.pageType == DialogPageType.Normal)
    UIUtil.set_active(self._obj_player_root, dialog_info.pageType == DialogPageType.Player)
    UIUtil.set_active(self._obj_normal_root, dialog_info.pageType == DialogPageType.Narration)
    self._npc_txt_name.text = dialog_info.name
    self._txt_npc.text = ""
    self._txt_narrotor.text = ""
    self._txt_player.text = ""
    self._guard_period = dialog_info.guardPeriod
    self:_refresh_favour_lv(dialog_info.favourLevel)
    self:_refresh_spark_streak(dialog_info)
    LayoutRebuilder.ForceRebuildLayoutImmediate(self._npc_txt_name.transform.parent)
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._cur_dialog == nil then
    return
  end
  if not self._typewriter then
    return
  end
  if self._guard_period > 0 then
    self._guard_period = self._guard_period - deltaTime
    if self._guard_period <= 0 and not self:_is_text_playing() then
      self:_check_next()
    end
  end
  self:_update_debug_continue_next()
  if 0 < self._pause_time then
    self._pause_time = self._pause_time - deltaTime
    if 0 >= self._pause_time then
      self:_resume()
    end
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.Performance.LuaDialogTimeScale, function(scale)
    self:_set_timescale(scale)
  end)
  self:add_evt_listener(EventID.Performance.LuaDialogPause, function(duration)
    if 0 < duration then
      self:_pause(duration)
    end
  end)
  self:add_evt_listener(EventID.Performance.LuaDialogChunking, pack(self, M._handle_dialog_chunking))
  self:add_evt_listener(EventID.Performance.LuaDialogAmazing, pack(self, M._handle_dialog_amazing))
  self:add_evt_listener(EventID.Performance.LuaDialogNormal, pack(self, M._handle_dialog_normal))
  self:add_evt_listener(EventID.LuaPerformRefreshCoinPanel, pack(self, M._refresh_coin_panel))
  self:add_evt_listener(EventID.LuaPerformShowCoinPanelWithAnim, pack(self, M._show_coin_panel_with_anim))
  self:add_evt_listener(EventID.LuaPerformRefreshItemPanel, pack(self, M._refresh_item_panel))
  self:add_evt_listener(EventID.Performance.LuaDialogShowPhone, pack(self, M._show_phone))
  self:add_evt_listener(EventID.Performance.LuaDialogHidePhone, pack(self, M._hide_phone))
  self:add_evt_listener(EventID.Performance.LuaDialogShowCallVideo, pack(self, M._show_call_video))
  self:add_evt_listener(EventID.Performance.LuaDialogHideCallVideo, pack(self, M._hide_call_video))
  self:add_evt_listener(EventID.Performance.LuaSetGuardPeriod, pack(self, M._set_guard_period))
  self:add_evt_listener(EventID.Performance.LuaDialogShowAqi, pack(self, M._refresh_aqi_panel))
  self:add_evt_listener(EventID.Performance.LuaOpenGeLianFoodMarketSimplePanel, pack(self, M._open_gelian_food_market_simple_panel))
  self:add_evt_listener(EventID.Performance.LuaCloseGeLianFoodMarketSimplePanel, pack(self, M._close_gelian_food_market_simple_panel))
  self:add_evt_listener(EventID.Performance.LuaDialogShowStrength, pack(self, M._show_strength))
end

function M:_handle_dialog_chunking()
  self:_pause(-1)
  self._in_chunking = true
end

function M:_handle_dialog_amazing()
  self:_set_bg_state(bg_state.state_amazing)
end

function M:_handle_dialog_normal()
  self:_set_bg_state(bg_state.state_normal)
end

local DEFAULT_FRAME_STYLE_ID = 1

function M:_handle_frame_style(style_id)
  style_id = style_id or 0
  if self._frame_style_id == style_id then
    Logger.LogWarning("[DialogFrameStyle] _handle skip same style")
    return
  end
  if style_id == 0 then
    style_id = DEFAULT_FRAME_STYLE_ID
  end
  local load_mode = CsDialogFrameStyleUtil.GetLoadMode(style_id)
  if load_mode == -1 then
    Logger.LogError("[DialogFrameStyle] 找不到 DialogFrameStyleCfg id=" .. tostring(style_id) .. "，检查 DialogFrameStyleCfg.json 是否包含此 id 且已被 JsonManager 加载")
    return
  end
  if load_mode ~= 0 then
    Logger.LogWarning("[DialogFrameStyle] 暂不支持 Dynamic 模式 id=" .. tostring(style_id))
    return
  end
  if not CsDialogFrameStyleUtil.ApplyFrameStyle(style_id, self.trans.gameObject) then
    Logger.LogError("[DialogFrameStyle] 应用对话框样式失败，请确认 DialogFrameStyleCfg 与 DialogPage.prefab 配置正确")
    return
  end
  self._frame_style_id = style_id
end

function M:_reset_frame_style()
  if self._frame_style_id == 0 or self._frame_style_id == DEFAULT_FRAME_STYLE_ID then
    CsDialogFrameStyleUtil.ApplyCameraShake(DEFAULT_FRAME_STYLE_ID)
    return
  end
  self:_handle_frame_style(DEFAULT_FRAME_STYLE_ID)
end

function M:_set_bg_state(in_bg_state)
  local anim_name = self:_get_dialog_bg_anim_name(in_bg_state)
  self._bg_state = in_bg_state
  if not is_null(anim_name) then
    local dialog_info = self._cur_dialog
    if is_null(dialog_info) then
      return
    end
    if dialog_info.pageType == DialogPageType.Normal then
      self._npc_bg_anim:Stop()
      self._npc_bg_anim:Play(anim_name)
    elseif dialog_info.pageType == DialogPageType.Player then
      self._player_bg_anim:Stop()
      self._player_bg_anim:Play(anim_name)
    elseif dialog_info.pageType == DialogPageType.Narration then
      self._narrotor_bg_anim:Stop()
      self._narrotor_bg_anim:Play(anim_name)
    end
  end
end

function M:_get_dialog_bg_anim_name(in_bg_state)
  if self._bg_anim_tbl == nil then
    self._bg_anim_tbl = {}
    self._bg_anim_tbl[bg_state.state_none] = {}
    self._bg_anim_tbl[bg_state.state_none][bg_state.state_amazing] = "DialogAmazingAnima"
    self._bg_anim_tbl[bg_state.state_none][bg_state.state_normal] = "DialogCommonAnima"
    self._bg_anim_tbl[bg_state.state_normal] = {}
    self._bg_anim_tbl[bg_state.state_normal][bg_state.state_amazing] = "DialogAmazingAnimaEnter"
    self._bg_anim_tbl[bg_state.state_normal][bg_state.state_normal] = "DialogCommonAnima"
    self._bg_anim_tbl[bg_state.state_amazing] = {}
    self._bg_anim_tbl[bg_state.state_amazing][bg_state.state_normal] = "DialogAmazingAnimaExit"
    self._bg_anim_tbl[bg_state.state_amazing][bg_state.state_amazing] = "DialogAmazingAnima"
  end
  local last_state = self._bg_state
  local state_transition_tbl = self._bg_anim_tbl[last_state]
  if state_transition_tbl == nil then
    return nil
  end
  return state_transition_tbl[in_bg_state]
end

function M:_refresh_favour_lv(favour_lv)
  if is_null(favour_lv) then
    return
  end
  UIUtil.set_active(self._favour_icon, true)
  if favour_lv == 0 then
    UIUtil.set_active(self._favour_icon, false)
  elseif favour_lv <= 1 then
    UIUtil.set_image(self._favour_icon, "UISprite/Load/LayerIcon/LayoutIcon_57", self:get_load_proxy())
  elseif favour_lv <= 2 then
    UIUtil.set_image(self._favour_icon, "UISprite/Load/LayerIcon/LayoutIcon_58", self:get_load_proxy())
  elseif favour_lv <= 3 then
    UIUtil.set_image(self._favour_icon, "UISprite/Load/LayerIcon/LayoutIcon_59", self:get_load_proxy())
  elseif favour_lv <= 4 then
    UIUtil.set_image(self._favour_icon, "UISprite/Load/LayerIcon/LayoutIcon_60", self:get_load_proxy())
  else
    UIUtil.set_image(self._favour_icon, "UISprite/Load/LayerIcon/LayoutIcon_61", self:get_load_proxy())
  end
end

function M:_refresh_spark_streak(dialog_info)
  if is_null(self._state_group_streak) then
    return
  end
  local spark_level = 0
  if not is_null(dialog_info) and dialog_info.pageType == DialogPageType.Normal then
    local speaker_cfg_id = CsPerformanceManagerUtil.GetSpeakerConfigId(dialog_info.speakerKey)
    if not is_null(speaker_cfg_id) and 0 < speaker_cfg_id then
      spark_level = CsNpcGrowthModuleUtil.GetNpcFavorSparkLevelStateForDialog(speaker_cfg_id)
    end
  end
  self._state_group_streak:SetState(spark_level or 0)
end

function M:_start()
  self._extra_data.show = true
  self._cur_dialog = nil
  self._dialog_index = 0
  self._cur_speaker = nil
  self._bg_state = bg_state.state_none
  self:_set_bg_state(bg_state.state_normal)
  self:_next(true)
end

function M:refresh()
  if self._is_enable then
    self:_prepare()
    self:_start()
  end
end

function M:_check_next()
  if self._guard_period > 0 then
    self:_show_remain()
    return
  end
  if self._cur_dialog == nil then
    return
  end
  if self._cur_dialog.autoNext then
    self:_next()
  else
    self:_hide_remain()
    self:_show_arrow(function()
      self._single_dialog_complete = true
    end)
  end
end

function M:_next(first_in)
  self._single_dialog_complete = false
  self._in_chunking = false
  self:_hide_arrow()
  self:_hide_remain()
  if not first_in and self._cur_dialog ~= nil and self._cur_dialog.textGuid ~= nil and self._cur_dialog.textGuid > 0 then
    CsPerformanceManagerUtil.EndDialogScope(self._cur_dialog.textGuid)
  end
  self._dialog_index = self._dialog_index + 1
  if self._dialog_list[self._dialog_index] then
    if not first_in then
      self:_show_prepare(self._dialog_list[self._dialog_index])
    end
    self:_show_single_dialog(self._dialog_list[self._dialog_index])
  elseif not table.is_null(self._option_list) then
    self:_show_options(self._option_list)
  else
    self:_complete()
  end
end

function M:_show_single_dialog(dialog_info)
  if self._cur_speaker ~= dialog_info.speakerKey then
    self._cur_speaker = dialog_info.speakerKey
    CsPerformanceManagerUtil.StartToTalk(self._cur_speaker)
  end
  if dialog_info.textGuid ~= nil and dialog_info.textGuid > 0 then
    CsPerformanceManagerUtil.BeginDialogScope(dialog_info.textGuid)
  end
  CsPerformanceManagerUtil.CheckNpcInfoUnlock(dialog_info.speakerKey, dialog_info.textGuid)
  self._cur_dialog = dialog_info
  self:_handle_frame_style(dialog_info.frameStyleId)
  self._npc_txt_name.text = dialog_info.name
  self:_set_content(dialog_info)
  self:_refresh_favour_lv(dialog_info.favourLevel)
  self:_refresh_spark_streak(dialog_info)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._npc_txt_name.transform.parent)
  self._analyse_start_ts = Time.time
  self._analyse_speed_up = false
  self:_play_voice(dialog_info)
  if dialog_info.phraseId ~= nil and 0 < dialog_info.phraseId then
    local speakerConfigId = CsPerformanceManagerUtil.GetSpeakerConfigId(dialog_info.speakerKey)
    if 0 < speakerConfigId then
      CsGameplayUtilitiesSfxUtil.PlayPhrasePointByVoiceId(dialog_info.phraseId, speakerConfigId, nil, false)
    end
  end
end

function M:_play_voice(dialog_info)
  self:_stop_voice()
  local token = CsAudioManagerUtil.GetDialogDubbingGeneration()
  local keys = list_to_table(dialog_info.speakerKeys) or {}
  local paths = list_to_table(dialog_info.voicePaths) or {}
  for i = 1, #paths do
    local speaker_key = keys[i]
    local voice_path = paths[i]
    if string.is_valid(voice_path) then
      CsAudioManagerUtil.PlayDialogDubbingByPath(voice_path, function(asset)
        if self == nil or CsAudioManagerUtil.GetDialogDubbingGeneration() ~= token then
          if not is_null(asset) then
            CsAudioManagerUtil.StopDubbing(asset.playingID)
          end
          return
        end
        if is_null(asset) then
          return
        end
        self._voice_playing_ids[#self._voice_playing_ids + 1] = asset.playingID
        self:_play_lip(dialog_info, speaker_key)
      end)
    end
  end
end

function M:_play_lip(dialog_info, speaker_key)
  if dialog_info == nil or dialog_info.textGuid == nil or dialog_info.textGuid == 0 then
    return
  end
  if dialog_info.pageType ~= DialogPageType.Normal then
    return
  end
  if not string.is_valid(speaker_key) then
    return
  end
  local speaker_guid = CsUIUtil.GetSpeakerEntityGuid(speaker_key)
  if speaker_guid == nil or speaker_guid == 0 then
    return
  end
  self._cur_lip_guids[#self._cur_lip_guids + 1] = speaker_guid
  CsUIUtil.PlayDialogLip(speaker_guid, dialog_info.textGuid, speaker_key, dialog_info.voidOverride or 0)
end

function M:_stop_lip()
  if self._cur_lip_guids ~= nil then
    for i = 1, #self._cur_lip_guids do
      CsUIUtil.StopDialogLip(self._cur_lip_guids[i])
    end
    self._cur_lip_guids = {}
  end
end

function M:_stop_voice()
  CsAudioManagerUtil.InvalidateDialogDubbingGeneration()
  self:_stop_lip()
  if self._voice_playing_ids ~= nil then
    for i = 1, #self._voice_playing_ids do
      CsAudioManagerUtil.StopDubbing(self._voice_playing_ids[i])
    end
    self._voice_playing_ids = {}
  end
end

function M:_set_content(dialog_info)
  local txt_content = self._txt_npc
  local typewriter = self._typewriter_npc
  if dialog_info.pageType == DialogPageType.Normal then
    txt_content = self._txt_npc
    typewriter = self._typewriter_npc
  elseif dialog_info.pageType == DialogPageType.Player then
    txt_content = self._txt_player
    typewriter = self._typewriter_player
  elseif dialog_info.pageType == DialogPageType.Narration then
    txt_content = self._txt_narrotor
    typewriter = self._typewriter_narrotor
  end
  self._content_request_id = (self._content_request_id or 0) + 1
  local request_id = self._content_request_id
  if self._typewriter then
    self._typewriter:ClearAction()
    self._typewriter:ShowAllText()
  end
  self._typewriter = nil
  UIUtil.set_text_with_dynamic_sprite(txt_content, dialog_info.content, function(success)
    if not (self._content_request_id == request_id and self._is_enable) or self._cur_dialog ~= dialog_info or is_null(typewriter) then
      return
    end
    self:_do_typewriter(typewriter)
  end)
end

function M:_close_options_dialog()
  if self._option_panel then
    self._option_panel:change_state(EUIState.Hide)
  end
end

function M:_get_option_dialog_cls()
  if self._option_panel_style == option_panel_style.MiniGameStyle then
    return option_dialog_cls_mini_game_style
  end
  return option_dialog_cls_default
end

function M:_restore_visibility_mode()
  local active_states = self._visibility_mode_active_states
  if active_states == nil then
    return
  end
  UIUtil.set_active(self._obj_npc_root, active_states.npc)
  UIUtil.set_active(self._obj_player_root, active_states.player)
  UIUtil.set_active(self._obj_normal_root, active_states.narration)
  UIUtil.set_active(self._debug_continue_btn.gameObject, active_states.debug_continue)
  self._visibility_mode = nil
  self._visibility_mode_active_states = nil
end

function M:register_visibility_mode(mode, visibility)
  self._visibility_modes[mode] = visibility
end

function M:set_visibility_mode(mode)
  if self._visibility_mode == mode then
    return
  end
  self:_restore_visibility_mode()
  local visibility = self._visibility_modes[mode]
  if visibility == nil then
    return
  end
  self._visibility_mode = mode
  self._visibility_mode_active_states = {
    npc = self._obj_npc_root.activeSelf,
    player = self._obj_player_root.activeSelf,
    narration = self._obj_normal_root.activeSelf,
    debug_continue = self._debug_continue_btn.gameObject.activeSelf
  }
  UIUtil.set_active(self._obj_npc_root, visibility.dialog_content)
  UIUtil.set_active(self._obj_player_root, visibility.dialog_content)
  UIUtil.set_active(self._obj_normal_root, visibility.dialog_content)
  UIUtil.set_active(self._debug_continue_btn.gameObject, visibility.debug_continue)
end

function M:_apply_option_dialog_visibility_mode()
  if self._hide_dialog_content then
    self:register_visibility_mode(HIDE_DIALOG_CONTENT_VISIBILITY_MODE, {dialog_content = false, debug_continue = false})
    self:set_visibility_mode(HIDE_DIALOG_CONTENT_VISIBILITY_MODE)
    return
  end
  local option_dialog_cls = require(self:_get_option_dialog_cls())
  option_dialog_cls.apply_dialog_page_visibility_mode(self)
end

function M:_show_options(option_list)
  if self._cur_speaker ~= "Player" then
    self._cur_speaker = "Player"
    CsPerformanceManagerUtil.StartToTalk(self._cur_speaker)
  end
  self:_apply_option_dialog_visibility_mode()
  local option_dialog_cls = self:_get_option_dialog_cls()
  local extra_data = {
    option_list = option_list,
    on_option_click = pack(self, M.option_btn_click),
    favor_data = self._favor_data,
    favor_lock_data = self._favor_lock_data,
    option_panel_style = self._option_panel_style,
    is_show_online_buy_limit = self._is_show_online_buy_limit
  }
  if self._option_panel == nil or self._option_panel_cls ~= option_dialog_cls then
    if self._option_panel then
      self._option_panel:change_state(EUIState.Hide)
    end
    self._option_panel = self:add_panel_async(option_dialog_cls, extra_data, self.trans)
    self._option_panel_cls = option_dialog_cls
    self._option_panel:change_state(EUIState.Show)
  else
    self:_close_options_dialog()
    self._option_panel:set_extra_data(extra_data)
    self._option_panel:change_state(EUIState.Show)
  end
  if self._should_show_gelian_food_market_panel then
    self._should_show_gelian_food_market_panel = false
    self:_open_gelian_food_market_simple_panel()
  end
end

function M:option_btn_click(index)
  local option = self._option_list[index]
  if is_null(option) then
    return
  end
  if self._option_panel then
    self._option_panel:change_state(EUIState.Hide)
  end
  if self._gelian_food_market_panel and self._gelian_food_market_panel.is_active then
    self._gelian_food_market_panel:set_active(false)
  end
  local callback = option.callback
  local complete_callback = self._complete_callback
  if callback then
    callback()
  end
  if complete_callback ~= nil then
    complete_callback()
  end
end

function M:_do_typewriter(typewriter)
  if self._typewriter then
    self._typewriter:ClearAction()
  end
  self._typewriter = typewriter
  self._typewriter:PlayTypewriterAnim(function()
    self:_check_next()
  end)
end

function M:_touch_next()
  self:_arrow_play_effect()
  if not self._typewriter then
    return
  end
  if self._single_dialog_complete then
    self:_next()
    AudioManagerIns:post_event_by_cfg(UEvent.Common_DialogNext)
  elseif self._in_chunking then
    self:_resume()
    self._in_chunking = false
    AudioManagerIns:post_event_by_cfg(UEvent.Common_DialogNext)
  else
    self:_instant_display()
    AudioManagerIns:post_event_by_cfg(UEvent.Common_DialogSkip)
    self._analyse_speed_up = true
  end
end

function M:_complete()
  if self._complete_callback ~= nil then
    self._complete_callback()
  end
end

function M:_exit_ui()
  self:_do_exit_fun()
  UIManagerInstance:close(self.guid)
end

function M:_arrow_play_effect()
end

function M:_show_arrow(callback)
  local arrow = self:_get_arrow_obj()
  if arrow == nil then
    return
  end
  UIUtil.set_active(arrow, true)
  local arrow_anim_name = self:_get_arrow_anim_name()
  if arrow_anim_name ~= nil then
    self.binder:PlayAnimation("DialogArrowAnimShow" .. arrow_anim_name, function()
      if callback ~= nil then
        callback()
      end
    end)
  end
end

function M:_hide_arrow()
  UIUtil.set_active(self._obj_npc_arrow, false)
  UIUtil.set_active(self._obj_player_arrow, false)
  UIUtil.set_active(self._obj_narrotor_arrow, false)
end

function M:_show_remain()
  local remain = self:_get_remain_obj()
  if remain == nil then
    return
  end
  UIUtil.set_active(remain, true)
end

function M:_hide_remain()
  UIUtil.set_active(self._obj_npc_remain, false)
  UIUtil.set_active(self._obj_player_remain, false)
  UIUtil.set_active(self._obj_narrotor_remain, false)
end

function M:_show_phone()
  UIUtil.set_active(self._obj_calling, true)
  UIUtil.set_active(self._obj_call_pause, false)
end

function M:_hide_phone()
  UIUtil.set_active(self._obj_call_pause, true)
  UIUtil.set_active(self._obj_calling, false)
end

function M:_show_call_video(video_path)
  self._obj_call_video.transform:SetLocalScale(0, 0, 1)
  UIUtil.set_active(self._obj_call_video, true)
  UIUtil.set_active(self._img_call_video_cover.gameObject, true)
  self.binder:PlayAnimation("DialogCallAnimShow")
  self:_clear_video()
  self._call_video_task, self._call_video_task_id = self:_play_video(video_path, self._img_call_video, function()
    UIUtil.set_active(self._img_call_video_cover.gameObject, false)
  end)
end

function M:_hide_call_video()
  self.binder:PlayAnimation("DialogCallAnimHide", function()
    UIUtil.set_active(self._obj_call_video, false)
    self:_clear_video()
  end)
end

function M:_play_video(video_path, img, callback)
  local cur_task = VideoTask()
  cur_task.displayType = DisplayType.LocalPartial
  cur_task.screenImage = img
  cur_task.path = video_path
  cur_task.isLoop = true
  cur_task.onStartPlay = callback
  return cur_task, CsVideoManagerUtil.Play(cur_task)
end

function M:_clear_video()
  if self._call_video_task then
    self._call_video_task.onStartPlay = nil
    self._call_video_task.onPlayError = nil
  end
  self._call_video_task = nil
  if self._call_video_task_id and self._call_video_task_id ~= 0 then
    CsVideoManagerUtil.Stop(self._call_video_task_id)
  end
  self._call_video_task_id = 0
end

function M:_set_guard_period(time)
  self._guard_period = time
end

function M:_get_arrow_obj()
  if self._cur_dialog == nil then
    return nil
  end
  if self._cur_dialog.pageType == DialogPageType.Normal then
    return self._obj_npc_arrow
  elseif self._cur_dialog.pageType == DialogPageType.Player then
    return self._obj_player_arrow
  elseif self._cur_dialog.pageType == DialogPageType.Narration then
    return self._obj_narrotor_arrow
  end
  return self._obj_npc_arrow
end

function M:_get_arrow_anim_name()
  if self._cur_dialog == nil then
    return ""
  end
  if self._cur_dialog.pageType == DialogPageType.Normal then
    return "_NPC"
  elseif self._cur_dialog.pageType == DialogPageType.Player then
    return "_Player"
  elseif self._cur_dialog.pageType == DialogPageType.Narration then
    return "_Narration"
  end
  return "_NPC"
end

function M:_get_remain_obj()
  if self._cur_dialog == nil then
    return nil
  end
  if self._cur_dialog.pageType == DialogPageType.Normal then
    return self._obj_npc_remain
  elseif self._cur_dialog.pageType == DialogPageType.Player then
    return self._obj_player_remain
  elseif self._cur_dialog.pageType == DialogPageType.Narration then
    return self._obj_narrotor_remain
  end
  return self._obj_npc_remain
end

function M:_handle_interaction()
  if self._is_back_btn_enable then
    self:_touch_next()
  end
end

function M:_can_debug_continue_next()
  return self._debug_continue_next or CsPerformanceManagerUtil.DebugDialogSpeedSwitch
end

function M:_click_debug_continue_btn()
  self:_set_debug_continue_btn(not self._debug_continue_next)
end

function M:_set_debug_continue_btn(value)
  self._debug_continue_next = value
  if self._debug_continue_next then
    self._debug_continue_text.text = "暂停"
  else
    self._debug_continue_text.text = "加速"
  end
end

function M:_update_debug_continue_next()
  if not self._is_back_btn_enable then
    return
  end
  if self:_can_debug_continue_next() == false then
    return
  end
  if self._single_dialog_complete then
    self:_next()
  elseif self._in_chunking then
    self:_resume()
    self._in_chunking = false
  elseif self._pause_time > 0 then
    self:_resume()
  else
    self:_instant_display()
  end
end

function M:_pause(duration)
  if self._typewriter then
    self._typewriter:Pause()
    self._pause_time = duration
  end
end

function M:_resume()
  if self._typewriter then
    self._typewriter:Resume()
    self._pause_time = 0
  end
end

function M:_get_timescale()
  if self._typewriter then
    return self._typewriter.TimeScale
  end
  return 0
end

function M:_set_timescale(timeScale)
  if self._typewriter then
    self._typewriter.TimeScale = timeScale
  end
end

function M:_instant_display()
  if self._typewriter then
    self._typewriter:InstantDisplay()
  end
end

function M:_is_text_playing()
  if self._typewriter then
    return self._typewriter:IsPlaying()
  end
  return false
end

return M
