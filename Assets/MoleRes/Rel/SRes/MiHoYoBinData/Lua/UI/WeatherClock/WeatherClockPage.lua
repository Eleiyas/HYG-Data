local M = G.Class("WeatherClockPage", G.UIWindow)
local base = G.UIWindow
local hour_item_cls = "UI/WeatherClock/WeatherClockHourItem"
local day_item_cls = "UI/WeatherClock/WeatherClockDayItem"
local time_set_cls = "UI/WeatherClock/WeatherClockTimeSetPanel"
local tid_sunrise_limit = "WeatherClock_Sunrise_Limit_Tips"
local tid_sunset_limit = "WeatherClock_Sunset_Limit_Tips"
local tid_duration_max = "WeatherClock_Duration_Max_Tips"
local tid_duration_min = "WeatherClock_Duration_Min_Tips"
local tid_confirm_title = "WeatherClock_Confirm_Title"
local tid_confirm_tips = "WeatherClock_Confirm_Tips"
local tid_confirm_delay = "WeatherClock_Confirm_Delay_Tips"
local tid_no_change = "WeatherClock_NoChange_Tips"
local tid_apply_success = "WeatherClock_Apply_Success_Tips"
local tid_reset_default = "WeatherClock_Reset_Default_Tips"
local tid_hour_record = "WeatherClock_Record_TimeAgo"
local tips_apply_fail = "WeatherClock_Apply_Failure_Tips"
local help_module_id = 3
local help_group_id = 36
local help_tutorial_id = 1

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/WeatherClock/WeatherClockPage"
  self.config.type = EUIType.Page
  self._hour_items = {}
  self._day_items = {}
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_active(self._obj_day_item, false)
  UIUtil.set_active(self._obj_hour_item, false)
  self._txt_des_tb = {}
  self._trans_point_line_tb = {}
  UIUtil.set_active(self._obj_des, false)
  for i = 1, weather_clock_module.max_description_num do
    local obj = UIUtil.load_prefab_set_parent(self._obj_des, self._trans_des_parent)
    local binder = UIUtil.get_mono_binder_field(obj)
    self._txt_des_tb[i] = UIUtil.find_text(obj.transform)
    self._trans_point_line_tb[i] = binder._trans_point_line
    UIUtil.set_active(binder._trans_point_line, i < weather_clock_module.max_description_num)
  end
  self:_init_sun_time_panels()
  self:bind_callbacks()
end

function M:on_open()
  base.on_open(self)
  self._default_sunrise, self._default_sunset = weather_clock_module:get_default_sun_time()
  self._applying = false
  self:_reload_sun_time()
end

function M:on_enable()
  base.on_enable(self)
  self._time_elapsed = 0
  self._last_min = -1
  self._clock_guid = weather_clock_module:get_clock_entity_guid()
  if 0 < self._clock_guid then
    local clock_entity = EntityUtil.get_entity(self._clock_guid)
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity("WeatherClock", clock_entity, clock_entity)
  end
  self:_refresh_view()
  self._tab_request = self._tab_request or 0
  self._tab_state = nil
  self._tab_token = (self._tab_token or 0) + 1
  self:_enter_tab(self._tab_request, self._tab_token)
end

function M:on_disable()
  base.on_disable(self)
  if self._clock_guid > 0 then
    CsGameplayUtilitiesCameraUtil.PopState("WeatherClock")
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  self._time_elapsed = self._time_elapsed + deltaTime
  if self._time_elapsed < 1 then
    return
  end
  self._time_elapsed = 0
  local dt = os.date("!*t", LogicTime.LocalTimeSeconds)
  if dt.min == self._last_min then
    return
  end
  self._last_min = dt.min
  UIUtil.set_text(self._txt_now_time, string.format("%02d:%02d", dt.hour, dt.min))
end

