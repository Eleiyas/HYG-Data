local M = G.Class("StarBayPage", G.UIWindow)
local base = G.UIWindow
local panel_init_data
local npc_icon_cls = "UI/CompanionStarDetail/StarNpcIconItem"
local min_npc_icon_count = 6
local growth_panel_open_state_config_id = 135
local diary_red_point_context = CS.miHoYo.HYG.CompanionStarModule.StarBayDiaryRedPointQueryContext()
diary_red_point_context.tabGameplayId = red_point_module.red_point_type.companion_star_diary_tab
diary_red_point_context.entryGameplayId = red_point_module.red_point_type.companion_star_diary_entry

local function resolve_panel_class(panel_type)
  local init_cfg = panel_init_data and panel_init_data[panel_type]
  if init_cfg == nil or not string.is_valid(init_cfg.cls) then
    return nil
  end
  return require(init_cfg.cls)
end

local function is_diary_panel_stale(panel_type, panel)
  if panel_type ~= companion_star_module.panel_type.diary_panel or panel == nil then
    return false
  end
  local panel_cls = resolve_panel_class(panel_type)
  return panel_cls ~= nil and panel._class_type ~= panel_cls
end

local function has_unlocked_diary_data(npc_id)
  return CsCompanionStarModuleUtil.HasUnlockedDiaryData(npc_id)
end

local topbar_state = {
  normal = 0,
  diary = 1,
  diary_search = 2,
  diary_filter = 3,
  star_map = 4,
  exchange = 5
}
local topbar_state_by_type = {
  star_map = topbar_state.star_map,
  exchange = topbar_state.exchange
}
panel_init_data = {
  [companion_star_module.panel_type.overview_panel] = {
    cls = "UI/CompanionStarDetail/Overview/StarNpcOverviewPanel",
    is_exclusive = true,
    parent = "_trans_content_detail"
  },
  [companion_star_module.panel_type.info_panel] = {
    cls = "UI/CompanionStarDetail/Info/StarNpcInfoPanel",
    is_exclusive = true,
    parent = "_trans_content_detail"
  },
  [companion_star_module.panel_type.log_panel] = {
    cls = "UI/CompanionStarDetail/Log/StarNpcLogPanel",
    is_exclusive = true,
    parent = "_trans_content_detail"
  },
  [companion_star_module.panel_type.growth_panel] = {
    cls = "UI/CompanionStarDetail/Growth/StarGrowthPanel",
    is_exclusive = true,
    parent = "_trans_content_detail"
  },
  [companion_star_module.panel_type.star_map_panel] = {
    cls = "UI/CompanionStarDetail/StarMap/StarMapPanel",
    is_exclusive = true,
    parent = "_trans_content_detail"
  },
  [companion_star_module.panel_type.story_panel] = {
    cls = "UI/CompanionStarDetail/Story/StarStoryPanel",
    is_exclusive = true,
    parent = "trans"
  },
  [companion_star_module.panel_type.diary_panel] = {
    cls = "UI/CompanionStarDetail/ExchangeDiary/StarBayExchangeDiaryPanel",
    is_exclusive = true,
    parent = "_trans_content_detail"
  },
  [companion_star_module.panel_type.growth_eff_panel] = {
    cls = "UI/CompanionStarDetail/Growth/StarGrowthEffPanel",
    is_exclusive = false,
    parent = "trans"
  },
  [companion_star_module.panel_type.archpor_panel] = {
    cls = "UI/Archpor/StarMapArchporPanel",
    is_exclusive = true,
    parent = "trans"
  },
  [companion_star_module.panel_type.npc_pc_panel] = {
    cls = "UI/CompanionStarDetail/StarBayNpcListPcPanel",
    is_exclusive = false,
    parent = "_trans_npc_pc_root"
  },
  [companion_star_module.panel_type.npc_mobile_panel] = {
    cls = "UI/CompanionStarDetail/StarBayNpcListMobilePanel",
    is_exclusive = false,
    parent = "_trans_npc_mobile_root"
  },
  [companion_star_module.panel_type.exchange_panel] = {
    cls = "UI/CompanionStarDetail/StarBayNpcExchangePanel",
    is_exclusive = true,
    parent = "_trans_content_npc_exchange"
  }
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CompanionStar/StarBay/StarBayPage"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self._is_close = false
  self._all_panels = {}
  self._exclusive_panels = {}
  self.cur_star_data = nil
  self.all_toggle = {}
  self.npc_icons = {}
  self.galaxy_unlock_data = {}
  self.cur_select_index = 1
  self.maintain_the_status_quo = false
  self._is_performance = false
  self._cur_exclusive_panel_type = nil
  self._is_topbar_search_expanded = false
  self._topbar_owner = nil
  self._topbar_config = nil
  self._diary_entry_visible_cache_npc_id = nil
  self._diary_entry_visible_cache_value = nil
  self._is_growth_unlocked = nil
  self._exchange_coin_item = nil
  self._exchange_coin_cost_id = 0
  self._exchange_coin_npc_id = 0
  self._exchange_tab_red_dot = nil
  self._exchange_stage = nil
  companion_star_module:debug_timer_log("星湾UI Init", companion_star_module.debug_log_type.UI)
end

function M:on_create()
  base.on_create(self)
  if self._diary_tab_red_dot then
    self._diary_tab_red_dot = UIUtil.find_red_point_container(self._diary_tab_red_dot, nil)
  end
  self:_add_ui_listener()
  table.insert(self.all_toggle, self._toggle_overview)
  table.insert(self.all_toggle, self._toggle_info)
  table.insert(self.all_toggle, self._toggle_growth)
  table.insert(self.all_toggle, self._tog_entry_star_atlas)
  table.insert(self.all_toggle, self._tog_tab_entry_event)
  if self._toggle_diary then
    table.insert(self.all_toggle, self._toggle_diary)
  end
  if self._tog_tab_entry_exchange then
    table.insert(self.all_toggle, self._tog_tab_entry_exchange)
  end
  self:_refresh_diary_shell_active()
  self:_create_exchange_coin_item()
  companion_star_module:debug_timer_log("星湾UI Create", companion_star_module.debug_log_type.UI)
end

function M:set_active(active)
  if self.is_active == active then
    return
  end
  if not self._is_performance then
    base.set_active(self, active)
  else
    base.set_active(self, active, true)
  end
  if not active then
    EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
  end
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  if self:get_extra_data().reset then
    self.maintain_the_status_quo = false
  end
  self.is_npc_loading = false
  if not self.maintain_the_status_quo then
    self:set_extra_data(companion_star_module:get_detail_page_data())
    self.cur_star_data = self._extra_data.star_data
    UIUtil.set_active(self._bg_drag, false)
    self.galaxy_unlock_data = nil
    self:_refresh_galaxy_filter(-1, true)
    self:_refresh_galaxy_filter_drop_down()
    companion_star_module:change_camera_state(companion_star_module.camera_state.NPCIntro)
    self.binder:StopAnimation()
    self:hide_all()
    UIUtil.set_active(self._content_enter_obj, false)
    UIUtil.set_active(self._content_obj, false)
    companion_star_module:enter_companion_star_scene()
    CsCompanionStarManagerUtil.HideAllStar()
    CsFriendPlanetManagerUtil.HideAllPlanets()
    UIUtil.set_active(self._content_enter_obj, true)
    UIUtil.set_light_active(self._content_enter_obj, true)
    UIUtil.set_active(self._bg_drag, true)
    if self.is_active then
      UIUtil.set_active(self._content_obj, true)
      self:_off_all_toggle()
      self._toggle_overview.isOn = true
      self:play_animation("anim_starbaypage_in")
    end
    CsNPCSphereLandManagerUtil.ShowStar(self.cur_star_data.npcstarid, function()
    end)
    self:refresh()
  else
    companion_star_module:enter_companion_star_scene()
    CsCompanionStarManagerUtil.HideAllStar()
    CsFriendPlanetManagerUtil.HideAllPlanets()
    if self.maintain_the_status_quo_toggle then
      self.maintain_the_status_quo_toggle.isOn = true
    end
    if self._is_performance == false then
      self:play_animation("anim_starbaypage_in")
    end
  end
  self.maintain_the_status_quo = false
  self.maintain_the_status_quo_toggle = nil
  companion_star_module:set_screen_light_enable()
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
  self._is_performance = false
  companion_star_module:debug_timer_log("星湾UI OnEnable", companion_star_module.debug_log_type.UI)
  CsCoroutineManagerUtil.Invoke(5, function()
    companion_star_module:end_debug_timer_log()
  end)
end

function M:on_disable()
  for _, panel in pairs(self._exclusive_panels) do
    panel:change_state(EUIState.Hide)
  end
  base.on_disable(self)
  self:_off_all_toggle()
  EventCenter.Broadcast(EventID.Performance.OnStarMapDetailEnd, 1)
end

function M:on_destroy()
  base.on_destroy(self)
  CsNPCSphereLandManagerUtil.Unload()
  self._bg_drag:SetDragCallback(nil, nil)
end

function M:clear_on_relogin()
  self:on_before_close()
  companion_star_module:reset_on_disconnect()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  companion_star_module:resume_cached_camera_state()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaNpcVisitorStateChange, pack(self, M._on_npc_visitor_state_change))
  self:add_evt_listener(EventID.LuaShowStarBayUnlockTip, pack(self, M._on_star_bay_unlock_tip))
  self:add_evt_listener(EventID.LuaNpcBirthdayDataChange, pack(self, M._on_npc_birthday_data_change))
  self:add_evt_listener(EventID.onDailyRefresh, pack(self, M._on_npc_birthday_data_change))
  self:add_lua_listener(lua_event_module.event_type.on_npc_exchange_item_selected, pack(self, M._on_exchange_item_selected))
  self:add_lua_listener(lua_event_module.event_type.on_npc_goods_exchanged, pack(self, M._on_npc_goods_exchanged))
  self:add_evt_listener(EventID.UpdateCoinData, pack(self, M.refresh_exchange_red_point))
  self:add_lua_listener(lua_event_module.event_type.on_theme_season_data_changed, pack(self, M.refresh_exchange_red_point))
