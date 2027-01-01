local M = G.Class("PhonePageFuncItem", G.UIPanel)
local base = G.UIPanel
local open_anim_event_end_name = "OpenAnimEnd"
local hide_other_anim_event_name = "HideOther"
local download_trigger_name = "Download"
local normal_trigger_name = "Normal"
local update_trigger_name = "Update"

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn, pack(self, M.on_click))
  self._b_lock = false
  self._animator_helper = UIUtil.find_cmpt(self.game_obj, "", typeof(UIAnimatorHelper))
end

function M:on_enable()
  base.on_enable(self)
  self._b_lock = false
  self:_refresh_codex_red_point()
end

function M:set_lock_state(b_lock)
  if not is_null(self._trans_lock) then
    UIUtil.set_active(self._trans_lock, b_lock)
  end
  self._b_lock = b_lock
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.refresh_le_mi_red_point, function()
    self:_refresh_red_dot()
  end)
  self:add_evt_listener(EventID.OnEntityHandbookReadStateChange, function()
    self:_refresh_red_dot()
  end)
  self:add_evt_listener(EventID.GachaDataAllUpdate, function()
    if self._func_cfg and self._func_cfg.openStateType == OpenStateType.OpenStateCurioGacha then
      self:_refresh_red_dot()
    end
  end)
  self:add_evt_listener(EventID.LuaRefreshCurioEmporiumRedPoint, function()
    if self._func_cfg and self._func_cfg.openStateType == OpenStateType.OpenStateCurioShop then
      self:_refresh_red_dot()
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.on_friend_request_infos_update, pack(self, M._refresh_red_dot))
  self:add_lua_listener(lua_event_module.event_type.refresh_chat_red_state, pack(self, M._refresh_red_dot))
  self:add_lua_listener(lua_event_module.event_type.refresh_activity_center_red_point, pack(self, M._refresh_red_dot))
  self:add_lua_listener(lua_event_module.event_type.refresh_star_express_red_point, function()
    if self._func_cfg and self._func_cfg.openStateType == OpenStateType.OpenStateStarExpress then
      self:_refresh_star_express_red_point()
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.tutorial_module_red_point_change, function()
    if self._func_cfg and self._func_cfg.openStateType == OpenStateType.OpenStateTutorial then
      self:_refresh_red_dot(false)
    end
  end)
  self:add_evt_listener(EventID.CodexDataUpdate, pack(self, M._refresh_codex_red_point))
  self:add_evt_listener(EventID.OnAllCodexDataUpdate, pack(self, M._refresh_codex_red_point))
  self:add_evt_listener(EventID.RefreshPhoneRed, pack(self, M._refresh_codex_red_point))
  self:add_lua_listener(lua_event_module.event_type.codex_total_reward_taken, pack(self, M._refresh_codex_red_point))
  self:add_lua_listener(lua_event_module.event_type.on_codex_sub_type_progress_reward_taken, pack(self, M._refresh_codex_red_point))
  self:add_lua_listener(lua_event_module.event_type.on_get_codex_topic_reward, pack(self, M._refresh_codex_red_point))
  self:add_lua_listener(lua_event_module.event_type.on_theme_season_data_changed, function()
    if self._func_cfg and self._func_cfg.openStateType == OpenStateType.OpenStateThemeSeason then
      self:_refresh_red_dot()
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.on_npc_goods_exchanged, function()
    if self._func_cfg and self._func_cfg.openStateType == OpenStateType.OpenStateThemeSeason then
      self:_refresh_red_dot()
    end
  end)
  self:add_evt_listener(EventID.OnCodexSeasonNumRewardUpdate, function()
    if self._func_cfg and self._func_cfg.openStateType == OpenStateType.OpenStateThemeSeason then
      self:_refresh_red_dot()
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.on_little_corner_reward_notify_reddot_state_event, function()
    if self._func_cfg and self._func_cfg.openStateType == OpenStateType.OpenStateXhs then
      self:_refresh_red_dot()
    end
  end)
