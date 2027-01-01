plant_plot_module = plant_plot_module or {}

function plant_plot_module:add_event()
  plant_plot_module:remove_event()
  self._events = {}
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function plant_plot_module:is_npc_special_plant_plot(guid)
  local entity_cfg_id = EntityUtil.get_cfg_id_by_guid(guid)
  local sp_entity_cfg = ExcelDataUtil.get_table(typeof(BSpEntityRecordCfg))
  for _, v in pairs(sp_entity_cfg) do
    if v.recordentityid == entity_cfg_id then
      return true
    end
  end
  return false
end

function plant_plot_module:open_plant_plot_page(plant_plot_guid)
  if plant_plot_module:is_npc_special_plant_plot(plant_plot_guid) then
    UIManagerInstance:open("UI/PlantPlot/PlantPlotNpcPage", plant_plot_guid)
  else
    UIManagerInstance:open("UI/PlantPlot/PlantPlotPage", plant_plot_guid)
  end
end

function plant_plot_module:open_npc_delegation_select_page(plant_plot_guid)
  UIManagerInstance:open("UI/PlantPlot/NpcDelegation/PlantPlotWorkNpcSelectPage", plant_plot_guid)
end

function plant_plot_module:open_care_record_page(plant_plot_guid)
  UIManagerInstance:open("UI/PlantPlot/CareRecord/PlantPlotCareRecordPage", plant_plot_guid)
end

function plant_plot_module:get_crop_info(guid)
  local pinfo = EntityUtil.get_plant_info_by_guid(guid)
  if pinfo == nil then
    return nil
  end
  local info = {
    config_id = EntityUtil.get_cfg_id_by_guid(guid),
    name = EntityUtil.get_display_name_by_guid(guid),
    current_round = 0,
    total_round = 0,
    state = plant_plot_module.plant_state.wither,
    remain_time = 0,
    need_water = false,
    need_fertilize = false,
    npc_water_id = 0,
    npc_water_time = 0,
    npc_water_crop_name = nil,
    fertilize_config_id = 0
  }
  local crop_config = plant_plot_module:get_crop_config(pinfo.SeedConfigId)
  if crop_config ~= nil then
    info.current_round = pinfo.Round
    info.total_round = crop_config.growthround
    if plant_plot_module:is_crop_matured(crop_config, info.config_id) then
      info.state = plant_plot_module.plant_state.mature
    else
      info.remain_time = plant_plot_module:get_crop_remain_time(crop_config, info.config_id, info.current_round)
      info.state = 0 < info.remain_time and plant_plot_module.plant_state.grow or plant_plot_module.plant_state.wither
    end
    if info.state == plant_plot_module.plant_state.grow then
      info.need_water = pinfo.WaterStatus ~= 0
      info.need_fertilize = pinfo.FertilizationStatus == 0
    end
    if pinfo.LastNpcWateringId ~= 0 then
      info.npc_water_id = pinfo.LastNpcWateringId
      info.npc_water_time = pinfo.LastNpcWateringTime
      info.npc_water_crop_name = crop_config.name
    end
    if pinfo.FertilizationStatus ~= 0 then
      info.fertilize_config_id = plant_plot_module:get_fertilizer_config_id(pinfo.FertilizationStatus)
    end
  end
  return info
end

function plant_plot_module:summarize_crop_stat(crop_stat_guid)
  local crop_guids = list_to_table(CsCropStatManagerUtil.GetManagedCropGuidsByPanelGuid(crop_stat_guid))
  local pest_guids = CsFarmingUtil.GetPestGuidsByPanelGuid(crop_stat_guid)
  local result = {
    crop_summary = {},
    plot_count = 0,
    need_water = 0,
    need_fertilize = 0,
    need_deinsect = pest_guids.Count,
    npc_water_summary = {}
  }
  for i, guid in ipairs(crop_guids) do
    local info = plant_plot_module:get_crop_info(guid)
    if info ~= nil then
      result.plot_count = result.plot_count + 1
      if info.need_water then
        result.need_water = result.need_water + 1
      end
      if info.need_fertilize then
        result.need_fertilize = result.need_fertilize + 1
      end
      local key = plant_plot_module:get_summary_key(info)
      if result.crop_summary[key] == nil then
        info.count = 0
        result.crop_summary[key] = info
      end
      result.crop_summary[key].count = result.crop_summary[key].count + 1
    end
  end
  return result
