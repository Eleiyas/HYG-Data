local M = G.Class("OnlineQRCodeDialog", G.UIWindow)
local base = G.UIWindow
local CODE_LENGTH = 8
local CODE_ITEM_CLS = "UI/MainPage/OnlineQRCodeBgItem"
local DURATION_ITEM_CLS = "UI/MainPage/OnlineQRCodeDurationItem"
local TAB_USE_CODE = 0
local TAB_MY_CODE = 1
local PANEL_CODE = 0
local PANEL_DURATION = 1
local DURATION_ALWAYS = 1
local CLIPBOARD_CHECK_INTERVAL = 1
local REGION_PREFIX_MAP = {
  prod_gf_cn = "",
  prod_official_us = "USA",
  prod_official_eu = "EUR",
  prod_official_asia = "ASIA",
  prod_official_cht = "THM"
}

local function normalize_code(value)
  value = string.upper(tostring(value or ""))
  value = string.gsub(value, "[^A-Z0-9]", "")
  return string.sub(value, 1, CODE_LENGTH)
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/OnlineQRCodeDialog"
  self.config.type = EUIType.Dialog
  self._code_items = {}
  self._duration_items = {}
  self._selected_duration_index = 0
  self._countdown_tick = 0
  self._clipboard_check_tick = 0
  self._last_submitted_code = nil
end

function M:on_create()
  base.on_create(self)
  for i = 1, CODE_LENGTH do
    self._code_items[i] = self:add_panel(CODE_ITEM_CLS, self["_obj_code_" .. i])
  end
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._current_panel = PANEL_CODE
  self._state_panel:SetState(PANEL_CODE)
  self._input_code.maxCharacters = CODE_LENGTH
  self._input_code.keepCaretAtEnd = true
  self._input_code:SetTextWithoutNotify("")
  self._last_submitted_code = nil
  self._tog_use_code:SetIsOnWithoutNotify(true)
  self._tog_my_code:SetIsOnWithoutNotify(false)
  self:_set_tab(TAB_USE_CODE)
  self:_refresh_region()
  self:_refresh_paste_interactable()
  self:_refresh_visit_code_info()
end

function M:on_disable()
  base.on_disable(self)
  self._countdown_tick = 0
  self._clipboard_check_tick = 0
  self._need_countdown = false
end

function M:update(delta_time)
  base.update(self, delta_time)
  if self._input_code.isFocused then
    self._input_code.stringPosition = #self._input_code.text
  end
  self._clipboard_check_tick = self._clipboard_check_tick + delta_time
  if self._clipboard_check_tick >= CLIPBOARD_CHECK_INTERVAL then
    self._clipboard_check_tick = 0
    self:_refresh_paste_interactable()
  end
  self._countdown_tick = self._countdown_tick + delta_time
  if self._countdown_tick >= 1 then
    self._countdown_tick = 0
    if self._need_countdown then
      self:_refresh_access_state()
    end
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnVisitCodeInfoChanged, pack(self, M._refresh_visit_code_info))
  self:add_evt_listener(EventID.OnVisitCodeEnterRsp, pack(self, M._on_visit_code_enter_rsp))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_bg_close, pack(self, M._on_close_click))
  self:bind_callback(self._btn_close, pack(self, M._on_close_click))
  self:bind_callback(self._tog_use_code, function(is_on)
    if is_on then
      self:_set_tab(TAB_USE_CODE)
    end
  end)
  self:bind_callback(self._tog_my_code, function(is_on)
    if is_on then
      self:_set_tab(TAB_MY_CODE)
    end
  end)
  self:bind_value_change_action(self._input_code, pack(self, M._on_input_changed))
  self:bind_callback(self._btn_copy, pack(self, M._on_copy_click))
  self:bind_callback(self._btn_paste, pack(self, M._on_paste_click))
  self:bind_callback(self._btn_visit, pack(self, M._on_visit_click))
  self:bind_callback(self._btn_change_code, pack(self, M._on_change_code_click))
  self:bind_callback(self._tog_access, pack(self, M._on_access_toggled))
  self:bind_callback(self._btn_change_time, pack(self, M._open_duration_panel))
  self:bind_callback(self._btn_confirm, pack(self, M._confirm_duration))
  self:bind_callback(self._btn_cancel, pack(self, M._return_to_my_code))
end

