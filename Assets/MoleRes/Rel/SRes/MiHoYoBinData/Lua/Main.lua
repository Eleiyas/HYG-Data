require("Debug/EmmyLuaDebug")
require("Global/Global")

local function open_materail_star_explore_view(args)
  Logger.Log("TestDrive界面")
  UIManagerInstance:open("UI/MaterialStarExplore/MaterialStarExplorePage")
end

local function open_materail_star_tips(args)
end

local function open_star_sea_level_tips(args)
  if not is_null(args) then
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.star_sea_level_tip, args)
  end
end

local function open_star_sea_unlock_island_tips(args)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.star_sea_unlock_tip, args)
end

local function show_fortune_wheel_tips(args)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.fortune_wheel_tip, args)
end

local function show_galactic_bazaar_daily_mission_tip(args)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.galactic_bazaar_daily_mission_tip, args)
end

local function show_star_express_main_tip(args)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.star_express_main_tip, args)
end

local function open_star_sea_get_coin_tips(args)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.star_sea_get_star_coin_tip, args)
end

local function show_star_sea_encounter_tip(encounterText)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.star_sea_encounter_tip, encounterText)
end

local function show_spring_festival_tassel_tip(group_id)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.spring_festival_tassel_tip, group_id)
end

local function open_ui_by_name(target)
  Logger.Log("收到打开UIcmd信息")
  if galactic_bazaar_module:get_match_state_to_open_tool() then
    UIUtil.show_tips_by_text_id("RhythmShow_Tips1")
    return
  end
  recipe_module:set_is_tool_table_state(true)
  recipe_module:open_diy_handbook_new_page()
end

local function open_text_inspection_report(context)
  UIManagerInstance:open("UI/CommonUI/TextInspectionReportDialog", context)
end

local function open_confirm_popup(confirm_popup_content)
  Logger.Log("调用 ConfirmDialog")
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(confirm_popup_content.infoTxt, confirm_popup_content.yesTxt, confirm_popup_content.noTxt, confirm_popup_content.titleTxt)
  popup:set_callbacks(confirm_popup_content.yesAction, confirm_popup_content.noAction, confirm_popup_content.closeAction)
  popup:set_style(confirm_popup_content.style)
  popup:set_item(confirm_popup_content.itemIconPath, confirm_popup_content.itemCurrentNumber, confirm_popup_content.itemMaxNumber, confirm_popup_content.iconInfo)
  if confirm_popup_content.isUnique then
    popup:show_unique()
  else
    popup:show()
  end
end

local function open_general_text_input_popup(popup_content)
  Logger.Log("调用 GeneralTextInputDialog")
  local content = {
    tip_txt = popup_content.tipTxt,
    title_txt = popup_content.titleText,
    confirm_text = popup_content.confirmText,
    confirm_callback = popup_content.confirmAction,
    close_callback = popup_content.closeAction,
    show_close_btn = popup_content.showCloseBtn
  }
  UIManagerInstance:open("UI/GeneralTextInput/GeneralTextInputDialog", content)
end

local function open_countdown_page(countdown_context)
  local context = {
    limit_time = countdown_context.limitTime,
    timeout_callback = countdown_context.timeoutCallback,
    info = countdown_context.info
  }
  UIManagerInstance:open("UI/CountDown/CountdownPage", context)
end

local function open_hand_book_page()
  Logger.Log("打开HandBookPage")
  UIManagerInstance:open("UI/HandBook/HandBookPage")
end

local function open_init_player_world(data)
  local page = UIManagerInstance:is_show("UI/InitPlayer/InitPlayerPage")
  if page then
    page:set_extra_data(data)
    page:set_active(true)
  else
    UIManagerInstance:open("UI/InitPlayer/InitPlayerPage", data)
  end
end

local function _close_loading_page_if_show(page_path)
  local page = UIManagerInstance:is_show(page_path)
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function _close_other_loading_pages(current_page_path)
  if current_page_path ~= "UI/Loading/LoadingPage" then
    _close_loading_page_if_show("UI/Loading/LoadingPage")
  end
end

local function _open_unified_loading(data)
  _close_other_loading_pages("UI/Loading/LoadingPage")
  local page = UIManagerInstance:is_show("UI/Loading/LoadingPage")
  if page == nil then
    UIManagerInstance:open("UI/Loading/LoadingPage", data)
  else
    page:_restart_loading(data)
  end
end

local function _close_unified_loading(arg)
  local page = UIManagerInstance:is_show("UI/Loading/LoadingPage")
  if page ~= nil then
    if arg and arg.close_callback then
      page._close_callback = arg.close_callback
    end
    page:_quit_loading()
  elseif arg and arg.close_callback then
    arg.close_callback()
  end
end

local function _normalize_simple_loading_data(data)
  data = data or {}
  data.mode = common_ui_module.loading_mode.simple
  data.progressMode = data.progressMode or common_ui_module.loading_progress_mode.auto
  data.closePolicy = data.closePolicy or common_ui_module.loading_close_policy.fast_forward_then_close
  data.showProgress = data.showProgress ~= false
  if data.duration == nil or data.duration <= 0 then
    data.duration = 3.0
  end
  if data.open_callback ~= nil and data.onEnterPage == nil then
    data.onEnterPage = data.open_callback
  end
  return data
end

local function _normalize_star_explore_loading_data(data)
  data = data or {}
  data.mode = common_ui_module.loading_mode.star_explore
  data.isStarExploreLoading = true
  data.style = data.style or "star_explore"
  if data.duration ~= nil and data.duration > 0 then
    data.progressMode = common_ui_module.loading_progress_mode.auto
    data.closePolicy = data.closePolicy or common_ui_module.loading_close_policy.auto
  else
    data.progressMode = data.progressMode or common_ui_module.loading_progress_mode.external
    data.closePolicy = data.closePolicy or common_ui_module.loading_close_policy.external
  end
  return data
end

local function open_loading_scene(data)
  _open_unified_loading(data)
end

local function close_loading_scene()
  local page = UIManagerInstance:get_window_by_class("UI/Loading/LoadingPage")
  if page == nil then
    return
  end
  EventCenter.Broadcast(EventID.LuaShowCommonTransitionOut, nil)
  UIManagerInstance:close(page.guid)
end

local function open_simple_loading(data)
  _open_unified_loading(_normalize_simple_loading_data(data))
end

local function close_simple_loading(arg)
  _close_unified_loading(arg)
end

local function open_star_explore_loading(data)
  _open_unified_loading(_normalize_star_explore_loading_data(data))
end

local function close_star_explore_loading(arg)
  _close_unified_loading(arg)
end

local function open_detect_action_page(data)
  UIManagerInstance:open("UI/DetectBottomActionPage", data)
end

local function open_main_page(args)
  if not CsStarSeaUtil.IsCurrentSceneStarSea() then
    UIManagerInstance:open("UI/MainPage/MainPage", args)
  end
  UIManagerInstance:open("UI/HUDInfo/HUDInfoPage")
  UIManagerInstance:open("UI/ClickScene")
  UIManagerInstance:pre_open("UI/NetState/PayWaitPage")
  local guid, overhead_scene_page = UIManagerInstance:open("UI/Scene/SceneUIManagerPage")
  scene_ui_manager:set_scene_page(overhead_scene_page)
  scene_ui_manager:register_global_events()
  common_ui_module:load_bg_background_board()
end

local function open_or_hide_empty_main_page(active)
  if active then
    UIManagerInstance:open("UI/MainPage/EmptyMainPage")
  else
    local page = UIManagerInstance:is_show("UI/MainPage/EmptyMainPage")
    if page ~= nil and page.is_active then
      UIManagerInstance:close(page.guid)
    end
  end
end

local function open_or_hide_empty_page(active)
  if active then
    UIManagerInstance:open("UI/MainPage/EmptyPage")
  else
    local page = UIManagerInstance:is_in_stack("UI/MainPage/EmptyPage")
    if page ~= nil then
      UIManagerInstance:close(page.guid)
    end
  end
end

local function open_or_hide_free_look_empty_page(active)
  if active then
    UIManagerInstance:open("UI/MainPage/EmptyPage", {allow_free_look = true})
  else
    local page = UIManagerInstance:is_in_stack("UI/MainPage/EmptyPage")
    if page ~= nil then
      UIManagerInstance:close(page.guid)
    end
  end
end

local function open_coffee_rp_page(payload)
  if payload == nil then
    return
  end
  if payload.value1 ~= true then
    local page = UIManagerInstance:is_show("UI/CoffeeRpUI/CoffeeRpUIAllPage")
    if page ~= nil and page.is_active then
      UIManagerInstance:close(page.guid)
    end
    return
  end
  UIManagerInstance:open("UI/CoffeeRpUI/CoffeeRpUIAllPage", {
    context_kind = payload.value2 or 0,
    primary_order_id = payload.value3 or 0,
    target_guid = payload.value4 or 0,
    order_ids = list_to_table(payload.value5)
  })
end