end

function plant_plot_module:get_summary_key(info)
  return tostring(info.config_id) .. "#" .. tostring(info.state) .. "#" .. tostring(info.fertilize_config_id) .. "#" .. tostring(info.current_round) .. "#" .. tostring(info.remain_time)
end

function plant_plot_module:get_crop_config(seed_id)
  local cfg = ExcelDataUtil.get_value(typeof(BCropPlantCfg), seed_id)
  return cfg
end

function plant_plot_module:is_crop_matured(crop_config, config_id)
  if not crop_config or not config_id then
    return false
  end
  if crop_config.fruitplantidlist then
    for i = 0, crop_config.fruitplantidlistLength do
      local planet_config_id = crop_config:fruitplantidlist(i)
      if planet_config_id == config_id then
        return true
      end
    end
  end
  return false
end

function plant_plot_module:get_crop_remain_time(crop_config, config_id, current_round)
  if not crop_config or not config_id then
    return 0
  end
  if current_round == 0 then
    for i = 0, crop_config.stageseedlingidlistLength do
      if crop_config:stageseedlingidlist(i) == config_id then
        return crop_config.stageseedlingidlistLength - i
      end
    end
  else
    for i = 0, crop_config.nonfirstroundseedlingidlistLength do
      if crop_config:nonfirstroundseedlingidlist(i) == config_id then
        return crop_config.nonfirstroundseedlingidlistLength - i
      end
    end
  end
  return 0
end

function plant_plot_module:get_fertilizer_config_id(fertilizer_status)
  local cfg_type = plant_plot_module.fertilizer_cfg_type[fertilizer_status]
  if cfg_type == nil then
    return 0
  end
  local cfg_table = ExcelDataUtil.get_table(typeof(BFertilizerTypeCfg))
  if cfg_table == nil then
    return 0
  end
  for _, cfg in pairs(cfg_table) do
    if cfg.effecttype == cfg_type then
      return cfg.id
    end
  end
  return 0
end

function plant_plot_module:get_care_record_data(plant_plot_guid)
  local record_list = plant_plot_module:_get_record_list(plant_plot_guid)
  if #record_list == 0 then
    return record_list
  end
  local server_now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
  local today_start = server_now - CsUIUtil.SecondsFromServerLocalMidnight()
  local group_map = {}
  for _, record in ipairs(record_list) do
    if plant_plot_module:_care_record_valid(record, true, false) then
      local ts = record.CareTimestamp
      local day_offset = math.floor((ts - today_start) / 86400)
      local day_key = tostring(day_offset)
      if group_map[day_key] == nil then
        local is_today = day_offset == 0
        local date_label
        if is_today then
          date_label = UIUtil.get_text_by_id("CropManagement_Helplog_Title")
        else
          date_label = TextMapFormatUtil.FormatDateYMD(TimeUtil.ChangeServerUtcTimeToServerLocalTime(ts))
        end
        group_map[day_key] = {
          date_label = date_label,
          is_today = is_today,
          timestamp = day_offset,
          records = {}
        }
      end
      table.insert(group_map[day_key].records, {
        care_type = record.CareType,
        care_timestamp = ts,
        caretaker_name = record.CaretakerName,
        player_uid = record.PlayerUid,
        npc_cfg_id = record.NpcCfgId,
        care_count = record.CareCount
      })
    end
  end
  local result = {}
  for _, group in pairs(group_map) do
    table.sort(group.records, function(a, b)
      return a.care_timestamp > b.care_timestamp
    end)
    table.insert(result, group)
  end
  table.sort(result, function(a, b)
    return a.timestamp > b.timestamp
  end)
  return result