function M:_on_close_click()
  if self._current_panel == PANEL_DURATION then
    self:_return_to_my_code()
    return
  end
  self:close_self()
end

function M:_return_to_my_code()
  local info = CsPlayerVisitModuleUtil.GetVisitCodeInfo()
  if info ~= nil then
    self._selected_duration_index = info.DurationIndex
  end
  self:_restore_access_toggle()
  self._current_panel = PANEL_CODE
  self._state_panel:SetState(PANEL_CODE)
  self._tog_use_code:SetIsOnWithoutNotify(false)
  self._tog_my_code:SetIsOnWithoutNotify(true)
  self:_set_tab(TAB_MY_CODE)
end

function M:_set_tab(tab)
  self._current_tab = tab
  self._state_tab:SetState(tab)
  self:_refresh_access_state()
  local code = tab == TAB_MY_CODE and CsPlayerVisitModuleUtil.GetVisitCode() or self._input_code.text
  self:_refresh_code_items(code)
end

function M:_refresh_region()
  local region_simple_info = CsNetManagerUtil.GetCurrentServerConfig()
  local region_name = region_simple_info and region_simple_info.name
  self._region_code = REGION_PREFIX_MAP[region_name] or ""
  self._region_prefix = string.is_valid(self._region_code) and self._region_code .. "-" or ""
  self._visible_region_prefix = self._region_prefix
  UIUtil.set_text(self._txt_region_dynamic, self._visible_region_prefix)
end

function M:_on_input_changed()
  local code = normalize_code(self._input_code.text)
  if code ~= self._input_code.text then
    self._input_code:SetTextWithoutNotify(code)
  end
  self:_refresh_code_items(code)
end

function M:_on_visit_click()
  local code = normalize_code(self._input_code.text)
  if #code ~= CODE_LENGTH or code == self._last_submitted_code then
    return
  end
  self._last_submitted_code = code
  social_module:request_visit_player_by_code(social_module.social_transport_entry_source.online_qr_code_dialog, code)
end

function M:_refresh_code_items(code)
  code = normalize_code(code)
  local show_caret = self._current_tab == TAB_USE_CODE and #code < CODE_LENGTH
  local caret_index = #code + 1
  for i, item in ipairs(self._code_items) do
    item:refresh(string.sub(code, i, i), show_caret and i == caret_index)
  end
  self._btn_visit.interactable = self._current_tab == TAB_USE_CODE and #code == CODE_LENGTH
end

function M:_refresh_visit_code_info()
  local info = CsPlayerVisitModuleUtil.GetVisitCodeInfo()
  if info == nil then
    return
  end
  self._selected_duration_index = info.DurationIndex
  if self._current_tab == TAB_MY_CODE then
    self:_refresh_code_items(info.VisitCode)
  end
  self:_refresh_access_state()
end

function M:_on_visit_code_enter_rsp(rsp)
  self._last_submitted_code = nil
end

function M:_refresh_access_state()
  self._need_countdown = false
  local is_open = self:_restore_access_toggle()
  if self._current_tab == TAB_USE_CODE then
    self._state_open:SetState(2)
    return
  end
  local info = CsPlayerVisitModuleUtil.GetVisitCodeInfo()
  if not is_open then
    self._state_open:SetState(0)
    self._state_access:SetState(0)
    return
  end
  self._state_open:SetState(1)
  local close_time = tonumber(info.DoorCloseTime) or 0
  if close_time <= 0 then
    self._state_access:SetState(1)
    return
  end
  local remain = math.max(0, close_time - TimeUtil.ServerUtcTimeSeconds)
  if remain <= 0 then
    self._state_open:SetState(0)
    self._state_access:SetState(0)
    return
  end
  self._state_access:SetState(2)
  UIUtil.set_text_by_id(self._txt_cd_dynamic, "VisitCode_Changing_State_Limit", UIUtil.format_left_time(remain))
  self._need_countdown = true
end

function M:_on_copy_click()
  local code = CsPlayerVisitModuleUtil.GetVisitCode()
  if string.is_valid(code) then
    CS.UnityEngine.GUIUtility.systemCopyBuffer = (self._visible_region_prefix or "") .. code
    UIUtil.show_tips_by_text_id("Visit_Code_Copy_Done")
  end
end

