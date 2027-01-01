local M = G.Class("MessageBoardItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  self._model = -1
  self._inited = false
end

function M:on_enable()
  base.on_enable(self)
  self._on_click = nil
  self._data = nil
  self._index = 0
  UIUtil.set_active(self._tog_select, false)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.message_edit_model, function(state)
    UIUtil.set_active(self._tog_select, state)
    self._tog_select.isOn = false
  end)
  self:add_evt_listener(EventID.LuaMessageBoardReadMessage, function(guid)
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_callback(self._btn, function()
    if self.holder.edit_mode then
      return
    end
    if self._on_click then
      self._on_click(self._index)
    end
  end)
  self:bind_callback(self._tog_select, function(is_on)
    self.holder:set_select_msg(self._index, is_on)
  end)
end

function M:set_data(index, msg_data, on_click)
  local random_state = msg_data.Guid % 3
  self._model_group:SetState(random_state)
  self._model = random_state
  self._on_click = on_click
  self._data = self.holder:get_message_data(index)
  self._index = index
  self:_set_red_point()
  UIUtil.set_text(self._txt_name, self._data.PlayerNickname)
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(self._data.Timestamp)
  UIUtil.set_text(self._txt_time, TextMapFormatUtil.FormatDateYMD(date_time))
  UIUtil.set_text(self._txt_msg, self._data.Content)
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self._data.AvatarId)
  if head_cfg then
    UIUtil.set_image(self._img_head, head_cfg.respath, self:get_load_proxy())
  end
  if self.holder.edit_mode then
    UIUtil.set_active(self._tog_select, true)
    self._tog_select.isOn = false
  end
end

function M:get_model()
  return self._model
end

function M:_set_red_point()
  if not player_module:is_local_player_scene_owner() then
    self._red_point:ShowRedPoint(RedPointType.None)
    return
  end
  self._red_point:ShowRedPoint(self._data.IsRead and RedPointType.None or RedPointType.NewRp)
  if player_module:is_local_player_scene_owner() then
    local guid_list = {}
    table.insert(guid_list, self._data.Guid)
    CsPlayerVisitModuleUtil.MessageBoardReadMessageReq(guid_list)
  end
end

return M
