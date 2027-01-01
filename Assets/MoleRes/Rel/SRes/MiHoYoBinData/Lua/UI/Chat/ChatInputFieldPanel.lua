local M = G.Class("ChatInputFieldPanel", G.UIPanel)
local base = G.UIPanel
local translate_util = require("Common/TranslateUtil")
local VOICING_MAX_TIME = 10
local VOICING_NO_RESULT_TIMEOUT = 3
local VOICING_CHAR_LIMIT = 100
local AI_HELPER_TRANSLATE_SCENE_ID = "chat_ai_helper"
local AI_HELPER_TRANSLATE_TIMEOUT = 10
local SEND_TIMEOUT = 15
local CHAT_TYPE_LOCKED = 2

function M:init()
  base.init(self)
  self._public_chat_num = 0
  self._public_chat_first_step_time = 0
  self._public_chat_last_step_time = 0
  self._cur_uid = -1
  self._is_show = false
  self._tbl_quick_chat_item = nil
  self._tbl_emoji_item = nil
  self._cur_show_emoji_group = nil
  self._is_syncing_input_text = false
  self._is_composition_active = false
  self._reaction_single_person_only = false
  self._input_text_cache = ""
  self._is_voicing = false
  self._is_voice_starting = false
  self._voicing_timer = 0
  self._voicing_no_result_timer = 0
  self._has_received_asr_result = false
  self._voicing_text_before = ""
  self._voicing_asr_text = ""
  self._voicing_sent_asr_text = nil
  self._voicing_late_handled = false
  self._voicing_late_remaining = nil
  self._is_pending_send = false
  self._asr_registered = false
  self._is_sending_chat = false
  self._chat_type = 0
  self._voicing_generation = 0
  self._is_start_input = false
end

function M:on_create()
  base.on_create(self)
  self:_setup_input_fields()
  self:_setup_native_edit()
  self:_reset_all_input_fields_text("")
  self:_add_ui_listener()
  if not is_null(self._input_line_state) then
    self._input_line_state:SetState(0)
  end
  self._player_id = player_module:get_player_guid()
  self._options_item_cls = "UI/Chat/AIHelperOptionItem"
  self._options_pool = {
    active = {},
    pool = {}
  }
  self._voice2text_enabled = self:_check_voice2text_enabled()
  if not self._voice2text_enabled then
    if not is_null(self._btn_voice2text) then
      UIUtil.set_active(self._btn_voice2text.gameObject, false)
    end
    if not is_null(self._trans_voice) then
      UIUtil.set_active(self._trans_voice, false)
    end
  end
end

function M:on_enable()
  base.on_enable(self)
  self:set_ai_help_state(self._ai_help_state or 0)
  if self:_is_public(self._cur_uid) then
    self._input_text_cache = chat_module.public_chat_draft_text or ""
  else
    self._input_text_cache = ""
  end
  self:_reset_all_input_fields_text(self._input_text_cache)
  self:_enter_non_input_state()
  self:_move_caret_to_text_end(self:_get_active_input_field())
  if not InputManagerIns.is_touch() then
    self:on_chat_input_select()
    if self:_is_public(self._cur_uid) and string.is_valid(self:get_input_text()) then
      self:_set_is_start_input_state(true)
    end
  end
  if self._state_place then
    self._state_place:SetState(CsReactionModuleUtil.EntityCanTalk(self._player_id) - 1)
  end
end

function M:on_disable()
  if self._is_voicing or self._is_voice_starting then
    self:_abort_voicing()
  end
  self._voicing_generation = (self._voicing_generation or 0) + 1
  self:_set_is_start_input_state(false, true)
  self._is_composition_active = false
  local saved_cache = self._input_text_cache
  self._is_syncing_input_text = true
  if self._tog_quick_chat then
    self._tog_quick_chat.isOn = false
  end
  if self._tog_emoji then
    self._tog_emoji.isOn = false
  end
  self:hide_emoji_panel()
  self._is_sending_chat = false
  if self._send_timeout_co then
    CsCoroutineManagerUtil.StopCoroutine(self._send_timeout_co)
    self._send_timeout_co = nil
  end
  self._send_seq = (self._send_seq or 0) + 1
  self._ai_helper_options_generation = (self._ai_helper_options_generation or 0) + 1
  self:_stop_ai_helper_translate_timer()
  translate_util.clear_scene_context(AI_HELPER_TRANSLATE_SCENE_ID)
  base.on_disable(self)
  self._is_syncing_input_text = false
  self._input_text_cache = saved_cache
  if self:_is_public(self._cur_uid) then
    chat_module.public_chat_draft_text = self._input_text_cache
  end
end

