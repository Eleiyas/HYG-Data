local M = G.Class("EntrancePanel", G.UIPanel)
local base = G.UIPanel
local npc_star_explore_together_panel_cls = "UI/MainPage/NpcStarExploreTogetherPanel"
local entrance_btn_item_cls = "UI/MainPage/EntrancePanelButtonItem"
local spring_notice_panel_cls = "UI/MainActivity_y1/SpringFestival/SpringFestivalNotice/SpringFestivalCommonNoticePanel"
local accompanying_btn_tips_cls = "UI/Accompanying/AccompanyingBtnTips"
local HUD_TIP_DURATION_SEC = 15
local HUD_TIP_KIND_FRIEND = "friend"
local HUD_TIP_KIND_BP_GIFT = "bp_gift"
local HUD_TIP_KIND_VOICE = "voice"
local BP_GIFT_TIP_FROM_TEXT_ID = "ThemeSeason_UI_067"
local VOICE_DOWNLOAD_FINISH_TEXT_ID = "Voice_Download_Finish_Tip"
local ENTRANCE_PANEL_DEBUG = true
local AI_QUEUE_APPRAISAL_GAMEPLAY_TYPE = 3
local AI_QUEUE_APPRAISAL_ACTIVITY_ID = 2
local MENU_WHEEL_LONG_PRESS_MS = 350
local ACCOMPANYING_BTN_TIPS_LOAD_STATE = {
  None = 0,
  Loading = 1,
  Loaded = 2
}

local function _log_entrance_diag(self, stage, extra)
  if not ENTRANCE_PANEL_DEBUG then
    return
  end
  local top_right_active = not is_null(self._obj_top_line1) and self._obj_top_line1.activeSelf or false
  local msg = string.format("[EntrancePanelDiag] stage=%s frame=%s time=%.3f is_active=%s top_right_active=%s cur_state=%s", tostring(stage), tostring(Time.frameCount), Time.realtimeSinceStartup, tostring(self.is_active), tostring(top_right_active), tostring(self.get_cur_ui_state and self:get_cur_ui_state() or "nil"))
  if string.is_valid(extra) then
    msg = msg .. " " .. extra
  end
  Logger.Log(msg)
end

local GACHA_HUD_LOCK_CONFIG_ID = 18

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/EntrancePanel"
  self._cur_coin = 0
  self._aqi_panel = nil
  self._npc_star_explore_together_panel = nil
  self._star_coin_tip_count = 0
  self._star_island_info_dirty = false
  self._star_island_reward_dirty = false
  self._ai_state_tip = nil
  self._ai_state_tip_loading = false
  self._star_friend_item = nil
  self._lantern_wish_item = nil
  self._is_activity_matching = false
  self._legacy_match_activity_id = 0
  self._ai_queue_connection_suspended = false
  self._hud_tip_current = nil
  self._hud_tip_pending = {}
  self._hud_tip_coroutine = nil
  self._jump_friend_uid = 0
  self._cur_online_count = 0
  self._bp_gift_tip_sender_uid = 0
  self._bp_gift_tip_show_seq = 0
  self._common_btn_items = {}
  self._common_btn_cfgs = nil
  self._top_line1_base_child_count = 0
  self._pending_guide_unlock_anim = nil
  self._last_ping_ms = nil
  self._theme_season_tip_coroutine = nil
  self._spring_notice_panel = nil
  self._accompanying_btn_tips = nil
  self._accompanying_btn_tips_load_state = ACCOMPANYING_BTN_TIPS_LOAD_STATE.None
  self._menu_wheel_cd_holder = {}
end

function M:on_create()
  base.on_create(self)
  self:_bind_callbacks()
  self:_refresh_aqi_panel()
  self._online_visitor_pool = {
    pool = {},
    active = {}
  }
  self._online_visitor_cls = "UI/MainPage/OnlineHeadItem"
  self._reward_list_pool = {
    pool = {},
    active = {}
  }
  self._reward_item_cls = "UI/MainPage/RewardItem"
  UIUtil.set_active(self._trans_common_btn, false)
  self._star_friend_item = self:add_panel("UI/MainPage/StarFriendButtonItem", self._obj_look_star_field)
  self._common_btn_cfgs = LocalDataUtil.get_table(typeof(EntranceHUDButtonCfg))
  self._top_line1_base_child_count = self._obj_top_line1.transform.childCount
  self:_ensure_spring_notice_panel()
end

function M:_ensure_spring_notice_panel()
  if self._spring_notice_panel then
    return self._spring_notice_panel
  end
  if spring_festival_gate_module == nil or spring_festival_gate_module.is_common_notice_gate_open == nil or not spring_festival_gate_module:is_common_notice_gate_open() then
    return nil
  end
  self._spring_notice_panel = self:add_panel_async(spring_notice_panel_cls, nil, self.trans, function(panel)
    local scene_type = spring_festival_notice_module and spring_festival_notice_module.scene_type and spring_festival_notice_module.scene_type.main_page or 1
    panel:setup_notice_host(scene_type, function()
      return self._btn_online_authority and self._btn_online_authority.transform or nil
    end)
    panel:hide_notice()
    if self.is_active then
      panel:on_notice_host_enable()
    end
  end)
  return self._spring_notice_panel
end

function M:_bind_callbacks()
  self:bind_callback(self._btn_star_core, pack_with_entrance_3c(self, M._on_btn_star_core_click, FunctionEntranceType.LucaHeart))
  self:bind_callback(self._btn_camera, pack(self, M._enter_photograph))
  self:bind_callback(self._btn_mobile, pack(self, M._on_btn_mobile))
  self:bind_callback(self._btn_na_luo_letter, pack_with_entrance_3c(self, M._on_btn_na_luo_letter_click, FunctionEntranceType.NaLuoLetter, false))
  self:bind_callback(self._btn_exit, pack(self, M._on_btn_exit_btn_click))
  self:bind_callback(self._btn_jump_to_friend, pack_with_entrance_3c(self, M._on_btn_jump_to_friend_click, FunctionEntranceType.FriendSystem))
  self:bind_callback(self._btn_close_online, pack(self, M._on_btn_close_online_click))
  self:bind_callback(self._btn_online_authority, pack_with_entrance_3c(self, M._on_btn_online_authority_click, FunctionEntranceType.OnlineAuthority))
  if not_null(self._btn_view_apply) then
    self:bind_callback(self._btn_view_apply, pack_with_3c(self, self._on_btn_view_apply_click))
  end
  if not_null(self._btn_bp_gift_tip) then
    self:bind_callback(self._btn_bp_gift_tip, pack_with_3c(self, M._on_btn_bp_gift_tip_click))
  end
  self:bind_callback(self._btn_action, pack_with_entrance_3c(self, M._on_btn_action_click, FunctionEntranceType.ChatAction, false))
  self:bind_callback(self._btn_open_input, pack_with_entrance_3c(self, M._on_btn_chat_click, FunctionEntranceType.MainChat, false))
  self:bind_callback(self._btn_dance_match, pack_with_entrance_3c(self, M._on_btn_dance_match_click, FunctionEntranceType.DanceMatch, false))
end

function M:on_enable()
  base.on_enable(self)
  self:_ensure_ai_state_tip()
  if hud_info_module.is_star_coin_tip_showing ~= true then
    self._star_coin_tip_count = 0
  end
  self:refresh()
  local spring_notice_panel = self:_ensure_spring_notice_panel()
  if spring_notice_panel then
    spring_notice_panel:on_notice_host_enable()
  end
  if self._ai_state_tip then
    self._ai_state_tip:on_host_enabled()
  end
  self:_try_consume_pending_match_dialog()
end

function M:refresh()
  if is_null(self.game_obj) then
    return
  end
  self:_set_left_btn_state(0)
  CsPlayerVisitModuleUtil.SocialPlayerQueryMainlandPermissionReq(player_module:get_player_uid())
  self:_refresh_bag_btn_ui()
  self:refresh_edit_btn()
  self:refresh_island_edit_btn()
  self:_refresh_task_btn()
  self:_refresh_luca_btn()
  self:_refresh_exit_btn_show_state()
  self.game_config = CsGameManagerUtil.gameConfig
  UIUtil.set_active(self._btn_exit, self:_is_show_btn_exit())
  self:_refresh_mobile_btn()
  self:_refresh_online_state()
  self:_refresh_companion_star_state()
  self:refresh_npc_house_order_btn()
  self:_refresh_evaluate_btn()
  self:_refresh_lemi_btn()
  self:_refresh_activity_center_btn()
  self:_refresh_theme_season_btn()
  self:_refresh_quit_cur_player_behavior_btn_state()
  self.holder:refresh_ability_availability()
  self:_refresh_chat_btn_state()
  self:_refresh_na_luo_letter_btn()
  self:_refresh_camera_btn()
  self:_refresh_slot_button()
  local island_data = CsStarExplorePrepareModuleUtil.GetCurIslandData()
  if not_null(island_data) then
    self._island_coin_progress = island_data.TokenProgress
    if not_null(self._island_coin_progress) then
      self._get_reward_count = self._island_coin_progress.Current
    else
      self._get_reward_count = 0
    end
  end
  self:_refresh_star_island_info()
  self:_refresh_star_island_reward_list()
  self:_show_friend_tips()
  self:_refresh_galactic_bazaar_btn()
  self:refresh_island_energy_on_init()
  self:_refresh_gacha_btn()
  self:_refresh_gallery_coin_panel()
  self:_ensure_accompanying_btn_tips()
end

function M:refresh_edit_btn()
  local is_show = GameSceneUtility.IsCurrentScenePlayerHome() and OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateHomeDecoration) and not CsInteractionUtil.IsFurnitureEditForbidden()
  if is_show then
    self:show_button(FunctionEntranceType.Edit)
  else
    self:hide_button(FunctionEntranceType.Edit)
  end
end

function M:refresh_island_edit_btn()
  local is_show = level_module:cur_level_is_main() and player_module:is_local_player_scene_owner() and OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateSceneOverheadEdit)
  if is_show then
    self:show_button(FunctionEntranceType.IslandEdit)
  else
    self:hide_button(FunctionEntranceType.IslandEdit)
  end
end

