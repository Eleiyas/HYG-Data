local M = G.Class("SubPackageDownloadPage", G.UIWindow)
local base = G.UIWindow
local DL_STATE_DOWNLOADING = 0
local DL_STATE_PAUSED = 1
local DL_STATE_COMPLETE = 2
local DL_STATE_NOT_STARTED = 3
local REFRESH_INTERVAL = 0.2
local BLOCK_REASON_TEXT = {
  catalog_unavailable = "catalog 不可用（服务器未下发 / 未落盘）",
  unknown_package = "catalog 里没有这个 packageId",
  not_optional = "不是功能分包(type~=4)，不允许运行时下载/删除"
}

local function set_text(cmpt, text)
  if not_null(cmpt) then
    UIUtil.set_text(cmpt, text)
  end
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GM/SubPackageDownloadPage"
  self.config.type = EUIType.Page
  self._pkg_ids = {}
  self._cur_index = nil
  self._cur_pkg_id = 0
  self._dl_state = nil
  self._shown_pkg_id = nil
  self._suppress_dropdown = false
  self._refresh_timer = 0
  self._is_close = false
  self._progress_memo = {}
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close))
  self:bind_callback(self._btn_start, pack(self, M._on_dl_start))
  self:bind_callback(self._btn_resume, pack(self, M._on_dl_start))
  self:bind_callback(self._btn_paused, pack(self, M._on_dl_pause))
  self:bind_callback(self._btn_del, pack(self, M._on_dl_del))
  self:bind_callback(self._btn_apply, pack(self, M._on_apply_policy))
  self:bind_callback(self._dropdown, pack(self, M._on_pkg_selected))
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._refresh_timer = 0
  self._dl_state = nil
  self._shown_pkg_id = nil
  self:_set_tip("")
  self:_refresh_dropdown()
  self:_refresh_policy_text()
  self:_update_download_state()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:update(deltaTime)
  if not self.is_active then
    return
  end
  base.update(self, deltaTime)
  self._refresh_timer = self._refresh_timer + deltaTime
  if self._refresh_timer < REFRESH_INTERVAL then
    return
  end
  self._refresh_timer = 0
  self:_update_download_state()
end

function M:_refresh_dropdown()
  self._pkg_ids = {}
  local ids = CsDownloadManagerUtil.GetOptionalPackageIds()
  if not_null(ids) then
    for i = 0, ids.Count - 1 do
      table.insert(self._pkg_ids, ids[i])
    end
  end
  self._suppress_dropdown = true
  self._dropdown:ClearOptions()
  for _, id in ipairs(self._pkg_ids) do
    local item = Dropdown.OptionData()
    item.text = self:_option_text(id)
    self._dropdown.options:Add(item)
  end
  self._dropdown.value = 0
  self._dropdown:RefreshShownValue()
  self._suppress_dropdown = false
  self._cur_index = #self._pkg_ids > 0 and 0 or nil
  self._cur_pkg_id = self._pkg_ids[1] or 0
  if #self._pkg_ids == 0 then
    self:_set_tip("没有可选分包：catalog 不可用，或 catalog 里没有 type==4 的包。" .. "跑 GM『打印分包状态』看详情")
  end
end

function M:_option_text(id)
  local tag = "[未下载]"
  if CsDownloadManagerUtil.IsPackageComplete(id) then
    tag = "[已下载]"
  elseif CsDownloadManagerUtil.IsTargetDownloadingPackage(id) then
    tag = "[下载中]"
  elseif CsDownloadManagerUtil.IsPackagePaused(id) then
    tag = "[已暂停]"
  end
  local name = CsDownloadManagerUtil.GetPackageName(id)
  if string.is_valid(name) then
    return string.format("%s %s", tag, name)
  end
  return string.format("%s", tag)
end

function M:_refresh_cur_option_text()
  if is_null(self._dropdown) or self._cur_index == nil then
    return
  end
  local opt = self._dropdown.options[self._cur_index]
  if opt == nil then
    return
  end
  opt.text = self:_option_text(self._cur_pkg_id)
  self._dropdown:RefreshShownValue()
