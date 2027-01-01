GMDropdownFun = GMDropdownFun or {}
GMDropdownFun.cache = {
  cfg = {},
  value_list = {}
}

function GMDropdownFun:clear_cache()
  GMDropdownFun.cache = {
    cfg = {},
    value_list = {}
  }
end

function GMDropdownFun:get_value_drop_down(command)
  if command then
    local command_split = lua_str_split(command, ":")
    if command_split and 1 < #command_split then
      if command_split[1] == "cfg" then
        return GMDropdownFun:_get_cfg_dropdown("B" .. command_split[2], command_split[3])
      elseif command_split[1] == "valuelist" then
        return GMDropdownFun:_get_value_list_dropdown(command_split[2])
      elseif command_split[1] == "fun" then
        return GMDropdownFun:_get_fun_dropdown(command_split[2])
      end
    end
  end
  return nil
end

function GMDropdownFun:_get_cfg_dropdown(type, field_str)
  if string.is_valid(type) and string.is_valid(field_str) then
    local cache = GMDropdownFun.cache.cfg[type .. field_str]
    if cache then
      return cache
    end
    local dropdown_value_list = {}
    local cfg_type = Type.GetType("miHoYo.HYG.ExcelData." .. type .. ", Assembly-Common")
    local use_excel_data = cfg_type ~= nil
    cfg_type = cfg_type or Type.GetType(type .. ", Assembly-CSharp")
    cfg_type = cfg_type or Type.GetType(type .. ", Assembly-Common")
    local field_value, field_des = GMDropdownFun:_get_field(field_str)
    if cfg_type and string.is_valid(field_value) then
      local dic = use_excel_data and ExcelDataUtil.get_table(cfg_type) or LocalDataUtil.get_table(cfg_type)
      if dic then
        for _, cfg in pairs(dic) do
          local value = cfg[field_value]
          local des = field_des and cfg[field_des] ~= nil and cfg[field_des] or ""
          if value then
            local value_str = tostring(value)
            local des_str = des and tostring(des) or ""
            if string.is_valid(value_str) and value_str ~= "0" then
              local dropdown_val = {
                data = value_str,
                des = string.is_valid(des_str) and value_str .. "|" .. des_str or value_str
              }
              table.insert(dropdown_value_list, dropdown_val)
            end
          end
        end
      end
    end
    if 0 < #dropdown_value_list then
      GMDropdownFun.cache.cfg[type .. field_str] = dropdown_value_list
    else
      return nil
    end
    return dropdown_value_list
  end
end

function GMDropdownFun:_get_field(field_str)
  if string.is_valid(field_str) then
    local fields = lua_str_split(field_str, "&")
    if 0 < #fields then
      return fields[1], fields[2]
    end
  end
end

function GMDropdownFun:_get_value_list_dropdown(value_list_str)
  local cache = GMDropdownFun.cache.value_list[value_list_str]
  if cache then
    return cache
  end
  local value_list = lua_str_split(value_list_str, "#")
  local dropdown_value_list = {}
  if value_list and 0 < #value_list then
    for i = 1, #value_list do
      local value_str = value_list[i]
      local value_split = lua_str_split(value_str, "&")
      if value_split then
        if #value_split == 1 then
          local dropdown_val = {
            data = value_split[1],
            des = value_split[1]
          }
          table.insert(dropdown_value_list, dropdown_val)
        elseif #value_split == 2 then
          local dropdown_val = {
            data = value_split[1],
            des = value_split[1] .. "|" .. value_split[2]
          }
          table.insert(dropdown_value_list, dropdown_val)
        end
      end
    end
  end
  if 0 < #dropdown_value_list then
    GMDropdownFun.cache.value_list[value_list_str] = dropdown_value_list
  else
    return nil
  end
  return dropdown_value_list
end

function GMDropdownFun:_get_fun_dropdown(fun)
  if GMDropdownFun[fun] then
    return GMDropdownFun[fun]()
  end
end

function GMDropdownFun:get_all_entities()
  return nil
end

