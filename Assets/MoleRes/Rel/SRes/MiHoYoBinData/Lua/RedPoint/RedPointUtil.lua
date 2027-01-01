red_point_util = red_point_util or {}
red_point_util._cname = "red_point_util"
red_point_enum = {none = 0}
local _sub_results = {}
local _dirty_flags = {}
local _subsystem_keys = {
  "le_mi",
  "diy_recipe",
  "score",
  "codex",
  "mail",
  "memo",
  "tutorial",
  "anno",
  "custom_svc",
  "little_corner",
  "social_gift",
  "star_express",
  "crop_growth"
}
local _subsystem_fns = {}
local _mobile_priority

local function _get_mobile_priority(red_point_type)
  if _mobile_priority == nil then
    _mobile_priority = {
      [RedPointType.GiftRP] = 1,
      [RedPointType.StrongRP] = 2,
      [RedPointType.NumRP] = 3,
      [RedPointType.WeakRP] = 4,
      [RedPointType.UnlockRP] = 5,
      [RedPointType.NewRp] = 5,
      [RedPointType.None] = 6
    }
  end
  return _mobile_priority[red_point_type] or 99
end

local function _ensure_fns()
  if _subsystem_fns.le_mi then
    return
  end
  
  function _subsystem_fns.le_mi()
    return red_point_util:le_mi_red_point_state()
  end
  
  function _subsystem_fns.diy_recipe()
    return red_point_util:diy_group_recipe_state()
  end
  
  function _subsystem_fns.score()
    return red_point_util:score_system_red_point_state()
  end
  
  function _subsystem_fns.codex()
    return red_point_util:get_codex_red_point_state()
  end
  
  function _subsystem_fns.mail()
    return red_point_util:system_mail_red_point_state()
  end
  
  function _subsystem_fns.memo()
    return red_point_util:memo_red_point_state()
  end
  
  function _subsystem_fns.tutorial()
    return red_point_util:tutorial_red_point_state()
  end
  
  function _subsystem_fns.anno()
    return red_point_util:anno_notice_important_red_point_state()
  end
  
  function _subsystem_fns.custom_svc()
    return red_point_util:get_custom_service_red_point_state()
  end
  
  function _subsystem_fns.little_corner()
    return little_corner_module:get_little_corner_reward_red_dot_state()
  end
  
  function _subsystem_fns.social_gift()
    return red_point_util:social_gift_red_point_state()
  end
  
  function _subsystem_fns.star_express()
    return red_point_util:star_express_red_point_state()
  end
  
  function _subsystem_fns.crop_growth()
    return red_point_util:crop_growth_red_point_state()
  end
end

function red_point_util:mark_mobile_red_point_state_dirty(key)
  if key then
    _dirty_flags[key] = true
  else
    for _, k in ipairs(_subsystem_keys) do
      _dirty_flags[k] = true
    end
  end
end

function red_point_util:mobile_red_point_state()
  _ensure_fns()
  for _, key in ipairs(_subsystem_keys) do
    if _dirty_flags[key] or _sub_results[key] == nil then
      local t, n = _subsystem_fns[key]()
      _sub_results[key] = {
        t,
        n or 0
      }
      _dirty_flags[key] = false
    end
  end
  local best_type = RedPointType.None
  local best_num = 0
  local best_priority = _get_mobile_priority(RedPointType.None)
  for _, key in ipairs(_subsystem_keys) do
    local r = _sub_results[key]
    local priority = _get_mobile_priority(r[1])
    if best_priority > priority then
      best_type = r[1]
      best_num = r[2]
      best_priority = priority
    end
    if best_priority == 0 then
      break
    end
  end
  return best_type, best_num
end

function red_point_util:get_mobile_red_point_priority(red_point_type)
  return _get_mobile_priority(red_point_type)
end

function red_point_util:le_mi_red_point_state()
  local need_show_red_point = le_mi_achievement_module:get_le_mi_app_red_point_state()
  if need_show_red_point then
    return RedPointType.GiftRP
  end
  return RedPointType.None
end

