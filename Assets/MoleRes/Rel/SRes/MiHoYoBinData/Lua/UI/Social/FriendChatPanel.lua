local M = G.Class("FriendChatPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._is_close = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._chat_list_cls = "UI/Chat/ChatContentList"
  self._chat_input_field_panel = self:add_panel(chat_module.chat_input_field_panel_cls_name, self._obj_chat_input_field_panel)
  self._chat_history_panel = self:add_panel("UI/Social/FriendChatHistoryPanel", self._chat_list_trans)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
end

function M:on_disable()
  base.on_disable(self)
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

function M:_add_btn_listener()
  self:bind_callback(self._btn_round_close, pack(self, M._on_btn_back))
end

function M:_on_btn_back()
  chat_module:set_cur_chat_uid(-1)
  self.holder:set_page(self.holder.UiState.FriendList)
end

function M:_on_private_chat_update(uid)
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

function M:refresh_view(select_uid)
  chat_module:set_cur_chat_uid(select_uid)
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
  end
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
    if friend_info.is_online then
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

function M:get_cur_uid()
  return self._cur_uid
end

return M
