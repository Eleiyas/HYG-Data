social_module = social_module or {}
social_module._cname = "social_module"
social_module.GENDER_TAG = {
  MALE = "M",
  FEMALE = "F",
  NEUTRAL = "N",
  PLURAL = "PL",
  FOLLOW = "P"
}
social_module.GENDER_PREF_PROTO = {
  NONE = 0,
  MALE = 1,
  FEMALE = 2
}
social_module.gather_load_state = {
  high = 1,
  medium = 2,
  low = 3,
  exhausted = 4
}
social_module.gather_load_config = {
  [social_module.gather_load_state.high] = {
    icon_path = "UISprite/Load/MainPageIcon/Icon_HUD_PlanetEco_01",
    text = "FRIEND_PLANET_ECOLOGY_HIGH"
  },
  [social_module.gather_load_state.medium] = {
    icon_path = "UISprite/Load/MainPageIcon/Icon_HUD_PlanetEco_02",
    text = "FRIEND_PLANET_ECOLOGY_MEDIUM"
  },
  [social_module.gather_load_state.low] = {
    icon_path = "UISprite/Load/MainPageIcon/Icon_HUD_PlanetEco_03",
    text = "FRIEND_PLANET_ECOLOGY_LOW"
  },
  [social_module.gather_load_state.exhausted] = {
    icon_path = "UISprite/Load/MainPageIcon/Icon_HUD_PlanetEco_04",
    text = "FRIEND_PLANET_ECOLOGY_DEPLETED"
  }
}
social_module.FriendRequestOp = {
  Accept = "FRIEND_REQUEST_OP_ACCEPT",
  Refuse = "FRIEND_REQUEST_OP_REFUSE"
}
social_module.friend_num_upper_limmt = 75
social_module.passerby_friend_num_upper_limmt = 60
social_module.FriendChangeType = {
  FriendChangeAdd = 0,
  FriendChangeDel = 1,
  FriendChangeUpdate = 2
}
social_module.add_friend_dialog_type = {
  none = 0,
  add_friend = 1,
  add_chat = 2
}
social_module._friend_info_tbl = {}
social_module._friend_request_tbl = {}
social_module._find_player_info = nil
social_module._recommend_friend_tbl = {}
social_module._friend_info_update = false
social_module._last_request_recommend_time = 0
social_module._request_recommend_cd = 10
social_module._viewed_stall_snapshot_tbl = {}

function social_module:_init_data()
  self._friend_info_tbl = {}
  self._friend_request_tbl = {}
  self._friend_info_update = false
  self:_clear_transient_data()
end

function social_module:_clear_transient_data()
  self._find_player_info = nil
  self._recommend_friend_tbl = {}
  self._viewed_stall_snapshot_tbl = {}
  self.player_titles = {}
  self.pre_title = ""
  self.after_title = ""
  self.cur_reject_count = 0
  self._tbl_passerby_request = {}
  self._passerby_cfg = ExcelDataUtil.get_value(typeof(BPasserByConstantCfg), 1)
  self._cur_friend_page_tog = social_module.open_view_type.passerby
  self._target_uid = 0
  self._select_uid = 0
end

function social_module:set_select_uid(uid)
  self._select_uid = uid or 0
end

function social_module:get_select_uid()
  return self._select_uid or 0
end

function social_module:get_friend_info_tbl()
  return self._friend_info_tbl
end

function social_module:mark_stall_snapshot_viewed(uid, snapshot_time)
  if is_null(uid) or uid == 0 or is_null(snapshot_time) or snapshot_time <= 0 then
    return
  end
  local recorded = self._viewed_stall_snapshot_tbl[uid] or 0
  if snapshot_time > recorded then
    self._viewed_stall_snapshot_tbl[uid] = snapshot_time
  end
end

function social_module:is_stall_snapshot_viewed(uid, snapshot_time)
  if is_null(uid) or uid == 0 or is_null(snapshot_time) or snapshot_time <= 0 then
    return false
  end
  local recorded = self._viewed_stall_snapshot_tbl[uid] or 0
  return 0 < recorded and snapshot_time <= recorded
