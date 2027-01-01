local M = G.Class("TalkingRabbitPanel", G.UIPanel)
local base = G.UIPanel
local translate_util = require("Common/TranslateUtil")
local OPTION_ITEM_CLASS = "UI/Tracking/TalkRabbitOptionItem"
local PANEL_STATE = {
  CHOOSE_SUBJECT = 0,
  FOLDED = 1,
  PLAIN_TEXT = 2
}

local function _has_candidate(words)
  return words ~= nil and 0 < #words
end

local CN_ONLY_GAME_ID = 2
local SUBJECT_TAKEN_HOLD_SECONDS = 3

local function _is_game_listed(game_id)
  return game_id ~= CN_ONLY_GAME_ID or CsGameManagerUtil.gameConfig:IsCN()
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Tracking/TalkingRabbitPanel"
  self._game_items = {}
  self._option_items = {}
  self._folded = false
  self._panel_state = nil
  self._game_id = 0
  self._game_data = nil
end

function M:on_create()
  base.on_create(self)
  self.trans:SetAnchoredPos(17, -148)
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), 80008)
  if npc_cfg then
    UIUtil.set_image(self._img_npc, npc_cfg.iconnamesmall, self:get_load_proxy())
  end
  if self._btn_fold then
    self:bind_callback(self._btn_fold, pack(self, M._on_btn_fold_click))
  end
  if self._btn_expand then
    self:bind_callback(self._btn_expand, pack(self, M._on_btn_expand_click))
  end
  self:_add_guess_word_listener()
end

function M:on_destroy()
  self:_stop_close_candidate_timer()
  self:_remove_guess_word_listener()
  base.on_destroy(self)
end

function M:on_enable()
  base.on_enable(self)
  self:_pull_guess_word_data()
  self:refresh()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.TalkRabbitStateChange, pack(self, self.refresh))
end

function M:_add_guess_word_listener()
  if self._guess_word_listeners then
    return
  end
  self._guess_word_listeners = {
    [EventID.GuessWordCandidateRefresh] = pack(self, M._on_candidate_refresh),
    [EventID.GuessWordGameInfoRefresh] = pack(self, M._on_game_info_refresh),
    [EventID.GuessWordSelectedShow] = pack(self, M._on_selected_show)
  }
  for event_id, fun in pairs(self._guess_word_listeners) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function M:_remove_guess_word_listener()
  if not self._guess_word_listeners then
    return
  end
  for event_id, fun in pairs(self._guess_word_listeners) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._guess_word_listeners = nil
end

function M:_on_candidate_refresh(arg)
  if arg == nil then
    self:_set_candidate(nil, nil)
  else
    self:_set_candidate(array_to_table(arg.value1), arg.value2)
  end
  self:refresh()
end

function M:_set_candidate(words, token)
  if token ~= self._candidate_token then
    self._selected_word = nil
    self._taken_word = nil
  end
  self._candidate_words = words
  self._candidate_token = token
end

function M:_on_game_info_refresh(info)
  self._game_info = info
  self:refresh()
end

function M:_on_selected_show(word)
  if not string.is_valid(word) then
    return
  end
  self._taken_word = word
  self:refresh()
  self:_start_close_candidate_timer()
end

function M:_start_close_candidate_timer()
  self:_stop_close_candidate_timer()
  local token = self._candidate_token
  self._close_candidate_timer_id = CsTimerManagerUtil.Invoke(SUBJECT_TAKEN_HOLD_SECONDS, function()
    self._close_candidate_timer_id = nil
    if self._candidate_token ~= token then
      return
    end
    self._candidate_words = nil
    self._candidate_token = nil
    self._selected_word = nil
    self._taken_word = nil
    self:refresh()
  end, TimerTickPhase.UpdateCoroutine, CsTimerManagerUtil.SCENE_INDEPENDENT)
end

function M:_stop_close_candidate_timer()
  if self._close_candidate_timer_id ~= nil then
    CsTimerManagerUtil.StopTimer(self._close_candidate_timer_id)
    self._close_candidate_timer_id = nil
  end
end

function M:_pull_guess_word_data()
  local words = array_to_table(GameplayUtilities_LlmaiNpc.GouhuotuGetGuessWordCandidates())
  self._candidate_words = words
  if not _has_candidate(words) then
    self._selected_word = nil
    self._taken_word = nil
  end
  self._game_info = GameplayUtilities_LlmaiNpc.GouhuotuGetGuessWordGameInfo()
end

function M:_clear_llm_cache()
  self:_stop_close_candidate_timer()
  self._candidate_words = nil
  self._candidate_token = nil
  self._selected_word = nil
  self._taken_word = nil
  self._game_info = nil
end

function M:refresh()
  local game_id = GameplayUtilities_LlmaiNpc.GouhuotuGetGameId()
  local last_game_id = self._game_id
  self._game_id = game_id
  local game_data
  if game_id ~= 0 then
    game_data = ExcelDataUtil.get_value(typeof(BRuifuGamesCfg), game_id)
  elseif last_game_id ~= 0 then
    self:_clear_llm_cache()
  end
  self._game_data = game_data
  self:_refresh_game_list(game_data)
  self:_refresh_candidate()
  self:_refresh_title()
  self:_refresh_desc()
  self:_refresh_dialog()
end

