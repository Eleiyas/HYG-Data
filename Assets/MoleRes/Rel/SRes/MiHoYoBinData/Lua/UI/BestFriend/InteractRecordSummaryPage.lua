local M = G.Class("InteractRecordSummaryPage", G.UIBase)
local base = G.UIBase
local summary_item_cls = "UI/BestFriend/InteractRecordSummaryItem"
local bestie_random_item_cls = "UI/BestFriend/InteractRecordSummaryBestieItem"
local RANDOM_PICK_COUNT = 3
local BESTIE_RANDOM_PICK_COUNT = 4
local RANDOM_REFRESH_INTERVAL_DAYS = 1
local SUMMARY_POOL_FRIEND = "friend"
local SUMMARY_POOL_BESTIE = "bestie"
local SummaryDataKey = {
  TogetherDays = "together_days",
  TotalInteractTimes = "total_interact_times",
  MostCommonActivity = "most_common_activity",
  EarliestActorName = "earliest_actor_name",
  EarliestTime = "earliest_time",
  EarliestPlanet = "earliest_planet",
  LatestActorName = "latest_actor_name",
  LatestTime = "latest_time",
  LatestPlanet = "latest_planet",
  MaxNoContactDays = "max_no_contact_days",
  VisitDateStr = "visit_date_str",
  VisitActorName = "visit_actor_name",
  VisitTargetName = "visit_target_name",
  VisitStayHours = "visit_stay_hours",
  FishDateStr = "fish_date_str",
  FishActorName = "fish_actor_name",
  FishPartnerName = "fish_partner_name",
  FishCount = "fish_count",
  BugDateStr = "bug_date_str",
  BugActorName = "bug_actor_name",
  BugPartnerName = "bug_partner_name",
  BugCount = "bug_count",
  SeaDateStr = "sea_date_str",
  SeaActorName = "sea_actor_name",
  SeaPartnerName = "sea_partner_name",
  SeaCreatureCount = "sea_creature_count",
  PurchaseDateStr = "purchase_date_str",
  PurchaseActorName = "purchase_actor_name",
  PurchaseTargetName = "purchase_target_name",
  PurchaseCount = "purchase_count"
}
local K = SummaryDataKey
local FIXED_TEXT_CONFIGS = {
  {
    text_id = "BEST_FRIEND_NEW_LOG_1",
    data_keys = {
      K.TogetherDays
    }
  },
  {
    text_id = "BEST_FRIEND_NEW_LOG_2",
    data_keys = {
      K.TotalInteractTimes
    }
  },
  {
    text_id = "BEST_FRIEND_NEW_LOG_3",
    data_keys = {
      K.MostCommonActivity
    }
  }
}

local function _get_summary(fd)
  return fd.friend and fd.friend.HistorySummary
end

local TH_NO_CONTACT_DAYS = 1
local TH_STAY_HOME_HOURS = 2
local TH_FISH_COUNT = 3
local TH_INSECT_COUNT = 4
local TH_SHORE_DWELLER = 5
local TH_SHOPPING_COUNT = 6
local SUMMARY_THRESHOLD_CFG_ID = 170
local _thresholds

