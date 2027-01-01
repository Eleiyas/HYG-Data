local M = G.Class("MuseumAnswerPage", G.UIWindow)
local base = G.UIWindow
local option_item_class = "UI/Museum/MuseumAnswerOptionItem"
local UI_STATE_IMAGE = 0
local UI_STATE_TEXT = 1
local DIFFICULTY_LOW = 1
local DIFFICULTY_MEDIUM = 2
local DIFFICULTY_HIGH = 3
local HABIT_KIND_AREA = 1
local CLOSE_DELAY = 3
local NPC_CAMERA_STATE = "GalleryNpcQuiz"
local title_text_ids = {
  [DIFFICULTY_LOW] = "Gallery_Quiz_EasyTitle",
  [DIFFICULTY_MEDIUM] = "Gallery_Quiz_MediumTitle",
  [DIFFICULTY_HIGH] = "Gallery_Quiz_HardTitle"
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Museum/UI_Museum_AnswerPanel"
  self.config.type = EUIType.Page
  self._items = {}
  self._session_token = 0
  self._is_answering = false
  self._is_answered = false
  self._close_coro = nil
  self._is_camera_pushed = false
  self._hidden_player_guid = nil
  self._bubble_guid = nil
end

function M:on_create()
  base.on_create(self)
  self._trans_option_parent = self._obj_item.transform.parent
  UIUtil.set_active(self._obj_item, false)
end

function M:on_enable()
  base.on_enable(self)
  self:_push_npc_camera()
  if self._is_answered then
    self:_arm_close_timer()
    return
  end
  self:_send_get_info()
end

function M:on_disable()
  base.on_disable(self)
  self:_pop_npc_camera()
  self._session_token = self._session_token + 1
  self:_stop_close_timer()
end

function M:on_close()
  base.on_close(self)
  self._is_answered = false
  for _, item in ipairs(self._items) do
    item:abort_answer()
  end
  self:_remove_answer_bubble()
  local extra_data = self:get_extra_data()
  if extra_data and extra_data.close_cb then
    local close_cb = extra_data.close_cb
    extra_data.close_cb = nil
    close_cb()
  end
end

function M:_refresh_question(question)
  local is_image_mode = question.difficulty == DIFFICULTY_LOW
  local title_text_id = title_text_ids[question.difficulty]
  UIUtil.set_text(self._txt_title, title_text_id ~= nil and UIUtil.get_text_by_id(title_text_id) or "")
  if not_null(self._ui_state) then
    self._ui_state:SetState(is_image_mode and UI_STATE_IMAGE or UI_STATE_TEXT)
  end
  UIUtil.set_text(self._txt_question, is_image_mode and "" or self:_get_question_content(question))
  local icon = item_module:get_item_big_icon(question.creature_id)
  UIUtil.set_image(is_image_mode and self._img_questioniconbig or self._img_questionicon, icon, self:get_load_proxy())
  self._is_answering = false
  self:_refresh_options(question)
end

function M:_get_question_content(question)
  if question.difficulty == DIFFICULTY_MEDIUM then
    for _, cfg in pairs(ExcelDataUtil.get_table(typeof(BGalleryRiddlesTemplateCfg)) or {}) do
      if cfg.habitkind == question.habit_kind then
        return cfg.content
      end
    end
    return ""
  end
  local cfg = ExcelDataUtil.get_value(typeof(BGalleryDifficultRiddlesCfg), question.creature_id)
  return not is_null(cfg) and cfg.difficultcontent or ""
end

function M:_refresh_options(question)
  for i, option in ipairs(question.options) do
    local item = self:_get_or_create_item(i)
    item:refresh({
      option_id = option.option_id,
      content = self:_get_option_content(question, option),
      lock_answer = function()
        return self:_lock_answer()
      end,
      unlock_answer = function()
        self._is_answering = false
      end,
      on_answered = function(is_correct)
        self:_on_answered(is_correct)
      end
    })
  end
  for i = #question.options + 1, #self._items do
    UIUtil.set_active(self._items[i].trans, false)
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_option_parent)
end

function M:_get_option_content(question, option)
  if question.difficulty == DIFFICULTY_MEDIUM then
    local text = question.habit_kind == HABIT_KIND_AREA and codex_module:get_tag_names_by_path_string(option.text) or codex_module:get_creature_info_text(option.text)
    return text or ""
  end
  local id_cfg = ExcelDataUtil.get_value(typeof(BIdCfg), option.creature_id)
  return not is_null(id_cfg) and id_cfg.name or ""
end