end

function social_module:get_friend_info_with_order()
  if self._friend_info_update then
    self._friend_info_update = false
    table.sort(self._friend_info_tbl, function(lf, rf)
      if lf.is_online ~= rf.is_online then
        return lf.is_online
      end
      local l_is_best = lf:is_best_friend()
      local r_is_best = rf:is_best_friend()
      if l_is_best ~= r_is_best then
        return l_is_best
      end
      local l_intimacy = lf:get_intimacy()
      local r_intimacy = rf:get_intimacy()
      return l_intimacy > r_intimacy
    end)
  end
  return self._friend_info_tbl
end

function social_module:get_friend_info_with_chat_order()
  local chat_data = table.shallow_copy(self._friend_info_tbl)
  table.sort(chat_data, function(a, b)
    local unread_a = a.max_sequence - a.read_sequence > 0
    local unread_b = b.max_sequence - b.read_sequence > 0
    if unread_a ~= unread_b then
      return unread_a
    end
    if unread_a and unread_b and a.last_chat_time ~= b.last_chat_time then
      return a.last_chat_time > b.last_chat_time
    end
    if a.is_online ~= b.is_online then
      return a.is_online
    end
    if a:is_best_friend() ~= b:is_best_friend() then
      return a:is_best_friend()
    end
    if a:is_best_friend() and b:is_best_friend() then
      local bestie_time_a = a:get_became_bestie_time() or 0
      local bestie_time_b = b:get_became_bestie_time() or 0
      if bestie_time_a ~= bestie_time_b then
        return bestie_time_a < bestie_time_b
      end
      return a.uid < b.uid
    end
    if not a:is_best_friend() and not b:is_best_friend() then
      local time_a = a.become_friend_time or 0
      local time_b = b.become_friend_time or 0
      return time_a < time_b
    end
    return a.uid < b.uid
  end)
  return chat_data
end

function social_module:update_friend_info_with_chat_order(friend_info_tbl, uid)
  if is_null(friend_info_tbl) or is_null(uid) then
    return self:get_friend_info_with_chat_order()
  end
  if #friend_info_tbl == 0 then
    return friend_info_tbl
  end
  if friend_info_tbl[1].uid == uid then
    return friend_info_tbl
  end
  local data, index = table.find(friend_info_tbl, function(val)
    return val.uid == uid
  end)
  if data == nil then
    return self:get_friend_info_with_chat_order()
  elseif data.last_chat_time <= friend_info_tbl[1].last_chat_time then
    return friend_info_tbl
  elseif 0 >= data.max_sequence - data.read_sequence then
    return friend_info_tbl
  else
    for i = index, 2, -1 do
      friend_info_tbl[i] = friend_info_tbl[i - 1]
    end
    friend_info_tbl[1] = data
  end
  return friend_info_tbl
end

function social_module:check_friend_in_list(uid)
  for _, friend_info in ipairs(self._friend_info_tbl) do
    if friend_info.uid == uid then
      return true
    end
  end
  return false
end

function social_module:get_friend_request_tbl()
  return self._friend_request_tbl
end

function social_module:remove_friend_request_tbl_by_uid(uid)
  for i, friend_request in ipairs(self._friend_request_tbl) do
    if friend_request.uid == uid then
      table.remove(self._friend_request_tbl, i)
      return
    end
  end
end

function social_module:get_find_player_info()
  return self._find_player_info
end

function social_module:clear_find_player_info()
  self._find_player_info = nil
end

function social_module:get_friend_info_by_uid(uid)
  if is_null(uid) then
    return nil
  end
  for _, friend_info in ipairs(social_module._friend_info_tbl) do
    if friend_info.uid == uid then
      return friend_info
    end
  end
  return nil
end

function social_module:is_friend(uid)
  return not is_null(social_module:get_friend_info_by_uid(uid))
end

function social_module:is_friend_and_myself(uid)
  if player_module:get_player_uid() == uid then
    return true
  end
  return not is_null(social_module:get_friend_info_by_uid(uid))
