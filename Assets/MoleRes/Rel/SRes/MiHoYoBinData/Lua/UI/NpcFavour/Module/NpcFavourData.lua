npc_favour_module = npc_favour_module or {}

function npc_favour_module:_load_favour_level_cfgs()
  self._favour_level_cfgs = {}
  self._favour_all_exp = {}
  self._favor_max_lv = {}
  local cfgs = ExcelDataUtil.get_table(typeof(BFavorLevelCfg)) or {}
  for k, v in pairs(cfgs) do
    local id = tonumber(k)
    local sub_data = {}
    local max_lv = 0
    for _, vv in pairs(v) do
      table.insert(sub_data, vv)
      max_lv = math.max(max_lv, vv.favorlevel)
    end
    table.sort(sub_data, function(a, b)
      return a.favorlevel < b.favorlevel
    end)
    local all_exp = 0
    for _, cfg in ipairs(sub_data) do
      if cfg and cfg.favorlevel ~= max_lv then
        all_exp = all_exp + cfg.favorupexp
      end
    end
    self._favour_all_exp[id] = all_exp
    self._favor_max_lv[id] = max_lv
    self._favour_level_cfgs[id] = sub_data
  end
end

function npc_favour_module:get_npc_favour_level_cfg(level, npc_id)
  if not self._favour_level_cfgs then
    self:_load_favour_level_cfgs()
  end
  local favor_type = 1
  if npc_id then
    local npc_cfg = npc_module:get_npc_cfg(npc_id)
    if npc_cfg then
      favor_type = npc_cfg.favortype
    end
  end
  return self._favour_level_cfgs[favor_type][level]
end

function npc_favour_module:get_relation_establish_text(npc_id, level)
  local favour_cfg = self:get_npc_favour_level_cfg(level, npc_id)
  if not favour_cfg then
    return nil
  end
  local range_start_cfg = self:get_npc_favour_range_start_cfg(favour_cfg.favorlevelrange, npc_id) or favour_cfg
  local title_desc = self:_get_favor_title_desc(range_start_cfg)
  if not string.is_valid(title_desc) then
    return nil
  end
  local npc_cfg = npc_module:get_npc_cfg(npc_id)
  local npc_name = npc_cfg and npc_cfg.name or ""
  return self:_format_relation_establish_text(title_desc, npc_name, range_start_cfg.favortitle)
end

function npc_favour_module:get_npc_favour_range_start_cfg(favorlevelrange, npc_id)
  if not self._favour_level_cfgs then
    self:_load_favour_level_cfgs()
  end
  local favor_type = 1
  if npc_id then
    local npc_cfg = npc_module:get_npc_cfg(npc_id)
    if npc_cfg then
      favor_type = npc_cfg.favortype
    end
  end
  local sub_data = self._favour_level_cfgs[favor_type]
  if not sub_data then
    return nil
  end
  for _, cfg in ipairs(sub_data) do
    if cfg.favorlevelrange == favorlevelrange then
      return cfg
    end
  end
  return nil
end

function npc_favour_module:_get_favor_title_desc(favour_cfg)
  local is_success, title_desc = pcall(function()
    return favour_cfg.favortitledesc
  end)
  if is_success then
    return title_desc
  end
  return nil
end

function npc_favour_module:_format_relation_establish_text(format_text, npc_name, relation_name)
  local args = {
    npc_name or "",
    relation_name or ""
  }
  return format_text:gsub("%[#(%d+)%]", function(idx)
    return tostring(args[tonumber(idx) + 1] or "")
  end)
end

function npc_favour_module:get_npc_all_favor_exp(npc_id)
  if not self._favour_all_exp then
    self:_load_favour_level_cfgs()
  end
  local favor_type = 1
  if npc_id then
    local npc_cfg = npc_module:get_npc_cfg(npc_id)
    if npc_cfg then
      favor_type = npc_cfg.favortype
    end
  end
  return self._favour_all_exp[favor_type]