end

function M:_on_npc_goods_exchanged()
  self:refresh_exchange_red_point()
  self:refresh_handicon_red_point()
end

function M:_on_npc_visitor_state_change(npc_id)
  if self.cur_star_data and self.cur_star_data.npcid == npc_id then
    self:refresh_npc_state(npc_id)
  end
end

function M:_on_npc_birthday_data_change()
  if self.cur_star_data then
    self:refresh_npc_state(self.cur_star_data.npcid)
  end
end

function M:_on_star_bay_unlock_tip(tip_data)
  if not self.cur_star_data or tip_data == nil or self.cur_star_data.npcid ~= tip_data.npcId then
    return
  end
  self:_invalidate_diary_entry_visible_cache()
  self:refresh_diary_entry_state()
  self:refresh_diary_red_point()
end

function M:_invalidate_diary_entry_visible_cache()
  self._diary_entry_visible_cache_npc_id = nil
  self._diary_entry_visible_cache_value = nil
end

function M:_has_unlocked_diary_data_cached(npc_id)
  if self._diary_entry_visible_cache_npc_id == npc_id and self._diary_entry_visible_cache_value ~= nil then
    return self._diary_entry_visible_cache_value
  end
  self._diary_entry_visible_cache_npc_id = npc_id
  self._diary_entry_visible_cache_value = has_unlocked_diary_data(npc_id) == true
  return self._diary_entry_visible_cache_value
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  self:bind_input_and_fun(ActionType.Act.OpenStarMap, M._handle_open_star_map_input)
end

function M:_handle_open_star_map_input(action)
  if self:_should_block_open_star_map_input() then
    return
  end
  self:_on_btn_close_click()
end

