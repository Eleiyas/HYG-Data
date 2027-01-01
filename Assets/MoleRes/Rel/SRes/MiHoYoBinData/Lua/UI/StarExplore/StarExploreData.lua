star_explore_module = star_explore_module or {}
local item_rank_cache = {}

local function get_item_rank(config_id)
  local cached = item_rank_cache[config_id]
  if cached then
    return cached
  end
  local cfg = ExcelDataUtil.get_value(typeof(BItemCfg), config_id)
  if is_null(cfg) then
    return 0
  end
  local rank = cfg.rank or 0
  item_rank_cache[config_id] = rank
  return rank
end

local function compare_collect_data(a, b)
  if a.IsNew ~= b.IsNew then
    return a.IsNew
  end
  return get_item_rank(a.ConfigId) > get_item_rank(b.ConfigId)
end

function star_explore_module:get_up_item_datas()
  self._up_datas = {}
  local cur_island_data = CsStarExplorePrepareModuleUtil.GetCurIslandData()
  if not is_null(cur_island_data) then
    local star_sea_coin_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), back_bag_module.coin_type.star_sea_coin)
    local token_progress = cur_island_data.DriftStarProgress
    local token_data = {
      name = star_sea_coin_cfg.name,
      icon = star_sea_coin_cfg.icon,
      progress = token_progress,
      config_id = back_bag_module.coin_type.star_sea_coin
    }
    if not_null(token_progress) and token_progress.Goal > 0 then
      table.insert(self._up_datas, token_data)
    end
    if not_null(cur_island_data.NormalChestProgress) and cur_island_data.NormalChestProgress and 0 < cur_island_data.NormalChestProgress.Goal then
      local box_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), 10517)
      local box_data = {
        name = box_cfg.name,
        icon = box_cfg.icon,
        progress = cur_island_data.NormalChestProgress,
        config_id = 10517
      }
      table.insert(self._up_datas, box_data)
    end
    if not_null(cur_island_data.AdvancedChestProgress) and cur_island_data.AdvancedChestProgress and 0 < cur_island_data.AdvancedChestProgress.Goal then
      local box_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), 10518)
      local box_data = {
        name = box_cfg.name,
        icon = box_cfg.icon,
        progress = cur_island_data.AdvancedChestProgress,
        config_id = 10518
      }
      table.insert(self._up_datas, box_data)
    end
  end
  return self._up_datas
end

function star_explore_module:get_down_item_datas()
  self._down_datas = {}
  self._npc_datas = {}
  local collect_data = CsStarExploreModuleUtil.GetCollectData() or {}
  local collect_data_list = list_to_table(collect_data)
  for _, data in pairs(collect_data_list) do
    if data.IsNpcGiven then
      table.insert(self._npc_datas, data)
    else
      table.insert(self._down_datas, data)
    end
  end
  table.sort(self._npc_datas, compare_collect_data)
  table.sort(self._down_datas, compare_collect_data)
  return self._npc_datas, self._down_datas
end

function star_explore_module:get_left_item_data()
  local progress = CsStarExploreModuleUtil.GetStarSeaProgress()
  return progress
end

function star_explore_module:set_all_item_count()
  local collectors = list_to_table(CsStarExploreModuleUtil.GetTotalCollectData()) or {}
  local collect_item_count = 0
  for _, collector in pairs(collectors) do
    local data_list = dic_to_table(collector.Items) or {}
    for _, data in pairs(data_list) do
      collect_item_count = collect_item_count + data.Count
    end
  end
  star_explore_module._collect_item_count_by_tag = dic_to_table(CsStarExploreModuleUtil.GetCollectItemCountByTag()) or {}
  star_explore_module._collect_item_count = collect_item_count
end

function star_explore_module:get_right_item_datas()
  local right_datas = {}
  local npc_gift_datas = {}
  local npc_gift_data_by_id = {}
  local npc_collector_id_set = {}
  local has_player_row = false
  local player_uid = player_module.get_player_uid()
  local npc_list = list_to_table(star_explore_module:get_left_item_data().NpcList)
  local collectors = list_to_table(CsStarExploreModuleUtil.GetTotalCollectData()) or {}
  for _, collector in pairs(collectors) do
    local collector_id = collector.CollectId
    local is_player_collector = collector:IsPlayerCollect()
    local data_list = dic_to_table(collector.Items) or {}
    local collector_to_datas = {}
    for _, data in pairs(data_list) do
      if data.IsNpcGiven then
        local gift_npc_id = data.GiverNpcId
        local npc_gift_data = npc_gift_data_by_id[gift_npc_id]
        if not npc_gift_data then
          npc_gift_data = {
            collector_id = gift_npc_id,
            data = {}
          }
          npc_gift_data_by_id[gift_npc_id] = npc_gift_data
          table.insert(npc_gift_datas, npc_gift_data)
        end
        table.insert(npc_gift_data.data, data)
      else
        table.insert(collector_to_datas, data)
      end
    end
    if 0 < #collector_to_datas then
      table.sort(collector_to_datas, compare_collect_data)
      table.insert(right_datas, {
        collector_id = collector_id,
        data = collector_to_datas,
        is_player = is_player_collector
      })
      if is_player_collector then
        has_player_row = true
      else
        npc_collector_id_set[collector_id] = true
      end
    end
  end
  for _, npc_gift_data in ipairs(npc_gift_datas) do
    table.sort(npc_gift_data.data, compare_collect_data)
  end
  if not has_player_row then
    table.insert(right_datas, {
      collector_id = player_uid,
      data = {},
      is_player = true
    })
  end
  for _, npc_id in pairs(npc_list) do
    if not npc_collector_id_set[npc_id] then
      table.insert(right_datas, {
        collector_id = npc_id,
        data = {},
        is_player = false
      })
      npc_collector_id_set[npc_id] = true
    end
  end
  
  local function compare_collector_data(a, b)
    return a.collector_id > b.collector_id
  end
  
  table.sort(right_datas, compare_collector_data)
  table.sort(npc_gift_datas, compare_collector_data)
  return right_datas, npc_gift_datas
end

function star_explore_module:get_cur_play_anim_index()
  return star_explore_module._cur_play_anim_index
end

function star_explore_module:set_cur_play_anim_index(index)
  star_explore_module._cur_play_anim_index = index
end

function star_explore_module:get_all_galaxy_datas()
  return dic_to_table(CsStarExplorePrepareModuleUtil.GetAllGalaxyData()) or {}
end

return star_explore_module
