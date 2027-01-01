scene_ui_manager = scene_ui_manager or {}
scene_ui_manager._events_registered = scene_ui_manager._events_registered or false
local SCENE_OPEN_TIMEOUT = 3
local bubble_hint_scene_types = {
  scene_ui_manager.SceneType.BubbleHint,
  scene_ui_manager.SceneType.PerformanceBubbleHint
}

local function snapshot_bubble_texts(texts)
  local result = {}
  local text_list = list_to_table(texts) or {}
  for _, text in ipairs(text_list) do
    table.insert(result, text)
  end
  return result
end

local function snapshot_bubble_text_durations(text_durations)
  local result = {}
  local text_duration_list = list_to_table(text_durations) or {}
  for _, text_duration in ipairs(text_duration_list) do
    table.insert(result, {
      textId = text_duration.textId,
      text = text_duration.text,
      duration = text_duration.duration
    })
  end
  return result
end

local function snapshot_bubble_data(data)
  if is_null(data) then
    return nil
  end
  return {
    onReact = data.onReact,
    onFinish = data.onFinish,
    getPosFunc = data.getPosFunc,
    texts = snapshot_bubble_texts(data.texts),
    text1 = data.text1,
    text2 = data.text2,
    duration = data.duration,
    guid = data.guid,
    height = data.height,
    bubbleType = data.bubbleType,
    distance = data.distance,
    isImportant = data.isImportant,
    bubbleStyle = data.bubbleStyle,
    bubbleSceneType = data.bubbleSceneType,
    textsMapDuration = snapshot_bubble_text_durations(data.textsMapDuration),
    useMultiLangDuration = data.useMultiLangDuration
  }
end

local function remove_bubble_from_scene(scene, guid)
  if scene == nil or scene._remove_bubble_hint_item == nil then
    return
  end
  if guid then
    scene:_remove_bubble_hint_item(guid)
    scene._tbl_cur_show_bubble_hint_item[guid] = nil
  else
    scene:_remove_all_bubble_item()
  end
end

local function get_pending_list(scene_type)
  return scene_ui_manager._pending_callbacks and scene_ui_manager._pending_callbacks[scene_type]
end

local function has_opening_request(scene_type)
  return scene_ui_manager._opening_scenes and scene_ui_manager._opening_scenes[scene_type] ~= nil
end

local function is_opening_in_flight(scene_type)
  local open_time = scene_ui_manager._opening_scenes and scene_ui_manager._opening_scenes[scene_type]
  return type(open_time) == "number" and os.time() - open_time < SCENE_OPEN_TIMEOUT
end

local function get_dispatching_list(scene_type)
  local list = get_pending_list(scene_type)
  if list and list.dispatch_at then
    return list
  end
end

local function flush_pending_callbacks(scene_type, scene)
  local list = get_pending_list(scene_type)
  if not list then
    return
  end
  list.is_flushing = true
  local errors
  while 0 < #list and get_pending_list(scene_type) == list do
    local ok, err = xpcall(table.remove(list, 1), debug.traceback, scene)
    if not ok then
      errors = errors or {}
      table.insert(errors, tostring(err))
    end
  end
  list.is_flushing = nil
  if get_pending_list(scene_type) == list then
    scene_ui_manager._pending_callbacks[scene_type] = nil
  end
  if errors then
    Logger.LogError("[SceneUI] pending callback error, scene_type=" .. tostring(scene_type) .. "\n" .. table.concat(errors, "\n"))
  end
end

local function ensure_scene_and_call(scene_type, callback)
  local scene = scene_ui_manager:get_opened_scene(scene_type)
  if scene and has_opening_request(scene_type) then
    if is_opening_in_flight(scene_type) then
      if callback then
        scene_ui_manager._pending_callbacks = scene_ui_manager._pending_callbacks or {}
        scene_ui_manager._pending_callbacks[scene_type] = scene_ui_manager._pending_callbacks[scene_type] or {}
        table.insert(scene_ui_manager._pending_callbacks[scene_type], callback)
      end
      return
    end
    Logger.LogWarning("[SceneUI] stale opened scene on open timeout, scene_type=" .. tostring(scene_type))
    scene_ui_manager._opened_scenes[scene_type] = nil
    scene = nil
  end
  if scene then
    if scene._state_machine and scene._state_machine._cur_state == EUIState.Ready and scene._state_machine._cur_state_ready then
      local config = UIManagerInstance._current_scene_layer_config
      if not (config and scene.config) or config[scene.config.prefab_path] then
        scene:change_state(EUIState.Show)
      end
    end
    local dispatching_list = get_dispatching_list(scene_type)
    if dispatching_list then
      if dispatching_list.is_flushing or os.time() - dispatching_list.dispatch_at < SCENE_OPEN_TIMEOUT then
        if callback then
          table.insert(dispatching_list, callback)
        end
        return
      end
      Logger.LogWarning("[SceneUI] pending dispatch TIMEOUT, flush now, scene_type=" .. tostring(scene_type))
      flush_pending_callbacks(scene_type, scene)
    end
    if callback then
      callback(scene)
    end
    return
  end
  if scene_ui_manager._opening_scenes and scene_ui_manager._opening_scenes[scene_type] then
    local open_time = scene_ui_manager._opening_scenes[scene_type]
    local elapsed = type(open_time) == "number" and os.time() - open_time or -1
    local is_timeout = type(open_time) ~= "number" or elapsed >= SCENE_OPEN_TIMEOUT
    if not is_timeout then
      if callback then
        scene_ui_manager._pending_callbacks = scene_ui_manager._pending_callbacks or {}
        scene_ui_manager._pending_callbacks[scene_type] = scene_ui_manager._pending_callbacks[scene_type] or {}
        table.insert(scene_ui_manager._pending_callbacks[scene_type], callback)
      end
      return
    end
    Logger.LogWarning("[SceneUI] ensure_scene_and_call TIMEOUT, scene_type=" .. tostring(scene_type) .. ", elapsed=" .. tostring(elapsed) .. "s")
    scene_ui_manager._opening_scenes[scene_type] = nil
  end
  scene_ui_manager._opening_scenes = scene_ui_manager._opening_scenes or {}
  scene_ui_manager._opening_scenes[scene_type] = os.time()
  scene_ui_manager._opening_scene_generations = scene_ui_manager._opening_scene_generations or {}
  local opening_generation = (scene_ui_manager._opening_scene_generations[scene_type] or 0) + 1
  scene_ui_manager._opening_scene_generations[scene_type] = opening_generation
  scene_ui_manager._pending_callbacks = scene_ui_manager._pending_callbacks or {}
  local pending_list = scene_ui_manager._pending_callbacks[scene_type]
  if pending_list == nil or pending_list.dispatch_at then
    pending_list = {}
    scene_ui_manager._pending_callbacks[scene_type] = pending_list
  end
  if callback then
    table.insert(pending_list, callback)
  end
  local ret, is_queued = scene_ui_manager:open_scene(scene_type, nil, function()
    if scene_ui_manager._opening_scene_generations[scene_type] ~= opening_generation then
      Logger.LogWarning("[SceneUI] ignore stale open callback, scene_type=" .. tostring(scene_type))
      return
    end
    scene_ui_manager._opening_scenes[scene_type] = nil
    local opened_scene = scene_ui_manager:get_opened_scene(scene_type)
    local dispatch_list = get_pending_list(scene_type)
    if not opened_scene then
      if dispatch_list then
        scene_ui_manager._pending_callbacks[scene_type] = nil
      end
      return
    end
    if not dispatch_list then
      return
    end
    dispatch_list.dispatch_at = os.time()
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if get_pending_list(scene_type) ~= dispatch_list then
        return
      end
      if scene_ui_manager:get_opened_scene(scene_type) ~= opened_scene then
        scene_ui_manager._pending_callbacks[scene_type] = nil
        return
      end
      flush_pending_callbacks(scene_type, opened_scene)
    end, false)
  end)
  if not ret and not is_queued then
    Logger.LogWarning("[SceneUI] ensure_scene_and_call FAILED (ret=nil), scene_type=" .. tostring(scene_type))
    scene_ui_manager._opening_scenes[scene_type] = nil
    if scene_ui_manager._pending_callbacks then
      scene_ui_manager._pending_callbacks[scene_type] = nil
    end
  end
