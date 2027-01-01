memo_module = memo_module or {}
local SECONDS_PER_DAY = 86400
local PLAYER_BIRTHDAY_CHAPTER_IDS = {
  [5000] = true
}
local DAYS_IN_MONTH = {
  31,
  28,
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

local function _is_leap_year(year)
  return year % 4 == 0 and year % 100 ~= 0 or year % 400 == 0
end

local function _get_days_in_month(year, month)
  if month == 2 and _is_leap_year(year) then
    return 29
  end
  return DAYS_IN_MONTH[month] or 0
end

local function _calc_player_birthday_end_time_utc(birthday_tim, now_utc, cross_day_sec, tz_offset)
  if birthday_tim <= 0 or now_utc <= 0 then
    return 0
  end
  local b_month = math.floor(birthday_tim / 100)
  local b_day = birthday_tim % 100
  if b_month < 1 or 12 < b_month or b_day < 1 or 31 < b_day then
    return 0
  end
  local shifted = now_utc + tz_offset - cross_day_sec
  if shifted < 0 then
    return 0
  end
  local cur_game_date = os.date("!*t", math.floor(shifted))
  if cur_game_date == nil then
    return 0
  end
  local year = cur_game_date.year
  local is_today_birthday = false
  if b_month == 2 and b_day == 29 and not _is_leap_year(year) then
    is_today_birthday = cur_game_date.month == 2 and cur_game_date.day == 28 or cur_game_date.month == 3 and cur_game_date.day == 1
  else
    if b_day > _get_days_in_month(year, b_month) then
      return 0
    end
    is_today_birthday = cur_game_date.month == b_month and cur_game_date.day == b_day
  end
  if not is_today_birthday then
    return 0
  end
  local game_day_index = math.floor(shifted / SECONDS_PER_DAY)
  local end_utc = (game_day_index + 1) * SECONDS_PER_DAY + cross_day_sec - tz_offset
  if end_utc <= 0 then
    return 0
  end
  return math.floor(end_utc)
end

local function _get_local_player_birthday_end_time()
  if player_module == nil then
    return 0
  end
  local player_data = player_module:get_player_data()
  if is_null(player_data) or is_null(player_data.playerServerData) then
    return 0
  end
  local birthday_tim = tonumber(player_data.playerServerData.BirthdayTim) or 0
  if birthday_tim <= 0 then
    return 0
  end
  local now_utc = tonumber(TimeUtil and TimeUtil.ServerUtcTimeSeconds) or 0
  local cross_day_sec = tonumber(LogicTime and LogicTime.CrossDayTimeSpan and LogicTime.CrossDayTimeSpan.TotalSeconds) or 0
  local tz_offset = tonumber(LogicTime and LogicTime.TimeZoneOffset and LogicTime.TimeZoneOffset.TotalSeconds) or 0
  return _calc_player_birthday_end_time_utc(birthday_tim, now_utc, cross_day_sec, tz_offset)
end

local function _is_player_birthday_task(source_type, source_id)
  if source_type ~= tracking_module.data_source_type.task or task_module == nil then
    return false
  end
  local task_id = tonumber(source_id) or 0
  if task_id <= 0 then
    return false
  end
  local chapter_id = tonumber(task_module:get_chapter_id_by_task_id(task_id)) or 0
  return PLAYER_BIRTHDAY_CHAPTER_IDS[chapter_id] == true
end

local function _resolve_node_end_time(node)
  local end_time = tonumber(node.endTime) or 0
  if 0 < end_time then
    return end_time
  end
  if _is_player_birthday_task(node.sourceType, node.sourceId) then
    return _get_local_player_birthday_end_time()
  end
  return 0
end

function memo_module:add_event()
  memo_module:remove_event()
  self._events = {}
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function memo_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function memo_module:get_memo_data()
  local info = {}
  for k, v in pairs(dic_to_list_table(CsMemoModuleUtil.GetMemoData())) do
    info[k] = {
      ids = {},
      tbl_data = {}
    }
    for _, v in ipairs(list_to_table(v)) do
      table.insert(info[k].ids, v)
    end
  end
  return info
end

function memo_module:get_memo_category_data(tab_type, category_id)
  local category = CsMemoModuleUtil.GetMemoCategoryData(tab_type, category_id)
  if is_null(category) then
    return {
      top_grouping = nil,
      bottom_grouping = nil,
      middle_groupings = {}
    }
  end
  local category_data = {
    top_grouping = memo_module:init_memo_grouping(tab_type, category_id, category.topGroup),
    bottom_grouping = memo_module:init_memo_grouping(tab_type, category_id, category.bottomGroup),
    middle_groupings = {}
  }
  for _, v in ipairs(list_to_table(category.groups)) do
    table.insert(category_data.middle_groupings, memo_module:init_memo_grouping(tab_type, category_id, v))
  end
  table.sort(category_data.middle_groupings, function(a, b)
    if a.sort_id == b.sort_id then
      return a.group_id < b.group_id
    end
    return a.sort_id < b.sort_id
  end)
  return category_data
end

function memo_module:init_memo_grouping(tab_type, category_id, group)
  if is_null(group) then
    return nil
  end
  group:Sort()
  return {
    is_open = true,
    icon = group.icon,
    tab_type = tab_type,
    sort_id = group.sortId,
    group_id = group.groupId,
    category_id = category_id,
    group_title = group.groupTitle,
    group_type = group.groupingType,
    nodes = memo_module:get_memo_grouping_nodes(group, category_id, tab_type)
  }
end

function memo_module:get_memo_grouping_nodes(group, category_id, tab_type)
  local ret_nodes = {}
  local nodes = list_to_table(group.nodes)
  for i, node in ipairs(nodes) do
    local tracking_data = tracking_module:create_lua_track_data(node.trackingData, tracking_module.track_type.memo)
    table.insert(ret_nodes, {
      index = i,
      desc = node.desc,
      title = node.title,
      tab_type = tab_type,
      end_time = _resolve_node_end_time(node),
      is_favor = node.isFavor,
      group_id = group.groupId,
      category_id = category_id,
      reward_id = node.rewardId,
      source_id = node.sourceId,
      scene_info = node.sceneInfo,
      tracking_data = tracking_data,
      source_type = node.sourceType,
      group_type = group.groupingType,
      is_crossing_day = node.isCrossingDay,
      luca_bottle_num = node.lucaBottleNum or 0,
      tracking_tree = tracking_data.tracking_tree,
      freeze_brief_title = node.freezeBriefTitle,
      freeze_detail_title = node.freezeDetailTitle,
      special_back_tips = node.specialBackTips,
      is_show_award_tips_bubble = node.isShowAwardTipsBubble,
      display_reward_items = list_to_table(node.displayRewardItems or {}),
      is_tracking = tracking_module:is_tracking_by_track_type(tracking_module.track_type.memo, node.sourceType, node.sourceId)
    })
  end
  return ret_nodes
end

function memo_module:get_top_memo_node_data()
  return CsMemoManagerUtil.GetTopMemoNodeData()
end

return memo_module