function M:on_disable()
  base.on_disable(self)
  if self._spring_notice_panel then
    self._spring_notice_panel:on_notice_host_disable()
  end
  if self._star_friend_item then
    self._star_friend_item:hide()
  end
  if self._lantern_wish_item then
    self._lantern_wish_item:hide()
  end
  self:_clear_hud_tip_slot()
  self._jump_friend_uid = 0
  UIUtil.set_active(self._obj_new_apply_tip, false)
  if not is_null(self._obj_bp_gift_tip) then
    UIUtil.set_active(self._obj_bp_gift_tip, false)
    self._bp_gift_tip_sender_uid = 0
  end
  if not is_null(self._theme_season_tip_coroutine) then
    CsCoroutineManagerUtil.StopCoroutine(self._theme_season_tip_coroutine)
    self._theme_season_tip_coroutine = nil
  end
  CsSocialModuleUtil.ClearFriendTipsInfoQueue()
  galactic_bazaar_module:set_match_state(false)
  self._pending_guide_unlock_anim = nil
  CoolDownManagerIns:unregister(self._menu_wheel_cd_holder)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaTopButtonRefresh, pack(self, M.refresh))
  self:add_evt_listener(EventID.LuaOpenStateNotify, pack(self, M.refresh))
  self:add_evt_listener(EventID.LuaPlayEntranceHUDButtonAnim, pack(self, M.play_hud_button_unlock_anim))
  self:add_evt_listener(EventID.OnPingUpdate, pack(self, M._on_ping_update))
  self:add_evt_listener(EventID.LuaTopOnlineButtonRefresh, pack(self, M._refresh_online_state))
  self:add_evt_listener(EventID.OnVisitorInfoChange, pack(self, M._refresh_online_state))
  self:add_evt_listener(EventID.LuaRefreshMemoPoint, pack(self, M._refresh_task_btn))
  self:add_evt_listener(EventID.OnEntityHandbookReadStateChange, function()
    red_point_util:mark_mobile_red_point_state_dirty()
    self:_schedule_red_point_refresh()
  end)
  self:add_evt_listener(EventID.OnChapterStartNotify, function()
    red_point_util:mark_mobile_red_point_state_dirty()
    self:_schedule_red_point_refresh()
  end)
  self:add_evt_listener(EventID.RefreshPhoneRed, function()
    red_point_util:mark_mobile_red_point_state_dirty()
    self:_schedule_red_point_refresh()
  end)
  self:add_evt_listener(EventID.CodexDataUpdate, pack(self, M._refresh_codex_mobile_red_point))
  self:add_evt_listener(EventID.OnAllCodexDataUpdate, pack(self, M._refresh_codex_mobile_red_point))
  self:add_lua_listener(lua_event_module.event_type.codex_total_reward_taken, pack(self, M._refresh_codex_mobile_red_point))
  self:add_lua_listener(lua_event_module.event_type.on_codex_sub_type_progress_reward_taken, pack(self, M._refresh_codex_mobile_red_point))
  self:add_lua_listener(lua_event_module.event_type.on_get_codex_topic_reward, pack(self, M._refresh_codex_mobile_red_point))
  self:add_evt_listener(EventID.RefreshSDKInfoRedPoint, function()
    red_point_util:mark_mobile_red_point_state_dirty("custom_svc")
    self:_schedule_red_point_refresh()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_friend_request_infos_update, function()
    self:_refresh_mobile_social_red_point()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_add_passerby_request, function(notify)
    self:_refresh_mobile_social_red_point()
    if notify.SourceType == AddPasserBySourceType.Scan then
      return
    end
    self:_show_friend_tips()
  end)
  self:add_evt_listener(EventID.OnPasserByAddRecvSignalRecordNotify, function()
    self:_refresh_mobile_social_red_point()
    self:_show_friend_tips()
  end)
  self:add_evt_listener(EventID.OnPasserByDelRecvSignalRecordNotify, function()
    self:_refresh_mobile_social_red_point()
  end)
  self:add_lua_listener(lua_event_module.event_type.show_bp_gift_tip, pack(self, M._on_show_bp_gift_tip))
  self:add_lua_listener(lua_event_module.event_type.refresh_chat_red_state, function()
    self:_check_new_chat_audio()
    self:_refresh_mobile_social_red_point()
    red_point_util:mark_mobile_red_point_state_dirty("social_gift")
    self:_schedule_red_point_refresh()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_new_friend_request, function()
    self:_show_new_apply_tip(UIUtil.get_text_by_id("SOCIAL_FRIEND_NEWFRIEND_INFORMATION"))
  end)
  self:add_lua_listener(lua_event_module.event_type.on_mails_update, function()
    red_point_util:mark_mobile_red_point_state_dirty("mail")
    self:_schedule_red_point_refresh()
  end)
  self:add_lua_listener(lua_event_module.event_type.letter_update, function()
    red_point_util:mark_mobile_red_point_state_dirty("mail")
    self:_schedule_red_point_refresh()
  end)
  self:add_lua_listener(lua_event_module.event_type.diy_group_recipe, function()
    red_point_util:mark_mobile_red_point_state_dirty("diy_recipe")
    self:_schedule_red_point_refresh()
  end)
  self:add_evt_listener(EventID.onAfterLanguageChange, pack(self, M._refresh_common_btn_text))
  self:add_evt_listener(EventID.onUpdateDownloadingUI, pack(self, M._on_download_progress_update))
  self:add_evt_listener(EventID.LuaCutPlayerEquipTool, pack(self, M.refresh_island_energy_by_tool_state))
  self:add_evt_listener(EventID.OnCompanionStarDataRefresh, pack(self, M._refresh_companion_star_state))
  self:add_evt_listener(EventID.OnSocketDisconnected, function()
    self._ai_queue_connection_suspended = true
    self:_close_legacy_appraisal_match_ui()
  end)
  
  local function on_ai_queue_connection_resumed()
    if not self._ai_queue_connection_suspended then
      return
    end
    self._ai_queue_connection_suspended = false
    if self._ai_state_tip then
      self._ai_state_tip:refresh_appraisal_projection("host_connection_resumed")
    else
      self:_refresh_galactic_bazaar_btn()
    end
  end
  
  self:add_evt_listener(EventID.luaCloseNetError, on_ai_queue_connection_resumed)
  self:add_evt_listener(EventID.OnNpcHouseOrderPlaced, pack(self, M.refresh_npc_house_order_btn))
  self:add_evt_listener(EventID.WorldLockData.OnOccupiedNpcChangedForLua, pack(self, M.refresh_npc_house_order_btn))
  self:add_evt_listener(EventID.Performance.OnRollerBrushEnterTPS, pack(self, M._on_roller_brush_enter_tps))
  self:add_evt_listener(EventID.Performance.OnRollerBrushExitTPS, pack(self, M._on_roller_brush_exit_tps))
  self:add_evt_listener(EventID.NaLuoLetterVisibilityUpdate, pack(self, M._refresh_na_luo_letter_btn))
  self:add_evt_listener(EventID.OnGatherLoadUpdate, pack(self, M._refresh_social_bag_load))
  self:add_evt_listener(EventID.LuaAfterConstructionSiteStateChange, function()
    self:_refresh_mobile_btn()
    self:_refresh_companion_star_state(nil)
  end)
  self:add_lua_listener(lua_event_module.event_type.refresh_le_mi_red_point, function()
    red_point_util:mark_mobile_red_point_state_dirty("le_mi")
    self:_refresh_button_redpoint(FunctionEntranceType.Lemi)
    self:_refresh_lemi_slider()
    self:_schedule_red_point_refresh()
  end)
  self:add_lua_listener(lua_event_module.event_type.set_ability_availability, function()
    self:_refresh_quit_cur_player_behavior_btn_state()
    self.holder:refresh_ability_availability()
  end)
  self:add_evt_listener(EventID.LuaTrackingChange, function()
    self:_refresh_task_btn()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_new_get_reaction, function(ids)
    ids = list_to_table(ids)
    local is_have_new = false
    for _, id in ipairs(ids) do
      local is_new = not red_point_module:is_recorded_with_id(red_point_module.red_point_type.new_action, id)
      is_have_new = is_have_new or is_new
      if is_new then
        local cfg = ExcelDataUtil.get_value(typeof(BReactionCfg), id)
        UIUtil.set_image(self._img_action_icon, cfg.iconpath, self:get_load_proxy())
      end
    end
    if self.is_active then
      UIUtil.set_active(self._obj_new_action_tip, false)
      UIUtil.set_active(self._obj_new_action_tip, is_have_new)
    else
      self._need_show_new_action_tip = true
    end
  end)
  self:add_evt_listener(EventID.LuaSetLoadingState, function(state)
    self._is_activity_matching = false
    self._legacy_match_activity_id = 0
    UIUtil.set_active(self._btn_dance_match, false)
    galactic_bazaar_module:set_match_state(false)
    galactic_bazaar_module:set_match_state_to_open_tool(false)
    if state then
      if self._spring_notice_panel then
        self._spring_notice_panel:cancel_notice_display()
      end
    else
      self:_refresh_theme_season_btn()
      self:_refresh_galactic_bazaar_btn()
      CsCoroutineManagerUtil.Invoke(0.5, function()
        if is_null(self.trans) or not self.is_active then
          return
        end
        self:check_all_unlock_anim()
      end)
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.spring_festival_daily_notice_show, function(logic_day)
    self:_ensure_spring_notice_panel()
    if self._spring_notice_panel and not is_null(self._spring_notice_panel.game_obj) and self._spring_notice_panel.on_daily_refresh_notify then
      self._spring_notice_panel:on_daily_refresh_notify(logic_day)
      return
    end
    Logger.Log("[SpringFestivalNotice] daily_notice show before notice panel ready")
  end)
  self:add_evt_listener(EventID.OnActivityListChanged, function()
    self:_ensure_spring_notice_panel()
  end)
  self:add_evt_listener(EventID.OnActivityDataAdded, function(activity_id)
    if spring_festival_gate_module == nil or spring_festival_gate_module.get_drop_rate_up_activity_id == nil then
      return
    end
    local target_id = spring_festival_gate_module:get_drop_rate_up_activity_id()
    if target_id <= 0 or tonumber(activity_id) ~= target_id then
      return
    end
    self:_ensure_spring_notice_panel()
  end)
  self:add_evt_listener(EventID.TrackerUpdateNotify, function(tracker_id)
    if tonumber(tracker_id) ~= 8010 then
      return
    end
    self:_ensure_spring_notice_panel()
  end)
  self:add_evt_listener(EventID.SpringFestivalSyncDataNotify, function()
    self:_ensure_spring_notice_panel()
    if self._spring_notice_panel and not is_null(self._spring_notice_panel.game_obj) and self._spring_notice_panel.on_sync_data_notify then
      self._spring_notice_panel:on_sync_data_notify()
    end
  end)
  if spring_festival_notice_module and spring_festival_notice_module.try_consume_initial_sync_data then
    spring_festival_notice_module:try_consume_initial_sync_data()
  end
  self:add_evt_listener(EventID.SceneActivity.LuaOpenMatchPanel, function(activity_id)
    self:_refresh_galactic_bazaar_btn()
    self:_try_consume_pending_match_dialog()
  end)
  self:add_evt_listener(EventID.SceneActivity.LuaCloseGalacticBazaarMatchingDialog, function()
    self._legacy_match_activity_id = 0
    self._is_activity_matching = false
    self:_refresh_mobile_btn()
    UIUtil.set_active(self._btn_dance_match, false)
    galactic_bazaar_module:set_match_state(false)
    galactic_bazaar_module:set_match_state_to_open_tool(false)
    local dialog = UIManagerInstance:is_show("UI/GalacticBazaar/GalacticBazaarActivityMatchDialog")
    if dialog then
      dialog:close_self()
    end
  end)
  self:add_evt_listener(EventID.SceneActivity.OnSceneActivityPlayerChanged, function(activity_id)
    if activity_id == AI_QUEUE_APPRAISAL_ACTIVITY_ID then
      self._ai_queue_connection_suspended = false
    end
    self:_refresh_galactic_bazaar_btn()
    self:_try_consume_pending_match_dialog()
  end)
  self:add_evt_listener(EventID.OnStellarSeaStarDataNotify, function(data)
    if data.TokenProgress then
      self._island_progress = data.TokenProgress
      self:_refresh_star_island_info()
    end
  end)
  self:add_evt_listener(EventID.LuaOpenNewMaterialStarTip, function()
    self:_refresh_star_island_reward_list()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_get_item_common_dialog_wait_close_closed, function()
    self:_refresh_star_island_reward_list()
  end)
  self:add_evt_listener(EventID.OnReqLeaveIsland, function()
    self:_on_btn_exit_click()
  end)
  self:add_evt_listener(EventID.ShowGetCoinTip, function()
    self._star_coin_tip_count = (self._star_coin_tip_count or 0) + 1
    UIUtil.set_active(self._trans_star_island, false)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_get_star_coin_tip_show, function()
    UIUtil.set_active(self._trans_star_island, false)
  end)
  self:add_evt_listener(EventID.LuaShowIslandQualityTips, function()
    UIUtil.set_active(self._trans_star_island, false)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_get_star_coin_tip_finished, function(index)
    self._star_coin_tip_count = math.max((self._star_coin_tip_count or 1) - 1, 0)
    self:_try_show_star_island_info()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_island_quality_tip_finished, function()
    self:_try_show_star_island_info()
  end)
  self:add_evt_listener(EventID.OnPlayerVisitMainIslandPermission, function(permission)
    self._permission = permission
    self:_refresh_online_state()
  end)
  self:add_evt_listener(EventID.SceneEcologyCapacityChange, function()
    self:refresh_island_energy()
  end)
  self:add_evt_listener(EventID.OnBazzarDailyTaskChanged, function()
    self:_refresh_button_redpoint(FunctionEntranceType.GalacticBazaar)
  end)
  self:add_evt_listener(EventID.OnBazzarStartupReward, function()
    self:_refresh_button_redpoint(FunctionEntranceType.GalacticBazaar)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_galactic_new_startup_task_completed_state_changed, function(index)
    self:_refresh_button_redpoint(FunctionEntranceType.GalacticBazaar)
  end)
  self:add_lua_listener(lua_event_module.event_type.set_left_right_show_state, function(state)
    self:_set_left_btn_state(state and 0 or 1)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_little_corner_reward_notify_reddot_state_event, function()
    red_point_util:mark_mobile_red_point_state_dirty("little_corner")
    self:_schedule_red_point_refresh()
  end)
  self:add_evt_listener(EventID.OnPasserByChangeNotify, function(notify)
    self:_show_friend_tips()
  end)
  self:add_evt_listener(EventID.GachaDataAllUpdate, function()
    self:_refresh_button_redpoint(FunctionEntranceType.Gacha)
  end)
  self:add_lua_listener(lua_event_module.event_type.refresh_activity_center_red_point, function()
    self:_refresh_button_redpoint(FunctionEntranceType.ActivityCenter)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_theme_season_data_changed, pack(self, M._refresh_theme_season_btn))
  self:add_lua_listener(lua_event_module.event_type.on_npc_goods_exchanged, pack(self, M._refresh_theme_season_btn))
  self:add_lua_listener(lua_event_module.event_type.on_season_daily_mission_update, pack(self, M._refresh_theme_season_btn))
  self:add_lua_listener(lua_event_module.event_type.on_season_daily_mission_changed, pack(self, M._refresh_theme_season_btn))
  self:add_evt_listener(EventID.OnCodexSeasonNumRewardUpdate, pack(self, M._refresh_theme_season_btn))
  self:add_evt_listener(EventID.OnEmergencySwitchStateChanged, function()
    self:_refresh_activity_center_btn()
    self:_refresh_theme_season_btn()
    self:_refresh_gacha_btn()
  end)
  self:add_lua_listener(lua_event_module.event_type.refresh_gallery_coin_panel, pack(self, M._refresh_gallery_coin_panel))
  self:add_evt_listener(EventID.LuaMutualBenefitStateChanged, function(type)
    self:_ensure_accompanying_btn_tips()
  end)
