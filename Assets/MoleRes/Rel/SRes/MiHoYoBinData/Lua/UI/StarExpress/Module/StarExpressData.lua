star_express_module = star_express_module or {}

function star_express_module:get_open_home_orders()
  local server_infos = list_to_table(CsStarExpressModuleUtil.GetOpenHomeOrders())
  return server_infos
end

function star_express_module:get_open_universe_orders()
  local server_infos = list_to_table(CsStarExpressModuleUtil.GetOpenUniverseOrders())
  return server_infos
end

function star_express_module:get_open_orders()
  local open_orders = {}
  local home_orders = star_express_module:get_open_home_orders()
  local universe_orders = star_express_module:get_open_universe_orders()
  open_orders[star_express_module.order_type.home] = home_orders
  open_orders[star_express_module.order_type.universe] = universe_orders
  return open_orders
end

function star_express_module:get_rider_level()
  return CsStarExpressModuleUtil.Level or 0
end

function star_express_module:get_history()
  return {
    total_count = CsStarExpressModuleUtil.TotalCount or 0,
    universe_count = CsStarExpressModuleUtil.UniverseCount or 0,
    total_money = CsStarExpressModuleUtil.TotalMoney or 0
  }
end

function star_express_module:get_manager_orders()
  return list_to_table(CsStarExpressModuleUtil.GetManagedOrders())
end

function star_express_module:get_order_type(order_data)
  if order_data.Type == CS.Proto.StarExpressOrderType.Planet then
    return star_express_module.order_type.home
  end
  return star_express_module.order_type.universe
end

function star_express_module:get_managed_order_by_id(order_id)
  if order_id == nil then
    return nil
  end
  local id_str = tostring(order_id)
  for _, order_data in ipairs(star_express_module:get_manager_orders()) do
    if tostring(order_data.OrderId) == id_str then
      return order_data
    end
  end
  return nil
end

function star_express_module:get_all_orders()
  local all_orders = {}
  all_orders[star_express_module.order_type.home] = {}
  all_orders[star_express_module.order_type.universe] = {}
  local added_ids = {}
  
  local function add_order(order_data, order_type, is_accepted)
    local order_id = tostring(order_data.OrderId)
    if added_ids[order_id] then
      return
    end
    added_ids[order_id] = true
    table.insert(all_orders[order_type], {
      order_data = order_data,
      is_accepted = is_accepted,
      is_complete = is_accepted and order_data.CompleteTime ~= 0
    })
  end
  
  for _, order_data in ipairs(star_express_module:get_manager_orders()) do
    add_order(order_data, star_express_module:get_order_type(order_data), true)
  end
  for _, order_data in ipairs(star_express_module:get_open_home_orders()) do
    add_order(order_data, star_express_module.order_type.home, false)
  end
  for _, order_data in ipairs(star_express_module:get_open_universe_orders()) do
    add_order(order_data, star_express_module.order_type.universe, false)
  end
  return all_orders
end

function star_express_module:has_ongoing_order()
  for _, order_data in ipairs(star_express_module:get_manager_orders()) do
    if order_data.Status == CS.Proto.StarExpressOrderStatus.Accepted then
      return true
    end
  end
  return false
end

function star_express_module:has_tracking_order(ignore_order_data)
  local ignore_id = ignore_order_data ~= nil and tostring(ignore_order_data.OrderId) or nil
  for _, order_data in ipairs(star_express_module:get_manager_orders()) do
    if order_data.Status == CS.Proto.StarExpressOrderStatus.Accepted and order_data:IsTracking() and tostring(order_data.OrderId) ~= ignore_id then
      return true
    end
  end
  return false
end

function star_express_module:get_cancel_order_cooldown_count()
  return CsStarExpressModuleUtil.CancelOrderCooldownCount or 0
end

function star_express_module:get_cancel_order_cooldown_remain()
  local end_time = CsStarExpressModuleUtil.CancelOrderCooldownEndTime or 0
  if end_time <= 0 then
    return 0
  end
  local remain = end_time - TimeUtil.ServerUtcTimeSeconds
  return 0 < remain and remain or 0
end

function star_express_module:is_accept_order_cooling_down()
  return star_express_module:get_cancel_order_cooldown_remain() > 0
end

function star_express_module:get_finished_orders()
  local finished_orders = {}
  for _, order_data in ipairs(star_express_module:get_manager_orders()) do
    if order_data.CompleteTime ~= 0 then
      table.insert(finished_orders, order_data)
    end
  end
  table.sort(finished_orders, function(a, b)
    return a.CompleteTime < b.CompleteTime
  end)
  return finished_orders
end

function star_express_module:get_order_earn_money(order_data)
  if order_data == nil then
    return 0
  end
  local extra_fee = order_data.ExtraFee or 0
  local duration_end = (order_data.StartTime or 0) + (order_data.Duration or 0) * 60
  local is_timeout
  if order_data.CompleteTime ~= 0 then
    is_timeout = duration_end < order_data.CompleteTime
  else
    is_timeout = duration_end < TimeUtil.ServerUtcTimeSeconds
  end
  if is_timeout then
    extra_fee = math.ceil(extra_fee * star_express_module:get_out_time_percent())
  end
  return (order_data.Reward or 0) + extra_fee