function M:on_destroy()
  self:_unregister_asr()
  if self._send_timeout_co then
    CsCoroutineManagerUtil.StopCoroutine(self._send_timeout_co)
    self._send_timeout_co = nil
  end
  self._send_seq = (self._send_seq or 0) + 1
  self._ai_helper_options_generation = (self._ai_helper_options_generation or 0) + 1
  self:_stop_ai_helper_translate_timer()
  if not is_null(self._grid_scroller_emoji) then
    self._grid_scroller_emoji:Close()
  end
  base.on_destroy(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_send, pack(self, M._on_btn_send_click))
  self:bind_callback(self._input_field_chat, function()
    self:_on_chat_input(self._input_field_chat)
  end)
  self.binder:AddValueChangedCallback(self._input_field_chat, function()
    self:_on_input_change(self._input_field_chat)
  end)
  self:bind_callback(self._tog_quick_chat, pack(self, M._on_tog_quick_chat_click))
  self:bind_callback(self._btn_quit_quick_chat, pack(self, M._on_btn_quit_quick_chat_click))
  self:bind_callback(self._tog_emoji, pack(self, M._on_tog_emoji_click))
  self:bind_callback(self._btn_quit_emoji, pack(self, M._on_btn_quit_emoji_click))
  self:bind_callback(self._btn_emoji, pack(self, M._on_btn_emoji_click))
  self:bind_callback(self._btn_ai, pack(self, M.ai_help_req))
  self:bind_callback(self._btn_reaction, pack(self, M.open_reaction_panel))
  self:bind_callback(self._btn_close_ai_chat, pack(self, M._on_btn_close_ai_chat_click))
  self:bind_callback(self._btn_history, pack(self, M._on_btn_chat_history_click))
  if not is_null(self._btn_voice2text) then
    self:bind_callback(self._btn_voice2text, pack(self, M._on_btn_voice2text_click))
  end
end

function M:_setup_input_fields()
  if not is_null(self._input_field_chat) then
    self._input_field_chat.onFocusSelectAll = false
  end
end

function M:_setup_native_edit()
  if self._native_edit_setup then
    return
  end
  if not CS.miHoYo.HYG.SoftKeyboard.NativeKeyboardManager.IsSupported then
    return
  end
  self._native_edit_setup = true
  self._native_edit_boxes = {}
  local box_type = typeof(CS.miHoYo.HYG.SoftKeyboard.NativeEditBox)
  local send_key = CS.miHoYo.HYG.SoftKeyboard.NativeReturnKeyType.Send
  
  local function attach(input_field)
    if is_null(input_field) then
      return
    end
    local box = input_field.gameObject:GetComponent(box_type)
    if is_null(box) then
      box = input_field.gameObject:AddComponent(box_type)
    end
    box:SetReturnKeyType(send_key)
    box:SetCloseOnTapOutside(false)
    box.OnReturnPressed:RemoveAllListeners()
    box.OnKeyboardHeightChanged:RemoveAllListeners()
    box.OnTextChanged:RemoveAllListeners()
    box.OnReturnPressed:AddListener(function()
      self:_on_native_return()
    end)
    box.OnKeyboardHeightChanged:AddListener(function(height_fraction)
      self:_on_native_keyboard_height_changed(height_fraction)
    end)
    box.OnTextChanged:AddListener(function(_text)
      self:_on_native_text_changed()
    end)
    table.insert(self._native_edit_boxes, box)
  end
  
  attach(self._input_field_chat)
end

function M:_close_native_edit()
  if not self._native_edit_boxes then
    return
  end
  for _, box in ipairs(self._native_edit_boxes) do
    if not is_null(box) then
      box:CloseKeyboard()
    end
  end
end

function M:_sync_native_text()
  if not self._native_edit_boxes then
    return
  end
  for _, box in ipairs(self._native_edit_boxes) do
    if not is_null(box) then
      box:SyncNativeText()
    end
  end
end

function M:_on_native_return()
  if self:_is_native_edit_composing() then
    return
  end
  if self:_check_chat_locked() then
    return
  end
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseChat) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  local chat_content = self:get_input_text()
  if not string.is_valid(chat_content) then
    UIUtil.show_tips_by_text_id("DialogSystem_Tips_NoEmptyChat")
    return
  end
  if self:is_voicing() then
    self:_abort_voicing()
  end
  self:_send_chat(chat_content, 0, 0, function(is_send)
    if is_send then
      self:set_input_text("")
      self:_sync_native_text()
      if self._on_send_success_callback then
        self._on_send_success_callback()
      end
    end
  end)
end

function M:_on_btn_chat_history_click()
  if self._on_open_history_callback then
    self._on_open_history_callback()
  end
  chat_module:open_history_chat()
end

function M:set_on_open_history_callback(callback)
  self._on_open_history_callback = callback
end

function M:set_on_send_success_callback(callback)
  self._on_send_success_callback = callback
end

function M:set_on_keyboard_height_changed_callback(callback)
  self._on_keyboard_height_changed_callback = callback
end

function M:_on_native_keyboard_height_changed(height_fraction)
  if self._on_keyboard_height_changed_callback then
    self._on_keyboard_height_changed_callback(height_fraction)
  end
end

function M:_on_btn_send_click()
  if self:_check_chat_locked() then
    return
  end
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseChat) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  if self:is_voicing() then
    self:_abort_voicing()
  end
  local chat_content = self:get_input_text()
  if not string.is_valid(chat_content) then
    UIUtil.show_tips_by_text_id("DialogSystem_Tips_NoEmptyChat")
    return
  end
  self:_send_chat(chat_content, 0, 0, function(is_send)
    if is_send then
      self:set_input_text("")
      self:_refocus_after_send()
      if self._on_send_success_callback then
        self._on_send_success_callback()
      end
    end
    self._is_pending_send = false
    self:_flush_voicing_late_remaining()
  end)
  if InputManagerIns.is_touch() then
    self:_enter_non_input_state()
  end
end

function M:_refocus_after_send()
  if InputManagerIns.is_touch() then
    return
  end
  self:on_chat_input_select()
end