end

function M:_is_fish_island()
  return false
end

function M:set_first_sibling()
  self.trans:SetAsFirstSibling()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Map, pack_with_entrance_3c(self, M._press_map, FunctionEntranceType.Map))
  self:bind_input_and_btn(ActionType.Act.Photograph, self._btn_camera)
  self:bind_input_and_fun(ActionType.Act.OpenPhone, pack(self, M._on_quick_open_mobile))
  self:bind_input_and_btn(ActionType.Act.OpenChatAction, self._btn_action)
  self:bind_input_and_btn(ActionType.Act.OpenChat, self._btn_open_input)
  self:bind_input_and_fun(ActionType.Act.Y, self._on_y_btn)
  self:bind_input_and_fun(ActionType.Act.StarFriend, self._on_star_friend_btn)
  self:bind_input_and_fun(ActionType.Act.Eat, self.on_eat_shortcut)
  self:bind_input_and_fun(ActionType.Act.ToolWheel, pack_with_3c(self, M._on_press_tool_wheel))
  self:bind_input_and_fun(ActionType.Act.MenuWheel, pack(self, M._on_menu_wheel_pressed), ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.MenuWheel, pack(self, M._on_menu_wheel_released), ActionType.EType.ButtonReleased)
  self:bind_input_and_fun(ActionType.Act.GroundSwitch, pack_with_3c(self, M._on_press_ground_switch))
  self:bind_input_and_fun(ActionType.Act.GuideHandBook, pack_with_entrance_3c(self, M._on_press_guide_hand_book, FunctionEntranceType.Tutorial))
  self:bind_input_and_fun(ActionType.Act.GuideHandBookJoystick, pack_with_entrance_3c(self, M._on_press_guide_hand_book, FunctionEntranceType.Tutorial), ActionType.EType.ButtonLongPressed)
  self:bind_input_and_fun(ActionType.Act.OpenTask, pack_with_entrance_3c(self, M._press_task, FunctionEntranceType.Task))
end

function M:_on_press_guide_hand_book()
  tutorial_module:open_tutorial_handbook_page(true)
end

function M:_on_press_tool_wheel()
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.open_tool_wheel_panel, "OpenToolWheelPanel", {
    info = "on_press_tool_wheel"
  })
  lua_event_module:send_event(lua_event_module.event_type.on_tool_wheel_down)
end

function M:_on_press_menu_wheel()
  lua_event_module:send_event(lua_event_module.event_type.on_menu_wheel_down)
end

function M:_on_menu_wheel_pressed()
  CoolDownManagerIns:unregister(self._menu_wheel_cd_holder)
  CoolDownManagerIns:register(self._menu_wheel_cd_holder, MENU_WHEEL_LONG_PRESS_MS / 1000, pack_with_3c(self, M._on_press_menu_wheel))
end

function M:_on_menu_wheel_released()
  CoolDownManagerIns:unregister(self._menu_wheel_cd_holder)
end

function M:_on_press_ground_switch()
  lua_event_module:send_event(lua_event_module.event_type.on_ground_switch_pressed)
end

function M:_on_roller_brush_enter_tps()
  self._ground_setting_guid = UIManagerInstance:open("UI/GroundSetting/GroundSettingNewPage")
end

function M:_on_roller_brush_exit_tps()
  if self._ground_setting_guid then
    UIManagerInstance:close(self._ground_setting_guid)
    self._ground_setting_guid = nil
  end
end

function M:late_update(deltaTime)
  self:_refresh_slot_button()
end

function M:_on_ping_update(ping)
  if self._last_ping_ms ~= ping then
    self._last_ping_ms = ping
    UIUtil.set_text(self._ping_txt, tostring(ping) .. "ms")
  end
end

function M:_on_view_tip()
  if self:_is_showing_hud_tip(HUD_TIP_KIND_FRIEND) and self._obj_new_apply_tip.activeSelf then
    self:_on_btn_view_apply_click()
    return true
  end
  return false
end

function M:_check_new_chat_audio()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFriendSystem) then
    return
  end
  local message_state = RedPointUtil.friend_chat_red_point_state()
  if self._obj_new_message.activeSelf == false and message_state ~= RedPointType.None then
    AudioManagerIns:post_event(WType.event.Play_ui_fb_friend_newMessage, nil, nil, nil, nil)
  end
end

function M:_request_hud_tip(kind, show, hide, on_end)
  if self._is_activity_matching and (kind == HUD_TIP_KIND_FRIEND or kind == HUD_TIP_KIND_VOICE) then
    return
  end
  local request = {
    kind = kind,
    show = show,
    hide = hide,
    on_end = on_end
  }
  local current = self._hud_tip_current
  if current ~= nil and current.kind == kind then
    self._hud_tip_current = request
    show()
    self:_restart_hud_tip_timer()
    return
  end
  for i = 1, #self._hud_tip_pending do
    if self._hud_tip_pending[i].kind == kind then
      self._hud_tip_pending[i] = request
      return
    end
  end
  table.insert(self._hud_tip_pending, request)
  self:_try_show_next_hud_tip()
end

function M:_try_show_next_hud_tip()
  if self._hud_tip_current ~= nil then
    return
  end
  local request = table.remove(self._hud_tip_pending, 1)
  if request == nil then
    return
  end
  self._hud_tip_current = request
  request.show()
  self:_restart_hud_tip_timer()
end

