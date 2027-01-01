local M = G.Class("FriendChatHistoryItem", G.UIBase)
local base = G.UIBase
local CARD_VISUAL = {
  PENDING = 0,
  CLAIMED = 1,
  RETURNED = 2
}
local SOCIAL_GIFT_STATE_TO_CARD_VISUAL = {
  [chat_module.SOCIAL_GIFT_STATE.PENDING] = CARD_VISUAL.PENDING,
  [chat_module.SOCIAL_GIFT_STATE.CLAIMED] = CARD_VISUAL.CLAIMED,
  [chat_module.SOCIAL_GIFT_STATE.RETURNED] = CARD_VISUAL.RETURNED
}

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._obj_left_txt_anim = UIUtil.find_animation(self._obj_left_txt)
  self._obj_left_emoji_anim = UIUtil.find_animation(self._obj_left_emoji)
  self._obj_right_txt_anim = UIUtil.find_animation(self._obj_right_txt)
  self._obj_right_emoji_anim = UIUtil.find_animation(self._obj_right_emoji)
  self:set_animator_state(false)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:update(deltaTime)
  if self._is_chat_btn_pressing then
    self._chat_btn_pressing_count = self._chat_btn_pressing_count + deltaTime
    if self._chat_btn_pressing_count > report_module:get_report_press_duration() then
      local pos_x, pos_y, _ = self._trans_report_point:GetPosition()
      local friend_info = social_module:get_friend_info_by_uid(self._cur_uid)
      local content = self._extra_data.chat_unit.content
      local context = self._extra_data.context
      local chat_item_index = self._extra_data.index
      report_module:show_report_chat_dialog({
        pos_x = pos_x,
        pos_y = pos_y,
        target = report_module.report_target.friend_chat,
        player_name = friend_info.nick_name,
        target_uid = self._cur_uid,
        target_message = content,
        context = context,
        chat_item_index = chat_item_index
      })
      self._is_chat_btn_pressing = false
    end
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnSocialGiftInboxChanged, pack(self, M._on_social_gift_changed))
end

function M:_on_social_gift_changed()
  local chat_unit = self._extra_data and self._extra_data.chat_unit or nil
  if chat_unit == nil or not chat_module:chat_is_social_gift(chat_unit) then
    return
  end
  self:_refresh_gift_card(chat_unit, player_module:get_player_uid() == chat_unit.from_uid, true)
end

function M:_add_ui_listener()
  self.binder:BindViewCallback(self._btn_chat.transform, EventTriggerType.PointerDown, pack(self, M._on_pointer_down))
  self.binder:BindViewCallback(self._btn_chat.transform, EventTriggerType.PointerUp, pack(self, M._on_pointer_up))
end

function M:refresh_view(play_anim)
  if not self._extra_data then
    return
  end
  local time_str = self:_get_time_str()
  UIUtil.set_active(self._day_time_trans, string.is_valid(time_str))
  UIUtil.set_text(self._day_time_text, time_str)
  local chat_unit = self._extra_data.chat_unit
  local pre_chat_unit = self._extra_data.pre_chat_unit
  local is_self = player_module:get_player_uid() == chat_unit.from_uid
  UIUtil.set_active(self._other_chat_trans, not is_self)
  UIUtil.set_active(self._self_chat_trans, is_self)
  local content = chat_unit.content
  local is_emoji = chat_module:chat_is_emoji(chat_unit)
  local is_gift = chat_module:chat_is_social_gift(chat_unit)
  if is_self then
    player_module:set_player_icon(self._img_head_right, self:get_load_proxy())
    UIUtil.set_active(self._obj_right_txt, not is_emoji and not is_gift)
    UIUtil.set_active(self._obj_right_emoji, is_emoji and not is_gift)
    if not is_gift then
      if is_emoji then
        chat_module:set_chat_emoji(self._img_right_emoji, content, self:get_load_proxy())
      else
        UIUtil.set_text(self._self_content_text, content)
      end
    end
  else
    local friend_data = social_module:get_friend_info_by_uid(chat_unit.from_uid)
    if friend_data then
      local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), friend_data.avatar_id)
      if head_cfg then
        UIUtil.set_image(self._img_head_left, head_cfg.respath, self:get_load_proxy())
      end
    end
    UIUtil.set_active(self._obj_left_txt, not is_emoji and not is_gift)
    UIUtil.set_active(self._obj_left_emoji, is_emoji and not is_gift)
    if not is_gift then
      if is_emoji then
        chat_module:set_chat_emoji(self._img_left_emoji, content, self:get_load_proxy())
      else
        UIUtil.set_text(self._other_content_text, content)
      end
    end
  end
  self:_refresh_translation(chat_unit)
  self:_refresh_gift_card(chat_unit, is_self, is_gift)
  self._cur_uid = chat_unit.from_uid
  self._is_chat_btn_pressing = false
  self._chat_btn_pressing_count = 0
  if play_anim and not is_gift then
    local anim
    if is_self then
      anim = is_emoji and self._obj_right_emoji_anim or self._obj_right_txt_anim
    else
      anim = is_emoji and self._obj_left_emoji_anim or self._obj_left_txt_anim
    end
    anim:Play()
  end