function M:_on_tog_quick_chat_click(is_on)
  UIUtil.set_active(self._obj_quick_chat_parent, is_on)
  if is_on then
    self._trans_quick_chat_item_parent:SetAnchoredPosY(0, true)
    self:_refresh_quick_chat_items()
  end
end

function M:_on_chat_input()
  if self:_is_native_edit_active() then
    return
  end
  if self:_is_public(self._cur_uid) then
    self:_set_is_start_input_state(false)
  end
end

function M:_is_native_edit_active()
  if not self._native_edit_boxes then
    return false
  end
  for _, box in ipairs(self._native_edit_boxes) do
    if not is_null(box) and box.IsActive then
      return true
    end
  end
  return false
end

function M:_on_input_change(input_field)
  if self._is_syncing_input_text then
    return
  end
  local input_text = ""
  if not is_null(input_field) then
    input_text = input_field.text or ""
  end
  self:_set_cached_input_text(input_text)
  self:_evaluate_start_input_state()
end

function M:_on_native_text_changed()
  if self._is_syncing_input_text then
    return
  end
  self:_evaluate_start_input_state()
end

function M:_evaluate_start_input_state()
  if self:_is_native_edit_composing() then
    return
  end
  if self:_is_public(self._cur_uid) then
    if not string.is_valid(self:get_input_text()) then
      self:_set_is_start_input_state(false)
    else
      self:_set_is_start_input_state(true)
    end
  end
end

function M:_is_native_edit_composing()
  if not self._native_edit_boxes then
    return false
  end
  for _, box in ipairs(self._native_edit_boxes) do
    if not is_null(box) and box.IsComposing then
      return true
    end
  end
  return false
end

function M:_get_active_input_field()
  return self._input_field_chat
end

function M:_normalize_input_text(text)
  text = text or ""
  text = string.gsub(text, "\r\n", "")
  text = string.gsub(text, "[\r\n]", "")
  text = string.gsub(text, "​", "")
  return text
end

function M:_update_composition_state()
  local comp = Input.compositionString
  self._is_composition_active = comp ~= nil and comp ~= ""
  return self._is_composition_active
end

function M:_set_cached_input_text(text)
  text = self:_normalize_input_text(text)
  self._input_text_cache = text
  return text
end

function M:_set_input_field_text(input_field, text)
  if is_null(input_field) then
    return text
  end
  text = self:_normalize_input_text(text)
  local current_text = self:_normalize_input_text(input_field.text or "")
  if current_text ~= text then
    self._is_syncing_input_text = true
    if input_field.ApplyTextWithoutNotify ~= nil then
      local applied = input_field:ApplyTextWithoutNotify(text)
      if applied ~= nil then
        text = applied
      end
    elseif input_field.SetTextWithoutNotify ~= nil then
      input_field:SetTextWithoutNotify(text)
      input_field:UpdateTipState()
    else
      input_field.text = text
    end
    self._is_syncing_input_text = false
  end
  if input_field.ForceLabelUpdate ~= nil then
    input_field:ForceLabelUpdate()
  end
  return text
end

function M:_sync_cache_with_applied_text(text, applied)
  if applied ~= nil and applied ~= text then
    return self:_set_cached_input_text(applied)
  end
  return text
end

function M:_reset_all_input_fields_text(text)
  text = self:_set_cached_input_text(text)
  self._is_syncing_input_text = true
  local applied = self:_set_input_field_text(self._input_field_chat, text)
  self._is_syncing_input_text = false
  self:_sync_cache_with_applied_text(text, applied)
end

function M:_sync_input_text(text, source_input_field)
  text = self:_set_cached_input_text(text)
  local target_input_field = source_input_field or self:_get_active_input_field()
  local applied = self:_set_input_field_text(target_input_field, text)
  return self:_sync_cache_with_applied_text(text, applied)
end

function M:_deactivate_input_field(input_field)
  if is_null(input_field) then
    return
  end
  if input_field.DeactivateInputField ~= nil then
    input_field:DeactivateInputField()
  end
  if input_field.ReleaseSelection ~= nil then
    input_field:ReleaseSelection()
  end
end

function M:_enter_non_input_state()
  self:_close_native_edit()
  local saved_cache = self._input_text_cache
  self._is_syncing_input_text = true
  self:_deactivate_input_field(self._input_field_chat)
  self._is_syncing_input_text = false
  self._input_text_cache = saved_cache
  if CS.UnityEngine and CS.UnityEngine.EventSystems and CS.UnityEngine.EventSystems.EventSystem then
    local event_system = CS.UnityEngine.EventSystems.EventSystem.current
    if event_system ~= nil then
      event_system:SetSelectedGameObject(nil)
    end
  end
  if self:_is_public(self._cur_uid) then
    self:_set_is_start_input_state(false)
  end
end

function M:_focus_input_field(input_field)
  if is_null(input_field) then
    return
  end
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if is_null(input_field) or not self.is_active then
      return
    end
    if is_null(input_field.textComponent) then
      return
    end
    input_field:ActivateInputField()
    local applied = self:_set_input_field_text(input_field, self._input_text_cache)
    self:_sync_cache_with_applied_text(self._input_text_cache, applied)
    self:_move_caret_to_text_end(input_field)
  end)
end

function M:_move_caret_to_text_end(input_field)
  if is_null(input_field) or input_field.MoveTextEnd == nil or is_null(input_field.textComponent) or is_null(input_field.textComponent.textInfo) then
    return
  end
  input_field:MoveTextEnd(false)
end

