item_module = item_module or {}

function item_module:register_cmd_handler()
  item_module:un_register_cmd_handler()
  self._tbl_rep = {}
  self._tbl_rep[PlayEateRsp] = pack(self, item_module._handle_play_eate_rep)
  self._tbl_rep[MakeByRecipeRsp] = pack(self, item_module._handle_make_by_recipe_rep)
  self._tbl_rep[NChooseKBoxRsp] = pack(self, item_module._handle_n_choose_k_box_rsp)
  self._tbl_rep[ItemOwnedStateNotify] = pack(self, item_module._handle_item_owned_state_notify)
  for k, v in pairs(self._tbl_rep) do
    NetHandlerIns:register_cmd_handler(k, v)
  end
end

function item_module:un_register_cmd_handler()
  if self._tbl_rep == nil then
    return
  end
  for k, v in pairs(self._tbl_rep) do
    NetHandlerIns:unregister_cmd_handler(k)
  end
end

function item_module:_handle_play_eate_rep(data)
  if data then
    if data.Retcode == 0 then
      local id_cfg = item_module:get_id_cfg_by_id(data.EateInfor.ItemConfID)
      if id_cfg then
        if TagUtil.config_has_tag(data.EateInfor.ItemConfID, EntityTagTags.Tags.cfunction_taskitem) or item_module:item_is_recipe(data.EateInfor.ItemConfID) then
          if 0 < data.EateInfor.Count then
            red_point_module:record_with_id(red_point_module.red_point_type.diy_card_book, data.EateInfor.ItemConfID)
            item_module:play_recipe_anim({
              data.EateInfor.ItemConfID
            })
          end
        else
          item_module:auto_use_recipe()
        end
      end
    elseif data.Retcode == 602 then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("BagCountIsMax_UseItem"))
    end
  end
end

item_module.N_CHOOSE_K_EFFECT_TYPE = "ITEM_USE_EFFECT_OPEN_N_CHOOSE_K_BOX"
item_module.RANDOM_BOX_EFFECT_TYPE = "ITEM_USE_EFFECT_OPEN_RANDOM_BOX"

function item_module:get_n_choose_k_box_cfg(box_id)
  if box_id == nil or box_id <= 0 then
    return 0, 1
  end
  local use_cfg = ExcelDataUtil.get_value(typeof(BItemUseCfg), box_id)
  if use_cfg == nil then
    Logger.LogWarning(string.format("[ItemNet] 宝箱 %s 没有 itemusecfg 行,拿不到随机池与 k", tostring(box_id)))
    return 0, 1
  end
  if use_cfg.effecttype ~= item_module.N_CHOOSE_K_EFFECT_TYPE then
    Logger.LogWarning(string.format("[ItemNet] 宝箱 %s 的 effecttype=%s 不是 %s,仍按 effectparams 兜底解析", tostring(box_id), tostring(use_cfg.effecttype), item_module.N_CHOOSE_K_EFFECT_TYPE))
  end
  local parts = lua_str_split(use_cfg.effectparams or "", ",")
  local pool_id = tonumber(parts[1]) or 0
  local choose_k = math.max(1, math.floor(tonumber(parts[2]) or 1))
  return pool_id, choose_k
end

function item_module:get_n_choose_k_box_candidates(box_id)
  local items = {}
  local pool_id = self:get_n_choose_k_box_cfg(box_id)
  if pool_id <= 0 then
    return items
  end
  local pool = (ExcelDataUtil.get_table(typeof(BRandomPoolCfg)) or {})[pool_id]
  if pool == nil then
    Logger.LogWarning(string.format("[ItemNet] 随机池 %s 在 BRandomPoolCfg 里找不到(本地 Excel 数据是否已同步?)", tostring(pool_id)))
    return items
  end
  local seen = {}
  for _, row in ipairs(pool) do
    local config_id = row.configid
    if seen[config_id] then
      Logger.LogWarning(string.format("[ItemNet] 随机池 %s 里 configid %s 重复,N选K 池内必须唯一,只保留第一行", tostring(pool_id), tostring(config_id)))
    else
      seen[config_id] = true
      local cfg = item_module:get_cfg_by_id(config_id)
      table.insert(items, {
        config_id = config_id,
        num = row.num,
        rank = cfg and cfg.rank or 0,
        order = #items + 1
      })
    end
  end
  table.sort(items, function(a, b)
    if a.rank ~= b.rank then
      return a.rank > b.rank
    end
    return a.order < b.order
  end)
  return items
