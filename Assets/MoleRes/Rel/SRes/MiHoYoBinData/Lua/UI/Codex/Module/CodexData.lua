codex_module = codex_module or {}
codex_module.default_lock_info = "???"
codex_module.red_point_type_data = red_point_module.red_point_type.codex_data
codex_module.red_point_type_type_tog = red_point_module.red_point_type.codex_type_tog
codex_module.red_point_type_sub_type_tog = red_point_module.red_point_type.codex_sub_type_tog
codex_module.DataChangeType = {
  None = 0,
  Unlock = 1,
  Upgrade = 2,
  PackageCollected = 4
}
local package_sub_type_table = {
  [CodexDataSubType.FurniturePackage] = true,
  [CodexDataSubType.ClothPackage] = true
}

function codex_module:get_type_by_sub_type(sub_type)
  if self._sub_type_to_type_cache and self._sub_type_to_type_cache[sub_type] then
    return self._sub_type_to_type_cache[sub_type]
  end
  local type_maps = self:get_type_maps()
  for type, sub_types in pairs(type_maps) do
    for i = 1, #sub_types do
      if sub_types[i] == sub_type then
        self._sub_type_to_type_cache[sub_type] = type
        return type
      end
    end
  end
  return nil
end

function codex_module:get_type_cfgs()
  return ExcelDataUtil.get_table(typeof(BArchiveTypeCfg)) or {}
end

function codex_module:get_sub_type_cfg(sub_type)
  local sub_type_id = sub_type
  local type_cfgs = self:get_type_cfgs()
  for _, type_cfg in pairs(type_cfgs) do
    for subtype, sub_type_cfg in pairs(type_cfg) do
      if subtype == sub_type_id then
        return sub_type_cfg
      end
    end
  end
  return nil
end

function codex_module:get_main_tag(maintype)
  local type_cfgs = self:get_type_cfgs()
  local sub_tbl = type_cfgs[maintype]
  if not sub_tbl then
    return nil
  end
  for _, row in pairs(sub_tbl) do
    if not is_null(row) and row.maintag and row.maintag ~= "" then
      return row.maintag
    end
  end
  return nil
end

local TYPE_DISPLAY_NAME_KEYS = {
  [CodexDataType.Creature] = "Codex_Creature",
  [CodexDataType.Plant] = "Codex_Plant",
  [CodexDataType.Food] = "Codex_Food",
  [CodexDataType.Furniture] = "Codex_Furniture",
  [CodexDataType.Cloth] = "Codex_Clothes",
  [CodexDataType.Item] = "Codex_Item"
}

function codex_module:get_type_display_name(type_value)
  local key = TYPE_DISPLAY_NAME_KEYS[type_value]
  if key then
    return UIUtil.get_text_by_id(key) or ""
  end
  return nil
end

function codex_module:get_sub_type_display_name(sub_type)
  local cfg = self:get_sub_type_cfg(sub_type)
  if cfg and cfg.subname and cfg.subname ~= "" then
    return cfg.subname
  end
  return nil
end

function codex_module:is_furniture_type(type)
  return type == CodexDataType.Furniture
end

function codex_module:is_furniture_sub_type(sub_type)
  local furniture_sub_types = self._type_maps[CodexDataType.Furniture]
  if not furniture_sub_types then
    return false
  end
  for _, furniture_sub_type in ipairs(furniture_sub_types) do
    if furniture_sub_type == sub_type then
      return true
    end
  end
  return false
end

function codex_module:is_item_sub_type(sub_type)
  local item_sub_types = self._type_maps[CodexDataType.Item]
  if not item_sub_types then
    return false
  end
  for _, item_sub_type in ipairs(item_sub_types) do
    if item_sub_type == sub_type then
      return true
    end
  end
  return false
end

function codex_module:is_package_sub_type(sub_type)
  return package_sub_type_table[sub_type] or false
end

function codex_module:is_new_item(id)
  local data = self:get_data_by_id(id)
  if is_null(data) or not data.IsUnlocked then
    return false
  end
  return not red_point_module:is_recorded_with_id(codex_module.red_point_type_data, id)
end

local COLOR_VARIANT_SAVE_ID = LocalSaveID.CodexCreatureColorVariantEnabled
local COLOR_VARIANT_DEFAULT_ENABLED = true

function codex_module:has_creature_color_variant(item_data)
  return not is_null(item_data) and item_data.Type == CodexDataType.Creature and item_data.HasColorVariant
end

function codex_module:can_preview_creature_color_variant(item_data)
  return self:has_creature_color_variant(item_data) and item_data.CanPreviewColorVariant
end

