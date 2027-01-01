local M = G.Class("FriendRequestDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Friend/FriendRequestDialog"
  self.config.type = EUIType.Dialog
  self._is_init = true
  self._cur_friend_data = nil
  self._select_index = -1
  self._lst_friend_datas = nil
  self._tbl_items = nil
  self._tbl_instance_ids = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_find_player_rsp, pack(self, M._on_find_player))
  self:add_lua_listener(lua_event_module.event_type.on_friend_request_infos_update, function(change_data)
    if change_data == nil then
      return
    end
    local last_index = self._select_index
    if change_data.change_type == FriendRequestChangeType.FriendRequestChangeAdd then
      return
    else
      self:_refresh_data()
    end
    if last_index > #self._lst_friend_datas then
      last_index = 1
    end
    self:_refresh_grid_scroller(last_index)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_passerby_request_change_or_remove, function()
    local last_index = self._select_index
    self:_refresh_data()
    if last_index > #self._lst_friend_datas then
      last_index = 1
    end
    self:_refresh_grid_scroller(last_index)
  end)
  self:add_lua_listener(lua_event_module.event_type.open_chat_panel, function(chat_uid)
    if 0 < chat_uid then
      self:close_self()
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_close2, pack(self, M._on_btn_close2_click))
  self:bind_callback(self._btn_find, pack(self, M._on_btn_find_click))
  self:bind_callback(self._btn_view, pack(self, M._on_btn_view_click))
  self:bind_callback(self._btn_yes, pack(self, M._on_btn_yes_click))
  self:bind_callback(self._btn_no, pack(self, M._on_btn_no_click))
end

function M:_on_btn_close2_click()
  self:close_self()
end

function M:_on_btn_find_click()
  local uid = tonumber(self._input_field_find.text)
  if player_module:get_player_uid() == uid then
    UIUtil.show_tips_by_text_id("SOCIAL_CAN_NOT_ADD_SELF")
    return
  end
  local friend_info = social_module:get_friend_info_by_uid(uid)
  if not_null(friend_info) then
    UIUtil.show_tips_by_text_id("SOCIAL_ALREADY_FRIEND")
    return
  end
  social_module:find_player_req(uid)
end

function M:_on_btn_view_click()
  social_module:open_passerby_friends_yoo_hoo_info(false, self._cur_friend_data, self._cur_friend_data.uid)
end

function M:_on_btn_yes_click()
  if is_null(self._cur_friend_data) then
    return
  end
  if social_module:try_block_friend_request_with_tip() then
    return
  end
  if CsSocialModuleUtil.GetAllPasserbyFriendCount() >= social_module.passerby_friend_num_upper_limmt then
    UIUtil.show_tips_by_text_id("SOCIAL_PASSER_BY_MAX")
    return
  end
  CsSocialModuleUtil.PasserByRequestOperateReq(self._cur_friend_data.uid, true)
end

function M:_on_btn_no_click()
  if is_null(self._cur_friend_data) then
    return
  end
  if social_module:try_block_friend_request_with_tip() then
    return
  end
  CsSocialModuleUtil.PasserByRequestOperateReq(self._cur_friend_data.uid, false)
end

function M:_refresh()
  self:_refresh_data()
  self:_refresh_ui()
end

function M:_refresh_data()
  self._select_index = -1
  self._cur_friend_data = nil
  self._lst_friend_datas = {}
  for _, request in ipairs(social_module:get_friend_request_tbl()) do
    table.insert(self._lst_friend_datas, request)
  end
  social_module:get_all_passerby_request(self._lst_friend_datas)
  table.sort(self._lst_friend_datas, function(a, b)
    if a.friend_data_type ~= a.friend_data_type then
      return a.friend_data_type == social_module.friend_data_type.friend
    end
    if a.request_time ~= b.request_time then
      return a.request_time > b.request_time
    end
    return a.uid < b.uid
  end)
end

function M:_refresh_ui()
  self._input_field_find.text = nil
  UIUtil.set_text(self._txt_message_num, string.format("%s/%s", #self._lst_friend_datas, 200))
  self:_refresh_grid_scroller()
end

function M:_on_find_player()
  local friend_infos = {}
  local friend_info = social_module:get_find_player_info()
  if friend_info.uid > 0 then
    table.insert(friend_infos, friend_info)
  end
  if table.count(friend_infos) < 1 then
    return
  end
  social_module:open_passerby_friend_find_info(friend_infos)
end

function M:_refresh_grid_scroller(select_index)
  local max_num = #self._lst_friend_datas
  UIUtil.set_active(self._obj_empty, max_num <= 0)
  UIUtil.set_active(self._grid_scroller, 0 < max_num)
  if max_num <= 0 then
    self:_refresh_bottom_ui_show_state()
    return
  end
  if self._tbl_items == nil then
    self._tbl_items = {}
    self._tbl_instance_ids = {}
  end
  self:_select_item(select_index or 1)
  if self._is_init then
    self._grid_scroller:Init(pack(self, M._refresh_item), max_num)
    self._is_init = false
  else
    self._grid_scroller:ReLoad(pack(self, M._refresh_item), max_num)
    self._grid_scroller:MoveTo(self._select_index)
  end
end

function M:_refresh_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  self._tbl_instance_ids[index] = instance_id
  local cls = self._tbl_items[instance_id]
  if is_null(cls) then
    cls = self:add_panel("UI/Friend/AddFriendItem", trans)
    self._tbl_items[instance_id] = cls
  end
  local friend = self._lst_friend_datas[index]
  cls:refresh(friend, index, pack(self, M._select_item))
end

function M:_select_item(select_index)
  local last_index = self._select_index
  self._select_index = select_index
  local last_cls = self:_get_cls_by_index(last_index)
  local cur_cls = self:_get_cls_by_index(select_index)
  if last_cls ~= nil then
    last_cls:refresh_btn_select()
  end
  if cur_cls ~= nil then
    cur_cls:refresh_btn_select()
  end
  self._cur_friend_data = self._lst_friend_datas[self._select_index]
  self:_refresh_bottom_ui_show_state()
end

function M:_get_cls_by_index(index)
  local instance_id = self._tbl_instance_ids[index] or 0
  return self._tbl_items[instance_id]
end

function M:_refresh_bottom_ui_show_state()
  local data_type = social_module.friend_data_type.none
  if not is_null(self._cur_friend_data) then
    data_type = self._cur_friend_data.friend_data_type
  end
  UIUtil.set_active(self._obj_bottom_ui, data_type ~= social_module.friend_data_type.none)
  if data_type == social_module.friend_data_type.none then
    return
  end
  UIUtil.set_active(self._btn_view, data_type == social_module.friend_data_type.friend)
  UIUtil.set_active(self._obj_tips, data_type == social_module.friend_data_type.friend or self._cur_friend_data.source_type == AddPasserBySourceType.StarGift)
  UIUtil.set_active(self._btn_yes, data_type == social_module.friend_data_type.passerby_friend)
  UIUtil.set_active(self._btn_no, data_type == social_module.friend_data_type.passerby_friend)
  if data_type == social_module.friend_data_type.friend then
    local txt_id = "PASSER_ADD_BY_SIG_MAX"
    if self._cur_friend_data.is_direct_add then
      txt_id = "PASSER_ADD_BY_ITEM"
    end
    UIUtil.set_text_by_id(self._txt_tips, txt_id)
  elseif self._cur_friend_data.source_type == AddPasserBySourceType.StarGift then
    UIUtil.set_text_by_id(self._txt_tips, "SantaStar_GiftCard_Receive_04")
  end
end

function M:get_select_index()
  return self._select_index
end

return M