local function _get_thresholds()
  if _thresholds then
    return _thresholds
  end
  _thresholds = {
    0,
    0,
    0,
    0,
    0,
    0
  }
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), SUMMARY_THRESHOLD_CFG_ID)
  if cfg and string.is_valid(cfg.paramstr) then
    local parts = lua_str_split(cfg.paramstr, ",", true)
    for i = 1, math.min(#parts, 6) do
      _thresholds[i] = tonumber(parts[i]) or 0
    end
  end
  return _thresholds
end

local function _cond_earliest_visit(fd)
  local s = _get_summary(fd)
  return s and s.EarliestVisitTimeInDay > 0
end

local function _cond_latest_visit(fd)
  local s = _get_summary(fd)
  return s and s.LatestVisitTimeInDay > 0
end

local function _cond_no_contact(fd)
  local s = _get_summary(fd)
  local t = _get_thresholds()
  return s and math.floor(s.LongestNotActSec / 86400) >= t[TH_NO_CONTACT_DAYS]
end

local function _cond_stay_home(fd)
  local s = _get_summary(fd)
  local t = _get_thresholds()
  return s and math.floor(s.LongestStayHomeSec / 3600) >= t[TH_STAY_HOME_HOURS]
end

local function _cond_fish(fd)
  local s = _get_summary(fd)
  local t = _get_thresholds()
  return s and s.MaxDailyFish > t[TH_FISH_COUNT]
end

local function _cond_insect(fd)
  local s = _get_summary(fd)
  local t = _get_thresholds()
  return s and s.MaxDailyInsect > t[TH_INSECT_COUNT]
end

local function _cond_shore_dweller(fd)
  local s = _get_summary(fd)
  local t = _get_thresholds()
  return s and s.MaxDailyShoreDweller > t[TH_SHORE_DWELLER]
end

local function _cond_shopping(fd)
  local s = _get_summary(fd)
  local t = _get_thresholds()
  return s and s.MaxDailyShopping > t[TH_SHOPPING_COUNT]
end

local RANDOM_SUMMARY_CANDIDATES = {
  {
    id = 4,
    text_id = "BEST_FRIEND_NEW_LOG_4",
    condition = _cond_earliest_visit,
    weight = 1,
    data_keys = {
      K.EarliestActorName,
      K.EarliestTime,
      K.EarliestPlanet
    },
    moment_photo_id = 0
  },
  {
    id = 5,
    text_id = "BEST_FRIEND_NEW_LOG_5",
    condition = _cond_latest_visit,
    weight = 1,
    data_keys = {
      K.LatestActorName,
      K.LatestTime,
      K.LatestPlanet
    },
    moment_photo_id = 0
  },
  {
    id = 6,
    text_id = "BEST_FRIEND_NEW_LOG_6",
    condition = _cond_no_contact,
    weight = 1,
    data_keys = {
      K.MaxNoContactDays
    },
    moment_photo_id = 15
  },
  {
    id = 7,
    text_id = "BEST_FRIEND_NEW_LOG_7",
    condition = _cond_stay_home,
    weight = 1,
    data_keys = {
      K.VisitDateStr,
      K.VisitActorName,
      K.VisitTargetName,
      K.VisitStayHours
    },
    moment_photo_id = 17
  },
  {
    id = 8,
    text_id = "BEST_FRIEND_NEW_LOG_8",
    condition = _cond_fish,
    weight = 1,
    data_keys = {
      K.FishDateStr,
      K.FishActorName,
      K.FishPartnerName,
      K.FishCount
    },
    moment_photo_id = 18
  },
  {
    id = 9,
    text_id = "BEST_FRIEND_NEW_LOG_9",
    condition = _cond_insect,
    weight = 1,
    data_keys = {
      K.BugDateStr,
      K.BugActorName,
      K.BugPartnerName,
      K.BugCount
    },
    moment_photo_id = 19
  },
  {
    id = 10,
    text_id = "BEST_FRIEND_NEW_LOG_10",
    condition = _cond_shore_dweller,
    weight = 1,
    data_keys = {
      K.SeaDateStr,
      K.SeaActorName,
      K.SeaPartnerName,
      K.SeaCreatureCount
    },
    moment_photo_id = 20
  },
  {
    id = 11,
    text_id = "BEST_FRIEND_NEW_LOG_11",
    condition = _cond_shopping,
    weight = 1,
    data_keys = {
      K.PurchaseDateStr,
      K.PurchaseActorName,
      K.PurchaseTargetName,
      K.PurchaseCount
    },
    moment_photo_id = 0
  }
}
local _candidate_map = {}
for _, cfg in ipairs(RANDOM_SUMMARY_CANDIDATES) do
  _candidate_map[cfg.id] = cfg
end

function M:init()
  base.init(self)
  self._random_items = {}
  self._bestie_random_items = {}
  self._friend_uid = nil
  self._become_moment_photo = nil
  self._aspect_ratio_fitter = nil
  self._default_aspect_ratio = nil
end

function M:on_create()
  base.on_create(self)
  local record_view = friend_level_module and friend_level_module.interact_record_view
  if record_view then
    self._default_aspect_ratio = record_view.get_default_photo_aspect_ratio(self._aspect_ratio_fitter)
  end
  if not_null(self._trans_item_random) then
    UIUtil.set_active(self._trans_item_random, false)
  end
  if not_null(self._trans_random) then
    UIUtil.set_active(self._trans_random, false)
  end
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  if self._become_moment_photo then
    self._become_moment_photo:ClearPhoto()
    self._become_moment_photo = nil
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.friend_bestie_all_moment_rsp, function(uid)
    if self._friend_data and self._friend_data.uid == uid and self._friend_data:is_best_friend() then
      local summary_data = self:_collect_summary_data(self._friend_data)
      self:_refresh_bestie_moment_section(summary_data, self._friend_data)
      self:_refresh_become_photo(self._friend_data)
    end
  end)