end

function M:unregister_events()
  if self._codex_red_point_merge_ctrl then
    self._codex_red_point_merge_ctrl:dispose()
    self._codex_red_point_merge_ctrl = nil
    self._refresh_codex_red_point_merged = nil
  end
  base.unregister_events(self)
end

function M:_refresh_codex_red_point()
  if not self._func_cfg or self._func_cfg.openStateType ~= OpenStateType.OpenStateBiologyHandbook then
    return
  end
  if not self._refresh_codex_red_point_merged then
    self._refresh_codex_red_point_merged, self._codex_red_point_merge_ctrl = FuncMergeUtil.new(pack(self, M._apply_codex_red_point), {leading = false, scene_independent = true})
  end
  self._refresh_codex_red_point_merged()
end

function M:_apply_codex_red_point()
  if not (not is_null(self.game_obj) and self.is_active) or not self.game_obj.activeInHierarchy then
    return
  end
  if self._func_cfg and self._func_cfg.openStateType == OpenStateType.OpenStateBiologyHandbook then
    self:_refresh_wanxiang_handbook_red_point()
  end
end

function M:set_data(func_cfg, page_id)
  if self.holder and self.holder.get_extra_data then
    self:set_extra_data(self.holder:get_extra_data())
  end
  self._func_cfg = func_cfg
  self.page_id = page_id
  UIUtil.set_text(self._txt, self._func_cfg.buttonName)
  UIUtil.set_image(self._icon, self._func_cfg.buttonIcon, self:get_load_proxy())
  if self._func_cfg.openStateType == OpenStateType.OpenStateThemeSeason then
    self:_apply_theme_season_appearance()
  end
  if self._func_cfg.tutorialKey ~= 0 then
    self._tutorial_marker:ActiveDynamicTutorialKey(self._func_cfg.tutorialKey)
  end
  self:_refresh_red_dot()
  self:set_lock_state(false)
  local open_state_type = self._func_cfg.openStateType
  if open_state_type == OpenStateType.OpenStateTaskBoard then
    self:set_lock_state(false)
  elseif open_state_type == OpenStateType.OpenStateNpcDreamHouse then
    if CsGameplayUtilitiesPermissionUtil.GetPermissionOfOperation(PlayerOpType.MiyouzhuApp) then
      self:set_lock_state(false)
    else
      self:set_lock_state(true)
    end
  elseif open_state_type == OpenStateType.OpenStateSceneOverheadEdit then
    if CsGameplayUtilitiesPermissionUtil.GetPermissionOfOperation(PlayerOpType.IslandDecorationApp) then
      self:set_lock_state(false)
    else
      self:set_lock_state(true)
    end
  elseif open_state_type == OpenStateType.OpenStateStarExpress then
    if CsStarSeaUtil.IsCurrentSceneMaterialStar() then
      self:set_lock_state(true)
    else
      self:set_lock_state(false)
    end
  elseif open_state_type == OpenStateType.OpenStateThemeSeason then
    if not theme_season_module:is_season_active() then
      self:set_lock_state(true)
    else
      self:set_lock_state(false)
    end
  end
  if self._func_cfg.IsLock then
    self:set_lock_state(true)
  end
  if not_null(self._trans_slider) then
    if open_state_type == OpenStateType.OpenStateMilestone and OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFootStep) then
      UIUtil.set_active(self._trans_slider, true)
      self._img_slider.fillAmount = le_mi_achievement_module:get_foot_step_progress()
    else
      UIUtil.set_active(self._trans_slider, false)
    end
  end
  self.open_state_type = open_state_type
  self._update_states = {}
  for i = 0, func_cfg.updateOpenstateIDs.Count - 1 do
    local update_state = func_cfg.updateOpenstateIDs[i]
    if update_state ~= OpenStateType.OpenStateNone and OpenStateUtil.GetStateIsOpen(update_state) then
      table.insert(self._update_states, update_state)
    end
  end
end

