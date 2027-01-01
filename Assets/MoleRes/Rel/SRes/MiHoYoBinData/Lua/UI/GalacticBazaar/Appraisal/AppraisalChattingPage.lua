local M = G.Class("AppraisalChattingPage", G.UIWindow)
local base = G.UIWindow
local ENABLE_CHAT_PAGE_PRICE_RATIO = false
local CHAT_ACTION_DIALOG_PATH = "UI/ChatAction/ChatActionDialog"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/Appraisal/AppraisalChattingPage"
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._stage_countdown_time = 0
  if not ENABLE_CHAT_PAGE_PRICE_RATIO then
    if not_null(self._txt_price_ratio) then
      UIUtil.set_active(self._txt_price_ratio, false)
    end
    if not_null(self._state_group_ratio) then
      UIUtil.set_active(self._state_group_ratio, false)
    end
  end
  self._chat_input_field_panel_is_show = true
  self._chat_input_field_panel = self:add_panel(chat_module.chat_input_field_panel_cls_name, self._obj_chat_input_field_panel)
  self._chat_input_field_panel:show(-1)
  self._chat_input_field_panel:set_chat_type(1)
  self._chat_input_field_panel:set_on_keyboard_height_changed_callback(pack(self, M._on_keyboard_height_changed))
end

function M:on_enable()
  base.on_enable(self)
  self._mixed_count = 0
  self._ai_helper_options_seq = 0
  self._ai_helper_request_seq = 0
  local data = self:get_extra_data()
  self:refresh(data)
  self._chat_input_field_panel:set_chat_range_state(0)
  UIUtil.set_active(self._btn_bg, false)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._stage_countdown_time > 0 then
    self._stage_countdown_time = self._stage_data.TargetTime - TimeUtil.ServerUtcTimeSeconds
    if self._stage_countdown_time <= 0 then
      self._stage_countdown_time = 0
    end
    local total_seconds = math.ceil(self._stage_countdown_time)
    if self._stage == galactic_bazaar_module.AppraisalUIStage.SpeakingSolo then
      self._countdown_state:SetState(total_seconds <= galactic_bazaar_module:get_appraisal_time_const().solo_countdown and 1 or 0)
    elseif self._stage == galactic_bazaar_module.AppraisalUIStage.SpeakingMixed then
      self._countdown_state:SetState(total_seconds <= galactic_bazaar_module:get_appraisal_time_const().mixed_countdown and 1 or 0)
    end
    local hours = math.floor(total_seconds / 3600)
    local minutes = math.floor(total_seconds % 3600 / 60)
    local seconds = total_seconds % 60
    if 0 < hours then
      UIUtil.set_text(self._txt_countdown, string.format("%02d:%02d:%02d", hours, minutes, seconds))
    else
      UIUtil.set_text(self._txt_countdown, string.format("%02d:%02d", minutes, seconds))
    end
  end
  if not_null(self._stage) and self._stage == galactic_bazaar_module.AppraisalUIStage.Ready then
    return
  end
  local ai_state_change, ai_cd, ai_cd_fill = galactic_bazaar_module:update_ai_helper(deltaTime)
  if ai_state_change ~= nil then
    self._chat_input_field_panel:set_ai_help_state(ai_state_change)
  end
  if ai_cd ~= nil then
    self._chat_input_field_panel:set_ai_cd(ai_cd, ai_cd_fill)
  end
end

function M:on_disable()
  base.on_disable(self)
  self:set_extra_data(nil)
  UIUtil.set_active(self._btn_bg, false)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.SceneActivity.AIHelpChatReturned, function(retcode)
    if self._ai_helper_request_seq ~= self._ai_helper_options_seq then
      return
    end
    if (retcode or 0) ~= 0 then
      self._chat_input_field_panel:set_option_loading_state(0)
      return
    end
    local chats = list_to_table(CsSceneActivityModuleUtil.GetAIHelpChatList()) or {}
    self._chat_input_field_panel:gene_options_content(chats)
  end)
  self:add_evt_listener(EventID.SceneActivity.OnAppraisalCompetitionPlayerInfoChanged, function(change_percentage)
    if not ENABLE_CHAT_PAGE_PRICE_RATIO then
      return
    end
    self:_refresh_price_ratio(change_percentage)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_chat_succ, function()
    if self._chat_input_field_panel_is_show then
      self._chat_input_field_panel:_refocus_after_send()
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.on_ai_helper_option_req, function()
    self._ai_helper_request_seq = self._ai_helper_options_seq
    galactic_bazaar_module:on_ai_helper_option_req()
    self._chat_input_field_panel:set_ai_help_state(2)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_ai_helper_option_select, function(option)
    if string.is_valid(option) then
      self._chat_input_field_panel:set_input_text(option)
      self._chat_input_field_panel:set_options_content_active(false)
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.on_reaction_dialog_close_and_open, function(active)
    self._chat_input_field_panel:set_chat_panel_all_active(active)
  end)