function codex_module:is_creature_color_variant_enabled()
  if self._creature_color_variant_enabled == nil then
    self._creature_color_variant_enabled = CsLocalSaveDataUtil.GetBool(COLOR_VARIANT_SAVE_ID, COLOR_VARIANT_DEFAULT_ENABLED)
  end
  return self._creature_color_variant_enabled == true
end

function codex_module:set_creature_color_variant_enabled(enabled)
  enabled = enabled == true
  self._creature_color_variant_enabled = enabled
  CsLocalSaveDataUtil.SetBool(COLOR_VARIANT_SAVE_ID, enabled)
end

function codex_module:reset_creature_color_variant_cache()
  self._creature_color_variant_enabled = nil
end

function codex_module:get_creature_preview_color_variant_id(item_data)
  if self:is_creature_color_variant_enabled() and self:can_preview_creature_color_variant(item_data) then
    return item_data.PreviewColorVariantId
  end
  return 0
end

local function copy_plant_preview_options(cs_options)
  local result = {}
  if is_null(cs_options) then
    return result
  end
  for i = 0, cs_options.Count - 1 do
    table.insert(result, cs_options[i])
  end
  return result
end

function codex_module:get_codex_list_item_id(item_data)
  if is_null(item_data) then
    return 0
  end
  if item_data.Type == CodexDataType.Plant and item_data.IsFruitKingColorVariant and 0 < item_data.FruitKingBaseCodexItemId then
    return item_data.FruitKingBaseCodexItemId
  end
  return item_data.IdCfg and item_data.IdCfg.id or 0
end

function codex_module:get_fruit_king_color_preview_options(item_data)
  if is_null(item_data) or item_data.Type ~= CodexDataType.Plant or not item_data.CanShowFruitKingColorPreview then
    return {}
  end
  return copy_plant_preview_options(item_data.FruitKingColorPreviewOptions)
end

function codex_module:get_tree_season_preview_options(item_data)
  if is_null(item_data) or item_data.Type ~= CodexDataType.Plant or not item_data.CanShowTreeSeasonPreview then
    return {}
  end
  return copy_plant_preview_options(item_data.TreeSeasonPreviewOptions)
end

function codex_module:get_default_plant_preview_option(options)
  for _, option in ipairs(options or {}) do
    if option.IsDefault and option.IsUnlocked then
      return option
    end
  end
  for _, option in ipairs(options or {}) do
    if option.IsUnlocked then
      return option
    end
  end
  return nil
end

local PLANT_STAGE_CHAIN_MAX = 20

function codex_module:_ensure_plant_stage_maps()
  if self._plant_predecessor_cache then
    return
  end
  self._plant_predecessor_cache = {}
  local tree_cfgs = ExcelDataUtil.get_table(typeof(BTreePlantCfg)) or {}
  for _, cfg in pairs(tree_cfgs) do
    if cfg.growingid > 0 then
      self._plant_predecessor_cache[cfg.growingid] = cfg.id
    end
  end
  self._flower_drop_to_bloom_cache = {}
  local flower_cfgs = ExcelDataUtil.get_table(typeof(BFlowerDropCfg)) or {}
  for _, cfg in pairs(flower_cfgs) do
    if 0 < cfg.dropid then
      self._flower_drop_to_bloom_cache[cfg.dropid] = cfg.id
    end
  end
end

function codex_module:get_flower_bloom_id(drop_item_id)
  if not drop_item_id or drop_item_id <= 0 then
    return nil
  end
  self:_ensure_plant_stage_maps()
  return self._flower_drop_to_bloom_cache[drop_item_id]
end

function codex_module:get_plant_stage_chain(bloom_id)
  if not bloom_id or bloom_id <= 0 then
    return nil
  end
  self:_ensure_plant_stage_maps()
  local chain = {bloom_id}
  local cursor = bloom_id
  for _ = 1, PLANT_STAGE_CHAIN_MAX do
    local pred = self._plant_predecessor_cache[cursor]
    if not pred then
      break
    end
    table.insert(chain, pred)
    cursor = pred
  end
  local reversed = {}
  for i = #chain, 1, -1 do
    table.insert(reversed, chain[i])
  end
  return reversed
end

function codex_module:is_reward_item(id)
  local data = self:get_data_by_id(id)
  if is_null(data) then
    return false
  end
  if codex_module:is_package_sub_type(data.SubType) then
    local suite_data = data.ServerData and data.ServerData.Suite
    if is_null(suite_data) then
      return false
    end
    return suite_data.CompleteTime > 0 and not suite_data.IsCompleteRewardTaken
  end
  if not data.IsUnlocked then
    return false
  end
  if not data.HasTopic then
    return false
  end
  local sub_type_ctrl = self:get_sub_type_controller(data.Type, data.SubType)
  if not sub_type_ctrl or sub_type_ctrl:get_sub_type_level() < 2 then
    return false
  end
  local medal_statics = codex_module:get_medal_statics_by_data(data.ServerData)
  local medal_list = data.ServerData.Topic.MedalList
  for i = 0, medal_list.Count - 1 do
    local medal_data = medal_list[i]
    if medal_statics[medal_data.Level] == 1 and not medal_data.IsRewardsTaken then
      return true
    end
  end