function M:_apply_theme_season_appearance()
  if not theme_season_module:is_season_active() then
    return
  end
  local season_icon = theme_season_module:get_season_phone_icon_path()
  if string.is_valid(season_icon) then
    UIUtil.set_image(self._icon, season_icon, self:get_load_proxy())
  end
  local season_name = theme_season_module:get_season_name()
  if string.is_valid(season_name) then
    UIUtil.set_text(self._txt, season_name)
  end
end

function M:check_unlock_anim()
  local extra = self:get_extra_data()
  if extra and extra.app_entrance_id == self._func_cfg.entranceId and extra.guide_open_type == GuideOpenPhoneShowType.None then
    self:_clear_anim_state()
    return
  end
  if self:_need_play_download_animation() then
    if not_null(self._animator_helper) then
      self._animator_helper:SetTriggerWithCallback(normal_trigger_name)
      InputManagerIns:lock_input_while(2)
      self._animator_helper:SetTriggerWithCallback(download_trigger_name, function()
        self:_refresh_red_dot()
      end, false)
    end
    self:_clear_anim_state()
  elseif self:_need_play_update_animation() then
    if not_null(self._animator_helper) then
      self._animator_helper:SetTriggerWithCallback(normal_trigger_name)
      InputManagerIns:lock_input_while(2)
      self._animator_helper:SetTriggerWithCallback(update_trigger_name)
    end
    self:_clear_anim_state()
  end
end

function M:_clear_anim_state()
  self:set_extra_data(nil)
  local unlock_anim = red_point_module.red_point_type.moblie_phone_func_unlock_anim
  if not red_point_module:is_recorded_with_id(unlock_anim, self._func_cfg.openStateType) then
    red_point_module:record_with_id(unlock_anim, self._func_cfg.openStateType)
  end
  local update_anim = red_point_module.red_point_type.mobile_phone_update_anim
  for _, update_state in pairs(self._update_states) do
    if not red_point_module:is_recorded_with_id(update_anim, update_state) then
      red_point_module:record_with_id(update_anim, update_state)
    end
  end
end

function M:_need_play_download_animation()
  if not self._func_cfg then
    return false
  end
  if self._func_cfg.unlockType == PhoneAppUnlockType.Default then
    return false
  end
  local extra = self:get_extra_data()
  if extra and extra.app_entrance_id == self._func_cfg.entranceId and extra.guide_open_type ~= GuideOpenPhoneShowType.Default then
    return extra.guide_open_type == GuideOpenPhoneShowType.Download
  end
  local unlock_anim_red_point_type = red_point_module.red_point_type.moblie_phone_func_unlock_anim
  local is_play_unlock_anim = red_point_module:is_recorded_with_id(unlock_anim_red_point_type, self._func_cfg.openStateType)
  return not is_play_unlock_anim
end

function M:_need_play_update_animation()
  if not self._func_cfg then
    return false
  end
  if self._func_cfg.updateType == PhoneAppUpdateType.Default then
    return false
  end
  local extra = self:get_extra_data()
  if extra and extra.app_entrance_id == self._func_cfg.entranceId and extra.guide_open_type ~= GuideOpenPhoneShowType.Default then
    return extra.guide_open_type == GuideOpenPhoneShowType.Update
  end
  local mobile_phone_update_anim = red_point_module.red_point_type.mobile_phone_update_anim
  for _, update_state in pairs(self._update_states) do
    if not red_point_module:is_recorded_with_id(mobile_phone_update_anim, update_state) then
      return true
    end
  end
  return false
end

function M:check_open_state(open_state)
  return self._func_cfg ~= nil and self._func_cfg.openStateType == open_state
end

function M:check_entrance_id(entrance_id)
  return self._func_cfg ~= nil and self._func_cfg.entranceId == entrance_id
end