function GMDropdownFun:get_all_scene_npc_config_id()
  local npc_list = GameplayUtilities_Entities.GetNpcEntities()
  if npc_list then
    local dropdown_value_list = {}
    for _, v in pairs(npc_list) do
      local dropdown_val = {
        data = v.ConfigId,
        des = tostring(v.ConfigId) .. "|" .. v.DebugName
      }
      table.insert(dropdown_value_list, dropdown_val)
    end
    return dropdown_value_list
  end
  return nil
end

function GMDropdownFun:get_all_avatar_npc_guid()
  local npc_list = CsEntityManagerUtil.avatarManager:GetAllAvatarEntities()
  if npc_list then
    local dropdown_value_list = {}
    for _, v in pairs(npc_list) do
      local dropdown_val = {
        data = v.guid,
        des = tostring(v.guid) .. "|" .. v.DebugName
      }
      table.insert(dropdown_value_list, dropdown_val)
    end
    return dropdown_value_list
  end
  return nil
end

function GMDropdownFun:get_all_scene_avatar_config_id()
  local npc_list = CsEntityManagerUtil.avatarManager:GetAllAvatarEntities()
  if npc_list then
    local dropdown_value_list = {}
    for _, v in pairs(npc_list) do
      local dropdown_val = {
        data = v.ConfigId,
        des = tostring(v.ConfigId) .. "|" .. v.DebugName
      }
      table.insert(dropdown_value_list, dropdown_val)
    end
    return dropdown_value_list
  end
  return nil
end

function GMDropdownFun:get_all_scene_avatar_config_guid()
  local avatar_list = CsEntityManagerUtil.avatarManager:GetAllAvatarEntities()
  if avatar_list then
    local dropdown_value_list = {}
    for _, v in pairs(avatar_list) do
      local dropdown_val = {
        data = v.guid,
        des = tostring(v.guid) .. "|" .. v.DebugName
      }
      table.insert(dropdown_value_list, dropdown_val)
    end
    return dropdown_value_list
  end
  return nil
end

function GMDropdownFun:get_all_scene_player_and_npc_guid()
  local dropdown_value_list = {}
  local player_guids = list_to_table(EntityUtil.get_all_player_entity_guids())
  if player_guids then
    for _, guid in pairs(player_guids) do
      local name = CsUIUtil.GetEntityName(guid)
      local guid_str = GM_CSharp.GuidToUnsignedString(guid)
      local dropdown_val = {
        data = guid_str,
        des = "[Player] " .. guid_str .. "|" .. name
      }
      table.insert(dropdown_value_list, dropdown_val)
    end
  end
  local npc_list = list_to_table(GameplayUtilities_Entities.GetNpcEntities())
  if npc_list then
    for _, v in pairs(npc_list) do
      local guid_str = GM_CSharp.GuidToUnsignedString(v.Guid)
      local dropdown_val = {
        data = guid_str,
        des = "[NPC] " .. guid_str .. "|" .. v.DebugName
      }
      table.insert(dropdown_value_list, dropdown_val)
    end
  end
  return dropdown_value_list
end

function GMDropdownFun:get_all_query_config_path()
  local paths = list_to_table(GM_CSharp.GetAllQueryConfigPaths())
  if not paths then
    return nil
  end
  local dropdown_value_list = {}
  for _, path in pairs(paths) do
    local file_name = string.match(path, "([^/\\]+)$") or path
    local dropdown_val = {
      data = path,
      des = file_name .. "|" .. path
    }
    table.insert(dropdown_value_list, dropdown_val)
  end
  return dropdown_value_list
end

function GMDropdownFun:get_all_npc_config_id()
  local npc_list = ExcelDataUtil.get_table(typeof(BNpcCfg))
  if npc_list then
    local dropdown_value_list = {}
    for _, v in pairs(npc_list) do
      local dropdown_val = {
        data = v.id,
        des = tostring(v.id) .. "|" .. v.name
      }
      table.insert(dropdown_value_list, dropdown_val)
    end
    return dropdown_value_list
  end
  return nil
end

