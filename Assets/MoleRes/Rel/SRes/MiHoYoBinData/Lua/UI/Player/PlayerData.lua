player_module = player_module or {}

function player_module:get_player_data()
  if is_null(self._player_data) then
    self._player_data = CsPlayerModuleUtil.playerData
  end
  return self._player_data
end

function player_module:get_player_input()
  if is_null(self._player_input) then
    self._player_input = InputManagerIns:get_player_input_component()
  end
  return self._player_input
end

function player_module:get_can_equip_tool()
  return CsGameplayUtilitiesPermissionUtil.GetPermissionOfOperation(PlayerOpType.EquipItem)
end

function player_module:get_player_uid()
  return player_module:get_player_data().uid
end

function player_module:get_player_guid()
  return player_module:get_player_data().PlayerGuid
end

function player_module:get_player_name()
  return player_module:get_player_data().playerServerData.NameID
end

local SECONDS_PER_HOUR = 3600

function player_module:get_rename_cd_remain_sec()
  local player_data = player_module:get_player_data()
  if is_null(player_data) or is_null(player_data.playerServerData) then
    return 0
  end
  local next_rename_time = tonumber(player_data.playerServerData.NextRenameTime) or 0
  if next_rename_time <= 0 then
    return 0
  end
  local now = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
  return math.max(0, next_rename_time - now)
end

function player_module:is_rename_in_cooldown()
  return player_module:get_rename_cd_remain_sec() > 0
end

function player_module:get_rename_cd_remain_hours()
  local remain_sec = player_module:get_rename_cd_remain_sec()
  if remain_sec <= 0 then
    return 0
  end
  return math.max(1, math.ceil(remain_sec / SECONDS_PER_HOUR))
end

function player_module:format_rename_cd_tips()
  local hours = player_module:get_rename_cd_remain_hours()
  if hours <= 0 then
    return nil
  end
  return UIUtil.get_text_by_id("PLAYER_INFO_TIPS", hours)
end

function player_module:get_mainland_rename_cd_remain_sec()
  local player_data = player_module:get_player_data()
  if is_null(player_data) or is_null(player_data.playerServerData) then
    return 0
  end
  local next_rename_time = tonumber(player_data.playerServerData.NextRenameMainlandTime) or 0
  if next_rename_time <= 0 then
    return 0
  end
  return math.max(0, next_rename_time - CsServerTimeModuleUtil.ServerUtcNowTimeStamp())
end

function player_module:format_mainland_rename_cd_tips()
  local remain_sec = player_module:get_mainland_rename_cd_remain_sec()
  if remain_sec <= 0 then
    return nil
  end
  return UIUtil.get_text_by_id("Road_Name_Confirm12", UIUtil.format_left_time(remain_sec))
end

function player_module:sync_rename_nick_rsp(server_data)
  if is_null(server_data) then
    return
  end
  local player_data = player_module:get_player_data()
  if is_null(player_data) or is_null(player_data.playerServerData) then
    return
  end
  if server_data.Retcode == 0 and server_data.Name and server_data.Name ~= "" then
    player_data.playerServerData.NameID = server_data.Name
  end
  local next_rename_time = tonumber(server_data.NextRenameTime)
  if next_rename_time and 0 < next_rename_time then
    player_data.playerServerData.NextRenameTime = next_rename_time
  end
end

function player_module:get_scene_owner_uid()
  return CsGameplayUtilitiesPlayerUtil.GetSceneOwnerUid()
end

function player_module:is_local_player_scene_owner()
  return CsGameplayUtilitiesPlayerUtil.IsLocalPlayerSceneOwner()
end

function player_module:get_player_count()
  return CsGameplayUtilitiesPlayerUtil.GetPlayerCountInScene()
end

function player_module:check_local_player_network_status(network_status)
  return CsGameplayUtilitiesPlayerUtil.CheckLocalPlayerNetworkStatus(network_status)
end

function player_module:get_cur_hand_in_item_guid()
  return player_module:get_player_data():GetCurHandInItemGuid()
end

function player_module:get_all_tool()
  if self._tbl_all_tools == nil then
    local player_data = player_module:get_player_data()
    if not is_null(player_data) then
      self._tbl_all_tools = list_to_table(player_data:GetCurHandInTypeQuickItemList())
    end
  end
  local ret_tbl = {}
  for i, v in ipairs(self._tbl_all_tools or {}) do
    ret_tbl[i] = v
  end
  return ret_tbl
end

function player_module:get_cur_equip_tool_index()
  if self._cur_equip_tool_index <= 0 then
    local player_data = player_module:get_player_data()
    local all_tools = player_module:get_all_tool()
    if not is_null(player_data) then
      self._cur_equip_tool_index = 0
      local cur_tool_guid = player_data:GetCurHandInItemGuid()
      local cur_config_id = 0
      if cur_tool_guid == 0 then
        cur_config_id = CsToolUtil.GetCurrentToolConfigId(player_module:get_player_guid()) or 0
      end
      local config_fallback
      for i, v in pairs(all_tools) do
        if cur_tool_guid ~= 0 and v.ItemGuid == cur_tool_guid then
          self._cur_equip_tool_index = i
          break
        end
        if cur_tool_guid == 0 and cur_config_id ~= 0 and not v.BareSlot and v.ConfigId == cur_config_id then
          if v.ItemGuid == 0 then
            self._cur_equip_tool_index = i
            config_fallback = nil
            break
          elseif config_fallback == nil then
            config_fallback = i
          end
        end
        if cur_tool_guid == 0 and cur_config_id == 0 and v.BareSlot then
          self._cur_equip_tool_index = i
          break
        end
      end
      if self._cur_equip_tool_index == 0 and config_fallback then
        self._cur_equip_tool_index = config_fallback
      end
    end
  end
  return self._cur_equip_tool_index or 0
end

function player_module:get_cur_equip_item()
  local player_data = player_module:get_player_data()
  if not is_null(player_data) then
    return player_data.equipItem
  end
  return nil
end

function player_module:get_tbl_have_tools()
  if self._tbl_have_tools == nil then
    self._tbl_have_tools = {}
    local all_tools = player_module:get_all_tool()
    for _, v in ipairs(all_tools) do
      if v.ConfigId ~= 0 then
        table.insert(self._tbl_have_tools, v)
      end
    end
  end
  return self._tbl_have_tools
end

function player_module:set_last_equip_make_guid(make_guid)
  if make_guid and 0 < make_guid and self._last_equip_make_guid ~= make_guid then
    self._last_equip_make_guid = make_guid
  end
end

function player_module:get_last_equip_make_guid()
  return self._last_equip_make_guid or 0
end

function player_module:set_need_show_strength_ui_state(is_need_show)
  self._is_need_show_strength_ui = is_need_show or false
end

function player_module:get_need_show_strength_ui_state()
  return self._is_need_show_strength_ui or false
end

function player_module:get_player_pos_new()
  local is_get, x, y, z = EntityUtil.try_get_entity_position_by_guid(EntityUtil.get_player_entity_guid())
  if is_get then
    return x, y, z
  end
  return 0, 0, 0
end

return player_module or {}