end

function item_module:n_choose_k_box_req(item_guid, item_num, selected_config_ids)
  if item_guid == nil or item_guid == 0 then
    Logger.LogError("[ItemNet] n_choose_k_box_req: item_guid 为空")
    return false
  end
  local req = NetHandlerIns:create_cmd(NChooseKBoxReq)
  req.ItemGuid = item_guid
  req.ItemNum = math.max(1, item_num or 1)
  for _, cfg_id in ipairs(selected_config_ids or {}) do
    req.SelectedConfigIdList:Add(cfg_id)
  end
  NetHandlerIns:send_msg(req)
  return true
end

function item_module:_handle_n_choose_k_box_rsp(rsp)
  if is_null(rsp) then
    return
  end
  local result = {
    retcode = rsp.Retcode,
    item_config_id = rsp.ItemConfigId,
    item_num = rsp.ItemNum,
    choose_k = rsp.ChooseK,
    obtainable_candidate_count = rsp.ObtainableCandidateCount,
    candidates = {},
    granted_items = {}
  }
  if not is_null(rsp.CandidateList) then
    local candidates = list_to_table(rsp.CandidateList) or {}
    for _, candidate in ipairs(candidates) do
      local item_data = candidate.ItemData
      if not is_null(item_data) then
        table.insert(result.candidates, {
          config_id = item_data.ItemConfigId,
          num = item_data.Count,
          is_obtainable = candidate.IsObtainable == true
        })
      end
    end
  end
  if rsp.Retcode == 0 and not is_null(rsp.GrantedItems) and not is_null(rsp.GrantedItems.RewardItemList) then
    local rewards = list_to_table(rsp.GrantedItems.RewardItemList) or {}
    for _, reward in ipairs(rewards) do
      table.insert(result.granted_items, {
        config_id = reward.ItemConfigId,
        num = reward.Count
      })
    end
  end
  lua_event_module:send_event(lua_event_module.event_type.on_n_choose_k_box_rsp, result)
end

local function copy_scene_entity_count(count)
  if is_null(count) then
    return {
      dropped = 0,
      player_placed = 0,
      map_editor_placed = 0,
      other = 0
    }
  end
  return {
    dropped = count.Dropped or 0,
    player_placed = count.PlayerPlaced or 0,
    map_editor_placed = count.MapEditorPlaced or 0,
    other = count.Other or 0
  }
end

function item_module:_handle_item_owned_state_notify(notify)
  if is_null(notify) then
    return
  end
  local is_full_sync = notify.IsFullSync == true
  if is_full_sync or self._item_owned_states == nil then
    self._item_owned_states = {}
  end
  local changed_ids = {}
  if not is_null(notify.StateList) then
    local states = list_to_table(notify.StateList) or {}
    for _, state in ipairs(states) do
      local config_id = state.ConfigId
      if config_id ~= nil and 0 < config_id then
        self._item_owned_states[config_id] = {
          config_id = config_id,
          main_land = copy_scene_entity_count(state.MainLand),
          room = copy_scene_entity_count(state.Room),
          is_learned = state.IsLearned == true,
          is_obtain_once_obtained = state.IsObtainOnceObtained == true
        }
        table.insert(changed_ids, config_id)
      end
    end
  end
  if is_full_sync then
    self._item_owned_state_full_synced = true
  end
  lua_event_module:send_event(lua_event_module.event_type.on_item_owned_state_changed, changed_ids, is_full_sync)
end

function item_module:clear_item_owned_states()
  self._item_owned_states = nil
  self._item_owned_state_full_synced = false
end

function item_module:is_item_owned_state_full_synced()
  return self._item_owned_state_full_synced == true
end

function item_module:get_item_owned_state(config_id)
  if self._item_owned_states == nil or config_id == nil then
    return nil
  end
  return self._item_owned_states[config_id]
end

function item_module:is_item_obtain_once_obtained(config_id)
  local state = self:get_item_owned_state(config_id)
  return state ~= nil and state.is_obtain_once_obtained == true
