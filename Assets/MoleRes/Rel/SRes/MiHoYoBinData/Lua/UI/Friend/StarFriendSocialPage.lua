local M = G.Class("StarFriendSocialPage", G.UIWindow)
local base = G.UIWindow
local bestie_space_panel_cls = "UI/BestFriend/BestieMomentSpacePanel"
local bestie_main_panel_cls = "UI/BestFriend/BestieSpaceMainPanel"
local tog_type = {
  none = 0,
  passerby_friend = 1,
  friend = 2
}
local planet_rotate_speed = 0.2
local TOD_SWITCH_DELAY = 0.3
local ENTRY_REVEAL_DELAY = 0.3
local MOONLET_QUEUE_DRIVE_DELAY = ENTRY_REVEAL_DELAY
local star_friend_social_transition_path = "UI/Friend/StarFriendSocialTransitionPage"
local scene_map_anim_type = {to_bestie = 1, to_friend = 2}

local function find_moment_index_by_guid(moment_list, moment_guid)
  if moment_guid == nil then
    return nil
  end
  for index, moment_data in ipairs(moment_list or {}) do
    if moment_data.MomentGuid == moment_guid then
      return index
    end
  end
  return nil
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Friend/StarFriendSocialPage"
  self.config.scene_prefab_path = "Scene/Map/4_UI/SceneMap_405_HaoYouZhanShi"
  self.config.type = EUIType.Page
  self._cur_tog_type = tog_type.none
  self._friend_option_panel = nil
  self._friend_chat_panel = nil
  self._cur_panel = nil
  self._passerby_follow_target = nil
  self._passerby_look_target = nil
  self._is_open_chat = false
  self._ui_animator_helper = nil
  self._is_closing = false
  self._is_waiting_bestie_orbit = false
  self._bestie_viewing_uid = nil
  self._bestie_space_selected_moment_guid = nil
  self._bestie_space_select_key = nil
  self._is_bestie_space_panel_ready = false
  self._friend_record_panel = nil
  self._bestie_space_panel = nil
  self._bestie_main_panel = nil
end