end

function star_express_module:is_daily_order_all_finished()
  local daily_limit = star_express_module:get_daily_order_limit_num()
  if daily_limit == nil or daily_limit <= 0 then
    return false
  end
  return daily_limit <= #star_express_module:get_finished_orders()
end

function star_express_module:get_cur_can_accept_order_num()
  local daily_limit = star_express_module:get_daily_order_limit_num()
  local accepted_num = CsStarExpressModuleUtil.DailyAcceptCount
  local num = daily_limit - accepted_num
  return 0 <= num and num or 0
end

function star_express_module:get_available_accept_order_num()
  local num = star_express_module:get_cur_can_accept_order_num() - star_express_module:get_cancel_order_cooldown_count()
  return 0 <= num and num or 0
end

function star_express_module:get_cook_recipe_id_by_config_id(config_id)
  if self._cook_recipe_cache == nil then
    self._cook_recipe_cache = {}
  end
  if self._cook_recipe_cache[config_id] ~= nil then
    return self._cook_recipe_cache[config_id]
  end
  local cfgs = ExcelDataUtil.get_table(typeof(BCookRecipeCfg))
  for recipe_id, cfg in pairs(cfgs) do
    if cfg.itemid == config_id then
      self._cook_recipe_cache[config_id] = recipe_id
      return recipe_id
    end
  end
  return 0
end

function star_express_module:get_npc_desc_cfg(npc_id)
  return ExcelDataUtil.get_value(typeof(BStarExpressNPCCfg), npc_id)
end

function star_express_module:is_universe_order_revealed(order_data)
  if order_data == nil then
    return false
  end
  return order_data.CompleteTime ~= 0 or order_data:IsUniverseOrderAndInOwnerPlanet()
end

function star_express_module:get_player_head_icon_path(uid)
  if uid == nil or uid == 0 then
    return nil
  end
  local has_get, player_info = CsSocialModuleUtil.TryGetSocialPlayerInfo(uid)
  if not has_get or player_info == nil then
    has_get, player_info = CsSocialModuleUtil.TryGetAvatarPlayerInfo(uid)
  end
  if not has_get or player_info == nil then
    return nil
  end
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), player_info.AvatarId)
  return head_cfg ~= nil and head_cfg.respath or nil
end

function star_express_module:get_format_time(time, hide_hour_if_zero)
  time = math.floor(time)
  _, self._h, self._m, self._s = LuaTimeUtil.split_time(time)
  self._str_m = self._m >= 10 and tostring(self._m) or "0" .. tostring(self._m)
  self._str_s = self._s >= 10 and tostring(self._s) or "0" .. tostring(self._s)
  if hide_hour_if_zero and self._h == 0 then
    return self._str_m .. ":" .. self._str_s
  end
  self._str_h = self._h >= 10 and tostring(self._h) or "0" .. tostring(self._h)
  return self._str_h .. ":" .. self._str_m .. ":" .. self._str_s
end

function star_express_module:get_rider_level_cfg(level)
  if self._rider_level_cfg_cache == nil then
    self._rider_level_cfg_cache = {}
    local cfgs = ExcelDataUtil.get_table(typeof(BRiderLevelCfg))
    if cfgs ~= nil then
      for _, cfg in pairs(cfgs) do
        self._rider_level_cfg_cache[cfg.level] = cfg
      end
    end
  end
  return self._rider_level_cfg_cache[level]
end

function star_express_module:get_rider_level_cfg_list()
  if self._rider_level_cfg_list_cache == nil then
    self._rider_level_cfg_list_cache = {}
    local cfgs = ExcelDataUtil.get_table(typeof(BRiderLevelCfg))
    if cfgs ~= nil then
      for _, cfg in pairs(cfgs) do
        table.insert(self._rider_level_cfg_list_cache, cfg)
      end
      table.sort(self._rider_level_cfg_list_cache, function(a, b)
        return (a.id or 0) < (b.id or 0)
      end)
    end
  end
  return self._rider_level_cfg_list_cache
end

function star_express_module:is_rider_reward_claimed(level)
  return CsStarExpressModuleUtil.IsRiderRewardClaimed(level or 0)
end

function star_express_module:claim_rider_reward(level, callback)
  CsStarExpressModuleUtil.ClaimRiderReward(level or 0, function(success)
    if success then
      star_express_module:notify_award_red_point_dirty()
    end
    if callback ~= nil then
      callback(success)
    end
  end)
end

function star_express_module:get_rider_reward_item_id(cfg)
  if cfg == nil then
    return 0
  end
  local item_id = 0 < (cfg.rewarditemsLength or 0) and tonumber(cfg:rewarditems(0)) or 0
  if item_id == nil or item_id <= 0 or not item_module:has_cfg_by_id(item_id) then
    return 0
  end
  return item_id
end

function star_express_module:can_claim_rider_reward(level)
  if level == nil or level > star_express_module:get_rider_level() then
    return false
  end
  if star_express_module:get_rider_reward_item_id(star_express_module:get_rider_level_cfg(level)) <= 0 then
    return false
  end
  return not star_express_module:is_rider_reward_claimed(level)
