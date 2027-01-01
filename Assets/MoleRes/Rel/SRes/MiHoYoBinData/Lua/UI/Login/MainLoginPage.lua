local M = G.Class("MainLoginPage", G.UIWindow)
local base = G.UIWindow
local logo_panel_cls = "UI/Login/LogoPanel"
local server_select_cls = "UI/Login/ServerSelectPanel"
local download_panel_cls = "UI/Login/DownloadPanel"
local uid_input_class = "UI/GMPage/GMUIDInput"
local PRE_DL_STATE_READY = 0
local PRE_DL_STATE_DOWNLOADING = 1
local PRE_DL_STATE_PAUSED = 2
local PRE_DL_STATE_COMPLETE = 3
local PRE_DL_TIPS_READY = "Pre_Download_Tips_06"
local PRE_DL_TIPS_DOWNLOADING = "Pre_Download_Tips_07"
local PRE_DL_TIPS_PAUSED = "Pre_Download_Tips_08"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Login/LoginPage"
  self.config.type = EUIType.Page
  self._game_config = CsGameManagerUtil.gameConfig
  self._is_cn = self._game_config:IsCN()
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._logo_panel = self:add_panel(logo_panel_cls, self._obj_logo_panel)
  self._select_panel = self:add_panel(server_select_cls, self._obj_select_panel, self:get_extra_data())
  self._download_panel = self:add_panel(download_panel_cls, self._obj_download_panel)
  if ApplicationUtil.IsEnableGM() and ApplicationUtil.IsDebugMode() then
    self._uid_input_panel = self:add_panel_async(uid_input_class, nil, self._select_panel.trans)
    self._uid_input_panel:change_state(EUIState.Show)
  end
  self:_init_predownload_btn()
end

function M:on_enable()
  base.on_enable(self)
  local on_enable_cb = self:get_extra_data().onEnable
  if on_enable_cb ~= nil then
    on_enable_cb()
  end
  self:change_panel(self:get_extra_data().type)
  CsUIUtil.SetResolutionHeight(880)
  self:_check_ineligible_device()
  self:_settle_predownload_tips()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.luaShowMainLoginPage, pack(self, M._on_show))
  self:add_evt_listener(EventID.OnResDownloadFinished, function()
    self._select_panel:refresh_version()
  end)
  self:add_evt_listener(EventID.onBgSecondDispatchComplete, pack(self, M._on_bg_dispatch_complete))
  self:add_evt_listener(EventID.onUpdateDownloadingUI, pack(self, M._on_predownload_progress))
  self:add_evt_listener(EventID.OnEmergencySwitchStateChanged, pack(self, M._on_emergency_switch_changed))
  self:add_evt_listener(EventID.RefreshAnnoRedPoint, pack(self, M._refresh_anno_red_point))
end

function M:on_destroy()
  if not is_null(CsMiHoYoSDKManagerUtil) then
    CsMiHoYoSDKManagerUtil.ClearCallback()
  end
  base.on_destroy(self)
end

function M:_on_show(args)
  self:set_extra_data(args)
  local on_enable_cb = self:get_extra_data().onEnable
  if on_enable_cb ~= nil then
    on_enable_cb()
  end
  self:change_panel(self:get_extra_data().type)
end

function M:change_panel(login_type)
  self._logo_panel:set_active(login_type == MainLoginType.Logo)
  UIUtil.set_active(self._obj_waitting_panel, login_type ~= MainLoginType.Logo)
  self._select_panel:set_active(login_type == MainLoginType.ServerSelect)
  self._download_panel:set_active(login_type == MainLoginType.Download)
  self:refresh_btns(login_type)
  self._cur_login_type = login_type
  if login_type == MainLoginType.Download and not self._download_panel:is_complete() and not CsDownloadManagerUtil.IsInGamePreDownloadEnabled() and CsDownloadManagerUtil.IsPreDownloading() then
    CsDownloadManagerUtil.PausePreDownloadWithReason(PreDownloadReportEnum.pause_reason.preempted)
    self:on_predownload_paused()
  end
  self:_refresh_predownload_btn_visibility(login_type)
  if login_type == MainLoginType.Logo then
    self._logo_panel:show_logo(function()
      self:change_panel(MainLoginType.Waitting)
    end)
  elseif login_type == MainLoginType.ServerSelect then
    self._select_panel:set_extra_data(self:get_extra_data())
    self._select_panel:refresh()
    self._download_panel:reset_complete()
    self:_resume_suspended_predownload()
    self:_refresh_predownload_btn()
  elseif login_type == MainLoginType.Download and self._download_panel:is_complete() then
    self:on_download_finish()
  end