end

function social_module:set_last_online_time_by_uid(uid)
  for _, friend_info in ipairs(social_module._friend_info_tbl) do
    if friend_info.uid == uid then
      friend_info.last_online_time = TimeUtil.ServerUtcTimeSeconds
      self._friend_info_update = true
      return
    end
  end
end

function social_module:set_last_chat_time_by_uid(uid)
  for _, friend_info in ipairs(social_module._friend_info_tbl) do
    if friend_info.uid == uid then
      friend_info.last_chat_time = TimeUtil.ServerUtcTimeSeconds
      self._friend_info_update = true
      return
    end
  end
end

function social_module:get_friend_info(server_data)
  if server_data == nil then
    return {}
  end
  local friend_data = G.New("Social/FriendData")
  friend_data:init_with_server_data(server_data, social_module.friend_data_type.friend)
  return friend_data
end

function social_module:get_player_info(server_data, friend_data_type)
  if server_data == nil then
    return {}
  end
  local friend_data = G.New("Social/FriendDataBase")
  friend_data:init_with_server_data(server_data, friend_data_type or social_module.friend_data_type.friend)
  return friend_data
end

function social_module:get_friend_request_entry_info(entry_data)
  if entry_data == nil then
    return {}
  end
  local friend_data = self:get_player_info(entry_data.PlayerInfo)
  friend_data.letter_text = entry_data.LetterText or ""
  friend_data.is_direct_add = entry_data.IsDirectAdd
  friend_data.add_type = entry_data.AddType
  return friend_data
end