end

function M:_refresh_all_option_texts()
  if is_null(self._dropdown) then
    return
  end
  for i, id in ipairs(self._pkg_ids) do
    local opt = self._dropdown.options[i - 1]
    if opt ~= nil then
      opt.text = self:_option_text(id)
    end
  end
  self._dropdown:RefreshShownValue()
end

function M:_on_pkg_selected(index)
  if self._suppress_dropdown then
    return
  end
  self._cur_index = index
  self._cur_pkg_id = self._pkg_ids[index + 1] or 0
  self:_set_tip("")
  self:_update_download_state()
end

function M:_query_state(id)
  if id == 0 then
    return DL_STATE_NOT_STARTED
  end
  if CsDownloadManagerUtil.IsPackageComplete(id) then
    return DL_STATE_COMPLETE
  end
  if CsDownloadManagerUtil.IsTargetDownloadingPackage(id) then
    return DL_STATE_DOWNLOADING
  end
  if CsDownloadManagerUtil.IsPackagePaused(id) then
    return DL_STATE_PAUSED
  end
  return DL_STATE_NOT_STARTED
end

function M:_update_download_state()
  local id = self._cur_pkg_id
  local state = self:_query_state(id)
  local first_render = self._dl_state == nil
  local changed = first_render or state ~= self._dl_state or id ~= self._shown_pkg_id
  if changed then
    self._dl_state = state
    self._shown_pkg_id = id
    if not_null(self._dl_state_group) then
      self._dl_state_group:SetState(state)
    end
    self:_refresh_pkg_info()
    if state == DL_STATE_COMPLETE and not first_render then
      self:_refresh_all_option_texts()
    else
      self:_refresh_cur_option_text()
    end
  end
  if state == DL_STATE_DOWNLOADING then
    self:_refresh_progress_downloading(id)
  elseif changed then
    self:_refresh_progress_static(id, state)
  end
end

function M:_refresh_progress_downloading(id)
  local p = CsDownloadManagerUtil.GetCurrentProgress()
  local d = CsDownloadManagerUtil.GetCurrentDownloadedSize()
  local t = CsDownloadManagerUtil.GetCurrentTotalSize()
  self._progress_memo[id] = {
    p = p,
    d = d,
    t = t
  }
  if not_null(self._slider_progress) then
    self._slider_progress.value = p
  end
  set_text(self._txt_info, string.format("%s  %s / %s (%d%%)", CsDownloadManagerUtil.GetCurrentDownloadStepName(), self:_format_size(d), self:_format_size(t), math.floor(p * 100)))
  set_text(self._txt_speed, self:_format_speed(CsDownloadManagerUtil.GetCurrentDownloadSpeed()))
end

function M:_refresh_progress_static(id, state)
  local p, d, t = 0, 0, 0
  if state == DL_STATE_COMPLETE then
    t = CsDownloadManagerUtil.GetPackageTotalSize(id)
    d = t
    p = 1
    self._progress_memo[id] = nil
  elseif state == DL_STATE_PAUSED then
    local memo = self._progress_memo[id]
    if memo ~= nil then
      p, d, t = memo.p, memo.d, memo.t
    else
      t = CsDownloadManagerUtil.GetPackageTotalSize(id)
    end
  else
    self._progress_memo[id] = nil
    t = CsDownloadManagerUtil.GetPackageTotalSize(id)
  end
  if not_null(self._slider_progress) then
    self._slider_progress.value = p
  end
  if 0 < t then
    set_text(self._txt_info, string.format("%s / %s (%d%%)", self:_format_size(d), self:_format_size(t), math.floor(p * 100)))
  else
    set_text(self._txt_info, "")
  end
  set_text(self._txt_speed, "")
end