end

function M:refresh_btns(login_type)
  local show_logout = CsMiHoYoSDKManagerUtil.isLoginSuccess and CsGameManagerUtil.useSDKLogin
  local show_age_limited = self._is_cn and (login_type == MainLoginType.Waitting or login_type == MainLoginType.ServerSelect)
  UIUtil.set_active(self._btn_logout, show_logout and login_type == MainLoginType.ServerSelect)
  self:_set_announcement_btn_active(show_logout and login_type == MainLoginType.ServerSelect)
  UIUtil.set_active(self._btn_scan, login_type == MainLoginType.ServerSelect and CsMiHoYoSDKManagerUtil.SDKHasScanFunc() and CsGameManagerUtil.useSDKLogin)
  UIUtil.set_active(self._btn_resourcedetection, login_type == MainLoginType.ServerSelect)
  UIUtil.set_active(self._btn_setting, login_type == MainLoginType.ServerSelect)
  UIUtil.set_active(self._btn_exit, login_type == MainLoginType.ServerSelect)
  UIUtil.set_active(self._btn_age_limited, show_age_limited)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_exit, pack(self, M._on_press_exit))
  self:bind_callback(self._btn_logout, pack(self, M._on_press_logout))
  self:bind_callback(self._btn_age_limited, pack(self, M._press_cadpa))
  self:bind_callback(self._btn_announcement, pack(self, M.on_press_anno))
  self:bind_callback(self._btn_setting, pack(self, M._on_click_setting))
  self:bind_callback(self._btn_resourcedetection, pack(self, M._on_press_res_fix))
  self:bind_callback(self._btn_scan, pack(self, M._on_press_scan))
end

function M:_check_ineligible_device()
  local graphics_module = CsSettingManagerUtil.graphics
  if is_null(graphics_module) then
    return
  end
  local graphics_setting_data = graphics_module.Data
  if is_null(graphics_setting_data) then
    return
  end
  if not graphics_setting_data:CheckIneligibleDevice() then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_style(ConfirmPopupStyle.ForcedPopup)
  popup:set_texts(UIUtil.get_text_by_id("MainLoginPage_Ineligible_Device"), UIUtil.get_text_by_id("Common_Accept"), nil, nil)
  popup:set_callbacks(function()
    ApplicationUtil.QuitGame()
  end)
  popup:show()
end

function M:_on_press_exit()
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("MainLoginPage_TipExit"), UIUtil.get_text_by_id("Common_Accept"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    ApplicationUtil.QuitGame()
  end)
  popup:show()
end

function M:_on_press_logout()
  if CsMiHoYoSDKManagerUtil then
    CsMiHoYoSDKManagerUtil.SDKLogout(pack(self, M._on_logout))
  end
end

function M:_press_cadpa()
  UIManagerInstance:open("UI/Login/CADPAInfoDialog")
end

function M:_set_announcement_btn_active(base_visible)
  self._announce_btn_base_visible = base_visible
  UIUtil.set_active(self._btn_announcement, base_visible and not CsMiHoYoSDKManagerUtil.IsAnnouncementEntryHidden())
  self:_refresh_anno_red_point()
end

function M:_refresh_anno_red_point()
  local has_red_point = CsMiHoYoSDKManagerUtil.isAnnoRedPoint or CsMiHoYoSDKManagerUtil.isAnnoImportantRedPoint
  self._red_dot_anno:ShowRedPoint(has_red_point and RedPointType.NewRp or RedPointType.None)
end

function M:_on_emergency_switch_changed(_)
  if self._announce_btn_base_visible == nil then
    return
  end
  self:_set_announcement_btn_active(self._announce_btn_base_visible)
end

function M:on_press_anno()
  CsMiHoYoSDKManagerUtil.ShowAnnouncement(true)
end

function M:_on_press_scan()
  CsMiHoYoSDKManagerUtil.SDKScanCode("")
end

function M:_on_click_setting()
  UIManagerInstance:open("UI/Setting/SettingPage", {is_login_page = true})
end