function M:_restart_hud_tip_timer()
  if not is_null(self._hud_tip_coroutine) then
    CsCoroutineManagerUtil.StopCoroutine(self._hud_tip_coroutine)
  end
  self._hud_tip_coroutine = CsCoroutineManagerUtil.Invoke(HUD_TIP_DURATION_SEC, function()
    self._hud_tip_coroutine = nil
    self:_finish_cur_hud_tip()
  end)
end

function M:_finish_cur_hud_tip()
  local current = self._hud_tip_current
  self._hud_tip_current = nil
  if current == nil then
    self:_try_show_next_hud_tip()
    return
  end
  current.hide(function()
    if current.on_end ~= nil then
      current.on_end()
    end
    self:_try_show_next_hud_tip()
  end)
end

function M:_clear_hud_tip_slot()
  if not is_null(self._hud_tip_coroutine) then
    CsCoroutineManagerUtil.StopCoroutine(self._hud_tip_coroutine)
    self._hud_tip_coroutine = nil
  end
  local current = self._hud_tip_current
  self._hud_tip_current = nil
  self._hud_tip_pending = {}
  if current ~= nil then
    current.hide(function()
    end)
  end
end

function M:_is_showing_hud_tip(kind)
  return self._hud_tip_current ~= nil and self._hud_tip_current.kind == kind
end

function M:_has_hud_tip(kind)
  if self._hud_tip_current ~= nil and self._hud_tip_current.kind == kind then
    return true
  end
  for i = 1, #self._hud_tip_pending do
    if self._hud_tip_pending[i].kind == kind then
      return true
    end
  end
  return false
end

function M:_show_friend_tips()
  if self._is_activity_matching then
    return
  end
  if self:_has_hud_tip(HUD_TIP_KIND_FRIEND) then
    return
  end
  local tips_info = CsSocialModuleUtil.GetFriendTipsInfo()
  if not_null(tips_info) then
    if tips_info.isJumpUI then
      self._jump_friend_uid = tips_info.targetUid
    end
    self:_show_new_apply_tip(tips_info:GetTips(), tips_info.isJumpUI)
  end
end

function M:_show_new_apply_tip(txt, is_jump)
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFriendSystem) then
    return
  end
  self:_request_hud_tip(HUD_TIP_KIND_FRIEND, function()
    UIUtil.set_active(self._btn_jump_to_friend, is_jump)
    UIUtil.set_text(self._txt_new_apply_tip, txt)
    UIUtil.set_active(self._obj_new_apply_tip, true)
    self:play_anim("ShowNewApplyTip")
  end, function(on_hidden)
    self:play_anim("HideNewApplyTip", function()
      UIUtil.set_active(self._obj_new_apply_tip, false)
      self._jump_friend_uid = 0
      on_hidden()
    end)
  end, function()
    self:_show_friend_tips()
  end)
end

function M:_on_download_progress_update(msg)
  if not (msg and msg.isVoiceTopUp) or not msg.allComplete then
    return
  end
  self:_show_voice_download_finish_tip()
end

function M:_show_voice_download_finish_tip()
  if is_null(self._obj_new_apply_tip) then
    return
  end
  self:_request_hud_tip(HUD_TIP_KIND_VOICE, function()
    UIUtil.set_active(self._btn_jump_to_friend, false)
    UIUtil.set_text_by_id(self._txt_new_apply_tip, VOICE_DOWNLOAD_FINISH_TEXT_ID)
    UIUtil.set_active(self._obj_new_apply_tip, true)
    self:play_anim("ShowNewApplyTip")
  end, function(on_hidden)
    self:play_anim("HideNewApplyTip", function()
      UIUtil.set_active(self._obj_new_apply_tip, false)
      on_hidden()
    end)
  end)
end

function M:_refresh_bp_gift_tip_head(avatar_id)
  if is_null(self._img_bp_gift_tip_head) then
    return
  end
  avatar_id = avatar_id or 0
  local head_cfg = 0 < avatar_id and ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id) or nil
  UIUtil.set_active(self._img_bp_gift_tip_head, head_cfg ~= nil)
  if head_cfg then
    UIUtil.set_image(self._img_bp_gift_tip_head, head_cfg.respath, self:get_load_proxy())
  end
end

function M:_play_bp_gift_tip_enter()
  self._bp_gift_tip_show_seq = self._bp_gift_tip_show_seq + 1
  if is_null(self._binder_bp_gift_tip) then
    return
  end
  self._binder_bp_gift_tip:PlayEnterAnim(nil)
end

function M:_hide_bp_gift_tip(on_hidden)
  local seq = self._bp_gift_tip_show_seq
  
  local function finish()
    if seq == self._bp_gift_tip_show_seq then
      UIUtil.set_active(self._obj_bp_gift_tip, false)
      self._bp_gift_tip_sender_uid = 0
    end
    on_hidden()
  end
  
  if is_null(self._binder_bp_gift_tip) then
    finish()
    return
  end
  self._binder_bp_gift_tip:PlayExitAnim(finish)
end

function M:_on_show_bp_gift_tip(gift_id)
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFriendSystem) then
    return
  end
  if is_null(self._obj_bp_gift_tip) then
    return
  end
  local sender_uid = CsSocialModuleUtil.GetSocialGiftSenderUid(gift_id)
  if sender_uid == 0 then
    return
  end
  local friend_info = social_module:get_friend_info_by_uid(sender_uid)
  if friend_info == nil then
    return
  end
  self:_request_hud_tip(HUD_TIP_KIND_BP_GIFT, function()
    self._bp_gift_tip_sender_uid = sender_uid
    UIUtil.set_text_by_id(self._txt_bp_gift_tip_name, BP_GIFT_TIP_FROM_TEXT_ID, friend_info.nick_name)
    self:_refresh_bp_gift_tip_head(friend_info.avatar_id)
    UIUtil.set_active(self._obj_bp_gift_tip, true)
    self:_play_bp_gift_tip_enter()
  end, function(on_hidden)
    self:_hide_bp_gift_tip(on_hidden)
  end, function()
    theme_season_module:mark_social_gift_tip_shown_through(gift_id)
  end)
end

function M:_on_btn_bp_gift_tip_click()
  local sender_uid = self._bp_gift_tip_sender_uid
  if sender_uid == 0 then
    return
  end
  if not CsOpenStateModuleUtil.GetStateIsUnlock(OpenStateType.OpenStateMobilePhone) then
    return
  end
  if social_module:open_star_friend_social_page(sender_uid, social_module.open_view_type.friend, social_module.open_sub_view_type.chat) then
    self:_finish_cur_hud_tip()
  end
end

function M:hide_top_right_btns()
  if self._obj_top_line1 then
    UIUtil.set_active(self._obj_top_line1, false)
  end
  _log_entrance_diag(self, "hide_top_right_btns")
end

function M:show_top_right_btns()
  if self._obj_top_line1 then
    UIUtil.set_active(self._obj_top_line1, true)
    for button_id, item in pairs(self._common_btn_items) do
      item:active_tutorial_key()
    end
  end
  _log_entrance_diag(self, "show_top_right_btns")
end

local btn_callback_map = {
  [FunctionEntranceType.Bag] = "_press_bag",
  [FunctionEntranceType.CompanionStar] = "_press_companion_star_btn",
  [FunctionEntranceType.Lemi] = "_on_btn_lemi_click",
  [FunctionEntranceType.Evaluate] = "_press_evaluate_btn",
  [FunctionEntranceType.Edit] = "_press_edit_btn",
  [FunctionEntranceType.IslandEdit] = "_press_island_edit_btn",
  [FunctionEntranceType.NpcHouseOrder] = "_press_npc_house_order_btn",
  [FunctionEntranceType.GalacticBazaar] = "_on_btn_galactic_bazaar_click",
  [FunctionEntranceType.ThemeSeason] = "_on_btn_theme_season_click",
  [FunctionEntranceType.ActivityCenter] = "_on_btn_activity_center_click",
  [FunctionEntranceType.Gacha] = "_on_btn_gacha_click"
}
local btn_redpoint_map = {
  [FunctionEntranceType.CompanionStar] = function(rp)
    local show = companion_star_module:check_icon_red_point()
    rp:ShowRedPoint(show and RedPointType.StrongRP or RedPointType.None)
  end,
  [FunctionEntranceType.Lemi] = function(rp)
    rp:ShowRedPoint(RedPointUtil:le_mi_red_point_state())
  end,
  [FunctionEntranceType.GalacticBazaar] = function(rp)
    rp:ShowRedPoint(RedPointUtil:get_galacti_bazaar_reward_red_point_state())
  end,
  [FunctionEntranceType.ActivityCenter] = function(rp)
    rp:ShowRedPoint(activity_center_module:get_any_red_dot_type())
  end,
  [FunctionEntranceType.ThemeSeason] = function(rp)
    rp:ShowRedPoint(theme_season_module:get_season_entry_red_point_type())
  end,
  [FunctionEntranceType.Gacha] = function(rp)
    rp:ShowRedPoint(gacha_module:get_entrance_red_point_type())
  end
}

function M:_bind_button_callback(button_id, item)
  local btn = item:get_btn()
  if is_null(btn) then
    return
  end
  local name = btn_callback_map[button_id]
  if name then
    self:bind_callback(btn, pack_with_entrance_3c(self, M[name], button_id))
  end
end

function M:_bind_button_input(item)
  local action = item:get_input_action()
  if not action then
    return
  end
  local btn = item:get_btn()
  if is_null(btn) then
    return
  end
  local id = action * 100 + ActionType.EType.ButtonPressed
  local data = self.input_action_bind_btns[id]
  if data then
    data.obj = btn.gameObject
    data.button = btn
    return
  end
  self:bind_input_and_btn(action, btn)
end

function M:_refresh_button_redpoint(button_id)
  local item = self._common_btn_items[button_id]
  if item == nil then
    return
  end
  local rp = item:get_redpoint()
  if is_null(rp) then
    return
  end
  local refresh_func = btn_redpoint_map[button_id]
  if refresh_func then
    refresh_func(rp)
  end
end

function M:_sort_created_buttons()
  local sorted = {}
  for id, item in pairs(self._common_btn_items) do
    local cfg = self._common_btn_cfgs[id]
    table.insert(sorted, {
      item = item,
      priority = cfg and cfg.priority or 999
    })
  end
  table.sort(sorted, function(a, b)
    return a.priority < b.priority
  end)
  local base_idx = self._top_line1_base_child_count
  for i, v in ipairs(sorted) do
    v.item.trans:SetSiblingIndex(base_idx + i - 1)
  end
end