function GMDropdownFun:get_all_activity_cfg_id()
  local activity_cfgs = ExcelDataUtil.get_table(typeof(BActivityCfg))
  if not activity_cfgs then
    return nil
  end
  local name_by_id = {}
  local ui_cfgs = ExcelDataUtil.get_table(typeof(BActivityUICfg))
  if ui_cfgs then
    for _, ui_cfg in pairs(ui_cfgs) do
      name_by_id[ui_cfg.id] = ui_cfg.activityname
    end
  end
  local list = {}
  for _, cfg in pairs(activity_cfgs) do
    local id = cfg.id
    if id and id ~= 0 then
      local id_str = tostring(id)
      local name = name_by_id[id]
      local des = string.is_valid(name) and id_str .. "|" .. name or id_str
      table.insert(list, {data = id_str, des = des})
    end
  end
  if #list == 0 then
    return nil
  end
  table.sort(list, function(a, b)
    return tonumber(a.data) < tonumber(b.data)
  end)
  return list
end

function GMDropdownFun:get_all_showoff_creature_config_id()
  local first_des_type = Type.GetType("miHoYo.HYG.ExcelData.BFirstDesCfg, Assembly-Common")
  if not first_des_type then
    return nil
  end
  local first_des_tbl = ExcelDataUtil.get_table(first_des_type)
  if not first_des_tbl then
    return nil
  end
  local name_by_id = {}
  local scale_type = Type.GetType("miHoYo.HYG.ExcelData.BCreatureScaleCfg, Assembly-Common")
  if scale_type then
    local scale_tbl = ExcelDataUtil.get_table(scale_type)
    if scale_tbl then
      for _, cfg in pairs(scale_tbl) do
        name_by_id[cfg.id] = cfg.name
      end
    end
  end
  
  local function get_showoff_type(tracker_id)
    if 501 <= tracker_id and tracker_id <= 1000 then
      return 2, "虫"
    elseif 1001 <= tracker_id and tracker_id <= 1500 then
      return 3, "赶海"
    elseif 1501 <= tracker_id and tracker_id <= 2000 then
      return 4, "作物"
    end
    return 1, "鱼"
  end
  
  local rows = {}
  for _, cfg in pairs(first_des_tbl) do
    local config_id = cfg.id
    if config_id and config_id ~= 0 then
      local order, type_name = get_showoff_type(cfg.trackerid or 0)
      table.insert(rows, {
        id = config_id,
        order = order,
        type_name = type_name
      })
    end
  end
  table.sort(rows, function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.id < b.id
  end)
  local dropdown_value_list = {}
  for _, row in ipairs(rows) do
    local des = "[" .. row.type_name .. "] " .. tostring(row.id)
    local name = name_by_id[row.id]
    if name and name ~= "" then
      des = des .. "|" .. name
    end
    table.insert(dropdown_value_list, {
      data = tostring(row.id),
      des = des
    })
  end
  return dropdown_value_list
end

function GMDropdownFun:get_all_fish_cfg_type()
  local dropdown_value_list = {}
  local set = {}
  local cfgs = ExcelDataUtil.get_table(typeof(BFishCfg)) or {}
  for _, cfg in pairs(cfgs) do
    if cfg.getpath and not set[cfg.getpath] then
      local dropdown_val = {
        data = cfg.getpath,
        des = cfg.getpath .. ": " .. cfg.id
      }
      table.insert(dropdown_value_list, dropdown_val)
      set[cfg.getpath] = true
    end
  end
  return dropdown_value_list
end

function GMDropdownFun:get_all_render_feature_name()
  local feature_name_lst = list_to_table(CsUIUtil.GetAllRenderFeatureNameLst())
  if feature_name_lst then
    local dropdown_value_list = {}
    for k, v in ipairs(feature_name_lst) do
      local dropdown_val = {data = v, des = v}
      table.insert(dropdown_value_list, dropdown_val)
    end
    return dropdown_value_list
  end
  return nil
end

function GMDropdownFun:get_all_recipe_config_id()
  local recipe_list = CsCookManagerUtil.GetAllRecipeId()
  if recipe_list then
    local dropdown_value_list = {}
    for i = 0, recipe_list.Count - 1 do
      local dropdown_val = {
        data = recipe_list[i],
        des = tostring(recipe_list[i]) .. "|" .. CsCookManagerUtil.GetRecipeName(recipe_list[i])
      }
      table.insert(dropdown_value_list, dropdown_val)
    end
    return dropdown_value_list
  end
  return nil
end