function M:_on_btn_quit_quick_chat_click()
  self._tog_quick_chat.isOn = false
end

function M:_on_tog_emoji_click(is_on)
  UIUtil.set_active(self._obj_emoji_parent, is_on)
  if is_on then
    self:_refresh_emoji_items()
  end
end

function M:_on_btn_emoji_click()
  UIUtil.set_active(self._obj_emoji_parent, true)
  self:_refresh_emoji_items()
end

function M:_on_btn_quit_emoji_click()
  if self._tog_emoji then
    self._tog_emoji.isOn = false
  else
    UIUtil.set_active(self._obj_emoji_parent, false)
  end
end

function M:_set_is_start_input_state(state, force)
  if not force and self._is_start_input == state then
    return
  end
  local world_id = 0
  world_id = level_module:get_cur_scene_id()
  self._is_start_input = state
  CsChatModuleUtil.chatData:SendInputStateReq(world_id, self._is_start_input)
end

function M:show(uid)
  self._cur_uid = uid or -1
  if self._is_show then
    return
  end
  if self:_is_public(self._cur_uid) then
    InputManagerIns:set_mouse_active(true)
  end
  self._is_show = true
  self:set_active(true)
end

function M:hide()
  if self:_is_public(self._cur_uid) then
    InputManagerIns:set_mouse_active(false)
  end
  self._is_show = false
  self:set_active(false)
end

function M:is_show()
  return self._is_show
end

function M:on_enter_click()
  if self:_update_composition_state() then
    return
  end
  if self:_check_chat_locked() then
    return
  end
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseChat) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  local chat_content = self:get_input_text()
  if string.is_valid(chat_content) then
    if self:is_voicing() then
      self:_abort_voicing()
    end
    self:_send_chat(chat_content, 0, 0, function(is_send)
      if is_send then
        self:set_input_text("")
        self:_refocus_after_send()
        if self._on_send_success_callback then
          self._on_send_success_callback()
        end
      end
    end)
    if InputManagerIns.is_touch() then
      self:_enter_non_input_state()
    end
  else
    UIUtil.show_tips_by_text_id("DialogSystem_Tips_NoEmptyChat")
    self:on_chat_input_select()
  end
end

function M:on_chat_input_select()
  self:_focus_input_field(self:_get_active_input_field())
end

function M:_is_input_field_focused(input_field)
  if is_null(input_field) then
    return false
  end
  if input_field.isFocused then
    return true
  end
  if CS.UnityEngine and CS.UnityEngine.EventSystems and CS.UnityEngine.EventSystems.EventSystem then
    local event_system = CS.UnityEngine.EventSystems.EventSystem.current
    if event_system ~= nil and event_system.currentSelectedGameObject == input_field.gameObject then
      return true
    end
  end
  return false
end

function M:is_input_focused()
  local active_input_field = self:_get_active_input_field()
  if not_null(active_input_field) then
    return self:_is_input_field_focused(active_input_field)
  end
  return false
end

function M:hide_emoji_panel()
  UIUtil.set_active(self._obj_emoji_parent, false)
end

function M:_refresh_quick_chat_items()
  if self._tbl_quick_chat_item == nil then
    self._tbl_quick_chat_item = {}
  end
  local cfgs
  if self._cur_uid > 0 then
    cfgs = chat_module:get_private_def_txt_cfg()
  else
    cfgs = chat_module:get_def_chat_by_world_type(level_module:get_cur_world_type(true))
  end
  local max_num = math.max(#self._tbl_quick_chat_item, #cfgs)
  for i = 1, max_num do
    local cls = self._tbl_quick_chat_item[i]
    local cfg = cfgs[i]
    if cls == nil then
      local trans = self._trans_quick_chat_item_parent:AddChildFromPrefab(self._trans_quick_chat_item)
      cls = {
        trans = trans,
        txt = UIUtil.find_text(trans, "txt_chat")
      }
      self:bind_callback(UIUtil.find_button(trans), function()
        if cls.cfg then
          if self:_check_chat_locked() then
            return
          end
          if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseChat) then
            CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
            return
          end
          self:_send_chat("", 0, cls.cfg.id, function(is_send)
            if is_send then
              self._tog_quick_chat.isOn = false
            end
          end)
        end
      end)
      self._tbl_quick_chat_item[i] = cls
    end
    UIUtil.set_active(cls.trans, cfg ~= nil)
    if cfg then
      cls.cfg = cfg
      UIUtil.set_text(cls.txt, cfg.content)
    end
  end
end

function M:_refresh_emoji_items()
  local emoji_group = chat_module:get_all_def_emoji_group()
  if emoji_group == nil or #emoji_group <= 0 then
    return
  end
  self._cur_show_emoji_group = emoji_group[1]
  if self._tbl_emoji_item == nil then
    self._tbl_emoji_item = {}
    self._grid_scroller_emoji:Init(pack(self, M._refresh_emoji_item), #self._cur_show_emoji_group)
  else
    self._trans_emoji_parent:SetAnchoredPosY(0, true)
  end
end

function M:_refresh_emoji_item(trans, index)
  index = index + 1
  local item_id = trans:GetInstanceID()
  local cls = self._tbl_emoji_item[item_id]
  local cfg = chat_module:get_def_emoji_cfg_by_id(self._cur_show_emoji_group[index])
  if cls == nil then
    cls = {
      img_icon = UIUtil.find_image(trans, "img_icon"),
      txt_title = UIUtil.find_text(trans, "txt_name"),
      btn = UIUtil.find_button_ex(trans)
    }
    self:bind_callback(cls.btn, function()
      if cls.cfg then
        if self:_check_chat_locked() then
          return
        end
        if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseChat) then
          CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
          return
        end
        self:_send_chat("", cls.cfg.id, 0, function(is_send)
          if is_send then
            self:_on_btn_quit_emoji_click()
          end
        end)
      end
    end)
    self._tbl_emoji_item[item_id] = cls
  end
  cls.cfg = cfg
  if cfg then
    UIUtil.set_text(cls.txt_title, cfg.text)
    UIUtil.set_image(cls.img_icon, cfg.icon, self:get_load_proxy())
  end