function M:_on_press_res_fix()
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Download_Clear_Version_File"), UIUtil.get_text_by_id("Common_Accept"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    CsUIUtil.ClearDownloadVersionFile()
    local popup2 = UIUtil.get_confirm_popup()
    popup2:set_texts(UIUtil.get_text_by_id("Download_Reenter_Game"), UIUtil.get_text_by_id("Common_Accept"))
    popup2:set_style(ConfirmPopupStyle.ForcedPopup)
    popup2:show()
    if self:get_extra_data().type == MainLoginType.Download then
      CsNetManagerUtil.ClearSelection()
      CsNetManagerUtil.RestartProcess()
    end
  end)
  popup:show()
end

function M:_on_logout(msg)
  Logger.Log(msg)
  local response = JSON.Parse(msg)
  local ret = response:GetValueOrDefault("ret", nil).AsInt
  if response and MHYSDKC.Code.SUCCESS == ret then
    CsMiHoYoSDKManagerUtil.isLoginSuccess = false
    CsNetManagerUtil.ClearSelection()
    CsNetManagerUtil.RestartProcess()
  end
end

function M:on_download_finish()
  local show_logout = CsMiHoYoSDKManagerUtil.isLoginSuccess and CsGameManagerUtil.useSDKLogin
  self:_set_announcement_btn_active(show_logout)
  UIUtil.set_active(self._btn_logout, show_logout)
  UIUtil.set_active(self._btn_setting, true)
  UIUtil.set_active(self._btn_exit, true)
  UIUtil.set_active(self._btn_resourcedetection, true)
  UIUtil.set_active(self._btn_age_limited, self._is_cn)
  UIUtil.set_active(self._btn_scan, CsMiHoYoSDKManagerUtil.SDKHasScanFunc())
  self:_refresh_predownload_btn()
end

function M:on_click_enter_game()
  UIUtil.set_active(self._btn_age_limited, false)
end

function M:_init_predownload_btn()
  if is_null(self._item_btn_download) then
    return
  end
  self._predownload_state_group = UIUtil.find_ui_state_group(self._item_btn_download.transform, "state_group")
  self:bind_callback(self._item_btn_download, pack(self, M._on_click_predownload))
  if not_null(self._obj_predownload_tips) then
    self._predownload_tips_anim = self._obj_predownload_tips:GetComponent(typeof(Animation))
    if not_null(self._predownload_tips_anim) then
      self._predownload_tips_anim.playAutomatically = false
    end
  end
  self._predownload_downloading = false
  self:_set_predownload_progress(nil)
  self:_set_predownload_state(PRE_DL_STATE_READY, PRE_DL_TIPS_READY)
  UIUtil.set_active(self._item_btn_download, false)
  self._predownload_tips_shown_key = nil
end

function M:_get_predownload_tips_key()
  if self._predownload_tips_text_id == nil or is_null(self._predownload_state_group) then
    return nil
  end
  return tostring(self._predownload_state_group.CurState) .. "|" .. self._predownload_tips_text_id
end

function M:_settle_predownload_tips()
  if is_null(self._obj_predownload_tips) or not self._obj_predownload_tips.activeInHierarchy then
    return
  end
  local key = self:_get_predownload_tips_key()
  if key == nil then
    return
  end
  if key ~= self._predownload_tips_shown_key then
    self._predownload_tips_shown_key = key
    self:_play_predownload_tips()
    return
  end
  local anim = self._predownload_tips_anim
  if is_null(anim) or anim.isPlaying then
    return
  end
  local clip = anim.clip
  if is_null(clip) then
    return
  end
  local sample_time = clip.length
  if 0 < sample_time then
    sample_time = sample_time - 1.0E-4
  end
  clip:SampleAnimation(self._obj_predownload_tips, sample_time)
end

function M:_play_predownload_tips()
  local anim = self._predownload_tips_anim
  if is_null(anim) then
    return
  end
  anim:Stop()
  anim:Play()
end

function M:_set_predownload_progress(process)
  if is_null(self._txt_predownload) then
    return
  end
  if process == nil then
    UIUtil.set_text(self._txt_predownload, "")
    return
  end
  local percent = math.floor(math.max(0, math.min(1, process)) * 100)
  UIUtil.set_text(self._txt_predownload, percent .. "%")
end