function M:on_close()
  base.on_close(self)
  self._apply_token = (self._apply_token or 0) + 1
  self._tab_token = (self._tab_token or 0) + 1
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnWeatherChange, function()
    self:_refresh_view()
  end)
  self:add_evt_listener(EventID.OnForecastWeatherExtendUpdate, function()
    self:_refresh_day_extend_weather()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_reset, pack(self, M._on_btn_reset_click))
  self:bind_callback(self._btn_help, pack(self, M._on_btn_help_click))
  self:bind_callback(self._btn_confirm, pack(self, M._on_btn_confirm_click))
  self:bind_callback(self._tog_weather, function(is_on)
    if is_on then
      self:_set_tab_state(0)
    end
  end)
  self:bind_callback(self._tog_sun, function(is_on)
    if is_on then
      self:_set_tab_state(1)
    end
  end)
end

function M:_set_tab_state(state)
  if self._tab_request == state then
    return
  end
  self._tab_request = state
  self._tab_token = (self._tab_token or 0) + 1
  local token = self._tab_token
  if self._tab_state == nil then
    self:_enter_tab(state, token)
    return
  end
  if self._tab_state == state then
    self:_play_tab_anim(state, true)
    return
  end
  local prev_state = self._tab_state
  self:_enter_tab(state, token)
  self:_play_tab_anim(prev_state, false)
end

function M:_enter_tab(state, token)
  if token ~= self._tab_token or is_null(self.trans) then
    return
  end
  self._tab_state = state
  self._state_group:SetState(state)
  self:_play_tab_anim(state, true)
  if state == 1 then
    self._sun_time_panel:refresh_pos()
    self._night_time_panel:refresh_pos()
  end
end

function M:_play_tab_anim(state, is_enter, callback)
  local anim = state == 1 and self._anim_clock or self._anim_weather
  if is_null(anim) then
    if callback then
      callback()
    end
    return
  end
  if is_enter then
    anim:PlayEnter(callback)
  else
    anim:PlayExit(callback)
  end
end

function M:_on_btn_close_click()
  if not self:_is_sun_time_modified() then
    self:close_self()
    return
  end
  self:_show_apply_popup(function()
    self:_apply_sun_time()
    self:close_self()
  end, function()
    self:close_self()
  end)
end

function M:_on_btn_confirm_click()
  if not self:_is_sun_time_modified() then
    UIUtil.show_tips_by_text_id(tid_no_change)
    return
  end
  self:_show_apply_popup(function()
    self:_apply_sun_time()
  end)
end

function M:_on_btn_reset_click()
  self:_reset_sun_time()
  UIUtil.show_tips_by_text_id(tid_reset_default)
end

function M:_on_btn_help_click()
  tutorial_module:open_tutorial_handbook_page_with_tutorial_id(help_module_id, help_group_id, help_tutorial_id)
end

function M:_show_apply_popup(on_confirm, on_cancel)
  local popup = UIUtil.get_confirm_popup()
  local info = UIUtil.get_text_by_id(tid_confirm_tips, self._sunrise, self._sunset) or ""
  local delay_tips = UIUtil.get_text_by_id(tid_confirm_delay)
  if string.is_valid(delay_tips) then
    info = info .. "\n" .. delay_tips
  end
  popup:set_texts(info, UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), UIUtil.get_text_by_id(tid_confirm_title))
  popup:set_callbacks(on_confirm, on_cancel or function()
  end)
  popup:show()
end