local function open_photo_show_page(args)
  CsCameraManagerUtil.CreatePicture(false, function(guid)
    local sprite = CsCameraManagerUtil.GetPhoto(guid)
    if is_null(sprite) == false then
      local data = {
        mode = photo_module.PreviewMode.DinePhoto,
        sprite = sprite,
        guid = guid,
        action = args
      }
      UIManagerInstance:open("UI/Photography/PhotoPreviewPage", data)
    end
  end)
end

local function open_gallery_board_page(tank_id)
  UIManagerInstance:open("UI/Museum/MuseumLivingthingShowPage", tank_id)
end

local function open_function_building_hud_page(args)
  UIManagerInstance:open("UI/FunctionBuilding/FunctionBuildingHUDPage", args)
end

local function open_function_building_free_edit_page(args)
  UIManagerInstance:open("UI/FunctionBuilding/FunctionBuildingFreeEditPage", args)
end

local function open_house_upgrade_page(args)
  UIManagerInstance:open("UI/HouseUpgrade/HouseUpgradePage", args)
end

local function open_map_page(args)
  UIManagerInstance:open("UI/Map/MapPage", args)
end

local function open_test_map_page(args)
  if args and args.map_mode == 2 then
    UIManagerInstance:open("UI/Map/TeleportMap/TeleportMapPage", args)
  else
    UIManagerInstance:open("UI/Map/TestMapPage", args)
  end
end

local function open_nickname_page(args)
  UIManagerInstance:open("UI/Npc/NickNamePage", args)
end

local function open_blank_page(args)
  local page = UIManagerInstance:is_show("UI/Performance/BlankPage")
  if page then
    if args ~= nil and args.onShow ~= nil then
      args.onShow()
    end
  else
    UIManagerInstance:open("UI/Performance/BlankPage", args)
  end
end

local function open_function_building_customer_page(args)
  UIManagerInstance:open("UI/FunctionBuilding/FunctionBuildingCustomerPage", args)
end

local function close_blank_page(args)
  local page = UIManagerInstance:get_window_by_class("UI/Performance/BlankPage")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function open_scene_activity_blank_page(args)
  UIManagerInstance:open("UI/GalacticBazaar/SceneActivityBlankPage", args)
end

local function close_scene_activity_blank_page(args)
  local page = UIManagerInstance:get_window_by_class("UI/GalacticBazaar/SceneActivityBlankPage")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function open_edit_name_popup(args)
  UIManagerInstance:open("UI/FunctionBuilding/FunctionBuildingEditNamePopup", args)
end

local function open_function_building_manage_page(args)
  UIManagerInstance:open("UI/FunctionBuilding/FunctionBuildingManagePage", args)
end

local function open_function_building_manage_page_new(args)
  UIManagerInstance:open("UI/FunctionBuilding/Manage/FunctionBuildingManagePageNew", args)
end

local function open_npc_house_build_page(args)
  local npc_id = args
  local _, page = UIManagerInstance:open("UI/NpcHouseUpgrade/NpcHouseUpgradePage", npc_id)
  Logger.Log("OpenNpcHouseBuildPage NpcID:" .. tostring(npc_id))
end

local function open_npc_house_upgrade_page(args)
  local _, page = UIManagerInstance:open("UI/NpcHouseUpgrade/NpcHouseUpgradePage")
end

local function open_npc_house_co_build_record_dialog(args)
  local npc_id = args
  local _, page = UIManagerInstance:open("UI/NpcHouseUpgrade/NpcHouseBuildRecordDialog", npc_id)
end

local function open_get_reason_tips_page(args)
  UIManagerInstance:open("UI/NpcInvite/GetReasonTipsPage", args)
end

local function open_npc_invite_success_tips_page(args)
  UIManagerInstance:open("UI/NpcInvite/NpcInviteSuccessTipsPage", args)
end

local function open_select_invitation_reason_page(args)
  UIManagerInstance:open("UI/NpcInvite/SelectInvitationReasonPage", args)
end

local function open_npc_settle_select_page(args)
  UIManagerInstance:open("UI/NpcInvite/NpcSettleSelectPage", args)
end

local function open_black_screen_view(args)
  UIManagerInstance:open("UI/BlackScreen/BlackScreenView", args)
end

local function prepare_black_screen_view(args)
  UIManagerInstance:pre_open("UI/BlackScreen/BlackScreenView", args)
end

local function open_passport_page(args)
  UIManagerInstance:open("UI/Passport/PassportPage")
end

local function open_main_star_name_page(args)
  star_friend_social_module:open_main_star_name_page()
end

local function open_photography_page(args)
  UIManagerInstance:open("UI/Photography/PhotographyPage", args)
end

local function open_cutscene_page(args)
  local _, page = UIManagerInstance:open("UI/CutscenePage", args)
  if page ~= nil and page.is_active and args ~= nil then
    page:set_extra_data(nil)
    args()
  end
end

local function open_planet_memoirs_page(args)
  UIManagerInstance:open("UI/PlanetMemoirs/PlanetMemoirsPage", args)
end

local function close_planet_memoirs_page(args)
  local page = UIManagerInstance:is_show("UI/PlanetMemoirs/PlanetMemoirsPage")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function open_gemstone_transition_info(args)
  UIManagerInstance:open("UI/Gemstone/GemstoneTransitionInfo", args)
end

local function open_npc_move_house_page(args)
  UIManagerInstance:open("UI/NpcHouseMove/NpcMoveHousePage")
end

local function open_mitai_construction_page(args)
  UIManagerInstance:open("UI/MiTai/MiTaiConstructionPage", args)
end

local function open_mitai_order_page(args)
  UIManagerInstance:open("UI/MiTai/MiTaiOrderPageNew", args)
end

local function open_mitai_contribution_box_page(args)
  UIManagerInstance:open("UI/MiTai/MiTaiCoBuildBoxPage", args)
end

local function open_mitai_app_page(args)
  UIManagerInstance:open("UI/MiTai/MiTaiAppPage", args)
end

local function open_planet_tree_level_up_dialog(args)
end

local function open_phone_call_dialog(context)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.npc_phone_call, context)
end

local function close_phone_call_dialog()
  hud_info_module:remove_hud_info_ui(hud_info_module.hud_ui_type.npc_phone_call)
end

local function on_controller_change(layout_version)
  if is_null(layout_version) == false then
    UIManagerInstance:change_layout_version(layout_version, true)
    if ApplicationUtil.IsEnableGM() then
      local gm_model = GMModule.instance
      if is_null(gm_model) == false then
        gm_model.needRefresh = true
      end
    end
  end
end

local function open_GM_page(action)
  if ApplicationUtil.IsEnableGM() then
    action.handled = true
    if not UIManagerInstance:is_active("UI/GMPage/GMPro/GMProPage") then
      UIManagerInstance:open("UI/GMPage/GMPro/GMProPage")
    end
  end
end

local function open_full_screen_video(data)
  if not UIManagerInstance:is_active("UI/Video/FullScreenVideoPage") then
    UIManagerInstance:open("UI/Video/FullScreenVideoPage", data)
  else
    Logger.LogError("无法播放全屏视频，界面正被占用！")
  end
end

local function open_bubble_page(args)
end

local function on_cutscene_playing(is_play)
  BubbleManagerIns:set_bubbles_showhide(not is_play)
end

local function open_main_login_page(args)
  if not is_null(args) and UIManagerInstance:is_show("UI/Login/MainLoginPage") == nil then
    UIManagerInstance:open("UI/Login/MainLoginPage", args)
  end
end

local function open_net_info_page(args)
  if not is_null(args) then
    UIManagerInstance:open("UI/NetState/NetInfoPage", args)
  end
end

local function _show_net_error(error_pack)
  if not is_null(error_pack) then
    UIManagerInstance:open("UI/NetState/NetErrorDialog", error_pack)
    EventCenter.Broadcast(EventID.luaCloseNetWaitPage, nil)
  end
end

local function _show_net_wait(data)
  UIManagerInstance:open("UI/NetState/NetWaitPage", data)
end

local function _show_pay_wait(_)
  InputManagerIns:lock_input(input_lock_from.Pay)
  UIManagerInstance:open("UI/NetState/PayWaitPage")
end

local function _close_pay_wait(_)
  InputManagerIns:unlock_input(input_lock_from.Pay)
  local page = UIManagerInstance:get_window_by_class("UI/NetState/PayWaitPage")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function open_mall_dialog_page(args)
  if not is_null(args) then
    UIManagerInstance:open("UI/Mall/MallDialog", args)
  end
end

local function open_gallery_edit_page(args)
  UIManagerInstance:open("UI/Gallery/GalleryEditPage")
end