function M:_refresh_game_list(game_data)
  if not game_data then
    UIUtil.set_text_by_id(self._txt_title, "Ruifu_Gamelist")
    local game_table = ExcelDataUtil.get_table(typeof(BRuifuGamesCfg)) or {}
    local game_list = {}
    for k, v in pairs(game_table) do
      if _is_game_listed(v.id) then
        table.insert(game_list, v)
      end
    end
    table.sort(game_list, function(a, b)
      return a.id < b.id
    end)
    for i, v in ipairs(game_list) do
      if not self._game_items[i] then
        local go = self._list_binder:AddItem()
        self._game_items[i] = self:add_panel("UI/Tracking/TalkRabbitPlayItem", go)
      end
      self._game_items[i]:set_active(true)
      self._game_items[i]:refresh(v.name, 0)
    end
    for i = #game_list + 1, #self._game_items do
      self._game_items[i]:set_active(false)
    end
  else
    UIUtil.set_text_by_id(self._txt_title, "Ruifu_GameOngoing")
    local i = 1
    if not self._game_items[i] then
      local go = self._list_binder:AddItem()
      self._game_items[i] = self:add_panel("UI/Tracking/TalkRabbitPlayItem", go)
    end
    self._game_items[i]:set_active(true)
    self._game_items[i]:refresh(game_data.name, 1)
    for j = 2, #self._game_items do
      self._game_items[j]:set_active(false)
    end
  end
end

function M:_refresh_candidate()
  local words = self._candidate_words
  if not self._option_list_binder then
    return
  end
  if not _has_candidate(words) then
    self:_hide_option_items(1)
    return
  end
  local selected_word = self:_get_display_selected_word()
  for i, word in ipairs(words) do
    if not self._option_items[i] then
      local go = self._option_list_binder:AddItem()
      self._option_items[i] = self:add_panel(OPTION_ITEM_CLASS, go)
    end
    self._option_items[i]:set_active(true)
    self._option_items[i]:refresh(word, word == selected_word, pack(self, M._on_option_click))
  end
  self:_hide_option_items(#words + 1)
end

function M:_hide_option_items(from_index)
  for i = from_index, #self._option_items do
    self._option_items[i]:set_active(false)
  end
end

function M:_get_display_selected_word()
  return self._taken_word or self._selected_word
end

function M:_apply_option_selection()
  local words = self._candidate_words
  if not _has_candidate(words) then
    return
  end
  local selected_word = self:_get_display_selected_word()
  for i, word in ipairs(words) do
    local item = self._option_items[i]
    if item then
      item:apply_selected(word == selected_word)
    end
  end
end

function M:_is_candidate_locked()
  return self._taken_word ~= nil or self._selected_word ~= nil
end

function M:_on_option_click(word)
  if self:_is_candidate_locked() then
    UIUtil.show_tips_by_text_id("Ruifu_SubjectSelected")
    self:_apply_option_selection()
    return
  end
  self._selected_word = word
  GameplayUtilities_LlmaiNpc.GouhuotuSelectGuessWord(word)
  self:_apply_option_selection()
end

function M:_has_llm_desc()
  return self._game_info ~= nil and self._game_info ~= ""
end

function M:_get_rule_text()
  local game_data = self._game_data
  if game_data == nil then
    return nil
  end
  local text_id = game_data.rule_textid
  if not string.is_valid(text_id) then
    return nil
  end
  return UIUtil.get_text_by_id(text_id)
end

function M:_get_desc()
  if self:_has_llm_desc() then
    return self._game_info
  end
  return self:_get_rule_text()
end

function M:_refresh_title()
  if not self._txt_titlte then
    return
  end
  local game_data = self._game_data
  local title = game_data and game_data.rule_title
  local has_title = string.is_valid(title)
  UIUtil.set_active(self._txt_titlte, has_title)
  if not has_title then
    return
  end
  UIUtil.set_text(self._txt_titlte, title)
end

function M:_refresh_desc()
  if not self._txt_text_dynamic then
    return
  end
  local desc = self:_get_desc() or ""
  if not self:_has_llm_desc() then
    UIUtil.set_text(self._txt_text_dynamic, desc)
    return
  end
  translate_util.apply_with_translation(desc, translate_util.SCENE_LLM_TEXT, function(display_text)
    UIUtil.set_text(self._txt_text_dynamic, display_text)
  end, function()
    return not is_null(self._txt_text_dynamic) and self:_get_desc() == desc
  end)
end

function M:_refresh_dialog()
  local has_candidate = _has_candidate(self._candidate_words)
  local desc = self:_get_desc()
  local has_desc = desc ~= nil and desc ~= ""
  local source = self._game_id
  if source ~= self._fold_source then
    self._fold_source = source
    self._folded = true
  end
  if self._trans_dialog_root then
    UIUtil.set_active(self._trans_dialog_root, has_candidate or has_desc)
  end
  local desc_first = self:_has_llm_desc() and self:_get_display_selected_word() ~= nil
  local state
  if has_candidate and not desc_first then
    state = PANEL_STATE.CHOOSE_SUBJECT
  elseif self._folded then
    state = PANEL_STATE.FOLDED
  else
    state = PANEL_STATE.PLAIN_TEXT
  end
  self:_set_panel_state(state)
end

function M:_set_panel_state(state)
  if self._panel_state == state then
    return
  end
  self._panel_state = state
  if self._state_group_doing then
    self._state_group_doing:SetState(state)
  end
end

function M:_on_btn_fold_click()
  self._folded = true
  self:_refresh_dialog()
end

function M:_on_btn_expand_click()
  self._folded = false
  self:_refresh_dialog()
end

return M