function M:_init_sun_time_panels()
  local extra_data = {
    hour_min = weather_clock_module.set_hour_min,
    hour_max = weather_clock_module.set_hour_max
  }
  self._sun_time_panel = self:add_panel(time_set_cls, self._obj_sun_time.transform, extra_data)
  self._night_time_panel = self:add_panel(time_set_cls, self._obj_night_time.transform, extra_data)
  self._sun_time_panel:set_hour_change_callback(function(hour)
    self._sunrise = hour
    self:_refresh_sun_time_limit()
    self:_refresh_sun_duration()
  end)
  self._night_time_panel:set_hour_change_callback(function(hour)
    self._sunset = hour
    self:_refresh_sun_time_limit()
    self:_refresh_sun_duration()
  end)
  self._sun_time_panel:set_scroll_change_callback(function(hour)
    self._sunrise_view = hour
    self:_update_sun_visual()
  end)
  self._night_time_panel:set_scroll_change_callback(function(hour)
    self._sunset_view = hour
    self:_update_sun_visual()
  end)
  self._sun_time_panel:set_out_of_range_callback(pack(self, M._on_sunrise_out_of_range))
  self._night_time_panel:set_out_of_range_callback(pack(self, M._on_sunset_out_of_range))
end

function M:_on_sunrise_out_of_range(is_later)
  if is_later then
    UIUtil.show_tips_by_text_id(tid_duration_min, weather_clock_module.min_sun_hours)
  elseif self._sunset - weather_clock_module.max_sun_hours <= weather_clock_module.set_hour_min then
    UIUtil.show_tips_by_text_id(tid_sunrise_limit, weather_clock_module.set_hour_min)
  else
    UIUtil.show_tips_by_text_id(tid_duration_max, weather_clock_module.max_sun_hours)
  end
end

function M:_on_sunset_out_of_range(is_later)
  if not is_later then
    UIUtil.show_tips_by_text_id(tid_duration_min, weather_clock_module.min_sun_hours)
  elseif self._sunrise + weather_clock_module.max_sun_hours >= weather_clock_module.set_hour_max then
    UIUtil.show_tips_by_text_id(tid_sunset_limit, weather_clock_module.set_hour_max)
  else
    UIUtil.show_tips_by_text_id(tid_duration_max, weather_clock_module.max_sun_hours)
  end
end

function M:_refresh_sun_time_limit()
  self._sun_time_panel:set_limit(weather_clock_module:get_sunrise_range(self._sunset))
  self._night_time_panel:set_limit(weather_clock_module:get_sunset_range(self._sunrise))
end

function M:_refresh_sun_duration()
  local sun_hours = self._sunset - self._sunrise
  UIUtil.set_text_by_id(self._txt_sun_time, tid_hour_record, sun_hours)
  UIUtil.set_text_by_id(self._txt_night_time, tid_hour_record, weather_clock_module.hours_per_day - sun_hours)
  self:_update_sun_visual()
  self:_refresh_btn_state()
end

function M:_refresh_btn_state()
  self._btn_confirm.interactable = self:_is_sun_time_modified()
  self._btn_reset.interactable = not self:_is_sun_time_default()
end

function M:_update_sun_visual()
  local sunrise = self._sunrise_view or self._sunrise
  local sunset = self._sunset_view or self._sunset
  if sunrise == nil or sunset == nil then
    return
  end
  local fill = (sunset - sunrise) / weather_clock_module.hours_per_day
  fill = math.max(0, math.min(1, fill))
  self._fill_sun.fillAmount = fill
  local z = 90 - 180 * fill
  z = math.max(-45, math.min(45, z))
  self._trans_sun_moon_root:SetLocalEulerAnglesZ(z)
  self._trans_sun:SetLocalEulerAnglesZ(-z)
  self._trans_moon:SetLocalEulerAnglesZ(-z)
end

function M:_set_sun_time(sunrise, sunset)
  self._sunrise = sunrise
  self._sunset = sunset
  self._sun_time_panel:set_limit(weather_clock_module.set_hour_min, weather_clock_module.set_hour_max)
  self._night_time_panel:set_limit(weather_clock_module.set_hour_min, weather_clock_module.set_hour_max)
  self._sun_time_panel:set_hour(sunrise, true)
  self._night_time_panel:set_hour(sunset, true)
  self:_refresh_sun_time_limit()
  self:_refresh_sun_duration()
end

