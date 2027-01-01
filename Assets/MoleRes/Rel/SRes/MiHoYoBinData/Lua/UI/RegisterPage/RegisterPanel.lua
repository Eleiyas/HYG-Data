local M = G.Class("RegisterPanel", G.UIPanel)
local base = G.UIPanel
local month_days = {
  31,
  29,
  31,
  30,
  31,
  30,
  31,
  31,
  30,
  31,
  30,
  31
}
local max_name_length = 14
local panel_type = {
  qr = 1,
  download = 2,
  open = 3,
  register = 4,
  complete = 5
}
local register_status = {
  main = 1,
  mouth = 2,
  day = 3,
  playing_animation = 4
}

function M:init()
  base.init(self)
  self.config.input_penetrate = false
  self._days = {}
  self._months = {}
  self.status = register_status.main
end

function M:on_create()
  base.on_create(self)
  local uid = player_module:get_player_uid()
  UIUtil.set_text(self._uid_text, "UID: " .. tostring(uid))
  self._name_input.maxCharacters = max_name_length
  self._pure_digit_listener = UIUtil.bind_pure_digit_limit(self._name_input)
  self:bind_callback(self._btn_random, pack(self, M._press_random))
  self:bind_callback(self._btn_back, function()
    if self.status == register_status.playing_animation or not self.holder.binder then
      return
    end
    if self.status == register_status.mouth then
      self:_play_animation("RevRegisterPageMonthAnim", "RevRegisterPageBirthdayAnim", register_status.main)
    elseif self.status == register_status.day then
      self:_play_animation("RevRegisterPageDayAnim", "RevRegisterPageBirthdayAnim", register_status.main)
    end
    UIUtil.set_active(self._month_select, false)
    UIUtil.set_active(self._day_select, false)
  end)
  self:bind_callback(self._month_btn, function()
    if self.status == register_status.playing_animation or self.status == register_status.mouth or not self.holder.binder then
      return
    end
    if self.status == register_status.main then
      self:_play_animation("RegisterPageBirthdayAnim", "RegisterPageMonthAnim", register_status.mouth)
    elseif self.status == register_status.day then
      self:_play_animation("RevRegisterPageDayAnim", "RegisterPageMonthAnim", register_status.mouth)
    end
    UIUtil.set_active(self._month_select, true)
    UIUtil.set_active(self._day_select, false)
    self:_refresh_day_obj()
  end)
  self:bind_callback(self._day_btn, function()
    if self.status == register_status.playing_animation or self.status == register_status.day or not self.holder.binder then
      return
    end
    if self.status == register_status.main then
      self:_play_animation("RegisterPageBirthdayAnim", "RegisterPageDayAnim", register_status.day)
    elseif self.status == register_status.mouth then
      self:_play_animation("RevRegisterPageMonthAnim", "RegisterPageDayAnim", register_status.day)
    end
    UIUtil.set_active(self._month_select, false)
    UIUtil.set_active(self._day_select, true)
    self:_refresh_day_obj()
  end)
  for i = 1, 12 do
    local month_obj = UIUtil.load_prefab_set_parent(self._month_option_obj, UIUtil.find_trans(self._grid_month))
    local btn = UIUtil.find_button(month_obj)
    self:bind_callback(btn, function()
      self:_press_month(i)
    end)
    local text = UIUtil.find_text(month_obj, "Label")
    UIUtil.set_text(text, tostring(i))
    local select_obj = UIUtil.find_gameobject(month_obj, "Bg_Select")
    local month = {
      obj = month_obj,
      select_obj = select_obj,
      btn = btn
    }
    table.insert(self._months, month)
  end
  UIUtil.set_active(self._month_option_obj, false)
  for i = 1, 31 do
    local day_obj = UIUtil.load_prefab_set_parent(self._day_option_obj, UIUtil.find_trans(self._grid_day))
    local btn = UIUtil.find_button(day_obj)
    self:bind_callback(btn, function()
      self:_press_day(i)
    end)
    local text = UIUtil.find_text(day_obj, "Label")
    UIUtil.set_text(text, tostring(i))
    local select_obj = UIUtil.find_gameobject(day_obj, "Bg_Select")
    local day = {
      obj = day_obj,
      select_obj = select_obj,
      btn = btn
    }
    table.insert(self._days, day)
  end
  UIUtil.set_active(self._day_option_obj, false)
  self:bind_callback(self._confirm_btn, pack(self, M._press_confirm))
end