end

function npc_favour_module:get_npc_max_lv(npc_id)
  if not self._favor_max_lv then
    self:_load_favour_level_cfgs()
  end
  local favor_type = 1
  if npc_id then
    local npc_cfg = npc_module:get_npc_cfg(npc_id)
    if npc_cfg then
      favor_type = npc_cfg.favortype
    end
  end
  return self._favor_max_lv[favor_type]
end

function npc_favour_module:get_favor_level_display_text(npc_id)
  local max_lv = self:get_npc_max_lv(npc_id)
  if not max_lv or max_lv <= 0 then
    return ""
  end
  local fav_lv = CsNpcGrowthModuleUtil.GetNpcFavourLv(npc_id)
  if max_lv <= fav_lv then
    return "Max"
  end
  return "Lv." .. tostring(fav_lv)
end

function npc_favour_module:is_favor_max(npc_id, fav_lv)
  local max_lv = self:get_npc_max_lv(npc_id)
  if not max_lv or max_lv <= 0 then
    return false
  end
  return fav_lv >= max_lv
end

function npc_favour_module:get_npc_favor_level_display_text(fav_lv, is_max)
  if is_max then
    return UIUtil.get_text_by_id("Companion_Star_Favor_Map_Lv")
  else
    return tostring(fav_lv)
  end
end

function npc_favour_module:set_favor_level_display(npc_id, state_group, txt_level, txt_key)
  local fav_lv = CsNpcGrowthModuleUtil.GetNpcFavourLv(npc_id)
  local is_max = self:is_favor_max(npc_id, fav_lv)
  local text = self:get_npc_favor_level_display_text(fav_lv, is_max)
  if not is_null(txt_level) then
    if string.is_valid(txt_key) then
      UIUtil.set_text_by_id(txt_level, txt_key, text)
    else
      UIUtil.set_text(txt_level, text)
    end
  end
  if not is_null(state_group) then
    state_group:SetState(is_max and 1 or 0)
  end
end

function npc_favour_module:get_favour_mitai_order_reward_level()
  if not self._favour_level_cfgs then
    self:_load_favour_level_cfgs()
  end
  for _, cfg in ipairs(self._favour_level_cfgs[1]) do
    if cfg.rewardtype == 1 then
      return cfg.favorlevel
    end
  end
  return 999999999
end

function npc_favour_module:get_favour_group_level(group_id)
  if not self._favour_level_cfgs then
    self:_load_favour_level_cfgs()
  end
  local find_cfg
  for _, cfg in ipairs(self._favour_level_cfgs[1]) do
    if cfg.favorlevelrange == group_id and (find_cfg == nil or string.is_valid(cfg.rewarddesc)) then
      find_cfg = cfg
    end
  end
  return find_cfg
end

function npc_favour_module:get_favour_group_level_all_cfg(group_id)
  if not self._favour_level_cfgs then
    self:_load_favour_level_cfgs()
  end
  local find_cfgs = {}
  for _, cfg in ipairs(self._favour_level_cfgs[1]) do
    if cfg.favorlevelrange == group_id then
      table.insert(find_cfgs, cfg)
    end
  end
  return find_cfgs
end

function npc_favour_module:get_favour_type_level_all_cfg(favor_type)
  if not self._favour_level_cfgs then
    self:_load_favour_level_cfgs()
  end
  if self._favour_level_cfgs[favor_type] then
    return self._favour_level_cfgs[favor_type]
  end
  return nil
end