local function open_tv_shopping_page(tag)
  local extra_data = {}
  if tag == "luomi_ad" then
    extra_data.tab_type = tvshop_module.TabsType.TvShopTabsLuomi
    extra_data.enter_by_ad = true
  elseif tag == "luomi" then
    extra_data.tab_type = tvshop_module.TabsType.TvShopTabsLuomi
    extra_data.enter_by_ad = false
  elseif tag == "haitao_ad" then
    extra_data.tab_type = tvshop_module.TabsType.TvShopTabsGold
    extra_data.enter_by_ad = true
  elseif tag == "haitao" then
    extra_data.tab_type = tvshop_module.TabsType.TvShopTabsGold
    extra_data.enter_by_ad = false
  end
  if tag == "4s" or tag == "4s_ad" then
    UIManagerInstance:open("UI/TVShopping/CarModifyNewPage")
  else
    tvshop_module:open_main_page(extra_data)
  end
end

local function open_tv_shopping_new_page()
  local extra_data = {}
  extra_data.tab_type = tvshop_module.TabsType.TvShopTabsLuomi
  extra_data.enter_by_ad = false
  tvshop_module:open_main_page(extra_data, true)
end

local function open_4s_page()
  UIManagerInstance:open("UI/TVShopping/CarModifyNewPage")
end

local function open_star_explore_prepare_page(args)
  local selected_layer_id = tonumber(args) or 0
  CsBlackScreenManagerUtil.ShowBlackScreen(0.2, Color.black, function()
    local got_npc_ids = dic_to_table(CsStarExplorePrepareModuleUtil.GetAllNpc()) or {}
    local npc_list = {}
    for npc_id, _ in pairs(got_npc_ids) do
      table.insert(npc_list, npc_id)
    end
    CsStarExplorePrepareModuleUtil.SetNpcStateOccupy(true, npc_list)
    CsCoroutineManagerUtil.InvokeAfterFrames(3, function()
      UIManagerInstance:open("UI/StarExplore/StarExplorePage", {selected_layer_id = selected_layer_id})
    end)
  end)
end

local function open_star_explore_teleportation_page_on_map_unlock()
  UIManagerInstance:open("UI/StarExplore/StarExploreTeleportationPage", {is_layer_map_unlock = true})
end

local function open_broadcast(args)
  UIManagerInstance:open("UI/Broadcast/BroadcastDialog")
end

local function open_sdk_page(is_show)
  if is_show then
    UIManagerInstance:open("UI/SDK/MihoyoSDKPage")
  else
    local page = UIManagerInstance:is_show("UI/SDK/MihoyoSDKPage")
    if page ~= nil and page.is_active then
      UIManagerInstance:close(page.guid)
    end
  end
end

local function open_sdk_dialog(is_show)
  if is_show then
    UIManagerInstance:open("UI/SDK/MihoyoSDKDialog")
  else
    local page = UIManagerInstance:is_show("UI/SDK/MihoyoSDKDialog")
    if page ~= nil and page.is_active then
      UIManagerInstance:close(page.guid)
    end
  end
end

local function open_page(arg)
  if string.is_valid(arg) then
    UIManagerInstance:open(arg)
  end
end

local function open_dialog_page(context)
  local page = UIManagerInstance:is_show("UI/Performance/DialogPage")
  local data = {context = context}
  if page == nil then
    UIManagerInstance:open("UI/Performance/DialogPage", data)
  else
    page:set_extra_data(data)
    page:refresh()
  end
end

local function close_dialog_page()
  local page = UIManagerInstance:get_window_by_class("UI/Performance/DialogPage")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function close_ui_by_class_path(class_path)
  local page = UIManagerInstance:get_window_by_class(class_path)
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function show_curtain_caption_page(context)
  UIManagerInstance:open("UI/Performance/CurtainCaptionPage", context)
end

local function show_gm_bar_graph_page(context)
  UIManagerInstance:open("UI/GMPage/GMInfoPage/GMBarGraphPage", context)
end

local function show_social_confirm_dialog(context)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.npc_confirm_popup, {
    npc_id = context.NpcId,
    agree_callback = context.AgreeCallback,
    refuse_callback = context.RefuseCallback,
    timeout_callback = context.TimeoutCallback,
    timeout_seconds = context.TimeoutSeconds,
    interact_type = social_module.social_multi_play_visite_interact_type.npc_confirm
  })
end

local function show_dance_start_dialog(info)
  if info.isShowcase then
    return
  end
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.scene_activity, {
    uid = info.playerId,
    source = "scene_activity",
    count_down = info.countDown,
    callback = function(from_uid, accept)
      if is_null(from_uid) then
        Logger.LogWarning("show_dance_start_dialog: start callback - from_uid is null")
        return
      end
      CsSceneActivityModuleUtil.SceneActivityAgreeRunningReq(accept and 1 or 2)
    end
  })
end

local function open_get_item_detail_tips(args)
  local class_name = "UI/Tips/GetItemDetailTips"
  local window = UIManagerInstance:get_window_by_class(class_name)
  local extra_data = {}
  if window ~= nil then
    extra_data = window:get_extra_data()
  end
  for i = 0, args.Length - 1 do
    table.insert(extra_data, args[i])
  end
  if window == nil or not window:is_showing() then
    UIManagerInstance:open(class_name, extra_data)
  else
    window:set_extra_data(extra_data)
  end
end

local function open_planet_tree_page(args)
  local cur_level = CsPlanetTreeUtil.GetPlanetTreeLevel()
  local is_record_level_up = red_point_module:is_recorded_with_id(red_point_module.red_point_type.planet_tree_level_up, cur_level)
  if cur_level ~= 1 and not is_record_level_up then
    red_point_module:record_with_id(red_point_module.red_point_type.planet_tree_level_up, cur_level)
    UIManagerInstance:open("UI/PlanetTree/PlanetTreeLevelUpDialog", {
      complete_level = cur_level,
      return_to_page = true,
      play_complete_animation = false
    })
  else
    UIManagerInstance:open("UI/PlanetTree/PlanetTreePage", args)
  end
end

local function open_world_editor_page(args)
  if new_blueprint_module ~= nil and new_blueprint_module:is_in_blueprint_place_mode() then
    UIManagerInstance:open("UI/BlueprintHabitat/BlueprintPlacePage")
    lua_event_module:send_event(lua_event_module.event_type.set_click_scene_active, false)
    new_blueprint_module:on_world_editor_entered_for_place()
    return
  end
  UIManagerInstance:open("UI/WorldEditor/WorldEditorPage")
  lua_event_module:send_event(lua_event_module.event_type.set_click_scene_active, false)
end

local function open_player_visit_page()
  UIManagerInstance:open("UI/PlayerVisit/PlayerVisitPage")
end

local function open_star_friend_Page()
  star_friend_module:open_star_friend_page()
end

local function open_player_social_page()
  social_module:open_star_friend_social_page()
end

local function open_player_intimacy_loading_page(args)
  friend_level_module:open_player_intimacy_loading_page(args)
end

local function close_player_intimacy_loading_page(args)
  friend_level_module:close_player_intimacy_loading_page()
end

local function open_player_intimacy_star_select_dialog(args)
  friend_level_module:open_player_intimacy_star_select_dialog(args)
end

local function close_player_intimacy_star_select_dialog(args)
  friend_level_module:close_player_intimacy_star_select_dialog()
end

local function open_best_friend_boating_entrance_page(args)
  friend_level_module:open_best_friend_boating_entrance_page()
end

local function close_best_friend_boating_entrance_page(args)
  friend_level_module:close_best_friend_boating_entrance_page()
end

local function open_blueprint_area_select_page(args)
  UIManagerInstance:open("UI/Blueprint/BlueprintAreaSelectPage", args)
end

local function open_blueprint_area_change_page(args)
  UIManagerInstance:open("UI/Blueprint/BluePrintBtnPage", args)
end

local function open_blueprint_hud(args)
  local guid = tonumber(args)
  if guid and 0 < guid then
    UIManagerInstance:open("UI/Blueprint/BlueprintHUDPage", {blueprint_guid = guid})
  end
end

local function close_blueprint_hud(args)
  local guid = tonumber(args)
  if guid and 0 < guid then
    local page = UIManagerInstance:is_show("UI/Blueprint/BlueprintHUDPage")
    if page ~= nil and page:get_extra_data().blueprint_guid == guid then
      page:set_extra_data(nil)
      UIManagerInstance:close(page.guid)
    end
  end
end

local function open_blueprint_settlement_page(args)
  UIManagerInstance:open("UI/Blueprint/BlueprintSettlementPage", args)
end

local function close_blueprint_settlement_page(args)
  local page = UIManagerInstance:is_show("UI/Blueprint/BlueprintSettlementPage")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function open_blueprint_assess_page(args)
  UIManagerInstance:open("UI/Blueprint/BlueprintAssessPage", args)
end

local function open_dialog_picture_page(args)
  UIManagerInstance:open("UI/Dialogue/DialogPicturePage", args)
end

local function close_dialog_picture_page(args)
  local page = UIManagerInstance:is_show("UI/Dialogue/DialogPicturePage")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function open_instrument_play_page(args)
  local score_id = args.scoreId
  if score_id and 0 < score_id then
    UIManagerInstance:open("UI/InstrumentPlay/MusicSheetPlayPage", {
      instrument_type = instrument_play_module.instrument_type.guitar,
      sheet_id = score_id
    })
  else
    UIManagerInstance:open("UI/InstrumentPlay/InstrumentPlayPage", {
      instrument_type = args.instrumentType
    })
  end
