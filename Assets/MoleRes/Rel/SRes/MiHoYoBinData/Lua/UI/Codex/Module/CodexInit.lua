codex_module = codex_module or {}
codex_module._cname = "codex_module"
lua_module_mgr:require("UI/Codex/Module/CodexData")
lua_module_mgr:require("UI/Codex/Module/CodexMain")
lua_module_mgr:require("UI/Codex/Module/CodexCommon")
local CodexConst = require("UI/Codex/Module/CodexConstants")
local type_ctrl_class_path = "UI/Codex/Module/CodexTypeCtrlBase"
local unlocked_types = {
  [CodexDataType.Creature] = 1,
  [CodexDataType.Furniture] = 1,
  [CodexDataType.Cloth] = 1,
  [CodexDataType.Plant] = 1,
  [CodexDataType.Food] = 1,
  [CodexDataType.Item] = 1
}
local type_view_strategy_registry = {
  [CodexDataType.Creature] = "UI/Codex/Module/CodexCreatureViewStrategy",
  [CodexDataType.Furniture] = "UI/Codex/Module/CodexFurnitureViewStrategy",
  [CodexDataType.Cloth] = "UI/Codex/Module/CodexClothViewStrategy",
  [CodexDataType.Plant] = "UI/Codex/Module/CodexPlantViewStrategy",
  [CodexDataType.Food] = "UI/Codex/Module/CodexFoodViewStrategy",
  [CodexDataType.Item] = "UI/Codex/Module/CodexItemViewStrategy"
}
local default_view_strategy_class = "UI/Codex/Module/CodexDefaultViewStrategy"
codex_module.detail_item_type = {
  title = 1,
  normal_info = 2,
  material_info = 3,
  group_info = 4,
  obtain_info = 5,
  reward_info = 6,
  museum_info = 7,
  chain_info = 8,
  space = 9,
  topic_quest = 10,
  topic_reward = 11,
  complex_text_info = 12,
  complex_icon_info = 13
}
codex_module.detail_item_cls = {
  [codex_module.detail_item_type.title] = "UI/Codex/DetailPage/Component/DetailInfoTitleItem",
  [codex_module.detail_item_type.normal_info] = "UI/Codex/DetailPage/Component/DetailInfoItem",
  [codex_module.detail_item_type.material_info] = "UI/Codex/DetailPage/Component/DetailComponentItem",
  [codex_module.detail_item_type.group_info] = "UI/Codex/DetailPage/Component/DetailPackageItem",
  [codex_module.detail_item_type.obtain_info] = "UI/Item/SourceItem",
  [codex_module.detail_item_type.reward_info] = "UI/Codex/DetailPage/Component/DetailRewardItem",
  [codex_module.detail_item_type.museum_info] = "UI/Codex/DetailPage/Component/DetailMuseumInfoItem",
  [codex_module.detail_item_type.chain_info] = "UI/Codex/DetailPage/Component/DetailChainListItem",
  [codex_module.detail_item_type.space] = "UI/Codex/DetailPage/Component/DetailComponentSpace",
  [codex_module.detail_item_type.topic_quest] = "UI/Codex/DetailPage/Component/DetailTopicItem",
  [codex_module.detail_item_type.topic_reward] = "UI/Codex/DetailPage/Component/DetailTopicRewardItem",
  [codex_module.detail_item_type.complex_text_info] = "UI/Codex/ComplexDetailPage/Component/ComplexDetailTextItem",
  [codex_module.detail_item_type.complex_icon_info] = "UI/Codex/ComplexDetailPage/Component/ComplexDetailIconItem"
}
codex_module.topic_type = {Necessary = 0, Optional = 1}
codex_module.hud_sub_type = {
  unlock = 1,
  package_complete = 2,
  topic_done = 3,
  star_upgrade = 4,
  max_size = 5,
  color_variant = 6
}

function codex_module:init()
  self._all_data = nil
  self._type_maps = nil
  self._type_ctrls = nil
  self._sub_type_to_type_cache = {}
  self._view_strategies = nil
  self._codex_item_pool = {}
  self._has_reward_items_cache = nil
  self._creature_new_size = nil
  self._creature_color_variant_enabled = nil
  self._pending_hud_queue = {}
  self._newly_unlocked_hud_data = {}
  self._gacha_parked_hud = {}
  self._gacha_parked_order = {}
  self._gacha_park_coroutine = nil
  self._perform_poll_coroutine = nil
  self._perform_poll_generation = 0
  self._perform_poll_tick_time = 0
  self:_register_event_listener()