end

function M:refresh_view(friend_data)
  self._friend_uid = friend_data.uid
  self._friend_data = friend_data
  self:refresh_self_info()
  self:refresh_friend_info()
  local summary_data = self:_collect_summary_data(friend_data)
  self:_refresh_fixed_section(summary_data)
  self:_refresh_random_section(summary_data, friend_data)
  if friend_data:is_best_friend() then
    self:_refresh_become_photo(friend_data)
  end
end

function M:refresh_self_info()
  local nick_name = player_module:get_player_name()
  player_module:set_player_icon(self._img_player_head, self:get_load_proxy())
  UIUtil.set_text(self._txt_name_player, nick_name)
end

function M:refresh_friend_info()
  local friend_name = self._friend_data.nick_name
  local timestamp = math.floor(self._friend_data.become_friend_time)
  local date_time = TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(timestamp):ToLocalTime()
  local add_time = TextMapFormatUtil.FormatDateYMD(date_time)
  self:_set_friend_head_icon()
  UIUtil.set_text(self._txt_friend_name, friend_name)
  UIUtil.set_text(self._txt_time, UIUtil.get_text_by_id("BEST_FRIEND_FORM_TIME") .. ":" .. add_time)
end

function M:_set_friend_head_icon()
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self._friend_data.avatar_id)
  if head_cfg then
    UIUtil.set_image(self._img_friend_head, head_cfg.respath, self:get_load_proxy())
  end
end

local function _seconds_to_hm(seconds_in_day)
  local h = math.floor(seconds_in_day / 3600)
  local m = math.floor(seconds_in_day % 3600 / 60)
  return string.format("%02d:%02d", h, m)
end

local function _timestamp_to_date(ts)
  if not ts or ts == 0 then
    return ""
  end
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(ts)
  return TextMapFormatUtil.FormatDateMD(date_time)
end

local function _resolve_name(uid, player_uid, player_name, friend_name)
  if tostring(uid) == tostring(player_uid) then
    return player_name, friend_name
  end
  return friend_name, player_name
end

local function _sum_act_count(detail)
  if is_null(detail) then
    return 0
  end
  local total = 0
  for _, c in pairs(dic_to_table(detail.ActCount)) do
    total = total + c
  end
  return total
end

local function _get_total_act_times(friend_data)
  local moonlets = friend_data:get_moonlets()
  local starling = friend_data:get_current_starling()
  local total = 0
  if not_null(moonlets) then
    for i = 0, moonlets.Count - 1 do
      total = total + _sum_act_count(moonlets[i])
    end
  end
  total = total + _sum_act_count(starling)
  return total
end

local function _get_most_common_activity(friend_data)
  local moonlets = friend_data:get_moonlets()
  local starling = friend_data:get_current_starling()
  local act_counts = {}
  local best_act_id, best_count = nil, 0
  
  local function add_detail(detail)
    if is_null(detail) then
      return
    end
    for act_id, c in pairs(dic_to_table(detail.ActCount)) do
      local total = (act_counts[act_id] or 0) + c
      act_counts[act_id] = total
      if total > best_count then
        best_count = total
        best_act_id = act_id
      end
    end
  end
  
  if not_null(moonlets) then
    for i = 0, moonlets.Count - 1 do
      add_detail(moonlets[i])
    end
  end
  add_detail(starling)
  if not best_act_id then
    return ""
  end
  local act_cfg = CsSocialModuleUtil.GetFriendlyActConfig(best_act_id)
  if is_null(act_cfg) then
    return ""
  end
  return UIUtil.get_text_by_id("BEST_FRIEND_DATA_LOG2_" .. act_cfg.Group)
end