function npc_favour_module:get_favour_progress(npc_id)
  local stage, progress
  local favour_lv = CsNpcGrowthModuleUtil.GetNpcFavourLv(npc_id)
  local cur_favor_level_cfg = npc_favour_module:get_npc_favour_level_cfg(favour_lv, npc_id)
  if cur_favor_level_cfg.favorlevelrange >= 4 then
    stage = cur_favor_level_cfg.favorlevelrange
    progress = 1
  else
    stage = cur_favor_level_cfg.favorlevelrange + 1
    local all_level_cfg = npc_favour_module:get_favour_group_level_all_cfg(cur_favor_level_cfg.favorlevelrange)
    local favour_val = CsNpcGrowthModuleUtil.GetNpcFavour(npc_id)
    local total_favour = 0
    for _, cfg in ipairs(all_level_cfg) do
      if cfg then
        if favour_lv > cfg.favorlevel then
          favour_val = favour_val + cfg.favorupexp
        end
        total_favour = total_favour + cfg.favorupexp
      end
    end
    if total_favour ~= 0 then
      progress = math.min(favour_val / total_favour, 1)
    else
      progress = 1
    end
  end
  return stage, progress
end

function npc_favour_module:_load_favour_level_lock_cfgs()
  self._favour_level_lock_cfgs = {}
  local cfgs = ExcelDataUtil.get_table(typeof(BNpcFavorLevelLockCfg)) or {}
  for k, v in pairs(cfgs) do
    local id = tonumber(k)
    local sub_data = {}
    for _, value in pairs(v) do
      if value then
        if sub_data[value.favorlevel] == nil then
          sub_data[value.favorlevel] = {}
        end
        sub_data[value.favorlevel][value.playerarea] = value
      end
    end
    self._favour_level_lock_cfgs[id] = sub_data
  end
end

function npc_favour_module:init_npc_all_start_favour_data()
  if self._favour_level_lock_cfgs == nil then
    self:_load_favour_level_lock_cfgs()
  end
  npc_favour_module._last_level = {}
  for k, v in pairs(self._favour_level_lock_cfgs) do
    if npc_favour_module._last_level[k] == nil then
      npc_favour_module._last_level[k] = CsNpcGrowthModuleUtil.GetNpcFavourLv(k)
    end
  end
end

function npc_favour_module:get_favor_lock_str(npc_id, lv)
  if self._favour_level_lock_cfgs == nil then
    self:_load_favour_level_lock_cfgs()
  end
  local galaxy_type = 0
  if player_module and player_module:get_player_data() and player_module:get_player_data().playerServerData then
    galaxy_type = player_module:get_player_data().playerServerData.GalaxyType or 0
  end
  local all_npc_cfg = self._favour_level_lock_cfgs[npc_id]
  if all_npc_cfg then
    local level_cfgs = all_npc_cfg[lv]
    local cfg = level_cfgs and level_cfgs[galaxy_type]
    if cfg then
      return cfg.conditiondes
    end
  end
  return ""
end

function npc_favour_module:get_favor_head_lock_str(npc_id, lv)
  if self._favour_level_lock_cfgs == nil then
    self:_load_favour_level_lock_cfgs()
  end
  local galaxy_type = 0
  if player_module and player_module:get_player_data() and player_module:get_player_data().playerServerData then
    galaxy_type = player_module:get_player_data().playerServerData.GalaxyType or 0
  end
  local all_npc_cfg = self._favour_level_lock_cfgs[npc_id]
  if all_npc_cfg then
    local level_cfgs = all_npc_cfg[lv]
    local cfg = level_cfgs and (level_cfgs[galaxy_type] or level_cfgs[0])
    if cfg then
      return cfg.npclockdes
    end
  end
  return ""
end

function npc_favour_module:get_favor_lock_title(npc_id, lv)
  if self._favour_level_lock_cfgs == nil then
    self:_load_favour_level_lock_cfgs()
  end
  local galaxy_type = 0
  if player_module and player_module:get_player_data() and player_module:get_player_data().playerServerData then
    galaxy_type = player_module:get_player_data().playerServerData.GalaxyType or 0
  end
  local all_npc_cfg = self._favour_level_lock_cfgs[npc_id]
  if all_npc_cfg then
    local level_cfgs = all_npc_cfg[lv]
    local cfg = level_cfgs and (level_cfgs[galaxy_type] or level_cfgs[0])
    if cfg then
      return cfg.conditiontitle
    end
  end
  return ""