end

function M:_send_chat(input_txt, emoji_id, quick_id, on_result)
  if not CsChatModuleUtil.CanSendChat() then
    UIUtil.show_tips_by_text_id("HeGuiKaiGuan_LiaoTian_9")
    if on_result then
      on_result(false)
    end
    return
  end
  if self._is_sending_chat then
    if on_result then
      on_result(false)
    end
    return
  end
  self._send_seq = (self._send_seq or 0) + 1
  local seq = self._send_seq
  
  local function finish_send(success)
    if seq ~= self._send_seq then
      return
    end
    self._is_sending_chat = false
    if self._send_timeout_co then
      CsCoroutineManagerUtil.StopCoroutine(self._send_timeout_co)
      self._send_timeout_co = nil
    end
    if success then
      self:_set_is_start_input_state(false)
    else
      self:_evaluate_start_input_state()
    end
    if on_result then
      on_result(success)
    end
  end
  
  local function begin_send()
    self._is_sending_chat = true
    self._send_timeout_co = CsCoroutineManagerUtil.Invoke(SEND_TIMEOUT, function()
      self._send_timeout_co = nil
      if seq == self._send_seq and self._is_sending_chat then
        self._send_seq = self._send_seq + 1
        self._is_sending_chat = false
        if on_result then
          on_result(false)
        end
      end
    end)
  end
  
  input_txt = input_txt or ""
  emoji_id = emoji_id or 0
  quick_id = quick_id or 0
  if self:_is_public(self._cur_uid) then
    if self:_check_public_chat_cd() then
      local world_id = 0
      world_id = level_module:get_cur_scene_id()
      begin_send()
      local dispatched = CsChatModuleUtil.chatData:SendChannelChatReq(world_id, input_txt, emoji_id, quick_id, false, 0, function(success)
        if success then
          self._public_chat_num = self._public_chat_num + 1
        end
        finish_send(success)
      end)
      if not dispatched then
        finish_send(false)
      end
    else
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Chat_PublicChatIsCD"))
      finish_send(false)
    end
  else
    if social_module:try_block_friend_system_with_tip() then
      if on_result then
        on_result(false)
      end
      return
    end
    begin_send()
    local dispatched = CsChatModuleUtil.chatData:SendPrivateChatReq(self._cur_uid, input_txt, emoji_id, quick_id, function(success)
      finish_send(success)
    end)
    if not dispatched then
      finish_send(false)
    end
  end
end

function M:_check_public_chat_cd()
  return true
end

function M:_is_public(chat_id)
  return chat_id == 0 or chat_id == -1
end

function M:get_input_text()
  return self._input_text_cache or ""
end

function M:set_input_text(text)
  local normalized_text = self:_sync_input_text(text)
  local input_field = self:_get_active_input_field()
  self:_set_input_field_text(input_field, normalized_text)
  self:_move_caret_to_text_end(input_field)
  self:_evaluate_start_input_state()
end

function M:set_chat_type(chat_type)
  self._chat_type = chat_type
  self._channel_state:SetState(chat_type)
  self:set_ai_help_state(self._ai_help_state or 0)
end

function M:is_chat_locked()
  return self._chat_type == CHAT_TYPE_LOCKED
end

function M:_check_chat_locked()
  if not self:is_chat_locked() then
    return false
  end
  return true
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_appraisal_ai_help_block_changed, function()
    if self._chat_type ~= 0 then
      self:set_ai_help_state(self._ai_help_state or 0)
      if galactic_bazaar_module:is_ai_helper_blocked() then
        self:cancel_ai_helper_options()
      end
    end
  end)
end

function M:set_reaction_single_person_only(is_single_person_only)
  self._reaction_single_person_only = is_single_person_only == true
end

function M:open_reaction_panel()
  local data = {
    is_activity = true,
    single_person_only = self._reaction_single_person_only
  }
  UIManagerInstance:open("UI/ChatAction/ChatActionDialog", data)
  self:set_chat_panel_all_active(false)
end

function M:ai_help_req()
  if galactic_bazaar_module:is_ai_helper_blocked() then
    return
  end
  self._ai_helper_options_generation = (self._ai_helper_options_generation or 0) + 1
  self:_stop_ai_helper_translate_timer()
  CsSceneActivityModuleUtil.SceneActivityChatHelpReq(player_module:get_player_uid())
  self:set_option_loading_state(1)
  lua_event_module:send_event(lua_event_module.event_type.on_ai_helper_option_req)
end

function M:_on_btn_close_ai_chat_click()
  self:set_options_content_active(false)
  lua_event_module:send_event(lua_event_module.event_type.on_ai_helper_option_select, nil)
end