function M:show_button(button_id)
  local cfg = self._common_btn_cfgs and self._common_btn_cfgs[button_id]
  if cfg == nil then
    return
  end
  if not cfg.IsShow then
    self:hide_button(button_id)
    return
  end
  local item = self._common_btn_items[button_id]
  if item then
    item:set_active(true)
    self:_bind_button_input(item)
  else
    local obj = UIUtil.load_prefab_set_parent(self._trans_common_btn.gameObject, self._obj_top_line1.transform)
    item = self:add_panel(entrance_btn_item_cls, obj)
    item:refresh(cfg)
    self:_bind_button_callback(button_id, item)
    self:_bind_button_input(item)
    self._common_btn_items[button_id] = item
    self:_sort_created_buttons()
  end
  self:_refresh_button_redpoint(button_id)
  self:_check_button_unlock_anim(button_id, item)
end

function M:_check_button_unlock_anim(button_id, item)
  local pending = self._pending_guide_unlock_anim and self._pending_guide_unlock_anim[button_id]
  if pending then
    self._pending_guide_unlock_anim[button_id] = nil
    item:set_extra_data({force_play_unlock_anim = true})
  end
  if UIManagerInstance:is_show("UI/Loading/LoadingPage") then
    return
  end
  item:check_unlock_anim()
end

function M:check_all_unlock_anim()
  for _, item in pairs(self._common_btn_items) do
    if item.is_active then
      item:check_unlock_anim()
    end
  end
end

function M:hide_button(button_id)
  local item = self._common_btn_items[button_id]
  if item then
    item:set_active(false)
  end
end

function M:play_hud_button_unlock_anim(button_id)
  local cfg = self._common_btn_cfgs and self._common_btn_cfgs[button_id]
  if cfg == nil then
    return
  end
  local item = self._common_btn_items[button_id]
  if item and item.is_active then
    item:set_extra_data({force_play_unlock_anim = true})
    if UIManagerInstance:is_show("UI/Loading/LoadingPage") then
      return
    end
    item:check_unlock_anim()
    return
  end
  self._pending_guide_unlock_anim = self._pending_guide_unlock_anim or {}
  self._pending_guide_unlock_anim[button_id] = true
end

function M:_refresh_common_btn_text()
  for _, item in pairs(self._common_btn_items) do
    item:refresh_text()
  end
  self:_refresh_theme_season_btn()
end

function M:get_hud_button_trans(button_id)
  local item = self._common_btn_items[button_id]
  if item == nil or not item.is_active then
    return nil
  end
  return item.trans
end

function M:get_activity_center_btn_trans()
  return self:get_hud_button_trans(FunctionEntranceType.ActivityCenter)
end

function M.get_btn_callback_map()
  return btn_callback_map
end

function M.get_btn_redpoint_map()
  return btn_redpoint_map
end

function M:_refresh_camera_btn()
  UIUtil.set_active(self._btn_camera, OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateCamera))
end

function M:_refresh_na_luo_letter_btn()
  if is_null(self._btn_na_luo_letter) then
    return
  end
  UIUtil.set_active(self._btn_na_luo_letter, coffee_rp_module:should_show_na_luo_letter_btn())
end

function M:_refresh_chat_btn_state()
  self._chat_is_open = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateChat)
  UIUtil.set_active(self._btn_open_input, self._chat_is_open)
  UIUtil.set_active(self._btn_action, OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateReactionInteraction))
end

function M:_refresh_quit_cur_player_behavior_btn_state()
  UIUtil.set_active(self._btn_quit_cur_player_behavior, not player_module:get_ability_availability_state() and item_module:get_is_flaunt())
end

function M:_refresh_evaluate_btn()
  if GameSceneUtility.IsCurrentScenePlayerHome() and OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateHouseScore) then
    self:show_button(FunctionEntranceType.Evaluate)
  else
    self:hide_button(FunctionEntranceType.Evaluate)
  end
end

function M:_refresh_companion_star_state(data)
  if CsCompanionStarModuleUtil.companionStarUnlock then
    self:show_button(FunctionEntranceType.CompanionStar)
  else
    self:hide_button(FunctionEntranceType.CompanionStar)
  end
end

function M:_refresh_lemi_btn()
  if OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateMilestone) and level_module:cur_level_is_main() then
    self:show_button(FunctionEntranceType.Lemi)
    self:_refresh_lemi_slider()
  else
    self:hide_button(FunctionEntranceType.Lemi)
  end
end

function M:_refresh_lemi_slider()
  local item = self._common_btn_items[FunctionEntranceType.Lemi]
  if item then
    if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFootStep) then
      item:hide_slider()
    else
      item:refresh_slider(le_mi_achievement_module:get_foot_step_progress())
    end
  end
end

function M:_refresh_activity_center_btn()
  if activity_center_module:is_unlocked() and not activity_center_module:is_activity_center_entry_hidden() then
    self:show_button(FunctionEntranceType.ActivityCenter)
  else
    self:hide_button(FunctionEntranceType.ActivityCenter)
  end
end

function M:_refresh_luca_btn()
  UIUtil.set_active(self._btn_star_core, OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateHeartOfLuka))
end

function M:_refresh_exit_btn_show_state()
  local is_open = level_module:cur_world_type_is_star_core()
  UIUtil.set_active(self._btn_star_core_exit, is_open)
end

local OnlineBtnState = {
  Owner = 0,
  Guest = 1,
  Gathering = 2
}

function M:_refresh_online_state()
  self:_refresh_social_bag_load()
  local open_state = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateVisitButton)
  if not open_state then
    UIUtil.set_active(self._trans_online, false)
    UIUtil.set_active(self._btn_close_online, false)
    return
  end
  local is_public = level_module:is_cur_public_scene()
  UIUtil.set_active(self._trans_online, true)
  self._visitor_info_list = dic_to_list_table(CsSocialModuleUtil.GetAllVisitorInfos())
  local count = table.count(self._visitor_info_list)
  if not is_public then
    local owner_uid = player_module:get_scene_owner_uid()
    for _, visitor_info in ipairs(self._visitor_info_list) do
      if visitor_info.VisitorUid == owner_uid then
        count = count - 1
      end
    end
  end
  if count ~= self._cur_online_count then
    self._online_anim:SetTrigger("add")
  end
  self._cur_online_count = count
  UIUtil.set_text(self._txt_online_num, tostring(count) .. "/" .. social_module:get_visitor_limit())
  UIUtil.set_text(self._txt_online_num_two, tostring(count) .. "/" .. social_module:get_visitor_limit())
  local is_owner = is_public or player_module:is_local_player_scene_owner()
  UIUtil.set_active(self._btn_close_online, not is_owner)
  if is_owner then
    if self._permission and self._permission.PermissionType == 2 then
      self._online_state:SetState(2)
      return
    end
    if count < 1 then
      self._online_state:SetState(0)
    else
      self._online_state:SetState(1)
    end
  else
    self._online_state:SetState(3)
  end
  local close_text = is_owner and "Visit_CloseVisit" or "Visit_GoHome"
  UIUtil.set_text_by_id(self._txt_close_online, close_text)
  self:_refresh_bag_btn_ui()
end

function M:_refresh_bag_btn_ui()
  local is_open = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateBag)
  if is_open then
    self:show_button(FunctionEntranceType.Bag)
    self:_refresh_social_bag_load()
  else
    self:hide_button(FunctionEntranceType.Bag)
  end
end

function M:_refresh_social_bag_load()
  local bag_item = self._common_btn_items[FunctionEntranceType.Bag]
  if bag_item then
    bag_item:refresh_social_bag_load(social_module:should_show_gather_load_info())
  end
end

function M:_refresh_mobile_btn()
  if self._is_activity_matching then
    UIUtil.set_active(self._obj_new_apply_tip, false)
  end
  UIUtil.set_active(self._btn_mobile, OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateMobilePhone) and not self._is_activity_matching)
  red_point_util:mark_mobile_red_point_state_dirty()
  self:_refresh_mobile_red_point()
  self:_refresh_mobile_social_red_point()
end

function M:_refresh_task_btn()
  self:_refresh_mobile_btn()
  self:hide_button(FunctionEntranceType.Task)
end

function M:_schedule_red_point_refresh()
  if self._red_point_refresh_pending then
    return
  end
  self._red_point_refresh_pending = true
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    self._red_point_refresh_pending = false
    self:_refresh_mobile_red_point()
  end)
end

function M:_refresh_codex_mobile_red_point()
  red_point_util:mark_mobile_red_point_state_dirty("codex")
  self:_schedule_red_point_refresh()
end

function M:_refresh_mobile_red_point()
  local red_point_type, red_point_num = RedPointUtil:mobile_red_point_state()
  if red_point_type == RedPointType.NumRP then
    self._mobile_red_point_container:ShowNumRedPoint(red_point_num)
  else
    self._mobile_red_point_container:ShowRedPoint(red_point_type)
  end
end

function M:_refresh_mobile_social_red_point()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFriendSystem) then
    return
  end
  local request_state = RedPointUtil.find_friend_request_red_point_state()
  if request_state == RedPointType.None then
    request_state = RedPointUtil:passerby_recv_signal_record_red_point_state()
  end
  UIUtil.set_active(self._obj_new_apply, request_state ~= RedPointType.None)
  if request_state == RedPointType.None and not self:_is_showing_hud_tip(HUD_TIP_KIND_VOICE) then
    UIUtil.set_active(self._obj_new_apply_tip, false)
  end
  local message_state = RedPointUtil.friend_chat_red_point_state()
  UIUtil.set_active(self._obj_new_message, message_state ~= RedPointType.None)
end

function M:_refresh_slot_button()
  local cs_aim_util = CsGameplayUtilitiesLanternUtil
  local is_lantern_aim = cs_aim_util and cs_aim_util.IsCurrentLookAtAimLantern and cs_aim_util.IsCurrentLookAtAimLantern()
  if is_lantern_aim then
    if self._star_friend_item then
      self._star_friend_item:sync_target(nil)
    end
    local lantern_data = player_controller_module:get_target_lantern_data()
    if lantern_data then
      if not self._lantern_wish_item then
        self._lantern_wish_item = self:add_panel("UI/MainPage/LanternWishButtonItem", self._obj_look_star_field)
      end
      self._lantern_wish_item:sync_target(lantern_data)
    elseif self._lantern_wish_item then
      self._lantern_wish_item:sync_target(nil)
    end
    return
  end
  if self._lantern_wish_item then
    self._lantern_wish_item:sync_target(nil)
  end
  if not self._star_friend_item then
    self._star_friend_item = self:add_panel("UI/MainPage/StarFriendButtonItem", self._obj_look_star_field)
  end
  local secret_santa_data = player_controller_module:get_secret_santa_data()
  if secret_santa_data then
    self._star_friend_item:sync_target(secret_santa_data)
  else
    local has_star = player_controller_module:has_star_friend_data()
    local star_data = has_star and player_controller_module:get_target_star_friend_data() or nil
    if star_data then
      self._star_friend_item:sync_target(star_data)
    else
      self._star_friend_item:sync_target(nil)
    end
  end