function M:_should_block_open_star_map_input()
  return self._cur_exclusive_panel_type == companion_star_module.panel_type.diary_panel and self._is_topbar_search_expanded == true
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_arrow_left, pack(self, M._on_btn_arrow_left_click))
  self:bind_callback(self._btn_arrow_right, pack(self, M._on_btn_arrow_right_click))
  self._bg_drag:SetDragCallback(pack(self, M._on_drag), pack(self, M._on_btn_enter_click))
  self:bind_callback(self._btn_hide, function()
    if self.hiding_ui then
      self:show_ui()
    else
      self:hide_ui()
    end
  end)
  self:bind_callback(self._toggle_overview, function(val)
    if val and (not self._all_panels[companion_star_module.panel_type.overview_panel] or self._all_panels[companion_star_module.panel_type.overview_panel].is_active == false) then
      self:show_panel(companion_star_module.panel_type.overview_panel)
    end
  end)
  self:bind_callback(self._toggle_info, function(val)
    if val and (not self._all_panels[companion_star_module.panel_type.info_panel] or self._all_panels[companion_star_module.panel_type.info_panel].is_active == false) then
      self:show_panel(companion_star_module.panel_type.info_panel)
    end
  end)
  self:bind_callback(self._toggle_growth, function(val)
    if val then
      if not self:_is_growth_panel_unlocked() then
        self._toggle_overview.isOn = true
        return
      end
      if not self._all_panels[companion_star_module.panel_type.growth_panel] or self._all_panels[companion_star_module.panel_type.growth_panel].is_active == false then
        self:show_panel(companion_star_module.panel_type.growth_panel)
      end
    end
  end)
  self:bind_callback(self._tog_entry_star_atlas, function(val)
    if val and (not self._all_panels[companion_star_module.panel_type.star_map_panel] or self._all_panels[companion_star_module.panel_type.star_map_panel].is_active == false) then
      self:show_panel(companion_star_module.panel_type.star_map_panel)
    end
  end)
  if self._toggle_diary then
    self:bind_callback(self._toggle_diary, function(val)
      if val then
        if not self._all_panels[companion_star_module.panel_type.diary_panel] or self._all_panels[companion_star_module.panel_type.diary_panel].is_active == false then
          self:show_panel(companion_star_module.panel_type.diary_panel)
        end
        self:clear_diary_tab_red_point()
      end
    end)
  end
  if self._diary_search_btn then
    self:bind_callback(self._diary_search_btn, pack(self, M._on_topbar_search_click))
  end
  if self._tog_tab_entry_exchange then
    self:bind_callback(self._tog_tab_entry_exchange, pack(self, M._on_tog_exchange_change))
  end
  self:bind_callback(self._dropdown_galaxy_filter, function(val)
    if val and self._drop_down_galaxy_ids[val + 1] ~= self._cur_galaxy_filter then
      self:_refresh_galaxy_filter(self._drop_down_galaxy_ids[val + 1], false)
      self:_refresh_top_npcs()
      self:refresh_handicon_red_point()
    end
  end)
  self:bind_callback(self._btn_call, pack(self, M._press_call))
  self:bind_callback(self._btn_call_birthday, pack(self, M._press_call_birthday))
  self:bind_callback(self._btn_call_return, pack(self, M._press_call_return))
  self:bind_callback(self._tog_location, pack(self, M._on_tog_location_change))
  if self._diary_filter_btn then
    self:bind_callback(self._diary_filter_btn, function(val)
      self:_on_topbar_filter_click(val)
    end)
  end
end

function M:_on_btn_enter_click()
  if not self.hiding_ui then
    if CsNPCSphereLandManagerUtil.CheckNpcClicked() then
      if self._exchange_stage and self._exchange_stage:try_handle_npc_click() then
        return
      end
      CsNPCSphereLandManagerUtil.PlayRandomATL(nil)
    end
  elseif not self.binder:IsPlayAnim() then
    self:show_ui()
  end
end

function M:_on_drag(deltaX, deltaY)
  CsNPCSphereLandManagerUtil.SetStarYawDelta(-deltaX)
end

function M:_show_dialog()
  if self.cur_star_data and self.cur_star_data.npctalk then
    self:_internal_show_performance(self.cur_star_data.npctalk)
  end
end

function M:show_mission_dialog()
  local performance_id = CsCompanionStarModuleUtil.starWishExtendedData.starWishDesPerformanceID
  if self.cur_star_data and performance_id then
    self:_internal_show_performance(performance_id)
  end
end

function M:show_mission_complete_dialog()
  local performance_id = CsCompanionStarModuleUtil.starWishExtendedData.starWishCompletePerformanceID
  if self.cur_star_data and performance_id then
    self:_internal_show_performance(performance_id)
  end
end

function M:show_add_star_dialog()
  if self.cur_star_data and self.cur_star_data.satelliteassettalk then
    self:_internal_show_performance(self.cur_star_data.satelliteassettalk)
  end
end

function M:show_invite_visit_dialog(callback)
  if self.cur_star_data and self.cur_star_data.phoneperformanceid then
    self:_internal_show_performance(self.cur_star_data.phoneperformanceid, callback)
  end
end

function M:show_new_growth_lv_dialog(performance_id, callback)
  if performance_id and 0 < performance_id then
    self._is_performance = true
    self:_internal_show_performance(performance_id, callback)
  elseif callback then
    callback()
  end
end

function M:show_invite_dialog(performance_id)
  self:_internal_show_performance(performance_id)
end

function M:show_tag_dialog(performance_id)
  self:_internal_show_performance(performance_id)
end

function M:_internal_show_performance(performance_id, callback)
  if self:is_open_by_performance() then
    return
  end
  if performance_id and performance_id ~= 0 then
    self:set_maintain_the_status_quo()
    CsCompanionStarModuleUtil.curStarName = self.cur_star_data.npcstarname
    companion_star_module:change_camera_state(companion_star_module.camera_state.NpcTalk)
    CsNPCSphereLandManagerUtil.SetNPCPerforming(true)
    local guid = companion_star_module:get_cur_npc_guid()
    CsPerformanceManagerUtil.ShowPerformance(performance_id, function()
      CsNPCSphereLandManagerUtil.SetNPCPerforming(false)
      if callback then
        callback()
      end
    end, guid)
  end
end

function M:_on_btn_close_click()
  if self._is_close or self.is_npc_loading then
    return
  end
  if self.hiding_ui then
    self:show_ui()
    return
  end
  self._is_close = true
  if self._extra_data.mode == companion_star_module.open_detail_from.loading then
    companion_star_module:exit_companion_star_scene()
    self:_on_loading_end()
  else
    self:_on_loading_end()
  end
end

function M:on_before_close()
  companion_star_module:set_screen_light_disable()
  UIUtil.set_active(self._content_enter_obj, false)
  CsNPCSphereLandManagerUtil.HideStar()
  CsCompanionStarManagerUtil.ShowAllStar()
  CsFriendPlanetManagerUtil.ShowAllPlanets()
end

function M:_on_loading_end()
  self:on_before_close()
  UIManagerInstance:close(self.guid)
end

function M:_on_btn_arrow_left_click()
  if self.pre_star_data and self.pre_star_data.npcid ~= self.cur_star_data.npcid and not self.is_npc_loading then
    self.preload_npc_id = self.cur_star_data.npcid
    self.cur_star_data = self.pre_star_data
    self.is_npc_loading = true
    self:_load_land(function()
      self.is_npc_loading = false
      self.preload_npc_id = nil
      self:refresh()
    end)
  end
end