end

local function remove_bubble_from_scene_type(scene_type, guid)
  local scene = scene_ui_manager:get_opened_scene(scene_type)
  if scene ~= nil and not get_dispatching_list(scene_type) and not has_opening_request(scene_type) then
    remove_bubble_from_scene(scene, guid)
  elseif scene ~= nil or scene_ui_manager._opening_scenes and scene_ui_manager._opening_scenes[scene_type] then
    ensure_scene_and_call(scene_type, function(opened_scene)
      remove_bubble_from_scene(opened_scene, guid)
    end)
  end
end

function scene_ui_manager:register_global_events()
  if self._events_registered then
    Logger.Log("[scene_ui_manager] register_global_events - 已注册，跳过重复注册")
    return
  end
  Logger.Log("[scene_ui_manager] register_global_events - 开始注册全局事件")
  EventCenter.LuaAddListener(EventID.LuaOpenBubblePage, self._on_lua_open_bubble_page)
  EventCenter.LuaAddListener(EventID.LuaRemoveBubblePage, self._on_lua_remove_bubble_page)
  EventCenter.LuaAddListener(EventID.LuaStartCooking, self._on_lua_start_cooking)
  EventCenter.LuaAddListener(EventID.LuaNpcCountDown, self._on_lua_npc_count_down)
  EventCenter.LuaAddListener(EventID.LuaEndCooking, self._on_lua_end_cooking)
  EventCenter.LuaAddListener(EventID.AddFunctionBuildingHint, self._on_add_function_building_hint)
  EventCenter.LuaAddListener(EventID.RemoveFunctionBuildingHint, self._on_remove_function_building_hint)
  EventCenter.LuaAddListener(EventID.AddBuildingPlaqueHint, self._on_add_building_plaque_hint)
  EventCenter.LuaAddListener(EventID.RemoveBuildingPlaqueHint, self._on_remove_building_plaque_hint)
  EventCenter.LuaAddListener(EventID.UpdateTrackingInfo, self._on_update_tracking_info)
  EventCenter.LuaAddListener(EventID.RefreshBlurryTracking, self._on_refresh_blurry_tracking)
  EventCenter.LuaAddListener(EventID.LuaShowEntityTips, self._on_show_entity_tips)
  EventCenter.LuaAddListener(EventID.LuaHideEntityTips, self._on_hide_entity_tips)
  EventCenter.LuaAddListener(EventID.LuaSendEmoji, self._on_send_emoji)
  EventCenter.LuaAddListener(EventID.PlayerNumChange, self._on_player_num_change)
  EventCenter.LuaAddListener(EventID.LuaCloseEmoji, self._on_close_emoji)
  EventCenter.LuaAddListener(EventID.CameraControl.OnPhotoModeChanged, self._on_photo_mode_changed)
  EventCenter.LuaAddListener(EventID.LuaInCutsceneBubbleShow, self._on_in_cutscene_bubble_show)
  EventCenter.LuaAddListener(EventID.LuaInCutsceneBubbleRemove, self._on_in_cutscene_bubble_remove)
  EventCenter.LuaAddListener(EventID.LuaShowFortuneWheelBubbleOverHint, self._on_show_fortune_wheel_bubble_over_hint)
  EventCenter.LuaAddListener(EventID.LuaShowFortuneWheelBubbleFundingHint, self._on_show_fortune_wheel_bubble_funding_hint)
  EventCenter.LuaAddListener(EventID.OnFortuneWheelRewardChange, self._on_fortune_wheel_reward_change)
  EventCenter.LuaAddListener(EventID.EntityLockStateChanged, self._on_entity_lock_state_changed)
  lua_event_module:add_listener(lua_event_module.event_type.show_favor_increase_effect, self._on_show_favor_increase_effect)
  EventCenter.LuaAddListener(EventID.LuaShowPlayerOrNpcHint, self._on_show_player_or_npc_hint)
  EventCenter.LuaAddListener(EventID.LuaHidePlayerOrNpcHint, self._on_hide_player_or_npc_hint)
  EventCenter.LuaAddListener(EventID.LuaSetLoadingState, self._on_set_loading_state)
  EventCenter.LuaAddListener(EventID.LuaCompanionValueUpdate, self._on_companion_value_update)
  EventCenter.LuaAddListener(EventID.OnPlayerSyncDataNotify, self._on_player_sync_data_notify)
  EventCenter.LuaAddListener(EventID.OnFriendDataChange, self._on_friend_data_change)
  EventCenter.LuaAddListener(EventID.OnPasserByChangeNotify, self._on_passer_by_change_notify)
  lua_event_module:add_listener(lua_event_module.event_type.update_name_hint_arrow, self._on_update_name_hint_arrow)
  lua_event_module:add_listener(lua_event_module.event_type.on_player_ability_change, self._on_player_ability_change)
  lua_event_module:add_listener(lua_event_module.event_type.change_name_hit_statue, self._on_change_name_hit_statue)
  lua_event_module:add_listener(lua_event_module.event_type.remove_arrow_hint_item, self._on_remove_arrow_hint_item)
  lua_event_module:add_listener(lua_event_module.event_type.change_name_succ, self._on_change_name_succ)
  EventCenter.LuaAddListener(EventID.LuaShowPlantPlotTip, self._on_show_plant_plot_tip)
  EventCenter.LuaAddListener(EventID.LuaHidePlantPlotTip, self._on_hide_plant_plot_tip)
  EventCenter.LuaAddListener(EventID.LuaUpdatePlantInfo, self._on_update_plant_info)
  EventCenter.LuaAddListener(EventID.LuaShowFertilizerBlendHint, self._on_show_fertilizer_blend_hint)
  EventCenter.LuaAddListener(EventID.LuaHideFertilizerBlendHint, self._on_hide_fertilizer_blend_hint)
  lua_event_module:add_listener(lua_event_module.event_type.on_public_chat_ntf, self._on_public_chat_ntf)
  lua_event_module:add_listener(lua_event_module.event_type.on_mitai_chat_bubble, self._on_mitai_chat_bubble)
  lua_event_module:add_listener(lua_event_module.event_type.on_cur_chat_input_state_hide, self._on_cur_chat_input_state_hide)
  EventCenter.LuaAddListener(EventID.NPCNumChange, self._on_npc_num_change)
  lua_event_module:add_listener(lua_event_module.event_type.set_hint_show_state, self._on_set_hint_show_state)
  EventCenter.LuaAddListener(EventID.LuaOpenLoadingScene, self._on_open_loading_scene)
  lua_event_module:add_listener(lua_event_module.event_type.add_pick_bubble, self._on_add_pick_bubble)
  lua_event_module:add_listener(lua_event_module.event_type.remove_pick_bubble, self._on_remove_pick_bubble)
  EventCenter.LuaAddListener(EventID.LuaSetOverheadHintShowState, self._on_set_overhead_hint_show_state)
  EventCenter.LuaAddListener(EventID.DineTogetherCookUrgentStirStateUpdate, self._on_dine_together_cook_urgent_stir_state_update)
  EventCenter.LuaAddListener(EventID.DineTogetherCookStirringStateUpdate, self._on_dine_together_cook_stirring_state_update)
  EventCenter.LuaAddListener(EventID.LuaStartCookAccelerate, self._on_start_cook_accelerate)
  EventCenter.LuaAddListener(EventID.LuaEndCookAccelerate, self._on_end_cook_accelerate)
  EventCenter.LuaAddListener(EventID.LuaOnConstructionSiteRequirementMatchRebuilt, self._on_construction_site_requirement_match_rebuilt)
  EventCenter.LuaAddListener(EventID.LuaOnFuncBuildingStateChange, self._on_func_building_state_change)
  EventCenter.LuaAddListener(EventID.OnTrainModuleDataUpdate, self._on_social_train_data_change)
  EventCenter.LuaAddListener(EventID.LuaShowKnockBubble, self._on_show_knock_bubble)
  EventCenter.LuaAddListener(EventID.LuaRemoveKnockBubble, self._on_remove_knock_bubble)
  EventCenter.LuaAddListener(EventID.LuaShowSmallTheaterBubble, self._on_show_small_theater_bubble)
  EventCenter.LuaAddListener(EventID.LuaRemoveSmallTheaterBubble, self._on_remove_small_theater_bubble)
  EventCenter.LuaAddListener(EventID.OnReactionDataAdded, self._on_reaction_data_added)
  EventCenter.LuaAddListener(EventID.OnReactionDataRemoved, self._on_reaction_data_removed)
  EventCenter.LuaAddListener(EventID.LuaShowStarSeaIslandTypeHint, self._on_show_star_sea_island_type_hint)
  EventCenter.LuaAddListener(EventID.LuaRemoveStarSeaIslandHint, self._on_remove_star_sea_island_hint)
  lua_event_module:add_listener(lua_event_module.event_type.on_sale_box_btn_show, self._on_sale_box_btn_show)
  lua_event_module:add_listener(lua_event_module.event_type.on_sale_box_btn_hide, self._on_sale_box_btn_hide)
  EventCenter.LuaAddListener(EventID.LuaOpenHostMessage, self._on_open_host_message)
  EventCenter.LuaAddListener(EventID.LuaRemoveHostMessage, self._on_remove_host_message)
  EventCenter.LuaAddListener(EventID.LuaMessageBoardLikeChange, self._on_message_board_like_change)
  EventCenter.LuaAddListener(EventID.LuaShowSharePhotoHint, self._on_show_share_photo_hint)
  EventCenter.LuaAddListener(EventID.LuaHideSharePhotoHint, self._on_hide_share_photo_hint)
  self._events_registered = true
  self:load_on_enable_scene()
  Logger.Log("[scene_ui_manager] register_global_events - 全局事件注册完成")