function M:_get_or_create_item(index)
  local item = self._items[index]
  if item == nil then
    local go = UIUtil.load_prefab_set_parent(self._obj_item, self._trans_option_parent)
    item = self:add_panel(option_item_class, go.transform)
    self._items[index] = item
  end
  UIUtil.set_active(item.trans, true)
  item.trans:SetAsLastSibling()
  return item
end

function M:_lock_answer()
  if self._is_answering then
    return false
  end
  self._is_answering = true
  return true
end

function M:_on_answered(is_correct)
  self._is_answered = true
  EventCenter.Broadcast(EventID.Performance.OnMuseumAnswerSubmitted, is_correct)
  self:_show_answer_bubble(self:_play_npc_reaction(is_correct))
  if self.is_active then
    self:_arm_close_timer()
  end
end

function M:_arm_close_timer()
  self:_stop_close_timer()
  self._close_coro = CsCoroutineManagerUtil.Invoke(CLOSE_DELAY, function()
    self._close_coro = nil
    self:close_self()
  end)
end

function M:_stop_close_timer()
  if self._close_coro ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._close_coro)
    self._close_coro = nil
  end
end

function M:_get_npc_guid()
  local guid = CsPerformanceManagerUtil.GetCurSpeakerEntityGuid()
  if EntityUtil.is_valid(guid) and not EntityUtil.is_player(guid) then
    return guid
  end
  return npc_module:get_cur_npc_guid()
end

function M:_push_npc_camera()
  if self._is_camera_pushed then
    return
  end
  local guid = self:_get_npc_guid()
  if not EntityUtil.is_valid(guid) then
    return
  end
  CsGameplayUtilitiesCameraUtil.SetAvatarCloseUp(NPC_CAMERA_STATE, EntityUtil.get_entity(guid))
  self:_hide_player()
  self._is_camera_pushed = true
end

function M:_pop_npc_camera()
  if not self._is_camera_pushed then
    return
  end
  CsGameplayUtilitiesCameraUtil.PopState(NPC_CAMERA_STATE)
  self:_show_player()
  self._is_camera_pushed = false
end

function M:_hide_player()
  if self._hidden_player_guid ~= nil then
    return
  end
  local player_guid = EntityUtil.get_player_entity_guid()
  if not EntityUtil.is_valid(player_guid) then
    return
  end
  CsUIUtil.HideOrShowAvatarForPerformance(player_guid, false, 0.1)
  self._hidden_player_guid = player_guid
end

function M:_show_player()
  if self._hidden_player_guid == nil then
    return
  end
  CsUIUtil.HideOrShowAvatarForPerformance(self._hidden_player_guid, true, 0.1)
  self._hidden_player_guid = nil
end

function M:_play_npc_reaction(is_correct)
  local guid = self:_get_npc_guid()
  if not EntityUtil.is_valid(guid) then
    return ""
  end
  return CsNPCPersonaGameModuleUtil.PlayQuizReaction(guid, is_correct, false)
end

function M:_show_answer_bubble(bubble_text)
  if bubble_text == nil or bubble_text == "" then
    return
  end
  local guid = self:_get_npc_guid()
  if not EntityUtil.is_valid(guid) then
    return
  end
  self._bubble_guid = guid
  EventCenter.Broadcast(EventID.LuaOpenBubblePage, {
    guid = guid,
    text1 = bubble_text,
    duration = CLOSE_DELAY,
    bubbleSceneType = scene_ui_manager.BubbleSceneType.Performance
  })
end

function M:_remove_answer_bubble()
  if self._bubble_guid == nil then
    return
  end
  EventCenter.Broadcast(EventID.LuaRemoveBubblePage, self._bubble_guid)
  self._bubble_guid = nil
end

function M:_send_get_info()
  self._session_token = self._session_token + 1
  local token = self._session_token
  NetHandlerIns.net_handler:Send(CS.Proto.GalleryRiddleGetInfoReq(), function(rsp)
    if token ~= self._session_token then
      return
    end
    if is_null(rsp) or rsp.Retcode ~= 0 or is_null(rsp.Info) or is_null(rsp.Info.Question) then
      return
    end
    self:_refresh_question(self:_read_question(rsp.Info.Question))
  end, typeof(CS.Proto.GalleryRiddleGetInfoRsp), false)
end

function M:_read_question(question)
  local data = {
    creature_id = question.CreatureId,
    difficulty = question.Difficulty,
    habit_kind = question.HabitKind,
    options = {}
  }
  for _, option in ipairs(list_to_table(question.OptionList)) do
    table.insert(data.options, {
      option_id = option.OptionId,
      creature_id = option.CreatureId,
      text = option.Text
    })
  end
  return data
end

return M