function M:_on_btn_arrow_right_click()
  if self.next_star_data and self.next_star_data.npcid ~= self.cur_star_data.npcid and not self.is_npc_loading then
    self.preload_npc_id = self.cur_star_data.npcid
    self.cur_star_data = self.next_star_data
    self.is_npc_loading = true
    self:_load_land(function()
      self.is_npc_loading = false
      self.preload_npc_id = nil
      self:refresh()
    end)
  end
end

function M:refresh()
  if self.cur_star_data then
    self:_invalidate_diary_entry_visible_cache()
    companion_star_module:record_npc_new_red_point(self.cur_star_data.npcid)
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), self.cur_star_data.npcid)
    if npc_cfg then
      UIUtil.set_text(self._txt_title, npc_cfg.name)
    end
    local should_refresh_active_panels = true
    if self._cur_exclusive_panel_type == companion_star_module.panel_type.diary_panel and not self:_is_diary_entry_visible() then
      should_refresh_active_panels = false
    end
    self:refresh_diary_entry_state()
    if should_refresh_active_panels then
      for _, panel in pairs(self._all_panels) do
        if panel.is_active then
          if panel.show then
            panel:show()
          end
          if panel.play_enter then
            panel:play_enter()
          end
        end
      end
    end
    self:_refresh_growth_toggle_active()
    self:_refresh_top_npcs()
    self:_refresh_arrow_btn()
    self:refresh_info_red_point()
    self:refresh_growth_red_point()
    self:refresh_star_map_red_point()
    self:refresh_diary_red_point()
    self:_refresh_diary_shell_active()
    self:refresh_exchange_toggle_visible()
    self:refresh_exchange_red_point()
    if self._cur_exclusive_panel_type == companion_star_module.panel_type.diary_panel and self:_is_diary_entry_visible() then
      self:clear_diary_tab_red_point()
    end
  end
end

function M:_refresh_arrow_btn()
  self.next_star_data = self:_get_next_star_data()
  self.pre_star_data = self:_get_prev_star_data()
  UIUtil.set_active(self._btn_arrow_left, false)
  UIUtil.set_active(self._btn_arrow_right, false)
end

function M:_get_next_star_data()
  if self.cur_select_index + 1 <= #self.galaxy_unlock_data then
    return self.galaxy_unlock_data[self.cur_select_index + 1]
  else
    return self.galaxy_unlock_data[1]
  end
end

