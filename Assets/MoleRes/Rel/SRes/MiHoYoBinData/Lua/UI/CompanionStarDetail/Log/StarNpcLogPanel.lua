local M = G.Class("StarNpcLogPanel", G.StarPanelBase)
local base = G.StarPanelBase
local log_group_panel_cls = "UI/CompanionStarDetail/Log/StarNpcLogGroupPanel"
local chat_favor_increase_id = 2

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CompanionStar/StarBay/StarBayRecordPanel"
  self.log_groups = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._trans_btn_gift = UIUtil.find_rect_trans(self._btn_gift)
  self._trans_btn_chat = UIUtil.find_rect_trans(self._btn_chat)
  UIUtil.set_active(self._obj_log_group, false)
  local item = self:add_panel(log_group_panel_cls, self._obj_today_group)
  item:set_active(false)
  table.insert(self.log_groups, item)
end

function M:on_enable()
  base.on_enable(self)
end

function M:show()
  base.show(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_back)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_gift, function()
    if self.btn_gift_active then
      self.holder:show_log_detail(UIUtil.get_text_by_id("Npc_Log_Gift_Btn_Tip1"), self._trans_btn_gift)
    else
      self.holder:show_log_detail(UIUtil.get_text_by_id("Npc_Log_Gift_Btn_Tip2"), self._trans_btn_gift)
    end
  end)
  self:bind_callback(self._btn_chat, function()
    if self.btn_chat_active then
      self.holder:show_log_detail(UIUtil.get_text_by_id("Npc_Log_Chat_Btn_Tip1"), self._trans_btn_chat)
    else
      self.holder:show_log_detail(UIUtil.get_text_by_id("Npc_Log_Chat_Btn_Tip2"), self._trans_btn_chat)
    end
  end)
  self:bind_callback(self._btn_back, function()
    self.holder:play_animation("anim_starbaypage_in")
    self.holder:show_panel(companion_star_module.panel_type.overview_panel)
  end)
end

function M:refresh()
  if self.holder.cur_star_data then
    local star_data = self.holder.cur_star_data
    self.npc_id = star_data.npcid
    local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 85)
    local times = CsGiftExchangeUtil.GetTodaySendGiftTimes(star_data.npcid)
    self.btn_gift_active = times < cfg.value
    UIUtil.set_active(self._obj_gift_btn_complete, not self.btn_gift_active)
    self.btn_chat_active = CsNpcGrowthModuleUtil.CanIncreaseNpcFavor(self.npc_id, chat_favor_increase_id)
    UIUtil.set_active(self._obj_chat_btn_complete, not self.btn_chat_active)
    self:_refresh_log()
    self:_refresh_settle_state(self.npc_id)
  end
end

function M:_refresh_settle_state(npc_id)
  local settled = GameplayUtilities.GetNpcInvitationStatus(npc_id) == 4
  local fav_lv = CsNpcGrowthModuleUtil.GetNpcFavourLv(npc_id)
  local gift_lv_cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 86)
  UIUtil.set_active(self._btn_chat, settled)
  UIUtil.set_active(self._btn_gift, settled and fav_lv >= gift_lv_cfg.value)
  UIUtil.set_active(self._txt_completel_detail, settled)
  if settled then
    local order_time = companion_star_module:get_order_complete_time(npc_id)
    if order_time == 0 then
      UIUtil.set_text_by_id(self._txt_completel_detail, "Npc_Settled_Time", 0)
    else
      local day = self:_calc_days(companion_star_module:get_order_complete_time(npc_id), TimeUtil.ServerUtcTimeSeconds)
      UIUtil.set_text_by_id(self._txt_completel_detail, "Npc_Settled_Time", day)
    end
  end
end

function M:_calc_days(old_ts, now_ts)
  local old_date = os.date("*t", old_ts)
  local now_date = os.date("*t", now_ts)
  local old_zero = os.time({
    year = old_date.year,
    month = old_date.month,
    day = old_date.day,
    hour = 0,
    min = 0,
    sec = 0
  })
  local now_zero = os.time({
    year = now_date.year,
    month = now_date.month,
    day = now_date.day,
    hour = 0,
    min = 0,
    sec = 0
  })
  local diff_days = math.floor((now_zero - old_zero) / 86400) + 1
  return diff_days
end

function M:_refresh_log()
  local all_logs = self:group_all_data()
  local count = 0
  for i, data in ipairs(all_logs) do
    if i > #self.log_groups then
      local obj = UIUtil.load_prefab_set_parent(self._obj_log_group, self._trans_content)
      local item = self:add_panel(log_group_panel_cls, obj)
      table.insert(self.log_groups, item)
    end
    count = count + 1
    local item = self.log_groups[i]
    item:set_active(true)
    item:refresh(data)
  end
  if count < #self.log_groups then
    for i = count + 1, #self.log_groups do
      self.log_groups[i]:set_active(false)
    end
  end
  self._scroll_view.verticalNormalizedPosition = 1
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_content)
end

function M:group_all_data()
  local all_log_data = CsCompanionStarModuleUtil.GetNpcActionRecordsByNpcId(self.npc_id)
  local all_log_list = list_to_table(all_log_data)
  local all_logs_tab = {}
  local today_key = os.date("%Y%m%d")
  all_logs_tab[today_key] = {
    date_str = "",
    action_time = math.maxinteger,
    logs = {}
  }
  for _, log_server_data in ipairs(all_log_list) do
    local day_key = os.date("%Y%m%d", log_server_data.ActionTime)
    if all_logs_tab[day_key] == nil then
      all_logs_tab[day_key] = {
        date_str = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(log_server_data.ActionTime):ToLocalTime()),
        action_time = log_server_data.ActionTime,
        logs = {}
      }
    end
    table.insert(all_logs_tab[day_key].logs, log_server_data)
  end
  local all_logs = {}
  for _, val in pairs(all_logs_tab) do
    table.sort(val.logs, function(a, b)
      return a.ActionTime > b.ActionTime
    end)
    table.insert(all_logs, val)
  end
  table.sort(all_logs, function(a, b)
    return a.action_time > b.action_time
  end)
  return all_logs
end

function M:play_enter(callback)
  self:play_animation("anim_starbaypage_record_in", callback)
end

function M:play_exit(callback)
  self:play_animation("anim_starbaypage_record_out", callback)
end

return M
