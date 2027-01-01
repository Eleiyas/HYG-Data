local M = G.Class("BubbleItem", G.UIBase)
local base = G.UIBase
local emoji_bracket_pattern = "^%[(.-)%]$"
local emoji_sprite_path_pattern = "^UISprite/.+"

function M:on_create()
  base.on_create(self)
  self._duration = 0
  self._show_time = 0
  self._text_changed_callback = nil
  self:bind_callback(self._btn_self, function()
    chat_module:open_history_chat()
  end)
  self:bind_callback(self._btn_other, function()
    chat_module:open_history_chat()
  end)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:refresh_data(bubble_data)
  self._on_finish = bubble_data.onFinish
  self._use_multi_lang_duration = bubble_data.useMultiLangDuration
  if not self._use_multi_lang_duration then
    self._text1 = bubble_data.text1
    self._text2 = bubble_data.text2
    if bubble_data.texts then
      self._texts = list_to_table(bubble_data.texts)
    else
      self._texts = {}
    end
    self._duration = bubble_data.duration
    self._bubble_type = bubble_data.bubbleType
    self._bubble_style = bubble_data.bubbleStyle
    self._show_time = 0
    if #self._texts > 0 then
      self:_refresh_ui(self._texts[1])
      table.remove(self._texts, 1)
    else
      self:_refresh_ui(self._text1)
    end
  else
    if bubble_data.textsMapDuration then
      self._texts = list_to_table(bubble_data.textsMapDuration)
      self._text_count = #self._texts
    else
      self._texts = {}
      self._text_count = 0
    end
    self._bubble_type = bubble_data.bubbleType
    self._bubble_style = bubble_data.bubbleStyle
    self._show_time = 0
    if 0 < self._text_count then
      self:_refresh_ui(self._texts[1])
      table.remove(self._texts, 1)
      self._text_count = self._text_count - 1
    end
  end
end

function M:_refresh_ui(text)
  if is_null(text) then
    return
  end
  local is_txt = false
  local is_emoji = false
  local is_share = false
  local is_demand = false
  if self._bubble_type == overhead_hint_module.bubble_type.share then
    is_share = true
    UIUtil.set_image(self._img_icon, text, self:get_load_proxy())
  elseif self._bubble_type == overhead_hint_module.bubble_type.demand then
    is_demand = true
    UIUtil.set_image(self._img_icon, text, self:get_load_proxy())
  else
    if self._use_multi_lang_duration then
      local duration = text.duration
      if duration == nil or duration <= 0 then
        duration = 3
      end
      self._duration = duration
      text = text.text
    end
    if is_null(text) then
      return
    end
    local s = string.match(text, emoji_bracket_pattern)
    local is_img_path = not s and string.match(text, emoji_sprite_path_pattern) ~= nil
    if s then
      is_emoji = true
      UIUtil.set_image(self._img, s, self:get_load_proxy())
    elseif is_img_path then
      is_emoji = true
      UIUtil.set_image(self._img, text, self:get_load_proxy())
    else
      is_txt = true
    end
    UIUtil.set_active(self._img_root, is_emoji)
    UIUtil.set_active(self._obj_share_or_demand, is_share or is_demand)
    UIUtil.set_active(self._img_share_tag, is_share)
    UIUtil.set_active(self._img_demand_tag, is_demand)
    UIUtil.set_active(self._txt_root, true)
    if is_txt then
      UIUtil.set_text(self._txt, text)
    else
      UIUtil.set_text(self._txt, "")
    end
    UIUtil.set_active(self._txt_layout, is_txt)
  end
  UIUtil.set_active(self._img_favor, self._bubble_style == 1)
  if self._text_changed_callback then
    self._text_changed_callback(text)
  end
end

function M:set_text_changed_callback(callback)
  self._text_changed_callback = callback
end

function M:take_finish_callback()
  local on_finish = self._on_finish
  self._on_finish = nil
  return on_finish
end

function M:update_time(deltaTime)
  if self._show_time == nil or self._duration == nil then
    return
  end
  if self._show_time >= self._duration then
    return
  end
  self._show_time = self._show_time + deltaTime
  if self._show_time >= self._duration then
    if self._texts and #self._texts > 0 then
      self:_refresh_ui(self._texts[1])
      table.remove(self._texts, 1)
      self._show_time = 0
      return false
    elseif string.is_valid(self._text2) then
      self:_refresh_ui(self._text2)
      self._text2 = nil
      self._show_time = 0
      return false
    else
      local on_finish = self:take_finish_callback()
      if on_finish ~= nil then
        on_finish()
      end
      return true
    end
  end
end

function M:get_trans()
  return self.trans
end

return M