end

function codex_module:get_type_view_strategy(type)
  if self._view_strategies == nil then
    self._view_strategies = {}
  end
  if self._view_strategies[type] then
    return self._view_strategies[type]
  end
  local class = type_view_strategy_registry[type] or default_view_strategy_class
  local strategy = G.New(class)
  self._view_strategies[type] = strategy
  return strategy
end

function codex_module:_register_event_listener()
  self:_remove_events()
  self._events = {
    [EventID.CodexDataUpdate] = pack(self, codex_module._on_codex_data_update),
    [EventID.OnAllCodexDataUpdate] = pack(self, codex_module._on_all_codex_data_update),
    [EventID.TrackerUpdateNotify] = pack(self, codex_module._on_tracker_update),
    [EventID.RefreshPhoneRed] = pack(self, codex_module._on_reward_data_changed)
  }
  for evt_id, func in pairs(self._events) do
    EventCenter.LuaAddListener(evt_id, func)
  end
  local invalidate_reward_cache = pack(self, codex_module.invalidate_reward_items_cache)
  self._lua_events = {
    [lua_event_module.event_type.gacha_show_codex_unlock_hud] = pack(self, codex_module._on_gacha_show_unlock_hud),
    [lua_event_module.event_type.codex_total_reward_taken] = invalidate_reward_cache,
    [lua_event_module.event_type.on_codex_sub_type_progress_reward_taken] = invalidate_reward_cache,
    [lua_event_module.event_type.on_get_codex_topic_reward] = invalidate_reward_cache
  }
  for evt_type, func in pairs(self._lua_events) do
    lua_event_module:add_listener(evt_type, func)
  end
end

function codex_module:_on_reward_data_changed(source)
  if source == "CodexRewardData" then
    self:invalidate_reward_items_cache()
  end
end

function codex_module:_on_tracker_update(tracker_id)
  if tracker_id ~= CodexConst.TRACKER_TIPS_ID then
    return
  end
  local tracker_data = CsTrackerModuleUtil.GetTrackerDataByCfgId(tracker_id)
  if tracker_data and tracker_data.Condition.TriggerCount >= tracker_data.Condition.GoalCount then
    CsTutorialManagerUtil.TriggerTutorialTrackingPoint(TutorialTrackingPoint.CommonSystem_CodexTicketGet)
  end
end

function codex_module:_remove_events()
  if self._lua_events then
    for evt_type, func in pairs(self._lua_events) do
      lua_event_module:remove_listener(evt_type, func)
    end
    self._lua_events = nil
  end
  if self._events == nil then
    return
  end
  for evt_id, func in pairs(self._events) do
    EventCenter.LuaRemoveListener(evt_id, func)
  end
  self._events = nil
end

function codex_module:_on_codex_data_update(data)
  self:invalidate_reward_items_cache()
  if self._type_ctrls ~= nil then
    for _, ctrl in pairs(self._type_ctrls) do
      ctrl:invalidate_counts()
    end
  end
  if self._all_data ~= nil then
    self._all_data[data.Id] = CsCodexModuleUtil.GetCodexDataById(data.Id)
  end
  local codex_data = self:get_data_by_id(data.Id)
  if is_null(codex_data) then
    Logger.LogWarning("[CodexHUD] codex_data nil for id=" .. tostring(data.Id) .. " type=" .. tostring(data.Type))
  end
  if is_null(codex_data) or not self:is_codex_unlocked() then
    return
  end
  if data.Type == CodexConst.UPDATE_TYPE_UNLOCK then
    red_point_module:delete_record_with_id(codex_module.red_point_type_type_tog, codex_data.Type)
    red_point_module:delete_record_with_id(codex_module.red_point_type_sub_type_tog, codex_data.SubType)
    local list_item_id = self:get_codex_list_item_id(codex_data)
    if 0 < list_item_id and list_item_id ~= data.Id then
      red_point_module:delete_record_with_id(codex_module.red_point_type_data, list_item_id)
      lua_event_module:send_event(lua_event_module.event_type.on_record_codex_item_red_point, list_item_id)
    end
    if not codex_data.IsPackage then
      self._newly_unlocked_hud_data[data.Id] = self:_show_unlock_hud(data, codex_data)
    end
  elseif data.Type == CodexConst.UPDATE_TYPE_PACKAGE_COMPLETE then
  elseif data.Type == CodexConst.UPDATE_TYPE_TOPIC_DONE then
    local sub_type_ctrl = self:get_sub_type_controller(codex_data.Type, codex_data.SubType)
    if not sub_type_ctrl or sub_type_ctrl:get_sub_type_level() >= 2 then
    end
  elseif data.Type == CodexConst.UPDATE_TYPE_CREATURE_CHANGE then
    self:_on_creature_star_or_size_update(data, codex_data)
  end
  if data.IsNewColorVariant and data.Type ~= CodexConst.UPDATE_TYPE_UNLOCK and not data.IsNewMaxSize and not data.IsStarUpgrade then
    self:_show_codex_hud(data, codex_data, codex_module.hud_sub_type.color_variant)
  end