function M:set_ai_help_state(state)
  self._ai_help_state = state
  local blocked = self._chat_type ~= 0 and galactic_bazaar_module:is_ai_helper_blocked()
  self._ai_state:SetState(blocked and 3 or state)
end

function M:cancel_ai_helper_options()
  self._ai_helper_options_generation = (self._ai_helper_options_generation or 0) + 1
  self:_stop_ai_helper_translate_timer()
  self:set_option_loading_state(0)
end

function M:set_ai_cd(countdown, fill)
  UIUtil.set_text(self._txt_ai_cd, countdown)
  self._img_ai_cd.fillAmount = fill
end

function M:set_option_loading_state(state)
  self._option_loading_state:SetState(state)
  if state == 0 then
    self:set_options_content_active(false)
  end
end

function M:set_chat_panel_all_active(active)
  UIUtil.set_active(self._trans_all, active)
end

function M:set_chat_range_state(state)
  self._state_place:SetState(state)
end

function M:set_options_content_active(active)
  UIUtil.set_active(self._trans_options_content, active)
end

function M:set_reaction_btn_visible(visible)
  UIUtil.set_active(self._btn_reaction, visible)
end

function M:get_option_content_active()
  return self._trans_options_content.gameObject.activeSelf
end

local function should_translate_ai_helper_options()
  return chat_module:is_auto_translate_ai() and chat_module:is_ai_text_worth_translating()
end

function M:gene_options_content(options)
  if not galactic_bazaar_module:can_show_ai_helper_reply() then
    self:set_option_loading_state(0)
    return
  end
  if #options <= 0 then
    self:set_option_loading_state(0)
    UIUtil.show_tips_by_text_id("Appraisal_ActionButtonError")
    return
  end
  self._ai_helper_options_generation = (self._ai_helper_options_generation or 0) + 1
  self:_stop_ai_helper_translate_timer()
  if not should_translate_ai_helper_options() then
    self:_show_ai_helper_options(options)
    return
  end
  self:_translate_ai_helper_options(options, self._ai_helper_options_generation)
end

function M:_show_ai_helper_options(options)
  self:set_option_loading_state(0)
  self:set_options_content_active(true)
  galactic_bazaar_module:generate_and_refreshitems(self, self._options_pool, options, self._trans_option_item, self._trans_options_content, self._options_item_cls, function(item, data)
    item:set_data(data)
  end)
end

function M:_translate_ai_helper_options(options, generation)
  local count = #options
  local results = {}
  local remaining = count
  local settled = false
  
  local function settle()
    if settled then
      return
    end
    settled = true
    self:_stop_ai_helper_translate_timer()
    if generation ~= self._ai_helper_options_generation or not self.is_active then
      return
    end
    for i = 1, count do
      if not string.is_valid(results[i]) then
        results[i] = options[i]
      end
    end
    self:_show_ai_helper_options(results)
  end
  
  self._ai_helper_translate_timer = CsTimerManagerUtil.StartTimer(AI_HELPER_TRANSLATE_TIMEOUT, function()
    self._ai_helper_translate_timer = nil
    settle()
  end)
  for i = 1, count do
    local index = i
    translate_util.translate_once(options[index], function(success, display_text)
      if generation ~= self._ai_helper_options_generation then
        return
      end
      results[index] = success and display_text or options[index]
      remaining = remaining - 1
      if remaining <= 0 then
        settle()
      end
    end, AI_HELPER_TRANSLATE_SCENE_ID)
  end
end

function M:_stop_ai_helper_translate_timer()
  if self._ai_helper_translate_timer then
    CsTimerManagerUtil.StopTimer(self._ai_helper_translate_timer)
    self._ai_helper_translate_timer = nil
  end
end

function M:_unregister_asr()
  if self._asr_registered then
    self._asr_registered = false
    CsVoiceToTextManagerUtil.UnregisterASRCallbacks()
  end
end

function M:_on_btn_voice2text_click()
  if not self._voice2text_enabled then
    return
  end
  if self._is_voicing then
    self:_stop_voicing(false)
    return
  end
  if self._is_voice_starting then
    return
  end
  local cur_text = self:get_input_text()
  local cur_len = CsUIUtil.GetStringCount(cur_text)
  if cur_len >= VOICING_CHAR_LIMIT then
    UIUtil.show_tips_by_text_id("DialogSystem_Tips_VoiceMaxChars")
    return
  end
  self._is_voice_starting = true
  self._voicing_text_before = self:get_input_text()
  self._voicing_asr_text = ""
  self:_set_voicing_ui(true)
  self:_request_auth_and_start()
end

function M:_request_auth_and_start()
  self._voicing_generation = (self._voicing_generation or 0) + 1
  local generation = self._voicing_generation
  CsVoiceToTextManagerUtil.RequestAuthKey("", function(authKey)
    if generation ~= self._voicing_generation then
      return
    end
    if not string.is_valid(authKey) then
      self:_start_voicing_with_key("", generation)
      return
    end
    self:_start_voicing_with_key(authKey, generation)
  end)
end