end

local function close_instrument_play_page(args)
  local music_page = UIManagerInstance:is_show("UI/InstrumentPlay/MusicSheetPlayPage")
  if music_page ~= nil then
    UIManagerInstance:close(music_page.guid)
    return
  end
  local page = UIManagerInstance:is_show("UI/InstrumentPlay/InstrumentPlayPage")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function open_talking_board_page(args)
  UIManagerInstance:open("UI/StarMarket/TalkingBoardPage", nill)
end

local function open_plant_plot_page(args)
  local function is_npc_special(guid)
    local entity_cfg_id = EntityUtil.get_cfg_id_by_guid(guid)
    
    local sp_entity_cfg = ExcelDataUtil.get_table(typeof(BSpEntityRecordCfg))
    for _, v in pairs(sp_entity_cfg) do
      if v.recordentityid == entity_cfg_id then
        return true
      end
    end
    return false
  end
  
  if is_npc_special(args) then
    UIManagerInstance:open("UI/PlantPlot/PlantPlotNpcPage", args)
  else
    UIManagerInstance:open("UI/PlantPlot/PlantPlotPage", args)
  end
end

local function open_galactic_bazaar_dancing_page(args)
  galactic_bazaar_module:open_dancing_panel(args)
end

local function ensure_galactic_bazaar_dancing_page(args)
  galactic_bazaar_module:ensure_dancing_panel(args)
end

local function open_galactic_bazaar_dance_finished_page(args)
  galactic_bazaar_module:open_dance_finished_panel(args)
end

local function close_galactic_bazaar_dancing_page(args)
  local page = UIManagerInstance:is_show("UI/GalacticBazaar/GalacticBazaarDancingPage")
  if page ~= nil then
    if not page.is_active then
      page:close_when_ready()
    else
      UIManagerInstance:close(page.guid)
    end
  end
end

local function open_galactic_bazaar_dance_settlement_page(args)
  galactic_bazaar_module:open_dance_settlement_page()
end

local function open_record_cover(args)
  UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarDanceMusicInfo")
end

local function open_cheer_page(args)
  if not_null(args) then
    galactic_bazaar_module:open_cheer_page(args)
  else
    galactic_bazaar_module:open_support_entrance_info()
  end
end

local function close_cheer_page(args)
  galactic_bazaar_module:close_cheer_page()
  galactic_bazaar_module:close_support_entrance_info()
end

local function on_super_cheer_notify(notify)
  if is_null(notify) then
    return
  end
  local data = {
    uid = notify.CheererUid,
    num = notify.CheerCount
  }
  UIManagerInstance:open("UI/GalacticBazaar/GalacticbazaarSupportInfoTip", data)
end

local function on_cheer_score_showcase(cheer)
  galactic_bazaar_module:show_cheer_score_showcase(cheer)
end

local function close_record_cover(args)
  local page = UIManagerInstance:is_show("UI/GalacticBazaar/GalacticBazaarDanceMusicInfo")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function open_planet_choose_page(args)
  UIManagerInstance:open("UI/PlanetChoose/PlanetChoosePage")
end

local function open_login_island_page(args)
  local page = UIManagerInstance:is_show("UI/StarExplore/StarExploreIslandCoinNumInfo")
  if is_null(page) then
    UIManagerInstance:open("UI/StarExplore/StarExploreIslandCoinNumInfo", args)
  end
end

local function open_guide_board_text_set_page(args)
  local page = UIManagerInstance:is_show("UI/LoanSignPage/GuideBoardTextTop")
  if is_null(page) then
    UIManagerInstance:open("UI/LoanSignPage/GuideBoardTextTop", args)
  else
    page:create_text(args)
  end
end

local function open_tutorial_page(context)
  tutorial_module:open_tutorial_handbook_page_with_tutorial_id(context.tutorialModuleId, context.tutorialGroupId, context.tutorialId, context.onClosedCallback)
end

local function open_galactic_bazaar_bulletin_page(args)
  UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarBulletinPage")
end

local function open_kick_out_tips(args)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.kick_out_tip, args)
end

local function close_all_but_main_page(args)
  UIManagerInstance:close_all_stack_window_without_main_page()
end

local function open_phone_page(args)
  UINavigatorIns.enter_phone_page(args.entranceId, args.guideOpenPhoneShowType)
end

local function on_open_stall_page(args)
  local data = {guid = args}
  UIManagerInstance:open("UI/SaleBox/SaleBoxSellerPage", args)
end

local function on_open_birthday_blow_page(args)
  UIManagerInstance:open("UI/PlayerBirthday/BirthdayBlowPage", args)
end

local function on_open_npc_transaction_page(args)
  UIManagerInstance:open("UI/NpcFavour/NpcTransaction/NpcTransactionPage", args)
end

local function on_close_npc_transaction_page(args)
  local page = UIManagerInstance:is_show("UI/NpcFavour/NpcTransaction/NpcTransactionPage")
  if page ~= nil and page.is_active then
    UIManagerInstance:close(page.guid)
  end
end

local function on_open_npc_minigame_main_page(args)
  UIManagerInstance:open("UI/NpcMiniGame/NpcMiniGameMainPage", args)
end

local function on_close_npc_minigame_main_page(args)
  local page = UIManagerInstance:is_show("UI/NpcMiniGame/NpcMiniGameMainPage")
  if page ~= nil and page.is_active then
    UIManagerInstance:close(page.guid)
  end
end

local function on_world_temp_close(args)
  if args.KickoutCountdown > 0 then
    local time = TimeUtil.ServerUtcTimeSeconds + args.KickoutCountdown
    if player_module:is_local_player_scene_owner() then
      local data = {
        text = "Visit_DoorClosed_HostTips1",
        time = time,
        lock = true,
        is_host = true,
        reason = args.Reason
      }
      if args.Reason == player_visit_module.world_temp_close_visit_reason.island_edit then
        data.text = "Visit_DoorClosed_HostTips1"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.room_edit or args.Reason == player_visit_module.world_temp_close_visit_reason.npc_room_edit or args.Reason == player_visit_module.world_temp_close_visit_reason.calc_score then
        data.text = "Visit_HouseClosed_HostTips1"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.blueprint then
        data.text = "Visit_BlueprintClosed_HostTips1"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.npc_affair then
        data.text = "Feast_TempClose_HostTips"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.npc_visit then
        data.text = "Feast_TempClose_HostTips"
      end
      hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.kick_out_tip, data)
    else
      local data = {
        text = "Visit_DoorClosed_GuestTips1",
        time = time,
        lock = false,
        reason = args.Reason
      }
      if args.Reason == player_visit_module.world_temp_close_visit_reason.island_edit then
        data.text = "Visit_DoorClosed_GuestTips1"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.room_edit then
        data.text = "Visit_HouseClosed_GuestTips1"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.npc_room_edit then
        data.text = "Visit_HouseClosed_GuestTips2"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.calc_score then
        data.text = "Visit_HouseClosed_GuestTips3"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.blueprint then
        data.text = "Visit_BlueprintClosed_GuestTips1"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.close_visit_permission then
        data.text = "Station_Close_Tips2"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.npc_affair then
        data.text = "Feast_TempClose_GuestTips"
      elseif args.Reason == player_visit_module.world_temp_close_visit_reason.npc_visit then
        data.text = "Feast_RefuseEnter_GuestTips"
      end
      hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.kick_out_tip, data)
    end
  elseif player_module:is_local_player_scene_owner() then
    lua_event_module:send_event(lua_event_module.event_type.on_world_temp_close_count_down)
  end
  if (player_module:is_local_player_scene_owner() or level_module:is_cur_public_scene()) and args.Reason == player_visit_module.world_temp_close_visit_reason.close_visit_permission then
    CsCoroutineManagerUtil.Invoke(args.KickoutCountdown + 2, function()
      local current_reason = CsPlayerVisitModuleUtil.GetWorldTempCloseVisitReason()
      if current_reason ~= player_visit_module.world_temp_close_visit_reason.close_visit_permission then
        return
      end
      CsPlayerVisitModuleUtil.WorldTempCloseVisitReq(player_visit_module.world_temp_close_visit_reason.close_visit_permission, true)
    end)
  end
end

local function on_lua_show_get_luka_cs(reward_cfg)
  CsPerformanceManagerUtil.ShowPerformance(10000002307, function()
    CsCompanionStarModuleUtil.TryPlayLukaGetCS()
  end)
end

local function on_lua_open_insect_fight_page(insect_content)
  if insect_content.guid ~= 0 then
    local entity = EntityUtil.get_entity(insect_content.guid)
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity("NpcInsectFightBag", entity, entity)
  end
  back_bag_module:open_packet_page({
    back_bag_module.bag_show_type.insect_fight,
    nil,
    insect_content.interactionID,
    insect_content.onPlayerSelectedInsect,
    insect_content.onInsectFightBegin,
    insect_content.onLeaveInsectFight
  })
