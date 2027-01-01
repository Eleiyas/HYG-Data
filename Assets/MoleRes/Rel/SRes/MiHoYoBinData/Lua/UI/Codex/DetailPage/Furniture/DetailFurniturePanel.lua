local M = G.Class("DetailFurniturePanel", "UI/Codex/DetailPage/DetailInfoPanelBase")
local base = G.DetailInfoPanelBase
local source_item_class = "UI/Item/SourceItem"
local info_item_class = "UI/Codex/DetailPage/Component/DetailInfoItem"
local material_panel_class = "UI/Codex/DetailPage/Component/DetailComponentItem"
local package_item_class = "UI/Codex/DetailPage/Component/DetailPackageItem"
local info_tips_config = {
  [1] = {
    title_id = "Codex_Type",
    detail_func = function(item_data)
      if item_data.IsUnlocked then
        return item_data.FurnTagClassifyCfg.fstname .. "/" .. item_data.FurnTagClassifyCfg.secname
      end
      return codex_module.default_lock_info
    end
  },
  [2] = {
    title_id = "Codex_Color",
    detail_func = function(item_data)
      if item_data.IsUnlocked then
        return item_data.IdCfg.tag_color
      end
      return codex_module.default_lock_info
    end
  },
  [3] = {
    title_id = "Codex_Material",
    detail_func = function(item_data)
      if item_data.IsUnlocked then
        return item_data.IdCfg.tag_material
      end
      return codex_module.default_lock_info
    end
  }
}

function M:init()
  base.init(self)
  self._basic_info_items = {}
  self._basic_info_item_count = #info_tips_config
  self._material_panel = nil
  self._lst_source_item = nil
  self._package_item = nil
  self._sources = nil
  self._source_iter = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_add_layout_config()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
end

function M:_add_layout_config()
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.title,
    data_extractor = M._title1_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.normal_info,
    data_extractor = M._type_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.normal_info,
    data_extractor = M._color_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.normal_info,
    data_extractor = M._material_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.material_info,
    data_extractor = M._component_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.group_info,
    data_extractor = M._package_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.title,
    data_extractor = M._title2_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.obtain_info,
    data_extractor = M._source_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.obtain_info,
    data_extractor = M._source_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.obtain_info,
    data_extractor = M._source_data_extractor
  })
end

function M:_title1_data_extractor(item_data)
  return true, UIUtil.get_text_by_id("Codex_BasicInfo")
end

function M:_title2_data_extractor(item_data)
  if #self._sources > 0 then
    return true, UIUtil.get_text_by_id("Codex_Source")
  else
    return false, nil
  end
end

function M:_source_data_extractor(item_data)
  self._source_iter = self._source_iter + 1
  if not self._sources or #self._sources == 0 or self._source_iter > #self._sources then
    return false, nil
  end
  local source = self._sources[self._source_iter]
  return true, source
end

function M:_source_obj_generator()
  local obj = UIUtil.load_prefab_set_parent(self._trans_tag_obtain, self._trans_obtain)
  return not_null(obj), obj.transform
end

function M:_package_obj_generator()
  return not_null(self._trans_tag_group), self._trans_tag_group
end

function M:_package_data_extractor(item_data)
  local data = {
    title = UIUtil.get_text_by_id("Codex_BelongSet"),
    package_id = item_data.FurnitureCfg.packageid
  }
  local package_data = data.package_id and codex_module:get_data_by_id(data.package_id) or nil
  return not is_null(package_data), data
end

function M:_component_data_extractor(item_data)
  local material_statics = self:_get_material_statics()
  if not self.item_data.IsUnlocked or material_statics == nil or #material_statics == 0 then
    return false, nil
  end
  local data = {
    title = UIUtil.get_text_by_id("Codex_Ingredient"),
    items = material_statics
  }
  return true, data
end

function M:_material_obj_generator()
  return not_null(self._trans_tag_material), self._trans_tag_material
end

function M:_color_data_extractor(item_data)
  local data = {
    title = UIUtil.get_text_by_id("Codex_Color"),
    detail = codex_module.default_lock_info
  }
  if item_data.IsUnlocked then
    data.detail = codex_module:get_item_color_tag_name(nil, item_data.IdCfg)
  end
  return true, data
end

function M:_material_data_extractor(item_data)
  local data = {
    title = UIUtil.get_text_by_id("Codex_Material"),
    detail = codex_module.default_lock_info
  }
  if item_data.IsUnlocked then
    data.detail = codex_module:get_item_material_tag_name(nil, item_data.IdCfg)
  end
  return true, data
end

function M:_type_data_extractor(item_data)
  local data = {
    title = UIUtil.get_text_by_id("Codex_Type"),
    detail = codex_module.default_lock_info
  }
  if item_data.IsUnlocked then
    data.detail = item_data.FurnTagClassifyCfg.fstname .. "/" .. item_data.FurnTagClassifyCfg.secname
  end
  return true, data
end

function M:_basic_info_obj_generator()
  local obj = UIUtil.load_prefab_set_parent(self._trans_info_item, self._trans_info_tips)
  return not_null(obj), obj.transform
end

function M:refresh(data)
  base.refresh(self, data)
  if is_null(data) then
    return
  end
  self._sources = flatbuffer_vector_to_table(data.ItemCfg, "sourceid")
  self._source_iter = 0
  self:refresh_components()
end

function M:_refresh_obtain_info()
end

function M:_get_material_statics()
  local recipe_data = self.item_data.RecipeCfg
  if is_null(recipe_data) then
    return {}
  end
  return {
    [1] = {
      id = recipe_data.itemid1,
      num = recipe_data.itemnum1
    },
    [2] = {
      id = recipe_data.itemid2,
      num = recipe_data.itemnum2
    },
    [3] = {
      id = recipe_data.itemid3,
      num = recipe_data.itemnum3
    },
    [4] = {
      id = recipe_data.itemid4,
      num = recipe_data.itemnum4
    },
    [5] = {
      id = recipe_data.itemid5,
      num = recipe_data.itemnum5
    }
  }
end

return M