end

function npc_favour_module:get_favor_levelup_condition(npc_id, lv)
  if self._favour_level_lock_cfgs == nil then
    self:_load_favour_level_lock_cfgs()
  end
  local galaxy_type = 0
  if player_module and player_module:get_player_data() and player_module:get_player_data().playerServerData then
    galaxy_type = player_module:get_player_data().playerServerData.GalaxyType or 0
  end
  local all_npc_cfg = self._favour_level_lock_cfgs[npc_id]
  if all_npc_cfg then
    local level_cfgs = all_npc_cfg[lv]
    local cfg = level_cfgs and (level_cfgs[galaxy_type] or level_cfgs[0])
    if cfg then
      return cfg.levelupcondition
    end
  end
  return ""
end

function npc_favour_module:get_favor_head_condition_str(npc_id, lv)
  if self._favour_level_lock_cfgs == nil then
    self:_load_favour_level_lock_cfgs()
  end
  local galaxy_type = 0
  if player_module and player_module:get_player_data() and player_module:get_player_data().playerServerData then
    galaxy_type = player_module:get_player_data().playerServerData.GalaxyType or 0
  end
  local all_npc_cfg = self._favour_level_lock_cfgs[npc_id]
  if all_npc_cfg then
    local level_cfgs = all_npc_cfg[lv]
    local cfg = level_cfgs and (level_cfgs[galaxy_type] or level_cfgs[0])
    if cfg then
      return cfg.conditiondes
    end
  end
  return ""
end

function npc_favour_module:get_can_memojump(npc_id, lv)
  if self._favour_level_lock_cfgs == nil then
    self:_load_favour_level_lock_cfgs()
  end
  local galaxy_type = 0
  if player_module and player_module:get_player_data() and player_module:get_player_data().playerServerData then
    galaxy_type = player_module:get_player_data().playerServerData.GalaxyType or 0
  end
  local all_npc_cfg = self._favour_level_lock_cfgs[npc_id]
  if all_npc_cfg then
    local level_cfgs = all_npc_cfg[lv]
    local cfg = level_cfgs and (level_cfgs[galaxy_type] or level_cfgs[0])
    if cfg then
      return cfg.memojump == 0
    end
  end
  return false
end

local MEMO_GROUPING_TYPE_NPC_FAVOR = 4

function npc_favour_module:get_favor_task_id_from_memo(npc_id)
  local category = CsMemoModuleUtil.GetMemoCategoryData(memo_module.tab_type.npc, npc_id)
  if is_null(category) then
    return 0
  end
  local groupings = {}
  for _, group in ipairs(list_to_table(category.groups)) do
    if group.groupingType == MEMO_GROUPING_TYPE_NPC_FAVOR then
      table.insert(groupings, 1, group)
    else
      table.insert(groupings, group)
    end
  end
  table.insert(groupings, category.topGroup)
  table.insert(groupings, category.bottomGroup)
  for _, group in ipairs(groupings) do
    for _, node in ipairs(list_to_table(group.nodes)) do
      if node.sourceType == tracking_module.track_type.memo then
        return tonumber(node.sourceId)
      end
    end
  end
  return 0
end

function npc_favour_module:get_should_show_task(npc_id, lv, is_favor_lock)
  if lv == 0 then
    return false
  end
  if self._favour_level_lock_cfgs == nil then
    self:_load_favour_level_lock_cfgs()
  end
  local galaxy_type = 0
  if player_module and player_module:get_player_data() and player_module:get_player_data().playerServerData then
    galaxy_type = player_module:get_player_data().playerServerData.GalaxyType or 0
  end
  local all_npc_cfg = self._favour_level_lock_cfgs[npc_id]
  if all_npc_cfg then
    local level_cfgs = all_npc_cfg[lv]
    local cfg = level_cfgs and (level_cfgs[galaxy_type] or level_cfgs[0])
    if cfg and (is_favor_lock and cfg.faovrlockpopup == 1 or not is_favor_lock and cfg.faovrlvuppopup == 1) then
      return false
    end
  end
  return true
