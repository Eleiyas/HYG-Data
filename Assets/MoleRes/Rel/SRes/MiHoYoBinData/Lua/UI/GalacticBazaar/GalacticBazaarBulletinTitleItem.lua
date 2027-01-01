local M = G.Class("GalacticBazaarBulletinTitleItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnBazzarDailyTaskChanged, function()
    self:refresh_reddot()
  end)
  self:add_evt_listener(EventID.OnBazzarStartupReward, function()
    self:_refresh_sub01_panel_title()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_galactic_new_startup_task_completed_state_changed, function()
    self:refresh_reddot()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_galactic_bazaar_startup_stage_finished, function()
    self._startup_stage_finished = true
    self:_refresh_sub01_panel_title()
  end)
end

function M:on_enable()
  base.on_enable(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:set_data(cfg)
  if is_null(cfg) then
    return
  end
  self._id = cfg.id
  UIUtil.set_text(self._txt_select_title, cfg.title)
  UIUtil.set_text(self._txt_unselect_title, cfg.title)
  self._toggle.isOn = false
  self:bind_callback(self._toggle, function(is_on)
    if is_on then
      lua_event_module:send_event(lua_event_module.event_type.on_galactic_bazaar_bulletin_select, self._id)
    end
    self:refresh_reddot()
  end)
  self:_refresh_sub01_panel_title()
  self:refresh_reddot()
  self:_refresh_tab_icon()
end

function M:refresh_reddot()
  if is_null(self._reddot) then
    return
  end
  if self._id ~= 1 then
    self._reddot:ShowRedPoint(RedPointType.None)
    return
  end
  self._reddot:ShowRedPoint(RedPointUtil:get_galacti_bazaar_reward_red_point_state())
end

function M:_refresh_sub01_panel_title()
  if self._id ~= 1 then
    return
  end
  self:refresh_reddot()
  if self:_is_daily_task_tab() then
    local title_txt = UIUtil.get_text_by_id("Bizarre_DailyTask_Title")
    UIUtil.set_text(self._txt_select_title, title_txt)
    UIUtil.set_text(self._txt_unselect_title, title_txt)
  end
  self:_refresh_tab_icon()
end

function M:_is_daily_task_tab()
  return self._startup_stage_finished or CsSceneActivityModuleUtil.IsBazzarStartupRewardTaken()
end

function M:_refresh_tab_icon()
  if is_null(self._img_icon) then
    return
  end
  local const_cfg = ExcelDataUtil.get_value(typeof(BStartupConstantCfg), 1)
  if is_null(const_cfg) then
    return
  end
  local path
  if self._id == 1 then
    path = self:_is_daily_task_tab() and const_cfg.dailytasktabicon or const_cfg.startuptabicon
  elseif self._id == 2 then
    path = const_cfg.alaitabicon
  end
  if not path or path == "" then
    return
  end
  UIUtil.set_image(self._img_icon, path, self:get_load_proxy())
end

function M:get_toggle()
  return self._toggle
end

return M