end

function codex_module:_show_unlock_hud(data, codex_data)
  local set_name, set_progress
  local is_first_max_size = false
  local set_id = 0
  local item_cfg = codex_data.ItemCfg
  if not_null(item_cfg) and item_cfg.setid ~= 0 then
    set_id = item_cfg.setid
  end
  if set_id == 0 and codex_data.Type == CodexDataType.Cloth then
    local outfits_cfg = codex_data.outfitsCfg
    if not_null(outfits_cfg) then
      set_id = outfits_cfg.setid
    end
  end
  if set_id ~= 0 then
    local package_data = self:get_data_by_id(set_id)
    if not_null(package_data) then
      set_name = package_data.IdCfg and package_data.IdCfg.name or nil
      set_progress = {
        cur = package_data.unlockCount,
        max = package_data.allCount
      }
    end
  end
  if codex_data.Type == CodexDataType.Creature then
    local creature = codex_data.ServerData and codex_data.ServerData.Creature
    if not_null(creature) and creature.IsMaxSizeScale then
      is_first_max_size = true
    end
  end
  local show_data = {
    id = data.Id,
    data = codex_data,
    type = data.Type,
    hud_sub_type = codex_module.hud_sub_type.unlock,
    set_name = set_name,
    set_progress = set_progress,
    is_first_max_size = is_first_max_size,
    is_color_variant = data.IsNewColorVariant == true
  }
  local wait_for_perform = CsPacketModuleUtil.CanShowOff(data.Id, data.IsNewColorVariant)
  local is_pending = self:_enqueue_codex_hud(show_data, wait_for_perform)
  if is_pending then
    return show_data
  end
  return nil
end

function codex_module:_on_creature_star_or_size_update(data, codex_data)
  local unlock_show_data = self._newly_unlocked_hud_data[data.Id]
  if unlock_show_data then
    unlock_show_data.data = codex_data
    unlock_show_data.is_color_variant = unlock_show_data.is_color_variant or data.IsNewColorVariant == true
    if data.IsNewMaxSize then
      self:record_creature_new_size(data.Id)
      unlock_show_data.is_first_max_size = true
    end
    return
  end
  if data.IsNewMaxSize then
    self:record_creature_new_size(data.Id)
    local is_color_variant = data.IsNewColorVariant == true
    local show_data = {
      id = data.Id,
      data = codex_data,
      type = data.Type,
      hud_sub_type = is_color_variant and codex_module.hud_sub_type.color_variant or codex_module.hud_sub_type.max_size,
      is_first_max_size = true,
      is_color_variant = is_color_variant
    }
    self:_enqueue_codex_hud(show_data)
  elseif data.IsStarUpgrade then
    local show_data = {
      id = data.Id,
      data = codex_data,
      type = data.Type,
      hud_sub_type = codex_module.hud_sub_type.star_upgrade,
      new_max_stars = data.NewMaxStars,
      is_color_variant = data.IsNewColorVariant == true
    }
    self:_enqueue_codex_hud(show_data)
  elseif data.Type == CodexConst.UPDATE_TYPE_CREATURE_CHANGE then
    self:record_creature_new_size(data.Id)
  end
end

function codex_module:_show_codex_hud(data, codex_data, sub_type)
  local show_data = {
    id = data.Id,
    data = codex_data,
    type = data.Type,
    hud_sub_type = sub_type,
    is_color_variant = data.IsNewColorVariant == true
  }
  self:_enqueue_codex_hud(show_data)
end

local PERFORM_POLL_INTERVAL = 0.2
local PERFORM_START_MAX = 30
local POLL_STALL_TIMEOUT = 2.0
local GACHA_PARK_POLL_INTERVAL = 0.5

local function is_in_gacha_draw_show()
  if gacha_module == nil or gacha_module.is_in_draw_show == nil then
    return false
  end
  return gacha_module:is_in_draw_show() == true
end