function red_point_util:collection_red_point_state()
  local cfgs = collection_module:get_all_time_diary_config()
  for group_id, _ in pairs(cfgs) do
    if collection_module:get_time_diary_group_red_show_state(group_id) then
      return RedPointType.StrongRP
    end
  end
  return RedPointType.None
end

function red_point_util:memo_red_point_state()
  if OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateTaskBoard) and CsMemoModuleUtil.IsShowHUDRedPoint() then
    return RedPointType.StrongRP
  end
  return RedPointType.None
end

function red_point_util:tutorial_red_point_state()
  if not (OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateTutorial) and red_point_module:is_recorded_with_id(red_point_module.red_point_type.moblie_phone_new_app, OpenStateType.OpenStateTutorial)) or tutorial_module == nil or tutorial_module.tutorial_items_data == nil then
    return RedPointType.None
  end
  if tutorial_module:has_any_red_point() then
    return RedPointType.StrongRP
  end
  return RedPointType.None
end

function red_point_util:crop_growth_red_point_state()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStatePhonePlanting) then
    return RedPointType.None
  end
  if crop_growth_module:is_can_upgrade() then
    return RedPointType.GiftRP
  end
  return RedPointType.None
end

function red_point_util:anno_notice_important_red_point_state()
  if CsGameManagerUtil.useSDKLogin and CsMiHoYoSDKManagerUtil.isAnnoImportantRedPoint then
    return RedPointType.NewRp
  end
  return RedPointType.None
end

function red_point_util:anno_notice_red_point_state()
  if CsGameManagerUtil.useSDKLogin and CsMiHoYoSDKManagerUtil.isAnnoRedPoint then
    return RedPointType.NewRp
  end
  return RedPointType.None
end

function red_point_util:get_custom_service_red_point_state()
  if CsGameManagerUtil.useSDKLogin and CsMiHoYoSDKManagerUtil.HasInfoRedPoint(red_point_module.sdk_red_point_type.normal, red_point_module.sdk_content_id.custom_service) then
    return RedPointType.WeakRP
  end
  return RedPointType.None
end

function red_point_util:score_system_red_point_state()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateHouseScore) then
    return RedPointType.None
  end
  local room_score_type = 1
  local can_auth_levels = list_to_table(CsScoreSystemModuleUtil.GetCanAuthScoreLst(room_score_type))
  if 0 < #can_auth_levels then
    return RedPointType.StrongRP
  end
  return RedPointType.None
end

function red_point_util:social_red_point_state()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFriendSystem) then
    return RedPointType.None
  end
  local request_red_point_type = RedPointUtil.find_friend_request_red_point_state()
  local friend_chat_red_point_type, red_num = RedPointUtil.friend_chat_red_point_state()
  if friend_chat_red_point_type ~= RedPointType.None then
    return friend_chat_red_point_type, red_num
  end
  if request_red_point_type ~= RedPointType.None then
    return request_red_point_type, 0
  end
  return red_point_util:passerby_recv_signal_record_red_point_state(), 0
end

function red_point_util:social_gift_red_point_state()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFriendSystem) then
    return RedPointType.None
  end
  if CsSocialModuleUtil.HasPendingSocialGift() then
    return RedPointType.GiftRP
  end
  return RedPointType.None
end

function red_point_util:star_express_red_point_state()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateStarExpress) then
    return RedPointType.None
  end
  return star_express_module:get_entrance_red_point_type()
end

function red_point_util:passerby_recv_signal_record_red_point_state()
  if CsSocialModuleUtil.IsShowPasserbyRecvSignalRecordRed() then
    return RedPointType.StrongRP
  end
  return RedPointType.None
end

function red_point_util:find_friend_request_red_point_state()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFriendSystem) then
    return RedPointType.None
  end
  local friend_request_op_request_list = social_module:get_friend_request_tbl()
  if 0 < #friend_request_op_request_list or 0 < CsSocialModuleUtil.GetAllPasserByRequestNum() then
    return RedPointType.StrongRP
  end
  return RedPointType.None
end