function M:_reload_sun_time()
  local sunrise, sunset = weather_clock_module:get_setting_sun_time()
  self._saved_sunrise = sunrise
  self._saved_sunset = sunset
  self:_set_sun_time(sunrise, sunset)
end

function M:_reset_sun_time()
  self:_set_sun_time(self._default_sunrise, self._default_sunset)
end

function M:_is_sun_time_modified()
  return self._sunrise ~= self._saved_sunrise or self._sunset ~= self._saved_sunset
end

function M:_is_sun_time_default()
  return self._sunrise == self._default_sunrise and self._sunset == self._default_sunset
end

function M:_apply_sun_time()
  if self._applying then
    return
  end
  local sunrise, sunset = self._sunrise, self._sunset
  local is_default = self:_is_sun_time_default()
  local op_type = is_default and weather_clock_module.sun_time_op_type.reset or weather_clock_module.sun_time_op_type.manual
  weather_clock_module:report_save_sun_time(sunrise, sunset, op_type)
  local last_sunrise, last_sunset = self._saved_sunrise, self._saved_sunset
  self._saved_sunrise = sunrise
  self._saved_sunset = sunset
  self:_refresh_btn_state()
  self._applying = true
  self._apply_token = (self._apply_token or 0) + 1
  local token = self._apply_token
  weather_clock_module:apply_setting_sun_time(sunrise, sunset, is_default, function(success)
    if token ~= self._apply_token then
      return
    end
    self._applying = false
    if success then
      UIUtil.show_tips_by_text_id(tid_apply_success)
      return
    end
    UIUtil.show_tips_by_text_id(tips_apply_fail)
    self._saved_sunrise = last_sunrise
    self._saved_sunset = last_sunset
    self:_set_sun_time(last_sunrise, last_sunset)
  end)
end

function M:_refresh_view()
  self:_refresh_detail()
  self:_refresh_hour_items()
  self:_refresh_day_items()
  CsGameplayUtilitiesWeatherUtil.RefreshWeatherExtends(weather_clock_module.max_forecast_days)
end

function M:_refresh_detail()
  local name = CsGuideBoardLuaBridgeUtil.HostMainlandName
  UIUtil.set_text_by_id(self._txt_planet_name, "Friend_Star_name", name or "")
  local dt = os.date("!*t", LogicTime.LocalTimeSeconds)
  UIUtil.set_text(self._txt_now_time, string.format("%02d:%02d", dt.hour, dt.min))
  local cur_weather = CsGameplayUtilitiesWeatherUtil.GetCurWeather()
  local weather_cfg = CsGameplayUtilitiesWeatherUtil.GetWeatherStateCfg(cur_weather)
  if weather_cfg then
    local big_icon = weather_cfg.iconbig
    if weather_clock_module:is_now_night() and string.is_valid(weather_cfg.iconbignight) then
      big_icon = weather_cfg.iconbignight
    end
    UIUtil.set_image(self._img_now_weather_icon, big_icon, self:get_load_proxy())
  end
  self._state_group_now_weather:SetState(0)
  if cur_weather and cur_weather.extendTypes then
    local exts = list_to_table(cur_weather.extendTypes)
    local first_ext = exts[1]
    if first_ext and 0 < first_ext then
      local ext_pre_cfg = weather_clock_module:get_weather_extend_pre_cfg(first_ext)
      if ext_pre_cfg and ext_pre_cfg.hideicon ~= 1 and string.is_valid(ext_pre_cfg.iconbig) then
        UIUtil.set_image(self._img_now_weather_icon, ext_pre_cfg.iconbig, self:get_load_proxy())
      end
      if first_ext == weather_clock_module.extend_type.rainbow then
        self._state_group_now_weather:SetState(2)
      elseif first_ext == weather_clock_module.extend_type.meteor_shower or first_ext == weather_clock_module.extend_type.major_meteor_shower then
        self._state_group_now_weather:SetState(3)
      end
    end
  end
  local des_tb = weather_clock_module:get_description()
  local des_count = #des_tb
  for i = 1, weather_clock_module.max_description_num do
    if self._txt_des_tb[i] then
      local valid = string.is_valid(des_tb[i])
      UIUtil.set_active(self._txt_des_tb[i], valid)
      if valid then
        UIUtil.set_text(self._txt_des_tb[i], des_tb[i])
      end
    end
    UIUtil.set_active(self._trans_point_line_tb[i], i < des_count)
  end
