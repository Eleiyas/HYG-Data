local M = M or {}

local function _change_layout(args_tbl)
  if args_tbl == nil or #args_tbl < 1 then
    return
  end
  if args_tbl[1] == "mobile" then
    InputManagerIns:change_mode_type_by_gm(ActionType.ControlModeType.TouchScreen)
  elseif args_tbl[1] == "pc" then
    InputManagerIns:change_mode_type_by_gm(ActionType.ControlModeType.KeyboardWithMouse)
  elseif args_tbl[1] == "ps" then
    InputManagerIns:change_mode_type_by_gm(ActionType.ControlModeType.Joypad)
  end
end

local function _show_tips(args_tbl)
  if args_tbl == nil or #args_tbl < 1 then
    return
  end
  if 1 < #args_tbl then
    tips_info_data:set_delay_time(tonumber(args_tbl[2]))
  end
  EventCenter.Broadcast(EventID.LuaShowTips, args_tbl[1])
end

local function _open_mail_page(command)
  UIManagerInstance:open("UI/Mail/MailPage", nil)
end

local function _change_time(args_tbl)
  if args_tbl == nil or #args_tbl < 1 then
    return
  end
  local time = tonumber(args_tbl[1]) or -1
  if 0 <= time then
    DayTimeUtil.Instance.UseServerTime = false
    DayTimeUtil.Instance:SetTime(time)
  end
end

local function _do_lua(luaStr)
  if is_null(luaStr) then
    return
  end
  CsLuaManagerUtil.DoLuaStr(luaStr)
end

local function _test_social()
  UIManagerInstance:open("UI/Social/SocialPage", nil)
end

local function _test_setting()
  UIManagerInstance:open("UI/Setting/SettingPage", nil)
end

local function _test_tvshopping()
  local extra_data = {}
  extra_data.tab_type = tvshop_module.TabsType.TvShopTabsLuomi
  UIManagerInstance:open("UI/TVShopping/TVShoppingNewPage", extra_data)
end

local function _text_send_tutorial(tbl)
  CsTutorialModuleUtil.TriggerTutorialHistoryReq(tbl[1], tbl[2], tbl[3])
end

local function _test_tvshopping_haitao()
  local extra_data = {}
  extra_data.tab_type = tvshop_module.TabsType.TvShopTabsGold
  UIManagerInstance:open("UI/TVShopping/TVShoppingNewPage", extra_data)
end

local function _test_card_anim_page()
  UIManagerInstance:open("UI/TestCardAnimPage")
end

local function _test_download()
  ResourcesUtil.UseDownloadRes = true
end

local function _add_recipe_by_group_id(tbl)
  if tbl == nil or #tbl <= 0 then
    return
  end
  local group_id = tbl[1]
  group_id = tonumber(group_id)
  local ids = recipe_module:get_recipe_cfg_ids_by_group_id(group_id)
  if ids then
    for i, v in pairs(ids) do
      GMPro:send_gm("additem " .. v .. " " .. 1, true)
    end
  end
end

local function _test_record_red_point(tbl)
  if tbl == nil or #tbl <= 0 then
    return
  end
  local red_point_key = tonumber(tbl[1])
  if 1 < #tbl then
    local red_point_id = tonumber(tbl[2])
    red_point_module:record_with_id(red_point_key, red_point_id)
  else
    red_point_module:record(red_point_key)
  end
end

local function _test_delete_record_red_point(tbl)
  if tbl == nil or #tbl <= 0 then
    return
  end
  local red_point_key = tonumber(tbl[1])
  if 1 < #tbl then
    local red_point_id = tonumber(tbl[2])
    red_point_module:delete_record_with_id(red_point_key, red_point_id)
  else
    red_point_module:delete_record(red_point_key)
  end
end

local function _test_is_record_red_point(tbl)
  if tbl == nil or #tbl <= 0 then
    return
  end
  print(string.format("test0:%s test31:%s", tostring(math.get_bit(-1, 0)), tostring(math.get_bit(-1, 31))))
  local red_point_key = tonumber(tbl[1])
  local is_recoreded = false
  if 1 < #tbl then
    local red_point_id = tonumber(tbl[2])
    is_recoreded = red_point_module:is_recorded_with_id(red_point_key, red_point_id)
  else
    is_recoreded = red_point_module:is_recorded(red_point_key)
  end
  print("Test Is Recroded Key:" .. tostring(red_point_key) .. "is_recoreded:" .. tostring(is_recoreded))
end

local function _finish_now_task()
  local gm_msg = "request finish "
  local cs_get_func = SingletonManager.GetSingletonInstance
  local task_module = cs_get_func("miHoYo.HYG.NewTask.TaskModule")
  local cur_task_id = task_module.taskCfgData:GetCurGoingTaskId()
  GMPro:send_gm(gm_msg .. cur_task_id)
end

local function _set_packet_max_count(tbl)
  if tbl == nil or #tbl <= 0 then
    return
  end
end

local function _set_preview_model_id(tbl)
  if tbl == nil or #tbl <= 0 then
    return
  end
  ModelPreviewManagerIns:set_gm_model_id(tonumber(tbl[1]))
  GMPro:close_self()
end

local function _test_luca_heart()
  UINavigatorIns:open_luca_heart_page()
end

local function _tracking_recipe(tbl)
  if tbl == nil or #tbl <= 0 then
    return
  end
  local is_tracking = 0 < tonumber(tbl[2])
  tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.recipe, tonumber(tbl[1]), is_tracking, true)
  tracking_module:set_cur_track_type(tracking_module.track_type.feature)
end

local function _task_tips(tbl)
  EventCenter.Broadcast(EventID.OpenLuaUI, {
    uiType = 21,
    parameters = {
      tonumber(tbl[1]),
      tonumber(tbl[2]) > 0
    }
  })
end

local cmd_map = {
  changelayout = _change_layout,
  showtips = _show_tips,
  openmailpage = _open_mail_page,
  changetime = _change_time,
  social = _test_social,
  setting = _test_setting,
  tvshopping = _test_tvshopping,
  tvshoppinghaitao = _test_tvshopping_haitao,
  testdownload = _test_download,
  addrecipebygroupid = _add_recipe_by_group_id,
  testrecordredpoint = _test_record_red_point,
  testdelectrecordredpoint = _test_delete_record_red_point,
  testisrecordredpoint = _test_is_record_red_point,
  finishnowtask = _finish_now_task,
  setpacketmaxcount = _set_packet_max_count,
  setpreviewmodelid = _set_preview_model_id,
  testcardanimpage = _test_card_anim_page,
  sendtutorial = _text_send_tutorial,
  lucaheart = _test_luca_heart,
  trackingrecipe = _tracking_recipe,
  tasktips = _task_tips
}

local function run_cmd(command)
  if command == nil then
    return false
  end
  local str_tbl = lua_str_split(command, " ")
  if is_null(str_tbl) or #str_tbl <= 0 then
    return false
  end
  local command_name = str_tbl[1]
  command_name = string.lower(command_name)
  if command_name == "dolua" then
    local lua_str = string.gsub(command, "dolua", "")
    _do_lua(lua_str)
    return true
  end
  if is_null(cmd_map[command_name]) then
    return false
  end
  table.remove(str_tbl, 1)
  cmd_map[command_name](str_tbl)
  return true
end

M.run_cmd = run_cmd
return M