function GMDropdownFun:get_all_ui_ctrl_mode()
  local values = Enum.GetValues(typeof(PlayerCtrlUIMode))
  local dropdown_value_list = {}
  for i = 0, values.Length - 1 do
    local item = {
      des = tostring(values:GetValue(i)),
      data = values:GetValue(i)
    }
    table.insert(dropdown_value_list, item)
  end
  return dropdown_value_list
end

function GMDropdownFun:get_all_biology_difficulty_grade()
  if GMDropdownFun.all_biology_level == nil then
    GMDropdownFun.all_biology_level = {}
    local level_cache = {}
    local values = ExcelDataUtil.get_table(typeof(BCaptureLevelCfg)) or {}
    for i, cfg in pairs(values) do
      if level_cache[cfg.level] == nil then
        local item = {
          des = "难度" .. tostring(cfg.level),
          data = cfg.level
        }
        level_cache[cfg.level] = 1
        table.insert(GMDropdownFun.all_biology_level, item)
      end
    end
  end
  return GMDropdownFun.all_biology_level
end

function GMDropdownFun:get_biology_difficulty_grade_cfg()
  if GMDropdownFun.all_biology_level_cfg == nil then
    GMDropdownFun.all_biology_level_cfg = {}
    local values = ExcelDataUtil.get_table(typeof(BCaptureLevelCfg)) or {}
    for i, cfg in pairs(values) do
      local level_str = tostring(cfg.level)
      if GMDropdownFun.all_biology_level_cfg[level_str] == nil then
        GMDropdownFun.all_biology_level_cfg[level_str] = {}
      end
      local idcfg = ExcelDataUtil.get_value(typeof(BIdCfg), cfg.id)
      local str
      if idcfg then
        str = idcfg.name .. "|" .. tostring(idcfg.id)
      else
        str = tostring(cfg.id)
      end
      local item = {
        des = str,
        data = cfg.id
      }
      table.insert(GMDropdownFun.all_biology_level_cfg[level_str], item)
    end
  end
  if GMPro.Param1 ~= nil then
    local param1 = GMPro.Param1
    return GMDropdownFun.all_biology_level_cfg[param1]
  end
  return nil
end

function GMDropdownFun:get_all_instrument_type()
  local dropdown_value_list = {}
  for k, v in pairs(instrument_play_module.instrument_type) do
    local dropdown_val = {
      data = v,
      des = k .. "|" .. v
    }
    table.insert(dropdown_value_list, dropdown_val)
  end
  return dropdown_value_list
end

function GMDropdownFun:get_all_gameplay_testcase_id()
  local dic = dic_to_table(CS.miHoYo.HYG.GM.GM.TestCaseSetupDatas)
  if dic then
    local dropdown_value_list = {}
    for id, des in pairs(dic) do
      local dropdown_val = {
        data = tostring(id),
        des = tostring(id) .. "|" .. tostring(des.desc or "")
      }
      table.insert(dropdown_value_list, dropdown_val)
    end
    if 0 < #dropdown_value_list then
      return dropdown_value_list
    end
  end
  return nil
end

local function _audio_netdisk_wrap(cs_list)
  local arr = list_to_table(cs_list)
  if not arr or #arr == 0 then
    return nil
  end
  local dropdown_value_list = {}
  for i = 1, #arr do
    local v = arr[i]
    table.insert(dropdown_value_list, {data = v, des = v})
  end
  return dropdown_value_list
end

function GMDropdownFun:AudioNetDisk_GetBranches()
  return _audio_netdisk_wrap(CS.miHoYo.HYG.Audio.NetDisk.AudioNetDiskDownloader.GetBranches())
end

function GMDropdownFun:AudioNetDisk_GetPlatforms()
  local branch = GMPro.Param1
  if not string.is_valid(branch) then
    return nil
  end
  return _audio_netdisk_wrap(CS.miHoYo.HYG.Audio.NetDisk.AudioNetDiskDownloader.GetPlatforms(branch))
end

function GMDropdownFun:AudioNetDisk_GetRevisions()
  local branch = GMPro.Param1
  local platform = GMPro.Param2
  if not string.is_valid(branch) or not string.is_valid(platform) then
    return nil
  end
  return _audio_netdisk_wrap(CS.miHoYo.HYG.Audio.NetDisk.AudioNetDiskDownloader.GetRevisions(branch, platform))