function M:_start_voicing_with_key(authKey, generation)
  self._voicing_text_before = self:get_input_text()
  self._voicing_asr_text = ""
  self._voicing_sent_asr_text = nil
  self._voicing_late_handled = false
  self._voicing_late_remaining = nil
  self._is_pending_send = false
  self._voicing_timer = 0
  self._voicing_no_result_timer = 0
  self._has_received_asr_result = false
  CsVoiceToTextManagerUtil.RegisterASRCallbacks(function(param)
    self:_on_asr_streaming(param)
  end, function(param)
    self:_on_asr_finish(param)
  end, function(param)
    self:_on_asr_fail(param)
  end)
  self._asr_registered = true
  CsVoiceToTextManagerUtil.StartStreamASR(authKey, function(response)
    if generation ~= self._voicing_generation then
      return
    end
    self._is_voice_starting = false
    local ret = CsVoiceToTextManagerUtil.GetRetCodeFromResponse(response)
    if ret == CsVoiceToTextManagerUtil.RET_SUCCESS then
      self._is_voicing = true
    else
      self:_set_voicing_ui(false)
      self:_unregister_asr()
      if ret == CsVoiceToTextManagerUtil.RET_NO_PERMISSION then
        UIUtil.show_tips_by_text_id("DialogSystem_Tips_MicError")
      elseif ret == -100 then
        UIUtil.show_tips_by_text_id("DialogSystem_Tips_VoiceTappingCooldown")
      else
        UIUtil.show_tips_by_text_id("DialogSystem_Tips_MicError")
      end
    end
  end)
end

function M:_stop_voicing(send_after_stop)
  if not self._is_voicing then
    if self._is_voice_starting then
      self:_abort_voicing()
      if send_after_stop then
        self:_on_btn_send_click()
      end
    end
    return
  end
  self._is_voicing = false
  self._send_after_stop = send_after_stop
  if send_after_stop then
    self._voicing_sent_asr_text = self._voicing_asr_text
    self._is_pending_send = true
  else
    self._voicing_sent_asr_text = nil
  end
  local generation = self._voicing_generation
  CsVoiceToTextManagerUtil.StopStreamASR(function(response)
    if generation ~= self._voicing_generation or not self.is_active then
      return
    end
    self:_set_voicing_ui(false)
    if self._send_after_stop then
      self._send_after_stop = false
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        if generation ~= self._voicing_generation or not self.is_active then
          return
        end
        self:_on_btn_send_click()
        if not self._is_sending_chat then
          self._is_pending_send = false
          self:_flush_voicing_late_remaining()
        end
      end)
    end
  end)
end

function M:_abort_voicing()
  if not self._is_voicing and not self._is_voice_starting then
    return
  end
  local was_recording = self._is_voicing
  self._voicing_generation = (self._voicing_generation or 0) + 1
  self._is_voicing = false
  self._is_voice_starting = false
  self._is_pending_send = false
  self._voicing_late_handled = true
  self._voicing_late_remaining = nil
  self:_set_voicing_ui(false)
  if was_recording then
    self:_apply_voicing_text()
  end
  CsVoiceToTextManagerUtil.AbortStreamASR(nil)
  self:_unregister_asr()
end

function M:_on_asr_streaming(param)
  if not self._is_voicing then
    return
  end
  local result = CsVoiceToTextManagerUtil.GetResultFromParam(param)
  Logger.Log("[Voice2Text] _on_asr_streaming result=" .. tostring(result))
  if string.is_valid(result) then
    self._has_received_asr_result = true
    self._voicing_no_result_timer = 0
    self._voicing_asr_text = result
    self:_apply_voicing_text()
    local combined = self._voicing_text_before .. self._voicing_asr_text
    if CsUIUtil.GetStringCount(combined) >= VOICING_CHAR_LIMIT then
      self:_stop_voicing(false)
      UIUtil.show_tips_by_text_id("DialogSystem_Tips_VoiceMaxChars")
      return
    end
  end
end

function M:_on_asr_finish(param)
  Logger.Log("[ASR] _on_asr_finish called, _is_voicing=" .. tostring(self._is_voicing))
  local result = CsVoiceToTextManagerUtil.GetResultFromParam(param)
  if not self._is_voicing then
    self:_finish_starting_state_on_asr_end()
    self:_handle_late_asr_result(result)
    self:_unregister_asr()
    return
  end
  if string.is_valid(result) then
    self._voicing_asr_text = result
    self:_apply_voicing_text()
  end
  self._is_voicing = false
  self._is_voice_starting = false
  self._voicing_late_handled = true
  self:_set_voicing_ui(false)
  self:_unregister_asr()
end

function M:_finish_starting_state_on_asr_end()
  if not self._is_voice_starting then
    return
  end
  self._is_voice_starting = false
  self._voicing_generation = (self._voicing_generation or 0) + 1
  self:_set_voicing_ui(false)
end

function M:_on_asr_fail(param)
  Logger.Log("[ASR] _on_asr_fail called, _is_voicing=" .. tostring(self._is_voicing))
  local result = CsVoiceToTextManagerUtil.GetLastASRResultFromResponse(param)
  local retcode = CsVoiceToTextManagerUtil.GetRetCodeFromResponse(param)
  if retcode == -15 or retcode == -11 then
    UIUtil.show_tips_by_text_id("DialogSystem_Tips_MicError")
  end
  if not self._is_voicing then
    self:_finish_starting_state_on_asr_end()
    self:_handle_late_asr_result(result)
    self:_unregister_asr()
    return
  end
  if string.is_valid(result) then
    self._voicing_asr_text = result
    self:_apply_voicing_text()
  end
  self._is_voicing = false
  self._is_voice_starting = false
  self._voicing_late_handled = true
  self:_set_voicing_ui(false)
  self:_unregister_asr()
end

