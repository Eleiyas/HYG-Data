recipe_module = recipe_module or {}

function recipe_module:get_recipe_cfg_by_id(recipe_id)
  if recipe_id == nil or recipe_id <= 0 then
    Logger.LogError("无效的recipe_id!!  path: recipe_module:get_recipe_cfg_by_id()")
    return
  end
  if self._all_recipe_cfg == nil then
    recipe_module:_load_all_recipe_cfg()
  end
  if self._all_recipe_cfg[recipe_id] == nil then
    Logger.LogError("没有对应的配方数据, 请检查配置!! path: recipe_module:get_recipe_cfg_by_id()  recipe_id = " .. recipe_id)
    return
  end
  return self._all_recipe_cfg[recipe_id]
end

function recipe_module:get_group_id_by_recipe_cfg(recipe_cfg)
  if recipe_cfg == nil then
    return 0
  end
  local fur_cfg = ExcelDataUtil.get_value(typeof(BFurnitureCfg), recipe_cfg.itemid)
  if is_null(fur_cfg) then
    return 0
  end
  return fur_cfg.packageid or 0
end

function recipe_module:get_recipe_cfg_by_item_id(item_id)
  if item_id == nil or item_id <= 0 then
    Logger.LogWarning("无效的item_id!!  path: recipe_module:get_recipe_cfg_by_item_id()")
    return
  end
  if self._item_recipe_id == nil then
    recipe_module:_load_all_recipe_cfg()
  end
  if self._item_recipe_id[item_id] == nil then
    Logger.LogWarning("item没有对应的配方数据, 请检查配置!! path: recipe_module:get_recipe_cfg_by_item_id()  item_id = " .. item_id)
    return
  end
  return recipe_module:get_recipe_cfg_by_id(self._item_recipe_id[item_id])
end

function recipe_module:get_all_recipe_cfg()
  if self._all_recipe_cfg == nil then
    recipe_module:_load_all_recipe_cfg()
  end
  return self._all_recipe_cfg
end

function recipe_module:_load_all_recipe_cfg()
  self._all_recipe_cfg = ExcelDataUtil.get_table(typeof(BRecipeCfg)) or {}
  self._item_recipe_id = {}
  self._all_recipe_group_id = {}
  local all_group = {}
  for k, cfg in pairs(self._all_recipe_cfg) do
    self._item_recipe_id[cfg.itemid] = tonumber(k)
    local group_id = recipe_module:get_group_id_by_recipe_cfg(cfg)
    if 0 < group_id then
      if all_group[group_id] == nil then
        all_group[group_id] = {}
      end
      table.insert(all_group[group_id], cfg)
    end
  end
  for i, v in pairs(all_group) do
    self._all_recipe_group_id[i] = {}
    table.sort(v, function(a, b)
      if a.groupindex ~= b.groupindex then
        return a.groupindex < b.groupindex
      end
      return a.id < b.id
    end)
    for _, vv in ipairs(v) do
      table.insert(self._all_recipe_group_id[i], vv.id)
    end
  end
  local task_recipe_cfgs = ExcelDataUtil.get_table(typeof(BTaskRecipeCfg)) or {}
  self._all_task_recipe_cfg = dic_to_table(task_recipe_cfgs)
end

function recipe_module:get_all_diy_ui_cfg()
  if self._all_diy_ui_cfg == nil then
    recipe_module:_load_all_diy_ui_cfg()
  end
  local ret_tbl = {}
  for _, v in pairs(self._all_diy_ui_cfg) do
    table.insert(ret_tbl, v)
  end
  table.sort(ret_tbl, function(a, b)
    return a.id < b.id
  end)
  return ret_tbl
end

function recipe_module:get_diy_ui_cfg_by_id(cfg_id)
  if cfg_id == nil or cfg_id <= 0 then
    Logger.LogError("无效的cfg_id!!  path: recipe_module:get_diy_ui_cfg_by_id()")
    return
  end
  if self._all_diy_ui_cfg == nil then
    recipe_module:_load_all_diy_ui_cfg()
  end
  if self._all_diy_ui_cfg[cfg_id] == nil then
    Logger.LogError("diy_ui_cfg is nil!! path: recipe_module:get_diy_ui_cfg_by_id()  cfg_id = " .. cfg_id)
    return
  end
  return self._all_diy_ui_cfg[cfg_id]