function M:_get_prev_star_data()
  if self.cur_select_index - 1 > 0 then
    return self.galaxy_unlock_data[self.cur_select_index - 1]
  else
    return self.galaxy_unlock_data[#self.galaxy_unlock_data]
  end
  return nil
end

function M:refresh_info_red_point()
  if companion_star_module:check_npc_story_reward_red_point(self.cur_star_data.npcid) then
    self._info_tab_red_dot:ShowRedPoint(RedPointType.StrongRP)
  else
    self._info_tab_red_dot:ShowRedPoint(RedPointType.None)
  end
end

function M:refresh_growth_red_point()
  if companion_star_module:check_npc_growth_new_red_point(self.cur_star_data.npcid) then
    self._growth_red_dot:ShowRedPoint(RedPointType.StrongRP)
  else
    self._growth_red_dot:ShowRedPoint(RedPointType.None)
  end
end

function M:refresh_star_map_red_point()
  if companion_star_module:check_npc_star_map_red_point(self.cur_star_data.npcid) then
    self._star_atlas_red_dot:ShowRedPoint(RedPointType.StrongRP)
  else
    self._star_atlas_red_dot:ShowRedPoint(RedPointType.None)
  end
end

function M:refresh_handicon_red_point()
  local panel_type
  if InputManagerIns:is_key_mouse() or InputManagerIns:is_joystick() then
    panel_type = companion_star_module.panel_type.npc_pc_panel
  elseif InputManagerIns:is_touch() then
    panel_type = companion_star_module.panel_type.npc_mobile_panel
  end
  local panel = panel_type and self._all_panels[panel_type] or nil
  if panel and panel.refresh_handicon_red_point then
    panel:refresh_handicon_red_point()
  end
end

function M:_get_diary_panel()
  return self._all_panels[companion_star_module.panel_type.diary_panel]
end

function M:_configure_diary_panel_shell(panel)
  if not panel then
    return
  end
  if panel.set_red_point_gameplay_ids then
    panel:set_red_point_gameplay_ids(diary_red_point_context.tabGameplayId, diary_red_point_context.entryGameplayId)
  end
  if panel.attach_shell_controls then
    panel:attach_shell_controls({
      search_field_root = self._diary_search_field_root,
      filter_toggle = self._diary_filter_btn,
      filter_result_group = self._diary_filter_result_group,
      is_shell_host_active = self._cur_exclusive_panel_type == companion_star_module.panel_type.diary_panel and self:_is_diary_entry_visible()
    })
  end
end

function M:register_panel_topbar(panel, topbar_config)
  self._topbar_owner = panel
  self._topbar_config = topbar_config
  if topbar_config == nil then
    self._is_topbar_search_expanded = false
  end
  self:refresh_topbar_state()
end

function M:set_topbar_search_expanded(is_expanded)
  self._is_topbar_search_expanded = is_expanded == true
  self:refresh_topbar_state()
end

function M:refresh_topbar_state()
  self:_refresh_topbar_state()
  self:_refresh_pc_npc_panel_visibility()
end

function M:_on_topbar_search_click()
  local config = self._topbar_config
  if config and config.on_search then
    config.on_search()
  end
end

function M:_on_topbar_filter_click(val)
  local config = self._topbar_config
  if config and config.on_filter then
    config.on_filter(val)
  end
end

function M:_refresh_diary_shell_active()
  local is_active = self._cur_exclusive_panel_type == companion_star_module.panel_type.diary_panel and self:_is_diary_entry_visible()
  local panel = self:_get_diary_panel()
  if panel and not is_active and panel.reset_search_shell_on_tab_exit then
    panel:reset_search_shell_on_tab_exit()
  end
  if not is_active then
    self:set_topbar_search_expanded(false)
  end
  if panel and panel.refresh_shell_state then
    panel:refresh_shell_state(is_active)
  end
  if self._diary_filter_result_group and not is_active then
    UIUtil.set_active(self._diary_filter_result_group.gameObject, false)
  end
  self:refresh_topbar_state()
end

function M:_refresh_topbar_state()
  if is_null(self._state_group_topbar) then
    return
  end
  self._state_group_topbar:SetState(self:_resolve_topbar_state(self._topbar_config))
  self:_refresh_exchange_coin_item()
end

function M:_resolve_topbar_state(config)
  if config == nil then
    return topbar_state.normal
  end
  if config.type == "diary" then
    return self:_resolve_diary_topbar_state(config)
  end
  return topbar_state_by_type[config.type] or topbar_state.normal
end

function M:_resolve_diary_topbar_state(config)
  local has_filter = config.has_filter and config.has_filter() == true or false
  if self._is_topbar_search_expanded == true then
    return topbar_state.diary_search
  end
  return has_filter and topbar_state.diary_filter or topbar_state.diary
end

function M:_refresh_pc_npc_panel_visibility()
  if is_null(self._trans_npc_pc_root) or not InputManagerIns:is_key_mouse() and not InputManagerIns:is_joystick() then
    return
  end
  local should_hide = self._cur_exclusive_panel_type == companion_star_module.panel_type.diary_panel and self:_is_diary_entry_visible() and self._is_topbar_search_expanded == true
  UIUtil.set_active(self._trans_npc_pc_root, not should_hide)
end

function M:_is_diary_entry_visible()
  if not self.cur_star_data then
    return false
  end
  return self:_has_unlocked_diary_data_cached(self.cur_star_data.npcid)
end

function M:_set_toggle_without_notify(toggle, is_on)
  if not toggle then
    return
  end
  if toggle.SetIsOnWithoutNotify ~= nil then
    toggle:SetIsOnWithoutNotify(is_on)
  elseif toggle.isOnValue ~= nil then
    toggle.isOnValue = is_on
  else
    toggle.isOn = is_on
  end
end

function M:_is_toggle_on(toggle)
  if not toggle then
    return false
  end
  if toggle.isOnValue ~= nil then
    return toggle.isOnValue == true
  end
  return toggle.isOn == true
end

function M:_fallback_to_overview_when_diary_hidden()
  self:_set_toggle_without_notify(self._toggle_diary, false)
  self:_set_toggle_without_notify(self._toggle_overview, true)
  local diary_panel = self:_get_diary_panel()
  if self._cur_exclusive_panel_type == companion_star_module.panel_type.diary_panel or diary_panel and diary_panel.is_active then
    self:show_panel(companion_star_module.panel_type.overview_panel)
  end
end

function M:refresh_diary_entry_state()
  local is_show = self:_is_diary_entry_visible()
  if self._diary_tab_entry_obj then
    UIUtil.set_active(self._diary_tab_entry_obj, is_show)
  end
  local is_diary_selected = self._cur_exclusive_panel_type == companion_star_module.panel_type.diary_panel or self:_is_toggle_on(self._toggle_diary)
  if not is_show and is_diary_selected then
    self:_fallback_to_overview_when_diary_hidden()
  end
  self:_refresh_diary_shell_active()
end

function M:refresh_diary_red_point()
  if is_null(self._diary_tab_red_dot) or not self.cur_star_data then
    return
  end
  if not self:_is_diary_entry_visible() then
    self._diary_tab_red_dot:ShowRedPoint(RedPointType.None)
    return
  end
  if CsCompanionStarModuleUtil.HasDiaryTabRedPoint(self.cur_star_data.npcid, diary_red_point_context) then
    self._diary_tab_red_dot:ShowRedPoint(RedPointType.NewRp)
  else
    self._diary_tab_red_dot:ShowRedPoint(RedPointType.None)
  end
end

function M:clear_diary_tab_red_point()
  if not self.cur_star_data then
    return
  end
  CsCompanionStarModuleUtil.RecordDiaryTabVisited(self.cur_star_data.npcid, diary_red_point_context)
  self:refresh_diary_red_point()
end

function M:hide_all()
  UIUtil.set_active(self._content_obj, false)
end

function M:hide_ui(callback)
  self:play_animation("anim_starbaypage_out", callback)
  for _, panel in pairs(self._exclusive_panels) do
    if panel.is_active then
      panel:play_exit()
    end
  end
  self.hiding_ui = true
end

function M:show_ui()
  self:play_animation("anim_starbaypage_in", nil)
  for _, panel in pairs(self._exclusive_panels) do
    if panel.is_active then
      panel:play_enter()
    end
  end
  self.hiding_ui = false
end

function M:show_panel(type, extra_data)
  if type == companion_star_module.panel_type.growth_panel and not self:_is_growth_panel_unlocked() then
    return
  end
  local active_panel
  for _, panel in pairs(self._exclusive_panels) do
    if panel.is_active then
      if active_panel then
        Logger.Log("存在多个激活的panel")
        active_panel:change_state(EUIState.Hide)
      end
      active_panel = panel
    else
      panel:change_state(EUIState.Hide)
    end
  end
  if active_panel then
    InputManagerIns:lock_input(input_lock_from.Common)
    active_panel:play_exit(function()
      active_panel:change_state(EUIState.Hide)
      InputManagerIns:unlock_input(input_lock_from.Common)
      local panel = self:_get_or_create_panel(type, extra_data)
      if panel then
        self._cur_exclusive_panel_type = type
        if type == companion_star_module.panel_type.diary_panel then
          self:_configure_diary_panel_shell(panel)
        end
        panel:change_state(EUIState.Show)
      end
      self:_refresh_arrow_btn()
      self:_refresh_diary_shell_active()
      self:_refresh_exchange_coin_item()
    end)
  else
    local panel = self:_get_or_create_panel(type, extra_data)
    if panel then
      self._cur_exclusive_panel_type = type
      if type == companion_star_module.panel_type.diary_panel then
        self:_configure_diary_panel_shell(panel)
      end
      panel:change_state(EUIState.Show)
    end
    self:_refresh_arrow_btn()
    self:_refresh_diary_shell_active()
    self:_refresh_exchange_coin_item()
  end
end

function M:_is_growth_panel_unlocked()
  if self._is_growth_unlocked == nil then
    self._is_growth_unlocked = CsOpenStateModuleUtil.GetConditionIsUnlock(growth_panel_open_state_config_id)
  end
  return self._is_growth_unlocked
end

function M:_refresh_growth_toggle_active()
  local is_unlocked = self:_is_growth_panel_unlocked()
  if not is_unlocked and self._cur_exclusive_panel_type == companion_star_module.panel_type.growth_panel then
    self._toggle_overview.isOn = true
  end
  UIUtil.set_active(self._toggle_growth, is_unlocked)
end

function M:_get_or_create_panel(type, extra_data, callback)
  local panel = self._all_panels[type]
  if panel and is_diary_panel_stale(type, panel) then
    self:remove_panel_async(panel)
    self._all_panels[type] = nil
    if panel_init_data[type] and panel_init_data[type].is_exclusive then
      self._exclusive_panels[type] = nil
    end
    panel = nil
  end
  if panel then
    if callback then
      callback(panel)
    end
    return panel
  end
  if not panel_init_data[type] then
    return nil
  end
  panel = self:add_panel_async(panel_init_data[type].cls, extra_data, self[panel_init_data[type].parent], callback)
  if panel and panel.init_data then
    panel:init_data(type)
  end
  self._all_panels[type] = panel
  if panel_init_data[type].is_exclusive then
    self._exclusive_panels[type] = panel
  end
  return panel
end

function M:show_hide_ui_btn()
  UIUtil.set_active(self._btn_hide, true)
end

function M:hide_hide_ui_btn()
  UIUtil.set_active(self._btn_hide, false)
end

function M:_off_all_toggle()
  for _, toggle in ipairs(self.all_toggle) do
    if toggle then
      toggle.isOn = false
    end
  end
end

function M:show_log_detail(tip, rectTrans)
  local data = {tip = tip, rectTrans = rectTrans}
  UIManagerInstance:open("UI/CompanionStarDetail/Log/LogBtnStateDialog", data)
end

function M:show_aqi_detail(id)
  UIManagerInstance:open("UI/CompanionStarDetail/Growth/StarGrowthAqiDetailDialog", id)
end

function M:show_growth_eff(level, callback)
  local data = {
    npc_id = self.cur_star_data.npcid,
    level = level,
    callback = callback
  }
  UIManagerInstance:open("UI/CompanionStarDetail/Growth/SettlementGrowthDialog", data)
end

function M:_load_land(callback)
  if self.cur_star_data then
    local exchange_panel = self._all_panels[companion_star_module.panel_type.exchange_panel]
    if exchange_panel and exchange_panel.is_active and exchange_panel.on_npc_switch_begin then
      exchange_panel:on_npc_switch_begin()
    end
    CsNPCSphereLandManagerUtil.ShowStar(self.cur_star_data.npcstarid, callback)
  end
end

function M:play_animation(animation, fun)
  self.binder:PlayAnimation(animation, fun)
end

function M:is_open_by_performance()
  return self._extra_data.mode and self._extra_data.mode == companion_star_module.open_detail_from.performance
end

function M:set_maintain_the_status_quo()
  self.maintain_the_status_quo = true
  for _, toggle in ipairs(self.all_toggle) do
    if toggle and toggle.isOn then
      self.maintain_the_status_quo_toggle = toggle
    end
  end
end

function M:prepare_external_performance()
  self:set_maintain_the_status_quo()
  self._is_performance = true
end

function M:_refresh_top_npcs()
  if InputManagerIns:is_key_mouse() or InputManagerIns:is_joystick() then
    self:_refresh_pc_npc_panel()
  elseif InputManagerIns:is_touch() then
    self:_refresh_mobile_npc_panel()
  end
end

function M:_refresh_pc_npc_panel()
  local mobile_panel = self._all_panels[companion_star_module.panel_type.npc_mobile_panel]
  if mobile_panel then
    mobile_panel:change_state(EUIState.Hide)
  end
  UIUtil.set_active(self._trans_npc_mobile_root, false)
  self:_get_or_create_panel(companion_star_module.panel_type.npc_pc_panel, nil, function(panel)
    panel:change_state(EUIState.Show)
    panel:refresh()
    if panel.refresh_handicon_red_point then
      panel:refresh_handicon_red_point()
    end
  end)
  self:_refresh_pc_npc_panel_visibility()
end

function M:_refresh_mobile_npc_panel()
  local pc_panel = self._all_panels[companion_star_module.panel_type.npc_pc_panel]
  if pc_panel then
    pc_panel:change_state(EUIState.Hide)
  end
  UIUtil.set_active(self._trans_npc_mobile_root, true)
  self:_get_or_create_panel(companion_star_module.panel_type.npc_mobile_panel, nil, function(panel)
    panel:change_state(EUIState.Show)
    panel:refresh()
    if panel.refresh_handicon_red_point then
      panel:refresh_handicon_red_point()
    end
  end)
end

function M:press_npc(star_data)
  if star_data and self.cur_star_data.npcid ~= star_data.npcid and not self.is_npc_loading then
    self.preload_npc_id = self.cur_star_data.npcid
    self.cur_star_data = star_data
    self.is_npc_loading = true
    companion_star_module:start_debug_timer_log()
    companion_star_module:debug_timer_log("开始加载星球", companion_star_module.debug_log_type.LoadStar)
    self:_load_land(function()
      self.is_npc_loading = false
      self.preload_npc_id = nil
      self:refresh()
      companion_star_module:debug_timer_log("结束加载星球", companion_star_module.debug_log_type.LoadStar)
      companion_star_module:end_debug_timer_log()
    end)
    companion_star_module:set_detail_page_data(self.cur_star_data, companion_star_module.open_detail_from.loading)
  end
end

function M:_refresh_galaxy_filter(galaxy_filter, force)
  if self._cur_galaxy_filter ~= galaxy_filter or force then
    self._cur_galaxy_filter = galaxy_filter
    if self._cur_galaxy_filter == -1 then
      self.galaxy_unlock_data = companion_star_module:get_all_unlock_data()
    else
      self.galaxy_unlock_data = companion_star_module:get_all_galaxy_unlock_data(galaxy_filter)
    end
    self.cur_select_index = 0
    for i, v in ipairs(self.galaxy_unlock_data) do
      if v.npcid == self.cur_star_data.npcid then
        self.cur_select_index = i
      end
    end
    if self.cur_select_index == 0 then
      companion_star_module:set_detail_page_data(self.galaxy_unlock_data[1], companion_star_module.open_detail_from.loading)
      self.cur_select_index = 1
      self:press_npc(self.galaxy_unlock_data[self.cur_select_index])
    end
  end
end

function M:_refresh_galaxy_filter_drop_down()
  local all_galaxy_unlock_data = companion_star_module:get_all_unlock_data_table()
  self._drop_down_galaxy_ids = {}
  self._dropdown_galaxy_filter:ClearOptions()
  for galaxy_id, list in pairs(all_galaxy_unlock_data) do
    local cfg, i = companion_star_module:find_galaxy_cfg(companion_star_module.galaxy_type.companion_star, galaxy_id)
    if cfg then
      self:_add_galaxy_dropdown_item(self._dropdown_galaxy_filter, cfg.starpoolname .. "(" .. tostring(#list) .. ")")
      table.insert(self._drop_down_galaxy_ids, galaxy_id)
    end
  end
  local all_count = companion_star_module:get_all_unlock_data_count()
  self:_add_galaxy_dropdown_item(self._dropdown_galaxy_filter, UIUtil.get_text_by_id("Companion_Star_Galaxy_Filter_All", tostring(all_count)))
  table.insert(self._drop_down_galaxy_ids, -1)
  self._dropdown_galaxy_filter.value = #self._drop_down_galaxy_ids - 1
  self._dropdown_galaxy_filter:RefreshShownValue()
end

function M:_add_galaxy_dropdown_item(drop_down, item)
  local drop_item = Dropdown.OptionData()
  drop_item.text = item
  drop_down.options:Add(drop_item)
end

function M:refresh_npc_state_group_active(page_id)
  if page_id ~= companion_star_module.panel_type.overview_panel and page_id ~= companion_star_module.panel_type.info_panel and page_id ~= companion_star_module.panel_type.log_panel then
    UIUtil.set_active(self._obj_npc_state_group, false)
    return
  end
  UIUtil.set_active(self._obj_npc_state_group, true)
end

function M:refresh_npc_state(npc_id)
  if self._obj_npc_state_group.activeInHierarchy == false then
    return
  end
  if not CsGameplayUtilitiesWorldUtil.IsSelfWorld() then
    self:_hide_all_state_ui()
    return
  end
  local npc_logic_data = CsNPCManagerUtil.GetNPCLogicDataByConfigId(npc_id)
  if npc_logic_data == nil then
    UIUtil.set_text(self._txt_state, "")
    return
  end
  local npc_state_set = {
    npc_id = npc_id,
    settled = GameplayUtilities.IsNpcSettled(npc_id),
    can_call_npc = CsVisitorUtil.CheckNpcProactivelyInvite(npc_id),
    is_on_dispatch = CsNPCPersonaGameModuleUtil.IsNpcOnDispatchByNpcId(npc_id),
    is_on_main_land = CsNpcUtil.IsNpcInMainLevelByConnectivity(npc_logic_data.Guid)
  }
  self:_refresh_npc_state_btn(npc_state_set)
  self:_refresh_npc_state_text(npc_state_set)
end

function M:_hide_all_state_ui()
  UIUtil.set_active(self._btn_call, false)
  if not is_null(self._btn_call_birthday) then
    UIUtil.set_active(self._btn_call_birthday, false)
  end
  UIUtil.set_active(self._btn_call_return, false)
  UIUtil.set_active(self._tog_location, false)
  UIUtil.set_active(self._txt_state, false)
end

function M:_refresh_npc_state_btn(npc_state_set)
  local can_call_npc = npc_state_set.can_call_npc
  local is_on_dispatch = npc_state_set.is_on_dispatch
  local is_on_main_land = npc_state_set.is_on_main_land
  local can_call = can_call_npc and not is_on_dispatch and not is_on_main_land
  local is_birthday = can_call and CsNpcBirthdayModuleUtil.IsNpcBirthdayPartyOpen(npc_state_set.npc_id)
  UIUtil.set_active(self._btn_call, can_call and not is_birthday)
  if not is_null(self._btn_call_birthday) then
    UIUtil.set_active(self._btn_call_birthday, is_birthday)
  end
  UIUtil.set_active(self._btn_call_return, is_on_dispatch)
  if not is_on_dispatch and is_on_main_land then
    UIUtil.set_active(self._tog_location, true)
    self._tog_location.isOnValue = tracking_module:is_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.companion_star, npc_state_set.npc_id)
  else
    UIUtil.set_active(self._tog_location, false)
  end
end

function M:_refresh_npc_state_text(npc_state_set)
  UIUtil.set_active(self._txt_state, true)
  if self:_is_npc_in_special_state(npc_state_set) then
    self:_refresh_npc_special_state_text(npc_state_set)
  else
    self:_refresh_npc_normal_state_text(npc_state_set)
  end
end

function M:_is_npc_in_special_state(npc_state_set)
  return npc_state_set.is_on_dispatch
end

function M:_refresh_npc_special_state_text(npc_state_set)
  if npc_state_set.is_on_dispatch then
    self:_refresh_npc_state_dispatch_text(npc_state_set.npc_id)
  end
end

function M:_refresh_npc_normal_state_text(npc_state_set)
  local settled = npc_state_set.settled
  local is_on_main_land = npc_state_set.is_on_main_land
  if settled then
    if is_on_main_land then
      UIUtil.set_text_by_id(self._txt_state, "NpcStatus_Landed_OnIsland")
    else
      UIUtil.set_text_by_id(self._txt_state, "NpcStatus_Landed_OutIsland")
    end
  elseif is_on_main_land then
    UIUtil.set_text_by_id(self._txt_state, "NpcStatus_UnLanded_Visit")
  else
    UIUtil.set_text_by_id(self._txt_state, "NpcStatus_UnLanded_Travel")
  end
end

function M:_refresh_npc_state_dispatch_text(npc_id)
  local left_min = self:_get_dispatch_left_minutes(npc_id)
  if left_min < 60 then
    UIUtil.set_text_by_id(self._txt_state, "Npc_1013_Dispatch_Countdown_Text", left_min)
    return
  end
  local hours = math.floor(left_min / 60)
  local minutes = left_min % 60
  if 0 < minutes then
    UIUtil.set_text_by_id(self._txt_state, "Npc_1013_Dispatch_Countdown_Text1", hours, minutes)
  else
    UIUtil.set_text_by_id(self._txt_state, "Npc_1013_Dispatch_Countdown_Text2", hours)
  end
end

function M:_press_call_return()
  self:_internal_show_performance(1010132202, function()
    self:refresh_npc_state(self.cur_star_data.npcid)
  end)
end

function M:_get_dispatch_left_minutes(npc_id)
  local dispatch_end_time = CsNPCPersonaGameModuleUtil.GetDispatchEndTimeByNpcId(npc_id)
  local now_time = TimeUtil.ServerUtcTimeSeconds
  if type(now_time) == "function" then
    now_time = now_time()
  end
  local left_seconds = dispatch_end_time - now_time
  if left_seconds < 0 then
    left_seconds = 0
  end
  local left_min = math.ceil(left_seconds / 60)
  if left_min < 1 then
    left_min = 1
  end
  return left_min
end

function M:_press_call()
  local connect_to_main = GameSceneUtility.CheckToMainWorldPathWay()
  if not connect_to_main then
    UIUtil.show_tips_by_text_id("Npc_Invite_Not_In_Mainland_Tip")
    return
  end
  local npc_id = self.cur_star_data.npcid
  local count = CsVisitorUtil.GetProactiveInviteCount()
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 96)
  if count >= cfg.value then
    UIUtil.show_tips_by_text_id("Npc_Invite_Times_Limit_Tip")
    return
  end
  local main_land_name = player_module:get_player_data().playerServerData.MainLandName
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_id)
  local last_count = cfg.value - count
  if last_count < 0 then
    last_count = 0
  end
  local content1 = UIUtil.get_text_by_id("Npc_Invite_Popup_Content1", npc_cfg.name, main_land_name)
  local content2 = UIUtil.get_text_by_id("Npc_Invite_Popup_Content2", tostring(last_count), tostring(cfg.value))
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(content1 .. "\n" .. content2, UIUtil.get_text_by_id("Npc_Invite_Popup_Confirm"), UIUtil.get_text_by_id("Npc_Invite_Popup_Cancel"), UIUtil.get_text_by_id("Npc_Invite_Popup_Title"))
  popup:set_callbacks(function()
    self:show_invite_visit_dialog(function()
      self:refresh_npc_state(npc_id)
    end)
  end)
  popup:show()