function M:_handle_late_asr_result(final_result)
  Logger.Log("[ASR] _handle_late_asr_result called, final_result=" .. tostring(final_result))
  if self._voicing_late_handled then
    return
  end
  if not string.is_valid(final_result) then
    return
  end
  self._voicing_late_handled = true
  local sent = self._voicing_sent_asr_text
  self._voicing_sent_asr_text = nil
  if sent ~= nil then
    local remaining
    if not string.is_valid(sent) then
      remaining = final_result
    else
      local sent_len = #sent
      if string.sub(final_result, 1, sent_len) == sent then
        local suffix = string.sub(final_result, sent_len + 1)
        if string.is_valid(suffix) then
          remaining = suffix
        end
      else
        remaining = final_result
      end
    end
    if not string.is_valid(remaining) then
      return
    end
    if self._is_pending_send then
      self._voicing_late_remaining = remaining
    else
      self._voicing_late_remaining = remaining
      self:_flush_voicing_late_remaining()
    end
    return
  end
  local baseline = self._voicing_asr_text
  local current = self:get_input_text()
  local new_text
  if string.is_valid(baseline) and #baseline <= #current and string.sub(current, #current - #baseline + 1) == baseline then
    new_text = string.sub(current, 1, #current - #baseline) .. final_result
  else
    new_text = current .. final_result
  end
  if CsUIUtil.GetStringCount(new_text) > VOICING_CHAR_LIMIT then
    new_text = CsUIUtil.TruncateStringByCount(new_text, VOICING_CHAR_LIMIT)
  end
  self:set_input_text(new_text)
end

function M:_flush_voicing_late_remaining()
  local remaining = self._voicing_late_remaining
  if not string.is_valid(remaining) then
    self._voicing_late_remaining = nil
    return
  end
  self._voicing_late_remaining = nil
  local new_text = self:get_input_text() .. remaining
  if CsUIUtil.GetStringCount(new_text) > VOICING_CHAR_LIMIT then
    new_text = CsUIUtil.TruncateStringByCount(new_text, VOICING_CHAR_LIMIT)
  end
  self:set_input_text(new_text)
end

function M:_apply_voicing_text()
  local combined = self._voicing_text_before .. self._voicing_asr_text
  if CsUIUtil.GetStringCount(combined) > VOICING_CHAR_LIMIT then
    combined = CsUIUtil.TruncateStringByCount(combined, VOICING_CHAR_LIMIT)
  end
  self:set_input_text(combined)
end

function M:_set_voicing_ui(is_voicing)
  if not self._voice2text_enabled then
    return
  end
  if not is_null(self._trans_voicing_bg) then
    UIUtil.set_active(self._trans_voicing_bg, is_voicing)
  end
  if is_null(self._img_slider_voicing) and not_null(self._trans_slider_voicing) then
    self._img_slider_voicing = UIUtil.find_cmpt(self._trans_slider_voicing, nil, typeof(ImageEx))
  end
  if not is_null(self._img_slider_voicing) and is_voicing then
    self._img_slider_voicing.fillAmount = 1
  end
  if not is_null(self._trans_voice) then
    UIUtil.set_active(self._trans_voice, not is_voicing)
  end
  if not is_null(self._state_place) then
    if is_voicing then
      self._chat_range_state_before_voicing = self._state_place.CurState
      self._state_place:SetState(5)
    else
      self._state_place:SetState(self._chat_range_state_before_voicing or 0)
      self._chat_range_state_before_voicing = nil
    end
  end
  if not is_null(self._input_field_chat) then
    self._input_field_chat.readOnly = is_voicing
  end
  if is_voicing then
    if ApplicationUtil.GetTargetPlatform() == CS.Proto.PlatformType.Ios then
      self:_close_native_edit()
    end
    self:_deactivate_input_field(self._input_field_chat)
  end
end

function M:_set_input_placeholder_text_id(text_id)
  if not_null(self._txt_placeholder) then
    UIUtil.set_text_by_id(self._txt_placeholder, text_id)
  end
end

function M:update(deltaTime)
  if self.is_active == false then
    return
  end
  base.update(self, deltaTime)
  self:_update_voicing(deltaTime)
end

function M:_update_voicing(deltaTime)
  if not self._is_voicing then
    return
  end
  self._voicing_timer = self._voicing_timer + deltaTime
  if is_null(self._img_slider_voicing) and not_null(self._trans_slider_voicing) then
    self._img_slider_voicing = UIUtil.find_cmpt(self._trans_slider_voicing, nil, typeof(ImageEx))
  end
  if not is_null(self._img_slider_voicing) then
    local progress = 1 - self._voicing_timer / VOICING_MAX_TIME
    self._img_slider_voicing.fillAmount = math.max(0, progress)
  end
  if self._voicing_timer >= VOICING_MAX_TIME then
    self:_stop_voicing(false)
    return
  end
end

function M:is_voicing()
  return self._is_voicing or self._is_voice_starting
end

function M:_check_voice2text_enabled()
  if AccountData.instance.isUSUnder13 then
    return false
  end
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 184)
  if not cfg or not string.is_valid(cfg.paramstr) then
    return false
  end
  local params = lua_str_split(cfg.paramstr, ",", true)
  local platform = ApplicationUtil.GetTargetPlatform()
  local idx
  if platform == CS.Proto.PlatformType.Android then
    idx = 1
  elseif platform == CS.Proto.PlatformType.Ios then
    idx = 2
  else
    idx = 3
  end
  return params[idx] == 1
end

return M