end

function recipe_module:_load_all_diy_ui_cfg()
  self._all_diy_ui_cfg = ExcelDataUtil.get_table(typeof(BDIYUICfg)) or {}
end

function recipe_module:get_recipe_cfg_ids_by_group_id(id)
  if self._all_recipe_group_id == nil then
    recipe_module:_load_all_recipe_cfg()
  end
  return self._all_recipe_group_id[id] or {}
end

function recipe_module:get_group_cfg_by_id(id)
  if self._all_group_cfg == nil then
    recipe_module:_load_group_cfg()
  end
  return self._all_group_cfg[id]
end

function recipe_module:get_group_cfg_by_recipe_cfg(recipe_cfg)
  return recipe_module:get_group_cfg_by_id(recipe_module:get_group_id_by_recipe_cfg(recipe_cfg))
end

function recipe_module:get_group_item_cfg_by_id(group_id)
  if group_id == nil or group_id <= 0 then
    return nil
  end
  local cfg = ExcelDataUtil.get_value(typeof(BItemCfg), group_id)
  if is_null(cfg) then
    return nil
  end
  return cfg
end

function recipe_module:get_all_group_ids()
  if self._all_recipe_group_id == nil then
    recipe_module:_load_all_recipe_cfg()
  end
  if self._sort_group_id == nil then
    self._sort_group_id = {}
    for k, _ in pairs(self._all_recipe_group_id) do
      table.insert(self._sort_group_id, k)
    end
    table.sort(self._sort_group_id, function(a, b)
      return a < b
    end)
  end
  return self._sort_group_id
end

function recipe_module:get_card_source_ids_by_group_id(group_id)
  if group_id == nil or group_id <= 0 then
    return {}
  end
  self._group_card_source_ids = self._group_card_source_ids or {}
  if self._group_card_source_ids[group_id] ~= nil then
    return self._group_card_source_ids[group_id]
  end
  local source_ids = {}
  local shown_desc = {}
  for _, recipe_id in ipairs(recipe_module:get_recipe_cfg_ids_by_group_id(group_id)) do
    local card_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), recipe_id)
    if not is_null(card_cfg) then
      for _, source_id in ipairs(flatbuffer_vector_to_table(card_cfg, "sourceid") or {}) do
        local source_cfg = ExcelDataUtil.get_value(typeof(BSourceCfg), source_id)
        if not is_null(source_cfg) and string.is_valid(source_cfg.sourcedescription) and not shown_desc[source_cfg.sourcedescription] then
          shown_desc[source_cfg.sourcedescription] = true
          table.insert(source_ids, source_id)
        end
      end
    end
  end
  self._group_card_source_ids[group_id] = source_ids
  return source_ids
end

function recipe_module:get_all_diy_group_ids()
  if self._all_group_cfg == nil then
    recipe_module:_load_group_cfg()
  end
  if self._sort_diy_group_id == nil then
    self._sort_diy_group_id = {}
    for k, _ in pairs(self._all_group_cfg) do
      table.insert(self._sort_diy_group_id, tonumber(k))
    end
    table.sort(self._sort_diy_group_id, function(a, b)
      return a < b
    end)
  end
  return self._sort_diy_group_id
end

function recipe_module:_load_group_cfg()
  self._all_group_cfg = ExcelDataUtil.get_table(typeof(BDIYGroupCfg)) or {}
end

function recipe_module:get_item_id_by_recipe_id(recipe_id)
  return dic_to_table(self._all_recipe_cfg)[recipe_id].itemid
end

function recipe_module:get_recipe_item_icon(recipe_id)
  local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
  if recipe_cfg == nil then
    return
  end
  return item_module:get_item_icon(recipe_cfg.itemid)
end

return recipe_module