end

function scene_ui_manager:unregister_global_events()
  if not self._events_registered then
    return
  end
  EventCenter.LuaRemoveListener(EventID.LuaOpenBubblePage, self._on_lua_open_bubble_page)
  EventCenter.LuaRemoveListener(EventID.LuaRemoveBubblePage, self._on_lua_remove_bubble_page)
  EventCenter.LuaRemoveListener(EventID.LuaStartCooking, self._on_lua_start_cooking)
  EventCenter.LuaRemoveListener(EventID.LuaNpcCountDown, self._on_lua_npc_count_down)
  EventCenter.LuaRemoveListener(EventID.LuaEndCooking, self._on_lua_end_cooking)
  EventCenter.LuaRemoveListener(EventID.AddFunctionBuildingHint, self._on_add_function_building_hint)
  EventCenter.LuaRemoveListener(EventID.RemoveFunctionBuildingHint, self._on_remove_function_building_hint)
  EventCenter.LuaRemoveListener(EventID.AddBuildingPlaqueHint, self._on_add_building_plaque_hint)
  EventCenter.LuaRemoveListener(EventID.RemoveBuildingPlaqueHint, self._on_remove_building_plaque_hint)
  EventCenter.LuaRemoveListener(EventID.UpdateTrackingInfo, self._on_update_tracking_info)
  EventCenter.LuaRemoveListener(EventID.RefreshBlurryTracking, self._on_refresh_blurry_tracking)
  EventCenter.LuaRemoveListener(EventID.LuaShowEntityTips, self._on_show_entity_tips)
  EventCenter.LuaRemoveListener(EventID.LuaHideEntityTips, self._on_hide_entity_tips)
  EventCenter.LuaRemoveListener(EventID.LuaSendEmoji, self._on_send_emoji)
  EventCenter.LuaRemoveListener(EventID.PlayerNumChange, self._on_player_num_change)
  EventCenter.LuaRemoveListener(EventID.LuaCloseEmoji, self._on_close_emoji)
  EventCenter.LuaRemoveListener(EventID.CameraControl.OnPhotoModeChanged, self._on_photo_mode_changed)
  EventCenter.LuaRemoveListener(EventID.LuaInCutsceneBubbleShow, self._on_in_cutscene_bubble_show)
  EventCenter.LuaRemoveListener(EventID.LuaInCutsceneBubbleRemove, self._on_in_cutscene_bubble_remove)
  EventCenter.LuaRemoveListener(EventID.LuaShowFortuneWheelBubbleOverHint, self._on_show_fortune_wheel_bubble_over_hint)
  EventCenter.LuaRemoveListener(EventID.LuaShowFortuneWheelBubbleFundingHint, self._on_show_fortune_wheel_bubble_funding_hint)
  EventCenter.LuaRemoveListener(EventID.OnFortuneWheelRewardChange, self._on_fortune_wheel_reward_change)
  EventCenter.LuaRemoveListener(EventID.EntityLockStateChanged, self._on_entity_lock_state_changed)
  lua_event_module:remove_listener(lua_event_module.event_type.show_favor_increase_effect, self._on_show_favor_increase_effect)
  EventCenter.LuaRemoveListener(EventID.LuaShowPlayerOrNpcHint, self._on_show_player_or_npc_hint)
  EventCenter.LuaRemoveListener(EventID.LuaHidePlayerOrNpcHint, self._on_hide_player_or_npc_hint)
  EventCenter.LuaRemoveListener(EventID.LuaSetLoadingState, self._on_set_loading_state)
  EventCenter.LuaRemoveListener(EventID.LuaCompanionValueUpdate, self._on_companion_value_update)
  EventCenter.LuaRemoveListener(EventID.OnPlayerSyncDataNotify, self._on_player_sync_data_notify)
  EventCenter.LuaRemoveListener(EventID.OnFriendDataChange, self._on_friend_data_change)
  EventCenter.LuaRemoveListener(EventID.OnPasserByChangeNotify, self._on_passer_by_change_notify)
  lua_event_module:remove_listener(lua_event_module.event_type.update_name_hint_arrow, self._on_update_name_hint_arrow)
  lua_event_module:remove_listener(lua_event_module.event_type.on_player_ability_change, self._on_player_ability_change)
  lua_event_module:remove_listener(lua_event_module.event_type.change_name_hit_statue, self._on_change_name_hit_statue)
  lua_event_module:remove_listener(lua_event_module.event_type.remove_arrow_hint_item, self._on_remove_arrow_hint_item)
  lua_event_module:remove_listener(lua_event_module.event_type.change_name_succ, self._on_change_name_succ)
  EventCenter.LuaRemoveListener(EventID.LuaShowPlantPlotTip, self._on_show_plant_plot_tip)
  EventCenter.LuaRemoveListener(EventID.LuaHidePlantPlotTip, self._on_hide_plant_plot_tip)
  EventCenter.LuaRemoveListener(EventID.LuaUpdatePlantInfo, self._on_update_plant_info)
  lua_event_module:remove_listener(lua_event_module.event_type.on_public_chat_ntf, self._on_public_chat_ntf)
  lua_event_module:remove_listener(lua_event_module.event_type.on_mitai_chat_bubble, self._on_mitai_chat_bubble)
  lua_event_module:remove_listener(lua_event_module.event_type.on_cur_chat_input_state_hide, self._on_cur_chat_input_state_hide)
  EventCenter.LuaRemoveListener(EventID.NPCNumChange, self._on_npc_num_change)
  lua_event_module:remove_listener(lua_event_module.event_type.set_hint_show_state, self._on_set_hint_show_state)
  EventCenter.LuaRemoveListener(EventID.LuaOpenLoadingScene, self._on_open_loading_scene)
  lua_event_module:remove_listener(lua_event_module.event_type.add_pick_bubble, self._on_add_pick_bubble)
  lua_event_module:remove_listener(lua_event_module.event_type.remove_pick_bubble, self._on_remove_pick_bubble)
  EventCenter.LuaRemoveListener(EventID.LuaSetOverheadHintShowState, self._on_set_overhead_hint_show_state)
  EventCenter.LuaRemoveListener(EventID.DineTogetherCookUrgentStirStateUpdate, self._on_dine_together_cook_urgent_stir_state_update)
  EventCenter.LuaRemoveListener(EventID.DineTogetherCookStirringStateUpdate, self._on_dine_together_cook_stirring_state_update)
  EventCenter.LuaRemoveListener(EventID.LuaStartCookAccelerate, self._on_start_cook_accelerate)
  EventCenter.LuaRemoveListener(EventID.LuaEndCookAccelerate, self._on_end_cook_accelerate)
  EventCenter.LuaRemoveListener(EventID.LuaOnConstructionSiteRequirementMatchRebuilt, self._on_construction_site_requirement_match_rebuilt)
  EventCenter.LuaRemoveListener(EventID.LuaOnFuncBuildingStateChange, self._on_func_building_state_change)
  EventCenter.LuaRemoveListener(EventID.OnTrainModuleDataUpdate, self._on_social_train_data_change)
  EventCenter.LuaRemoveListener(EventID.LuaShowKnockBubble, self._on_show_knock_bubble)
  EventCenter.LuaRemoveListener(EventID.LuaRemoveKnockBubble, self._on_remove_knock_bubble)
  EventCenter.LuaRemoveListener(EventID.LuaShowSmallTheaterBubble, self._on_show_small_theater_bubble)
  EventCenter.LuaRemoveListener(EventID.LuaRemoveSmallTheaterBubble, self._on_remove_small_theater_bubble)
  EventCenter.LuaRemoveListener(EventID.OnReactionDataAdded, self._on_reaction_data_added)
  EventCenter.LuaRemoveListener(EventID.OnReactionDataRemoved, self._on_reaction_data_removed)
  EventCenter.LuaRemoveListener(EventID.LuaShowStarSeaIslandTypeHint, self._on_show_star_sea_island_type_hint)
  EventCenter.LuaRemoveListener(EventID.LuaRemoveStarSeaIslandHint, self._on_remove_star_sea_island_hint)
  lua_event_module:remove_listener(lua_event_module.event_type.on_sale_box_btn_show, self._on_sale_box_btn_show)
  lua_event_module:remove_listener(lua_event_module.event_type.on_sale_box_btn_hide, self._on_sale_box_btn_hide)
  EventCenter.LuaRemoveListener(EventID.LuaOpenHostMessage, self._on_open_host_message)
  EventCenter.LuaRemoveListener(EventID.LuaRemoveHostMessage, self._on_remove_host_message)
  EventCenter.LuaRemoveListener(EventID.LuaMessageBoardLikeChange, self._on_message_board_like_change)
  EventCenter.LuaRemoveListener(EventID.LuaShowSharePhotoHint, self._on_show_share_photo_hint)
  EventCenter.LuaRemoveListener(EventID.LuaHideSharePhotoHint, self._on_hide_share_photo_hint)
  self._events_registered = false
  Logger.Log("[scene_ui_manager] unregister_global_events - 全局事件已注销")
