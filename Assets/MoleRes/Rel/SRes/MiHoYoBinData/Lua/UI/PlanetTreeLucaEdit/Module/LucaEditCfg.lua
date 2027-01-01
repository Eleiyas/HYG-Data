luca_edit_module = luca_edit_module or {}

function luca_edit_module:get_luca_cfg(luca_id)
  if luca_id == nil or luca_id == 0 then
    return nil
  end
  return ExcelDataUtil.get_value(typeof(BLucaHeartCfg), luca_id)
end

function luca_edit_module:get_all_luca_cfgs()
  return ExcelDataUtil.get_table(typeof(BLucaHeartCfg)) or {}
end

function luca_edit_module:get_effect_cfg(effect_id)
  if effect_id == nil or effect_id == 0 then
    return nil
  end
  return ExcelDataUtil.get_value(typeof(BEffectCfg), effect_id)
end

function luca_edit_module:get_category_cfg(category_id)
  if category_id == nil or category_id == 0 then
    return nil
  end
  return ExcelDataUtil.get_value(typeof(BLukaCategoryCfg), category_id)
end

function luca_edit_module:get_all_category_cfgs()
  return ExcelDataUtil.get_table(typeof(BLukaCategoryCfg)) or {}
end

function luca_edit_module:get_luca_effect_id(luca_id)
  local cfg = self:get_luca_cfg(luca_id)
  if cfg == nil or not string.is_valid(cfg.effect) then
    return 0
  end
  local ids = lua_str_split(cfg.effect, ",", true)
  return tonumber(ids[1]) or 0
end

function luca_edit_module:get_luca_item_id(luca_id)
  local cfg = self:get_luca_cfg(luca_id)
  if cfg == nil or not string.is_valid(cfg.lucaitem) then
    return 0
  end
  return tonumber(cfg.lucaitem) or 0
end

function luca_edit_module:get_luca_category_id(luca_id)
  local effect_cfg = self:get_effect_cfg(self:get_luca_effect_id(luca_id))
  if effect_cfg == nil then
    return 0
  end
  return effect_cfg.categoryid or 0
end

function luca_edit_module:get_luca_unlock_level(luca_id)
  local cfg = self:get_luca_cfg(luca_id)
  if cfg == nil then
    return 0
  end
  local hexia_level = cfg.lucaunlockhexialevel or 0
  local tafa_level = cfg.lucaunlocktafalevel or 0
  if CsGameplayUtilitiesGalaxyUtil.GetSelectedGalaxyType() == 2 then
    return tafa_level ~= 0 and tafa_level or hexia_level
  end
  return hexia_level ~= 0 and hexia_level or tafa_level
end

function luca_edit_module:get_luca_name(luca_id)
  local cfg = self:get_luca_cfg(luca_id)
  return cfg ~= nil and cfg.lucaname or ""
end

function luca_edit_module:get_effect_name(effect_id)
  local cfg = self:get_effect_cfg(effect_id)
  return cfg ~= nil and cfg.effectname or ""
end

function luca_edit_module:get_category_name(category_id)
  local cfg = self:get_category_cfg(category_id)
  return cfg ~= nil and cfg.effectname or ""
end

function luca_edit_module:is_luca_weather_blocked(luca_id)
  local cfg = self:get_luca_cfg(luca_id)
  if cfg == nil or not string.is_valid(cfg.weatherdetecttype) then
    return false
  end
  local cur_state_id = self:get_cur_weather_state_id()
  if cur_state_id == 0 then
    return false
  end
  for _, id in ipairs(lua_str_split(cfg.weatherdetecttype, ",", true)) do
    if id == cur_state_id then
      return true
    end
  end
  return false
end

function luca_edit_module:get_cur_weather_state_id()
  local state_cfg = CsGameplayUtilitiesWeatherUtil.GetWeatherStateCfg(CsGameplayUtilitiesWeatherUtil.GetCurWeather())
  if is_null(state_cfg) then
    return 0
  end
  return state_cfg.id or 0
end

function luca_edit_module:is_luca_pt_blocked(luca_id)
  local cfg = self:get_luca_cfg(luca_id)
  if cfg == nil then
    return false
  end
  local level = CsPlanetTreeModuleUtil.GetPlanetTreeLevel() or 0
  return cfg.blockpt1 ~= 0 and cfg.blockpt1 == level or cfg.blockpt2 ~= 0 and cfg.blockpt2 == level
end

return luca_edit_module