function codex_module:_enqueue_codex_hud(show_data, wait_for_perform)
  if is_in_gacha_draw_show() then
    self:_park_hud_for_gacha(show_data)
    return true
  end
  local is_showing = not CsPerformanceManagerUtil.IsNull() and CsPerformanceManagerUtil.IsPerformanceShowing()
  if is_showing then
    table.insert(self._pending_hud_queue, show_data)
    self:_start_perform_poll()
    return true
  end
  if wait_for_perform then
    table.insert(self._pending_hud_queue, show_data)
    self:_start_perform_poll()
    return true
  end
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.codex_update_tip, show_data)
  return false
end

function codex_module:_park_hud_for_gacha(show_data)
  local id = show_data.id
  if self._gacha_parked_hud[id] == nil then
    table.insert(self._gacha_parked_order, id)
  end
  self._gacha_parked_hud[id] = show_data
  self:_start_gacha_park_watch()
end

function codex_module:_on_gacha_show_unlock_hud(item_id)
  local show_data = self._gacha_parked_hud[item_id]
  if show_data == nil then
    return
  end
  self:_take_parked_hud(item_id)
  self._newly_unlocked_hud_data[item_id] = nil
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.codex_update_tip, show_data)
end

function codex_module:_take_parked_hud(item_id)
  self._gacha_parked_hud[item_id] = nil
  for i = 1, #self._gacha_parked_order do
    if self._gacha_parked_order[i] == item_id then
      table.remove(self._gacha_parked_order, i)
      break
    end
  end
end

function codex_module:_start_gacha_park_watch()
  if self._gacha_park_coroutine then
    return
  end
  self._gacha_park_coroutine = CsCoroutineManagerUtil.Invoke(GACHA_PARK_POLL_INTERVAL, function()
    self:_on_gacha_park_tick()
  end)
end

function codex_module:_on_gacha_park_tick()
  self._gacha_park_coroutine = nil
  if #self._gacha_parked_order <= 0 then
    return
  end
  if is_in_gacha_draw_show() then
    self:_start_gacha_park_watch()
    return
  end
  self:_flush_parked_gacha_hud()
end

function codex_module:_flush_parked_gacha_hud()
  local order = self._gacha_parked_order
  local parked = self._gacha_parked_hud
  self._gacha_parked_order = {}
  self._gacha_parked_hud = {}
  for i = 1, #order do
    local show_data = parked[order[i]]
    if show_data ~= nil then
      self:_enqueue_codex_hud(show_data, true)
    end
  end
end

function codex_module:_clear_gacha_parked_hud()
  self._gacha_parked_hud = {}
  self._gacha_parked_order = {}
  if self._gacha_park_coroutine then
    CsCoroutineManagerUtil.StopCoroutine(self._gacha_park_coroutine)
    self._gacha_park_coroutine = nil
  end
end

function codex_module:_start_perform_poll()
  if self._perform_poll_coroutine then
    local last_tick_time = self._perform_poll_tick_time or 0
    if Time.realtimeSinceStartup - last_tick_time < POLL_STALL_TIMEOUT then
      return
    end
    self._perform_poll_coroutine = nil
  end
  self._perform_ever_shown = false
  self._perform_poll_count = 0
  self:_schedule_next_poll()
end

function codex_module:_schedule_next_poll()
  self._perform_poll_generation = (self._perform_poll_generation or 0) + 1
  local generation = self._perform_poll_generation
  self._perform_poll_tick_time = Time.realtimeSinceStartup
  self._perform_poll_coroutine = CsCoroutineManagerUtil.Invoke(PERFORM_POLL_INTERVAL, function()
    self:_on_poll_tick(generation)
  end)
end

function codex_module:_on_poll_tick(generation)
  if generation ~= self._perform_poll_generation then
    return
  end
  self._perform_poll_coroutine = nil
  self._perform_poll_tick_time = Time.realtimeSinceStartup
  self._perform_poll_count = self._perform_poll_count + 1
  local is_showing = not CsPerformanceManagerUtil.IsNull() and CsPerformanceManagerUtil.IsPerformanceShowing()
  if is_showing then
    self._perform_ever_shown = true
    self:_schedule_next_poll()
  elseif self._perform_ever_shown then
    self:_flush_pending_hud()
  elseif self._perform_poll_count < PERFORM_START_MAX then
    self:_schedule_next_poll()
  else
    self:_flush_pending_hud()
  end
end

