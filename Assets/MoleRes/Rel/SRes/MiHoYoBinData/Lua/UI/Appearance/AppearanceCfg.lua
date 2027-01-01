appearance_module = appearance_module or {}

function appearance_module:_init_cfg()
  self._tbl_change_outfit_ids = nil
  self._clothes_tab_list = nil
  self._cloth_id_to_suit_magic_id = nil
end

function appearance_module:_init_clothes_tab_list()
  local cfgs = ExcelDataUtil.get_table(typeof(BChangeClothesTabCfg))
  self._clothes_tab_list = {}
  for _, cfg in pairs(cfgs or {}) do
    table.insert(self._clothes_tab_list, cfg)
  end
  table.sort(self._clothes_tab_list, function(a, b)
    return a.sort < b.sort
  end)
end

function appearance_module:get_clothes_tab_list()
  if self._clothes_tab_list == nil then
    self:_init_clothes_tab_list()
  end
  return self._clothes_tab_list
end

function appearance_module:_init_change_outfit_ids()
  self._tbl_change_outfit_ids = {}
  local tab_list = self:get_clothes_tab_list()
  for _, tab_cfg in ipairs(tab_list) do
    local sec_ids = {}
    local sort_map = {}
    for i = 0, tab_cfg.sectypeidLength - 1 do
      local id = tab_cfg:sectypeid(i)
      table.insert(sec_ids, id)
      local cfg = ExcelDataUtil.get_value(typeof(BChangeOutfitCfg), id)
      sort_map[id] = cfg and cfg.sortid or 0
    end
    table.sort(sec_ids, function(a, b)
      return sort_map[a] < sort_map[b]
    end)
    self._tbl_change_outfit_ids[tab_cfg.id] = sec_ids
  end
end

function appearance_module:get_change_outfit_ids_by_tab_id(tab_id)
  if tab_id == nil or tab_id <= 0 then
    return nil
  end
  if self._tbl_change_outfit_ids == nil then
    self:_init_change_outfit_ids()
  end
  return table.shallow_copy(self._tbl_change_outfit_ids[tab_id])
end

function appearance_module:get_suit_magic_id(suit_id)
  if suit_id == nil or suit_id == 0 then
    return 0
  end
  local suit_cfg = ExcelDataUtil.get_value(typeof(BSuitCfg), suit_id)
  return suit_cfg and suit_cfg.suitmagic or 0
end

function appearance_module:get_suit_magic_data(suit_id)
  if suit_id == nil or suit_id == 0 then
    return nil
  end
  local suit_magic_id = self:get_suit_magic_id(suit_id)
  if suit_magic_id == nil or suit_magic_id == 0 then
    return nil
  end
  return ExcelDataUtil.get_value(typeof(BSuitMagicCfg), suit_magic_id)
end

function appearance_module:_init_cloth_id_to_suit_magic_id()
  self._cloth_id_to_suit_magic_id = {}
  local cfgs = ExcelDataUtil.get_table(typeof(BSuitMagicCfg))
  for _, cfg in pairs(cfgs or {}) do
    if cfg.magicclothesLength and cfg.magicclothesLength > 0 then
      for i = 0, cfg.magicclothesLength - 1 do
        local cloth_id = cfg:magicclothes(i)
        self._cloth_id_to_suit_magic_id[cloth_id] = cfg.id
      end
    end
  end
end

function appearance_module:get_suit_magic_id_by_cloth_id(cloth_id)
  if self._cloth_id_to_suit_magic_id == nil then
    self:_init_cloth_id_to_suit_magic_id()
  end
  return self._cloth_id_to_suit_magic_id[cloth_id] or 0
end

function appearance_module:get_filter_group_title(group_id)
  if group_id == nil or group_id <= 0 then
    return nil
  end
  local group_cfg = ExcelDataUtil.get_value(typeof(BChangeClothesSelectCfg), group_id)
  return group_cfg and group_cfg.name or ""
end

function appearance_module:get_filter_group_items(group_id)
  if group_id == nil or group_id <= 0 then
    return nil
  end
  local group_cfg = ExcelDataUtil.get_value(typeof(BChangeClothesSelectCfg), group_id)
  if group_cfg == nil then
    return nil
  end
  local items = {}
  for i = 0, group_cfg.includeLength - 1 do
    local id = group_cfg:include(i)
    local cfg = ExcelDataUtil.get_value(typeof(BChangeClothesRankCfg), id)
    if cfg then
      table.insert(items, {
        key = cfg.rank,
        label = cfg.name
      })
    end
  end
  table.sort(items, function(a, b)
    return a.key < b.key
  end)
  return items
end

return appearance_module