end

function GMDropdownFun:get_setting_entry_gm_value()
  local entryType = GMPro.Param1
  if not string.is_valid(entryType) then
    return nil
  end
  local listStr = CS.miHoYo.HYG.GM.GM.BuildSettingEntryValueDropdown(entryType)
  if not string.is_valid(listStr) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(listStr)
end

function GMDropdownFun:get_bag_guid_by_config_id()
  local config_id = tonumber(GMPro.Param1)
  if not config_id or config_id <= 0 then
    return nil
  end
  local guid_nums = CsPacketModuleUtil.GetItemGuidAndNumsByCfgId(config_id)
  if is_null(guid_nums) then
    return nil
  end
  local dropdown_value_list = {}
  for guid, count in pairs(guid_nums) do
    table.insert(dropdown_value_list, {
      data = tostring(guid),
      des = tostring(guid) .. ":" .. tostring(count)
    })
  end
  if 0 < #dropdown_value_list then
    return dropdown_value_list
  end
  return nil
end

local function _try_build_tutorial_dropdown_row(row_id)
  local json_path = "Data/Json/Tutorial/" .. tostring(row_id) .. ".json"
  local json_text = ResourcesUtil.LoadJsonBinDataToString(json_path)
  if not string.is_valid(json_text) then
    return nil
  end
  local id_str = string.match(json_text, "\"id\"%s*:%s*(%d+)")
  if not string.is_valid(id_str) then
    id_str = tostring(row_id)
  end
  local display_name = string.match(json_text, "\"name\"%s*:%s*\"([^\"]*)\"")
  if not string.is_valid(display_name) then
    display_name = tostring(row_id)
  end
  return {
    data = id_str,
    des = id_str .. "|" .. display_name
  }
end

function GMDropdownFun:get_tutorial_graph_gm_dropdown()
  local cfg_table = ExcelDataUtil.get_table(typeof(BGuideConfigTable))
  if cfg_table == nil then
    return nil
  end
  local ids = {}
  for id, _ in pairs(cfg_table) do
    table.insert(ids, id)
  end
  if #ids == 0 then
    return nil
  end
  table.sort(ids)
  local dropdown_value_list = {}
  for _, row_id in ipairs(ids) do
    local row = _try_build_tutorial_dropdown_row(row_id)
    if row then
      table.insert(dropdown_value_list, row)
    end
  end
  if #dropdown_value_list == 0 then
    return nil
  end
  return dropdown_value_list
end

function GMDropdownFun:get_all_llmai_bt_cfg()
  local cfg_type = typeof(CS.miHoYo.HYG.Entities.LlmaiBtCfg)
  local dic = LocalDataUtil.get_table(cfg_type)
  if dic == nil then
    return nil
  end
  local dropdown_value_list = {}
  for _, cfg in pairs(dic) do
    table.insert(dropdown_value_list, {
      data = cfg.id,
      des = cfg.Desc ~= nil and cfg.Desc ~= "" and cfg.Desc or tostring(cfg.id)
    })
  end
  return dropdown_value_list
end

function GMDropdownFun:get_llmai_bt_cfg_20xxx()
  local cfg_type = typeof(CS.miHoYo.HYG.Entities.LlmaiBtCfg)
  local dic = LocalDataUtil.get_table(cfg_type)
  if dic == nil then
    return nil
  end
  local list = {}
  for _, cfg in pairs(dic) do
    if cfg.id >= 20000 and cfg.id <= 20099 then
      table.insert(list, cfg)
    end
  end
  if #list == 0 then
    return nil
  end
  table.sort(list, function(a, b)
    return a.id < b.id
  end)
  local dropdown_value_list = {}
  for _, cfg in ipairs(list) do
    table.insert(dropdown_value_list, {
      data = cfg.id,
      des = cfg.Desc ~= nil and cfg.Desc ~= "" and cfg.Desc or tostring(cfg.id)
    })
  end
  return dropdown_value_list
end