function M:on_click()
  local open_state_type = self._func_cfg.openStateType
  if self._b_lock then
    if open_state_type == OpenStateType.OpenStateTaskBoard then
    elseif open_state_type == OpenStateType.OpenStateNpcDreamHouse then
      UIUtil.show_tips_by_text_id("NoPermission_Miyouzhu")
    elseif open_state_type == OpenStateType.OpenStateSceneOverheadEdit then
      UIUtil.show_tips_by_text_id("NoPermission_Island_Edit")
    elseif open_state_type == OpenStateType.OpenStateThemeSeason then
      if self._func_cfg.IsLock then
        UIUtil.show_tips_by_text_id("ThemeSeason_UI_093")
      else
        UIUtil.show_tips_by_text_id("ThemeSeason_UI_012")
      end
    else
      UIUtil.show_tips_by_text_id("Mobile_app_LockPrompt1", self._func_cfg.buttonName:ToStringExplicit())
    end
    return
  end
  if open_state_type == OpenStateType.OpenStateCamera then
    if not photo_module:check_can_enter_camera_with_tip() then
      return
    end
  elseif not Lua3CUtil.can_enter_function_entrance(self._func_cfg.entranceId, true) then
    UIUtil.show_tips_by_text_id("Common_Page_Lock_Tip")
    return
  end
  if open_state_type == OpenStateType.OpenStateHabitat and blueprint_habitat_module:try_block_habitat_with_tip() then
    return
  end
  if open_state_type == OpenStateType.OpenStateActivityCenter and activity_center_module:try_block_activity_center_with_tip() then
    return
  end
  if open_state_type == OpenStateType.OpenStateThemeSeason and theme_season_module:try_block_theme_season_with_tip() then
    return
  end
  if open_state_type == OpenStateType.OpenStateCurioGacha and gacha_module:try_block_gacha_with_tip() then
    return
  end
  if open_state_type == OpenStateType.OpenStateAppearanceApp and appearance_module:try_block_dress_up_with_tip() then
    return
  end
  if open_state_type == OpenStateType.OpenStateStarExpress and star_express_module:try_block_star_express_entrance_with_tip() then
    return
  end
  red_point_module:record_with_id(red_point_module.red_point_type.moblie_phone_new_app, self._func_cfg.openStateType)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.mobile_phone_open_app, "MobilePhoneOpenApp", {
    app_id = self._func_cfg.openStateType
  })
  self:_refresh_red_dot()
  lua_event_module:send_event(lua_event_module.event_type.phone_func_open, open_state_type)
  if open_state_type == OpenStateType.OpenStateCamera then
    return
  end
  if open_state_type == OpenStateType.OpenStateMap then
    CsMap3DManagerUtil.OpenMapUI()
    local params = {}
    params.opreate_type = "0"
    params.scene_id = tostring(level_module:get_cur_scene_id())
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.enter_map, "EnterMap", params)
    return
  end
  if open_state_type == OpenStateType.OpenStateMilestone then
    le_mi_achievement_module:open_le_mi_achieve_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateBiologyHandbook then
    UIManagerInstance:open("UI/Codex/CodexMainPage")
    return
  end
  if open_state_type == OpenStateType.OpenStateHouseScore then
    if GameSceneUtility.IsCurrentScenePlayerHome() or GameSceneUtility.CheckPlayerHousePathway() then
      InputManagerIns:lock_input(input_lock_from.Common)
      mi_tai_score_module:prepare_scene(function(succeeded)
        InputManagerIns:unlock_input(input_lock_from.Common)
        if succeeded then
          UIManagerInstance:open("UI/MiTaiScore/MiTaiScorePage")
        end
      end)
    else
      UIUtil.show_tips_by_text_id("MiTai_Score_Scene_Error_Tip")
    end
    return
  end
  if open_state_type == OpenStateType.OpenStateTaskBoard then
    memo_module:open_memo_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateAppearanceApp then
    if not star_express_module:has_tracking_order() then
      self.holder.holder:close()
      CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.mobile_appearance_open, "MobileAppearanceOpen", {})
      appearance_module:open_appearance_page()
    else
      star_express_module:show_confirm_exit_work_pop_up(function()
        star_express_module:change_working_state(function()
          if not star_express_module:is_working() then
            star_express_module:take_off_express_clothes()
            self.holder.holder:close()
            CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.mobile_appearance_open, "MobileAppearanceOpen", {})
            appearance_module:open_appearance_page()
          end
        end)
      end)
    end
    return
  end
  if open_state_type == OpenStateType.OpenStateTimeDiary then
    collection_module:open_collection_submit_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateTutorial then
    tutorial_module:open_tutorial_handbook_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateDiyHandbook then
    recipe_module:set_is_tool_table_state(false)
    recipe_module:open_diy_handbook_new_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateEscape then
    local function on_proceed()
      CsPerformanceManagerUtil.ShowPerformance(3012000001)
    end
    
    if not CsGameplayUtilitiesCommonUtil.TryInterceptBeforeSceneChange(on_proceed, nil) then
      on_proceed()
    end
    return
  end
  if open_state_type == OpenStateType.OpenStateFriendSystem then
    social_module:open_star_friend_social_page()
    return
  end
  if open_state_type == OpenStateType.OpenStatePhotoAlbum then
    photo_module:open_album_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateStellarBay then
    companion_star_module:open_detail()
    return
  end
  if open_state_type == OpenStateType.OpenStateStarExpress then
    star_express_module:notify_award_red_point_dirty()
    self.holder.holder:close()
    star_express_module:open_main_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateSceneOverheadEdit then
    if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseIslandBuild) then
      CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
      return
    end
    if world_editor_module:check_can_enter_world_editor() then
      self.holder.holder:close()
      world_editor_module:enter_world_editor()
      return
    end
    return
  end
  if open_state_type == OpenStateType.OpenStateNpcDreamHouse then
    if world_editor_module:try_block_npc_house_decor_with_tip() then
      return
    end
    UIManagerInstance:open("UI/MiYouZhu/MiYouZhuAppPage")
    return
  end
  if open_state_type == OpenStateType.OpenStateXhs then
    little_corner_module:open_little_corner_page(1)
    return
  end
  if open_state_type == OpenStateType.OpenStateThemeSeason then
    theme_season_module:open_theme_season_main_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateActivityCenter then
    activity_center_module:open_main_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateCurioShop then
    curio_emporium_module:open_curio_emporium_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateCurioGacha then
    gacha_module:open_main_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateHabitat then
    self.holder.holder:close()
    blueprint_habitat_module:open_main_page()
    return
  end
  if open_state_type == OpenStateType.OpenStateOfficialCommunityApp then
    local base_url = GlobalVars.OfficialCommunityUrl
    if not string.is_valid(base_url) then
      return
    end
    local lang_str = CS.miHoYo.HYG.LuaBridge.CsLocalizationManagerUtil.curLanguageStr or "zh-cn"
    local lang_param = "lang=" .. CS.UnityEngine.Networking.UnityWebRequest.EscapeURL(string.lower(tostring(lang_str)))
    local url = base_url
    if string.find(base_url, "?", 1, true) then
      url = base_url .. "&" .. lang_param
    else
      url = base_url .. "?" .. lang_param
    end
    local rp = CS.UnityEngine.Application.platform
    if rp == CS.UnityEngine.RuntimePlatform.WindowsPlayer or rp == CS.UnityEngine.RuntimePlatform.WindowsEditor then
      CsOpenURLUtil.OpenUrlExternal(url)
    else
      CsMiHoYoSDKManagerUtil.OpenUrlBySDK(url)
    end
    return
  end
  if open_state_type == OpenStateType.OpenStatePhonePlanting then
    crop_growth_module:open_page()
    return
  end
  Logger.LogError("PhonePageFuncItem:on_click open_state_type:" .. tostring(open_state_type))