end

function M:_press_call_birthday()
  local connect_to_main = GameSceneUtility.CheckToMainWorldPathWay()
  if not connect_to_main then
    UIUtil.show_tips_by_text_id("Npc_Invite_Not_In_Mainland_Tip")
    return
  end
  local npc_id = self.cur_star_data.npcid
  local main_land_name = player_module:get_player_data().playerServerData.MainLandName
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_id)
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Npc_Invite_Popup_Content_Birthday", npc_cfg.name), UIUtil.get_text_by_id("Npc_Invite_Popup_Confirm"), UIUtil.get_text_by_id("Npc_Invite_Popup_Cancel"), UIUtil.get_text_by_id("Npc_Invite_Popup_Title", npc_cfg.name, main_land_name))
  popup:set_callbacks(function()
    self:show_invite_visit_dialog(function()
      self:refresh_npc_state(npc_id)
    end)
  end)
  popup:show()
end

function M:_on_tog_location_change(is_on)
  local npc_id = self.cur_star_data.npcid
  if is_on then
    local connect_to_main = GameSceneUtility.CheckToMainWorldPathWay()
    if not connect_to_main then
      UIUtil.show_tips_by_text_id("Npc_Tracking_Not_In_Mainland_Tip")
      self._tog_location.isOnValue = false
      return
    end
    tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.companion_star, npc_id, true, true)
    tracking_module:set_cur_track_type(tracking_module.track_type.feature)
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_id)
    UIUtil.show_tips_by_text_id("Npc_Track_StartTrack", npc_cfg.name)
  else
    tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.companion_star, npc_id, false, true)
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_id)
    UIUtil.show_tips_by_text_id("Npc_Track_EndTrack", npc_cfg.name)
  end
