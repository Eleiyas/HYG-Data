local M = G.Class("StarFriendChatPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Friend/StarFriendChatPanel"
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._chat_list_cls = "UI/Chat/ChatContentList"
  self._chat_item_cls = "UI/Friend/StarFriendChatItem"
  self._chat_input_field_panel = self:add_panel(chat_module.chat_input_field_panel_cls_name, self._obj_chat_input_field_panel)
  self._chat_input_field_panel:set_on_keyboard_height_changed_callback(pack(self, M._on_keyboard_height_changed))
  self._chat_history_panel = self:add_panel("UI/Social/FriendChatHistoryPanel", self._trans_chat_list)
  self._friend_items = {}
  self._person_pool = {
    pool = {},
    active = {}
  }
  self._is_init = false
end

function M:on_enable()
  base.on_enable(self)
  if not is_null(self._btn_bg) then
    UIUtil.set_active(self._btn_bg, false)
  end
  self:refresh_view()
  self._chat_input_field_panel:set_chat_range_state(0)
end

function M:on_disable()
  base.on_disable(self)
  if not is_null(self._btn_bg) then
    UIUtil.set_active(self._btn_bg, false)
  end
  star_friend_social_module.is_chat_panel_open = false
end

function M:on_destroy()
  base.on_destroy(self)
  self._trans_head_scroller:Close()
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_private_chat_update, pack(self, M._on_private_chat_update))
  self:add_lua_listener(lua_event_module.event_type.on_public_chat_ntf, pack(self, M._on_public_chat_ntf))
  self:add_lua_listener(lua_event_module.event_type.on_chat_succ, pack(self, M._on_chat_succ))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_round_close)
  self:bind_input_and_fun(ActionType.Act.OpenChat, function()
    if self._chat_input_field_panel then
      if self._chat_input_field_panel:is_voicing() then
        self._chat_input_field_panel:_stop_voicing(true)
        return
      end
      self._chat_input_field_panel:on_enter_click()
    end
  end)
end

function M:_on_keyboard_height_changed(height_fraction)
  if not is_null(self._btn_bg) then
    UIUtil.set_active(self._btn_bg, 0 < height_fraction)
  end
end

function M:_add_btn_listener()
  if not is_null(self._btn_bg) then
    self:bind_callback(self._btn_bg, pack(self, M._on_btn_bg_click))
  end
  self:bind_callback(self._btn_round_close, pack(self, M._on_btn_back))
end

function M:_on_btn_bg_click()
  if CsNativeKeyboardManagerUtil.IsKeyboardActive() then
    CsNativeKeyboardManagerUtil.HideKeyboard()
  end
end

function M:_on_btn_back()
  if CsNativeKeyboardManagerUtil.IsKeyboardActive() then
    CsNativeKeyboardManagerUtil.HideKeyboard()
    return
  end
  chat_module:set_cur_chat_uid(-1)
  self.holder:chat_panel_to_ope_panel(self._cur_uid)
  if not star_friend_social_module.is_far then
    star_friend_social_module:ste_info_star_distance(true, false)
    star_friend_social_module.is_far = true
  end
end

function M:_on_private_chat_update(uid)
  self:_refresh_chat_list_order(uid)
  self:_refresh_chat_list()
  self:_refresh_nick_name()
end

function M:_on_public_chat_ntf()
  self:_refresh_chat_list()
  self:_refresh_nick_name()
end

function M:_on_chat_succ()
  if self._chat_input_field_panel then
    self._chat_input_field_panel:_refocus_after_send()
  end
end

function M:refresh_view()
  star_friend_social_module.is_chat_panel_open = true
  self:_refresh_chat_list_order()
  if star_friend_social_module.cur_friend_uid == -1 then
    self:_set_chat_view(self._friend_info_tbl[1].uid)
  else
    self:_set_chat_view(star_friend_social_module.cur_friend_uid)
  end
end

function M:refresh_list_view()
  chat_module:clear_private_chat()
  if not social_module:is_friend(self._cur_uid) then
    star_friend_social_module:clear_friend_info_scene()
    local friend_info_tbl = social_module:get_friend_info_with_chat_order()
    local first_friend = friend_info_tbl[1]
    if not first_friend then
      chat_module:set_cur_chat_uid(-1)
      self._cur_uid = -1
      star_friend_social_module.is_far = true
      star_friend_social_module:exit_star_friend_chat_camera()
      star_friend_social_module:to_star_friend_info_camera()
      self.holder:chat_panel_to_ope_panel(-1)
      return
    end
    self:_set_chat_view(first_friend.uid)
  end
  self:_refresh_chat_list_order()
