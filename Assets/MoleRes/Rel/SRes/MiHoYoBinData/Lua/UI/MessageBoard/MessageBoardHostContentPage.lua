local M = G.Class("MessageBoardHostContentPage", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MessageBoard/MessageBoardHostContentPage"
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  self._msg_limit = ExcelDataUtil.get_value(typeof(BMessageBoardCfg), 4).value
  self._input_filed.maxCharacters = self._msg_limit
  self._last_empty_visible = nil
end

function M:on_enable()
  base.on_enable(self)
  
  function self._input_changed_listener(text)
    self:_on_input_value_changed(text)
  end
  
  self._input_filed.onValueChanged:AddListener(self._input_changed_listener)
  self._is_guest = not player_module:is_local_player_scene_owner()
  self._state_host:SetState(self._is_guest and 1 or 0)
  self._input_filed.text = CsPlayerVisitModuleUtil.DisplayHostNote or ""
  self:_on_input_value_changed(self._input_filed.text)
  self:_refresh_ui()
end

function M:on_disable()
  base.on_disable(self)
  if self._input_filed and self._input_changed_listener then
    self._input_filed.onValueChanged:RemoveListener(self._input_changed_listener)
  end
  self._input_changed_listener = nil
end

function M:_on_input_value_changed(text)
  text = self._input_filed.text
  UIUtil.set_active(self._trans_empty, text == "")
  local cur_num = self._input_filed:CalculateTextUnits(text)
  UIUtil.set_text(self._txt_limit, TextMapFormatUtil.FormatString("{0}/{1}", cur_num, self._msg_limit))
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  self:bind_callback(self._btn_close, function()
    self:close_self()
  end)
  self:bind_callback(self._btn_preview, function()
    self:_on_preview_click()
  end)
  self:bind_callback(self._btn_edit, function()
    self._ui_state:SetState(0)
    local note = CsPlayerVisitModuleUtil.DisplayHostNote or ""
    if note ~= "" then
      EventCenter.Broadcast(EventID.LuaOpenHostMessage, note)
    else
      EventCenter.Broadcast(EventID.LuaRemoveHostMessage, nil)
    end
  end)
  self:bind_callback(self._btn_confirm, function()
    self:_on_confirm_click()
  end)
  self:bind_callback(self._btn_more, pack(self, M._on_report_click))
end

function M:_on_report_click()
  local menus = {
    {
      desc = UIUtil.get_text_by_id("Menu_Tip_Off"),
      valid = true,
      close = true,
      call_back_action = pack(self, M._on_menu_report)
    }
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", {
    show_position = CsUIUtil.CalculateCanvasLocalPosition(self._btn_more.transform, UIManagerInstance.canvas_rect, 0.5, 1),
    state = 1,
    menus = menus
  })
end

function M:_on_menu_report()
  local note = CsPlayerVisitModuleUtil.DisplayHostNote or ""
  if not string.is_valid(note) then
    return
  end
  report_module:open_report_page({
    target = report_module.report_target.station_note,
    target_uid = player_module:get_scene_owner_uid(),
    target_message = note,
    content_version = CsPlayerVisitModuleUtil.HostNoteVersion
  })
end

function M:_on_preview_click()
  self._ui_state:SetState(1)
  EventCenter.Broadcast(EventID.LuaOpenHostMessage, self._input_filed.text)
end

function M:_on_confirm_click()
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseStationNote) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  CsPlayerVisitModuleUtil.MessageBoardNoteReq(self._input_filed.text)
  self:close_self()
end

function M:_refresh_ui()
  local name, avatar_id
  avatar_id = 1
  if self._is_guest then
    local owner_info = CsPlayerVisitModuleUtil.GetOwnerInfo()
    name = owner_info and owner_info.Name or ""
    local uid = owner_info and owner_info.AvatarId or 0
    if 0 < uid and social_module:is_friend(uid) then
      local has_get, friend_info = CsSocialModuleUtil.TryGetSocialPlayerInfo(uid)
      if has_get and friend_info then
        avatar_id = friend_info.AvatarId
      end
    end
  else
    name = player_module.get_player_name()
    avatar_id = player_module:get_player_data().playerServerData.AvatarID
  end
  UIUtil.set_text(self._txt_name, name)
  UIUtil.set_text(self._txt_time, TextMapFormatUtil.FormatDateYMD(DateTime.Now))
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if head_cfg then
    UIUtil.set_image(self._img_head, head_cfg.respath, self:get_load_proxy())
  end
end

return M