function M:_set_predownload_state(state, tips_text_id)
  if is_null(self._predownload_state_group) then
    return
  end
  local state_changed = self._predownload_state_group.CurState ~= state or self._predownload_tips_text_id ~= tips_text_id
  self._predownload_state_group:SetState(state)
  self._predownload_tips_text_id = tips_text_id
  if not_null(self._txt_predownload_state) then
    if tips_text_id then
      UIUtil.set_text_by_id(self._txt_predownload_state, tips_text_id)
    else
      UIUtil.set_text(self._txt_predownload_state, "")
    end
  end
  if not_null(self._obj_predownload_tips) then
    if not tips_text_id then
      UIUtil.set_active(self._obj_predownload_tips, false)
    elseif state_changed then
      UIUtil.set_active(self._obj_predownload_tips, true)
      if self._obj_predownload_tips.activeInHierarchy then
        self._predownload_tips_shown_key = self:_get_predownload_tips_key()
        self:_play_predownload_tips()
      end
    end
  end
end

function M:_format_download_size(size)
  if size < 1024 then
    return size .. "B"
  elseif size < 1048576 then
    return string.format("%.1fKB", size / 1024)
  elseif size < 1073741824 then
    return string.format("%.1fMB", size / 1048576)
  end
  return string.format("%.2fGB", size / 1073741824)
end

function M:_on_bg_dispatch_complete()
  self:_refresh_predownload_btn()
end

function M:_refresh_predownload_btn()
  if is_null(self._item_btn_download) then
    return
  end
  local has_info = CsDownloadManagerUtil.HasPreDownloadInfo()
  if has_info and not_null(self._predownload_state_group) then
    local is_complete = CsDownloadManagerUtil.IsPreDownloadComplete()
    local is_suspended = CsDownloadManagerUtil.IsPreDownloadSuspended()
    self._predownload_downloading = CsDownloadManagerUtil.IsPreDownloading() or is_suspended
    local is_paused = not is_suspended and CsDownloadManagerUtil.IsPreDownloadPaused()
    if is_complete then
      self:_set_predownload_state(PRE_DL_STATE_COMPLETE, nil)
    elseif is_suspended then
      self:_set_predownload_state(PRE_DL_STATE_DOWNLOADING, PRE_DL_TIPS_DOWNLOADING)
    elseif is_paused then
      self:_set_predownload_state(PRE_DL_STATE_PAUSED, PRE_DL_TIPS_PAUSED)
    elseif self._predownload_downloading and self._predownload_state_group.CurState == PRE_DL_STATE_DOWNLOADING then
      self:_set_predownload_state(PRE_DL_STATE_DOWNLOADING, PRE_DL_TIPS_DOWNLOADING)
    elseif self._predownload_downloading and self._predownload_state_group.CurState == PRE_DL_STATE_PAUSED then
      self:_set_predownload_state(PRE_DL_STATE_PAUSED, PRE_DL_TIPS_PAUSED)
    else
      self:_set_predownload_state(PRE_DL_STATE_READY, PRE_DL_TIPS_READY)
    end
    if is_complete then
      self:_set_predownload_progress(1)
    elseif self._predownload_downloading or is_paused then
      self:_set_predownload_progress(CsDownloadManagerUtil.GetPreDownloadProgress())
    else
      self:_set_predownload_progress(nil)
    end
  end
  self:_refresh_predownload_btn_visibility(self._cur_login_type)
end

function M:_resume_suspended_predownload()
  if not CsDownloadManagerUtil.IsPreDownloadSuspended() then
    return
  end
  if not CsDownloadManagerUtil.ResumeSuspendedPreDownload() then
    return
  end
  self._predownload_downloading = true
  self:_set_predownload_state(PRE_DL_STATE_DOWNLOADING, PRE_DL_TIPS_DOWNLOADING)
end

function M:_refresh_predownload_btn_visibility(login_type)
  if is_null(self._item_btn_download) then
    return
  end
  local visible = false
  if CsDownloadManagerUtil.HasPreDownloadInfo() then
    if login_type == MainLoginType.ServerSelect then
      visible = true
    elseif login_type == MainLoginType.Download then
      visible = self._download_panel ~= nil and self._download_panel:is_complete()
    end
  end
  UIUtil.set_active(self._item_btn_download, visible)
  if visible then
    self:_settle_predownload_tips()
    CsDownloadManagerUtil.ReportPreDownloadEntryExpose(PreDownloadReportEnum.entry_source.login)
  end
end