end

function M:_on_friend_list(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local friend_item = self._friend_items[instance_id]
  local friend_data = self._friend_info_tbl[index]
  if not friend_item then
    friend_item = self:add_panel(self._chat_item_cls, trans)
    self._friend_items[instance_id] = friend_item
  end
  friend_item:set_data(friend_data)
  local tog = friend_item:get_toggle()
  tog:SetIsOnWithoutNotify(star_friend_social_module.cur_friend_uid == friend_data.uid)
  tog.interactable = star_friend_social_module.cur_friend_uid ~= friend_data.uid
  self:bind_callback(tog, function(is_on)
    if is_on then
      tog.interactable = false
      self:_set_chat_view(friend_data.uid)
    else
      tog.interactable = true
    end
  end)
end

function M:_set_chat_view(select_uid)
  if select_uid == chat_module:get_cur_chat_uid() then
    return
  end
  chat_module:set_cur_chat_uid(select_uid)
  star_friend_social_module:set_cur_friend_uid(select_uid)
  local chat_list = chat_module:get_chat_list(select_uid)
  if is_null(chat_list) and 0 < select_uid then
    chat_module:pull_private_chat_req(select_uid, 0, chat_module.MaxPullChatInfoCount)
  end
  if select_uid ~= self._cur_uid then
    self._chat_history_panel:clear_cache_read()
  end
  self._cur_uid = select_uid
  self:_refresh_chat_list()
  self:_refresh_nick_name()
  if self._chat_input_field_panel then
    self._chat_input_field_panel:show(select_uid)
    self._chat_input_field_panel:hide_emoji_panel()
  end
  star_friend_social_module:load_friend_star(select_uid)
end

function M:_refresh_chat_list()
  local cur_uid = self._cur_uid
  local chat_list_tbl = chat_module:get_chat_list(cur_uid)
  if chat_list_tbl == nil then
    chat_list_tbl = {}
  end
  table.sort(chat_list_tbl, function(a, b)
    return a.sequence < b.sequence
  end)
  self._chat_history_panel:set_extra_data({chat_list = chat_list_tbl})
  self._chat_history_panel:refresh_view()
end

function M:_refresh_nick_name()
  local cur_uid = self._cur_uid
  local friend_info = social_module:get_friend_info_by_uid(cur_uid)
  if not_null(friend_info) then
    UIUtil.set_text(self._nick_name_text, friend_info.nick_name)
    self._online_state:SetState(friend_info.is_online and 0 or 1)
    if friend_info.is_online and not is_null(self._txt_scene) then
      local scene_info = friend_info.scene_info
      local scene_name = level_module:get_world_display_name(scene_info.scene_id)
      if scene_name.ToStringExplicit then
        scene_name = scene_name:ToStringExplicit()
      end
      if not_null(scene_info.player_scene) then
        scene_name = UIUtil.handle_text(scene_name, friend_info:in_self_world() and UIUtil.get_text_by_id("SOCIAL_FRIEND_LOCATION_DISPLAY1") or UIUtil.get_text_by_id("SOCIAL_FRIEND_LOCATION_DISPLAY2"))
      end
      UIUtil.set_text(self._txt_scene, scene_name)
    end
  else
    UIUtil.set_text(self._nick_name_text, "")
  end
end

function M:_refresh_chat_list_order(uid)
  self._friend_info_tbl = social_module:update_friend_info_with_chat_order(self._friend_info_tbl, uid)
  local total_friend_count = #self._friend_info_tbl
  if not self._is_init then
    self._is_init = true
    self._trans_head_scroller:Init(pack(self, M._on_friend_list), total_friend_count)
  else
    for k, v in pairs(self._friend_items) do
      v:get_toggle():SetIsOnWithoutNotify(false)
    end
    self._trans_head_scroller:ReLoad(pack(self, M._on_friend_list), total_friend_count)
  end
end

function M:get_cur_uid()
  return self._cur_uid
end

return M
