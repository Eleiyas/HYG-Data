local M = G.Class("GMProPage", G.UIWindow)
local base = G.UIWindow
require("UI/GMPage/GMData/GMBtnData")
require("UI/GMPage/GMData/GMCommand")
require("UI/GMPage/GMData/GMDefaultValueFun")
require("UI/GMPage/GMData/GMDropdownFun")
local toggles_panel_cls = "UI/GMPage/GMPro/GMTogglesPanel"
local gm_btns_cls = "UI/GMPage/GMPro/GMBtnsPanel"
local msg_panel_cls = "UI/GMPage/GMPro/SendMsg/GMMsgPanel"
local gm_category_info_panel_cls = "UI/GMPage/GMPro/CategoryInfo/GMCategoryInfoPanel"
local gm_selector_panel_cls = "UI/GMPage/GMPro/GMSelectorPanel"
local gm_pro_ui_cache = {
  cmd_search_text = "",
  toggle_select_index = 1,
  panel_type = 1,
  category_keyword = nil,
  command_select_key = nil,
  msg_input_text = "",
  history_search_mode = false,
  history_filter_text = ""
}
M.panel_type = {
  Msg = 1,
  GMBtn = 2,
  UnlockedFeature = 3,
  CategoryInfo = 4,
  CustomGMBtn = 5
}

function M:init()
  base.init(self)
  GMPro = self
  self.config.prefab_path = "Launch/UI/GM/GMPro/GMProPage"
  self.config.type = EUIType.Top
  self.config.handle_input = true
  self.config.destroy_when_clear_ui = false
  self.config.is_always_cache = true
  self._is_close = false
  self._category_panels = {}
  self._gm_cmd_search_text = gm_pro_ui_cache.cmd_search_text or ""
  self._current_panel_type = gm_pro_ui_cache.panel_type
  self._current_category_keyword = gm_pro_ui_cache.category_keyword
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  GMCommand:init()
  GMBtnData:init()
  self.gm_category_toggles_panel = self:add_panel(toggles_panel_cls, self._gm_category_toggles_panel, 3)
  self.gm_msg_panel = self:add_panel(msg_panel_cls, self._gm_msg_panel)
  self.gm_msg_panel:set_active(true)
  self._category_panels[M.panel_type.Msg] = self.gm_msg_panel
  self.gm_btns_panel = self:add_panel(gm_btns_cls, self._gm_btns_panel, GMBtnData:get_gm_btns_data())
  self._category_panels[M.panel_type.GMBtn] = self.gm_btns_panel
  self.gm_feature_btns_panel = self:add_panel(gm_btns_cls, self._gm_feature_btns_panel, GMBtnData:get_game_temp_btns_data())
  self._category_panels[M.panel_type.UnlockedFeature] = self.gm_feature_btns_panel
  self.gm_custom_btns_panel = self:add_panel(gm_btns_cls, self._gm_custom_btns_panel, GMBtnData:get_custom_btns_data())
  self._category_panels[M.panel_type.CustomGMBtn] = self.gm_custom_btns_panel
  self.gm_category_info_panel = self:add_panel(gm_category_info_panel_cls, self._gm_category_panel, GMBtnData:get_game_temp_btns_data())
  self._category_panels[M.panel_type.CategoryInfo] = self.gm_category_info_panel
  self.gm_selector_panel = self:add_panel(gm_selector_panel_cls, self._gm_selector_panel)
  self.gm_selector_panel:set_active(false)
  self:_apply_initial_panel_visibility()
  self:_setup_gm_cmd_search()
end

function M:on_enable()
  GMPro = self
  GMCommand:refresh_data()
  base.on_enable(self)
  self._is_close = false
  UIUtil.set_active(self._tip_text, false)
  EventCenter.Broadcast(EventID.luaOnGMShow, nil)
  CS.miHoYo.HYG.GM.GM.CaptureAltNum = true
  self._ui_restoring = true
  self:_setup_gm_cmd_search()
  self:refresh_gm_cmd_search(false)
  CsCoroutineManagerUtil.InvokeAfterFrames(2, function()
    if self and not_null(self.game_obj) then
      self:_apply_restored_panel_state()
      self._ui_restoring = false
    end
  end)