end

local function on_lua_open_insect_fight_win_tips(args)
  UIManagerInstance:open("UI/InsectFight/InsectFightWinTip", args)
end

local function on_lua_open_traffic_quiz_option_page(context)
  UIManagerInstance:open("UI/TrafficQuiz/TrafficQuizOptionPage", context)
end

local function on_lua_open_lantern_riddles_answer_page(question_id)
  UIManagerInstance:open("UI/MainActivity_y1/Riddle/RiddleAnswerPage", {
    question_id = tonumber(question_id) or 0
  })
end

local function on_lua_close_lantern_riddles_answer_page()
  local page = UIManagerInstance:get_window_by_class("UI/MainActivity_y1/Riddle/RiddleAnswerPage")
  if not is_null(page) then
    page:close_from_performance()
  else
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      EventCenter.Broadcast(EventID.Performance.OnRiddleAnswerExited, true)
    end)
  end
end

local function on_lua_open_lantern_riddles_getin_page(context)
  UIManagerInstance:open("UI/MainActivity_y1/Riddle/RiddleGetinPage", context or {})
end

local function on_lua_close_lantern_riddles_getin_page()
  local page = UIManagerInstance:is_show("UI/MainActivity_y1/Riddle/RiddleGetinPage")
  if not is_null(page) then
    UIManagerInstance:close(page.guid)
  end
end

local function on_lua_open_qte_game_main_page(context)
  local page = UIManagerInstance:is_show("UI/QteGame/QteGameMainPage")
  if not is_null(page) then
    UIManagerInstance:close(page.guid)
  end
  UIManagerInstance:open("UI/QteGame/QteGameMainPage", context)
end

local function on_lua_open_qte_game_win_tip(context)
  local class_path = context and context.isRoundInfo and "UI/QteGame/QteGameRoundInfoDialog" or "UI/QteGame/QteGameWinTip"
  local page = UIManagerInstance:is_show(class_path)
  if not is_null(page) then
    UIManagerInstance:close(page.guid)
  end
  UIManagerInstance:open(class_path, context)
end

local function on_lua_show_advance_notice(args)
  local page = UIManagerInstance:is_show("UI/AdvanceNotice/AdvanceNoticePage")
  if is_null(page) then
    UIManagerInstance:open("UI/AdvanceNotice/AdvanceNoticePage", args)
  end
end

local function open_blueprint_upgrade_page(args)
  UIManagerInstance:open("UI/Blueprint/BlueprintUpgradePage", args)
end

local function show_share_photo_preview(args)
  if args == nil or args.Count == nil or args.Count <= 0 then
    UIUtil.show_tips_by_text_id("Photo_Share_Receive_Empty_Tips")
    return
  end
  for i = 0, args.Count - 1 do
    local photo = args[i]
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.receive_photo, "receive_photo", {
      file_key = photo.tempCloudFileKey or ""
    })
  end
  photo_module:open_photo_share_dialog(args)
end

local function show_volume_slider_dialog(args)
  local _, dialog = UIManagerInstance:open("UI/Volume/VolumeSliderDialog", args)
  if dialog ~= nil and args ~= nil then
    local volume = tonumber(args)
    dialog:set_volume(volume)
  end
end

local function show_dream_transition_in(args)
  local data = {trigger = "in", hideBlackScreenWhenUiReady = args}
  UIManagerInstance:open("UI/VX/DreamTransitionPage", data)
end

local function show_dream_transition_out(args)
  local data = {trigger = "out", hideBlackScreenWhenUiReady = args}
  UIManagerInstance:open("UI/VX/DreamTransitionPage", data)
end

local function show_dialogue_filter_memory(args)
  UIManagerInstance:open("UI/VX/DialogueFilterMemory")
end

local function show_dialogue_filter_cinema()
  UIManagerInstance:open("UI/VX/DialogueFilterCinema")
end

local function show_performance_black_hole_mask()
  UIManagerInstance:open("UI/Performance/PerformanceBlackHoleMask")
end

local function close_performance_black_hole_mask()
  local page = UIManagerInstance:is_show("UI/Performance/PerformanceBlackHoleMask")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function show_dialogue_filter_boom(args)
  UIManagerInstance:open("UI/VX/DialogFilterBoom", args)
end

local function show_dialogue_filter_gemstone_normal(args)
  UIManagerInstance:open("UI/VX/DialogFilterGemStoneNormal", args)
end

local function show_dialogue_filter_gemstone_special(args)
  UIManagerInstance:open("UI/VX/DialogFilterGemStoneSpecial", args)
end

local function close_dialogue_filter_boom()
  local page = UIManagerInstance:is_show("UI/VX/DialogFilterBoom")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function close_dialogue_filter_gemstone_normal()
  local page = UIManagerInstance:is_show("UI/VX/DialogFilterGemStoneNormal")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function close_dialogue_filter_gemstone_special()
  local page = UIManagerInstance:is_show("UI/VX/DialogFilterGemStoneSpecial")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function show_common_transition_in(args)
  local page = UIManagerInstance:is_show("UI/VX/CommonTransitionPage_1")
  if page ~= nil then
    page:play_in_anim()
    return
  end
  UIManagerInstance:open("UI/VX/CommonTransitionPage_1", "in")
end

local function on_open_mystery_box_rsp()
  local rsp = CsMysteryBoxModuleUtil.GetCachedOpenRsp()
  if rsp and rsp.Retcode == 0 then
    UIManagerInstance:open("UI/MysteryBox/MysteryBoxPreviewPage", {
      reward_list = dic_to_list_table(rsp.RewardMap),
      config_id = rsp.ItemCfgId or 2300001
    })
  end
end

local function on_help_open_mystery_box_rsp(rsp)
  if rsp.Retcode == 0 then
    local player_guid = player_module:get_player_guid()
    if player_guid == rsp.OwnerGuid then
      UIManagerInstance:open("UI/MysteryBox/MysteryBoxPreviewPage", {
        reward_list = {
          rsp.RewardDataList
        },
        config_id = rsp.ItemCfgId or 2300001
      })
    elseif player_guid == rsp.HelperGuid then
      UIManagerInstance:open("UI/MysteryBox/MysteryBoxGetItemTips", {
        reward_list = {
          rsp.RewardDataList
        },
        show_time = 3,
        owner_guid = rsp.OwnerGuid
      })
    end
  end
end