function M:_on_paste_click()
  local clipboard = string.gsub(tostring(CS.UnityEngine.GUIUtility.systemCopyBuffer or ""), "%s+", "")
  if not string.is_valid(clipboard) then
    UIUtil.show_tips_by_text_id("Common_ClipboardEmpty")
    return
  end
  local clipboard_prefix, code = string.match(clipboard, "^([%a_]+)%-(.+)$")
  if clipboard_prefix ~= nil then
    local current_prefix = string.gsub(self._region_prefix or "", "%-$", "")
    if string.upper(clipboard_prefix) ~= string.upper(current_prefix) then
      UIUtil.show_tips_by_text_id("Visit_Code_Region_Mismatch")
      return
    end
  else
    code = clipboard
  end
  code = normalize_code(code)
  if not string.is_valid(code) then
    UIUtil.show_tips_by_text_id("Common_ClipboardEmpty")
    return
  end
  self._input_code.text = code
end

function M:_refresh_paste_interactable()
  local clipboard = string.gsub(tostring(CS.UnityEngine.GUIUtility.systemCopyBuffer or ""), "%s+", "")
  self._btn_paste.interactable = string.is_valid(clipboard)
end

function M:_on_change_code_click()
  local info = CsPlayerVisitModuleUtil.GetVisitCodeInfo()
  if info == nil then
    return
  end
  local remain = info.NextResetTime - TimeUtil.ServerUtcTimeSeconds
  if 0 < remain then
    UIUtil.show_tips_by_text_id("Visit_Code_ChangeWaits", UIUtil.format_left_time(remain))
    return
  end
  local cfg = ExcelDataUtil.get_value(typeof(BVisitCodeCfg), 1)
  local reset_interval_days = cfg and cfg.resetintervaldays or 0
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("VisitCode_Changing_ChangeCode2", reset_interval_days, 1), UIUtil.get_text_by_id("Common_Confirm"), UIUtil.get_text_by_id("Common_Cancel"), UIUtil.get_text_by_id("VisitCode_Changing_ChangeCode1"))
  popup:set_callbacks(function()
    CsPlayerVisitModuleUtil.VisitCodeResetReq()
  end)
  popup:show()
end

function M:_on_access_toggled(is_on)
  if is_on then
    CsPlayerVisitModuleUtil.VisitCodeSetDoorReq(true, DURATION_ALWAYS)
  else
    CsPlayerVisitModuleUtil.VisitCodeSetDoorReq(false, 0)
    self:_restore_access_toggle()
  end
end

function M:_restore_access_toggle()
  local info = CsPlayerVisitModuleUtil.GetVisitCodeInfo()
  local close_time = info ~= nil and (tonumber(info.DoorCloseTime) or 0) or 0
  local is_open = info ~= nil and info.DoorOpen and (close_time <= 0 or close_time > TimeUtil.ServerUtcTimeSeconds)
  self._tog_access:SetIsOnWithoutNotify(is_open)
  return is_open
end

function M:_open_duration_panel()
  self:_ensure_duration_items()
  if (self._selected_duration_index <= 0 or self._selected_duration_index > #self._duration_items) and 0 < #self._duration_items then
    self._selected_duration_index = 1
    self._duration_items[1]:select()
  end
  self._current_panel = PANEL_DURATION
  self._state_panel:SetState(PANEL_DURATION)
end

function M:_ensure_duration_items()
  local cfg = ExcelDataUtil.get_value(typeof(BVisitCodeCfg), 1)
  local count = cfg and cfg.opendurationLength or 0
  if count <= 0 then
    Logger.LogWarning("[OnlineQRCodeDialog] VisitCodeCfg.OpenDuration is empty.")
    return
  end
  for i = 1, count do
    local item = self._duration_items[i]
    if item == nil then
      local trans = self._list_change_time:AddItem(0)
      item = self:add_panel(DURATION_ITEM_CLS, trans)
      self._duration_items[i] = item
    end
    item:refresh(i, cfg:openduration(i - 1), i == self._selected_duration_index, function(index)
      self._selected_duration_index = index
    end)
    UIUtil.set_active(item.game_obj, true)
  end
  for i = count + 1, #self._duration_items do
    UIUtil.set_active(self._duration_items[i].game_obj, false)
  end
end

function M:_confirm_duration()
  if self._selected_duration_index > 0 then
    CsPlayerVisitModuleUtil.VisitCodeSetDoorReq(true, self._selected_duration_index)
  end
  self:_return_to_my_code()
end

return M