end

function M:_refresh_star_island_info()
  if CsStarSeaUtil.IsCurrentSceneMaterialStar() then
    if self._npc_star_explore_together_panel == nil then
      self._npc_star_explore_together_panel = self:add_panel_async(npc_star_explore_together_panel_cls, nil, self._trans_top)
    end
    self._npc_star_explore_together_panel:change_state(EUIState.Show)
    if self:_is_island_info_blocked() then
      self._star_island_info_dirty = true
      UIUtil.set_active(self._trans_star_island, false)
      return
    end
    self._star_island_info_dirty = false
    UIUtil.set_active(self._trans_star_island, true)
    local island_data = CsStarExplorePrepareModuleUtil.GetCurIslandData()
    local island_cfg = ExcelDataUtil.get_value(typeof(BStellarSeaStarCfg), island_data.Id)
    if not_null(island_cfg) then
      UIUtil.set_text(self._txt_island_name, island_cfg.name)
      UIUtil.set_image(self._island_type_icon, ExcelDataUtil.get_value(typeof(BStarIslandIconCfg), island_cfg.radartrackingtypeid).icon, self:get_load_proxy())
    end
    self._coin_icon = ExcelDataUtil.get_value(typeof(BItemCfg), back_bag_module.coin_type.star_sea_coin).icon
    self._box_icon = ExcelDataUtil.get_value(typeof(BStarIslandIconCfg), 9).icon
    UIUtil.set_image(self._img_icon, self._coin_icon, self:get_load_proxy())
  else
    self._star_coin_tip_count = 0
    self._star_island_info_dirty = false
    self._star_island_reward_dirty = false
    UIUtil.set_active(self._trans_star_island, false)
    if self._npc_star_explore_together_panel ~= nil then
      self._npc_star_explore_together_panel:change_state(EUIState.Hide)
    end
  end
end

function M:_refresh_star_island_reward_list()
  if not CsStarSeaUtil.IsCurrentSceneMaterialStar() then
    return
  end
  if self:_is_island_info_blocked() then
    self._star_island_reward_dirty = true
    return
  end
  local island_data = CsStarExplorePrepareModuleUtil.GetCurIslandData()
  if is_null(island_data) then
    return
  end
  self._star_island_reward_dirty = false
  self._island_coin_progress = island_data.TokenProgress
  self._island_box_progress = island_data.ChestProgress
  local reward_list = {}
  for i = 1, self._island_coin_progress.Goal do
    local data = {
      type = 0,
      index = i,
      is_get = i <= self._island_coin_progress.Current,
      is_new = i > self._get_reward_count
    }
    table.insert(reward_list, data)
  end
  self._get_reward_count = self._island_coin_progress.Current
  galactic_bazaar_module:generate_and_refreshitems(self.holder, self._reward_list_pool, reward_list, self._trans_reward_item, self._trans_reward_content, self._reward_item_cls, function(item, data)
    item:set_data(data)
  end)
end

function M:_is_island_info_blocked()
  return 0 < (self._star_coin_tip_count or 0) or hud_info_module.is_star_coin_tip_showing == true or star_explore_module.is_island_quality_tip_showing == true
end

function M:_try_show_star_island_info()
  if self:_is_island_info_blocked() or not CsStarSeaUtil.IsCurrentSceneMaterialStar() then
    return
  end
  if self._star_island_info_dirty then
    self:_refresh_star_island_info()
  else
    UIUtil.set_active(self._trans_star_island, true)
  end
  if self._star_island_reward_dirty then
    self:_refresh_star_island_reward_list()
  end
end

function M:_refresh_aqi_panel()
  if self._aqi_panel == nil then
    self._aqi_panel = self:add_panel(companion_star_module.aqi_panel_cls, self._coin_archpor_root)
  end
end

function M:is_play_animation()
  if self.binder and self.binder:IsPlayAnim() then
    return true
  end
  return false
end

function M:_refresh_gallery_coin_panel()
  local gallery_data = player_controller_module:get_gallery_interaction_data()
  local is_show = gallery_data and gallery_data.token_id_list and #gallery_data.token_id_list > 0
  if is_show then
    for _, token_id in ipairs(gallery_data.token_id_list) do
      if token_id <= 0 then
        is_show = false
        break
      end
    end
  end
  local cur_token_id_list = is_show and gallery_data.token_id_list or {}
  if self._coin_panel == nil then
    if not is_show then
      return
    end
    self._coin_panel = self:add_panel(back_bag_module.coin_panel_cls, self._coin_archpor_root)
  end
  self._coin_panel:set_active(is_show == true)
  self._coin_panel:set_coin_data({
    coin_types = is_show and cur_token_id_list or {},
    is_auto_update = is_show == true,
    coin_anim_time = 0
  })
end

function M:_on_btn_na_luo_letter_click()
  coffee_rp_module:open_na_luo_letter_page()
end

function M:_press_evaluate_btn()
  InputManagerIns:lock_input(input_lock_from.Common)
  mi_tai_score_module:prepare_scene(function(succeeded)
    InputManagerIns:unlock_input(input_lock_from.Common)
    if succeeded then
      UIManagerInstance:open("UI/MiTaiScore/MiTaiScorePage")
    end
  end)
end

function M:_press_npc_house_order_btn()
  local order_list = npc_house_order_module:get_house_order_list()
  local order = npc_house_order_module:get_house_cur_order(order_list)
  UIManagerInstance:open("UI/MiYouZhu/MiYouZhuOrderDoingPage", {order = order})
end

function M:refresh_npc_house_order_btn()
  local order_list = npc_house_order_module:get_house_order_list()
  local has_permission = CsGameplayUtilitiesPermissionUtil.GetPermissionOfOperation(PlayerOpType.EditHouse)
  local hide_by_dispatch = self:_need_hide_npc_house_order_btn_on_npc_dispatch()
  if order_list and 0 < #order_list and has_permission and not GameplayUtilities_MiTai.IsCurrentSceneFakeScene() and not hide_by_dispatch then
    self:show_button(FunctionEntranceType.NpcHouseOrder)
  else
    self:hide_button(FunctionEntranceType.NpcHouseOrder)
  end
end

function M:_need_hide_npc_house_order_btn_on_npc_dispatch()
  local need = false
  if level_module:cur_level_is_npc_house() then
    local scene_id = GameSceneUtility.GetCurrentSceneId()
    local house_group_table = ExcelDataUtil.get_table(typeof(BHouseGroupCfg))
    for _, cfg in pairs(house_group_table) do
      if cfg.sceneid == scene_id and cfg.owner and cfg.owner > 0 then
        need = CsNPCPersonaGameModuleUtil.IsNpcOnDispatchByNpcId(cfg.owner) or CsNPCPersonaGameModuleUtil.IsNpcOnJellyfishByNpcId(cfg.owner)
        break
      end
    end
  end
  return need
end

function M:_press_companion_star_btn()
  if GameplayUtilities_Avatar.ShouldShowStarMapPageUnavailableTip() then
    UIUtil.show_tips_by_text_id("Common_Page_Lock_Tip")
    return
  end
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseStellarBay) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  if GameplayUtilities_Avatar.IsPlayerInTpsFarmMode() then
    local player_guid = player_module:get_player_data().PlayerGuid
    GameplayUtilities_Shovel.ExitTpsFarmMode(player_guid, false)
  end
  companion_star_module:open_detail()
end

function M:_press_bag()
  back_bag_module:try_open_bag_entrance()
end

function M:_press_map()
  CsMap3DManagerUtil.OpenMapUI()
  local params = {}
  params.opreate_type = "1"
  params.scene_id = tostring(level_module:get_cur_scene_id())
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.enter_map, "EnterMap", params)
end

function M:_press_task()
  if OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateTaskBoard) then
    memo_module:open_memo_page()
  end
end

function M:_press_edit_btn()
  world_editor_module:enter_world_editor()
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.enter_furnish, "EnterFurnish", {})
end

function M:_press_island_edit_btn()
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseIslandBuild) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return
  end
  world_editor_module:enter_world_editor()
end

function M:_on_btn_star_core_click()
  UINavigatorIns.open_luca_heart_page()
end

function M:_enter_photograph(action)
  UINavigatorIns.enter_photograph()
end

function M:_on_btn_lemi_click()
  le_mi_achievement_module:open_le_mi_achieve_page()
end

function M:on_exit_shortcut()
  self:_on_btn_exit_click()
end

function M:on_eat_shortcut()
  local guid = menu_wheel_module:_get_first_quick_food_guid()
  local item_data = back_bag_module:get_item_by_guid(guid)
  if 0 < guid and not_null(item_data) then
    item_module:quick_eat_food(item_data)
  else
    UIUtil.show_tips_by_text_id("Cook_Quick_Eat_Empty_Tips")
  end
end

function M:_check_3c_with_tip()
  if GameplayUtilities_Avatar.UIDefaultValidatePlayerStates() then
    return true
  end
  UIUtil.show_tips_by_text_id("Common_Page_Lock_Tip")
  return false
end

function M:_on_btn_exit_btn_click()
  if not self:_check_3c_with_tip() then
    return
  end
  self:_on_btn_exit_click()
end

function M:_on_btn_exit_click()
  if self._ai_state_tip and self._ai_state_tip:check_before_leave_street(function()
    self:_on_btn_exit_click()
  end) then
    return
  end
  if CsSocialModuleUtil.IsInBestFriendBecome() then
    GameplayUtilities_Friendship.LeaveBoating()
    return
  end
  if GameSceneUtility.CurInGalacticBazaar() then
    local function on_proceed()
      GameSceneUtility.LoadScene(2)
    end
    
    if not CsGameplayUtilitiesCommonUtil.TryInterceptBeforeSceneChange(on_proceed, nil) then
      on_proceed()
    end
    return
  end
  if theme_season_module:is_in_theme_season_scene() then
    self:_on_btn_exit_theme_season()
    return
  end
  local encounter_npc_id = CsStarExplorePrepareModuleUtil.GetEncounterNpcId() or 0
  local finish_first = GameplayUtilities_Npc.IsNpcFirstInteraction(encounter_npc_id) and not GameplayUtilities_Npc.IsNpcExchangedContact(encounter_npc_id)
  local finish_second = GameplayUtilities_Npc.IsNpcSecondaryEncounter(encounter_npc_id) and not GameplayUtilities_Npc.IsNpcFinishSecondaryEncounter(encounter_npc_id)
  if encounter_npc_id ~= 0 and (finish_first or finish_second) then
    CsPerformanceManagerUtil.ShowPerformance(3002200012)
    return
  end
  if CsStarSeaUtil.IsCurrentSceneMaterialStar() then
    local data = {}
    if CsNpcUtil.HasHangoutActiveGameplay() then
      data = {
        content = UIUtil.get_text_by_id("StarSettlement_Island_Tips", star_explore_module:get_encounter_npc_name()),
        icon = star_explore_module:get_encounter_npc_head(),
        yes_callback = function()
          star_explore_module:open_material_star_explore_page()
        end
      }
      UIManagerInstance:open("UI/CommonUI/CommonIconConfirmDialog", data)
    else
      star_explore_module:open_material_star_explore_page()
    end
  end
