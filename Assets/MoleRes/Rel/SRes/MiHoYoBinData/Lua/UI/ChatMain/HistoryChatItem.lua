local M = G.Class("HistoryChatItem", G.UIBase)
local base = G.UIBase
local LONG_PRESS_THRESHOLD = 0.5

function M:on_create()
  base.on_create(self)
  self._long_press_timer = nil
  self._hide_report_timer = nil
  self._is_long_press_triggered = false
  self._translating_info = nil
  self.binder:BindViewCallback(self._btn_chat.transform, EventTriggerType.PointerDown, pack(self, M._on_btn_chat_pointer_down))
  self.binder:BindViewCallback(self._btn_chat.transform, EventTriggerType.PointerUp, pack(self, M._on_btn_chat_pointer_up))
  self:bind_callback(self._btn_report, function()
    self:_on_report()
  end)
  self:bind_callback(self._btn_chat, function()
    if self._is_long_press_triggered then
      return
    end
  end)
end

function M:on_enable()
  base.on_enable(self)
  UIUtil.set_active(self._btn_report, false)
  self._chat_type_state:SetState(0)
end

function M:_on_btn_chat_pointer_down()
  self._is_long_press_triggered = false
  self:_cancel_long_press_timer()
  self._long_press_timer = CsTimerManagerUtil.StartTimer(LONG_PRESS_THRESHOLD, function()
    self._is_long_press_triggered = true
    self:_on_long_press()
  end)
end

function M:_on_btn_chat_pointer_up()
  self:_cancel_long_press_timer()
end

function M:_cancel_long_press_timer()
  if self._long_press_timer then
    CsTimerManagerUtil.StopTimer(self._long_press_timer)
    self._long_press_timer = nil
  end
end

function M:_on_long_press()
  UIUtil.set_active(self._btn_report, true)
  self._chat_type_state:SetState(1)
  self:_cancel_hide_report_timer()
  self._hide_report_timer = CsTimerManagerUtil.StartTimer(3, function()
    UIUtil.set_active(self._btn_report, false)
    self._hide_report_timer = nil
    self._chat_type_state:SetState(0)
  end)
end

function M:_cancel_hide_report_timer()
  if self._hide_report_timer then
    CsTimerManagerUtil.StopTimer(self._hide_report_timer)
    self._hide_report_timer = nil
    self._chat_type_state:SetState(0)
  end
end

function M:_on_report()
  local chat_info = self._chat_info
  local content = chat_info:GetDisplayContent()
  UIUtil.set_active(self._btn_report, false)
  report_module:open_report_page({
    target = report_module.report_target.world_chat,
    player_name = chat_info.senderName,
    target_uid = chat_info.senderUid,
    target_message = content,
    context = chat_module:GetAllChatRecords(),
    chat_item_index = self._index
  })
end

function M:on_destroy()
  self:_cancel_long_press_timer()
  self:_cancel_hide_report_timer()
  base.on_destroy(self)
end

function M:_show_translation_if_ready(chat_info, result)
  local text = chat_info:GetTranslatedText(LocManagerIns:get_cur_lan_type())
  if not string.is_valid(text) and not_null(result) then
    text = result.TranslatedText
  end
  if not string.is_valid(text) then
    return false
  end
  if chat_module:should_hide_original_translation(chat_info, text) then
    self._translation_state:SetState(0)
    return true
  end
  UIUtil.set_text(self._txt_translation, chat_module:get_history_translation_display_text(text))
  self._translation_state:SetState(2)
  return true
end

function M:set_data(chat_info, is_consecutive, index)
  self._index = index
  self._chat_info = chat_info
  self._is_self = chat_info.senderUid == player_module:get_player_uid()
  if chat_module:should_auto_translate_record(chat_info) then
    if self:_show_translation_if_ready(chat_info, nil) then
    elseif self._translating_info == chat_info then
      self._translation_state:SetState(1)
    else
      self._translating_info = chat_info
      self._translation_state:SetState(1)
      CsChatModuleUtil.RequestTranslateRecord(chat_info, LanguageType.LanguageNone, function(result)
        if self._translating_info == chat_info then
          self._translating_info = nil
        end
        if self._chat_info ~= chat_info or not chat_module:should_auto_translate_record(chat_info) then
          return
        end
        if not self:_show_translation_if_ready(chat_info, result) then
          self._translation_state:SetState(3)
        end
      end)
    end
  else
    self._translation_state:SetState(0)
  end
  if chat_info.senderType == 0 then
    UIUtil.set_text(self._txt_playername, chat_info.senderName)
    self._chat_name_state:SetState(0)
  elseif chat_info.senderType == 1 then
    UIUtil.set_text(self._txt_npcname, chat_info.senderName)
    self._chat_name_state:SetState(1)
  elseif chat_info.senderType == 2 then
    UIUtil.set_text(self._txt_npcname, chat_info.senderName)
    self._chat_name_state:SetState(2)
  end
  local is_emoji = chat_module:record_is_emoji(chat_info)
  if self._is_self then
    self:_refresh_bubble(self._obj_right_txt, self._obj_right_emoji, self._img_right_emoji, self._txt_self_chat, chat_info, is_emoji)
    self._chat_state:SetState(is_consecutive and 2 or 0)
  else
    self:_refresh_bubble(self._obj_left_txt, self._obj_left_emoji, self._img_left_emoji, self._txt_other_chat, chat_info, is_emoji)
    self._chat_state:SetState(is_consecutive and 3 or 1)
  end
end

function M:_refresh_bubble(txt_obj, emoji_obj, img_emoji, txt_chat, chat_info, is_emoji)
  UIUtil.set_active(txt_obj, not is_emoji)
  UIUtil.set_active(emoji_obj, is_emoji)
  if is_emoji then
    chat_module:set_chat_emoji(img_emoji, chat_info.emojiId, self:get_load_proxy())
  else
    UIUtil.set_text(txt_chat, chat_info:GetDisplayContent())
  end
end

return M