end

function M:refresh_hide_btn_active(page_id)
  if page_id == companion_star_module.panel_type.diary_panel then
    return
  end
  if page_id == companion_star_module.panel_type.story_panel or page_id == companion_star_module.panel_type.star_map_panel then
    UIUtil.set_active(self._btn_hide, false)
    return
  end
  UIUtil.set_active(self._btn_hide, true)
end

function M:_on_tog_exchange_change(is_on)
  if is_on and (not self._all_panels[companion_star_module.panel_type.exchange_panel] or self._all_panels[companion_star_module.panel_type.exchange_panel].is_active == false) then
    self:_show_exchange_panel()
  end
end

function M:_show_exchange_panel()
  local npc_id = self.cur_star_data and self.cur_star_data.npcid or 0
  if npc_id <= 0 then
    return
  end
  self:show_panel(companion_star_module.panel_type.exchange_panel, {npc_id = npc_id})
end

function M:refresh_exchange_toggle_visible()
  if not self._tog_tab_entry_exchange then
    return
  end
  local npc_id = self.cur_star_data and self.cur_star_data.npcid or 0
  local has_exchange = 0 < npc_id and theme_season_module:has_npc_exchange_goods(npc_id)
  if not has_exchange and self._cur_exclusive_panel_type == companion_star_module.panel_type.exchange_panel then
    self._toggle_overview.isOn = true
  end
  UIUtil.set_active(self._tog_tab_entry_exchange, has_exchange)