function social_module:_refresh_recommend_friends(server_data)
  self._recommend_friend_tbl = {}
  local friend_info_tbl = array_to_table(server_data)
  Logger.Log("[SocialData] #friend_info_tbl" .. tostring(#friend_info_tbl))
  for _, server_firend_info in ipairs(friend_info_tbl) do
    table.insert(self._recommend_friend_tbl, social_module:get_player_info(server_firend_info))
  end
end

function social_module:get_recommend_friends()
  return self._recommend_friend_tbl
end

function social_module:get_best_friend_request_list()
  local best_friend_tbl = {}
  for _, friend_data in ipairs(self._friend_info_tbl) do
    if friend_data:is_best_friend() and friend_data.friend.Normal.ApplyBestUid ~= player_module:get_player_guid() then
      table.insert(best_friend_tbl, friend_data)
    end
  end
  return best_friend_tbl
end

function social_module:get_best_friend_count()
  local best_friend_count = 0
  for _, friend_data in ipairs(self._friend_info_tbl) do
    if friend_data:is_best_friend() then
      best_friend_count = best_friend_count + 1
    end
  end
  return best_friend_count
end

local group_title_id_threshold = 1000

local function _refresh_group_title_cfg_cache()
  local group_to_title_cfgs = ExcelDataUtil.get_table(typeof(BPlayerTitleGroupCfg))
  social_module.in_group_title_cfgs = {}
  social_module.group_id_to_title_cfgs = {}
  for group_id, title_cfgs in pairs(group_to_title_cfgs) do
    for _, title_cfg in pairs(title_cfgs) do
      social_module.in_group_title_cfgs[title_cfg.titleid] = title_cfg
    end
    social_module.group_id_to_title_cfgs[group_id] = title_cfgs
  end
end

local function _get_title_cfg(title_id)
  if is_null(title_id) or title_id == 0 then
    return nil
  end
  if title_id <= group_title_id_threshold then
    return ExcelDataUtil.get_value(typeof(BPlayerTitleCfg), title_id)
  end
  if is_null(social_module.in_group_title_cfgs) then
    _refresh_group_title_cfg_cache()
  end
  return social_module.in_group_title_cfgs[title_id]
end

function social_module:get_player_title_data()
  self.player_titles = {}
  local title_cfgs = ExcelDataUtil.get_table(typeof(BPlayerTitleCfg))
  _refresh_group_title_cfg_cache()
  local unlock_title_data_list = list_to_table(CsSocialModuleUtil.UnlockTitleDataList)
  self.unlock_title_ids = {}
  for _, title_data in ipairs(unlock_title_data_list) do
    self.unlock_title_ids[title_data.TitleId] = true
  end
  self._id_to_data = {}
  for _, title_data in ipairs(unlock_title_data_list) do
    self._id_to_data[title_data.TitleId] = title_data
  end
  local temp_unlocked = {}
  local temp_locked = {}
  for _, cfg in pairs(title_cfgs) do
    if is_null(temp_unlocked[cfg.displayorder]) then
      temp_unlocked[cfg.displayorder] = {}
      temp_locked[cfg.displayorder] = {}
    end
    if self.unlock_title_ids[cfg.titleid] then
      table.insert(temp_unlocked[cfg.displayorder], cfg)
    elseif cfg.showiflock == 1 then
      table.insert(temp_locked[cfg.displayorder], cfg)
    end
  end
  for displayorder, _ in pairs(temp_unlocked) do
    if is_null(self.player_titles[displayorder]) then
      self.player_titles[displayorder] = {}
    end
    for _, cfg in ipairs(temp_unlocked[displayorder]) do
      table.insert(self.player_titles[displayorder], cfg)
    end
    for _, cfg in ipairs(temp_locked[displayorder]) do
      table.insert(self.player_titles[displayorder], cfg)
    end
  end
end

function social_module:get_title_data_by_id(id)
  return self._id_to_data[id]
end

function social_module:get_visitor_limit()
  local cfg_count = 0
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 28)
  if cfg and string.is_valid(cfg.paramstr) then
    local param_list = lua_str_split(cfg.paramstr, ",", true)
    cfg_count = param_list and param_list[3] or 7
  end
  return cfg_count
end

function social_module:set_target_uid(uid)
  self._target_uid = uid or 0
end

function social_module:_handle_passerby_request_list_notify()
  self._tbl_passerby_request = {}
  local requests = dic_to_table(CsSocialModuleUtil.GetAllPasserByRequest())
  for uid, request in pairs(requests) do
    self._tbl_passerby_request[uid] = social_module:_init_passerby_request(request)
  end
end

function social_module:_handle_passerby_request_change_notify(notify)
  if notify == nil then
    return
  end
  local is_send = false
  if notify.ChangeType == PasserByRequestChangeType.Add then
    self._tbl_passerby_request[notify.BriefInfo.Uid] = social_module:_init_passerby_request(notify.BriefInfo)
    lua_event_module:send_event(lua_event_module.event_type.on_add_passerby_request, notify)
  elseif notify.ChangeType == PasserByRequestChangeType.Change then
    is_send = true
    self._tbl_passerby_request[notify.BriefInfo.Uid] = social_module:_init_passerby_request(notify.BriefInfo)
  elseif notify.ChangeType == PasserByRequestChangeType.Remove then
    is_send = true
    self._tbl_passerby_request[notify.FromUid] = nil
  end
  if is_send then
    lua_event_module:send_event(lua_event_module.event_type.on_passerby_request_change_or_remove)
  end
end

function social_module:_init_passerby_request(request)
  if request == nil then
    return {}
  end
  local request_data = G.New("Social/PasserbyRequestData")
  request_data:init_with_server_data(request, social_module.friend_data_type.passerby_friend)
  return request_data
end

function social_module:get_all_passerby_request(ret_requests)
  ret_requests = ret_requests or {}
  for _, request in pairs(self._tbl_passerby_request) do
    if request.source_type ~= AddPasserBySourceType.Scan then
      table.insert(ret_requests, request)
    end
  end
  return ret_requests
end

function social_module:get_passerby_cfg()
  return self._passerby_cfg or {}
end

function social_module:get_to_friend_cfg(signal_strength)
  local cfgs = ExcelDataUtil.get_table(typeof(BPasserByToFriendCfg))
  if cfgs then
    for _, cfg in pairs(cfgs) do
      if signal_strength >= cfg.signalstartvalue and signal_strength <= cfg.signalendvalue then
        return cfg
      end
    end
  end
  return nil
end

function social_module:set_cur_friend_page_tog(tog_type)
  self._cur_friend_page_tog = tog_type
end

function social_module:get_cur_friend_page_tog()
  return self._cur_friend_page_tog
end

function social_module:get_offline_text(last_online_time)
  local second = TimeUtil.ServerUtcTimeSeconds - last_online_time
  if second < 0 then
    return ""
  end
  local time_text
  if 86400 <= second then
    local days = math.floor(second / 86400)
    time_text = string.format(UIUtil.get_text_by_id("Cook_CountDown1"), days)
  elseif 3600 <= second then
    local hours = math.floor(second / 3600)
    time_text = string.format(UIUtil.get_text_by_id("Cook_CountDown2"), hours)
  else
    local min = math.floor(second / 60)
    time_text = string.format(UIUtil.get_text_by_id("Cook_CountDown3"), min)
  end
  return UIUtil.get_text_by_id("FRIEND_ACTIVE_TIME", time_text) or ""
end

function social_module:_get_current_gather_load_config()
  local progress = CsSocialModuleUtil.GetGatherLoadRemainingPercentage()
  local show_limit = ExcelDataUtil.get_value(typeof(BPlayerCfg), 150).value / 100
  local warning_limit = ExcelDataUtil.get_value(typeof(BPlayerCfg), 151).value / 100
  if progress > show_limit then
    return self.gather_load_config[self.gather_load_state.high]
  end
  if progress > warning_limit then
    return self.gather_load_config[self.gather_load_state.medium]
  end
  if 0 < progress then
    return self.gather_load_config[self.gather_load_state.low]
  end
  return self.gather_load_config[self.gather_load_state.exhausted]
end

function social_module:get_current_gather_load_text()
  return UIUtil.get_text_by_id(self:_get_current_gather_load_config().text)
end

function social_module:get_current_gather_load_icon_path()
  return self:_get_current_gather_load_config().icon_path
end

function social_module:should_show_gather_load_info()
  return not level_module:is_cur_public_scene() and not player_module:is_local_player_scene_owner() and CsSocialModuleUtil.IsSelfInGather()
end

local independent_title_display_order = 2

local function _get_independent_title_cfg(title_id)
  if is_null(title_id) or title_id == 0 then
    return nil
  end
  local title_cfg = ExcelDataUtil.get_value(typeof(BPlayerTitleCfg), title_id)
  if not_null(title_cfg) and title_cfg.displayorder == independent_title_display_order then
    return title_cfg
  end
  return nil
end

local function _resolve_independent_title(title_cfg, player_gender_pref)
  if is_null(title_cfg) then
    return ""
  end
  local gender = social_module:_resolve_title_gender(title_cfg.titleid, player_gender_pref)
  gender = gender or player_gender_pref or CsLocalizationManagerUtil.GenderPreference or social_module.GENDER_TAG.MALE
  return TextMapUtils.ApplyGenderTag(title_cfg.playertitlename, gender)
end

function social_module:get_server_title()
  local cur_title_id_list = list_to_table(CsSocialModuleUtil.CurTitleIdList)
  local pre_title = ""
  local after_title = ""
  if table.count(cur_title_id_list) > 1 then
    local pre_title_id = cur_title_id_list[1]
    local after_title_id = cur_title_id_list[2]
    if is_null(pre_title_id) or is_null(after_title_id) then
      return pre_title, after_title
    end
    local independent_title_cfg = _get_independent_title_cfg(pre_title_id)
    if not_null(independent_title_cfg) then
      return independent_title_cfg.playertitlename, after_title
    end
    if table.count(social_module.player_titles) == 0 then
      social_module:get_player_title_data()
    end
    if 1000 < pre_title_id then
      local title_cfg = social_module.in_group_title_cfgs[pre_title_id]
      if title_cfg then
        pre_title = title_cfg.playertitlename
      end
    else
      for _, title in pairs(social_module.player_titles[0]) do
        if title.titleid == pre_title_id then
          pre_title = title.playertitlename
        end
      end
    end
    if 1000 < after_title_id then
      local title_cfg = social_module.in_group_title_cfgs[after_title_id]
      if title_cfg then
        after_title = title_cfg.playertitlename
      end
    else
      for _, title in pairs(social_module.player_titles[1]) do
        if title.titleid == after_title_id then
          after_title = title.playertitlename
        end
      end
    end
  end
  return pre_title, after_title
end

function social_module:get_self_display_title()
  local cur_title_id_list = list_to_table(CsSocialModuleUtil.CurTitleIdList)
  local pre_title_id = cur_title_id_list[1] or 0
  local independent_title_cfg = _get_independent_title_cfg(pre_title_id)
  if not_null(independent_title_cfg) then
    return _resolve_independent_title(independent_title_cfg)
  end
  local pre_title, after_title = social_module:get_server_title()
  local after_title_id = table.count(cur_title_id_list) >= 2 and cur_title_id_list[2] or 0
  return social_module:parse_display_title(pre_title, after_title, after_title_id)
end

function social_module:get_display_title_by_title_list(title_list, player_gender_pref)
  local pre_title = ""
  local after_title = ""
  local after_title_id = 0
  if table.count(title_list) >= 2 then
    local pre_title_id = title_list[1]
    after_title_id = title_list[2]
    if is_null(pre_title_id) or is_null(after_title_id) then
      return ""
    end
    local independent_title_cfg = _get_independent_title_cfg(pre_title_id)
    if not_null(independent_title_cfg) then
      return _resolve_independent_title(independent_title_cfg, player_gender_pref)
    end
    local pre_title_cfg = _get_title_cfg(pre_title_id)
    if pre_title_cfg then
      pre_title = pre_title_cfg.playertitlename
    end
    local after_title_cfg = _get_title_cfg(after_title_id)
    if after_title_cfg then
      after_title = after_title_cfg.playertitlename
    end
  end
  return social_module:parse_display_title(pre_title, after_title, after_title_id, player_gender_pref)
end

function social_module:_resolve_title_gender(after_title_id, player_gender_pref)
  local GT = social_module.GENDER_TAG
  if is_null(after_title_id) or after_title_id == 0 then
    return nil
  end
  local noun_gender = TextMapUtils.FindTitleGender(after_title_id)
  if is_null(noun_gender) then
    return nil
  end
  if noun_gender == GT.FOLLOW then
    local resolved = player_gender_pref or CsLocalizationManagerUtil.GenderPreference or GT.MALE
    return resolved
  end
  return noun_gender
end

function social_module:proto_gp_to_gender_tag(proto_gp)
  local GP = social_module.GENDER_PREF_PROTO
  local GT = social_module.GENDER_TAG
  if proto_gp == GP.FEMALE then
    return GT.FEMALE
  elseif proto_gp == GP.MALE then
    return GT.MALE
  end
  return nil
end

function social_module:get_display_title_by_player_info(player_info)
  if is_null(player_info) then
    return ""
  end
  return social_module:get_display_title_by_title_list(list_to_table(player_info.CurrentTitleList), social_module:proto_gp_to_gender_tag(player_info.GenderPreference))
end

function social_module:resolve_title_text(text, title_id)
  if not string.is_valid(text) then
    return text
  end
  local gender = social_module:_resolve_title_gender(title_id)
  gender = gender or CsLocalizationManagerUtil.GenderPreference or social_module.GENDER_TAG.MALE
  return TextMapUtils.ApplyGenderTag(text, gender)
end

function social_module:parse_display_title(pre_title, after_title, after_title_id, player_gender_pref)
  if not string.is_valid(pre_title) or not string.is_valid(after_title) then
    return ""
  end
  local gender = social_module:_resolve_title_gender(after_title_id, player_gender_pref)
  gender = gender or player_gender_pref or CsLocalizationManagerUtil.GenderPreference or social_module.GENDER_TAG.MALE
  pre_title = TextMapUtils.ApplyGenderTag(pre_title, gender)
  after_title = TextMapUtils.ApplyGenderTag(after_title, gender)
  local language_type_value = LocManagerIns:get_cur_lan_type()
  local format_str = "%s%s"
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerTitleLanguageCfg), language_type_value)
  if cfg and cfg.isaddwhitespace ~= 0 then
    format_str = "%s %s"
  end
  if cfg and cfg.isreverse ~= 0 then
    pre_title, after_title = after_title, pre_title
  end
  if language_type_value == LanguageType.LanguageTh then
    local pre_last_char = string.sub(pre_title, -1)
    local after_first_char = string.sub(after_title, 1, 1)
    if string.match(pre_last_char, "[A-Za-z]") or string.match(after_first_char, "[A-Za-z]") then
      format_str = "%s %s"
    end
  end
  return string.format(format_str, pre_title, after_title)
