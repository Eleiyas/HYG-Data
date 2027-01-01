weather_clock_module = weather_clock_module or {}
weather_clock_module.max_forecast_days = 7
weather_clock_module.max_description_num = 2
weather_clock_module.extend_type = {
  rainbow = 1,
  foggy = 2,
  meteor_shower = 3,
  major_meteor_shower = 4
}
weather_clock_module.clock_config_id = 80052
weather_clock_module.sunrise_hour = 6
weather_clock_module.sunset_hour = 18
weather_clock_module.hours_per_day = 24
weather_clock_module.set_hour_min = 0
weather_clock_module.set_hour_max = 24
weather_clock_module.min_sun_hours = 6
weather_clock_module.max_sun_hours = 18
weather_clock_module.sun_time_op_type = {manual = 1, reset = 2}

local function _load_env_light_time_cfg_limit()
  local cfg = ExcelDataUtil.get_value(typeof(BEnvLightTimeCfg), 1)
  if cfg == nil then
    return
  end
  weather_clock_module.set_hour_min = cfg.earliestsunrisehour or weather_clock_module.set_hour_min
  weather_clock_module.set_hour_max = cfg.latestsunsethour or weather_clock_module.set_hour_max
  weather_clock_module.min_sun_hours = cfg.mindaylengthhour or weather_clock_module.min_sun_hours
  weather_clock_module.max_sun_hours = cfg.maxdaylengthhour or weather_clock_module.max_sun_hours
end

_load_env_light_time_cfg_limit()
weather_clock_module.sun_icon = {
  rise = {
    normal = "UISprite/Load/Weather/Icon_Weather_Sunrise",
    big = "UISprite/Load/Weather/Icon_Weather_Sunrise_B"
  },
  down = {
    normal = "UISprite/Load/Weather/Icon_Weather_Sunset",
    big = "UISprite/Load/Weather/Icon_Weather_Sunset_B"
  }
}
return weather_clock_module
