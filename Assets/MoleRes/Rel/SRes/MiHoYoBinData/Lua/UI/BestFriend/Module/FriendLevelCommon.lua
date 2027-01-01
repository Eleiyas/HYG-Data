friend_level_module = friend_level_module or {}
friend_level_module.good_friend_interact_record_cls = "UI/Social/PlayerIntimacyGoodFriendInfo"
friend_level_module.best_friend_interact_record_cls = "UI/Social/PlayerIntimacyBestFriendInfo"
friend_level_module.friend_interact_record_cls = friend_level_module.good_friend_interact_record_cls
friend_level_module.best_friend_banner_cls = "UI/BestFriend/BestFriendBannerItem"
friend_level_module.player_intimacy_loading_page_path = "UI/Social/PlayerIntimacyLoadingPage"
friend_level_module.player_intimacy_star_select_dialog_path = "UI/Social/PlayerIntimacyStarSelectDialog"
friend_level_module.best_friend_boating_entrance_page_path = "UI/Friend/EntrancePage"

function friend_level_module:open_player_intimacy_loading_page(args)
  UIManagerInstance:open(friend_level_module.player_intimacy_loading_page_path, args)
end

function friend_level_module:close_player_intimacy_loading_page()
  local page = UIManagerInstance:is_show(friend_level_module.player_intimacy_loading_page_path)
  if page then
    page:close_self()
  end
end

function friend_level_module:open_player_intimacy_star_select_dialog(args)
  UIManagerInstance:open(friend_level_module.player_intimacy_star_select_dialog_path, args)
end

function friend_level_module:close_player_intimacy_star_select_dialog()
  local dialog = UIManagerInstance:is_show(friend_level_module.player_intimacy_star_select_dialog_path)
  if dialog then
    dialog:close_self()
  end
end

function friend_level_module:open_best_friend_boating_entrance_page()
  UIManagerInstance:open(friend_level_module.best_friend_boating_entrance_page_path)
end

function friend_level_module:close_best_friend_boating_entrance_page()
  local page = UIManagerInstance:is_in_stack(friend_level_module.best_friend_boating_entrance_page_path)
  if page then
    page:close_self()
  end
end

function friend_level_module:open_friend_interact_record(friend_data, force_record_page)
  if not friend_data or not social_module:is_friend(friend_data.uid) then
    return
  end
  local cls = friend_data:is_best_friend() and friend_level_module.best_friend_interact_record_cls or friend_level_module.good_friend_interact_record_cls
  friend_level_module.force_record_page_once = force_record_page == true
  UIManagerInstance:open(cls, friend_data)
end

friend_level_module.pending_new_unlock_uids = friend_level_module.pending_new_unlock_uids or {}

function friend_level_module:mark_new_moonlet_unlock(uid)
  if uid == nil then
    return
  end
  friend_level_module.pending_new_unlock_uids[uid] = true
end

function friend_level_module:has_pending_new_unlock(uid)
  return uid ~= nil and friend_level_module.pending_new_unlock_uids[uid] == true
end

function friend_level_module:consume_new_unlock(uid)
  if uid == nil then
    return
  end
  friend_level_module.pending_new_unlock_uids[uid] = nil
end

friend_level_module.friend_social_page_open_type = {
  Normal = 0,
  SelectFriend = 1,
  OpenBFSpace = 2
}

function friend_level_module:check_has_best_friend(friend_tbl)
  if not friend_tbl then
    return false
  end
  for i, v in pairs(friend_tbl) do
    if v:is_best_friend() then
      return true
    end
  end
  return false
end

function friend_level_module:check_can_request_best(friend_data)
  if not friend_data then
    return false
  end
  if friend_data:is_best_friend() then
    return false
  end
  local moonlets = friend_data:get_moonlets()
  if not moonlets then
    return false
  end
  local limit_value = ExcelDataUtil.get_value(typeof(BPlayerCfg), 146).value
  local current_value = moonlets.Count
  return limit_value <= current_value
end

function friend_level_module:check_reach_best_friend_limit()
  local limit_value = ExcelDataUtil.get_value(typeof(BPlayerCfg), 145).value
  local best_friend_count = social_module:get_best_friend_count()
  return limit_value <= best_friend_count
end

function friend_level_module:get_friendship_level_count()
  local level = 0
  while level < 100 do
    local cur_value = CsSocialModuleUtil.GetNeedFriendShipByLevel(level)
    local next_value = CsSocialModuleUtil.GetNeedFriendShipByLevel(level + 1)
    if cur_value >= next_value then
      return level
    end
    level = level + 1
  end
  return level
end