function codex_module:_flush_pending_hud()
  if self._perform_poll_coroutine then
    CsCoroutineManagerUtil.StopCoroutine(self._perform_poll_coroutine)
    self._perform_poll_coroutine = nil
  end
  self._perform_ever_shown = false
  self._perform_poll_count = 0
  local queue = self._pending_hud_queue
  self._pending_hud_queue = {}
  self._newly_unlocked_hud_data = {}
  for _, show_data in ipairs(queue) do
    hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.codex_update_tip, show_data)
  end
end

function codex_module:on_level_destroy()
  self._perform_poll_coroutine = nil
  self._gacha_park_coroutine = nil
end

function codex_module:on_level_prepare()
  self._gacha_park_coroutine = nil
  if #self._gacha_parked_order > 0 then
    self:_start_gacha_park_watch()
  end
  if 0 >= #self._pending_hud_queue then
    return
  end
  self._perform_poll_coroutine = nil
  self:_start_perform_poll()
end

function codex_module:clear_on_disconnect()
  self._pending_hud_queue = {}
  self._newly_unlocked_hud_data = {}
  self._has_reward_items_cache = nil
  self:_clear_gacha_parked_hud()
  self:reset_creature_color_variant_cache()
  if self._perform_poll_coroutine then
    CsCoroutineManagerUtil.StopCoroutine(self._perform_poll_coroutine)
    self._perform_poll_coroutine = nil
  end
  self._perform_poll_generation = (self._perform_poll_generation or 0) + 1
  self._perform_ever_shown = false
  self._perform_poll_count = 0
end

function codex_module:_on_all_codex_data_update()
  self:invalidate_reward_items_cache()
  self:_init_all_data()
  self:_clear_type_ctrls()
end

function codex_module:is_type_unlocked(type)
  return unlocked_types[type] ~= nil
end

function codex_module:get_all_data()
  if self._all_data == nil then
    self:_init_all_data()
  end
  return self._all_data
end

function codex_module:get_data_by_id(id)
  if self._all_data == nil then
    self:_init_all_data()
  end
  return self._all_data[id]
end

function codex_module:get_data_by_id_list(id_list)
  if self._all_data == nil then
    self:_init_all_data()
  end
  local data_list = {}
  for i = 1, #id_list do
    table.insert(data_list, self._all_data[id_list[i]])
  end
  return data_list
end

function codex_module:get_type_maps()
  if self._type_maps == nil then
    self:_init_type_maps()
  end
  return self._type_maps
end

function codex_module:get_total_score_cfgs()
  return dic_to_table(ExcelDataUtil.get_table(typeof(BCodexTotalScoreCfg)) or {})
end

function codex_module:close()
  self._all_data = nil
  self._type_maps = nil
  self._has_reward_items_cache = nil
  self._sub_type_to_type_cache = {}
  self._view_strategies = nil
  self._star_score_cache = nil
  self._pending_hud_queue = {}
  self._newly_unlocked_hud_data = {}
  self:_clear_gacha_parked_hud()
  if self._perform_poll_coroutine then
    CsCoroutineManagerUtil.StopCoroutine(self._perform_poll_coroutine)
    self._perform_poll_coroutine = nil
  end
  self._perform_poll_generation = (self._perform_poll_generation or 0) + 1
  self._perform_ever_shown = false
  self._perform_poll_count = 0
  self:_clear_type_ctrls()
  self:_remove_events()
end

function codex_module:_init_all_data()
  local cs_all_data_dic = CsCodexModuleUtil.AllCodexData
  self._all_data = dic_to_table(cs_all_data_dic)
  return true
end

function codex_module:_init_type_maps()
  local cs_type_dic = CsCodexModuleUtil.TypeToSubTypeDic
  local type_to_sub_type_lst_tbl = dic_to_table(cs_type_dic)
  self._type_maps = {}
  for type, sub_type_lst in pairs(type_to_sub_type_lst_tbl) do
    self._type_maps[type] = list_to_table(sub_type_lst)
  end
  return true
end

function codex_module:_init_type_ctrls()
  if self._type_maps == nil then
    self:_init_type_maps()
  end
  self._type_ctrls = {}
  for type, _ in pairs(self._type_maps) do
    local type_ctrl = G.New(type_ctrl_class_path)
    type_ctrl:init(type)
    self._type_ctrls[type] = type_ctrl
  end
  return true
end

function codex_module:_clear_type_ctrls()
  if self._type_ctrls == nil then
    return true
  end
  for _, ctrl in pairs(self._type_ctrls) do
    ctrl:Delete()
  end
  self._type_ctrls = nil
  return true
end

return codex_module