function M:_on_click_predownload()
  if not CsDownloadManagerUtil.HasPreDownloadInfo() then
    self:_refresh_predownload_btn()
    return
  end
  if is_null(self._predownload_state_group) then
    return
  end
  local cur = self._predownload_state_group.CurState
  if cur == PRE_DL_STATE_READY then
    if not CsDownloadManagerUtil.TryStartPreDownloadFrom(PreDownloadReportEnum.entry_source.login) then
      return
    end
    self._predownload_downloading = true
    self:_set_predownload_progress(CsDownloadManagerUtil.GetPreDownloadProgress())
  elseif cur == PRE_DL_STATE_DOWNLOADING then
    CsDownloadManagerUtil.PausePreDownloadWithReason(PreDownloadReportEnum.pause_reason.manual)
    self:on_predownload_paused()
  elseif cur == PRE_DL_STATE_PAUSED then
    if not CsDownloadManagerUtil.TryStartPreDownloadFrom(PreDownloadReportEnum.entry_source.login) then
      return
    end
    self._predownload_downloading = true
    self:_set_predownload_progress(CsDownloadManagerUtil.GetPreDownloadProgress())
  end
end

function M:_on_predownload_progress(msg)
  if not msg or not msg.isPreDownload then
    return
  end
  if not CsDownloadManagerUtil.HasPreDownloadInfo() then
    self:_refresh_predownload_btn()
    return
  end
  if msg.awaitingConfirmation then
    if self._predownload_confirm_popup_open then
      return
    end
    self._predownload_confirm_popup_open = true
    self:_set_predownload_progress(self:_get_predownload_msg_progress(msg))
    local pending_size = math.max(0, msg.totalSize - msg.downloadedSize)
    local total_size = self:_format_download_size(pending_size)
    local popup = UIUtil.get_confirm_popup()
    popup:set_style(ConfirmPopupStyle.NormalWithoutClose)
    popup:set_texts(string.format(UIUtil.get_text_by_id("Download_Size_Confirm"), total_size), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
    popup:set_callbacks(function()
      self._predownload_confirm_popup_open = false
      CsDownloadManagerUtil.ConfirmPreDownload()
    end, function()
      self._predownload_confirm_popup_open = false
      CsDownloadManagerUtil.CancelPreDownload(PreDownloadReportEnum.cancel_reason.confirm_refused)
      self:_refresh_predownload_btn()
    end, function()
      self._predownload_confirm_popup_open = false
    end)
    popup:show()
    return
  end
  if msg.failed then
    local text_key = msg.failedTextKey
    if not string.is_valid(text_key) then
      text_key = "Download_Failed_Tip"
    end
    UIUtil.show_tips(UIUtil.get_text_by_id(text_key))
    self:on_predownload_paused()
    self:_set_predownload_progress(self:_get_predownload_msg_progress(msg))
    return
  end
  if msg.allComplete then
    if not CsDownloadManagerUtil.IsPreDownloadComplete() then
      self:on_predownload_cancelled()
      return
    end
    self:_set_predownload_state(PRE_DL_STATE_COMPLETE, nil)
    self._predownload_downloading = false
    self:_set_predownload_progress(1)
    return
  end
  if msg.isDownloadingFiles and self._predownload_state_group.CurState ~= PRE_DL_STATE_DOWNLOADING then
    self._predownload_downloading = true
    self:_set_predownload_state(PRE_DL_STATE_DOWNLOADING, PRE_DL_TIPS_DOWNLOADING)
  end
  if not self._predownload_downloading and not CsDownloadManagerUtil.IsPreDownloading() then
    return
  end
  self:_set_predownload_progress(self:_get_predownload_msg_progress(msg))
end

function M:_get_predownload_msg_progress(msg)
  if msg.totalSize and msg.totalSize > 0 then
    return msg.process
  end
  return CsDownloadManagerUtil.GetPreDownloadProgress()
end

function M:on_predownload_cancelled()
  self._predownload_downloading = false
  self:_set_predownload_progress(nil)
  if not_null(self._predownload_state_group) then
    self:_set_predownload_state(PRE_DL_STATE_READY, PRE_DL_TIPS_READY)
  end
end

function M:on_predownload_paused()
  self._predownload_downloading = false
  self:_set_predownload_progress(CsDownloadManagerUtil.GetPreDownloadProgress())
  if not_null(self._predownload_state_group) then
    self:_set_predownload_state(PRE_DL_STATE_PAUSED, PRE_DL_TIPS_PAUSED)
  end
end

return M