end

function scene_ui_manager:load_on_enable_scene()
  for i = 1, #scene_ui_manager.need_on_enable_init_scene do
    local scene_type = scene_ui_manager.need_on_enable_init_scene[i]
    ensure_scene_and_call(scene_type)
  end
end

function scene_ui_manager._on_lua_open_bubble_page(data)
  local bubble_data = snapshot_bubble_data(data)
  local scene_type = scene_ui_manager.SceneType.BubbleHint
  if bubble_data ~= nil and bubble_data.bubbleSceneType == scene_ui_manager.BubbleSceneType.Performance then
    scene_type = scene_ui_manager.SceneType.PerformanceBubbleHint
  end
  if scene_type == scene_ui_manager.SceneType.BubbleHint and (not (not overhead_hint_module._is_loading and CsNetManagerUtil.IsConnect()) or CsNetManagerUtil.isReLogin or CsNetManagerUtil.isGoBackHome) then
    if bubble_data ~= nil and bubble_data.onFinish then
      bubble_data.onFinish()
    end
    return
  end
  if bubble_data ~= nil and bubble_data.guid then
    for _, other_scene_type in ipairs(bubble_hint_scene_types) do
      if other_scene_type ~= scene_type then
        remove_bubble_from_scene_type(other_scene_type, bubble_data.guid)
      end
    end
  end
  ensure_scene_and_call(scene_type, function(scene)
    if bubble_data and scene._add_bubble_hint_item then
      scene:_add_bubble_hint_item(bubble_data)
    end
  end)
