local M = G.Class("ServerSelectPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_enter_game, pack(self, M.on_login))
  self:bind_callback(self._btn_background, pack(self, M.on_login))
  self.game_config = CsGameManagerUtil.gameConfig
  UIUtil.set_text(self._txt_info, self:_get_version_info())
end

function M:_reset_panel_layout(panel)
  panel.trans:SetParent(self.trans)
  panel.trans:SetLocalPosition(0, 0, 0)
  panel.trans:SetLocalScale(1, 1, 1)
  panel.rect_trans:SetOffsetMax(0, 0)
  panel.rect_trans:SetOffsetMin(0, 0)
end

function M:on_login()
  if self.server_list == nil or #self.server_list == 0 then
    return
  end
  local current = self.server_list[self._dp_servers.value + 1]
  local keep_predownload = CsDownloadManagerUtil.IsInGamePreDownloadEnabled()
  
  local function enter_game()
    if not keep_predownload and CsDownloadManagerUtil.IsPreDownloading() then
      CsDownloadManagerUtil.PausePreDownloadWithReason(PreDownloadReportEnum.pause_reason.enter_game)
      if self.holder then
        self.holder:on_predownload_paused()
      end
    end
    CsNetManagerUtil.SelectServer(current)
    self:_do_login()
  end
  
  if not keep_predownload and CsDownloadManagerUtil.IsPreDownloading() then
    local popup = UIUtil.get_confirm_popup()
    popup:set_style(ConfirmPopupStyle.NormalWithoutClose)
    popup:set_texts(UIUtil.get_text_by_id("Pre_Download_Tips_01"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
    popup:set_callbacks(enter_game, nil)
    popup:show()
  else
    enter_game()
  end
end

function M:_do_login()
  if self.action then
    if self.holder._uid_input_panel then
      local uid = self.holder._uid_input_panel:get_uid()
      self.action(uid)
    else
      self.action(0)
    end
  end
end

function M:refresh()
  if not is_null(self._extra_data) then
    self.action = self._extra_data.onChoicePress
  end
  self:_init_server_list()
  UIUtil.set_active(self._dp_servers, true)
  UIUtil.set_active(self._btn_enter_game, true)
  InputManagerIns:unlock_input(input_lock_from.Common)
  if self.holder and self.holder._uid_input_panel then
    self.holder._uid_input_panel:_try_init_server_filter()
  end
end

function M:_init_server_list()
  self._dp_servers:ClearOptions()
  self.server_list = list_to_table(CsNetManagerUtil.GetAllAddress())
  if self:_should_sort_by_dispatch_rtt() then
    self:_sort_server_list_by_dispatch_rtt()
  end
  for i = 1, #self.server_list do
    self:_add_drop_item(self._dp_servers, tostring(self.server_list[i].title))
  end
  local restore_index = self:_find_server_index(self._selected_server_name)
  if restore_index ~= nil then
    self._dp_servers:SetValueWithoutNotify(restore_index - 1)
  end
  self._dp_servers:RefreshShownValue()
  self:bind_callback(self._dp_servers, pack(self, M._on_select))
  self._dp_servers.onShowHide:AddListener(pack(self, M._on_dropdown_show_hide))
  self:_update_arrow(false)
  self:_on_select()
end

function M:_should_sort_by_dispatch_rtt()
  return not self.game_config:IsCN() and not CsNetManagerUtil.HasServerSelectHistory() and #self.server_list > 1
end

function M:_sort_server_list_by_dispatch_rtt()
  local sortable_list = {}
  for i = 1, #self.server_list do
    sortable_list[i] = {
      server = self.server_list[i],
      original_index = i
    }
  end
  table.sort(sortable_list, function(left, right)
    if left.server.pingRtt == right.server.pingRtt then
      return left.original_index < right.original_index
    end
    return left.server.pingRtt < right.server.pingRtt
  end)
  for i = 1, #sortable_list do
    self.server_list[i] = sortable_list[i].server
  end
  local selected = self.server_list[1]
  Logger.Log(string.format("[ServerSelectPanel] first oversea install selects dispatch RTT server=%s rtt=%dms total=%d", tostring(selected.name), selected.pingRtt, #self.server_list))
end

function M:_get_server_key(server)
  return server.name or tostring(server.title)
end

function M:_find_server_index(server_key)
  if server_key == nil then
    return nil
  end
  for i = 1, #self.server_list do
    if self:_get_server_key(self.server_list[i]) == server_key then
      return i
    end
  end
  return nil
end

function M:_on_dropdown_show_hide(is_active)
  self:_update_arrow(is_active)
end

function M:_on_select(index)
  local current = self.server_list[self._dp_servers.value + 1]
  if current == nil then
    return
  end
  local server_name = self:_get_server_key(current)
  local is_server_changed = index ~= nil and self._selected_server_name ~= nil and self._selected_server_name ~= server_name
  if is_server_changed and CsDownloadManagerUtil.IsPreDownloading() then
    CsDownloadManagerUtil.CancelPreDownload(PreDownloadReportEnum.cancel_reason.switch_server)
    if self.holder then
      self.holder:on_predownload_cancelled()
    end
    UIUtil.show_tips(UIUtil.get_text_by_id("Pre_Download_Tips_02"))
  end
  self._selected_server_name = server_name
  CsNetManagerUtil.SelectServer(current)
  CsNetManagerUtil.RequestSecondDispatchInBackground()
  if current.name then
    if self.holder and self.holder._uid_input_panel then
      CsLocalSaveDataUtil.SetString(LocalSaveID.GMServerName, current.name)
    end
    CsMiHoYoSDKManagerUtil.SetServerId(current.name)
  end
end

function M:_add_drop_item(drop_down, item)
  local drop_item = Dropdown.OptionData()
  drop_item.text = item
  drop_down.options:Add(drop_item)
end

function M:_update_arrow(is_active)
  UIUtil.set_active(self._trans_arrow_up, is_active)
  UIUtil.set_active(self._trans_arrow_down, not is_active)
end

function M:_get_version_info()
  local version_info = ""
  local game_config = self.game_config
  if self.game_config.channelName == "Release" then
    version_info = string.format("%s_R%s_S%s_D%s", game_config.version, game_config:GetResourceReversion(), game_config:GetSilenceDataReversion(), game_config:GetDataReversion())
  else
    version_info = string.format("%s_R%s_S%s_D%s_CL%s", game_config.version, game_config:GetResourceReversion(), game_config:GetSilenceDataReversion(), game_config:GetDataReversion(), game_config.changeList)
  end
  return version_info
end

function M:refresh_version()
  UIUtil.set_text(self._txt_info, self:_get_version_info())
end

function M:on_destroy()
  base.on_destroy(self)
  self._dp_servers.onShowHide:RemoveAllListeners()
end

return M