end

function M:_get_or_create_hour_item(index)
  local item = self._hour_items[index]
  if item == nil then
    local go = UIUtil.load_prefab_set_parent(self._obj_hour_item, self._trans_hour_parent)
    item = self:add_panel(hour_item_cls, go.transform)
    self._hour_items[index] = item
  end
  return item
end

function M:_refresh_hour_items()
  local weathers = weather_clock_module:get_today_hourly_weathers()
  if weathers == nil then
    return
  end
  local weathers_tb = list_to_table(weathers)
  UIUtil.set_active(self._obj_hour_item, false)
  local cur_hour_index = CsGameplayUtilitiesWeatherUtil.GetCurHourIndex()
  local sunrise, sunset = weather_clock_module:get_current_sun_time()
  local item_count = 0
  local cur_item_pos = 0
  for i, weather_data in ipairs(weathers_tb) do
    local hour_index = i - 1
    local real_hour = weather_clock_module:hour_index_to_real_hour(hour_index)
    if real_hour == sunrise or real_hour == sunset then
      item_count = item_count + 1
      local sun_item = self:_get_or_create_hour_item(item_count)
      sun_item:refresh({
        weather_data = weather_data,
        hour_index = hour_index,
        is_current = false,
        sun_type = real_hour == sunrise and "rise" or "down"
      })
    end
    item_count = item_count + 1
    local item = self:_get_or_create_hour_item(item_count)
    item:refresh({
      weather_data = weather_data,
      hour_index = hour_index,
      is_current = cur_hour_index == hour_index
    })
    if cur_hour_index == hour_index then
      cur_item_pos = item_count - 1
    end
  end
  for i = item_count + 1, #self._hour_items do
    self._hour_items[i]:refresh(nil)
  end
  local item_width = self._rect_hour_item:GetWidth()
  local viewport_width = self._scroll_rect.transform:GetWidth()
  local content_width = item_count * item_width
  local scrollable = content_width - viewport_width
  if 0 < scrollable then
    local target = cur_item_pos * item_width - viewport_width / 2 + item_width
    target = math.max(0, math.min(target, scrollable))
    self._scroll_rect.horizontalNormalizedPosition = target / scrollable
  end
end

function M:_refresh_day_items()
  UIUtil.set_active(self._obj_day_item, false)
  local today_mode_id = weather_clock_module:get_today_mode_id()
  local valid_count = 0
  for day_index = 0, weather_clock_module.max_forecast_days - 1 do
    local mode_id
    if day_index == 0 then
      mode_id = today_mode_id
    else
      mode_id = weather_clock_module:get_forecast_mode_id(day_index - 1)
    end
    if mode_id == nil or mode_id == 0 then
      break
    end
    valid_count = valid_count + 1
    local item = self._day_items[valid_count]
    if item == nil then
      local go = UIUtil.load_prefab_set_parent(self._obj_day_item, self._trans_day_parent)
      item = self:add_panel(day_item_cls, go.transform)
      self._day_items[valid_count] = item
    end
    UIUtil.set_active(item.trans, true)
    item:refresh({mode_id = mode_id, day_index = day_index})
  end
  for i = valid_count + 1, #self._day_items do
    self._day_items[i]:refresh(nil)
  end
end

function M:_refresh_day_extend_weather()
  for i, item in ipairs(self._day_items) do
    local day_index = i - 1
    local extends = weather_clock_module:get_forecast_extend(day_index) or {}
    item:refresh_extends(extends)
  end
end

return M