function friend_level_module:get_progress_for_level(friend_data, level_index)
  if is_null(friend_data) then
    return 0
  end
  local moonlets = friend_data:get_moonlets()
  local completed_count = moonlets and moonlets.Count or 0
  if level_index < completed_count then
    return 1
  end
  if level_index > completed_count then
    return 0
  end
  return self:get_progress_to_next_level(friend_data)
end

function friend_level_module:get_progress_to_next_level(friend_data)
  if not friend_data then
    return 0
  end
  local moonlets = friend_data:get_moonlets()
  if is_null(moonlets) then
    return 0
  end
  local starling = friend_data:get_current_starling()
  if is_null(starling) then
    return 0
  end
  local cur_level = moonlets.Count
  local base_value = CsSocialModuleUtil.GetNeedFriendShipByLevel(cur_level)
  local target_value = CsSocialModuleUtil.GetNeedFriendShipByLevel(cur_level + 1)
  local need_value = target_value - base_value
  if need_value <= 0 then
    return 1
  end
  local cur_value = starling.TotalPoint or 0
  return cur_value / need_value
end

function friend_level_module:get_progress_to_bestie(friend_data)
  if not friend_data then
    return 0
  end
  local moonlets = friend_data:get_moonlets()
  local starling = friend_data:get_current_starling()
  if is_null(moonlets) or is_null(starling) then
    return 0
  end
  local limit_value = ExcelDataUtil.get_value(typeof(BPlayerCfg), 146).value
  local target_value = CsSocialModuleUtil.GetNeedFriendShipByLevel(limit_value)
  if target_value == 0 then
    return 0
  end
  local base_value = CsSocialModuleUtil.GetNeedFriendShipByLevel(moonlets.Count)
  return (base_value + (starling.TotalPoint or 0)) / target_value
end

function friend_level_module:check_is_reach_pin_limit(friend_data)
  if not friend_data then
    return false
  end
  local moment_list = friend_data.moment_list
  if not moment_list then
    return false
  end
  local moment_tbl = list_to_table(moment_list)
  local pin_count = 0
  for i, v in pairs(moment_tbl) do
    local is_permanent = CsSocialModuleUtil.GetIsPermanentMoment(v.MomentId)
    if v.IsPin and not is_permanent then
      pin_count = pin_count + 1
    end
  end
  local limit_value = ExcelDataUtil.get_value(typeof(BPlayerCfg), 162).value
  return pin_count >= limit_value
end

function friend_level_module:check_is_permanent_moment(moment_id)
end

function friend_level_module:check_summary_unlocked(friend_data)
  if not friend_data then
    return false
  end
  local moonlets = friend_data:get_moonlets()
  if is_null(moonlets) then
    return false
  end
  return moonlets.Count > 0
end

function friend_level_module:get_moment_display_text(moment_data)
  if is_null(moment_data) then
    return ""
  end
  local text = moment_data.MomentCustomName
  if not string.is_valid(text) then
    local desc = CsSocialModuleUtil.GetSharedMomentKeepingGroupDesc(moment_data.MomentId)
    if desc then
      text = desc:ToStringExplicit()
    end
  end
  if string.is_valid(text) and not_null(moment_data.LogData) then
    return CsSocialModuleUtil.FormatDesc(text, moment_data.LogData)
  end
  return text or ""
end

function friend_level_module:find_latest_moment_by_config_id(moment_list, moment_config_id)
  if not moment_config_id or moment_config_id == 0 or is_null(moment_list) then
    return nil
  end
  local ref_config = CsSocialModuleUtil.GetSharedMomentConfig(moment_config_id)
  if is_null(ref_config) then
    return nil
  end
  local target_group = ref_config.Group
  local latest_moment
  local latest_time = 0
  for _, moment in ipairs(moment_list) do
    local config = CsSocialModuleUtil.GetSharedMomentConfig(moment.MomentId)
    if not is_null(config) and config.Group == target_group and string.is_valid(moment.MomentPhotoUrl) then
      local moment_time = moment.MomentTime or 0
      if latest_time <= moment_time then
        latest_time = moment_time
        latest_moment = moment
      end
    end
  end
  return latest_moment
end

function friend_level_module:open_interact_photo_info(moment_data, friend_uid)
  if is_null(moment_data) or not string.is_valid(moment_data.MomentPhotoUrl) then
    return
  end
  UIManagerInstance:open("UI/Social/PlayerInteractPhotoInfo", {moment_data = moment_data, friend_uid = friend_uid})
end

lua_module_mgr:require("UI/BestFriend/Module/FriendInteractRecordViewCommon")
return friend_level_module or {}