function M:_collect_summary_data(friend_data)
  local data = {}
  local K = SummaryDataKey
  local player_name = player_module:get_player_name() or ""
  local player_uid = player_module:get_player_uid()
  local friend_name = friend_data.nick_name or ""
  local summary = friend_data.friend and friend_data.friend.HistorySummary
  local become_ts = friend_data.become_friend_time or 0
  data[K.TogetherDays] = math.max(1, math.floor((os.time() - become_ts) / 86400))
  data[K.TotalInteractTimes] = _get_total_act_times(friend_data)
  data[K.MostCommonActivity] = _get_most_common_activity(friend_data)
  if not summary then
    return data
  end
  local earliest_actor, _ = _resolve_name(summary.EarliestVisitUid, player_uid, player_name, friend_name)
  data[K.EarliestActorName] = earliest_actor
  data[K.EarliestTime] = _seconds_to_hm(summary.EarliestVisitTimeInDay)
  data[K.EarliestPlanet] = friend_data:get_main_land_name() or ""
  local latest_actor, _ = _resolve_name(summary.LatestVisitUid, player_uid, player_name, friend_name)
  data[K.LatestActorName] = latest_actor
  data[K.LatestTime] = _seconds_to_hm(summary.LatestVisitTimeInDay)
  data[K.LatestPlanet] = friend_data:get_main_land_name() or ""
  data[K.MaxNoContactDays] = math.floor(summary.LongestNotActSec / 86400)
  local visit_actor, visit_target = _resolve_name(summary.LongestStayHomeUid, player_uid, player_name, friend_name)
  data[K.VisitDateStr] = _timestamp_to_date(summary.LongestStayHomeStartTime)
  data[K.VisitActorName] = visit_actor
  data[K.VisitTargetName] = visit_target
  data[K.VisitStayHours] = math.floor(summary.LongestStayHomeSec / 3600)
  data[K.FishDateStr] = _timestamp_to_date(summary.MaxDailyFishStartTime)
  data[K.FishActorName] = player_name
  data[K.FishPartnerName] = friend_name
  data[K.FishCount] = summary.MaxDailyFish
  data[K.BugDateStr] = _timestamp_to_date(summary.MaxDailyInsectStartTime)
  data[K.BugActorName] = player_name
  data[K.BugPartnerName] = friend_name
  data[K.BugCount] = summary.MaxDailyInsect
  data[K.SeaDateStr] = _timestamp_to_date(summary.MaxDailyShoreDwellerStartTime)
  data[K.SeaActorName] = player_name
  data[K.SeaPartnerName] = friend_name
  data[K.SeaCreatureCount] = summary.MaxDailyShoreDweller
  data[K.PurchaseDateStr] = _timestamp_to_date(summary.MaxDailyShoppingStartTime)
  data[K.PurchaseActorName] = player_name
  data[K.PurchaseTargetName] = friend_name
  data[K.PurchaseCount] = summary.MaxDailyShopping
  return data
end

local function _get_text(cfg, summary_data)
  local args = {}
  for _, key in ipairs(cfg.data_keys) do
    table.insert(args, summary_data[key] or "")
  end
  return UIUtil.get_text_by_id(cfg.text_id, table.unpack(args))
end

function M:_refresh_fixed_section(summary_data)
  local lines = {}
  for i = 1, #FIXED_TEXT_CONFIGS do
    table.insert(lines, _get_text(FIXED_TEXT_CONFIGS[i], summary_data))
  end
  UIUtil.set_text(self._txt_fixed_summary, table.concat(lines, "\n"))
end

function M:_refresh_random_section(summary_data, friend_data)
  if friend_data:is_best_friend() then
    self:_refresh_bestie_moment_section(summary_data, friend_data)
    return
  end
  self:_refresh_friend_random_section(summary_data, friend_data)
end