end

function M:_open_star_map_page()
  InputManagerIns:lock_input(input_lock_from.Common)
  companion_star_module:init_star_river(companion_star_module.galaxy_type.companion_star, nil, function(success)
    InputManagerIns:unlock_input(input_lock_from.Common)
    if success then
      InputManagerIns:lock_input_while(1.1)
      companion_star_module:start_to_companion_star_camera()
      local content = {
        galaxy_type = companion_star_module.galaxy_type.companion_star,
        enter = true,
        galaxy_id = 1
      }
      UIManagerInstance:open("UI/CompanionStarMap/StarMapPage", content)
    end
  end)
end

function M:_show_red_point(red_point_type)
  self._cur_red_point_type = red_point_type
  self._red_point_container:ShowRedPoint(red_point_type)
end

function M:_show_num_red_point(num)
  self._cur_red_point_type = RedPointType.NumRP
  self._red_point_container:ShowNumRedPoint(num)
end

function M:get_red_point_type()
  return self._cur_red_point_type or RedPointType.None
end

function M:_refresh_red_dot(need_reset_tutorial_data)
  if not self._func_cfg then
    return
  end
  local ost = self._func_cfg.openStateType
  if ost == OpenStateType.OpenStateStarExpress then
    self:_refresh_star_express_red_point()
    return
  end
  if ost == OpenStateType.OpenStateBiologyHandbook then
    self:_refresh_wanxiang_handbook_red_point()
    return
  end
  if ost == OpenStateType.OpenStateThemeSeason and not theme_season_module:is_season_active() then
    self:_show_red_point(RedPointType.None)
    return
  end
  local has_recorded_red_point = red_point_module:is_recorded_with_id(red_point_module.red_point_type.moblie_phone_new_app, ost)
  if has_recorded_red_point and self:_need_play_download_animation() then
    return
  end
  self:_show_red_point(RedPointType.None)
  if ost == OpenStateType.OpenStateMilestone then
    self:_refresh_le_mi_red_point()
  elseif ost == OpenStateType.OpenStateHouseScore then
    self:_refresh_score_system_red_point()
  elseif ost == OpenStateType.OpenStateFriendSystem then
    self:_refresh_social_red_point()
  elseif ost == OpenStateType.OpenStateTimeDiary then
    self:_refresh_collection_red_point()
  elseif ost == OpenStateType.OpenStateMitaiApp then
    self:_refresh_mitai_red_point()
  elseif ost == OpenStateType.OpenStateTaskBoard then
    self:_refresh_task_red_point()
  elseif ost == OpenStateType.OpenStateNpcDreamHouse then
    self:_refresh_npc_house_order_red_point()
  elseif ost == OpenStateType.OpenStateTutorial then
    self:_refresh_tutorial_red_point(need_reset_tutorial_data)
  elseif ost == OpenStateType.OpenStateAppearanceApp then
    self:_refresh_appearance_red_point()
  elseif ost == OpenStateType.OpenStateXhs then
    self:_refresh_little_corner_red_point()
  elseif ost == OpenStateType.OpenStateActivityCenter then
    self:_refresh_activity_center_red_point()
  elseif ost == OpenStateType.OpenStateThemeSeason then
    self:_refresh_theme_season_red_point()
  elseif ost == OpenStateType.OpenStateCurioShop then
    self:_refresh_curio_shop_red_point()
  elseif ost == OpenStateType.OpenStateCurioGacha then
    self:_refresh_gacha_red_point()
  elseif ost == OpenStateType.OpenStateHabitat then
    self:_refresh_habitat_red_point()
  elseif ost == OpenStateType.OpenStatePhonePlanting then
    self:_refresh_crop_growth_red_point()
  end
  if not has_recorded_red_point and red_point_util:get_mobile_red_point_priority(RedPointType.NewRp) < red_point_util:get_mobile_red_point_priority(self:get_red_point_type()) then
    self:_show_red_point(RedPointType.NewRp)
  end
