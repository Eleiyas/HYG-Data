local M = G.Class("PasserbyRecvSignalRecordInfo", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Passerby/PasserbyRecvSignalRecordInfo"
  self.config.type = EUIType.Info
  self.config.handle_input = true
  self._infos = nil
  self._items = nil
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
  self:add_evt_listener(EventID.OnPasserByAddRecvSignalRecordNotify, function(info)
    table.insert(self._infos, 1, info)
    self:_refresh_ui()
  end)
  self:add_evt_listener(EventID.OnPasserByDelRecvSignalRecordNotify, function()
    self:_refresh()
  end)
  self:add_evt_listener(EventID.OnPasserByPlayerInfoNotify, function()
    self:_refresh_ui()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
end

function M:_on_btn_send_all_click()
  if social_module:try_block_friend_request_with_tip() then
    return
  end
  local num = CsSocialModuleUtil.GetSignalCountSendLeft()
  local is_show_tips = false
  for _, info in ipairs(self._infos) do
    if not CsSocialModuleUtil.IsInDailySignal(info.TargetUid) then
      if num <= 0 then
        is_show_tips = true
        break
      end
      num = num - 1
      CsSocialModuleUtil.PasserBySendSignalReq(info.TargetUid)
    end
  end
  if is_show_tips then
    UIUtil.show_tips_by_text_id("PASSER_BY_INSUFFICIENT_STARLIGHT_RETURN")
  end
end

function M:_refresh()
  self:_refresh_data()
  self:_refresh_ui()
  CsSocialModuleUtil.MarkAllRecvSignalRecordAsRead()
  lua_event_module:send_event(lua_event_module.event_type.refresh_passerby_recv_signal_record_red)
end

function M:_refresh_data()
  self._infos = list_to_table(CsSocialModuleUtil.GetAllPasserByRecvSignalRecord())
  table.sort(self._infos, function(a, b)
    if a.LastRecvTime ~= b.LastRecvTime then
      return a.LastRecvTime > b.LastRecvTime
    end
    return a.TargetUid > b.TargetUid
  end)
end

function M:_refresh_ui()
  UIUtil.set_text(self._txt_num, CsSocialModuleUtil.GetSignalCountSendLeft())
  if #self._infos > 0 then
    self._ui_state_group_empty:SetState(1)
  else
    self._ui_state_group_empty:SetState(0)
    return
  end
  if self._items == nil then
    self._items = {}
  end
  local max_num = math.max(#self._infos, #self._items)
  for i = 1, max_num do
    local cls = self._items[i]
    local info = self._infos[i]
    if cls == nil then
      local trans = self._trans_item_parent:AddChildFromPrefab(self._passerbyrecvsignalrecorditem)
      cls = self:add_panel("UI/Passerby/PasserbyRecvSignalRecordItem", trans)
      self._items[i] = cls
    end
    cls:set_active(not is_null(info))
    if not is_null(info) then
      cls:refresh(info)
    end
  end
end

return M