end

function M:_refresh_translation(chat_unit)
  if is_null(self._translation_state) then
    return
  end
  local state, translated = chat_module:get_chat_unit_translation(chat_unit)
  if state == chat_module.CHAT_TRANSLATE_STATE.DONE and not_null(self._txt_translation) then
    UIUtil.set_text(self._txt_translation, translated)
  end
  self._translation_state:SetState(state)
end

function M:calc_height_info()
  if not self._extra_data then
    return Vector2(self.rect_trans.rect.width, 0)
  end
  local height = 0
  local time_str = self:_get_time_str()
  if string.is_valid(time_str) then
    height = height + self._day_time_trans.rect.height + self._layout_group.spacing
  end
  local chat_unit = self._extra_data.chat_unit
  local is_self = player_module:get_player_uid() == chat_unit.from_uid
  local is_emoji = chat_module:chat_is_emoji(chat_unit)
  local is_gift = chat_module:chat_is_social_gift(chat_unit)
  UIUtil.set_active(self._other_chat_trans, not is_self)
  UIUtil.set_active(self._self_chat_trans, is_self)
  local text_obj = is_self and self._obj_right_txt or self._obj_left_txt
  local emoji_obj = is_self and self._obj_right_emoji or self._obj_left_emoji
  local content_text = is_self and self._self_content_text or self._other_content_text
  local gift_obj = is_self and self._obj_right_gift or self._obj_left_gift
  UIUtil.set_active(text_obj, not is_emoji and not is_gift)
  UIUtil.set_active(emoji_obj, is_emoji and not is_gift)
  self:_apply_gift_card_active(is_self, is_gift)
  self:_refresh_translation(chat_unit)
  if is_gift then
    LayoutRebuilder.ForceRebuildLayoutImmediate(self.trans)
    height = height + (not_null(gift_obj) and gift_obj.transform.rect.height or 0)
  elseif is_emoji then
    LayoutRebuilder.ForceRebuildLayoutImmediate(self.trans)
    height = height + emoji_obj.transform.rect.height
  else
    UIUtil.set_text(content_text, chat_unit.content)
    LayoutRebuilder.ForceRebuildLayoutImmediate(self.trans)
    height = height + text_obj.transform.rect.height
  end
  return Vector2(self.rect_trans.rect.width, height)
end

function M:clear()
  UIUtil.set_text(self._self_content_text, "1")
  self._self_content_text:ForceMeshUpdate()
end

function M:_get_time_str()
  local l_chat_unit = self._extra_data.pre_chat_unit
  local r_chat_unit = self._extra_data.chat_unit
  local cross_day = self:_get_chat_unit_day_cross(l_chat_unit, r_chat_unit)
  if cross_day <= 0 then
    return nil
  end
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(r_chat_unit.time)
  local time_str = os.date("%H:%M", r_chat_unit.time)
  local cross_year = self:_get_chat_unit_year_cross(l_chat_unit, r_chat_unit)
  if 0 < cross_year then
    return TextMapFormatUtil.FormatDateYMD(date_time) .. " " .. time_str
  else
    return TextMapFormatUtil.FormatDateMD(date_time) .. " " .. time_str
  end
end

function M:_get_chat_unit_year_cross(l_chat_unit, r_chat_unit)
  if l_chat_unit == nil or r_chat_unit == nil then
    return 0
  end
  local pre_time_date = os.date("*t", l_chat_unit.time)
  local last_time_date = os.date("*t", r_chat_unit.time)
  return math.abs(last_time_date.year - pre_time_date.year)