end

function M:_on_btn_exit_theme_season()
  local popup = UIUtil.get_confirm_popup()
  local scene_name = level_module:get_world_display_name(level_module:get_cur_scene_id())
  if scene_name.ToStringExplicit then
    scene_name = scene_name:ToStringExplicit()
  end
  popup:set_texts(UIUtil.get_text_by_id("SeasonStory_LeaveSceneTip", scene_name), UIUtil.get_text_by_id("ThemeSeason_UI_003"), UIUtil.get_text_by_id("ThemeSeason_UI_004"), nil)
  popup:set_callbacks(function()
    GameSceneUtility.LoadScene(2)
  end)
  popup:show()
end

function M:_refresh_galactic_bazaar_btn()
  if GameSceneUtility.CurInAllGalacticBazaar() and galactic_bazaar_module:get_is_first_galactic_bazaar_board() then
    self:show_button(FunctionEntranceType.GalacticBazaar)
  else
    self:hide_button(FunctionEntranceType.GalacticBazaar)
  end
  local legacy_activity_id = galactic_bazaar_module:get_current_match_activity_id(self:_is_appraisal_ai_queue_active())
  self._legacy_match_activity_id = legacy_activity_id
  local player_capacity = self._legacy_match_activity_id ~= 0 and galactic_bazaar_module:get_activity_player_max_count(self._legacy_match_activity_id) or 0
  if player_capacity <= 0 then
    self._legacy_match_activity_id = 0
  end
  self._is_activity_matching = self._legacy_match_activity_id ~= 0
  galactic_bazaar_module:set_match_state(self._is_activity_matching)
  galactic_bazaar_module:set_match_state_to_open_tool(self._is_activity_matching)
  UIUtil.set_active(self._btn_dance_match, self._is_activity_matching)
  if self._is_activity_matching then
    local match_list = CsSceneActivityModuleUtil.GetActivityMatchPlayerInfoList(self._legacy_match_activity_id)
    local total_count = match_list and match_list.Count or 0
    UIUtil.set_text(self._txt_dance_match, total_count .. "/" .. player_capacity)
  end
  self:_refresh_mobile_btn()
end

function M:_try_consume_pending_match_dialog()
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if is_null(self.trans) or not self.is_active then
      return
    end
    local activity_id = self._legacy_match_activity_id
    if activity_id == 0 then
      return
    end
    if activity_id == AI_QUEUE_APPRAISAL_ACTIVITY_ID and self:_is_appraisal_ai_queue_active() then
      galactic_bazaar_module:clear_pending_open_match_dialog(activity_id)
      return
    end
    if galactic_bazaar_module:consume_pending_open_match_dialog(activity_id) then
      self:_on_btn_dance_match_click()
    end
  end)
end

function M:_on_btn_galactic_bazaar_click()
  UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarBulletinPage")
end

function M:_refresh_theme_season_btn()
  theme_season_module:update_season_time_state()
  if theme_season_module:is_season_active() and not theme_season_module:is_theme_season_entry_hidden() then
    self:show_button(FunctionEntranceType.ThemeSeason)
    local season_id = theme_season_module:get_cur_season_id()
    local item = self._common_btn_items[FunctionEntranceType.ThemeSeason]
    if item then
      item:set_icon(theme_season_module:get_hud_icon_path())
      item:set_name(theme_season_module:get_season_name())
    end
    self:_try_show_theme_season_entry_tip(item, season_id)
  else
    self:hide_button(FunctionEntranceType.ThemeSeason)
  end
end

function M:_try_show_theme_season_entry_tip(item, season_id)
  if not item or is_null(item._trans_tip_group) then
    return
  end
  if not is_null(self._theme_season_tip_coroutine) then
    return
  end
  UIUtil.set_active(item._trans_tip_group, false)
  if theme_season_module:get_hud_entry_tip(season_id) == nil or UIIdleDetectManagerIns == nil then
    return
  end
  UIIdleDetectManagerIns:enqueue_after_daily_process_transaction("theme_season_entry_tip", function()
    return self:_execute_theme_season_entry_tip()
  end)
end

function M:_execute_theme_season_entry_tip()
  local item = self._common_btn_items and self._common_btn_items[FunctionEntranceType.ThemeSeason]
  if not item or is_null(item._trans_tip_group) or not is_null(self._theme_season_tip_coroutine) then
    return true
  end
  if not theme_season_module:is_season_active() or theme_season_module:is_theme_season_entry_hidden() then
    return true
  end
  local _, _, is_main_active = UIManagerInstance:get_main_page_state()
  if not (is_main_active and self.is_active) or not GameSceneUtility.IsCurrentSceneReady() then
    return false
  end
  local text_id, text_arg, kind, id = theme_season_module:get_hud_entry_tip(theme_season_module:get_cur_season_id())
  if text_id == nil then
    return true
  end
  theme_season_module:mark_hud_entry_tip(kind, id)
  if not is_null(item._txt_tip) then
    UIUtil.set_text_by_id(item._txt_tip, text_id, text_arg or "")
  end
  UIUtil.set_active(item._trans_tip_group, true)
  self._theme_season_tip_coroutine = CsCoroutineManagerUtil.Invoke(theme_season_module.HUD_TIP_DURATION_SEC, function()
    self._theme_season_tip_coroutine = nil
    if not is_null(item._trans_tip_group) then
      UIUtil.set_active(item._trans_tip_group, false)
    end
  end)
  return true
end

function M:_on_btn_theme_season_click()
  if not theme_season_module:is_season_active() then
    UIUtil.show_tips_by_text_id("ThemeSeason_UI_010")
    return
  end
  theme_season_module:open_theme_season_main_page()
end

function M:_on_btn_activity_center_click()
  activity_center_module:open_main_page()
end

function M:_on_btn_close_online_click()
  if not self:_check_3c_with_tip() then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  local tips_text
  local is_owner = player_module:is_local_player_scene_owner()
  if is_owner then
    tips_text = UIUtil.get_text_by_id("Confirm_Quit_Online")
  elseif CsPacketModuleUtil.GetItemCountByBackPackType(back_bag_module.bag_main_type.momentary) > 0 then
    tips_text = UIUtil.get_text_by_id("Visit_ResourceTransfer_Confirm1")
  else
    tips_text = UIUtil.get_text_by_id("Visit_GoHome_Confirm1")
  end
  popup:set_texts(tips_text, UIUtil.get_text_by_id("Visit_ResourceTransfer_Confirm1_Yes"), UIUtil.get_text_by_id("Visit_ResourceTransfer_Confirm1_No"), nil)
  popup:set_callbacks(function()
    CsMultiplayerUtilityUtil.PlayerFinishVisitRequest()
  end)
  popup:show()
end

function M:_on_btn_mobile()
  _log_entrance_diag(self, "on_btn_mobile_begin", "activity_matching=" .. tostring(self._is_activity_matching))
  if self._is_activity_matching then
    return
  end
  local isMobileOpen = CsOpenStateModuleUtil.GetStateIsUnlock(OpenStateType.OpenStateMobilePhone)
  if not isMobileOpen then
    return
  end
  local is_success = UINavigatorIns.enter_phone_page()
  if is_success then
    self._last_open_mobile_time = Time.realtimeSinceStartup
  end
  _log_entrance_diag(self, "on_btn_mobile_end", "is_success=" .. tostring(is_success))
end

function M:_on_quick_open_mobile()
  if self._is_activity_matching then
    return
  end
  local now_seconds = Time.realtimeSinceStartup
  if not is_null(self._last_open_mobile_time) and now_seconds <= self._last_open_mobile_time + 1 then
    return
  end
  self:_on_btn_mobile()
end

function M:_on_btn_view_apply_click()
  UIUtil.set_active(self._obj_new_apply_tip, false)
  if not CsOpenStateModuleUtil.GetStateIsUnlock(OpenStateType.OpenStateMobilePhone) then
    return
  end
  social_module:open_star_friend_social_page(0, nil, social_module.open_sub_view_type.friend_request)
end

function M:_on_btn_action_click()
  UIUtil.set_active(self._obj_new_action_tip, false)
  UIManagerInstance:open("UI/ChatAction/ChatActionDialog")
end

function M:_on_btn_chat_click()
  UIUtil.set_active(self._obj_new_action_tip, false)
  UIManagerInstance:open("UI/MainChat/MainChatDialog")
  lua_event_module:send_event(lua_event_module.event_type.set_main_chat_action_state, false)
end

function M:_on_btn_dance_match_click()
  if self._legacy_match_activity_id == AI_QUEUE_APPRAISAL_ACTIVITY_ID and self:_is_appraisal_ai_queue_active() then
    self:_close_legacy_appraisal_match_ui()
    return
  end
  galactic_bazaar_module:clear_pending_open_match_dialog(self._legacy_match_activity_id)
  local dialog = UIManagerInstance:is_show("UI/GalacticBazaar/GalacticBazaarActivityMatchDialog")
  if not is_null(dialog) then
    return
  end
  UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarActivityMatchDialog", {
    activity_id = self._legacy_match_activity_id
  })
end

function M:_on_y_btn()
  local result = false
  if CsUIUtil.CheckAvatarPostureMatchesLyingOrSitting() then
    result = self:_on_view_tip()
    return
  end
  if GameplayUtilities_Avatar.UIDefaultValidatePlayerStates() then
    result = self:_on_view_tip()
  end
  if result then
    return
  end
  if self._lantern_wish_item and self._lantern_wish_item:can_interact() then
    self._lantern_wish_item:on_y_press()
    return
  end
  local secret_santa_data = player_controller_module:get_secret_santa_data()
  if secret_santa_data then
    self:_on_star_friend_btn()
  end
end

function M:_on_star_friend_btn()
  if self._star_friend_item and self._star_friend_item:can_interact() then
    self._star_friend_item:on_y_press()
  end