end

function M:_on_keyboard_height_changed(height_fraction)
  UIUtil.set_active(self._btn_bg, 0 < height_fraction)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_bg, function()
    if CsNativeKeyboardManagerUtil.IsKeyboardActive() then
      CsNativeKeyboardManagerUtil.HideKeyboard()
    end
  end)
  self:bind_input_and_fun(ActionType.Act.Enter, pack(self, M._on_enter_click))
  self:bind_input_and_fun(ActionType.Act.Q, pack(self, M._on_q_click))
  self:bind_input_and_fun(ActionType.Act.Back, function()
    if self._chat_input_field_panel:get_option_content_active() then
      self._chat_input_field_panel:_on_btn_close_ai_chat_click()
    end
  end)
  self:bind_callback(self._btn_skip, function()
    CsSceneActivityModuleUtil.SkipSpokesStageByUid(self._cur_player_uid)
  end)
  self:bind_callback(self._btn_close_ai, function()
    if self._chat_input_field_panel:get_option_content_active() then
      self:_hide_ai_helper_options()
    end
  end)
end

function M:_on_enter_click()
  if self._chat_input_field_panel and self._chat_input_field_panel_is_show then
    self._chat_input_field_panel:on_enter_click()
  end
end

function M:_on_q_click()
  if self._chat_input_field_panel then
    if self._chat_input_field_panel:is_input_focused() then
      return
    end
    self._chat_input_field_panel:open_reaction_panel()
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:refresh(data)
  if data then
    self._intervene = false
  else
    self._intervene = true
    data = galactic_bazaar_module:get_cur_stage_info()
  end
  if is_null(data) then
    return
  end
  self:_ensure_chat_panel_visible()
  galactic_bazaar_module:sync_chat_type_to_panel(self._chat_input_field_panel, data)
  self:_hide_ai_helper_options()
  if data.Stage ~= galactic_bazaar_module.AppraisalUIStage.Ready then
    galactic_bazaar_module:sync_ai_helper_to_panel(self._chat_input_field_panel)
  end
  self._stage_data = data
  self._stage = data.Stage
  if self._stage == galactic_bazaar_module.AppraisalUIStage.Showcase then
    CsCoroutineManagerUtil.InvokeAfterFrames(1, function()
      local info = galactic_bazaar_module:get_appraisal_settle_info()
      if info then
        UIManagerInstance:open("UI/GalacticBazaar/Appraisal/AppraisalComfirmSellDialog", info)
      end
    end)
    self:close_self()
    return
  end
  self._stage_state:SetState(self._stage)
  if self._stage == galactic_bazaar_module.AppraisalUIStage.Ready then
    self:_refresh_ready_stage(data)
  elseif self._stage == galactic_bazaar_module.AppraisalUIStage.SpeakingSolo then
    self:_refresh_frist_stage(data)
  elseif self._stage == galactic_bazaar_module.AppraisalUIStage.SpeakingMixed then
    self:_refresh_second_stage(data)
  elseif self._stage == galactic_bazaar_module.AppraisalUIStage.Offering then
    self._chat_input_field_panel:set_input_text("")
    self:_refresh_evaluation_stage(data)
  end
  if ENABLE_CHAT_PAGE_PRICE_RATIO then
    self:_refresh_price_ratio(nil)
  end
end

function M:_refresh_ready_stage(data)
  self._chat_input_field_panel:set_ai_help_state(3)
end