end

function M:on_disable()
  base.on_disable(self)
  CS.miHoYo.HYG.GM.GM.CaptureAltNum = false
  self:_save_ui_cache()
  if not UIManagerInstance._is_clearing_windows and not UIManagerInstance:is_active("UI/GMPage/GMBtnPage") then
    UIManagerInstance:open("UI/GMPage/GMBtnPage")
  end
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._back_ground_btn)
  local recent_actions = {
    ActionType.Act.Alpha1,
    ActionType.Act.Alpha2,
    ActionType.Act.Alpha3,
    ActionType.Act.Alpha4,
    ActionType.Act.Alpha5
  }
  for i, act in ipairs(recent_actions) do
    self:bind_input_and_fun(act, function()
      self:_run_recent_shortcut(i)
    end)
  end
end

function M:_run_recent_shortcut(index)
  local kb = CS.UnityEngine.InputSystem.Keyboard.current
  if kb == nil then
    return
  end
  if not kb.leftAltKey.isPressed and not kb.rightAltKey.isPressed then
    return
  end
  if self.gm_msg_panel then
    self.gm_msg_panel:run_recent(index)
  end
end

function M:_add_btn_listener()
  self:bind_callback(self._back_ground_btn, function()
    self:_on_btn_close_click()
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:show_panel(type)
  if self._category_panels[type] then
    for _, val in pairs(self._category_panels) do
      val:set_active(false)
    end
    self._category_panels[type]:set_active(true)
    self._current_panel_type = type
    gm_pro_ui_cache.panel_type = type
  end
end

function M:sync_msg_ui_cache(msg_panel)
  if msg_panel == nil then
    return
  end
  msg_panel:save_ui_cache(gm_pro_ui_cache)
end

function M:_save_ui_cache()
  if not is_null(self._gm_cmd_search_input) then
    gm_pro_ui_cache.cmd_search_text = self:get_gm_cmd_search_text()
    self._gm_cmd_search_text = gm_pro_ui_cache.cmd_search_text
  end
  gm_pro_ui_cache.panel_type = self._current_panel_type or gm_pro_ui_cache.panel_type
  gm_pro_ui_cache.category_keyword = self._current_category_keyword
  if self.gm_category_toggles_panel then
    gm_pro_ui_cache.toggle_select_index = self.gm_category_toggles_panel._cur_select or 1
  end
  if self.gm_msg_panel then
    self.gm_msg_panel:save_ui_cache(gm_pro_ui_cache)
  end
end

function M:_apply_initial_panel_visibility()
  local panel_type = self._current_panel_type or gm_pro_ui_cache.panel_type or M.panel_type.Msg
  for type, panel in pairs(self._category_panels) do
    if panel then
      panel:set_active(type == panel_type)
    end
  end
  self._current_panel_type = panel_type
end

function M:get_pending_history_filter()
  if gm_pro_ui_cache.history_search_mode ~= true then
    return ""
  end
  if string.is_valid(gm_pro_ui_cache.history_filter_text) then
    return gm_pro_ui_cache.history_filter_text
  end
  return gm_pro_ui_cache.msg_input_text or ""
end

function M:_restore_toggle_select_index(all_toggles)
  if all_toggles == nil or #all_toggles == 0 then
    return 1
  end
  local is_category_panel = false
  for _, btn in ipairs(all_toggles) do
    if btn.panel_type ~= nil or btn.category_keyword ~= nil then
      is_category_panel = true
      break
    end
  end
  if not is_category_panel then
    local cmd_key = gm_pro_ui_cache.command_select_key
    if cmd_key then
      for i, btn in ipairs(all_toggles) do
        if btn.select_key == cmd_key then
          return i
        end
      end
    end
    return 1
  end
  local panel_type = gm_pro_ui_cache.panel_type
  local keyword = gm_pro_ui_cache.category_keyword
  if panel_type == M.panel_type.CategoryInfo and string.is_valid(keyword) then
    for i, btn in ipairs(all_toggles) do
      if btn.category_keyword == keyword then
        return i
      end
    end
  end
  if panel_type then
    for i, btn in ipairs(all_toggles) do
      if btn.panel_type == panel_type then
        return i
      end
    end
  end
  local cached = gm_pro_ui_cache.toggle_select_index or 1
  if all_toggles[cached] then
    return cached
  end
  return 1
end

function M:_apply_restored_panel_state()
  local panel_type = gm_pro_ui_cache.panel_type or self._current_panel_type
  if panel_type and self._category_panels[panel_type] then
    self:show_panel(panel_type)
    if panel_type == M.panel_type.CategoryInfo and gm_pro_ui_cache.category_keyword then
      self:refresh_category_info(gm_pro_ui_cache.category_keyword, gm_pro_ui_cache.command_select_key)
    else
      self:refresh_active_panel_for_search()
    end
  end
  if self.gm_msg_panel then
    self.gm_msg_panel:restore_ui_cache(gm_pro_ui_cache)
  end
  if self.gm_category_toggles_panel and self.gm_category_toggles_panel._all_toggles then
    local idx = self:_restore_toggle_select_index(self.gm_category_toggles_panel._all_toggles)
    self.gm_category_toggles_panel._cur_select = idx
    local toggle_data = self.gm_category_toggles_panel._all_toggles[idx]
    if toggle_data and not is_null(toggle_data.toggle_cmpt) then
      toggle_data.toggle_cmpt:SetIsOnWithoutNotify(true)
    end
  end
end

function M:get_gm_cmd_search_text()
  if not is_null(self._gm_cmd_search_input) then
    return self._gm_cmd_search_input.text or ""
  end
  return self._gm_cmd_search_text or ""
end

function M:get_gm_cmd_search_text_lower()
  local text = self:get_gm_cmd_search_text()
  if string.is_valid(text) then
    return string.lower(text)
  end
  return ""
end

function M:refresh_gm_cmd_search(reset_toggle_index)
  if is_null(self._gm_cmd_search_input) then
    return
  end
  local search_lower = self:get_gm_cmd_search_text_lower()
  if self.gm_category_toggles_panel then
    self.gm_category_toggles_panel:refresh_toggle(GMBtnData:get_gm_category_toggles_data_filtered(search_lower), reset_toggle_index == true, nil, true)
  end
  self:refresh_active_panel_for_search()
end

function M:refresh_active_panel_for_search()
  local search_lower = self:get_gm_cmd_search_text_lower()
  if self._current_panel_type == M.panel_type.CategoryInfo then
    if self._current_category_keyword then
      self:refresh_category_info(self._current_category_keyword)
    end
  elseif self._current_panel_type == M.panel_type.GMBtn then
    if self.gm_btns_panel then
      self.gm_btns_panel:refresh_btns(GMBtnData:filter_btns_data(GMBtnData:get_gm_btns_data(), search_lower))
    end
  elseif self._current_panel_type == M.panel_type.UnlockedFeature then
    if self.gm_feature_btns_panel then
      self.gm_feature_btns_panel:refresh_btns(GMBtnData:filter_btns_data(GMBtnData:get_game_temp_btns_data(), search_lower))
    end
  elseif self._current_panel_type == M.panel_type.CustomGMBtn and self.gm_custom_btns_panel then
    self.gm_custom_btns_panel:refresh_btns(GMBtnData:filter_btns_data(GMBtnData:get_custom_btns_data(), search_lower))
  end
end

function M:refresh_category_info(keyword, restore_command_key)
  self._current_category_keyword = keyword
  gm_pro_ui_cache.category_keyword = keyword
  if self.gm_category_info_panel then
    self.gm_category_info_panel:refresh_category_info(keyword, restore_command_key)
  end
end

function M:set_selected_command_key(name)
  gm_pro_ui_cache.command_select_key = name
end

function M:get_selected_command_key()
  return gm_pro_ui_cache.command_select_key
end

function M:_setup_gm_cmd_search()
  if is_null(self._gm_cmd_search_input) then
    Logger.Log("[GMProPage] _gm_cmd_search_input not bound, run HYG/GM/Add GM Cmd Search Input To GMProPage")
    return
  end
  local saved = self._gm_cmd_search_text or gm_pro_ui_cache.cmd_search_text or ""
  if self._gm_cmd_search_input.SetTextWithoutNotify ~= nil then
    self._gm_cmd_search_input:SetTextWithoutNotify(saved)
  else
    self._gm_cmd_search_input.text = saved
  end
  self._gm_cmd_search_text = saved
  local placeholder = self._gm_cmd_search_input.placeholder
  if placeholder and not is_null(placeholder) then
    placeholder.text = "搜索"
  end
  self._gm_cmd_search_input.onValueChanged:RemoveAllListeners()
  self._gm_cmd_search_input.onValueChanged:AddListener(pack(self, M._on_gm_cmd_search_changed))
end

function M:_on_gm_cmd_search_changed(str)
  if self._ui_restoring then
    return
  end
  self._gm_cmd_search_text = str or ""
  gm_pro_ui_cache.cmd_search_text = self._gm_cmd_search_text
  self:refresh_gm_cmd_search(false)
end

function M:send_gm(command, exclude_history, only_send_server)
  if self.gm_msg_panel then
    self.gm_msg_panel:send_msg(command, exclude_history, only_send_server)
  end
end

function M:set_gm(gm)
  self.gm_msg_panel:set_gm_input(gm)
end

function M:show_tip(msg, time)
  if not string.is_valid(msg) then
    return
  end
  if time == nil then
    time = 1
  end
  if self._tip_text then
    UIUtil.set_active(self._tip_text, true)
    UIUtil.set_text(self._tip_text, msg)
    self._tip_text.color = ColorUtil.get_color("#FFFFFF00")
    self._tip_text:DOFade(1, 0.5):OnComplete(function()
      self._tip_text:DOFade(0, 0.5):SetDelay(time)
    end)
  end
end

function M:add_gm_shortcut(gm_str, name)
  if GMBtnData:add_shortcut(name, gm_str) then
    self.gm_msg_panel:refresh_shortcut()
  end
end

function M:del_gm_shortcut(name)
  if GMBtnData:del_shortcut(name) then
    self.gm_msg_panel:refresh_shortcut()
  end
end

function M:get_cur_input_gm_str()
  return self.gm_msg_panel:get_cur_input_str()
end

function M:show_confirm_popup(info_txt, yes_callback, yes_txt, no_txt, no_callback, show_close_btn, close_callback)
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(info_txt, yes_txt or "是", no_txt or "否", nil)
  popup:set_callbacks(yes_callback, no_callback, close_callback)
  popup:show()
  self:close_self()
end

function M:show_value_dropdown(data)
  if data then
    self.gm_selector_panel:set_extra_data(data)
    self.gm_selector_panel:set_active(true)
  end
end

function M:run_local_cmd(cmd)
  if string.is_valid(cmd) then
    self.gm_msg_panel:run_local_cmd(cmd)
  end
end

function M:on_destroy()
  self:_save_ui_cache()
  if not is_null(self._gm_cmd_search_input) then
    self._gm_cmd_search_input.onValueChanged:RemoveAllListeners()
  end
  GMCommand:remove_event()
  GMPro = nil
  base.on_destroy(self)
end

return M