end

function scene_ui_manager._on_lua_remove_bubble_page(guid)
  for _, scene_type in ipairs(bubble_hint_scene_types) do
    remove_bubble_from_scene_type(scene_type, guid)
  end
end

function scene_ui_manager._on_lua_start_cooking(cooking_data)
  ensure_scene_and_call(scene_ui_manager.SceneType.CountDown, function(scene)
    if scene._add_time_hint_item then
      scene:_add_time_hint_item(cooking_data)
    end
  end)
end

function scene_ui_manager._on_lua_npc_count_down(countdown_data)
  ensure_scene_and_call(scene_ui_manager.SceneType.CountDown, function(scene)
    if scene._add_time_hint_item_npc then
      scene:_add_time_hint_item_npc(countdown_data)
    end
  end)
end

function scene_ui_manager._on_lua_end_cooking(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.CountDown, function(scene)
    if scene._remove_time_hint_item then
      scene:_remove_time_hint_item(guid)
    end
  end)
end

function scene_ui_manager._on_add_function_building_hint(lcfuncbuilding)
  ensure_scene_and_call(scene_ui_manager.SceneType.FunctionBuilding, function(scene)
    if lcfuncbuilding and scene._add_function_building_hint_item then
      scene:_add_function_building_hint_item(lcfuncbuilding)
    end
  end)
end

function scene_ui_manager._on_remove_function_building_hint(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.FunctionBuilding, function(scene)
    if guid and scene._remove_hint_item then
      scene:_remove_hint_item(guid)
    end
  end)
end

function scene_ui_manager._on_add_building_plaque_hint(lcbuildingplaque)
  ensure_scene_and_call(scene_ui_manager.SceneType.FunctionBuilding, function(scene)
    if lcbuildingplaque and scene._add_building_plaque_hint then
      scene:_add_building_plaque_hint(lcbuildingplaque)
    end
  end)
end

function scene_ui_manager._on_remove_building_plaque_hint(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.FunctionBuilding, function(scene)
    if guid and scene._remove_hint_item then
      scene:_remove_hint_item(guid)
    end
  end)
end

function scene_ui_manager._on_update_tracking_info(is_show_track)
  ensure_scene_and_call(scene_ui_manager.SceneType.TaskTrack, function(scene)
    scene._is_update_track_info = true
    scene._is_show_track = is_show_track
  end)
end

function scene_ui_manager._on_refresh_blurry_tracking()
  ensure_scene_and_call(scene_ui_manager.SceneType.TaskTrack, function(scene)
    scene._is_update_track_info = true
    scene._is_show_track = true
  end)
end

function scene_ui_manager._on_show_entity_tips(tips_info)
  Logger.Log(string.format("[Capture]尝试新增tips_info，tips_info.tipsType = %s，tips_info.tipId = %s，tips_info.targetGuid = %s", tostring(tips_info.tipsType), tips_info.tipId, tips_info.targetGuid))
  ensure_scene_and_call(scene_ui_manager.SceneType.Capture, function(scene)
    Logger.Log(string.format("[Capture]新增tips_info，tips_info.tipsType = %s，tips_info.tipId = %s，tips_info.targetGuid = %s", tostring(tips_info.tipsType), tips_info.tipId, tips_info.targetGuid))
    scene:try_add_hint(tips_info)
  end)
end

function scene_ui_manager._on_hide_entity_tips(tips_info)
  Logger.Log(string.format("[Capture]尝试删除tips_info，tips_info.tipsType = %s，tips_info.tipId = %s，tips_info.targetGuid = %s", tostring(tips_info.tipsType), tips_info.tipId, tips_info.targetGuid))
  ensure_scene_and_call(scene_ui_manager.SceneType.Capture, function(scene)
    Logger.Log(string.format("[Capture]删除tips_info，tips_info.tipsType = %s，tips_info.tipId = %s，tips_info.targetGuid = %s", tostring(tips_info.tipsType), tips_info.tipId, tips_info.targetGuid))
    scene:try_remove_hint(tips_info)
  end)
end

function scene_ui_manager._on_send_emoji(emoji_parameter)
  ensure_scene_and_call(scene_ui_manager.SceneType.CaptureEmoji, function(scene)
    if scene._on_emoji_send then
      scene:_on_emoji_send(emoji_parameter)
    end
  end)
end