end

function M:_refresh_star_express_red_point()
  self:_show_red_point(red_point_util:star_express_red_point_state())
end

function M:_refresh_activity_center_red_point()
  self:_show_red_point(activity_center_module:get_phone_app_red_dot_type())
end

function M:_refresh_npc_house_order_red_point()
  if npc_house_order_module:has_unread_orders() and CsGameplayUtilitiesPermissionUtil.GetPermissionOfOperation(PlayerOpType.MiyouzhuApp) then
    self:_show_red_point(RedPointType.NewRp)
  else
    self:_show_red_point(RedPointType.None)
  end
end

function M:_refresh_tutorial_red_point(need_reset_tutorial_data)
  if need_reset_tutorial_data ~= false then
    tutorial_module:reset_hardware_info(InputManagerIns.is_touch() and 2 or 1)
  end
  if tutorial_module:has_any_red_point() then
    self:_show_red_point(RedPointType.StrongRP)
  else
    self:_show_red_point(RedPointType.None)
  end
end

function M:_refresh_mitai_red_point()
  local has_red_point = false
  local orders = list_to_table(CsMiTaiModuleUtil.GetMiTaiOrderPanelDataList())
  for _, order in ipairs(orders) do
    if not red_point_module:is_recorded_with_id(red_point_module.red_point_type.mitai_unread_order, order.Id) then
      has_red_point = true
      break
    end
  end
  if has_red_point then
    self:_show_red_point(RedPointType.StrongRP)
  else
    self:_show_red_point(RedPointType.None)
  end