end

function M:refresh_exchange_red_point()
  if is_null(self._exchange_tab_red_dot) then
    return
  end
  local npc_id = self.cur_star_data and self.cur_star_data.npcid or 0
  self._exchange_tab_red_dot:ShowRedPoint(theme_season_module:get_star_bay_exchange_tab_red_point(npc_id))
end

function M:_create_exchange_coin_item()
  if is_null(self._trans_coin_item) then
    return
  end
  self._exchange_coin_item = self:add_panel(common_ui_module.common_coin_item_view_cls, self._trans_coin_item)
  self._exchange_coin_item:set_show_add(false)
  UIUtil.set_active(self._trans_coin_item, false)
end

function M:_is_exchange_coin_blocked_by_season()
  local npc_id = self.cur_star_data and self.cur_star_data.npcid or 0
  return theme_season_module:is_season_ended() and theme_season_module:is_season_npc(npc_id)
end

function M:_refresh_exchange_coin_item()
  if is_null(self._trans_coin_item) then
    return
  end
  local npc_id = self.cur_star_data and self.cur_star_data.npcid or 0
  local cost_id = self._exchange_coin_cost_id or 0
  local show = self._cur_exclusive_panel_type == companion_star_module.panel_type.exchange_panel and 0 < cost_id and self._exchange_coin_npc_id == npc_id and not self:_is_exchange_coin_blocked_by_season()
  if self._exchange_coin_item then
    self._exchange_coin_item:set_active(show)
  end
  UIUtil.set_active(self._trans_coin_item, show)
  if show and self._exchange_coin_item then
    self._exchange_coin_item:set_data({coin_id = cost_id, auto_update = true})
  end
end

function M:_on_exchange_item_selected(cost_id)
  self._exchange_coin_cost_id = cost_id or 0
  self._exchange_coin_npc_id = self.cur_star_data and self.cur_star_data.npcid or 0
  self:_refresh_exchange_coin_item()
end

return M