function scene_ui_manager._on_player_num_change(entity_data)
  ensure_scene_and_call(scene_ui_manager.SceneType.CaptureEmoji, function(scene)
    if is_null(entity_data) then
      return
    end
    if not entity_data.isAdd and scene.remove_hint_item then
      scene:remove_hint_item(entity_data.entity.guid)
    end
  end)
  ensure_scene_and_call(scene_ui_manager.SceneType.PublicChat, function(scene)
    if not is_null(entity_data) and not entity_data.isAdd and scene._remove_hints_by_guid then
      scene:_remove_hints_by_guid(entity_data.entity.guid)
    end
  end)
end

function scene_ui_manager._on_close_emoji(emoji_parameter)
  if is_null(emoji_parameter) then
    return
  end
  ensure_scene_and_call(scene_ui_manager.SceneType.CaptureEmoji, function(scene)
    if scene.remove_hint_item then
      scene:remove_hint_item(player_module:get_player_guid())
    end
  end)
end

function scene_ui_manager._on_photo_mode_changed(camera_state)
  ensure_scene_and_call(scene_ui_manager.SceneType.CameraThirdPerson, function(scene)
    if scene._on_photo_mode_changed then
      scene:_on_photo_mode_changed(camera_state)
    end
  end)
end

function scene_ui_manager._on_in_cutscene_bubble_show(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.InCutscene, function(scene)
    if scene._add_hint then
      scene:_add_hint(guid)
    end
  end)
end

function scene_ui_manager._on_in_cutscene_bubble_remove(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.InCutscene, function(scene)
    if not is_null(guid) and scene.remove_hint_item then
      scene:remove_hint_item(guid)
    end
  end)
end

function scene_ui_manager._on_show_fortune_wheel_bubble_over_hint(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.FortuneWheel, function(scene)
    if scene.update_rotate_over_hint then
      scene:update_rotate_over_hint(guid)
    end
  end)
end

function scene_ui_manager._on_show_fortune_wheel_bubble_funding_hint(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.FortuneWheel)
end

function scene_ui_manager._on_fortune_wheel_reward_change()
  if fortune_wheel_module:get_fortune_wheel_guid() ~= 0 and fortune_wheel_module:get_reward_point_guid() ~= 0 then
    ensure_scene_and_call(scene_ui_manager.SceneType.FortuneWheel, function(scene)
      if scene.on_join_galactic_bazzar_scene then
        scene:on_join_galactic_bazzar_scene()
      end
    end)
  end
end

function scene_ui_manager._on_entity_lock_state_changed(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.EntityLock, function(scene)
    scene._is_refresh = true
  end)
end

function scene_ui_manager._on_show_favor_increase_effect(tip_data)
  ensure_scene_and_call(scene_ui_manager.SceneType.NpcFavour, function(scene)
    if scene._add_hint then
      scene:_add_hint(tip_data)
    end
  end)
end

function scene_ui_manager._on_show_player_or_npc_hint(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    if scene._add_name_hint_item then
      Logger.Log("show player name hint : " .. tostring(guid))
      scene:_add_name_hint_item(guid)
      if scene._is_show_owner_name and scene:_is_show_owner_name() then
        scene:_add_name_hint_item(player_module:get_player_guid())
      end
    end
  end)
end

function scene_ui_manager._on_hide_player_or_npc_hint(guid)
  if CsNetManagerUtil.isGoBackHome then
    return
  end
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    if scene._remove_name_hint_item then
      scene:_remove_name_hint_item(guid)
      if scene._is_show_owner_name and not scene:_is_show_owner_name() then
        scene:_remove_name_hint_item(player_module:get_player_guid())
      end
    end
  end)
  ensure_scene_and_call(scene_ui_manager.SceneType.PhotoShare, function(scene)
    local params = {guid = guid}
    if scene._remove_hint then
      scene:_remove_hint(params)
    end
  end)
  ensure_scene_and_call(scene_ui_manager.SceneType.PublicChat, function(scene)
    if scene._remove_hints_by_guid then
      scene:_remove_hints_by_guid(guid)
    end
  end)
end

function scene_ui_manager._on_set_loading_state(is_loading)
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    if scene._remove_all_hint then
      scene:_remove_all_hint()
    end
    if not is_loading and scene._add_all_hint then
      scene:_add_all_hint()
    end
  end)
  ensure_scene_and_call(scene_ui_manager.SceneType.CountDown, function(scene)
    if is_loading then
      if scene._remove_all_hint then
        scene:_remove_all_hint()
      end
    elseif scene._add_all_hint then
      scene:_add_all_hint()
    end
  end)
  ensure_scene_and_call(scene_ui_manager.SceneType.KnockBubble, function(scene)
    if is_loading then
      if scene._remove_all_hint then
        scene:_remove_all_hint()
      end
      if scene._guid_cache then
        table.clear(scene._guid_cache)
      end
    elseif scene._add_all_hint then
      scene:_add_all_hint()
    end
  end)
  ensure_scene_and_call(scene_ui_manager.SceneType.MessageHost, function(scene)
    if is_loading then
      scene:_remove_all_bubble_item()
      scene:_remove_all_like_item()
    end
  end)
  if fortune_wheel_module:get_fortune_wheel_guid() ~= 0 and fortune_wheel_module:get_reward_point_guid() ~= 0 then
    ensure_scene_and_call(scene_ui_manager.SceneType.FortuneWheel, function(scene)
      if not is_loading and scene.on_join_galactic_bazzar_scene then
        scene:on_join_galactic_bazzar_scene()
      end
    end)
  end
  if not is_loading then
    ensure_scene_and_call(scene_ui_manager.SceneType.PublicReaction, function(scene)
      if scene._create_hints_from_reaction_datas then
        scene:_create_hints_from_reaction_datas()
      end
    end)
  end
  if is_loading then
    for _, scene_type in ipairs(bubble_hint_scene_types) do
      remove_bubble_from_scene_type(scene_type, nil)
    end
  end
end

function scene_ui_manager._on_companion_value_update()
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    local guids = list_to_table(EntityUtil.get_all_npc_entity_guids())
    local main_team_list = CsTravelModuleUtil.MainNpcTeam
    local first_npc_id = main_team_list.Count > 0 and main_team_list[0] or 0
    for _, v in pairs(guids) do
      if EntityUtil.get_entity_cfg_id(v) == first_npc_id and scene._tbl_cur_show_name_hint_item and scene._tbl_cur_show_name_hint_item[v] then
        scene._tbl_cur_show_name_hint_item[v].anim:Play()
      end
    end
  end)
end

function scene_ui_manager._on_player_sync_data_notify(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    if scene._refresh_player_name_by_guid then
      scene:_refresh_player_name_by_guid(guid)
    end
  end)