local function on_dine_together_done(dinner_data)
  local open_interval = 0.1
  local open_timeout = 1.0
  
  local function snapshot_dine_together_reward_item(reward_data)
    return {
      ItemConfigId = reward_data.ItemConfigId or 0,
      Count = reward_data.Count or 0
    }
  end
  
  local function snapshot_dine_together_data(raw_dinner_data)
    if is_null(raw_dinner_data) then
      return nil
    end
    local reward_item_list = {}
    for _, reward_data in ipairs(list_to_table(raw_dinner_data.RewardItemList)) do
      reward_item_list[#reward_item_list + 1] = snapshot_dine_together_reward_item(reward_data)
    end
    return {
      RewardLevel = raw_dinner_data.RewardLevel or 0,
      RewardItemList = reward_item_list
    }
  end
  
  local function can_open_dine_together_settlement()
    return UIManagerInstance:is_show("UI/Performance/DialogPage") == nil and UIManagerInstance:is_show("UI/Performance/BlankPage") == nil
  end
  
  local function open_dine_together_settlement_when_ready(snapshot_data, elapsed_time)
    if can_open_dine_together_settlement() or elapsed_time >= open_timeout then
      UIManagerInstance:open("UI/HomeDining/HomeDiningSettlementDialog", snapshot_data)
      return
    end
    CsCoroutineManagerUtil.Invoke(open_interval, function()
      open_dine_together_settlement_when_ready(snapshot_data, elapsed_time + open_interval)
    end)
  end
  
  local snapshot_data = snapshot_dine_together_data(dinner_data)
  open_dine_together_settlement_when_ready(snapshot_data, 0)
end

local function on_open_reward_dialog(reward)
  if is_null(reward) or is_null(reward.RewardItemList) then
    return
  end
  local rewards = array_to_table(reward.RewardItemList)
  local items = {}
  for k, v in ipairs(rewards) do
    table.insert(items, {
      id = v.ItemConfigId,
      num = v.Count
    })
  end
  if 0 < #items then
    common_ui_module:show_reward_dialog(nil, nil, items)
  end
end

local function on_pre_load_ui(args)
  UIManagerInstance:pre_open(args)
end

local function open_npc_breathing_care_page(context)
  UIManagerInstance:open("UI/NpcFavour/NpcBreathingCare/NpcbreathingCarePage", context)
end

local function on_sell_sign_board_banned()
  UIUtil.show_tips_by_text_id("RetMainlandNameIllegal")
  UIManagerInstance:close("UI/SellSignboard/SellSignboardPage")
  local sign_data = CsHoldingSignModuleUtil.GetEditSignData(false)
  if is_null(sign_data) then
    return
  end
  sign_data.PhotoUrl = ""
  sign_data.Desc = ""
  local page = UIManagerInstance:is_show("UI/SellSignboard/SellSignboardPage")
  if page == nil then
    UIManagerInstance:open("UI/SellSignboard/SellSignboardPage", {
      is_edit = true,
      sign_data = sign_data,
      uid = player_module:get_player_uid()
    })
  end
end

local function close_spring_festival_bartering_dialog()
  local page = UIManagerInstance:is_show("UI/MainActivity_y1/SpringFestival/SpringFestivalBarteringDialog")
  if page ~= nil then
    UIManagerInstance:close(page.guid)
  end
end

local function open_bestie_connected_dialog(uid)
  local from_uid = tonumber(uid)
  local friend_data = social_module:get_friend_info_by_uid(from_uid)
  if is_null(friend_data) or friend_data:is_best_friend() == false then
    Logger.LogWarning("open_bestie_connected_dialog failed. friend_data  uid: " .. from_uid)
    return
  end
  UIManagerInstance:open("UI/BestFriend/BestFriendConnnectedDialog", {uid = from_uid})
end

local function on_screen_size_changed(args)
  UIManagerInstance:check_adaptive()
end

local events = {}

local function register_event(event_id, callback)
  EventCenter.LuaAddListener(event_id, callback)
  events[event_id] = callback
end

local function unregister_event(event_id, callback)
  EventCenter.LuaRemoveListener(event_id, callback)
  events[event_id] = nil
end

local function bridge_open_event()
  register_event(EventID.LuaOpenNewMaterialStarTip, open_materail_star_tips)
  register_event(EventID.ShowLevelTip, open_star_sea_level_tips)
  register_event(EventID.ShowUnlockIslandTip, open_star_sea_unlock_island_tips)
  register_event(EventID.LuaShowFortuneWheelTip, show_fortune_wheel_tips)
  register_event(EventID.LuaShowGalacticBazaarDailyMissionTip, show_galactic_bazaar_daily_mission_tip)
  register_event(EventID.ShowGetCoinTip, open_star_sea_get_coin_tips)
  register_event(EventID.ShowStarSeaEncounterTip, show_star_sea_encounter_tip)
  register_event(EventID.SpringFestivalLuckyBagLimitTipNotify, show_spring_festival_tassel_tip)
  register_event(EventID.LuaOpenMaterialStarExploreHUD, open_materail_star_explore_view)
  register_event(EventID.LuaOpenToolTableView, open_ui_by_name)
  register_event(EventID.LuaOpenTextInspectionReport, open_text_inspection_report)
  register_event(EventID.LuaOpenConfirmPopup, open_confirm_popup)
  register_event(EventID.LuaOpenGeneralTextInputPopup, open_general_text_input_popup)
  register_event(EventID.LuaOpenCountDown, open_countdown_page)
  register_event(EventID.LuaOpenInitPlayerWorld, open_init_player_world)
  register_event(EventID.LuaOpenLoadingScene, open_loading_scene)
  register_event(EventID.LuaCloseLoadingScene, close_loading_scene)
  register_event(EventID.LuaOpenSimpleLoading, open_simple_loading)
  register_event(EventID.LuaCloseSimpleLoading, close_simple_loading)
  register_event(EventID.LuaOpenStarExploreLoading, open_star_explore_loading)
  register_event(EventID.LuaCloseStarExploreLoading, close_star_explore_loading)
  register_event(EventID.LuaDetectActionPage, open_detect_action_page)
  register_event(EventID.LuaOpenMainPanel, open_main_page)
  register_event(EventID.LuaOpenBlackScreenView, open_black_screen_view)
  register_event(EventID.LuaPrepareBlackScreenView, prepare_black_screen_view)
  register_event(EventID.LuaOpenPassportPage, open_passport_page)
  register_event(EventID.LuaOpenMainStarNamePage, open_main_star_name_page)
  register_event(EventID.LuaOpenPhotographyPage, open_photography_page)
  register_event(EventID.LuaOpenCutscenePage, open_cutscene_page)
  register_event(EventID.LuaOpenPlanetMemoirsPage, open_planet_memoirs_page)
  register_event(EventID.LuaClosePlanetMemoirsPage, close_planet_memoirs_page)
  register_event(EventID.LuaOpenGemStoneTransitionInfo, open_gemstone_transition_info)
  register_event(EventID.LuaOpenBubblePage, open_bubble_page)
  register_event(EventID.OnCutscenePlaying, on_cutscene_playing)
  register_event(EventID.luaShowMainLoginPage, open_main_login_page)
  register_event(EventID.luaShowNetInfoPage, open_net_info_page)
  register_event(EventID.luaShowNetError, _show_net_error)
  register_event(EventID.luaShowNetWaitPage, _show_net_wait)
  register_event(EventID.luaOpenPayWaitPage, _show_pay_wait)
  register_event(EventID.luaClosePayWaitPage, _close_pay_wait)
  register_event(EventID.ScreenSizeChanged, on_screen_size_changed)
  register_event(EventID.LuaShowFullScreenVideo, open_full_screen_video)
  register_event(EventID.LuaOpenDialogPage, open_dialog_page)
  register_event(EventID.LuaCloseDialogPage, close_dialog_page)
  register_event(EventID.LuaCloseUIByClassPath, close_ui_by_class_path)
  register_event(EventID.LuaShowCurtainCaption, show_curtain_caption_page)
  register_event(EventID.OnControllerChange, on_controller_change)
  register_event(EventID.luaShowMallDialog, open_mall_dialog_page)
  register_event(EventID.LuaOpenGalleryEditPage, open_gallery_edit_page)
  register_event(EventID.ShowTVShopping, open_tv_shopping_page)
  register_event(EventID.ShowNewTVShopping, open_tv_shopping_new_page)
  register_event(EventID.ShowCarModifyNewPage, open_4s_page)
  register_event(EventID.LuaShowBroadcast, open_broadcast)
  register_event(EventID.ShowOrHideMihoyoSDKPage, open_sdk_page)
  register_event(EventID.ShowOrHideMihoyoSDKDialog, open_sdk_dialog)
  register_event(EventID.LuaOpenHouseUpgradePage, open_house_upgrade_page)
  register_event(EventID.LuaOpenMapPage, open_map_page)
  register_event(EventID.LuaOpenTestMapPage, open_test_map_page)
  register_event(EventID.LuaOpenNickNamePage, open_nickname_page)
  register_event(EventID.LuaShowBlank, open_blank_page)
  register_event(EventID.LuaCloseBlank, close_blank_page)
  register_event(EventID.LuaOpenSceneActivityBlank, open_scene_activity_blank_page)
  register_event(EventID.LuaCloseSceneActivityBlank, close_scene_activity_blank_page)
  register_event(EventID.OnShowNpcHouseBuildPage, open_npc_house_build_page)
  register_event(EventID.OnShowNpcHouseUpgradePage, open_npc_house_upgrade_page)
  register_event(EventID.OnShowNpcHouseCoBuildRecordDialog, open_npc_house_co_build_record_dialog)
  register_event(EventID.LuaOpenGetReasonTipsPage, open_get_reason_tips_page)
  register_event(EventID.LuaOpenNpcInviteSuccessTipsPage, open_npc_invite_success_tips_page)
  register_event(EventID.LuaOpenSelectInvitationReasonPage, open_select_invitation_reason_page)
  register_event(EventID.LuaOpenNpcSettleSelectPage, open_npc_settle_select_page)
  register_event(EventID.LuaOpenFunctionBuildingHUDPage, open_function_building_hud_page)
  register_event(EventID.LuaOpenFunctionBuildingFreeEditPage, open_function_building_free_edit_page)
  register_event(EventID.LuaOpenFunctionBuildingCustomerPage, open_function_building_customer_page)
  register_event(EventID.LuaOpenEditNamePopUpPage, open_edit_name_popup)
  register_event(EventID.LuaOpenFunctionBuildingManagePage, open_function_building_manage_page)
  register_event(EventID.LuaOpenFunctionBuildingManagePageNew, open_function_building_manage_page_new)
  register_event(EventID.LuaOpenNpcMoveHousePage, open_npc_move_house_page)
  register_event(EventID.LuaOpenMiTaiConstructionPage, open_mitai_construction_page)
  register_event(EventID.LuaOpenMiTaiOrderPage, open_mitai_order_page)
  register_event(EventID.LuaOpenMiTaiContributionBoxPage, open_mitai_contribution_box_page)
  register_event(EventID.LuaOpenMiTaiAppPage, open_mitai_app_page)
  register_event(EventID.LuaOpenPlanetTreeLevelUpPopDialog, open_planet_tree_level_up_dialog)
  register_event(EventID.LuaOpenStarExploreParePage, open_star_explore_prepare_page)
  register_event(EventID.OnStarLayerMapUnlock, open_star_explore_teleportation_page_on_map_unlock)
  register_event(EventID.LuaOpenOrHideEmptyMainPage, open_or_hide_empty_main_page)
  register_event(EventID.LuaOpenOrHideEmptyPage, open_or_hide_empty_page)
  register_event(EventID.LuaOpenOrHideFreeLookEmptyPage, open_or_hide_free_look_empty_page)
  register_event(EventID.GalleryTankIDToOpenBoard, open_gallery_board_page)
  register_event(EventID.LuaOpenCoffeeRpPage, open_coffee_rp_page)
  register_event(EventID.LuaOpenPhotoShowPage, open_photo_show_page)
  register_event(EventID.LuaOpenGMBarGraphPage, show_gm_bar_graph_page)
  register_event(EventID.LuaOpenSocialConfirmDialog, show_social_confirm_dialog)
  register_event(EventID.SceneActivity.OnSceneActivityAgreeRunning, show_dance_start_dialog)
  register_event(EventID.LuaOpenPhoneCallDialog, open_phone_call_dialog)
  register_event(EventID.LuaClosePhoneCallDialog, close_phone_call_dialog)
  register_event(EventID.LuaOpenGetItemDetailTips, open_get_item_detail_tips)
  register_event(EventID.LuaOpenPlanetTreePage, open_planet_tree_page)
  register_event(EventID.WorldEdit.LuaUI.OpenWorldEditorPage, open_world_editor_page)
  register_event(EventID.LuaOpenPlayerVisitPage, open_player_visit_page)
  register_event(EventID.LuaOpenPlayerSocialPage, open_player_social_page)
  register_event(EventID.LuaOpenPlayerIntimacyLoadingPage, open_player_intimacy_loading_page)
  register_event(EventID.LuaClosePlayerIntimacyLoadingPage, close_player_intimacy_loading_page)
  register_event(EventID.LuaOpenPlayerIntimacyStarSelectDialog, open_player_intimacy_star_select_dialog)
  register_event(EventID.LuaClosePlayerIntimacyStarSelectDialog, close_player_intimacy_star_select_dialog)
  register_event(EventID.LuaOpenBestFriendBoatingEntrancePage, open_best_friend_boating_entrance_page)
  register_event(EventID.LuaCloseBestFriendBoatingEntrancePage, close_best_friend_boating_entrance_page)
  register_event(EventID.LuaOpenStarFriendPage, open_star_friend_Page)
  register_event(EventID.LuaOpenBlueprintAreaSelectPage, open_blueprint_area_select_page)
  register_event(EventID.LuaOpenBlueprintAreaChangePage, open_blueprint_area_change_page)
  register_event(EventID.LuaOpenDialogPicturePage, open_dialog_picture_page)
  register_event(EventID.LuaCloseDialogPicturePage, close_dialog_picture_page)
  register_event(EventID.LuaOpenBlueprintSettlementPage, open_blueprint_settlement_page)
  register_event(EventID.LuaCloseBlueprintSettlementPage, close_blueprint_settlement_page)
  register_event(EventID.LuaOpenBlueprintAssessPage, open_blueprint_assess_page)
  register_event(EventID.LuaOpenInstrumentPlayPage, open_instrument_play_page)
  register_event(EventID.LuaCloseInstrumentPlayPage, close_instrument_play_page)
  register_event(EventID.Performance.LuaTalkingBoardPageOpen, open_talking_board_page)
  register_event(EventID.LuaOpenPlantPlotPage, open_plant_plot_page)
  register_event(EventID.SceneActivity.LuaOpenGalacticBazaarDancingPage, open_galactic_bazaar_dancing_page)
  register_event(EventID.SceneActivity.LuaEnsureGalacticBazaarDancingPage, ensure_galactic_bazaar_dancing_page)
  register_event(EventID.SceneActivity.LuaCloseGalacticBazaarDancingPage, close_galactic_bazaar_dancing_page)
  register_event(EventID.SceneActivity.LuaOpenGalacticBazaarDanceFinishedPage, open_galactic_bazaar_dance_finished_page)
  register_event(EventID.SceneActivity.LuaOpenGalacticBazaarDanceSettlementPage, open_galactic_bazaar_dance_settlement_page)
  register_event(EventID.SceneActivity.LuaOpenRecordCover, open_record_cover)
  register_event(EventID.SceneActivity.LuaCloseRecordCover, close_record_cover)
  register_event(EventID.LuaOpenPlanetChoosePage, open_planet_choose_page)
  register_event(EventID.LoginIsland, open_login_island_page)
  register_event(EventID.SceneActivity.LuaOpenCheerScoreShowcase, on_cheer_score_showcase)
  register_event(EventID.SceneActivity.LuaOpenCheerPage, open_cheer_page)
  register_event(EventID.SceneActivity.LuaCloseCheerPage, close_cheer_page)
  register_event(EventID.SceneActivity.OnSceneActivitySuperCheerNotify, on_super_cheer_notify)
  register_event(EventID.LuaShowUITexText, open_guide_board_text_set_page)
  register_event(EventID.LuaOpenTutorialPage, open_tutorial_page)
  register_event(EventID.LuaOpenGalacticBazaarBulletin, open_galactic_bazaar_bulletin_page)
  register_event(EventID.LuaOpenKickOutTips, open_kick_out_tips)
  register_event(EventID.LuaCloseAllButMainPage, close_all_but_main_page)
  register_event(EventID.LuaShowPhonePage, open_phone_page)
  register_event(EventID.OnWorldTempCloseCountDown, on_world_temp_close)
  register_event(EventID.LuaOpenStallMasterPage, on_open_stall_page)
  register_event(EventID.OpenBirthdayBlowPage, on_open_birthday_blow_page)
  register_event(EventID.LuaOpenNpcTransactionPage, on_open_npc_transaction_page)
  register_event(EventID.LuaCloseNpcTransactionPage, on_close_npc_transaction_page)
  register_event(EventID.LuaOpenNpcMiniGameMainPage, on_open_npc_minigame_main_page)
  register_event(EventID.LuaCloseNpcMiniGameMainPage, on_close_npc_minigame_main_page)
  register_event(EventID.LuaShowGetLukaCs, on_lua_show_get_luka_cs)
  register_event(EventID.LuaOpenInsectFightPage, on_lua_open_insect_fight_page)
  register_event(EventID.LuaOpenInsectFightWinHint, on_lua_open_insect_fight_win_tips)
  register_event(EventID.LuaOpenTrafficQuizOptionPage, on_lua_open_traffic_quiz_option_page)
  register_event(EventID.LuaOpenLanternRiddlesAnswerPage, on_lua_open_lantern_riddles_answer_page)
  register_event(EventID.LuaRiddleRewardActionClose, on_lua_close_lantern_riddles_answer_page)
  register_event(EventID.LuaOpenLanternRiddlesGetinPage, on_lua_open_lantern_riddles_getin_page)
  register_event(EventID.LuaCloseLanternRiddlesGetinPage, on_lua_close_lantern_riddles_getin_page)
  register_event(EventID.LuaOpenQteGameMainPage, on_lua_open_qte_game_main_page)
  register_event(EventID.LuaOpenQteGameWinTip, on_lua_open_qte_game_win_tip)
  register_event(EventID.LuaShowAdvanceNotice, on_lua_show_advance_notice)
  register_event(EventID.LuaOpenBlueprintUpgradePage, open_blueprint_upgrade_page)
  register_event(EventID.LuaShowSharePhotoPreview, show_share_photo_preview)
  register_event(EventID.LuaShowVolumeSliderDialog, show_volume_slider_dialog)
  register_event(EventID.LuaShowDreamTransitionIn, show_dream_transition_in)
  register_event(EventID.LuaShowDreamTransitionOut, show_dream_transition_out)
  register_event(EventID.LuaShowDialogueFilterMemoryIn, show_dialogue_filter_memory)
  register_event(EventID.LuaShowDialogueFilterCinemaIn, show_dialogue_filter_cinema)
  register_event(EventID.LuaShowPerformanceBlackHoleMask, show_performance_black_hole_mask)
  register_event(EventID.LuaClosePerformanceBlackHoleMask, close_performance_black_hole_mask)
  register_event(EventID.LuaShowDialogueFilterBoom, show_dialogue_filter_boom)
  register_event(EventID.LuaShowDialogueFilterGemStoneNormal, show_dialogue_filter_gemstone_normal)
  register_event(EventID.LuaShowDialogueFilterGemStoneSpecial, show_dialogue_filter_gemstone_special)
  register_event(EventID.LuaCloseDialogueFilterBoom, close_dialogue_filter_boom)
  register_event(EventID.LuaCloseDialogueFilterGemStoneNormal, close_dialogue_filter_gemstone_normal)
  register_event(EventID.LuaCloseDialogueFilterGemStoneSpecial, close_dialogue_filter_gemstone_special)
  register_event(EventID.LuaShowCommonTransitionIn, show_common_transition_in)
  register_event(EventID.LuaOpenRewardDialog, on_open_reward_dialog)
  register_event(EventID.NpcFeastEventDone, on_dine_together_done)
  register_event(EventID.LuaPreloadUI, on_pre_load_ui)
  register_event(EventID.LuaOpenNpcBreathingCarePage, open_npc_breathing_care_page)
  register_event(EventID.SellSignBoardBanned, on_sell_sign_board_banned)
  register_event(EventID.LuaCloseSpringFestivalBarteringDialog, close_spring_festival_bartering_dialog)
  register_event(EventID.LuaPlayerIntimacyEndCutScene, open_bestie_connected_dialog)
  if ApplicationUtil.IsEnableGM() then
    register_event(EventID.LuaShowPage, open_page)
    InputManagerIns:add_global_action(ActionType.Act.OpenGM, open_GM_page)
  end
end

local function bridge_close_event()
  for k, v in pairs(events) do
    unregister_event(k, v)
  end
  CS.miHoYo.HYG.UI.InputFieldEx.OnOverLimit = nil
end

local function on_input_over_limit(text_id)
  UIUtil.show_tips_by_text_id(text_id)
end

function main()
  CsLogUtil.enableLogInfo = false
  CsLogUtil.enableLogWarning = false
  CsLogUtil.enableLogError = false
  math.randomseed(DateTime.Now.Ticks)
  require("LuaModule/LuaModuleMgr")
  bridge_open_event()
  CS.miHoYo.HYG.UI.InputFieldEx.OnOverLimit = on_input_over_limit
  require("Common/EditorHotReloadEnhance").try_auto_enable()
end

function reload_res()
end

function init_logo()
  lua_module_mgr:load_module()
  UIManagerInstance:init_ui(function()
    open_main_login_page({
      type = MainLoginType.Logo
    })
    init_gm()
  end)
end

function init_logo_mock()
  UIManagerInstance:init_ui(function()
    init_gm()
    lua_module_mgr:reload_module()
  end)
end

function reinit_ui()
  reload_res()
  lua_module_mgr:reload_module()
  UIManagerInstance:init_ui(function()
    init_gm()
  end)
end

function init_gm()
  if ApplicationUtil.IsEnableGM() then
    UIManagerInstance:open("UI/GMPage/GMBtnPage")
    UIManagerInstance:open("UI/GMPage/GMFPSPage")
  else
    UIManagerInstance:open("UI/InfoPage/FPSPage")
  end
end

local profile_update = ApplicationUtil.IsEnableGM()
if profile_update then
  lua_update_samplers = {}
  
  function lua_begin_sample(name)
    local sampler = lua_update_samplers[name]
    if sampler == nil then
      sampler = CS.UnityEngine.Profiling.CustomSampler.Create(name)
      lua_update_samplers[name] = sampler
    end
    sampler:Begin()
  end
  
  function lua_end_sample(name)
    lua_update_samplers[name]:End()
  end
end

function update(deltaTime)
  if UIManagerInstance then
    if profile_update then
      lua_begin_sample("Lua.Update.UIManager")
    end
    UIManagerInstance:update(deltaTime)
    if profile_update then
      lua_end_sample("Lua.Update.UIManager")
    end
  end
  if InputManagerIns then
    if profile_update then
      lua_begin_sample("Lua.Update.InputManager")
    end
    InputManagerIns:update(deltaTime)
    if profile_update then
      lua_end_sample("Lua.Update.InputManager")
    end
  end
  if UIIdleDetectManagerIns then
    if profile_update then
      lua_begin_sample("Lua.Update.UIIdleDetect")
    end
    UIIdleDetectManagerIns:update(deltaTime)
    if profile_update then
      lua_end_sample("Lua.Update.UIIdleDetect")
    end
  end
  if CoolDownManagerIns then
    if profile_update then
      lua_begin_sample("Lua.Update.CoolDown")
    end
    CoolDownManagerIns:update(deltaTime)
    if profile_update then
      lua_end_sample("Lua.Update.CoolDown")
    end
  end
  if ModelPreviewManagerIns then
    if profile_update then
      lua_begin_sample("Lua.Update.ModelPreview")
    end
    ModelPreviewManagerIns:update(deltaTime)
    if profile_update then
      lua_end_sample("Lua.Update.ModelPreview")
    end
  end
end

function lateUpdate(deltaTime)
  if UIManagerInstance then
    UIManagerInstance:late_update(deltaTime)
  end
end

function on_level_prepare()
  if UIManagerInstance then
    UIManagerInstance:on_level_prepare()
  end
  if BGSceneManagerIns then
    BGSceneManagerIns:clear_model()
  end
  if ModelPreviewManagerIns then
    ModelPreviewManagerIns:hide()
  end
  if lua_module_mgr then
    lua_module_mgr:on_level_prepare()
  end
  if lua_event_module then
    lua_event_module:send_event(lua_event_module.event_type.on_level_prepare)
  end
end

function on_level_destroy()
  UIManagerInstance:close_all_stack_window()
  if lua_module_mgr then
    lua_module_mgr:on_level_destroy()
  end
  if InputManagerIns then
    InputManagerIns:clear()
  end
  if UIManagerInstance then
    UIManagerInstance:on_level_destroy()
  end
end

function on_game_scene_deactivate()
  UIManagerInstance:close_all_stack_window()
end

function destroy(callback)
  UIManagerInstance:destroy(function()
    bridge_close_event()
    CoolDownManagerIns:destroy()
    BubbleManagerIns:destroy()
    InputManagerIns:destroy()
    UIIdleDetectManagerIns:destroy()
    NetHandlerIns:destroy()
    RTManagerInstance:destroy()
    BGSceneManagerIns:destroy()
    if lua_module_mgr then
      lua_module_mgr:close_module()
    end
    Hotfix:clear()
    if callback then
      callback()
    end
  end)
end

function clear_on_back_home(callback)
  Logger.Log("lua clear on back home")
  UIManagerInstance:clear_on_back_home(function()
    InputManagerIns:clear()
    UIIdleDetectManagerIns:clear_on_back_home()
    LocalDataUtil.init()
    ExcelDataUtil.init()
    if lua_module_mgr then
      lua_module_mgr:reload_module()
    end
    SingletonUtil:clear_on_back_home()
    init_gm()
    if callback then
      callback()
    end
  end)
end

local function clear_preview_scene_on_relogin()
  if BGSceneManagerIns then
    BGSceneManagerIns:hide()
    BGSceneManagerIns:clear_model()
  end
  if ModelPreviewManagerIns then
    ModelPreviewManagerIns:hide()
  end
end

function clear_on_disconnect()
  Logger.Log("lua clear on disconnect")
  clear_preview_scene_on_relogin()
  if lua_module_mgr then
    lua_module_mgr:clear_on_disconnect()
  end
end

function init_on_connect(isReLogin)
  Logger.Log("lua init on connect")
  if lua_module_mgr then
    lua_module_mgr:init_on_connect(isReLogin)
  end
end

function clear_on_relogin(callback)
  clear_preview_scene_on_relogin()
  local loading_page = UIManagerInstance:is_show("UI/Loading/LoadingPage")
  if loading_page ~= nil then
    loading_page:on_clear_ui_on_relogin()
  end
  UIManagerInstance:clear_on_relogin(function()
    init_gm()
    if callback then
      callback()
    end
  end)
  InputManagerIns:clear()
  if scene_ui_manager then
    scene_ui_manager:close()
  end
end

function input_dispatch(snapshot)
  if InputManagerIns then
    InputManagerIns:dispatch_input_event(snapshot)
  end
end

function is_main_page_ready()
  if UIManagerInstance == nil then
    return true
  end
  local main_page = UIManagerInstance:is_show("UI/MainPage/MainPage")
  if main_page == nil then
    return true
  end
  return main_page:is_all_panels_ready()
end

function is_page_showing(page_path, panel_path, check_animation)
  if UIManagerInstance and string.is_valid(page_path) then
    local page = UIManagerInstance:is_show(page_path)
    if page then
      if string.is_valid(panel_path) then
        local panel = page:is_panel_showing(panel_path)
        return panel ~= nil and (check_animation and panel:is_play_anim() == false or true)
      else
        return check_animation and page:is_play_anim() == false or true
      end
    else
      return false
    end
  end
  return false
end

function is_page_showing_by_hash(page_path_hash, panel_path_hash, check_animation)
  if UIManagerInstance and page_path_hash then
    local page = UIManagerInstance:is_show_by_hash(page_path_hash)
    if page then
      if panel_path_hash and panel_path_hash ~= 0 then
        local panel = page:is_panel_showing_by_hash(panel_path_hash)
        return panel ~= nil and (check_animation and panel:is_play_anim() == false or true)
      else
        return check_animation and page:is_play_anim() == false or true
      end
    else
      return false
    end
  end
  return false
end

function page_state_is_show_by_hash(page_path_hash)
  if UIManagerInstance and page_path_hash then
    local page = UIManagerInstance:is_show_by_hash(page_path_hash)
    return page and page:is_in_show_state()
  end
  return false
end