function M:on_prepare()
  base.on_prepare(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  star_friend_social_module:get_group_atl_cfg()
  self._friend_option_panel = self:add_panel("UI/Friend/StarFriendOpePanel", self._trans_friend_list)
  self._passerby_friend_panel = self:add_panel("UI/Friend/PasserbyFriendPanel", self._trans_passerby_panel)
  self._scene_map_anim_data = {
    [scene_map_anim_type.to_bestie] = {anim_trigger = "trans_3"},
    [scene_map_anim_type.to_friend] = {anim_trigger = "trans_4"}
  }
end

function M:play_enter_anim()
  local extra_data = self:get_extra_data()
  local sub_view_type = extra_data.sub_view_type
  if sub_view_type == social_module.open_sub_view_type.chat then
    self:enter_anim_call_back()
    return
  end
  base.play_enter_anim(self)
end

function M:check_open_sub_view_type()
  local extra_data = self:get_extra_data()
  local uid = extra_data.uid or star_friend_social_module.cur_friend_uid or 0
  if extra_data.sub_view_type == social_module.open_sub_view_type.chat then
    if not chat_module:is_personal_chat_message_enabled() then
      UIUtil.show_tips_by_text_id("HeGuiKaiGuan_LiaoTian_9")
      extra_data.sub_view_type = social_module.open_sub_view_type.none
    elseif not chat_module:is_friend_chat_message_enabled(uid) then
      UIUtil.show_tips_by_text_id("HeGuiKaiGuan_LiaoTian_3")
      extra_data.sub_view_type = social_module.open_sub_view_type.none
    end
  end
end

function M:_resolve_bestie_entry_uid(extra_data)
  local uid = tonumber(extra_data.uid)
  if uid == nil or uid <= 0 then
    uid = tonumber(star_friend_social_module.cur_friend_uid)
  end
  if uid == nil or uid <= 0 or social_module:get_friend_info_by_uid(uid) == nil then
    return nil
  end
  return uid
end

function M:on_enable()
  self:check_open_sub_view_type()
  base.on_enable(self)
  self._is_closing = false
  if self._disable_by_open_bestie then
    return
  end
  self:_init_scene_data()
  CsSocialModuleUtil.ClearFriendTipsInfoQueue()
  local extra_data = self:get_extra_data()
  self:_refresh_red_point_friend_request()
  self:_refresh_red_point_friend_chat()
  local view_type = extra_data.view_type
  local sub_view_type = extra_data.sub_view_type
  local select_uid = extra_data.uid
  if sub_view_type == social_module.open_sub_view_type.bestie_space then
    select_uid = self:_resolve_bestie_entry_uid(extra_data)
    if select_uid then
      star_friend_social_module.target_uid = select_uid
    else
      Logger.LogWarning("[StarFriendSocialPage] 挚友空间入口 uid 无效，降级到普通好友页")
      star_friend_social_module.target_uid = -1
      sub_view_type = social_module.open_sub_view_type.none
      extra_data.sub_view_type = social_module.open_sub_view_type.none
    end
  end
  if #social_module:get_friend_info_tbl() < 1 then
    view_type = social_module.open_view_type.passerby
  elseif view_type == social_module.open_view_type.none then
    view_type = social_module:get_cur_friend_page_tog()
  end
  if view_type == social_module.open_view_type.passerby then
    self._cur_tog_type = tog_type.none
    social_module:set_select_uid(select_uid or 0)
    if self._tog_passerby_friend.isOn then
      self:_on_tog_passerby_friend_click(true)
    else
      self._tog_passerby_friend.isOn = true
    end
  else
    if #social_module:get_friend_info_tbl() < 1 then
      star_friend_social_module:init_friend_info_scene()
    end
    self._is_open_chat = sub_view_type == social_module.open_sub_view_type.chat
    self._cur_tog_type = tog_type.none
    if self._tog_friend.isOn then
      self:_on_tog_friend_click(true)
    else
      self._tog_friend.isOn = true
    end
    self._is_open_chat = false
  end
  if sub_view_type == social_module.open_sub_view_type.friend_request then
    self:_on_btn_friend_request_click()
  end
  if select_uid then
    self:_select_friend_by_id(select_uid)
  end
  if sub_view_type == social_module.open_sub_view_type.bestie_space and social_module:try_block_bestie_with_tip() then
    sub_view_type = social_module.open_sub_view_type.none
    extra_data.sub_view_type = social_module.open_sub_view_type.none
  end
  if sub_view_type == social_module.open_sub_view_type.bestie_space then
    if self._mainpanel then
      self._mainpanel.alpha = 0
      UIUtil.set_active(self._mainpanel, false)
    end
    if self._friend_option_panel then
      self._friend_option_panel:hide()
    end
    self._is_waiting_bestie_orbit = true
    star_friend_social_module:wait_moonlets_orbit_ready(select_uid, function(ready)
      if not self._is_waiting_bestie_orbit then
        return
      end
      if self._is_closing then
        self:_cancel_bestie_orbit_wait(true)
        return
      end
      if not ready then
        Logger.LogWarning("[StarFriendSocialPage] wait_moonlets_orbit_ready 超时，取消进入挚友空间 uid=" .. tostring(select_uid))
        self:_cancel_bestie_orbit_wait(true)
        return
      end
      if not self:enter_bestie_main_panel(select_uid) then
        self:_cancel_bestie_orbit_wait(true)
        return
      end
      self._is_waiting_bestie_orbit = false
    end)
    extra_data.sub_view_type = social_module.open_sub_view_type.none
  end
  star_friend_social_module._entering_with_transition = false
  CsCoroutineManagerUtil.Invoke(MOONLET_QUEUE_DRIVE_DELAY, function()
    if self._is_closing then
      return
    end
    if UIIdleDetectManagerIns then
      UIIdleDetectManagerIns:try_show_moonlet()
    end
  end)
end

function M:_restore_friend_panel_after_bestie_wait()
  if self._mainpanel then
    self._mainpanel.alpha = 1
    UIUtil.set_active(self._mainpanel, true)
  end
  if self._friend_option_panel then
    self._friend_option_panel:show()
  end
end

function M:_cancel_bestie_orbit_wait(restore_friend_panel)
  star_friend_social_module:cancel_wait_moonlets_orbit_ready()
  local was_waiting = self._is_waiting_bestie_orbit
  self._is_waiting_bestie_orbit = false
  if restore_friend_panel and was_waiting then
    self:_restore_friend_panel_after_bestie_wait()
  end
end

function M:on_level_destroy()
  self:_force_exit_bestie_view(false)
end

function M:on_disable()
  self:_cancel_bestie_orbit_wait(true)
  if self._disable_by_open_bestie then
    return
  end
  base.on_disable(self)
  if not star_friend_social_module.is_far then
    star_friend_social_module.is_far = true
    star_friend_social_module:ste_info_star_distance(true, true)
  end
  star_friend_social_module:exit_star_friend_info_page(true)
  EventCenter.Broadcast(EventID.Performance.LuaOpenPlayerSocialPageEnd, nil)
  star_friend_social_module:exit_star_moment_camera()
  CsGameplayUtilitiesCameraUtil.PopState("PasserBy")
  star_friend_social_module:exit_star_friend_info_camera()
  star_friend_social_module:clear_info_moonlets_orbit()
  self:_clear_friend_weather()
  CsSocialModuleUtil.SetAllPasserbyFriendRed()
end

function M:on_destroy()
  self:_cancel_bestie_orbit_wait(true)
  self._disable_by_open_bestie = false
  self._bestie_viewing_uid = nil
  self._bestie_space_open = false
  self._is_bestie_space_panel_ready = false
  self:_clear_friend_weather()
  base.on_destroy(self)
end

function M:_clear_friend_weather()
  CsGameplayUtilitiesWeatherUtil.ClearUIWeather()
  star_friend_social_module:clear_friend_weather_cache()
end

function M:_apply_clear_weather_all_day()
  local clear_type = CS.Proto.WeatherBasicType.Clear
  local list = CS.System.Collections.Generic.List(CS.System.Int32)()
  for _ = 1, 24 do
    list:Add(clear_type)
  end
  CsGameplayUtilitiesWeatherUtil.ApplyUIWeatherFromHourlyBasicTypes(list)
end

function M:_apply_friend_weather(uid)
  uid = tonumber(uid) or 0
  if uid <= 0 then
    self:_apply_clear_weather_all_day()
    return
  end
  local hourly = star_friend_social_module:get_friend_hourly_basic_types(uid)
  if hourly == nil or #hourly == 0 then
    self:_apply_clear_weather_all_day()
    return
  end
  local list = CS.System.Collections.Generic.List(CS.System.Int32)()
  for i = 1, #hourly do
    list:Add(hourly[i])
  end
  CsGameplayUtilitiesWeatherUtil.ApplyUIWeatherFromHourlyBasicTypes(list)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if not self._is_play_loop then
    return
  end
  if self._current_atl_index == nil then
    self._current_atl_index = 1
    self._atl_timer = 0
    self._current_duration = 0
  end
  self._atl_timer = self._atl_timer + deltaTime
  if self._atl_timer >= self._current_duration then
    local cfg = star_friend_social_module.group_atl_cfg[self._current_atl_index]
    local duration = cfg.looplimit
    local atl_name = star_friend_social_module.action_cfgs[cfg.actionid].friendactiontag
    CsSocialModuleUtil.SetPerformPlayerATLByName(star_friend_social_module._player_entity_guid, atl_name)
    self._current_duration = duration
    self._atl_timer = 0
    self._current_atl_index = self._current_atl_index + 1
    if self._current_atl_index > #star_friend_social_module.group_atl_cfg then
      self._current_atl_index = 1
    end
  end
end

function M:reset_atl_loop()
  self._current_atl_index = 1
  self._atl_timer = 0
  self._current_duration = 0
  if self._is_play_loop then
    local cfg = star_friend_social_module.group_atl_cfg[self._current_atl_index]
    local duration = cfg.looplimit
    local atl_name = star_friend_social_module.action_cfgs[cfg.actionid].friendactiontag
    CsSocialModuleUtil.SetPerformPlayerATLByName(star_friend_social_module._player_entity_guid, atl_name)
    self._current_duration = duration
  end
end

function M:_refresh_bestie_space_after_moment_sync(friend_data, moment_list)
  if not self._bestie_space_open then
    return
  end
  local selected_moment_guid = self._bestie_space_selected_moment_guid
  local previous_index = self._bestie_space_select_key or 1
  if self._is_bestie_space_panel_ready and self._bestie_space_panel then
    local selected_moment = self._bestie_space_panel._cur_moment_data
    selected_moment_guid = selected_moment and selected_moment.MomentGuid or selected_moment_guid
    previous_index = self._bestie_space_panel._cur_index or previous_index
  end
  local select_key = find_moment_index_by_guid(moment_list, selected_moment_guid)
  if select_key == nil and 0 < #moment_list then
    select_key = math.min(math.max(previous_index, 1), #moment_list)
  end
  self._bestie_space_select_key = select_key
  self._bestie_space_selected_moment_guid = select_key and moment_list[select_key].MomentGuid or nil
  if self._is_bestie_space_panel_ready and self._bestie_space_panel then
    self._bestie_space_panel:refresh_view(friend_data, moment_list, select_key)
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaRestartPlayLoopATL, function(is_play_loop)
    self._is_play_loop = is_play_loop
    self:reset_atl_loop()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_friend_infos_update, function()
    local viewing_uid = self:_get_bestie_viewing_uid()
    if self._disable_by_open_bestie and (not viewing_uid or not social_module:is_friend(viewing_uid)) then
      self:_force_exit_bestie_view(true)
      return
    end
    if self._cur_tog_type == tog_type.friend and self._cur_panel then
      if self:_is_active_chat_panel() then
        self._friend_chat_panel:refresh_list_view()
      else
        self._cur_panel:refresh_list_view()
      end
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.on_friend_request_infos_update, function()
    if self._cur_tog_type == tog_type.friend then
      self._cur_panel:on_friend_request_infos_update()
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.on_friend_connect, function(add_uid)
    social_module:open_friend_connect_info(add_uid, true)
  end)
  self:add_lua_listener(lua_event_module.event_type.open_chat_panel, function(chat_uid)
    if not social_module:is_friend(chat_uid) then
      return
    end
    if not chat_module:is_personal_chat_message_enabled() then
      UIUtil.show_tips_by_text_id("HeGuiKaiGuan_LiaoTian_9")
      return
    end
    if not chat_module:is_friend_chat_message_enabled(chat_uid) then
      UIUtil.show_tips_by_text_id("HeGuiKaiGuan_LiaoTian_3")
      return
    end
    self._is_open_chat = true
    self._cur_tog_type = tog_type.none
    star_friend_social_module.is_far = false
    star_friend_social_module:set_cur_friend_uid(chat_uid)
    star_friend_social_module:request_friend_weather(chat_uid)
    star_friend_social_module:load_friend_star(chat_uid)
    if self._tog_friend.isOn then
      self:_on_tog_friend_click(true)
    else
      self._tog_friend.isOn = true
    end
    self._is_open_chat = false
  end)
  self:add_lua_listener(lua_event_module.event_type.on_add_passerby_request, function()
    self:_refresh_red_point_friend_request()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_passerby_request_change_or_remove, function()
    self:_refresh_red_point_friend_request()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_friend_request_infos_update, function()
    self:_refresh_red_point_friend_request()
  end)
  self:add_lua_listener(lua_event_module.event_type.refresh_chat_red_state, function()
    self:_refresh_red_point_friend_chat()
  end)
  self:add_lua_listener(lua_event_module.event_type.on_star_friend_weather_update, function(uid)
    if self._is_closing then
      return
    end
    self:_apply_friend_weather(uid)
  end)
  self:add_lua_listener(lua_event_module.event_type.friend_bestie_all_moment_rsp, function(uid)
    if not (not self._is_closing and self._disable_by_open_bestie) or self._bestie_viewing_uid ~= uid then
      return
    end
    local friend_data = social_module:get_friend_info_by_uid(uid)
    if not friend_data then
      self:_force_exit_bestie_view(true)
      return
    end
    local selected_moment_guid = self._bestie_space_selected_moment_guid
    if self._bestie_space_open and self._is_bestie_space_panel_ready and self._bestie_space_panel then
      local selected_moment = self._bestie_space_panel._cur_moment_data
      selected_moment_guid = selected_moment and selected_moment.MomentGuid or selected_moment_guid
    end
    local page_index = star_friend_social_module:get_moment_sphere_page_index(uid)
    local moment_list = star_friend_social_module:rebuild_moment_sphere_pages(uid, page_index, selected_moment_guid)
    if moment_list then
      if self._bestie_main_panel then
        self._bestie_main_panel:refresh_page_view()
      end
      self:_refresh_bestie_space_after_moment_sync(friend_data, moment_list)
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_on_btn_background()
  local select_entity = CsUIUtil.GetCurPointerNewEntity()
  if is_null(select_entity) then
    if not star_friend_social_module.is_far and not star_friend_social_module.is_chat_panel_open then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        star_friend_social_module.is_far = true
        star_friend_social_module:ste_info_star_distance(star_friend_module.is_far, false)
      end)
    end
    return
  end
  if select_entity:IsAvatar() and star_friend_social_module.is_far then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      star_friend_social_module.is_far = false
      star_friend_social_module:ste_info_star_distance(star_friend_social_module.is_far, false)
    end)
  elseif not select_entity:IsAvatar() and not star_friend_social_module.is_far and not star_friend_social_module.is_chat_panel_open then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      star_friend_social_module.is_far = true
      star_friend_social_module:ste_info_star_distance(star_friend_social_module.is_far, false)
    end)
  end