function M:_refresh_friend_random_section(summary_data, friend_data)
  if is_null(self._trans_item_random) or is_null(self._trans_random_content) then
    return
  end
  local picked_ids = friend_level_module:get_summary_random_ids(self._friend_uid, RANDOM_SUMMARY_CANDIDATES, RANDOM_PICK_COUNT, friend_data, RANDOM_REFRESH_INTERVAL_DAYS, SUMMARY_POOL_FRIEND)
  for _, item in ipairs(self._random_items) do
    UIUtil.set_active(item.trans, false)
  end
  self._state_empty:SetState(picked_ids and 0 < #picked_ids and 0 or 1)
  for i, id in ipairs(picked_ids) do
    local cfg = _candidate_map[id]
    if cfg then
      local item = self:_get_friend_random_item(i)
      item:refresh_view(_get_text(cfg, summary_data))
    end
  end
end

function M:_refresh_bestie_moment_section(summary_data, friend_data)
  if is_null(self._trans_random) or is_null(self._trans_random_content) then
    return
  end
  if is_null(friend_data.moment_list) or friend_data:check_need_update_moment() then
    social_module:friend_bestie_all_moment_req(friend_data.uid)
  end
  local picked_ids = friend_level_module:get_summary_random_ids(self._friend_uid, RANDOM_SUMMARY_CANDIDATES, BESTIE_RANDOM_PICK_COUNT, friend_data, RANDOM_REFRESH_INTERVAL_DAYS, SUMMARY_POOL_BESTIE)
  for _, entry in ipairs(self._bestie_random_items) do
    UIUtil.set_active(entry.trans, false)
  end
  if not_null(self._state_empty) then
    self._state_empty:SetState(picked_ids and 0 < #picked_ids and 0 or 1)
  end
  local moment_list = friend_data.moment_list and list_to_table(friend_data.moment_list) or {}
  for i, id in ipairs(picked_ids) do
    local cfg = _candidate_map[id]
    if cfg then
      local entry = self:_get_bestie_random_item(i)
      local moment_data = friend_level_module:find_latest_moment_by_config_id(moment_list, cfg.moment_photo_id)
      entry.item:refresh_view(_get_text(cfg, summary_data), moment_data, friend_data.uid)
    end
  end
end

local function _get_become_bestie_moment(moment_list)
  for _, moment in ipairs(moment_list) do
    if CsSocialModuleUtil.GetIsPermanentMoment(moment.MomentId) then
      return moment
    end
  end
  return moment_list[1]
end

function M:_refresh_become_photo(friend_data)
  if is_null(self._img_become) then
    return
  end
  if is_null(friend_data.moment_list) or friend_data:check_need_update_moment() then
    social_module:friend_bestie_all_moment_req(friend_data.uid)
  end
  if self._become_moment_photo then
    self._become_moment_photo:ClearPhoto()
    self._become_moment_photo = nil
  end
  local moment_list = friend_data.moment_list and list_to_table(friend_data.moment_list) or {}
  if #moment_list == 0 then
    UIUtil.set_active(self._img_become, false)
    local record_view = friend_level_module and friend_level_module.interact_record_view
    if record_view then
      record_view.set_photo_aspect_ratio(self._aspect_ratio_fitter, nil, self._default_aspect_ratio)
    end
    return
  end
  local moment = _get_become_bestie_moment(moment_list)
  local photo_url = moment and moment.MomentPhotoUrl
  if not string.is_valid(photo_url) then
    UIUtil.set_active(self._img_become, false)
    local record_view = friend_level_module and friend_level_module.interact_record_view
    if record_view then
      record_view.set_photo_aspect_ratio(self._aspect_ratio_fitter, nil, self._default_aspect_ratio)
    end
    return
  end
  local photo_data = CsAlbumManagerUtil.GetOrCreateMomentPhoto(photo_url)
  self._become_moment_photo = photo_data
  photo_data:LoadPhotoTextureAsync(function(has_tex)
    if has_tex and self._become_moment_photo == photo_data and not_null(self._img_become) then
      UIUtil.set_active(self._img_become, true)
      UIUtil.set_image(self._img_become, photo_data.photoSprite, self:get_load_proxy())
      local record_view = friend_level_module and friend_level_module.interact_record_view
      if record_view then
        record_view.set_photo_aspect_ratio(self._aspect_ratio_fitter, photo_data.photoSprite, self._default_aspect_ratio)
      end
    end
  end)
end

function M:_get_friend_random_item(index)
  if index > #self._random_items then
    local obj = UIUtil.load_prefab_set_parent(self._trans_item_random, self._trans_random_content)
    local item = self.holder:add_panel(summary_item_cls, obj)
    table.insert(self._random_items, {item = item, trans = obj})
  end
  local entry = self._random_items[index]
  UIUtil.set_active(entry.trans, true)
  return entry.item
end

function M:_get_bestie_random_item(index)
  if index > #self._bestie_random_items then
    local obj = UIUtil.load_prefab_set_parent(self._trans_random, self._trans_random_content)
    local item = self.holder:add_panel(bestie_random_item_cls, obj)
    table.insert(self._bestie_random_items, {item = item, trans = obj})
  end
  local entry = self._bestie_random_items[index]
  UIUtil.set_active(entry.trans, true)
  return entry
end

return M