function red_point_util:friend_chat_red_point_state()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFriendSystem) then
    return RedPointType.None, 0
  end
  local gift_red_point_type = red_point_util:social_gift_red_point_state()
  if gift_red_point_type ~= RedPointType.None then
    return gift_red_point_type, 0
  end
  local red_num = 0
  local all_friend = social_module:get_friend_info_tbl()
  for _, friend_info in ipairs(all_friend) do
    if friend_info:get_read_sequence() < friend_info:get_max_sequence() then
      red_num = red_num + (friend_info:get_max_sequence() - friend_info:get_read_sequence())
    end
  end
  if red_num <= 0 then
    return RedPointType.None, 0
  end
  return RedPointType.NumRP, math.min(red_num, chat_module.chat_red_max_num)
end

function red_point_util:friend_chat_item_red_point_state(friend_data)
  if not (not is_null(friend_data) and friend_data.uid) or not (friend_data.uid > 0) then
    return RedPointType.None, 0
  end
  if CsSocialModuleUtil.HasPendingSocialGiftFromSender(friend_data.uid) then
    return RedPointType.GiftRP, 0
  end
  local red_num = friend_data.max_sequence - friend_data.read_sequence
  if 0 < red_num then
    return RedPointType.NumRP, red_num
  end
  return RedPointType.None, 0
end

function red_point_util:system_mail_red_point_state()
  local mail_type = mail_full_module:get_new_mail_summary(mail_full_module.Source.Mail)
  local letter_type = mail_full_module:get_new_mail_summary(mail_full_module.Source.Letter)
  if _get_mobile_priority(letter_type) < _get_mobile_priority(mail_type) then
    return letter_type, 0
  end
  return mail_type, 0
end

function red_point_util:diy_group_recipe_state()
  return RedPointType.None
end

function red_point_util:get_memo_red_state(tab_type)
  if CsMemoModuleUtil.IsShowTabRedPoint(tab_type) then
    return RedPointType.StrongRP
  end
  return RedPointType.None
end

function red_point_util:get_codex_red_point_state()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateBiologyHandbook) then
    return RedPointType.None
  end
  if codex_module:has_reward_items() then
    return RedPointType.GiftRP
  end
  return RedPointType.None
end

function red_point_util:car_upgrade_red_point_state()
  local cur_level = CsStarSeaManagerV2Util.GetCarLevel()
  local next_level = (cur_level or 0) + 1
  local level_cfg = ExcelDataUtil.get_value(typeof(BStellarSeaCarUpgradeCfg), next_level)
  if is_null(level_cfg) then
    return RedPointType.None
  end
  local need_num = level_cfg.costnum or 0
  local item_num = back_bag_module and back_bag_module:get_item_num(level_cfg.costitemid) or 0
  local has_enough = need_num <= item_num
  if has_enough then
    return RedPointType.WeakRP
  end
  return RedPointType.None
end

function red_point_util:get_player_visit_history_red_point_state()
  local record_infos = player_visit_module:get_player_visit_list()
  for _, v in pairs(record_infos) do
    if not red_point_module:is_recorded_with_id(red_point_module.red_point_type.player_new_visit_record, v.VisitTimestamp) then
      return RedPointType.NewRp
    end
  end
  return RedPointType.None
end

function red_point_util:get_galacti_bazaar_reward_red_point_state()
  local startup_reward_taken = CsSceneActivityModuleUtil.IsBazzarStartupRewardTaken()
  if not startup_reward_taken then
    if galactic_bazaar_module:has_startup_point_reward_can_take() then
      return RedPointType.GiftRP
    end
    local all_task_completed = true
    local tmp_startup_missions = galactic_bazaar_module:get_startup_tasks()
    for k, task in pairs(tmp_startup_missions) do
      if not task.IsCompleted then
        all_task_completed = false
        break
      end
    end
    if all_task_completed then
      return RedPointType.StrongRP
    end
    local new_completed_startup_tasks = galactic_bazaar_module:get_new_completed_startup_task()
    if new_completed_startup_tasks and next(new_completed_startup_tasks) ~= nil then
      return RedPointType.StrongRP
    end
    return RedPointType.None
  end
  if galactic_bazaar_module:has_daily_task_reward_can_take() then
    return RedPointType.GiftRP
  end
  return RedPointType.None
end

return red_point_util