end

function M:_on_drag(delta)
  if star_friend_social_module.is_far then
    star_friend_social_module:rotate_planet(-(delta * planet_rotate_speed))
  end
end

function M:on_before_close()
  base.on_before_close(self)
  self._is_closing = true
  self:_cancel_bestie_orbit_wait(false)
  self:_force_exit_bestie_view(false)
  self._cur_tog_type = tog_type.none
  if self:_is_active_chat_panel() then
    self:_hide_chat_panel()
  end
  if self._cur_panel then
    self._cur_panel:hide()
    self._cur_panel:stop_playing_anim()
  end
  CsSocialModuleUtil.ClearFriendTipsInfoQueue()
  self:_clear_friend_weather()
end

function M:close_self()
  if self._is_closing then
    return
  end
  self._is_closing = true
  self:_cancel_bestie_orbit_wait(true)
  base.close_self(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self._scroll_drag:SetDragCallback(pack(self, M._on_drag), nil, nil)
  self:bind_callback(self._btn_friend_request, pack(self, M._on_btn_friend_request_click))
  self:bind_callback(self._tog_passerby_friend, pack(self, M._on_tog_passerby_friend_click))
  self:bind_callback(self._tog_friend, pack(self, M._on_tog_friend_click))
  self:bind_callback(self._btn_background, pack(self, M._on_btn_background))
end

function M:_on_btn_friend_request_click()
  social_module:open_friend_request_dialog()
end

function M:_on_tog_passerby_friend_click(is_on)
  if is_on then
    if self._cur_tog_type == tog_type.passerby_friend then
      return
    end
    self._ui_animator_helper:SetTriggerWithCallback("trans_1")
    CsCoroutineManagerUtil.Invoke(TOD_SWITCH_DELAY, function()
      if self._is_closing or is_null(self._ui_state_group_tod) then
        return
      end
      self._ui_state_group_tod:SetState(0)
    end)
    star_friend_social_module:clear_info_moonlets_orbit()
    star_friend_social_module:clear_friend_info_scene()
    star_friend_social_module:exit_star_friend_info_camera()
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("PasserBy", self._passerby_follow_target, self._passerby_look_target)
    self:_change_type(tog_type.passerby_friend, self._passerby_friend_panel)
  end
end

function M:_on_tog_friend_click(is_on)
  if is_on then
    if self._cur_tog_type == tog_type.friend then
      return
    end
    self._ui_animator_helper:SetTriggerWithCallback("trans_2")
    CsCoroutineManagerUtil.Invoke(TOD_SWITCH_DELAY, function()
      if self._is_closing or is_null(self._ui_state_group_tod) then
        return
      end
      self._ui_state_group_tod:SetState(1)
    end)
    self:_change_type(tog_type.friend, self._friend_option_panel)
  end
end

function M:_change_type(new_tog_type, new_panel)
  self._cur_tog_type = new_tog_type
  social_module:set_cur_friend_page_tog(new_tog_type)
  if self._cur_panel ~= new_panel and not is_null(self._cur_panel) then
    self:play_anim("anim_starfriendsocialpage_chat_trans")
    self._cur_panel:hide()
  end
  if self:_is_active_chat_panel() then
    self:_hide_chat_panel()
    self:play_anim("anim_starfriendsocialpage_chat_out")
  end
  self._cur_panel = new_panel
  self._cur_panel:show(self._is_open_chat)
end

function M:show_friend_interact_panel(friend_data)
  friend_level_module:open_friend_interact_record(friend_data)
end

function M:refresh_list_view()
  if self:_is_active_chat_panel() then
    self:_refresh_chat_view()
  else
    self:_hide_chat_panel()
    self._friend_option_panel:show()
  end
end

function M:_refresh_chat_view()
  self._friend_option_panel:hide()
  self:play_anim("anim_starfriendsocialpage_chat_in")
  self:_open_chat_panel()
end

function M:chat_panel_to_ope_panel(chat_uid)
  if chat_uid ~= star_friend_social_module.cur_friend_uid then
    star_friend_social_module:set_cur_friend_uid(chat_uid)
  end
  self:play_anim("anim_starfriendsocialpage_chat_out")
  self:_hide_chat_panel()
  self._friend_option_panel:show()
end

function M:refresh_lucky_bag_up_icon(friend_data)
  local unlocked = spring_festival_gate_module:is_drop_rate_up_activity_unlocked() and spring_festival_gate_module:is_tracker_8010_pass()
  if not unlocked then
    UIUtil.set_active(self._trans_icon, false)
    return
  end
  UIUtil.set_active(self._trans_icon, true)
  local item_id = friend_data and tonumber(friend_data.daily_up_lucky_bag_id) or 0
  local has_data = 0 < item_id
  self._ui_state_online:SetState(has_data and 1 or 0)
  if not has_data or is_null(self._img_icon) then
    return
  end
  UIUtil.set_image(self._img_icon, item_module:get_item_icon(item_id), self:get_load_proxy())
end

function M:_refresh_red_point_friend_request()
  self._red_point_friend_request:ShowRedPoint(RedPointUtil:find_friend_request_red_point_state())
end

function M:_refresh_red_point_friend_chat()
  if is_null(self._red_point_friend_chat) then
    return
  end
  local red_type, red_num = RedPointUtil.friend_chat_red_point_state()
  if 0 < red_num then
    self._red_point_friend_chat:ShowNumRedPoint(red_num)
  else
    self._red_point_friend_chat:ShowRedPoint(red_type)
  end
end

function M:_open_chat_panel()
  if is_null(self._friend_chat_panel) then
    self._friend_chat_panel = self:add_panel_async("UI/Friend/StarFriendChatPanel", nil, self.trans)
  end
  self._friend_chat_panel:change_state(EUIState.Show)
end

function M:_hide_chat_panel()
  if is_null(self._friend_chat_panel) then
    return
  end
  self._friend_chat_panel:change_state(EUIState.Hide)
end

function M:_is_active_chat_panel()
  if is_null(self._friend_chat_panel) then
    return false
  end
  return self._friend_chat_panel.is_active
end

function M:_play_scene_map_anim(anim_type)
  if is_null(self._ui_animator_helper) then
    return
  end
  local anim_data = self._scene_map_anim_data and self._scene_map_anim_data[anim_type]
  if not anim_data or not string.is_valid(anim_data.anim_trigger) then
    return
  end
  self._ui_animator_helper:SetTriggerWithCallback(anim_data.anim_trigger)
end

function M:_enter_bestie_space(uid)
  local friend_data = social_module:get_friend_info_by_uid(uid)
  self:open_bestie_space(friend_data)
end

function M:enter_bestie_main_panel(uid)
  local friend_data = social_module:get_friend_info_by_uid(uid)
  if not friend_data then
    return false
  end
  if not star_friend_social_module:create_moment_sphere(uid) then
    Logger.LogWarning("[StarFriendSocialPage] 星环未初始化，取消进入挚友空间 uid=" .. tostring(uid))
    return false
  end
  self:_play_scene_map_anim(scene_map_anim_type.to_bestie)
  if self._mainpanel then
    self._mainpanel.alpha = 0
    UIUtil.set_active(self._mainpanel, false)
  end
  if self._friend_option_panel then
    self._friend_option_panel:hide()
  end
  star_friend_social_module:play_moment_explosion(uid)
  self:open_bestie_main_panel(friend_data)
  return true
end

function M:open_bestie_main_panel(friend_data)
  if not friend_data then
    return
  end
  self._bestie_viewing_uid = friend_data.uid
  self._disable_by_open_bestie = true
  if self._bestie_main_panel ~= nil then
    self._bestie_main_panel:change_state(EUIState.Show)
    self._bestie_main_panel:refresh_view(friend_data)
    return
  end
  self._bestie_main_panel = self:add_panel_async(bestie_main_panel_cls, nil, self.trans, function(panel)
    if self._is_closing or self._bestie_viewing_uid ~= friend_data.uid or not self._disable_by_open_bestie then
      return
    end
    local latest_friend_data = social_module:get_friend_info_by_uid(friend_data.uid)
    if latest_friend_data then
      panel:refresh_view(latest_friend_data)
    end
  end)
  self._bestie_main_panel:change_state(EUIState.Show)
end

function M:open_bestie_space(friend_data, select_key)
  if not friend_data or not social_module:is_friend(friend_data.uid) then
    return
  end
  if social_module:try_block_bestie_with_tip() then
    return
  end
  self._bestie_space_open = true
  local page_moment_list = star_friend_social_module:get_moment_sphere_page_moments(friend_data.uid) or {}
  self._bestie_space_select_key = select_key or 0 < #page_moment_list and 1 or nil
  local selected_moment = self._bestie_space_select_key and page_moment_list[self._bestie_space_select_key] or nil
  self._bestie_space_selected_moment_guid = selected_moment and selected_moment.MomentGuid or nil
  if self._bestie_space_panel ~= nil then
    self._bestie_space_panel:change_state(EUIState.Show)
    if self._is_bestie_space_panel_ready then
      self._bestie_space_panel:refresh_view(friend_data, page_moment_list, self._bestie_space_select_key)
    end
    return
  end
  self._is_bestie_space_panel_ready = false
  self._bestie_space_panel = self:add_panel_async(bestie_space_panel_cls, nil, self.trans, function(panel)
    self._is_bestie_space_panel_ready = true
    if not (not self._is_closing and self._bestie_space_open) or self._bestie_viewing_uid ~= friend_data.uid then
      return
    end
    local latest_friend_data = social_module:get_friend_info_by_uid(friend_data.uid)
    local latest_moment_list = star_friend_social_module:get_moment_sphere_page_moments(friend_data.uid) or {}
    if latest_friend_data then
      self:_refresh_bestie_space_after_moment_sync(latest_friend_data, latest_moment_list)
    end
  end)
  self._bestie_space_panel:change_state(EUIState.Show)
end

function M:_select_friend_by_id(uid)
end

function M:on_close_bestie_space_main(uid)
  self:_play_scene_map_anim(scene_map_anim_type.to_friend)
  if self._mainpanel then
    self._mainpanel.alpha = 1
    UIUtil.set_active(self._mainpanel, true)
  end
  if self._friend_option_panel then
    self._friend_option_panel:show()
  end
  star_friend_social_module:rewind_moment_explosion(uid, function(result)
    if result then
      CsAlbumManagerUtil.ClearAllMomentPhoto()
    end
  end)
  self._disable_by_open_bestie = false
  self._bestie_viewing_uid = nil
end

function M:on_close_bestie_space()
  if self._bestie_space_panel then
    self._bestie_space_panel:change_state(EUIState.Hide)
  end
  self._bestie_space_open = false
  self._bestie_space_selected_moment_guid = nil
  self._bestie_space_select_key = nil
  if self._bestie_main_panel then
    self._bestie_main_panel:refresh_page_view()
  end
end

function M:check_bestie_space_state()
  return self._bestie_space_open
end

function M:_get_bestie_viewing_uid()
  return self._bestie_viewing_uid
end

function M:_force_exit_bestie_view(restore_friend_panel)
  local viewing_uid = self._bestie_viewing_uid
  local was_in_bestie = self._disable_by_open_bestie
  if not was_in_bestie and not self._bestie_space_open then
    return
  end
  self._disable_by_open_bestie = false
  self:on_close_bestie_space()
  if not was_in_bestie then
    self._bestie_viewing_uid = nil
    return
  end
  if restore_friend_panel then
    self:_play_scene_map_anim(scene_map_anim_type.to_friend)
  end
  star_friend_social_module:exit_star_moment_camera()
  if self._bestie_main_panel then
    self._bestie_main_panel:close_bestie_space_main()
    self._bestie_main_panel:change_state(EUIState.Hide)
  elseif viewing_uid then
    star_friend_social_module:force_clear_moment_sphere(viewing_uid)
  end
  if self._mainpanel then
    self._mainpanel.alpha = 1
    UIUtil.set_active(self._mainpanel, true)
  end
  if self._friend_option_panel then
    self._friend_option_panel:show()
  end
  self._bestie_viewing_uid = nil
end

function M:_init_scene_data()
  local ctrl_comp = UIUtil.find_cmpt(self.ui_scene_obj, nil, typeof(CS.GameModules.CompanionStar.CompanionStarCtrl))
  self._passerby_follow_target = UIUtil.find_trans(self.ui_scene_obj, "PasserbyFollowTarget")
  self._passerby_look_target = UIUtil.find_trans(self.ui_scene_obj, "PasserbyLookTarget")
  self._ui_animator_helper = UIUtil.find_cmpt(self.ui_scene_obj, nil, typeof(UIAnimatorHelper))
  self._ui_state_group_tod = UIUtil.find_cmpt(self.ui_scene_obj, "state_group_tod", typeof(UIStateChangeGroup))
  star_friend_social_module:_init_friend_attributes(ctrl_comp)
  self._passerby_friend_panel:init_scene_cmp(self.ui_scene_obj)
end

return M