function M:_refresh_pkg_info()
  local id = self._cur_pkg_id
  if id == 0 then
    set_text(self._txt_pkg_info, "未选择分包")
    return
  end
  local extra = ""
  local reason = CsDownloadManagerUtil.GetPackageBlockReason(id)
  if string.is_valid(reason) then
    extra = "  ⚠ " .. (BLOCK_REASON_TEXT[reason] or reason)
  elseif self._dl_state == DL_STATE_PAUSED then
    extra = "  （盘上有未完成分片，点『继续』续传）"
  end
  local name = CsDownloadManagerUtil.GetPackageName(id)
  set_text(self._txt_pkg_info, string.format("id=%d  %s  资源大小=%s%s", id, string.is_valid(name) and name or "(无名)", self:_format_size(CsDownloadManagerUtil.GetPackageTotalSize(id)), extra))
end

function M:_on_dl_start()
  local id = self._cur_pkg_id
  if id == 0 then
    self:_set_tip("请先选一个分包")
    return
  end
  local reason = CsDownloadManagerUtil.GetPackageBlockReason(id)
  if string.is_valid(reason) then
    self:_set_tip(BLOCK_REASON_TEXT[reason] or reason)
    return
  end
  if CsDownloadManagerUtil.IsPackageDownloading() and CsDownloadManagerUtil.GetDownloadingPackageId() ~= id then
    self:_set_tip(string.format("分包 %d 正在下载，请先暂停或取消它", CsDownloadManagerUtil.GetDownloadingPackageId()))
    return
  end
  if CsDownloadManagerUtil.StartPackageDownloadSimple(id) then
    self:_set_tip("")
  else
    self:_set_tip("启动失败，搜 Editor.log 的 [Package] 看原因")
  end
  self:_update_download_state()
end

function M:_on_dl_pause()
  if self._dl_state ~= DL_STATE_DOWNLOADING then
    return
  end
  CsDownloadManagerUtil.PausePackageDownload()
  self:_set_tip("已暂停（分片保留，点『继续』续传）")
  self:_update_download_state()
end

function M:_on_dl_del()
  local id = self._cur_pkg_id
  if id == 0 then
    return
  end
  if CsDownloadManagerUtil.DeletePackage(id) then
    self:_set_tip("删除成功，分包中已下载文件被删除")
  else
    self:_set_tip("删除失败：被其他已安装分包依赖，或 catalog 不可用。见日志 [Package]")
  end
  self._progress_memo[id] = nil
  self:_update_download_state()
end

function M:_on_apply_policy()
  local concurrent = math.floor(tonumber(self._input_concurrent.text) or 6)
  local bandwidth = math.floor(tonumber(self._input_bandwidth.text) or 0)
  CsDownloadManagerUtil.SetDownloadPolicy(concurrent, bandwidth)
  self:_refresh_policy_text()
  self:_set_tip("策略已应用（并发夹在 1~6；只对 Sophon SDK 下载生效）")
end

function M:_refresh_policy_text()
  local c = CsDownloadManagerUtil.GetDownloadPolicyConcurrentTasks()
  local b = CsDownloadManagerUtil.GetDownloadPolicyBandwidthKBps()
  set_text(self._txt_policy, string.format("当前生效：并发=%d  限速=%s", c, 0 < b and b .. "KB/s" or "不限速"))
  self._input_concurrent:SetTextWithoutNotify(tostring(c))
  self._input_bandwidth:SetTextWithoutNotify(tostring(b))
end

function M:_on_btn_close()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:_set_tip(text)
  set_text(self._txt_tip, text or "")
end

function M:_format_size(size)
  size = math.max(0, size or 0)
  if size < 1024 then
    return size .. "B"
  elseif size < 1048576 then
    return string.format("%.1fKB", size / 1024)
  elseif size < 1073741824 then
    return string.format("%.1fMB", size / 1048576)
  end
  return string.format("%.2fGB", size / 1073741824)
end

function M:_format_speed(bytes_per_sec)
  bytes_per_sec = math.max(0, bytes_per_sec or 0)
  if bytes_per_sec < 1048576 then
    return string.format("%.1fKB/s", bytes_per_sec / 1024)
  end
  return string.format("%.2fMB/s", bytes_per_sec / 1048576)
end

return M
