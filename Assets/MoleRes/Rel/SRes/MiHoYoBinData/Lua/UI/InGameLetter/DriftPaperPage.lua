local M = G.Class("DriftPaperPage", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/InGameLetter/DriftPaperPage"
  self.config.type = EUIType.Page
  self._is_close = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._item_data = self._extra_data
  self._letter_data = in_game_letter_module:get_letter(LetterType.Item, self._item_data.LetterGuid)
  self:_refresh_view()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.letter_update, pack(self, M._on_letter_update))
end

function M:_on_letter_update()
  if not is_null(self._letter_data) or is_null(self._item_data) then
    return
  end
  self._letter_data = in_game_letter_module:get_letter(LetterType.Item, self._item_data.LetterGuid)
  self:_refresh_view()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_back)
end

function M:set_extra_data(data)
  base.set_extra_data(self, data)
  self._item_data = self._extra_data
  self._letter_data = in_game_letter_module:get_letter(LetterType.Item, self._item_data.LetterGuid)
  if not is_null(self._letter_data) then
    self.config.prefab_path = self._letter_data:get_prefab_path()
  end
  print("[DriftPaperPage] set_extra_data " .. tostring(self.config.prefab_path))
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  if not_null(self._btn_delete) then
    self:bind_callback(self._btn_delete, pack(self, M._on_delete))
  end
  self:bind_callback(self._btn_back, pack(self, M._on_back))
  self:bind_callback(self._btn_drift, pack(self, M._on_drift))
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:_on_delete()
  self:_special_close()
end

function M:_on_back()
  self:_special_close()
end

function M:_on_drift()
  if is_null(self._item_data) or is_null(self._letter_data) then
    return
  end
  item_module:play_eate_req(self._item_data)
  self:_special_close()
end

function M:close_self()
  self:stop_playing_anim(true)
  base.close_self(self)
end

function M:_special_close()
  self:close_self()
  self._btn_back.transform:DOKill(true)
  if not_null(self._btn_delete) then
    self._btn_delete.transform:DOKill(true)
  end
  self._btn_drift.transform:DOKill(true)
  UIManagerInstance:destroy_window(self.guid)
end

function M:_refresh_view()
  print("[DriftPaperPage] _refresh_view" .. tostring(self._item_data) .. tostring(self._letter_data))
  if is_null(self._item_data) or is_null(self._letter_data) then
    return
  end
  local to_text_str = self._letter_data:get_letter_to_str()
  local from_text_str = self._letter_data:get_letter_from_str()
  local content_text_str = self._letter_data:get_letter_content()
  local name_text_str = self:_get_name()
  local classify_text_str = self:_get_type_name()
  if not_null(self._to_text) then
    UIUtil.set_text(self._to_text, to_text_str)
  end
  UIUtil.set_text(self._from_text, from_text_str)
  UIUtil.set_text(self._content_text, content_text_str)
  if not_null(self._text_date) then
    local send_time = self._letter_data.SendTime or 0
    local send_time_str = 0 < send_time and TextMapFormatUtil.FormatDateYMD(TimeUtil.ChangeServerUtcTimeToServerLocalTime(send_time)) or ""
    UIUtil.set_text(self._text_date, send_time_str)
  end
  UIUtil.set_text(self._name_text, name_text_str)
  UIUtil.set_text(self._classify_text, classify_text_str)
  if 0 < #self._letter_data.Rewards then
    local reward_config_id = self._letter_data.Rewards[1].ItemConfigId
    item_module:set_item_big_icon(self._item_icon, reward_config_id, nil, self:get_load_proxy())
    if not_null(self._trans_cooking_bg) then
      UIUtil.set_active(self._trans_cooking_bg, item_module:item_is_cooking_recipe(reward_config_id))
    end
    if not_null(self._trans_recipe_bg) then
      local is_recipe = item_module:item_is_recipe(reward_config_id)
      UIUtil.set_active(self._trans_recipe_bg, is_recipe)
      if is_recipe and not_null(self._state_group_quality) then
        self._state_group_quality:SetState(item_module:get_item_quality_by_id(reward_config_id))
      end
    end
  end
end

function M:_get_name()
  if #self._letter_data.Rewards <= 0 then
    return ""
  end
  local reward_config_id = self._letter_data.Rewards[1].ItemConfigId
  return item_module:get_item_name_by_id(reward_config_id)
end

function M:_get_type_name()
  if #self._letter_data.Rewards <= 0 then
    return ""
  end
  local reward_config_id = self._letter_data.Rewards[1].ItemConfigId
  local id_cfg = item_module:get_id_cfg_by_id(reward_config_id)
  if is_null(id_cfg) then
    return ""
  end
  local tag_name = CsGameplayUtilitiesUtil.GetGameplayShowTagNameByIdCfg(id_cfg)
  return tag_name
end

return M