end

function scene_ui_manager._on_friend_data_change(uid)
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    if scene._on_friend_data_change then
      scene:_on_friend_data_change(uid)
    end
  end)
end

function scene_ui_manager._on_passer_by_change_notify(notify)
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    if not_null(notify) and not_null(notify.BriefInfo) then
      scene:_on_friend_data_change(notify.BriefInfo.Uid)
    end
  end)
end

function scene_ui_manager._on_update_name_hint_arrow()
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    scene._need_update_arrow = true
  end)
end

function scene_ui_manager._on_player_ability_change()
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    scene._need_update_arrow = true
  end)
end

function scene_ui_manager._on_change_name_hit_statue()
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    if scene._change_hint_show_state then
      scene:_change_hint_show_state()
    end
  end)
end

function scene_ui_manager._on_remove_arrow_hint_item(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    if scene._remove_arrow_hint_item then
      scene:_remove_arrow_hint_item(guid)
    end
  end)
end

function scene_ui_manager._on_change_name_succ()
  ensure_scene_and_call(scene_ui_manager.SceneType.Name, function(scene)
    if scene._add_name_hint_item then
      scene:_add_name_hint_item(player_module:get_player_guid())
    end
  end)
end

function scene_ui_manager._on_show_plant_plot_tip(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.PlantPlotBubble, function(scene)
    if scene.update_plant_hint then
      scene:update_plant_hint(guid)
    end
  end)
end

function scene_ui_manager._on_hide_plant_plot_tip(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.PlantPlotBubble, function(scene)
    if scene.remove_plant_hint_item then
      scene:remove_plant_hint_item(guid)
    end
  end)
end

function scene_ui_manager._on_update_plant_info(crop_guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.PlantPlotBubble, function(scene)
    if crop_guid and crop_guid ~= 0 then
      local panel_guid = CsCropStatManagerUtil.GetPanelGuidByCropGuid(crop_guid)
      if panel_guid ~= 0 and scene.update_plant_hint then
        scene:update_plant_hint(panel_guid)
        return
      end
    end
    if scene.update_all_plant_hint then
      scene:update_all_plant_hint()
    end
  end)
end

function scene_ui_manager._on_show_fertilizer_blend_hint(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.FertilizerBlend, function(scene)
    if scene.add_fertilizer_blend_hint then
      scene:add_fertilizer_blend_hint(guid)
    end
  end)
end

function scene_ui_manager._on_hide_fertilizer_blend_hint(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.FertilizerBlend, function(scene)
    if scene.remove_fertilizer_blend_hint then
      scene:remove_fertilizer_blend_hint(guid)
    end
  end)
end

function scene_ui_manager._on_public_chat_ntf(chat_data, chat_record)
  Logger.Log("add_listener on_public_chat_ntf listen to")
  local should_translate = chat_module:should_auto_translate_chat_data(chat_data)
  if not should_translate or not chat_module:is_chat_record_matching(chat_record, chat_data) then
    chat_record = nil
  end
  ensure_scene_and_call(scene_ui_manager.SceneType.PublicChat, function(scene)
    Logger.Log("add_listener on_public_chat_ntf ensure_scene_and_call back")
    if chat_data.chat_type == chat_module.chat_type.public_start_input then
      if scene._get_whether_contact and scene:_get_whether_contact(chat_data) and scene._add_input_hint then
        scene:_add_input_hint(chat_data)
      end
    elseif chat_data.chat_type == chat_module.chat_type.public_end_input then
      local entity = CsSocialModuleUtil.GetPlayerSyncDataByUid(chat_data.from_uid)
      if not is_null(entity) and scene._remove_input_hint then
        scene:_remove_input_hint(entity.Guid)
        if scene._tbl_cur_show_input_hints then
          scene._tbl_cur_show_input_hints[entity.Guid] = nil
        end
      end
    elseif scene._add_chat_hint then
      scene:_add_chat_hint(chat_data, should_translate, chat_record)
    end
  end)
end

function scene_ui_manager._on_mitai_chat_bubble(chat_data, chat_record)
  local should_translate = chat_module:should_auto_translate_chat_data(chat_data)
  if not should_translate or not chat_module:is_chat_record_matching(chat_record, chat_data) then
    chat_record = nil
  end
  ensure_scene_and_call(scene_ui_manager.SceneType.PublicChat, function(scene)
    scene:_add_chat_hint(chat_data, should_translate, chat_record)
  end)
end

function scene_ui_manager._on_cur_chat_input_state_hide(chat_data)
  ensure_scene_and_call(scene_ui_manager.SceneType.PublicChat, function(scene)
    if is_null(chat_data) then
      return
    end
    local uid = chat_data.from_uid
    if not CsChatModuleUtil.CanReceiveChatFrom(uid) then
      return
    end
    local entity = CsSocialModuleUtil.GetPlayerSyncDataByUid(uid)
    if is_null(entity) then
      Logger.Log("Entity transform is null  guid = " .. uid)
      return
    end
    local cls = scene._tbl_cur_show_input_hints and scene._tbl_cur_show_input_hints[entity.Guid]
    if cls == nil and scene._get_input_hint_item then
      cls = scene:_get_input_hint_item()
      if scene._tbl_cur_show_input_hints then
        scene._tbl_cur_show_input_hints[entity.Guid] = cls
      end
      overhead_hint_module:add_overhand_hint(entity, overhead_hint_module.overhead_hint_order.public_input_bubble, cls.trans, 10)
    end
    if cls then
      UIUtil.set_active(cls.me, player_module:get_player_uid() == uid)
      UIUtil.set_active(cls.other, player_module:get_player_uid() ~= uid)
    end
  end)
end

function scene_ui_manager._on_npc_num_change(entity_data)
  ensure_scene_and_call(scene_ui_manager.SceneType.PublicChat, function(scene)
    if not is_null(entity_data) and not entity_data.isAdd and scene._remove_hints_by_guid then
      scene:_remove_hints_by_guid(entity_data.entity.guid)
    end
  end)
end

function scene_ui_manager._on_set_hint_show_state(is_show)
  ensure_scene_and_call(scene_ui_manager.SceneType.PublicChat, function(scene)
    if scene._set_hint_show_state then
      scene:_set_hint_show_state(is_show)
    end
  end)
end

function scene_ui_manager._on_open_loading_scene()
  ensure_scene_and_call(scene_ui_manager.SceneType.PublicChat, function(scene)
    if scene._remove_all_chat_item then
      scene:_remove_all_chat_item()
    end
    if scene._remove_all_input_item then
      scene:_remove_all_input_item()
    end
  end)
end