end

social_module.GenderDropdown = social_module.GenderDropdown or {}

local function _is_gendered_language(lan)
  return lan == LocType.LanType.LanguageFr or lan == LocType.LanType.LanguageDe or lan == LocType.LanType.LanguageEs or lan == LocType.LanType.LanguagePt or lan == LocType.LanType.LanguageRu or lan == LocType.LanType.LanguageIt
end

local _GDD = social_module.GenderDropdown

function _GDD.init(panel, on_changed_fn)
  if is_null(panel._dropdown_gender_preference) then
    return
  end
  panel._gender_dropdown_syncing = false
  panel:bind_callback(panel._dropdown_gender_preference, pack(panel, on_changed_fn))
end

function _GDD.refresh(panel)
  if is_null(panel._dropdown_gender_preference) then
    return
  end
  local cur_lan = LocManagerIns:get_cur_lan_type()
  if not _is_gendered_language(cur_lan) then
    UIUtil.set_active(panel._dropdown_gender_preference, false)
    return
  end
  UIUtil.set_active(panel._dropdown_gender_preference, true)
  panel._dropdown_gender_preference.options:Clear()
  
  local function add_option(text_id)
    local opt = Dropdown.OptionData()
    opt.text = UIUtil.get_text_by_id(text_id) or text_id
    panel._dropdown_gender_preference.options:Add(opt)
  end
  
  add_option("UI_SETTING_GENDER_MALE")
  add_option("UI_SETTING_GENDER_FEMALE")
  local GT = social_module.GENDER_TAG
  local pref = CsLocalizationManagerUtil.GenderPreference
  local new_val = pref == GT.FEMALE and 1 or 0
  panel._gender_dropdown_syncing = true
  panel._dropdown_gender_preference.value = new_val
  panel._dropdown_gender_preference:RefreshShownValue()
  panel._gender_dropdown_syncing = false
end

function _GDD.apply(index)
  local gameplay_settings = CsSettingManagerUtil.GameplaySettingsModule
  if is_null(gameplay_settings) or is_null(gameplay_settings.LocalizationConfig) then
    return
  end
  for _, setting_entry in pairs(list_to_table(gameplay_settings.LocalizationConfig.Entries)) do
    if setting_entry.entryType == ESettingEntryType.GenderPreference then
      setting_entry:Apply(index)
      CsSettingManagerUtil.SetEntryData(setting_entry.entryType, index)
      CsSettingManagerUtil.Save()
      return
    end
  end
end

function _GDD.on_preference_changed(panel, gender, refresh_preview_fn)
  if is_null(panel._dropdown_gender_preference) then
    return
  end
  if not panel._dropdown_gender_preference.gameObject.activeSelf then
    return
  end
  local GT = social_module.GENDER_TAG
  local new_val = gender == GT.FEMALE and 1 or 0
  if panel._dropdown_gender_preference.value ~= new_val then
    panel._gender_dropdown_syncing = true
    panel._dropdown_gender_preference.value = new_val
    panel._dropdown_gender_preference:RefreshShownValue()
    panel._gender_dropdown_syncing = false
  end
  refresh_preview_fn(panel)
end

return social_module or {}