end

function M:_on_btn_jump_to_friend_click()
  if self._jump_friend_uid > 0 then
    if not CsOpenStateModuleUtil.GetStateIsUnlock(OpenStateType.OpenStateMobilePhone) then
      return
    end
    social_module:open_star_friend_social_page(self._jump_friend_uid, social_module.open_view_type.passerby)
  end
end

function M:_on_btn_online_authority_click()
  UIManagerInstance:open("UI/MainPage/OnlineAuthorityPage")
end

function M:get_npc_walk_together_btn_trans()
  return self._trans_npc_walk_together
end

local ecology_state = {
  ecology_percent_50 = 1,
  ecology_percent_20 = 2,
  ecology_percent_more_0 = 3,
  ecology_percent_equal_0 = 4
}
local ecology_config = {
  [ecology_state.ecology_percent_50] = {
    icon_path = "UISprite/Load/MaterialStar/Icon_MaterialStar_Value_High",
    title = "StarTravel_Island_Plants_Limit_Title05"
  },
  [ecology_state.ecology_percent_20] = {
    icon_path = "UISprite/Load/MaterialStar/Icon_MaterialStar_Value_Medium",
    title = "StarTravel_Island_Plants_Limit_Title04"
  },
  [ecology_state.ecology_percent_more_0] = {
    icon_path = "UISprite/Load/MaterialStar/Icon_MaterialStar_Value_Low",
    title = "StarTravel_Island_Plants_Limit_Title03"
  },
  [ecology_state.ecology_percent_equal_0] = {
    icon_path = "UISprite/Load/MaterialStar/Icon_MaterialStar_Value_Insufficient",
    title = "StarTravel_Island_Plants_Limit_Title02"
  }
}

function M:refresh_island_energy_on_init()
  self:refresh_island_energy_by_tool_state()
end

function M:refresh_island_energy_by_tool_state()
  local cur_item = player_module:get_cur_equip_item()
  if cur_item and cur_item.ConFigID == 20001 then
    self:refresh_island_energy()
  else
    self._ui_state_group_island_info:SetState(0)
  end
end

function M:refresh_island_energy()
  local comp_data = CsWorldInfoLuaBridgeUtil.GetCurrentSceneEcologyCapacityComp()
  if is_null(comp_data) then
    return
  end
  local max_energy = comp_data.UpperBound
  local cur_energy = max_energy - comp_data.LostValue
  local progress = 0
  if 0 < max_energy then
    progress = cur_energy / max_energy
  end
  local show_limit_v = ExcelDataUtil.get_value(typeof(BPlayerCfg), 150).value / 100
  local warning_limit_v = ExcelDataUtil.get_value(typeof(BPlayerCfg), 151).value / 100
  self._ui_state_group_island_info:SetState(1)
  local state_key = self:_get_ecology_state(progress, show_limit_v, warning_limit_v)
  local config = ecology_config[state_key]
  if config then
    UIUtil.set_image(self._icon_ecology, config.icon_path, self:get_load_proxy())
    UIUtil.set_text_by_id(self._txt_ecology, config.title)
  end
end

function M:_get_ecology_state(progress, show_limit, warning_limit)
  if show_limit < progress then
    return ecology_state.ecology_percent_50
  end
  if warning_limit < progress then
    return ecology_state.ecology_percent_20
  end
  if 0 < progress then
    return ecology_state.ecology_percent_more_0
  end
  return ecology_state.ecology_percent_equal_0
end

function M:_is_show_btn_exit()
  return GameSceneUtility.CurInGalacticBazaar() or CsStarSeaUtil.IsCurrentSceneMaterialStar() or theme_season_module:is_in_theme_season_scene()
end

function M:_ensure_ai_state_tip()
  if self._ai_state_tip or self._ai_state_tip_loading then
    return
  end
  if is_null(self._ai_state_tip_root) then
    Logger.LogWarning("[AiQueue] _ensure_ai_state_tip: _ai_state_tip_root is null")
    return
  end
  self._ai_state_tip_loading = true
  UIUtil.set_active(self._ai_state_tip_root, true)
  self:load_prefab_async("UI/MainPage/AiStateTip", function(go)
    self._ai_state_tip_loading = false
    if is_null(go) then
      Logger.LogWarning("[AiQueue] _ensure_ai_state_tip: load go is null")
      return
    end
    if is_null(self.game_obj) then
      UIUtil.destroy_go(go)
      return
    end
    self._ai_state_tip = self:add_panel("UI/MainPage/AiStateTip", go)
    if self._ai_state_tip then
      self._ai_state_tip:set_visibility_callback(pack(self, M._set_ai_state_tip_visible))
      self._ai_state_tip:set_click_callback(pack(self, M._on_ai_state_tip_click))
      self._ai_state_tip:set_projection_changed_callback(pack(self, M._on_appraisal_projection_changed))
      self._ai_state_tip:set_connection_suspended(self._ai_queue_connection_suspended)
      self._ai_state_tip:on_host_enabled()
    else
      UIUtil.destroy_go(go)
      self:_refresh_galactic_bazaar_btn()
    end
  end, self._ai_state_tip_root.transform, true)
end

function M:_set_ai_state_tip_visible(visible)
  if not is_null(self._ai_state_tip_root) then
    UIUtil.set_active(self._ai_state_tip_root, visible == true)
  end
end

function M:_on_ai_state_tip_click(gameplay_type)
  Logger.Log("[AiQueue] _on_ai_state_tip_click: open AiMatchDialog type=" .. tostring(gameplay_type))
  local _, pos, total, is_ready = self._ai_state_tip:get_queue_info()
  UIManagerInstance:open("UI/MainPage/AiMatchDialog", {
    gameplay_type = gameplay_type,
    pos = pos,
    total = total,
    is_ready = is_ready,
    coordinator = self._ai_state_tip
  })
end

function M:_is_appraisal_ai_queue_active()
  if self._ai_queue_connection_suspended then
    return true
  end
  if self._ai_state_tip then
    local projection = self._ai_state_tip:get_appraisal_projection()
    return projection ~= nil and (projection.ai_owned or projection.defer_legacy_restore)
  end
  return self:_has_appraisal_ai_ownership_snapshot()
end

function M:_has_appraisal_ai_ownership_snapshot()
  return not CsAiQueueModuleUtil.IsNull() and (CsAiQueueModuleUtil.GetMyEntrySnapshot(AI_QUEUE_APPRAISAL_GAMEPLAY_TYPE) ~= nil or CsAiQueueModuleUtil.IsInAppraisalMatchPool())
end

function M:_on_appraisal_projection_changed(projection)
  if projection ~= nil and (projection.ai_owned or projection.defer_legacy_restore) then
    self:_close_legacy_appraisal_match_ui()
    return
  end
  self:_refresh_galactic_bazaar_btn()
end

function M:_close_legacy_appraisal_match_ui()
  galactic_bazaar_module:clear_pending_open_match_dialog(AI_QUEUE_APPRAISAL_ACTIVITY_ID)
  self._legacy_match_activity_id = 0
  self._is_activity_matching = false
  UIUtil.set_active(self._btn_dance_match, false)
  self:_refresh_mobile_btn()
  galactic_bazaar_module:set_match_state(false)
  galactic_bazaar_module:set_match_state_to_open_tool(false)
  local dialog = UIManagerInstance:is_show("UI/GalacticBazaar/GalacticBazaarActivityMatchDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
end

function M:_on_btn_gacha_click()
  gacha_module:open_main_page()
end

function M:_is_gacha_hud_lock_config_exists()
  if self._has_gacha_hud_lock_config == nil then
    local hud_lock_cfg = ExcelDataUtil.get_value(typeof(BHUDBLockCfg), GACHA_HUD_LOCK_CONFIG_ID)
    self._has_gacha_hud_lock_config = not is_null(hud_lock_cfg)
  end
  return self._has_gacha_hud_lock_config
end

function M:_refresh_gacha_btn()
  local is_show = self:_is_gacha_hud_lock_config_exists() and OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateCurioGacha) and not gacha_module:is_gacha_entry_hidden()
  if is_show then
    self:show_button(FunctionEntranceType.Gacha)
    gacha_module:request_query_by_entrance()
  else
    self:hide_button(FunctionEntranceType.Gacha)
  end
end

function M:_set_left_btn_state(state)
  self._left_show_hide_state:SetState(state)
  if InputManagerIns:is_touch() and state == 0 then
    self._left_layout_applier:RefreshLayout()
  end
end

function M:_ensure_accompanying_btn_tips()
  local is_in_mutual_benefit_train = CsGameplayUtilitiesReactionUtil.IsInMutualBenefitTrain()
  if not is_in_mutual_benefit_train then
    self:_set_accompanying_btn_tips_state(EUIState.Hide)
    return
  end
  if self._accompanying_btn_tips_load_state == ACCOMPANYING_BTN_TIPS_LOAD_STATE.Loading then
    return
  end
  if self._accompanying_btn_tips then
    self:_set_accompanying_btn_tips_state(EUIState.Show)
    return
  end
  self._accompanying_btn_tips_load_state = ACCOMPANYING_BTN_TIPS_LOAD_STATE.Loading
  self._accompanying_btn_tips = self:add_panel_async(accompanying_btn_tips_cls, nil, self._trans_top_line_1_left, function(loaded_panel)
    self._accompanying_btn_tips_load_state = ACCOMPANYING_BTN_TIPS_LOAD_STATE.Loaded
    if is_null(loaded_panel) then
      self._accompanying_btn_tips_load_state = ACCOMPANYING_BTN_TIPS_LOAD_STATE.None
      return
    end
    if not self.is_active or not CsGameplayUtilitiesReactionUtil.IsInMutualBenefitTrain() then
      self:_set_accompanying_btn_tips_state(EUIState.Hide)
      return
    end
    self:_set_accompanying_btn_tips_state(EUIState.Show)
  end)
end

function M:_set_accompanying_btn_tips_state(state)
  if self._accompanying_btn_tips_load_state ~= ACCOMPANYING_BTN_TIPS_LOAD_STATE.Loaded or is_null(self._accompanying_btn_tips) then
    return
  end
  self._accompanying_btn_tips:change_state(state)
  if state == EUIState.Show then
    self._accompanying_btn_tips:refresh_view()
  end
end

function M:hide_bottom_ui()
  if self._obj_bottom_ui then
    UIUtil.set_active(self._obj_bottom_ui, false)
  end
end

function M:show_bottom_ui()
  if self._obj_bottom_ui then
    UIUtil.set_active(self._obj_bottom_ui, true)
  end
end

return M