function scene_ui_manager._on_add_pick_bubble(add_data)
  ensure_scene_and_call(scene_ui_manager.SceneType.PickItemBubble, function(scene)
    if not is_null(add_data) and scene._add_pick_hint then
      scene._cur_show_time = 0
      scene:_add_pick_hint(add_data)
    end
  end)
end

function scene_ui_manager._on_remove_pick_bubble(remove_data)
  ensure_scene_and_call(scene_ui_manager.SceneType.PickItemBubble, function(scene)
    if not is_null(remove_data) and scene._remove_all_pick_item then
      scene:_remove_all_pick_item()
    end
  end)
end

function scene_ui_manager._on_set_overhead_hint_show_state(is_show)
  ensure_scene_and_call(scene_ui_manager.SceneType.PickItemBubble, function(scene)
    scene._can_show_bubble = is_show
    if is_show then
      scene._cur_show_time = 0
    end
    if scene._refresh_hint_show_state then
      scene:_refresh_hint_show_state()
    end
  end)
  ensure_scene_and_call(scene_ui_manager.SceneType.KnockBubble, function(scene)
    scene._can_show_bubble = is_show
    if scene._refresh_hint_show_state then
      scene:_refresh_hint_show_state()
    end
  end)
end

function scene_ui_manager._on_dine_together_cook_urgent_stir_state_update(cook_ware_guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.CountDown, function(scene)
    if scene._on_urgent_stir_state_update then
      scene:_on_urgent_stir_state_update(cook_ware_guid)
    end
  end)
end

function scene_ui_manager._on_dine_together_cook_stirring_state_update(cook_ware_guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.CountDown, function(scene)
    if scene._on_stirring_state_update then
      scene:_on_stirring_state_update(cook_ware_guid)
    end
  end)
end

function scene_ui_manager._on_start_cook_accelerate(accelerate_data)
  ensure_scene_and_call(scene_ui_manager.SceneType.CountDown, function(scene)
    if scene._cook_accelerate then
      scene:_cook_accelerate(accelerate_data, true)
    end
  end)
end

function scene_ui_manager._on_end_cook_accelerate(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.CountDown, function(scene)
    if scene._cook_accelerate then
      scene:_cook_accelerate({cookWareGuid = guid}, false)
    end
  end)
end

function scene_ui_manager._on_construction_site_requirement_match_rebuilt(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.FunctionBuilding, function(scene)
    if scene._refresh_building_plaque_progress_hint then
      scene:_refresh_building_plaque_progress_hint(guid)
    end
  end)
end

function scene_ui_manager._on_func_building_state_change(lcfuncbuilding)
  ensure_scene_and_call(scene_ui_manager.SceneType.FunctionBuilding, function(scene)
    if scene._refresh_building_plaque_progress_hint then
      scene:_refresh_building_plaque_progress_hint(lcfuncbuilding:GetCurrentFuncBuildlingId())
    end
  end)
end

function scene_ui_manager._on_social_train_data_change(uid)
  ensure_scene_and_call(scene_ui_manager.SceneType.Social, function(scene)
    scene._refresh_count = scene._refresh_time
  end)
end

function scene_ui_manager._on_show_knock_bubble(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.KnockBubble, function(scene)
    if scene.add_knock_hint then
      scene:add_knock_hint(guid)
    end
  end)
end

function scene_ui_manager._on_remove_knock_bubble(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.KnockBubble, function(scene)
    if scene.remove_knock_hint then
      scene:remove_knock_hint(guid)
    end
  end)
end

function scene_ui_manager._on_show_small_theater_bubble(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.SmallTheater, function(scene)
    if scene.add_hint_item then
      scene:add_hint_item(guid)
    end
  end)
end

function scene_ui_manager._on_remove_small_theater_bubble(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.SmallTheater, function(scene)
    if not is_null(guid) and scene.remove_hint_item then
      scene:remove_hint_item(guid)
    end
  end)
end

function scene_ui_manager._on_reaction_data_added(data)
  ensure_scene_and_call(scene_ui_manager.SceneType.PublicReaction, function(scene)
    if scene._on_reaction_data_added then
      scene:_on_reaction_data_added(data)
    end
  end)
end

function scene_ui_manager._on_reaction_data_removed(data)
  ensure_scene_and_call(scene_ui_manager.SceneType.PublicReaction, function(scene)
    if scene._on_reaction_data_removed then
      scene:_on_reaction_data_removed(data)
    end
  end)
end

function scene_ui_manager._on_show_star_sea_island_type_hint(data)
  ensure_scene_and_call(scene_ui_manager.SceneType.StarSea, function(scene)
    if scene._handle_star_sea_hint then
      scene:_handle_star_sea_hint(data)
    end
  end)
end

function scene_ui_manager._on_remove_star_sea_island_hint(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.StarSea, function(scene)
    if scene._remove_star_sea_hint then
      scene:_remove_star_sea_hint(guid)
    end
  end)
end

function scene_ui_manager._on_sale_box_btn_show(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.SaleBoxItems, function(scene)
    if scene._add_hint then
      scene:_add_hint(guid)
    end
  end)
end

function scene_ui_manager._on_sale_box_btn_hide(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.SaleBoxItems, function(scene)
    if scene.remove_hint_item then
      scene:remove_hint_item(guid)
    end
  end)
end

function scene_ui_manager._on_open_host_message(data)
  ensure_scene_and_call(scene_ui_manager.SceneType.MessageHost, function(scene)
    if data then
      scene:_add_bubble_hint_item(data)
    end
  end)
end

function scene_ui_manager._on_remove_host_message(guid)
  ensure_scene_and_call(scene_ui_manager.SceneType.MessageHost, function(scene)
    if guid then
      scene:_remove_bubble_hint_item(guid)
      scene._tbl_cur_show_bubble_hint_item[guid] = nil
    else
      scene:_remove_all_bubble_item()
    end
  end)
end

function scene_ui_manager._on_message_board_like_change(uid)
  ensure_scene_and_call(scene_ui_manager.SceneType.MessageHost, function(scene)
    scene:_add_like_hint_item(uid)
  end)
end

function scene_ui_manager._on_show_share_photo_hint(params)
  ensure_scene_and_call(scene_ui_manager.SceneType.PhotoShare, function(scene)
    if scene._add_hint then
      scene:_add_hint(params)
    end
  end)
end

function scene_ui_manager._on_hide_share_photo_hint(params)
  ensure_scene_and_call(scene_ui_manager.SceneType.PhotoShare, function(scene)
    if scene._remove_hint then
      scene:_remove_hint(params)
    end
  end)
end

return scene_ui_manager or {}