end

function star_express_module:get_award_red_point_type()
  for _, cfg in ipairs(star_express_module:get_rider_level_cfg_list()) do
    if star_express_module:can_claim_rider_reward(cfg.level) then
      return RedPointType.GiftRP
    end
  end
  return RedPointType.None
end

function star_express_module:get_daily_open_day_id()
  return TimeUtil.GetGameDayStamp(TimeUtil.ServerLocalTimeSeconds)
end

function star_express_module:has_opened_main_page_today()
  return red_point_module:is_recorded_with_id(red_point_module.red_point_type.star_express_daily_open, star_express_module:get_daily_open_day_id())
end

function star_express_module:mark_opened_main_page_today()
  if star_express_module:has_opened_main_page_today() then
    return
  end
  red_point_module:delete_all_record(red_point_module.red_point_type.star_express_daily_open)
  red_point_module:record_with_id(red_point_module.red_point_type.star_express_daily_open, star_express_module:get_daily_open_day_id())
  star_express_module:notify_award_red_point_dirty()
end

function star_express_module:has_clicked_phone_app()
  return red_point_module:is_recorded_with_id(red_point_module.red_point_type.moblie_phone_new_app, OpenStateType.OpenStateStarExpress)
end

function star_express_module:get_entrance_red_point_type()
  local award_type = star_express_module:get_award_red_point_type()
  if award_type ~= RedPointType.None then
    return award_type
  end
  if not star_express_module:has_clicked_phone_app() then
    return RedPointType.NewRp
  end
  if not star_express_module:has_opened_main_page_today() then
    return RedPointType.StrongRP
  end
  return RedPointType.None
end

function star_express_module:notify_award_red_point_dirty()
  lua_event_module:send_event(lua_event_module.event_type.refresh_star_express_red_point)
  EventCenter.Broadcast(EventID.RefreshPhoneRed, nil)
end

function star_express_module:get_rider_level_required_orders(level)
  local cfg = star_express_module:get_rider_level_cfg(level)
  if cfg == nil then
    return nil
  end
  return cfg.requiredorders
end

function star_express_module:get_daily_order_limit_num()
  local rider_level = CsStarExpressModuleUtil.Level or 0
  local rider_level_cfg = star_express_module:get_rider_level_cfg(rider_level)
  if rider_level_cfg ~= nil then
    return rider_level_cfg.maxordernum
  end
  if self._constant_cfg == nil then
    self._constant_cfg = ExcelDataUtil.get_value(typeof(BStarExpressConstantCfg), 1)
  end
  return self._constant_cfg.maxordernum
end

function star_express_module:get_out_time_percent()
  if self._constant_cfg == nil then
    self._constant_cfg = ExcelDataUtil.get_value(typeof(BStarExpressConstantCfg), 1)
  end
  return 1 - self._constant_cfg.outtimepercent / 100
end

function star_express_module:get_cloth_ids()
  if self._constant_cfg == nil then
    self._constant_cfg = ExcelDataUtil.get_value(typeof(BStarExpressConstantCfg), 1)
  end
  return lua_str_split(self._constant_cfg.clothing, ",", true)
end

function star_express_module:get_universe_order_refresh_remain()
  local next_time = CsStarExpressModuleUtil.NextRefreshTimeSeconds or 0
  if next_time <= 0 then
    return 0
  end
  local remain = next_time - TimeUtil.ServerUtcTimeSeconds
  return 0 < remain and remain or 0
end

function star_express_module:get_refresh_countdown_min_sec(remain_seconds)
  remain_seconds = math.floor(remain_seconds or 0)
  if remain_seconds < 0 then
    remain_seconds = 0
  end
  local minute = math.floor(remain_seconds / 60)
  local second = remain_seconds % 60
  return string.format("%02d", minute), string.format("%02d", second)
end

function star_express_module:get_universe_order_refresh_second()
  if self._constant_cfg == nil then
    self._constant_cfg = ExcelDataUtil.get_value(typeof(BStarExpressConstantCfg), 1)
  end
  return self._constant_cfg.spaceexpressrefreshtime * 60 * 60
end

function star_express_module:get_start_work_anim_time()
  if self._constant_cfg == nil then
    self._constant_cfg = ExcelDataUtil.get_value(typeof(BStarExpressConstantCfg), 1)
  end
  return self._constant_cfg.openstatetime
end

function star_express_module:get_cancel_order_cooldown_seconds()
  if self._constant_cfg == nil then
    self._constant_cfg = ExcelDataUtil.get_value(typeof(BStarExpressConstantCfg), 1)
  end
  return self._constant_cfg.cancelcooldownseconds or 0
end

function star_express_module:clear_cache()
  self._constant_cfg = nil
  self._cook_recipe_cache = nil
  self._rider_level_cfg_cache = nil
  self._rider_level_cfg_list_cache = nil
  self._h = nil
  self._m = nil
  self._s = nil
  self._str_h = nil
  self._str_m = nil
  self._str_s = nil
end

return star_express_module
