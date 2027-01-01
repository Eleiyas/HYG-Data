local M = G.Class("MessageBoardPopUpPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MessageBoard/MessageBoardPopUpPanel"
end

function M:on_create()
  base.on_create(self)
  local max_count = ExcelDataUtil.get_value(typeof(BMessageBoardCfg), 2)
  self._input_filed.maxCharacters = self.holder.msg_limit
  UIUtil.set_active(self._txt_limit, false)
  self:bind_callback(self._btn_close, function()
    self:change_state(EUIState.Hide)
  end)
  self:bind_callback(self._btn_do, function()
    if not player_module:is_local_player_scene_owner() and CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseVisitMessage) then
      CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
      return
    end
    if self:_is_input_only_whitespace() then
      UIUtil.show_tips_by_text_id("Liuyanban_Input_Empty")
      return
    end
    if CsPlayerVisitModuleUtil.GetPlayerLeaveMessageCount(player_module:get_player_uid()) >= max_count.value then
      UIUtil.show_tips_by_text_id("Market_Message_SendFail_Tip")
      return
    end
    self:change_state(EUIState.Hide)
    CsPlayerVisitModuleUtil.MessageBoardAddMessageReq(self._input_filed.text)
  end)
end

function M:on_enable()
  base.on_enable(self)
  self:refresh()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._input_filed.text ~= "" then
    UIUtil.set_active(self._trans_empty, false)
    return
  end
  UIUtil.set_active(self._trans_empty, not self._input_filed.isFocused)
end

function M:_is_input_only_whitespace()
  local text = self._input_filed.text
  if not text or text == "" then
    return true
  end
  local trimmed = string.gsub(text, "%s", "")
  return trimmed == ""
end

function M:refresh()
  UIUtil.set_active(self._trans_empty, true)
  self._input_filed.text = ""
  UIUtil.set_text(self._txt_name, player_module.get_player_name())
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), player_module:get_player_data().playerServerData.AvatarID)
  UIUtil.set_image(self._img_head, head_cfg.respath, self:get_load_proxy())
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(TimeUtil.ServerUtcTimeSeconds)
  UIUtil.set_text(self._txt_time, TextMapFormatUtil.FormatDateYMD(date_time))
end

return M