end

function item_module:is_item_learned_by_server(config_id)
  local state = self:get_item_owned_state(config_id)
  return state ~= nil and state.is_learned == true
end

function item_module:get_item_scene_entity_count(config_id, scene)
  local state = self:get_item_owned_state(config_id)
  if state == nil then
    return 0
  end
  
  local function sum(count)
    if count == nil then
      return 0
    end
    return count.dropped + count.player_placed + count.map_editor_placed + count.other
  end
  
  if scene == "main_land" then
    return sum(state.main_land)
  elseif scene == "room" then
    return sum(state.room)
  end
  return sum(state.main_land) + sum(state.room)
end

function item_module:set_auto_learn_secretly(auto_learn_secretly)
  self._auto_learn_secretly = auto_learn_secretly
end

function item_module:play_eate_req(item_data, count)
  if count == nil then
    count = 1
  end
  if is_null(item_data) or count <= 0 or count > item_data.Count then
    return
  end
  local data = {
    PlayGUID = player_module:get_player_data().PlayerGuid,
    ItemGUID = item_data.GUID,
    ItemConfID = item_data.ConFigID,
    Count = count
  }
  NetHandlerIns:send_data(PlayEateReq, data)
end

function item_module:use_card_item_req(item_data, count)
  if count == nil then
    count = 1
  end
  if is_null(item_data) or count <= 0 or count > item_data.Count then
    return
  end
  CsPacketModuleUtil.UseCardItemReq(item_data.GUID, count)
end

function item_module:use_card_items_req(item_list)
  if item_list == nil then
    return
  end
  local guid_list = {}
  for _, item_data in ipairs(item_list) do
    if not is_null(item_data) then
      table.insert(guid_list, item_data.GUID)
    end
  end
  if #guid_list <= 0 then
    return
  end
  CsPacketModuleUtil.UseCardItemsReq(guid_list)
end

function item_module:_clear_pending_make()
  self._pending_make_recipe_id = nil
  self._pending_make_count = nil
end

function item_module:_take_pending_make_count(recipe_id)
  local pending_count
  if self._pending_make_recipe_id == recipe_id then
    pending_count = self._pending_make_count
  end
  self:_clear_pending_make()
  return pending_count
end

function item_module:make_by_recipe_req(cfg_id, count)
  if count == nil or count <= 0 then
    count = 1
  end
  self._pending_make_recipe_id = cfg_id
  self._pending_make_count = count
  local data = {RecipeID = cfg_id, Count = count}
  NetHandlerIns:send_data(MakeByRecipeReq, data)
end

function item_module:_handle_make_by_recipe_rep(rep)
  local pending_count = self:_take_pending_make_count(rep and rep.RecipeID)
  if rep and rep.Retcode == 0 then
    local is_has, save_value = CsMemoryManagerUtil.TryGetGlobalBoolValue(562949953421316)
    if not (is_has ~= nil and is_has) or not save_value then
      CsMemoryManagerUtil.TrySetGlobalBoolValue(562949953421316, true)
    end
    CsMemoryManagerUtil.TryPlusGlobalIntValue(562949953421462)
    CsMemoryManagerUtil.TryPlusGlobalIntValue(562949953421463)
    AqibaoCreation.CreateFromCrafting()
    if tracking_module:is_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.recipe, rep.RecipeID) then
      tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.recipe, rep.RecipeID, false, false)
      tracking_module:set_cur_track_type(tracking_module.track_type.memo)
    end
    local used_count = rep.Count and 0 < rep.Count and rep.Count or pending_count
    if used_count ~= nil and 0 < used_count then
      recipe_module:add_recipe_use_times(rep.RecipeID, used_count)
    else
      Logger.LogError(string.format("MakeByRecipeRsp missing Count and no matching pending request, skip UseTimes increment. RecipeID=%s", tostring(rep.RecipeID)))
    end
  elseif rep.Retcode == 602 then
    UIUtil.show_tips_by_text_id("Packet_NumIsMax_CatchInsect")
  end
  red_point_module:record_with_id(red_point_module.red_point_type.diy_card_book, rep.RecipeID * 10)
  lua_event_module:send_event(lua_event_module.event_type.recipe_make_success, rep.Retcode == 0)
end

return item_module or {}