function M:_refresh_frist_stage(data)
  self._stage_countdown_time = data.TargetTime - TimeUtil.ServerUtcTimeSeconds
  if not self._intervene and galactic_bazaar_module:get_ai_helper_countdown_time() <= 0 then
    galactic_bazaar_module:set_ai_helper_no_used_time(0)
  end
  self._cur_player_uid = data.SpokespersonUid
  local player_name = CsSceneActivityModuleUtil.GetDancePlayerName(data.SpokespersonUid)
  UIUtil.set_text_by_id(self._txt_spokesperson, "Appraisal_Round_1_Speaker", player_name)
  self._speech_state:SetState(data.SpokespersonUid == player_module:get_player_uid() and 0 or 1)
end

function M:_refresh_second_stage(data)
  self._mixed_count = self._mixed_count + 1
  if self._mixed_count >= 2 and not self._intervene then
    galactic_bazaar_module:set_ai_helper_countdown_time(0)
    galactic_bazaar_module:set_ai_helper_no_used_time(0)
  end
  self._stage_countdown_time = data.TargetTime - TimeUtil.ServerUtcTimeSeconds
  if not self._intervene and 0 >= galactic_bazaar_module:get_ai_helper_countdown_time() then
    galactic_bazaar_module:set_ai_helper_no_used_time(0)
  end
  UIUtil.set_text_by_id(self._txt_spokesperson, "Appraisal_Round_2_Speaker")
end

function M:_refresh_evaluation_stage(data)
end

function M:_ensure_chat_panel_visible()
  if UIManagerInstance:is_show(CHAT_ACTION_DIALOG_PATH) then
    return
  end
  self._chat_input_field_panel:set_chat_panel_all_active(true)
end

function M:_hide_ai_helper_options()
  self._ai_helper_options_seq = (self._ai_helper_options_seq or 0) + 1
  self._chat_input_field_panel:cancel_ai_helper_options()
end

function M:_get_trend_style()
  if self._trend_style_cache ~= nil then
    return self._trend_style_cache
  end
  local area_type = CsNetManagerUtil.curRegionInfo and CsNetManagerUtil.curRegionInfo.AreaType or ""
  if string.is_valid(area_type) then
    local green_up_cfg = ExcelDataUtil.get_value(typeof(BCropTradingNumCfg), 10)
    if green_up_cfg and string.is_valid(green_up_cfg.value2) then
      local codes = lua_str_split(green_up_cfg.value2, ",")
      for _, code in ipairs(codes) do
        if string.lower(code) == string.lower(area_type) then
          self._trend_style_cache = 1
          return 1
        end
      end
    end
  end
  self._trend_style_cache = 0
  return 0
end

function M:_refresh_price_ratio(change_percentage)
  if not ENABLE_CHAT_PAGE_PRICE_RATIO then
    return
  end
  local player_info = CsSceneActivityModuleUtil.GetAppraisalCompetitionPlayerInfo(player_module:get_player_uid())
  if player_info == nil then
    Logger.LogWarning("[估价大会] 没找到AppraisalCompetitionPlayerInfo")
    return
  end
  local ratio
  ratio = 0
  if 0 < player_info.AppraisalBasePrice then
    ratio = math.floor((player_info.AppraisalItemPrice - player_info.AppraisalBasePrice) / player_info.AppraisalBasePrice * 100 + 0.5)
  elseif change_percentage ~= nil then
    local pct = tonumber(change_percentage)
    if pct ~= nil then
      ratio = math.floor(pct * 100 + (0 <= pct and 0.5 or -0.5))
    end
  end
  local ratio_pct = TextMapFormatUtil.FormatPercent(ratio / 100, 0)
  local ratio_str
  if 0 <= ratio then
    ratio_str = "(+" .. ratio_pct .. ")"
  else
    ratio_str = "(" .. ratio_pct .. ")"
  end
  UIUtil.set_text(self._txt_price_ratio, ratio_str)
  local trend_style = self:_get_trend_style()
  if 0 < ratio then
    self._state_group_ratio:SetState(trend_style == 0 and 0 or 2)
  elseif ratio < 0 then
    self._state_group_ratio:SetState(trend_style == 0 and 1 or 3)
  else
    self._state_group_ratio:SetState(4)
  end
end

return M