end

function plant_plot_module:get_last_care_data(plant_plot_guid, include_npc, only_today)
  local record_list = plant_plot_module:_get_record_list(plant_plot_guid)
  if record_list == nil or #record_list == 0 then
    return nil
  end
  local latest
  for _, record in ipairs(record_list) do
    if plant_plot_module:_care_record_valid(record, include_npc, only_today) and (latest == nil or record.CareTimestamp > latest.CareTimestamp) then
      latest = record
    end
  end
  if latest == nil then
    return nil
  end
  return {
    care_type = latest.CareType,
    care_timestamp = latest.CareTimestamp,
    caretaker_name = latest.CaretakerName,
    player_uid = latest.PlayerUid
  }
end

function plant_plot_module:_care_record_valid(record, include_npc, only_today)
  local is_npc = record.NpcCfgId ~= nil and record.NpcCfgId ~= 0
  if is_npc then
    if not include_npc then
      return false
    end
  else
    local uid = record.PlayerUid
    local local_player_uid = player_module:get_player_uid()
    if uid == player_module:get_scene_owner_uid() then
      return false
    end
    local is_friend = uid ~= nil and 0 < uid and uid ~= local_player_uid and (CsSocialModuleUtil.IsFirend(uid) or CsSocialModuleUtil.IsPasserbyFriend(uid))
    if not is_friend and uid ~= local_player_uid then
      return false
    end
  end
  if only_today then
    local server_now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
    local today_4am_start = server_now - CsUIUtil.SecondsToPre4AM()
    return today_4am_start <= record.CareTimestamp
  end
  return true
end

function plant_plot_module:_get_record_list(plant_plot_guid)
  local record_info = EntityUtil.get_crop_care_record_info_by_guid(plant_plot_guid)
  if record_info == nil or record_info.CropCareRecordList == nil then
    return {}
  end
  return list_to_table(record_info.CropCareRecordList)
end

function plant_plot_module:set_player_name_and_head(player_uid, img_head, load_proxy, txt_name, tip_text_id)
  local player_name
  if social_module:is_friend(player_uid) then
    local has_get, friend_info = CsSocialModuleUtil.TryGetSocialPlayerInfo(player_uid)
    if has_get and friend_info then
      player_name = friend_info.Nickname
      self:_set_player_head_with_avatar_id(friend_info.AvatarId, img_head, load_proxy)
    end
  elseif CsSocialModuleUtil.IsPasserbyFriend(player_uid) then
    local passer_friend_info = CsSocialModuleUtil.GetPasserByBriefInfoByUid(player_uid)
    if passer_friend_info then
      player_name = passer_friend_info.Nickname
      self:_set_player_head_with_avatar_id(1, img_head, load_proxy)
    end
  elseif player_uid == player_module:get_player_uid() then
    player_name = player_module:get_player_name()
    local player_data = player_module:get_player_data()
    if player_data and player_data.playerServerData and player_data.playerServerData.AvatarID then
      self:_set_player_head_with_avatar_id(player_data.playerServerData.AvatarID, img_head, load_proxy)
    else
      self:_set_player_head_with_avatar_id(1, img_head, load_proxy)
    end
  end
  if txt_name and player_name then
    if tip_text_id then
      UIUtil.set_text_by_id(txt_name, tip_text_id, player_name)
    else
      UIUtil.set_text(txt_name, player_name)
    end
  end
end

function plant_plot_module:_set_player_head_with_avatar_id(avatar_id, img_head, load_proxy)
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if head_cfg then
    UIUtil.set_image(img_head, head_cfg.respath, load_proxy)
  else
    head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), 1)
    if head_cfg then
      UIUtil.set_image(img_head, head_cfg.respath, load_proxy)
    end
  end
end

function plant_plot_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

return plant_plot_module