function M:_press_random()
  local nickname_cfgs = dic_to_list_table(ExcelDataUtil.get_table(typeof(BRandomNicknameCfg)) or {})
  if #nickname_cfgs == 0 then
    return
  end
  local prefix_cfg = nickname_cfgs[math.random(1, #nickname_cfgs)]
  local suffix_cfg = nickname_cfgs[math.random(1, #nickname_cfgs)]
  local name = prefix_cfg.randomnicknameprefix .. suffix_cfg.randomnicknamesuffix
  self._name_input.text = CsUIUtil.TruncateStringByCount(name, max_name_length)
end

function M:on_enable()
  base.on_enable(self)
  local is_overseas_minor = SettingComplianceUtil.IsOverseasMinor()
  UIUtil.set_active(self._btn_random, is_overseas_minor)
  self._name_input.readOnly = is_overseas_minor
  UIUtil.set_text_by_id(self._placeholder_text, is_overseas_minor and "RandomNicknameTip" or "Register_InputTips")
  self._select_day = 1
  self._select_month = 1
  self:_refresh_month_select()
  self:_refresh_day_select()
  self.status = register_status.playing_animation
  if self.holder.binder then
    self.holder.binder:PlayAnimation("RegisterPageNameAnim", function()
      self.status = register_status.main
    end)
  end
  UIUtil.set_text(self._month_text, "1")
  UIUtil.set_text(self._day_text, "1")
  self:_refresh_special_day_tip()
  self._pressed = false
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaPlayCreatRsp, function(rsp)
    self:_lua_player_creat_rsp(rsp)
  end)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:_press_month(month)
  if month then
    if self.status ~= register_status.mouth or not self.holder.binder then
      return
    end
    self._select_month = month
    local month_text = tostring(month)
    UIUtil.set_text(self._month_text, month_text)
    self:_play_animation("RevRegisterPageMonthAnim", "RegisterPageDayAnim", register_status.day)
    local day_count = month_days[self._select_month]
    if day_count < self._select_day then
      self._select_day = day_count
      local day_text = tostring(day_count)
      UIUtil.set_text(self._day_text, day_text)
      self:_refresh_day_select()
    end
    UIUtil.set_active(self._month_select, false)
    UIUtil.set_active(self._day_select, true)
    self:_refresh_month_select()
    self:_refresh_day_obj()
    self:_refresh_special_day_tip()
  end
end

function M:_press_day(day)
  if day then
    if self.status ~= register_status.day or not self.holder.binder then
      return
    end
    self._select_day = day
    local day_text = tostring(day)
    UIUtil.set_text(self._day_text, day_text)
    self:_play_animation("RevRegisterPageDayAnim", "RevRegisterPageBirthdayAnim", register_status.main)
    UIUtil.set_active(self._month_select, false)
    UIUtil.set_active(self._day_select, false)
    self:_refresh_day_select()
    self:_refresh_special_day_tip()
  end
end

function M:_refresh_special_day_tip()
  local is_feb_29 = self._select_month == 2 and self._select_day == 29
  UIUtil.set_active(self._special_day_tip, is_feb_29)
end

function M:_refresh_day_obj()
  local day_count = month_days[self._select_month]
  for i = 31, 29, -1 do
    UIUtil.set_active(self._days[i].obj, i <= day_count)
  end
end

function M:_refresh_day_select()
  for i = 1, 31 do
    self._days[i].btn:SetSelect(self._select_day == i)
  end
end

function M:_refresh_month_select()
  for i = 1, 12 do
    self._months[i].btn:SetSelect(self._select_month == i)
  end
end

function M:_press_confirm()
  if self._pressed then
    return
  end
  if self:_check_name() then
    self._pressed = true
    NetHandlerIns.net_handler:Request_PlayCreatReq2(self._name_input.text, self._select_month, self._select_day)
  end
end

function M:_check_name()
  local name = self._name_input.text
  return UIUtil.check_name_rule(name, max_name_length)
end

function M:_lua_player_creat_rsp(rsp)
  if is_null(rsp) then
    self._pressed = false
    return
  end
  if rsp.Retcode == 0 then
    player_module:get_player_data().playerServerData.NameID = rsp.CreatReq.Name
    self.holder:set_register_succeed()
    self.holder:show_panel(panel_type.complete)
  else
    self._pressed = false
    local ret_str = CsUIUtil.GetEnumStr(typeof(RetCode), rsp.Retcode)
    Logger.Log("RetCode : " .. tostring(rsp.Retcode) .. "RetCode Str: " .. ret_str .. " Tip : " .. UIUtil.get_text_by_id(ret_str))
    UIUtil.show_tips_by_text_id(ret_str)
  end
end

function M:_play_animation(anim1, anim2, status)
  self.status = register_status.playing_animation
  self.holder.binder:PlayAnimation(anim1, function()
    self.holder.binder:PlayAnimation(anim2, function()
      self.status = status
    end)
  end)
end

function M:on_destroy()
  UIUtil.unbind_pure_digit_limit(self._name_input, self._pure_digit_listener)
  self._pure_digit_listener = nil
  base.on_destroy(self)
end

return M