function GMDropdownFun:get_all_atl_tags()
  if GMDropdownFun.all_atl_tags == nil then
    GMDropdownFun.all_atl_tags = {}
    local tags = list_to_table(CS.miHoYo.HYG.GM.GM.BuildATLTagDropdown())
    if tags then
      for _, v in ipairs(tags) do
        table.insert(GMDropdownFun.all_atl_tags, {data = v, des = v})
      end
    end
  end
  return GMDropdownFun.all_atl_tags
end

function GMDropdownFun:get_llmai_point_id()
  local dropdown_value_list = {}
  local list = list_to_table(CS.miHoYo.HYG.GM.GM.BuildLlmaiPointDropdown())
  if list then
    for _, v in ipairs(list) do
      local sp = lua_str_split(v, "|")
      if sp and 1 < #sp then
        table.insert(dropdown_value_list, {
          data = sp[1],
          des = sp[2]
        })
      else
        table.insert(dropdown_value_list, {data = v, des = v})
      end
    end
  end
  return dropdown_value_list
end

function GMDropdownFun:get_pay_goods_dropdown()
  local dropdown_value_list = {}
  local list = list_to_table(CS.miHoYo.HYG.GM.GM.BuildPayGoodsDropdown())
  if list then
    for _, v in ipairs(list) do
      local sp = lua_str_split(v, "|")
      if sp and 1 < #sp then
        table.insert(dropdown_value_list, {
          data = sp[1],
          des = sp[2]
        })
      else
        table.insert(dropdown_value_list, {data = v, des = v})
      end
    end
  end
  return dropdown_value_list
end

function GMDropdownFun:LookdevBatch_GetOutfitSets()
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevOutfitSetsDropdown()
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:LookdevBatch_GetOutfitClassifyFst()
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevOutfitClassifyDropdown("", false)
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:LookdevBatch_GetOutfitClassifySec()
  local fst = GMPro.Param2
  if not string.is_valid(fst) then
    return nil
  end
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevOutfitClassifyDropdown(fst, true)
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:LookdevBatch_GetNpcShapes()
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevNpcShapesDropdown()
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:LookdevBatch_GetNpcIds()
  local shape = GMPro.Param1
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevNpcDropdown(shape)
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:LookdevBatch_GetCreatureFirstTags()
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevTagDropdown("creature", "", false)
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:LookdevBatch_GetCreatureSecondTags()
  local first = GMPro.Param1
  if not string.is_valid(first) then
    return nil
  end
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevTagDropdown("creature", first, true)
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:LookdevBatch_GetFurnitureFirstTags()
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevTagDropdown("furniture", "", false)
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:LookdevBatch_GetFurnitureSecondTags()
  local first = GMPro.Param1
  if not string.is_valid(first) then
    return nil
  end
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevTagDropdown("furniture", first, true)
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:LookdevBatch_GetPlantFirstTags()
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevTagDropdown("plant", "", false)
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:LookdevBatch_GetPlantSecondTags()
  local first = GMPro.Param1
  if not string.is_valid(first) then
    return nil
  end
  local s = CS.miHoYo.HYG.GM.GM.BuildLookdevTagDropdown("plant", first, true)
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:get_hyg_avatar_scene_config_id()
  local s = CS.miHoYo.HYG.GM.GM.BuildHYGAvatarSceneConfigIdDropdown()
  if not string.is_valid(s) then
    return nil
  end
  return GMDropdownFun:_get_value_list_dropdown(s)
end

function GMDropdownFun:get_bt_graph_dropdown()
  local list = list_to_table(CS.miHoYo.HYG.GM.GM.BuildBtGraphDropdown())
  if list == nil or #list == 0 then
    return nil
  end
  local dropdown_value_list = {}
  for _, name in ipairs(list) do
    table.insert(dropdown_value_list, {data = name, des = name})
  end
  return dropdown_value_list
end

function GMDropdownFun:get_query_graph_dropdown()
  local list = list_to_table(CS.miHoYo.HYG.GM.GM.BuildQueryGraphDropdown())
  if list == nil or #list == 0 then
    return nil
  end
  local dropdown_value_list = {}
  for _, name in ipairs(list) do
    table.insert(dropdown_value_list, {data = name, des = name})
  end
  return dropdown_value_list
end

return GMDropdownFun