end

function M:_refresh_collection_red_point()
  local red_point_type = RedPointUtil:collection_red_point_state()
  self:_show_red_point(red_point_type)
end

function M:_refresh_task_red_point()
  local red_point_type = RedPointUtil:memo_red_point_state()
  self:_show_red_point(red_point_type)
end

function M:_refresh_le_mi_red_point()
  local red_point_type, need_show_red_point = RedPointUtil:le_mi_red_point_state()
  self:_show_red_point(red_point_type)
end

function M:_refresh_wanxiang_handbook_red_point()
  local point_type = red_point_util:get_codex_red_point_state()
  if point_type == RedPointType.None then
    local has_recorded_red_point = red_point_module:is_recorded_with_id(red_point_module.red_point_type.moblie_phone_new_app, OpenStateType.OpenStateBiologyHandbook)
    if not has_recorded_red_point then
      point_type = RedPointType.NewRp
    end
  end
  self:_show_red_point(point_type)
end

function M:_refresh_score_system_red_point()
  local red_point_type = red_point_util:score_system_red_point_state()
  self:_show_red_point(red_point_type)
end

function M:_refresh_appearance_red_point()
  self:_show_red_point(RedPointType.None)
end

function M:_refresh_social_red_point()
  local red_point_type, need_show_red_point = RedPointUtil:social_red_point_state()
  if 0 < need_show_red_point then
    self:_show_num_red_point(need_show_red_point)
    return
  end
  self:_show_red_point(red_point_type)
end

function M:_refresh_little_corner_red_point()
  local red_point_type, num = little_corner_module:get_little_corner_entrance_red_dot_state()
  self._cur_red_point_type = red_point_type
  little_corner_module:apply_red_point(self._red_point_container, red_point_type, num)
end

function M:_refresh_theme_season_red_point()
  local red_point_type = theme_season_module:get_season_entry_red_point_type()
  self:_show_red_point(red_point_type)
end

function M:_refresh_curio_shop_red_point()
  local red_point_type = curio_emporium_module:get_curio_emporium_red_point_type()
  self:_show_red_point(red_point_type)
end

function M:_refresh_gacha_red_point()
  local red_point_type = gacha_module:get_entrance_red_point_type()
  self:_show_red_point(red_point_type)
end

function M:_refresh_habitat_red_point()
  local red_point_type = blueprint_habitat_module:get_entrance_red_point_type()
  self:_show_red_point(red_point_type)
end

function M:_refresh_crop_growth_red_point()
  self:_show_red_point(red_point_util:crop_growth_red_point_state())
end

return M
