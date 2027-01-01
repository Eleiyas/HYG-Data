local M = G.Class("MessageBoardPreviewPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MessageBoard/MessageBoardPreviewPanel"
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_close, function()
    self:change_state(EUIState.Hide)
  end)
  self:bind_callback(self._btn_pre, function()
    self:_on_pre_click()
  end)
  self:bind_callback(self._btn_next, function()
    self:_on_next_click()
  end)
  self:bind_callback(self._btn_del, function()
    self:_on_del_click()
  end)
  self:bind_callback(self._btn_more, function()
    self:_on_btn_more_click()
  end)
end

function M:_on_btn_more_click()
  local data = self.holder:get_message_data(self._index)
  local player_name = data.PlayerNickname
  local player_uid = data.PlayerUid
  local target_message = data.Content
  local message_guid = data.Guid
  local menus_data = {
    show_position = UIUtil.mouse_position_to_ui(),
    state = 0,
    menus = {
      {
        desc = UIUtil.get_text_by_id("Menu_Tip_Off"),
        valid = true,
        call_back_action = function()
          report_module:open_report_page({
            target = report_module.report_target.message_board,
            player_name = player_name,
            target_uid = player_uid,
            target_message = target_message,
            station_message_guid = message_guid
          })
        end
      }
    }
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:on_enable()
  base.on_enable(self)
  local data = self:get_extra_data()
  if data then
    self:refresh(data.index, data.model)
  end
end

function M:refresh(index, model)
  if self.holder._is_self then
    self._ui_del_state:SetState(0)
  else
    self._ui_del_state:SetState(1)
  end
  if is_null(model) then
    model = self.holder:get_msg_model(index)
  end
  self._ui_model_state:SetState(model)
  self._index = index
  self.holder:set_detail_msg_index(self._index)
  local data = self.holder:get_message_data(index)
  UIUtil.set_text(self._txt_name, data.PlayerNickname)
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(data.Timestamp)
  UIUtil.set_text(self._txt_time, TextMapFormatUtil.FormatDateYMD(date_time))
  UIUtil.set_text(self._txt_msg, data.Content)
  UIUtil.set_text(self._txt_limit, "<size=64>" .. TextMapFormatUtil.FormatInteger(self._index) .. "</size>" .. [[

/]] .. TextMapFormatUtil.FormatInteger(self.holder:get_message_count()))
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), data.AvatarId)
  if head_cfg then
    UIUtil.set_image(self._img_head, head_cfg.respath, self:get_load_proxy())
  end
  self:_update_button_states(data)
end

function M:_get_utf8_char_count(str)
  if not str or str == "" then
    return 0
  end
  local count = 0
  local i = 1
  local len = string.len(str)
  while i <= len do
    local byte = string.byte(str, i)
    if byte < 128 then
      i = i + 1
    elseif byte < 224 then
      i = i + 2
    elseif byte < 240 then
      i = i + 3
    else
      i = i + 4
    end
    count = count + 1
  end
  return count
end

function M:_on_pre_click()
  if self._index > 1 then
    self:refresh(self._index - 1)
  end
end

function M:_on_next_click()
  local total_count = self.holder:get_message_count()
  if total_count > self._index then
    self:refresh(self._index + 1)
  end
end

function M:_on_del_click()
  self.holder:del_detail_del_msg()
end

function M:_update_button_states(data)
  local total_count = self.holder:get_message_count()
  local can_go_pre = self._index > 1
  UIUtil.set_active(self._btn_pre, can_go_pre)
  local can_go_next = total_count > self._index
  UIUtil.set_active(self._btn_next, can_go_next)
  UIUtil.set_active(self._btn_del, data.PlayerUid == player_module:get_player_uid() or self.holder._is_self)
end

return M