end

function npc_favour_module:_load_favour_level_reward__des_cfgs()
  self._favour_level_reward_des_cfgs = {}
  local cfgs = ExcelDataUtil.get_table(typeof(BFavorLevelRewardDesCfg)) or {}
  for favor_level, cfg in pairs(cfgs) do
    if cfg then
      for _, v in pairs(cfg) do
        if v then
          if self._favour_level_reward_des_cfgs[favor_level] == nil then
            self._favour_level_reward_des_cfgs[favor_level] = {}
          end
          table.insert(self._favour_level_reward_des_cfgs[favor_level], {
            npc_id = v.npcid,
            cfg = v
          })
        end
      end
    end
  end
end

function npc_favour_module:get_favor_reward_des_cfg(npc_id, lv)
  if self._favour_level_reward_des_cfgs == nil then
    self:_load_favour_level_reward__des_cfgs()
  end
  local level_cfgs = self._favour_level_reward_des_cfgs[lv]
  if level_cfgs then
    for _, entry in ipairs(level_cfgs) do
      if entry.npc_id == npc_id then
        return entry.cfg
      end
    end
  end
  return nil
end

function npc_favour_module:get_favor_reward_des_cfgs_with_zero(npc_id, lv)
  if self._favour_level_reward_des_cfgs == nil then
    self:_load_favour_level_reward__des_cfgs()
  end
  local cfgs = {}
  local level_cfgs = self._favour_level_reward_des_cfgs[lv]
  if level_cfgs then
    for _, entry in ipairs(level_cfgs) do
      if entry.npc_id == npc_id or entry.npc_id == 0 then
        table.insert(cfgs, entry.cfg)
      end
    end
  end
  return cfgs
end

function npc_favour_module:get_npc_all_favor_reward_des(npc_id)
  if self._favour_level_reward_des_cfgs == nil then
    self:_load_favour_level_reward__des_cfgs()
  end
  local all_cfgs = {}
  for lv, cfgs in pairs(self._favour_level_reward_des_cfgs) do
    local index = 1
    for _, entry in ipairs(cfgs) do
      if entry.npc_id == npc_id or entry.npc_id == 0 then
        all_cfgs[lv] = all_cfgs[lv] or {}
        all_cfgs[lv][index] = entry.cfg
        index = index + 1
      end
    end
  end
  return all_cfgs
end

function npc_favour_module:_load_favor_spark_cfgs()
  self._favour_spark_cfgs = {
    default = {},
    by_npc = {}
  }
  local cfg_table = ExcelDataUtil.get_table(typeof(BNpcFavorSparkCfg)) or {}
  for _, cfg in pairs(cfg_table) do
    local cfg_npc_id = cfg.npcid or 0
    local level = cfg.level or 0
    if cfg_npc_id == 0 then
      self._favour_spark_cfgs.default[level] = cfg
    else
      if not self._favour_spark_cfgs.by_npc[cfg_npc_id] then
        self._favour_spark_cfgs.by_npc[cfg_npc_id] = {}
      end
      self._favour_spark_cfgs.by_npc[cfg_npc_id][level] = cfg
    end
  end
end

function npc_favour_module:get_favor_spark_cfg(npc_id, level)
  if not self._favour_spark_cfgs then
    self:_load_favor_spark_cfgs()
  end
  local npc_cfgs = self._favour_spark_cfgs.by_npc[npc_id]
  if npc_cfgs and npc_cfgs[level] then
    return npc_cfgs[level]
  end
  return self._favour_spark_cfgs.default[level]
end

return npc_favour_module