end

function codex_module:get_sub_type_lock_icon_color(sub_type)
  if self:is_furniture_sub_type(sub_type) then
    return Color(0.5882352941176471, 0.5882352941176471, 0.5882352941176471, 0.5882352941176471)
  else
    return Color(0, 0, 0, 0.5882352941176471)
  end
end

function codex_module:record_creature_new_size(id)
  if self._creature_new_size == nil then
    self._creature_new_size = {}
  end
  self._creature_new_size[id] = true
end

function codex_module:has_creature_new_size(id)
  if self._creature_new_size == nil then
    return false
  end
  return self._creature_new_size[id] or false
end

function codex_module:remove_creature_new_size(id)
  self._creature_new_size[id] = nil
end

function codex_module:is_creature_museum_new(id)
  local data = self:get_data_by_id(id)
  if is_null(data) or not data.IsUnlocked then
    return false
  end
  if data.Type ~= CodexDataType.Creature then
    return false
  end
  local is_donated = CsGalleryModuleUtil.HasDonated(id)
  if not is_donated then
    return false
  end
  return not red_point_module:is_recorded_with_id(red_point_module.red_point_type.codex_creature_museum, id)
end

function codex_module:record_creature_museum_viewed(id)
  red_point_module:record_with_id(red_point_module.red_point_type.codex_creature_museum, id)
end

function codex_module:_join_tag_names(tags)
  if not tags or tags.Count == 0 then
    return nil
  end
  local delimiter = self:get_common_delimiter()
  local parts = {}
  for i = 0, tags.Count - 1 do
    local tag = tags[i]
    if tag then
      table.insert(parts, TagUtil.get_tag_name_in_game(tag))
    end
  end
  return 0 < #parts and table.concat(parts, delimiter) or nil
end

function codex_module:get_item_style_tag_name(id, id_cfg)
  id_cfg = id_cfg or ExcelDataUtil.get_value(typeof(BIdCfg), id)
  if id_cfg and id_cfg.GameplayStyleTags then
    return self:_join_tag_names(id_cfg.GameplayStyleTags)
  end
  return nil
end

function codex_module:get_item_type_tag_name(id, id_cfg)
  id_cfg = id_cfg or ExcelDataUtil.get_value(typeof(BIdCfg), id)
  return CsGameplayTagUtilUtil.GetTagNameInGameByString(id_cfg.tag_type)
end

function codex_module:get_item_color_tag_name(id, id_cfg)
  id_cfg = id_cfg or ExcelDataUtil.get_value(typeof(BIdCfg), id)
  if id_cfg then
    local all_tags = list_to_table(CsDyeingModuleUtil.GetFurnitureDefaultColorTagNames(id_cfg.id))
    if 0 < #all_tags then
      return self:join_texts(all_tags)
    end
  end
  return nil
end

function codex_module:get_item_material_tag_name(id, id_cfg)
  id_cfg = id_cfg or ExcelDataUtil.get_value(typeof(BIdCfg), id)
  if id_cfg and string.is_valid(id_cfg.tag_material) then
    local all_tags = TagUtil.get_gameplay_tags_by_string(id_cfg.tag_material)
    return self:_join_tag_names(all_tags)
  end
  return nil
end

function codex_module:get_item_area_tag_name(id, id_cfg)
  id_cfg = id_cfg or ExcelDataUtil.get_value(typeof(BIdCfg), id)
  if id_cfg and string.is_valid(id_cfg.tag_area) then
    local all_tags = TagUtil.get_gameplay_tags_by_string(id_cfg.tag_area)
    return self:_join_tag_names(all_tags)
  end
  return nil
end

function codex_module:get_tag_names_by_path_string(path_str)
  if not string.is_valid(path_str) then
    return nil
  end
  local parts = {}
  for path in string.gmatch(path_str, "[^;,|%s]+") do
    local tag_id = EntityTagTags.Tags[string.lower(path)]
    local name = tag_id ~= nil and TagUtil.get_tag_name_in_game(tag_id) or nil
    if string.is_valid(name) then
      table.insert(parts, name)
    end
  end
  return 0 < #parts and self:join_texts(parts) or nil
end

function codex_module:get_creature_info_text(key)
  if not string.is_valid(key) then
    return nil
  end
  local cfg = LocalDataUtil.get_value(typeof(CS.CodexCreatureInfoCfg), key)
  return not is_null(cfg) and cfg.DisplayText or nil
end