end

function M:_get_chat_unit_day_cross(l_chat_unit, r_chat_unit)
  if l_chat_unit == nil then
    return 1
  end
  if r_chat_unit == nil then
    return 0
  end
  local day = LuaTimeUtil.get_days_between_time_stamp(l_chat_unit.time, r_chat_unit.time)
  return day
end

function M:_on_pointer_down()
  self._is_chat_btn_pressing = true
  self._chat_btn_pressing_count = 0
end

function M:_on_pointer_up()
  self._is_chat_btn_pressing = false
  self._chat_btn_pressing_count = 0
end

function M:set_animator_state(is_auto_play)
  self._obj_left_txt_anim.playAutomatically = is_auto_play
  self._obj_left_emoji_anim.playAutomatically = is_auto_play
  self._obj_right_txt_anim.playAutomatically = is_auto_play
  self._obj_right_emoji_anim.playAutomatically = is_auto_play
end

function M:_apply_gift_card_active(is_self, is_gift)
  if not_null(self._obj_left_gift) then
    UIUtil.set_active(self._obj_left_gift, is_gift and not is_self)
  end
  if not_null(self._obj_right_gift) then
    UIUtil.set_active(self._obj_right_gift, is_gift and is_self)
  end
end

function M:_refresh_gift_card(chat_unit, is_self, is_gift)
  self:_apply_gift_card_active(is_self, is_gift)
  if not is_gift or chat_unit.gift == nil then
    return
  end
  local refs = self:_get_gift_card_refs(is_self)
  if refs == nil then
    return
  end
  self:_refresh_gift_card_view(refs, chat_unit.gift, chat_module:chat_gift_display_state(chat_unit), chat_module:chat_gift_is_claimable(chat_unit))
end

function M:_get_gift_card_refs(is_self)
  self._gift_card_refs = self._gift_card_refs or {}
  local key = is_self and "self" or "other"
  if self._gift_card_refs[key] ~= nil then
    return self._gift_card_refs[key]
  end
  local card_obj = is_self and self._obj_right_gift or self._obj_left_gift
  if is_null(card_obj) then
    return nil
  end
  local refs = UIUtil.get_mono_binder_field(card_obj.transform)
  self._gift_card_refs[key] = refs
  if not_null(refs._btn_gift_info) then
    self:bind_callback(refs._btn_gift_info, pack(self, M._on_gift_card_click))
  end
  return refs
end

function M:_refresh_gift_card_view(refs, gift, state, is_claimable)
  local card_visual = SOCIAL_GIFT_STATE_TO_CARD_VISUAL[state] or CARD_VISUAL.PENDING
  if not_null(refs._ui_state_card) then
    refs._ui_state_card:SetState(card_visual)
  end
  if not_null(refs._img_icon) then
    local icon = 0 < (gift.item_id or 0) and item_module:get_item_icon(gift.item_id) or nil
    UIUtil.set_active(refs._img_icon, string.is_valid(icon))
    if string.is_valid(icon) then
      UIUtil.set_image(refs._img_icon, icon, self:get_load_proxy())
    end
  end
  if not_null(refs._red_point) then
    refs._red_point:ShowRedPoint(is_claimable and RedPointType.GiftRP or RedPointType.None)
  end
end

function M:_get_peer_uid(chat_unit)
  local peer_uid = self._extra_data and self._extra_data.peer_uid or 0
  if 0 < peer_uid then
    return peer_uid
  end
  peer_uid = chat_module:get_cur_chat_uid()
  if 0 < peer_uid then
    return peer_uid
  end
  return chat_unit.from_uid ~= player_module:get_player_uid() and chat_unit.from_uid or 0
end

function M:_on_gift_card_click()
  local chat_unit = self._extra_data and self._extra_data.chat_unit or nil
  local gift = chat_unit and chat_unit.gift or nil
  if gift == nil or (gift.gift_id or 0) <= 0 then
    return
  end
  theme_season_module:open_bp_gift_receive_dialog({
    gift_id = gift.gift_id,
    is_receiver = chat_module:chat_gift_is_receiver(chat_unit),
    msg_type = gift.msg_type,
    send_time = gift.send_time,
    peer_uid = self:_get_peer_uid(chat_unit),
    item_id = gift.item_id,
    item_num = gift.item_num
  })
end

return M