function codex_module:get_common_delimiter()
  return UIUtil.get_text_by_id("Codex_Comma")
end

function codex_module:join_texts(parts)
  if not parts or #parts == 0 then
    return ""
  end
  return table.concat(parts, self:get_common_delimiter())
end

function codex_module:join_cs_strings(arr)
  local n = arr and arr.Length or 0
  local parts = {}
  for i = 0, n - 1 do
    local s = arr[i]
    if s and s ~= "" then
      table.insert(parts, s)
    end
  end
  return self:join_texts(parts)
end

function codex_module:join_creature_info_texts(info_cfgs)
  local n = info_cfgs and info_cfgs.Length or 0
  local parts = {}
  for i = 0, n - 1 do
    local text = info_cfgs[i] and info_cfgs[i].DisplayText
    if text and text ~= "" then
      table.insert(parts, text)
    end
  end
  return self:join_texts(parts)
end

function codex_module:_get_bp_season_id(codex_data)
  if not codex_data then
    return 0
  end
  local season_id = tonumber(codex_data.SeasonID) or 0
  if 0 < season_id then
    return season_id
  end
  local package_data = self:get_package_data_by_item(codex_data)
  if not package_data then
    return 0
  end
  return tonumber(package_data.SeasonID) or 0
end

function codex_module:is_bp_season_info_visible(codex_data)
  local season_id = self:_get_bp_season_id(codex_data)
  if season_id == 0 then
    return true
  end
  if not theme_season_module:is_open_state_unlocked() then
    return false
  end
  local season_cfg = theme_season_module:get_theme_season_cfg_by_id(season_id)
  if is_null(season_cfg) then
    return false
  end
  local start_ts = theme_season_module:get_activity_start_ts(season_cfg.activityid)
  if start_ts == 0 then
    return false
  end
  return start_ts < TimeUtil.ServerUtcTimeSeconds
end

function codex_module:get_season_display(codex_data)
  if not codex_data then
    return nil
  end
  if not self:is_bp_season_info_visible(codex_data) then
    return nil
  end
  local seasonal = codex_data.IsSeasonal
  local season_id = codex_data.SeasonID
  if season_id and 0 < season_id then
    local cfg = ExcelDataUtil.get_value(typeof(BCodexSeasonSignCfg), season_id)
    if not is_null(cfg) then
      local tips = cfg.tips
      return {
        icon_path = cfg.iconpath or "",
        tips = tips,
        is_hot = false
      }
    end
  end
  if seasonal then
    return {
      icon_path = "",
      tips = UIUtil.get_text_by_id("Codex_SeasonalHot") or "",
      is_hot = true
    }
  end
  return nil
end

function codex_module:get_package_data_by_item(item_data)
  if not item_data or item_data.IsPackage then
    return nil
  end
  if is_null(item_data.IdCfg) then
    return nil
  end
  local all_data = self:get_all_data()
  if not all_data then
    return nil
  end
  if self._package_lookup_cache and self._package_lookup_source == all_data then
    return self._package_lookup_cache[item_data.IdCfg.id]
  end
  local lookup = {}
  for _, package_data in pairs(all_data) do
    if not_null(package_data) and package_data.IsPackage and package_data.PackageItemIds then
      local ids = package_data.PackageItemIds
      local count = ids.Count or 0
      for i = 0, count - 1 do
        lookup[ids[i]] = package_data
      end
    end
  end
  self._package_lookup_source = all_data
  self._package_lookup_cache = lookup
  return lookup[item_data.IdCfg.id]
end

function codex_module:get_item_season_display(item_data)
  if not item_data then
    return nil
  end
  local display = self:get_season_display(item_data)
  if display then
    return display
  end
  local package_data = self:get_package_data_by_item(item_data)
  if not package_data then
    return nil
  end
  return self:get_season_display(package_data)
end

function codex_module:is_seasonal(codex_data)
  if not codex_data then
    return false
  end
  if not self:is_bp_season_info_visible(codex_data) then
    return false
  end
  if codex_data.IsSeasonal == true then
    return true
  end
  local package_data = self:get_package_data_by_item(codex_data)
  return package_data ~= nil and package_data.IsSeasonal == true
end

function codex_module:has_season_sign(codex_data)
  if not codex_data then
    return false
  end
  if not self:is_bp_season_info_visible(codex_data) then
    return false
  end
  if codex_data.IsSeasonal then
    return true
  end
  local season_id = codex_data.SeasonID
  if season_id and 0 < season_id then
    return true
  end
  local package_data = self:get_package_data_by_item(codex_data)
  if not package_data then
    return false
  end
  if package_data.IsSeasonal then
    return true
  end
  local package_season_id = package_data.SeasonID
  return package_season_id and 0 < package_season_id
end

return codex_module
