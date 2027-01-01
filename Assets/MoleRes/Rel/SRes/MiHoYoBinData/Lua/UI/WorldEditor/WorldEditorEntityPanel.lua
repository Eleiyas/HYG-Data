local default_l2_tab_icon_path = "UISprite/Load/LayerIcon/LayoutIcon_10.png"
local M = G.Class("WorldEditorEntityPanel", G.UIPanel)
local base = G.UIPanel

local function get_config_id(data)
  local config_id = 0
  if data ~= nil then
    if data.source == world_editor_module.edit_entity_source.inventory then
      config_id = data.itemData.ConFigID
    elseif data.source == world_editor_module.edit_entity_source.limbo or data.source == world_editor_module.edit_entity_source.scene then
      config_id = data.entityData.ConfigId
    end
  end
  return config_id
end

local ANIM_TRIGGERS = {
  "lifted",
  "lifted_all",
  "downed",
  "downed_all",
  "lift",
  "down",
  "lift_all",
  "down_all",
  "downed_switchtonormal",
  "downed_switchtoall",
  "lifted_switchtonormal",
  "lifted_switchtoall"
}

local function get_dyeing_key(dyeing_info_list)
  if not dyeing_info_list or dyeing_info_list.Count == 0 then
    return ""
  end
  local parts = {}
  for i = 0, dyeing_info_list.Count - 1 do
    parts[#parts + 1] = string.format("%d", dyeing_info_list[i].ColorBlockId)
  end
  return table.concat(parts, ",")
end

local function get_dyeing_key_from_data(data)
  if data.source == world_editor_module.edit_entity_source.inventory then
    local list = data.itemData.ItemFurnitureDyeing and data.itemData.ItemFurnitureDyeing.FurnitureRegionDyeingInfoList
    return get_dyeing_key(list)
  elseif data.source == world_editor_module.edit_entity_source.limbo or data.source == world_editor_module.edit_entity_source.scene then
    local list = data.entityData.protoData.entityFurnitureInfo and data.entityData.protoData.entityFurnitureInfo.furnitureRegionDyeingInfoList
    return get_dyeing_key(list)
  end
  return ""
end

local function get_ownship(data)
  local ownship
  if data ~= nil then
    if data.source == world_editor_module.edit_entity_source.inventory then
      ownship = data.itemOwnship
    elseif data.source == world_editor_module.edit_entity_source.limbo or data.source == world_editor_module.edit_entity_source.scene then
      ownship = data.entityData.protoData.ownerShip
    end
  end
  return ownship
end

function M:init()
  base.init(self)
  self._lv1_tab_items = {}
  self._lv2_tab_items = {}
  self._entity_items = {}
  self._blueprint_items = {}
  self._cache_entity_datas = {}
  self._index_dict = {}
  self._show_entity_datas = {}
  self._sort_type = nil
  self._sort_reverse = false
  self._filter_id_list = nil
  self._filter_tag_list = nil
  self._filter_group = nil
  self._npc_item_status_cache = {}
  self._show_expand = false
  self._show_lv2_tab = false
  self._show_owner_inventory = world_editor_module.ownership_type.all
  self._is_blueprint_mode = false
  self._anim_pose_dirty = false
end

function M:set_active(is_active)
  base.set_active(self, is_active)
end

function M:_init_classify_infos()
  self._classify_infos = list_to_table(BFurnTagClassifyCfg.GetClassifyInfos())
  self._cache_valid_tab_lv1 = {}
  self._cache_valid_tab_lv2 = {}
  local last_valid_lv1_tab_info
  for lv1_index, lv1_tab_info in ipairs(self._classify_infos) do
    local lv1_cfgs = list_to_table(BFurnTagClassifyCfg.GetCfgsByTag(lv1_tab_info.id))
    for _, cfg in ipairs(lv1_cfgs) do
      if self:_check_cfg_valid(cfg) then
        self._cache_valid_tab_lv1[lv1_tab_info.id] = true
        last_valid_lv1_tab_info = lv1_tab_info
        break
      end
    end
    local lv2_tab_infos = list_to_table(lv1_tab_info.secondClassifyInfos)
    for lv2_index, lv2_tab_info in ipairs(lv2_tab_infos) do
      local lv2_cfgs = list_to_table(BFurnTagClassifyCfg.GetCfgsByTag(lv2_tab_info.id))
      for _, cfg in ipairs(lv2_cfgs) do
        if self:_check_cfg_valid(cfg) then
          self._cache_valid_tab_lv2[lv2_tab_info.id] = true
          break
        end
      end
    end
  end
  if last_valid_lv1_tab_info then
    local lv2_tab_infos = list_to_table(last_valid_lv1_tab_info.secondClassifyInfos)
    if lv2_tab_infos[#lv2_tab_infos] and lv2_tab_infos[#lv2_tab_infos].id ~= world_editor_module.lv2_tab.drop then
      last_valid_lv1_tab_info:AddSecondClassifyInfo(world_editor_module.lv2_tab.drop, UIUtil.get_text_by_id("WorldEditor_Type_Limbo"), "UISprite/Load/LayerIcon/LayoutIcon_box.png")
    end
  end
  if self.holder:get_edit_scene_type() ~= world_editor_module.edit_scene_type.npc_house then
    table.insert(self._classify_infos, 1, {
      id = world_editor_module.lv1_tab.all,
      name = UIUtil.get_text_by_id("UGC_ITEM_CLASSIFY_TOTAL"),
      iconPath = default_l2_tab_icon_path,
      secondClassifyInfos = {}
    })
  end
  if self.holder:get_edit_scene_type() == world_editor_module.edit_scene_type.npc_house then
    table.insert(self._classify_infos, 1, {
      id = world_editor_module.lv1_tab.npc_recommend,
      name = UIUtil.get_text_by_id("Npc_HouseOrder_Recommend_Furnitrue"),
      secondClassifyInfos = {
        {
          id = world_editor_module.lv2_tab.npc_required,
          name = UIUtil.get_text_by_id("Npc_HouseOrder_Filter_Required"),
          iconPath = "UISprite/Load/NpcHouse/NPCDreamHouse_MustEquip.png"
        },
        {
          id = world_editor_module.lv2_tab.npc_optional,
          name = UIUtil.get_text_by_id("Npc_HouseOrder_Filter_Optional"),
          iconPath = "UISprite/Load/NpcHouse/NPCDreamHouse_optionalEquip.png"
        }
      }
    })
  end
  if self.holder:get_edit_scene_type() ~= world_editor_module.edit_scene_type.npc_house and new_blueprint_module:is_unlocked() then
    local blueprint_lv2_infos = {
      {
        id = world_editor_module.lv2_tab.blueprint_official,
        name = UIUtil.get_text_by_id("WorldEditor_Blueprint_OfficialTab"),
        iconPath = "UISprite/Load/TabIcon/Tab_Icon_Offical.png"
      }
    }
    if new_blueprint_module:is_custom_blueprint_unlocked() then
      table.insert(blueprint_lv2_infos, {
        id = world_editor_module.lv2_tab.blueprint_custom,
        name = UIUtil.get_text_by_id("WorldEditor_Blueprint_CustomTab"),
        iconPath = "UISprite/Load/TabIcon/Tab_Icon_Customise.png"
      })
    end
    if new_blueprint_module:is_copied_blueprint_unlocked() then
      table.insert(blueprint_lv2_infos, {
        id = world_editor_module.lv2_tab.blueprint_copied,
        name = UIUtil.get_text_by_id("WorldEditor_Blueprint_CopiedTab"),
        iconPath = "UISprite/Load/TabIcon/Tab_Icon_Customise.png"
      })
    end
    table.insert(self._classify_infos, {
      id = world_editor_module.lv1_tab.blueprint,
      name = UIUtil.get_text_by_id("WorldEditor_Blueprint_TabName"),
      secondClassifyInfos = blueprint_lv2_infos
    })
  end
end

function M:_on_inventory_ownership_changed(previous_ownership)
  local npc = world_editor_module.ownership_type.npc
  local was_npc = previous_ownership == npc
  local is_npc = self._show_owner_inventory == npc
  if was_npc ~= is_npc and self.holder:get_edit_scene_type() == world_editor_module.edit_scene_type.npc_house then
    self:_refresh_other_tab_visibility()
  end
end

function M:_check_cfg_valid(cfg)
  local edit_scene_type = self.holder:get_edit_scene_type()
  if edit_scene_type == world_editor_module.edit_scene_type.outdoor then
    return cfg.showInWorldEditor
  elseif edit_scene_type == world_editor_module.edit_scene_type.player_house or edit_scene_type == world_editor_module.edit_scene_type.npc_house then
    return cfg.showInHouse
  end
  return false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._filter_panel = self:add_panel_async("UI/WorldEditor/WorldEditorFilter/WorldEditorFilterPanel", nil, self.holder.trans)
  self._scroll_entity_full:SetFrameLoadingSettings(true, 1)
  UIUtil.set_active(self._trans_lv1_tab_item, false)
  UIUtil.set_active(self._trans_lv2_tab_item, false)
  UIUtil.set_active(self._trans_filter, false)
  UIUtil.set_active(self._trans_blueprint_group, false)
end

function M:register_events()
  base.register_events(self)
  self._on_limbo_or_inventory_updated_merged, self._limbo_or_inventory_updated_ctrl = FuncMergeUtil.new(pack(self, M._on_limbo_or_inventory_updated), {same_frame = true, leading = false})
  self:add_evt_listener(EventID.WorldEdit.LuaUI.LimboOrInventoryUpdated, self._on_limbo_or_inventory_updated_merged)
  self:add_evt_listener(EventID.WorldEdit.LuaUI.NewBlueprintDataChanged, pack(self, M._refresh_blueprint_items))
  self._on_tracking_changed_merged, self._tracking_changed_ctrl = FuncMergeUtil.new(pack(self, M._on_tracking_changed), {same_frame = true, leading = false})
  self:add_evt_listener(EventID.LuaTrackingChange, self._on_tracking_changed_merged)
  self:add_evt_listener(EventID.LuaTrackTypeChange, self._on_tracking_changed_merged)
  self:add_evt_listener(EventID.UpdateTrackingInfo, self._on_tracking_changed_merged)
  self:add_evt_listener(EventID.OnTrackingExpired, self._on_tracking_changed_merged)
  self:add_evt_listener(EventID.ForceUpdateTrackingData, self._on_tracking_changed_merged)
end

function M:unregister_events()
  if self._limbo_or_inventory_updated_ctrl then
    self._limbo_or_inventory_updated_ctrl:dispose()
    self._limbo_or_inventory_updated_ctrl = nil
    self._on_limbo_or_inventory_updated_merged = nil
  end
  if self._tracking_changed_ctrl then
    self._tracking_changed_ctrl:dispose()
    self._tracking_changed_ctrl = nil
    self._on_tracking_changed_merged = nil
  end
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.L1, M._on_gamepad_switch_lv1_tab, ActionType.EType.ButtonReleased)
  self:bind_input_and_fun(ActionType.Act.R1, M._on_gamepad_switch_lv1_tab, ActionType.EType.ButtonReleased)
  self:bind_input_and_fun(ActionType.Act.L2, M._on_gamepad_switch_lv2_tab, ActionType.EType.ButtonReleased)
  self:bind_input_and_fun(ActionType.Act.R2, M._on_gamepad_switch_lv2_tab, ActionType.EType.ButtonReleased)
end

function M:on_enable()
  base.on_enable(self)
  if self._is_blueprint_mode then
    self:_refresh_blueprint_items()
  else
    self:refresh_entity_items(true)
  end
  if self._show_expand or self._anim_pose_dirty then
    self:init_anim_trigger()
    self._anim_pose_dirty = false
  end
end

function M:refresh_on_enter()
  self._filter_panel:change_state(EUIState.Hide)
  self._is_blueprint_mode = false
  self:_switch_scroll_mode(false)
  self:_create_sort_panel()
  self:_refresh_lv1_tabs()
  if self._lv1_tab_items[1] then
    self._lv1_tab_items[1]:set_select(true)
  end
  if self._show_owner_inventory == world_editor_module.ownership_type.npc and self.holder:get_edit_scene_type() == world_editor_module.edit_scene_type.npc_house then
    self:_refresh_other_tab_visibility()
  end
  if self._tog_expand.isOn then
    self._tog_expand.isOnValue = false
    self:_refresh_expand(false)
    self:init_anim_trigger()
  end
end

function M:init_anim_trigger()
  for i = 1, #ANIM_TRIGGERS do
    self._animator:ResetTrigger(ANIM_TRIGGERS[i])
  end
  if self._show_expand then
    local trigger = self._show_lv2_tab and "lifted" or "lifted_all"
    self._animator:SetTrigger(trigger)
  else
    local trigger = self._show_lv2_tab and "downed" or "downed_all"
    self._animator:SetTrigger(trigger)
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  base.on_close(self)
  self._scroll_entity:Close()
  self._scroll_entity_full:Close()
  self._scroll_blueprint:Close()
  self._scroll_blueprint_full:Close()
  self._filter_panel:change_state(EUIState.Hide)
end

function M:on_leave_entity_mode()
  self._scroll_entity:Close()
  self._scroll_entity_full:Close()
  self._scroll_blueprint:Close()
  self._scroll_blueprint_full:Close()
  self._filter_panel:change_state(EUIState.Hide)
end

function M:on_destroy()
  base.on_destroy(self)
  self._scroll_entity:Close()
  self._scroll_entity_full:Close()
  self._scroll_blueprint:Close()
  self._scroll_blueprint_full:Close()
end

function M:_refresh_lv1_tabs()
  self:_init_classify_infos()
  for index, lv1_tab_info in ipairs(self._classify_infos) do
    if table.contains(world_editor_module.lv1_tab, lv1_tab_info.id) or self._cache_valid_tab_lv1[lv1_tab_info.id] then
      local lv1_tab_item = self._lv1_tab_items[index]
      if not lv1_tab_item then
        local go = UIUtil.load_prefab_set_parent(self._trans_lv1_tab_item, self._trans_lv1_tab_parent)
        lv1_tab_item = self:add_panel("UI/WorldEditor/WorldEditorEntityLv1TabItem", go)
        self._lv1_tab_items[index] = lv1_tab_item
      end
      lv1_tab_item.trans:SetAsLastSibling()
      lv1_tab_item:set_extra_data(lv1_tab_info)
      lv1_tab_item:refresh_view()
    elseif self._lv1_tab_items[index] then
      self._lv1_tab_items[index]:set_extra_data(nil)
      self._lv1_tab_items[index]:refresh_view()
    end
  end
end

function M:_refresh_other_tab_visibility()
  for index, tab_info in ipairs(self._classify_infos) do
    local tab_item = self._lv1_tab_items[index]
    if tab_item and TagUtil.tag_string_to_uint(tab_info.id) == EntityTagTags.Tags.furniture_other then
      local show_tab = self._show_owner_inventory ~= world_editor_module.ownership_type.npc and self._cache_valid_tab_lv1[tab_info.id]
      tab_item:set_extra_data(show_tab and tab_info or nil)
      tab_item:refresh_view()
      return
    end
  end
end

function M:restore_selected_lv1_tab_visual()
  local select_id = self._select_lv1_tab_info and self._select_lv1_tab_info.id
  if select_id == nil or self._classify_infos == nil then
    return
  end
  for index, info in ipairs(self._classify_infos) do
    if info.id == select_id then
      local item = self._lv1_tab_items[index]
      if item ~= nil then
        item:force_toggle_visual(true)
      end
      return
    end
  end
end

function M:set_select_lv1_tab(lv1_tab_info)
  self._select_lv1_tab_info = lv1_tab_info
  local is_blueprint = self:_is_blueprint_tab()
  if self._is_blueprint_mode ~= is_blueprint then
    self._is_blueprint_mode = is_blueprint
    self:_switch_scroll_mode(is_blueprint)
  end
  self:refresh_lv2_tabs()
  if is_blueprint then
    self:_refresh_blueprint_items()
  else
    self:refresh_entity_items()
    self:_active_lv2_tabs_with_filter()
  end
end

function M:select_blueprint_tab()
  for index, lv1_tab_info in ipairs(self._classify_infos) do
    if lv1_tab_info.id == world_editor_module.lv1_tab.blueprint then
      local lv1_tab_item = self._lv1_tab_items[index]
      if lv1_tab_item then
        lv1_tab_item:set_select(true)
      end
      return
    end
  end
end

function M:locate_blueprint(domain, key)
  self:select_blueprint_tab()
  self:_select_lv2_all_tab()
  self:_scroll_to_blueprint(domain, key)
end

function M:_select_lv2_all_tab()
  local lv2_tab_item = self._lv2_tab_items[1]
  if lv2_tab_item == nil then
    return
  end
  local tab_info = lv2_tab_item:get_tab_info()
  if tab_info == nil or tab_info.id ~= world_editor_module.lv2_tab.all then
    return
  end
  lv2_tab_item:set_select(true)
end

function M:_scroll_to_blueprint(domain, key)
  local index = self:_find_blueprint_show_index(domain, key)
  if index < 0 then
    return
  end
  local scroller = self._show_expand and self._scroll_blueprint_full or self._scroll_blueprint
  if is_null(scroller) then
    return
  end
  scroller:MoveTo(index, 0)
  scroller:RefreshCurrent()
end

function M:_find_blueprint_show_index(domain, key)
  local show_data = self._blueprint_show_data
  if show_data == nil then
    return -1
  end
  local category = self:_get_blueprint_category_by_domain(domain)
  if category == nil then
    return -1
  end
  local is_official = category == "official"
  for i, data in ipairs(show_data) do
    if data.category == category then
      local data_key = is_official and data.blueprint_id or data.bp_guid
      if data_key == key then
        return i - 1
      end
    end
  end
  return -1
end

function M:_get_blueprint_category_by_domain(domain)
  local domains = new_blueprint_module.BLUEPRINT_DOMAIN
  if domain == domains.official then
    return "official"
  end
  if domain == domains.custom then
    return "custom"
  end
  if domain == domains.copied then
    return "copied"
  end
  return nil
end

function M:set_select_lv2_tab(lv2_tab_info)
  self._select_lv2_tab_info = lv2_tab_info
  if self:_is_blueprint_tab() then
    self:_refresh_blueprint_items()
  else
    self:refresh_entity_items()
  end
end

function M:get_select_lv1_tab_info()
  return self._select_lv1_tab_info
end

function M:get_select_lv2_tab_info()
  return self._select_lv2_tab_info
end

local function collect_selectable_tabs(items, max_index, select_id)
  local selectable = {}
  local cur_pos = 0
  for i = 1, max_index do
    local item = items[i]
    if item and item:is_selectable() then
      selectable[#selectable + 1] = item
      if select_id ~= nil and item._extra_data.id == select_id then
        cur_pos = #selectable
      end
    end
  end
  return selectable, cur_pos
end

local function step_tab_selection(items, max_index, select_id, dir)
  local selectable, cur_pos = collect_selectable_tabs(items, max_index, select_id)
  if #selectable == 0 then
    return false
  end
  local target_pos
  if cur_pos == 0 then
    target_pos = 0 < dir and 1 or #selectable
  else
    target_pos = cur_pos + dir
  end
  if target_pos < 1 or target_pos > #selectable then
    return false
  end
  selectable[target_pos]:set_select(true)
  return true
end

function M:_on_gamepad_switch_lv1_tab(action)
  if not self._classify_infos then
    return false
  end
  local dir = action.type == ActionType.Act.R1 and 1 or -1
  local select_id = self._select_lv1_tab_info and self._select_lv1_tab_info.id
  step_tab_selection(self._lv1_tab_items, #self._classify_infos, select_id, dir)
end

function M:_on_gamepad_switch_lv2_tab(action)
  if not self._show_lv2_tab then
    return false
  end
  local is_l2 = action.type == ActionType.Act.L2
  if is_l2 and not is_null(RuntimeWorldEditor.Current) and RuntimeWorldEditor.Current:IsGamepadModifierPressConsumed() then
    return true
  end
  local dir = action.type == ActionType.Act.R2 and 1 or -1
  local select_id = self._select_lv2_tab_info and self._select_lv2_tab_info.id
  step_tab_selection(self._lv2_tab_items, #self._lv2_tab_items, select_id, dir)
  return true
end

function M:refresh_lv2_tabs()
  if not self._select_lv1_tab_info then
    return
  end
  local lv2_tab_infos = list_to_table(self._select_lv1_tab_info.secondClassifyInfos)
  if not lv2_tab_infos[1] or lv2_tab_infos[1].id ~= world_editor_module.lv2_tab.all then
    table.insert(lv2_tab_infos, 1, {
      id = world_editor_module.lv2_tab.all,
      name = UIUtil.get_text_by_id("UGC_ITEM_CLASSIFY_TOTAL"),
      iconPath = default_l2_tab_icon_path
    })
  end
  local index = 0
  for _, lv2_tab_info in ipairs(lv2_tab_infos) do
    if table.contains(world_editor_module.lv2_tab, lv2_tab_info.id) or self._cache_valid_tab_lv2[lv2_tab_info.id] then
      index = index + 1
      local lv2_tab_item = self._lv2_tab_items[index]
      if not lv2_tab_item then
        local go = UIUtil.load_prefab_set_parent(self._trans_lv2_tab_item, self._trans_lv2_tab_parent)
        lv2_tab_item = self:add_panel("UI/WorldEditor/WorldEditorEntityLv2TabItem", go)
        self._lv2_tab_items[index] = lv2_tab_item
      end
      lv2_tab_item:set_extra_data(lv2_tab_info)
      lv2_tab_item:refresh_view()
    end
  end
  for i = index + 1, #self._lv2_tab_items do
    local lv2_tab_item = self._lv2_tab_items[i]
    lv2_tab_item:set_extra_data(nil)
    lv2_tab_item:refresh_view()
  end
  if 1 < #lv2_tab_infos then
    local last_show_lv2_tab = self._show_lv2_tab
    self._show_lv2_tab = true
    UIUtil.set_active(self._trans_lv2_tab_parent, true)
    if self._lv2_tab_items[1] then
      self._lv2_tab_items[1]:set_select(true)
    end
    if last_show_lv2_tab ~= self._show_lv2_tab then
      local trigger = self._show_expand and "lifted_switchtonormal" or "downed_switchtonormal"
      self._animator:SetTrigger(trigger)
    end
  else
    local last_show_lv2_tab = self._show_lv2_tab
    self._show_lv2_tab = false
    UIUtil.set_active(self._trans_lv2_tab_parent, false)
    self:set_select_lv2_tab(lv2_tab_infos[1])
    if last_show_lv2_tab ~= self._show_lv2_tab then
      local trigger = self._show_expand and "lifted_switchtoall" or "downed_switchtoall"
      self._animator:SetTrigger(trigger)
    end
  end
end

function M:refresh_entity_items(keep_pos)
  self:_sync_params_to_cs()
  local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  local npc_id_list, npc_tag_list = self:_get_npc_recommend_lists()
  self._show_entity_count = handler:UIRefreshEntityItems(self:_get_effective_tag(), npc_id_list, npc_tag_list)
  self:_refresh_entity_items_view(keep_pos)
end

function M:_get_effective_tag()
  if self._select_lv2_tab_info and self._select_lv2_tab_info.id and self._select_lv2_tab_info.id ~= world_editor_module.lv2_tab.all then
    return self._select_lv2_tab_info.id
  end
  return self._select_lv1_tab_info and self._select_lv1_tab_info.id or ""
end

function M:_get_npc_recommend_lists()
  local tag = self:_get_effective_tag()
  if tag == world_editor_module.lv1_tab.npc_recommend or tag == world_editor_module.lv2_tab.npc_required or tag == world_editor_module.lv2_tab.npc_optional then
    local id_list, tag_list = self:_parse_dream_house_recommend_item_params(tag)
    local cs_id_list = CS.System.Collections.Generic.List(CS.System.UInt32)()
    if id_list then
      for _, v in ipairs(id_list) do
        cs_id_list:Add(v)
      end
    end
    local cs_tag_list = CS.System.Collections.Generic.List(CS.System.UInt32)()
    if tag_list then
      for _, v in ipairs(tag_list) do
        cs_tag_list:Add(v)
      end
    end
    return cs_id_list, cs_tag_list
  end
  return nil, nil
end

function M:_sync_params_to_cs()
  local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  handler:UISetEditSceneType(self.holder:get_edit_scene_type())
  handler:UISetSortParams(self._sort_type or world_editor_module.sort_type.usage, self._sort_reverse or false)
  handler:UISetOwnershipType(self._show_owner_inventory or world_editor_module.ownership_type.all)
  if self.holder:get_edit_scene_type() == world_editor_module.edit_scene_type.npc_house then
    self:_build_npc_item_status_cache()
    local NpcItemStatus = CS.miHoYo.HYG.WorldEdit.Runtime.RuntimeEICEntityEditHandler.NpcItemStatus
    local cs_cache = CS.System.Collections.Generic.Dictionary(CS.System.UInt32, NpcItemStatus)()
    for config_id, status in pairs(self._npc_item_status_cache) do
      local s = NpcItemStatus()
      s.isBestChoice = status.is_best_choice
      s.isSubmitTag = status.is_submit_tag
      cs_cache:Add(config_id, s)
    end
    handler:UISetNpcItemStatusCache(cs_cache)
  else
    handler:UISetNpcItemStatusCache(nil)
  end
end

function M:_sync_filter_to_cs()
  local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  handler:UIClearFilter()
  if self._filter_id_list then
    local cs_list = CS.System.Collections.Generic.List(CS.System.UInt32)()
    for _, id in ipairs(self._filter_id_list) do
      cs_list:Add(id)
    end
    handler:UISetFilterIdList(cs_list)
  end
  if self._filter_tag_list then
    local cs_list = CS.System.Collections.Generic.List(CS.System.String)()
    for _, tag in ipairs(self._filter_tag_list) do
      cs_list:Add(tostring(tag))
    end
    handler:UISetFilterTagList(cs_list)
  end
  if self._filter_group then
    local UIFilterGroup = CS.miHoYo.HYG.WorldEdit.Runtime.RuntimeEICEntityEditHandler.UIFilterGroup
    local cs_groups = CS.System.Collections.Generic.List(UIFilterGroup)()
    for _, group_data in ipairs(self._filter_group) do
      local fg = UIFilterGroup()
      if group_data.tags and #group_data.tags > 0 then
        fg.tags = CS.System.Collections.Generic.List(CS.System.String)()
        for _, tag in ipairs(group_data.tags) do
          fg.tags:Add(tostring(tag))
        end
      end
      if group_data.ids then
        fg.ids = CS.System.Collections.Generic.Dictionary(CS.System.Int32, CS.System.Collections.Generic.List(CS.System.UInt32))()
        for sub_group_id, target_ids in pairs(group_data.ids) do
          local id_list = CS.System.Collections.Generic.List(CS.System.UInt32)()
          for _, tid in ipairs(target_ids) do
            id_list:Add(tid)
          end
          fg.ids:Add(sub_group_id, id_list)
        end
      end
      cs_groups:Add(fg)
    end
    handler:UISetFilterGroups(cs_groups)
  end
end

function M:_refresh_cache_entity_datas()
  local select_tag
  if self._select_lv2_tab_info.id and self._select_lv2_tab_info.id ~= world_editor_module.lv2_tab.all then
    select_tag = self._select_lv2_tab_info.id
  else
    select_tag = self._select_lv1_tab_info.id
  end
  table.clear(self._cache_entity_datas)
  table.clear(self._index_dict)
  if select_tag == world_editor_module.lv1_tab.npc_recommend or select_tag == world_editor_module.lv2_tab.npc_required or select_tag == world_editor_module.lv2_tab.npc_optional then
    self:_refresh_npc_recommend_entity_datas()
  elseif select_tag == world_editor_module.lv2_tab.drop then
    local limbo_datas = dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.limboEntities)
    for _, limbo_data in ipairs(limbo_datas) do
      if limbo_data.entityData.protoData.sceneType == IdType.Drop then
        self:_add_cache_data(limbo_data)
      end
    end
  elseif select_tag == world_editor_module.lv1_tab.all then
    local inventory_datas = dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.inventoryEntities)
    for _, inventory_data in ipairs(inventory_datas) do
      if not self:filter_special_data(inventory_data.itemData.ConFigID) then
        self:_add_cache_data(inventory_data)
      end
    end
    local limbo_datas = dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.limboEntities)
    for _, limbo_data in ipairs(limbo_datas) do
      if limbo_data.entityData.protoData.sceneType ~= IdType.Drop and not self:filter_special_data(limbo_data.entityData.ConfigId) then
        self:_add_cache_data(limbo_data)
      end
    end
  else
    local tag_cfgs = list_to_table(BFurnTagClassifyCfg.GetCfgsByTag(select_tag))
    local check_tag_list = {}
    for _, cfg in ipairs(tag_cfgs) do
      if self:_check_cfg_valid(cfg) then
        if string.is_valid(cfg.thirdtagtype) then
          table.insert(check_tag_list, cfg.thirdtagtype)
        elseif string.is_valid(cfg.scetagtype) then
          table.insert(check_tag_list, cfg.scetagtype)
        elseif string.is_valid(cfg.fsttagtype) then
          table.insert(check_tag_list, cfg.fsttagtype)
        end
      end
    end
    local inventory_datas = dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.inventoryEntities)
    for _, inventory_data in ipairs(inventory_datas) do
      if TagUtil.config_has_any_tag_by_string_list(inventory_data.itemData.ConFigID, check_tag_list) and not self:filter_special_data(inventory_data.itemData.ConFigID) then
        self:_add_cache_data(inventory_data)
      end
    end
    local limbo_datas = dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.limboEntities)
    for _, limbo_data in ipairs(limbo_datas) do
      if limbo_data.entityData.protoData.sceneType ~= IdType.Drop and TagUtil.config_has_any_tag_by_string_list(limbo_data.entityData.ConfigId, check_tag_list) and not self:filter_special_data(limbo_data.entityData.ConfigId) then
        self:_add_cache_data(limbo_data)
      end
    end
  end
end

function M:_add_cache_data(data)
  local config_id, dyeing_key
  if data.source == world_editor_module.edit_entity_source.inventory then
    config_id = data.itemData.ConFigID
    local dyeing_info_list = data.itemData.ItemFurnitureDyeing and data.itemData.ItemFurnitureDyeing.FurnitureRegionDyeingInfoList
    dyeing_key = get_dyeing_key(dyeing_info_list)
  elseif data.source == world_editor_module.edit_entity_source.limbo or data.source == world_editor_module.edit_entity_source.scene then
    config_id = data.entityData.ConfigId
    local dyeing_info_list = data.entityData.protoData.entityFurnitureInfo and data.entityData.protoData.entityFurnitureInfo.furnitureRegionDyeingInfoList
    dyeing_key = get_dyeing_key(dyeing_info_list)
  end
  if not config_id then
    return
  end
  local merge_key = string.format("%d|%s", config_id, dyeing_key)
  if self.holder:get_edit_scene_type() == world_editor_module.edit_scene_type.npc_house then
    local ownship = get_ownship(data)
    if ownship and ownship.detailCase ~= Ownership.DetailOneofCase.PlayerUid then
      merge_key = "npc_" .. merge_key
    end
  end
  if not self._index_dict[merge_key] then
    self._index_dict[merge_key] = #self._cache_entity_datas + 1
    table.insert(self._cache_entity_datas, {data})
  else
    local index = self._index_dict[merge_key]
    table.insert(self._cache_entity_datas[index], data)
  end
end

function M:filter_special_data(config_id)
  if self.holder:get_edit_scene_type() ~= world_editor_module.edit_scene_type.outdoor then
    return false
  end
  local entity_put_type = GameplayUtilities.Furniture.GetEntityTypeFromClassification(config_id)
  local entity_cfg
  if entity_put_type and entity_put_type ~= 0 then
    entity_cfg = BEntityCfg.GetConfig(config_id, entity_put_type)
  end
  entity_cfg = entity_cfg or BEntityCfg.GetConfig(config_id)
  return entity_cfg and (entity_cfg.placecfgid == 202 or entity_cfg.placecfgid == 203)
end

function M:_refresh_show_entity_datas()
  table.clear(self._show_entity_datas)
  self:_apply_filter_and_search()
  self:_apply_sort()
end

function M:_apply_filter_and_search()
  local need_filter_data = self:_get_before_filter_data()
  if not self:_has_filter() then
    for _, data in ipairs(need_filter_data) do
      table.insert(self._show_entity_datas, data)
    end
    return
  end
  for _, datas in ipairs(need_filter_data) do
    local data = datas[1]
    if data then
      local config_id = get_config_id(data)
      if config_id and config_id ~= 0 and self:_is_item_filtered(config_id) then
        table.insert(self._show_entity_datas, datas)
      end
    end
  end
end

function M:_get_before_filter_data()
  if self.holder:get_edit_scene_type() ~= world_editor_module.edit_scene_type.npc_house then
    return self._cache_entity_datas
  end
  if self._show_owner_inventory == world_editor_module.ownership_type.all then
    return self._cache_entity_datas
  end
  local filter_data = {}
  for i, datas in ipairs(self._cache_entity_datas) do
    if 0 < #datas then
      local ownship = get_ownship(datas[1])
      if ownship then
        if self._show_owner_inventory == world_editor_module.ownership_type.npc then
          if ownship.detailCase == Ownership.DetailOneofCase.NpcCfgId then
            table.insert(filter_data, datas)
          end
        elseif self._show_owner_inventory == world_editor_module.ownership_type.player and ownship.detailCase == Ownership.DetailOneofCase.PlayerUid then
          table.insert(filter_data, datas)
        end
      end
    end
  end
  return filter_data
end

function M:_is_item_filtered(config_id)
  if self._filter_id_list and #self._filter_id_list > 0 and table.contains(self._filter_id_list, config_id) then
    return true
  end
  if self._filter_tag_list and 0 < #self._filter_tag_list then
    if TagUtil.config_has_any_tag_by_string_list(config_id, self._filter_tag_list) then
      return true
    end
    if TagUtil.config_has_any_tag_by_uint_list(config_id, self._filter_tag_list) then
      return true
    end
  end
  if self._filter_group then
    local has_non_empty_group = false
    for group_id, filter_info in ipairs(self._filter_group) do
      if filter_info.tags and 0 < #filter_info.tags then
        has_non_empty_group = true
        local group_matched = TagUtil.config_has_any_tag_by_string_list(config_id, filter_info.tags) or TagUtil.config_has_any_tag_by_uint_list(config_id, filter_info.tags)
        if not group_matched then
          return false
        end
      end
      if filter_info.ids then
        local group_matched = false
        local has_ids = false
        for _, target_ids in pairs(filter_info.ids) do
          has_non_empty_group = true
          has_ids = true
          if table.contains(target_ids, config_id) then
            group_matched = true
            break
          end
        end
        if not group_matched and has_ids then
          return false
        end
      end
    end
    if has_non_empty_group then
      return true
    end
  end
  return false
end

function M:_sync_tab_check_params_to_cs()
  local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  handler:UISetEditSceneType(self.holder:get_edit_scene_type())
  handler:UISetOwnershipType(self._show_owner_inventory or world_editor_module.ownership_type.all)
end

function M:_build_npc_recommend_cs_lists(tab_id)
  if tab_id ~= world_editor_module.lv1_tab.npc_recommend and tab_id ~= world_editor_module.lv2_tab.npc_required and tab_id ~= world_editor_module.lv2_tab.npc_optional then
    return nil, nil
  end
  local id_list, tag_list = self:_parse_dream_house_recommend_item_params(tab_id)
  local cs_id_list = CS.System.Collections.Generic.List(CS.System.UInt32)()
  if id_list then
    for _, v in ipairs(id_list) do
      cs_id_list:Add(v)
    end
  end
  local cs_tag_list = CS.System.Collections.Generic.List(CS.System.UInt32)()
  if tag_list then
    for _, v in ipairs(tag_list) do
      cs_tag_list:Add(v)
    end
  end
  return cs_id_list, cs_tag_list
end

function M:_active_lv1_tabs_with_filter()
  if not self:_has_filter() then
    for _, lv1_tab_item in pairs(self._lv1_tab_items) do
      if lv1_tab_item then
        lv1_tab_item:set_toggle_interactable(true)
      end
    end
    return
  end
  self:_sync_tab_check_params_to_cs()
  local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  for i, lv1_tab_item in pairs(self._lv1_tab_items) do
    if lv1_tab_item and lv1_tab_item._extra_data then
      local tab_id = lv1_tab_item._extra_data.id
      local npc_id_list, npc_tag_list = self:_build_npc_recommend_cs_lists(tab_id)
      local has_valid_item = handler:UICheckTabHasFilteredItem(tab_id, npc_id_list, npc_tag_list)
      lv1_tab_item:set_toggle_interactable(has_valid_item)
    end
  end
end

function M:_active_lv2_tabs_with_filter()
  if not self:_has_filter() then
    for _, lv2_tab_item in pairs(self._lv2_tab_items) do
      if lv2_tab_item then
        lv2_tab_item:set_toggle_interactable(true)
      end
    end
    return
  end
  if not self._select_lv1_tab_info then
    return
  end
  self:_sync_tab_check_params_to_cs()
  local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  for i, lv2_tab_item in pairs(self._lv2_tab_items) do
    local tab_info = lv2_tab_item and lv2_tab_item:get_tab_info()
    if tab_info then
      local tab_id = tab_info.id
      local check_tab_id = tab_id == world_editor_module.lv2_tab.all and self._select_lv1_tab_info.id or tab_id
      local npc_id_list, npc_tag_list = self:_build_npc_recommend_cs_lists(check_tab_id)
      local has_valid_item = handler:UICheckTabHasFilteredItem(check_tab_id, npc_id_list, npc_tag_list)
      lv2_tab_item:set_toggle_interactable(has_valid_item)
    end
  end
end

function M:_has_filter()
  local has_filter = self._filter_tag_list ~= nil or self._filter_id_list ~= nil
  local has_filter_group = self._filter_group ~= nil
  if not has_filter and not has_filter_group then
    return false
  end
  return true
end

function M:_apply_sort()
  if self._sort_type == world_editor_module.sort_type.suit then
    table.sort(self._show_entity_datas, not self._sort_reverse and self._sort_by_suit or self._sort_by_suit_reverse)
  elseif self._sort_type == world_editor_module.sort_type.rarity then
    table.sort(self._show_entity_datas, not self._sort_reverse and self._sort_by_rarity or self._sort_by_rarity_reverse)
  elseif self.holder:get_edit_scene_type() == world_editor_module.edit_scene_type.npc_house then
    self:_build_npc_item_status_cache()
    if not self._sort_reverse then
      table.sort(self._show_entity_datas, function(a, b)
        return self:_sort_npc_dream_house(a, b)
      end)
    else
      table.sort(self._show_entity_datas, function(a, b)
        return self:_sort_npc_dream_house_reverse(a, b)
      end)
    end
  else
    table.sort(self._show_entity_datas, not self._sort_reverse and self._sort_helper or self._sort_helper_reverse)
  end
end

function M:_refresh_entity_items_view(keep_pos)
  if self._is_blueprint_mode then
    return
  end
  local old_left_index = -1
  if keep_pos then
    old_left_index = self:_get_left_index()
  end
  if self._show_expand then
    self._scroll_entity_full:SetFrameLoadingSettings(false)
  end
  local count = self._show_entity_count or 0
  self._scroll_entity:Init(pack(self, M._refresh_entity_item), count)
  self._scroll_entity_full:Init(pack(self, M._refresh_entity_item), count)
  UIUtil.set_active(self._trans_empty_tips, count <= 0)
  if keep_pos and old_left_index ~= -1 then
    if not self._show_expand then
      self._scroll_entity:MoveTo(old_left_index, 0)
      self._scroll_entity:RefreshCurrent()
    else
      self._scroll_entity_full:MoveTo(old_left_index, 0)
      self._scroll_entity_full:RefreshCurrent()
    end
  end
  self:_clamp_navi_focus_to_count(count)
end

function M:_clamp_navi_focus_to_count(count)
  count = count or 0
  self:_clamp_navi_focus_one(self._scroll_entity, count)
  self:_clamp_navi_focus_one(self._scroll_entity_full, count)
end

function M:_clamp_navi_focus_one(scroller, count)
  local navi = self:_get_navi_scroll(scroller)
  if not navi then
    return
  end
  local index = navi.curIndex or 0
  local clamped = index
  if count <= 0 then
    clamped = 0
  elseif index > count - 1 then
    clamped = count - 1
  elseif index < 0 then
    clamped = 0
  end
  if clamped == index then
    return
  end
  navi.curIndex = clamped
  if InputManagerIns:is_joystick() and navi.isSelect and not is_null(scroller) then
    scroller:ScrollTo(clamped)
    navi:Focus()
  end
end

function M:_refresh_entity_item(trans, index)
  local instance_id = trans:GetInstanceID()
  local entity_item = self._entity_items[instance_id]
  if not entity_item then
    entity_item = self:add_panel("UI/WorldEditor/WorldEditorEntityItem", trans)
    self._entity_items[instance_id] = entity_item
  end
  entity_item:set_extra_data(index)
  entity_item:refresh_view()
end

function M:_add_ui_listener()
  self:bind_callback(self._tog_expand, pack(self, M._on_tog_expand_click))
  self:bind_callback(self._btn_filter, pack(self, M._on_btn_filter_click))
  self:bind_callback(self._btn_sort, pack(self, M._on_btn_sort_click))
  self:bind_callback(self._btn_clear_filter, pack(self, M.clear_filter))
end

function M:_create_sort_panel()
  if not self._sort_panel then
    self._sort_panel = self:add_panel(item_module.sort_panel, self._trans_sort_panel)
  end
  local sort_data = {}
  for _, sort_type in ipairs(world_editor_module.sort_type_list) do
    table.insert(sort_data, {
      sort_type = sort_type,
      name = world_editor_module.sort_type_name[sort_type]
    })
  end
  self._sort_panel:refresh(sort_data, pack(self, M._on_sort_type_changed))
end

function M:_on_withdraw_click()
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("WorldEditor_Withdraw_Tip"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    RuntimeWorldEditor.Current:ConvertAllLimboEntitiesToItems()
  end)
  popup:show()
end

function M:_on_tog_expand_click(is_on)
  self:_refresh_expand(is_on)
  if is_on then
    local trigger = self._show_lv2_tab and "lift" or "lift_all"
    self._animator:SetTrigger(trigger)
  else
    local trigger = self._show_lv2_tab and "down" or "down_all"
    self._animator:SetTrigger(trigger)
  end
end

function M:try_handle_back()
  if self._sort_panel and self._sort_panel:get_open_state() then
    self._sort_panel:on_btn_close_sort_type_click()
    return true
  end
  if self._filter_panel and self._filter_panel.is_active then
    self._filter_panel:_on_btn_close_click()
    return true
  end
  if self._show_expand then
    self._tog_expand.isOnValue = false
    self:_on_tog_expand_click(false)
    return true
  end
  return false
end

function M:has_transient_layer()
  if self._sort_panel and self._sort_panel:get_open_state() then
    return true
  end
  if self._filter_panel and self._filter_panel.is_active then
    return true
  end
  return false
end

function M:collapse_transient_layers()
  if self._sort_panel and self._sort_panel:get_open_state() then
    self._sort_panel:on_btn_close_sort_type_click()
  end
  if self._filter_panel and self._filter_panel.is_active then
    self._filter_panel:_on_btn_close_click()
  end
  if self._show_expand then
    self._tog_expand.isOnValue = false
    self:_refresh_expand(false)
    self:init_anim_trigger()
    self._anim_pose_dirty = true
  end
end

function M:_refresh_expand(is_on)
  local expand_changed = self._show_expand ~= is_on
  self._show_expand = is_on
  self._state_sort_panel:SetState(is_on and 1 or 0)
  if self._is_blueprint_mode then
    self:_refresh_blueprint_items()
  else
    local old_left_index = self:_get_left_index()
    self:_refresh_entity_items_view(false)
    if self.holder:get_edit_scene_type() == world_editor_module.edit_scene_type.npc_house then
      self.holder:set_npc_house_panel_active(not is_on)
    end
    if old_left_index ~= -1 then
      if is_on then
        self._scroll_entity_full:MoveTo(old_left_index, 0)
        self._scroll_entity_full:RefreshCurrent()
      else
        self._scroll_entity:MoveTo(old_left_index, 0)
        self._scroll_entity:RefreshCurrent()
      end
    end
    if expand_changed then
      self:_transfer_navi_focus(is_on)
    end
  end
end

function M:_get_navi_scroll(scroller)
  if is_null(scroller) then
    return nil
  end
  local navi = scroller.gameObject:GetComponent(typeof(CS.miHoYo.HYG.Input.UINavigationNormalScroll))
  return not_null(navi) and navi or nil
end

function M:_get_furniture_navi_router()
  if is_null(self._scroll_entity) then
    return nil
  end
  local router = self._scroll_entity.gameObject:GetComponentInParent(typeof(CS.miHoYo.HYG.Input.UINaviGroupRouter))
  return not_null(router) and router or nil
end

function M:apply_navi_focus_group()
  local router = self:_get_furniture_navi_router()
  if not router then
    return false
  end
  router:FocusGroup(self._show_expand and 1 or 0)
  return true
end

function M:_transfer_navi_focus(is_on)
  if not InputManagerIns:is_joystick() then
    return
  end
  local from_navi = self:_get_navi_scroll(is_on and self._scroll_entity or self._scroll_entity_full)
  local to_navi = self:_get_navi_scroll(is_on and self._scroll_entity_full or self._scroll_entity)
  local to_scroller = is_on and self._scroll_entity_full or self._scroll_entity
  if not (from_navi and to_navi) or is_null(to_scroller) then
    return
  end
  local focus_index = from_navi.curIndex or 0
  if focus_index < 0 then
    focus_index = 0
  end
  to_navi.curIndex = focus_index
  to_scroller:ScrollTo(focus_index)
  self:apply_navi_focus_group()
  local world_editor_page = self.holder
  if world_editor_page then
    world_editor_page:refresh_ui_group()
  end
end

function M:apply_filter(id_list, tag_list, text)
  self._filter_id_list = table.shallow_copy(id_list)
  self._filter_tag_list = table.shallow_copy(tag_list)
  self._filter_group = nil
  self:_sync_filter_to_cs()
  UIUtil.set_text(self._txt_filter, text)
  UIUtil.set_active(self._trans_filter, true)
  self._lv1_tab_items[1]:set_select(true)
  self:_active_lv1_tabs_with_filter()
end

function M:apply_filter_group(filter_group, text, ownership_type, search_id_list)
  local previous_ownership = self._show_owner_inventory
  self._show_owner_inventory = ownership_type or world_editor_module.ownership_type.all
  if filter_group == nil then
    self._filter_group = nil
  else
    self._filter_group = {}
    for _, group_data in ipairs(filter_group) do
      local copy_group = {}
      copy_group.tags = table.shallow_copy(group_data.tags)
      copy_group.ids = {}
      if group_data.ids ~= nil then
        for sub_group_id, target_ids in pairs(group_data.ids) do
          copy_group.ids[sub_group_id] = table.shallow_copy(target_ids)
        end
      end
      table.insert(self._filter_group, copy_group)
    end
  end
  self._filter_id_list = search_id_list and 0 < #search_id_list and table.shallow_copy(search_id_list) or nil
  self._filter_tag_list = nil
  self:_sync_filter_to_cs()
  UIUtil.set_text(self._txt_filter, text)
  UIUtil.set_active(self._trans_filter, true)
  self._lv1_tab_items[1]:set_select(true)
  self:_on_inventory_ownership_changed(previous_ownership)
  self:_active_lv1_tabs_with_filter()
end

function M:clear_filter()
  self._filter_id_list = nil
  self._filter_tag_list = nil
  self._filter_group = nil
  local previous_ownership = self._show_owner_inventory
  self._show_owner_inventory = world_editor_module.ownership_type.all
  RuntimeWorldEditor.Current.eicEntityEditHandler:UIClearFilter()
  self:_on_inventory_ownership_changed(previous_ownership)
  self:refresh_lv2_tabs()
  UIUtil.set_active(self._trans_filter, false)
  if self._filter_panel then
    self._filter_panel:clear_search()
  end
  self:refresh_entity_items()
  self:_active_lv1_tabs_with_filter()
  self:_active_lv2_tabs_with_filter()
end

function M:_on_btn_filter_click()
  self._filter_panel:change_state(EUIState.Show)
  if self._filter_group ~= nil then
    for group_id, filter_info in ipairs(self._filter_group) do
      self._filter_panel:set_choose_group_info(group_id, filter_info)
    end
  else
    self._filter_panel:clear_choose_group_info()
  end
  self._filter_panel:set_ownership_type(self._show_owner_inventory)
end

function M:_on_btn_sort_click()
end

function M:_on_sort_type_changed(sort_type, ascending)
  self._sort_type = sort_type
  self._sort_reverse = not ascending
  self:refresh_entity_items(true)
end

function M:_on_limbo_or_inventory_updated(evt)
  if self._is_blueprint_mode then
    self:_refresh_blueprint_items()
    return
  end
  self:refresh_entity_items(true)
  if self:_has_filter() then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self:_refresh_filter_tabs_and_fallback()
    end)
  end
end

function M:_on_tracking_changed()
  if not self.trans.gameObject.activeInHierarchy then
    return
  end
  if self._is_blueprint_mode then
    return
  end
  self._scroll_entity:RefreshCurrent()
  self._scroll_entity_full:RefreshCurrent()
end

function M:_refresh_filter_tabs_and_fallback()
  if self._is_blueprint_mode then
    return
  end
  local lv1_tab_id = self._select_lv1_tab_info and self._select_lv1_tab_info.id
  local lv2_tab_id = self._select_lv2_tab_info and self._select_lv2_tab_info.id
  if lv1_tab_id and not self:_check_tab_has_filtered_item(lv1_tab_id) then
    if self._lv1_tab_items[1] then
      self._lv1_tab_items[1]:set_select(true)
    end
  elseif lv2_tab_id and not self:_check_tab_has_filtered_item(lv2_tab_id) and self._lv2_tab_items[1] then
    self._lv2_tab_items[1]:set_select(true)
  end
  self:_active_lv1_tabs_with_filter()
  self:_active_lv2_tabs_with_filter()
end

function M:_check_tab_has_filtered_item(tab_id)
  if tab_id == world_editor_module.lv2_tab.all then
    tab_id = self._select_lv1_tab_info and self._select_lv1_tab_info.id
  end
  if not tab_id then
    return true
  end
  self:_sync_tab_check_params_to_cs()
  local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  local npc_id_list, npc_tag_list = self:_build_npc_recommend_cs_lists(tab_id)
  return handler:UICheckTabHasFilteredItem(tab_id, npc_id_list, npc_tag_list)
end

function M:on_entity_item_begin_drag(evt)
  if not self._show_expand then
    self._scroll_entity:OnBeginDrag(evt)
    self._scroll_rect:OnBeginDrag(evt)
  else
    self._scroll_entity_full:OnBeginDrag(evt)
    self._scroll_rect_full:OnBeginDrag(evt)
  end
end

function M:on_entity_item_drag(evt)
  if not self._show_expand then
    self._scroll_rect:OnDrag(evt)
  else
    self._scroll_rect_full:OnDrag(evt)
  end
end

function M:on_entity_item_end_drag(evt)
  if not self._show_expand then
    self._scroll_entity:OnEndDrag(evt)
    self._scroll_rect:OnEndDrag(evt)
  else
    self._scroll_entity_full:OnEndDrag(evt)
    self._scroll_rect_full:OnEndDrag(evt)
  end
end

function M:on_entity_item_scroll(evt)
  if not self._show_expand then
    self._scroll_rect:OnScroll(evt)
  else
    self._scroll_rect_full:OnScroll(evt)
  end
end

local sort_tag_map = {}

local function get_config_id_and_type_sort(data)
  local config_id = get_config_id(data)
  if not config_id or config_id == 0 then
    return 0, math.huge
  end
  if sort_tag_map[config_id] then
    return config_id, sort_tag_map[config_id]
  end
  local furn_tag_cfg = GameplayUtilities.Furniture.GetFurnTagClassifyCfgByCfgId(config_id)
  local sort = furn_tag_cfg and furn_tag_cfg.sort or math.huge
  sort_tag_map[config_id] = sort
  return config_id, sort
end

function M._sort_helper(a, b)
  a, b = a[1], b[1]
  local config_id_a, sort_a = get_config_id_and_type_sort(a)
  local config_id_b, sort_b = get_config_id_and_type_sort(b)
  if sort_a ~= sort_b then
    return sort_a < sort_b
  end
  if config_id_a ~= config_id_b then
    return config_id_a < config_id_b
  end
  return get_dyeing_key_from_data(a) < get_dyeing_key_from_data(b)
end

function M._sort_helper_reverse(a, b)
  return M._sort_helper(b, a)
end

function M:_sort_npc_dream_house(a, b)
  a, b = a[1], b[1]
  local config_id_a, sort_a = get_config_id_and_type_sort(a)
  local config_id_b, sort_b = get_config_id_and_type_sort(b)
  local status_a = self._npc_item_status_cache[config_id_a] or {is_best_choice = false, is_submit_tag = false}
  local status_b = self._npc_item_status_cache[config_id_b] or {is_best_choice = false, is_submit_tag = false}
  local ownship_a = get_ownship(a)
  local ownship_b = get_ownship(b)
  local is_npc_a = ownship_a and ownship_a.detailCase ~= Ownership.DetailOneofCase.PlayerUid
  local is_npc_b = ownship_b and ownship_b.detailCase ~= Ownership.DetailOneofCase.PlayerUid
  if is_npc_a ~= is_npc_b then
    return is_npc_a
  end
  if status_a.is_best_choice ~= status_b.is_best_choice then
    return status_a.is_best_choice
  end
  if status_a.is_submit_tag ~= status_b.is_submit_tag then
    return status_a.is_submit_tag
  end
  if sort_a ~= sort_b then
    return sort_a < sort_b
  end
  if config_id_a ~= config_id_b then
    return config_id_a < config_id_b
  end
  return get_dyeing_key_from_data(a) < get_dyeing_key_from_data(b)
end

function M:_sort_npc_dream_house_reverse(a, b)
  return self:_sort_npc_dream_house(b, a)
end

function M._sort_by_rarity(a, b)
  a, b = a[1], b[1]
  local config_id_a, sort_a = get_config_id_and_type_sort(a)
  local config_id_b, sort_b = get_config_id_and_type_sort(b)
  local rank_a = ExcelDataUtil.get_value(typeof(BItemCfg), config_id_a).rank
  local rank_b = ExcelDataUtil.get_value(typeof(BItemCfg), config_id_b).rank
  if rank_a ~= rank_b then
    return rank_a > rank_b
  end
  if sort_a ~= sort_b then
    return sort_a < sort_b
  end
  if config_id_a ~= config_id_b then
    return config_id_a < config_id_b
  end
  return get_dyeing_key_from_data(a) < get_dyeing_key_from_data(b)
end

function M._sort_by_rarity_reverse(a, b)
  return M._sort_by_rarity(b, a)
end

function M._sort_by_suit(a, b)
  a, b = a[1], b[1]
  local config_id_a, sort_a = get_config_id_and_type_sort(a)
  local config_id_b, sort_b = get_config_id_and_type_sort(b)
  local furniture_cfg_a = ExcelDataUtil.get_value(typeof(BFurnitureCfg), config_id_a)
  local furniture_cfg_b = ExcelDataUtil.get_value(typeof(BFurnitureCfg), config_id_b)
  local package_id_a = furniture_cfg_a and furniture_cfg_a.packageid > 0 and furniture_cfg_a.packageid or math.huge
  local package_id_b = furniture_cfg_b and furniture_cfg_b.packageid > 0 and furniture_cfg_b.packageid or math.huge
  if package_id_a ~= package_id_b then
    return package_id_a < package_id_b
  end
  if sort_a ~= sort_b then
    return sort_a < sort_b
  end
  if config_id_a ~= config_id_b then
    return config_id_a < config_id_b
  end
  return get_dyeing_key_from_data(a) < get_dyeing_key_from_data(b)
end

function M._sort_by_suit_reverse(a, b)
  a, b = a[1], b[1]
  local config_id_a, sort_a = get_config_id_and_type_sort(a)
  local config_id_b, sort_b = get_config_id_and_type_sort(b)
  local furniture_cfg_a = ExcelDataUtil.get_value(typeof(BFurnitureCfg), config_id_a)
  local furniture_cfg_b = ExcelDataUtil.get_value(typeof(BFurnitureCfg), config_id_b)
  local package_id_a = furniture_cfg_a and furniture_cfg_a.packageid or 0
  local package_id_b = furniture_cfg_b and furniture_cfg_b.packageid or 0
  if package_id_a ~= package_id_b then
    return package_id_a > package_id_b
  end
  if sort_a ~= sort_b then
    return sort_a > sort_b
  end
  if config_id_a ~= config_id_b then
    return config_id_a > config_id_b
  end
  return get_dyeing_key_from_data(a) > get_dyeing_key_from_data(b)
end

function M:_get_left_index()
  local old_left_index = -1
  if not self._show_expand then
    local content_width = self._scroll_rect.content.rect.width
    local viewport_width = self._scroll_rect.viewport.rect.width
    if content_width > viewport_width then
      local scrollable_width = content_width - viewport_width
      local current_scroll_abs = self._scroll_rect.normalizedPosition.x * scrollable_width
      local item_width = self._scroll_entity.ItemSize.x
      if 0 < item_width then
        old_left_index = math.floor(current_scroll_abs / item_width + 0.5)
        old_left_index = math.max(0, math.min(old_left_index, (self._show_entity_count or 0) - 1))
      else
        old_left_index = 0
      end
    else
      old_left_index = 0
    end
  else
    local content_height = self._scroll_rect_full.content.rect.height
    local viewport_height = self._scroll_rect_full.viewport.rect.height
    if content_height > viewport_height then
      local scrollable_height = content_height - viewport_height
      local current_scroll_abs = (1 - self._scroll_rect_full.normalizedPosition.y) * scrollable_height
      local item_height = self._scroll_entity_full.ItemSize.y
      if 0 < item_height then
        old_left_index = math.floor(current_scroll_abs / item_height + 0.5)
        old_left_index = math.max(0, math.min(old_left_index, (self._show_entity_count or 0) - 1))
      else
        old_left_index = 0
      end
    else
      old_left_index = 0
    end
    old_left_index = old_left_index * math.floor(self._scroll_rect_full.content.rect.width / self._scroll_entity_full.ItemSize.x)
  end
  return old_left_index
end

function M:_parse_dream_house_recommend_item_params(select_tag)
  local id_list = {}
  local tag_list = {}
  if self.holder:get_edit_scene_type() ~= world_editor_module.edit_scene_type.npc_house then
    return id_list, tag_list
  end
  local cur_order = CsMiTaiModuleUtil.curOrder
  if not cur_order then
    Logger.LogWarning("WorldEditorEntityPanel:_parse_dream_house_recommend_item_params cur_order is nil")
    return id_list, tag_list
  end
  local order_id = cur_order.OrderCfgId
  local order_req_cfgs = npc_house_order_module:get_house_order_req_list(order_id)
  local is_all = select_tag == world_editor_module.lv1_tab.npc_recommend
  local is_required = select_tag == world_editor_module.lv2_tab.npc_required
  local is_optional = select_tag == world_editor_module.lv2_tab.npc_optional
  if is_all or is_required then
    for _, req_cfg in ipairs(order_req_cfgs) do
      local param_id = tonumber(req_cfg.paramstr)
      if param_id and (req_cfg.ordertype == 1 or req_cfg.ordertype == 2) then
        if req_cfg.requiretype == 1 then
          table.insert(tag_list, param_id)
        elseif req_cfg.requiretype == 2 then
          table.insert(id_list, param_id)
        end
      end
    end
  end
  if is_all or is_optional then
    for _, req_cfg in ipairs(order_req_cfgs) do
      local param_id = tonumber(req_cfg.paramstr)
      if req_cfg.ordertype == 3 and param_id then
        if req_cfg.requiretype == 1 then
          table.insert(tag_list, param_id)
        elseif req_cfg.requiretype == 2 then
          table.insert(id_list, param_id)
        end
      end
    end
    local criteria_cfgs = npc_house_order_module:get_house_order_score_criteria_list(order_id, npc_house_order_module.score_category.Style)
    for _, criteria_cfg in ipairs(criteria_cfgs) do
      if criteria_cfg.score_type == npc_house_order_module.score_type.Multiplier then
        local param_pair = lua_str_split(criteria_cfg.paramstr, ":")
        table.insert(tag_list, tonumber(param_pair[1]))
      end
    end
  end
  if #id_list == 0 and #tag_list == 0 then
    Logger.LogWarning("WorldEditorEntityPanel:_parse_dream_house_recommend_item_params id_list and tag_list are both empty")
  end
  return id_list, tag_list
end

function M:get_edit_scene_type()
  return self.holder:get_edit_scene_type()
end

function M:check_config_id_valid(config_id)
  local furn_tag_cfg = GameplayUtilities.Furniture.GetFurnTagClassifyCfgByCfgId(config_id)
  if not furn_tag_cfg then
    return false
  end
  if not self:_check_cfg_valid(furn_tag_cfg) then
    return false
  end
  if self:filter_special_data(config_id) then
    return false
  end
  return true
end

function M:_build_npc_item_status_cache()
  table.clear(self._npc_item_status_cache)
  local cur_order = CsMiTaiModuleUtil.curOrder
  if not cur_order then
    return
  end
  local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  local furniture_list = dic_to_list_table(handler.sceneEntities)
  local satisfaction_result = CsMiTaiModuleUtil.CheckOrderConditionWithRuntimeEditEntities(cur_order, furniture_list)
  if not satisfaction_result or not satisfaction_result.ConditionSatisfactionDetails then
    return
  end
  local all_config_ids = {}
  for _, data in ipairs(dic_to_list_table(handler.inventoryEntities)) do
    local cid = data.itemData.ConFigID
    if cid and cid ~= 0 then
      all_config_ids[cid] = true
    end
  end
  for _, data in ipairs(dic_to_list_table(handler.limboEntities)) do
    local cid = data.entityData.ConfigId
    if cid and cid ~= 0 then
      all_config_ids[cid] = true
    end
  end
  for config_id, _ in pairs(all_config_ids) do
    local is_best_choice = false
    local is_submit_tag = false
    for _, req_detail in ipairs(list_to_table(satisfaction_result.ConditionSatisfactionDetails)) do
      local req_cfg = req_detail.ReqCfg
      if req_cfg then
        local matches_req = CsMiTaiModuleUtil.DoesItemMatchRequirement(req_cfg, config_id)
        if matches_req then
          local is_req_satisfied = req_detail.SatisfiedCount >= req_detail.MaxCount
          local is_personalized_need = req_cfg.ordertype == 3
          local extra_cfg_id = tonumber(req_cfg.paramstr)
          local is_item_best_choice_for_req = is_personalized_need and config_id == extra_cfg_id
          if is_req_satisfied then
            if is_item_best_choice_for_req then
              is_best_choice = true
            end
          elseif is_item_best_choice_for_req then
            is_best_choice = true
          else
            is_submit_tag = true
          end
        end
      end
    end
    self._npc_item_status_cache[config_id] = {is_best_choice = is_best_choice, is_submit_tag = is_submit_tag}
  end
end

function M:_refresh_npc_recommend_entity_datas()
  local select_tag = self._select_lv1_tab_info.id
  if self._select_lv2_tab_info.id and self._select_lv2_tab_info.id ~= world_editor_module.lv2_tab.all then
    select_tag = self._select_lv2_tab_info.id
  end
  local id_list, tag_list = self:_parse_dream_house_recommend_item_params(select_tag)
  local inventory_datas = dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.inventoryEntities)
  for _, inventory_data in ipairs(inventory_datas) do
    local config_id = inventory_data.itemData.ConFigID
    if self:check_config_id_valid(config_id) then
      local is_match = table.contains(id_list, config_id)
      if not is_match and 0 < #tag_list then
        is_match = TagUtil.config_has_any_tag_by_uint_list(config_id, tag_list)
      end
      if is_match then
        self:_add_cache_data(inventory_data)
      end
    end
  end
  local limbo_datas = dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.limboEntities)
  for _, limbo_data in ipairs(limbo_datas) do
    if limbo_data.entityData.protoData.sceneType ~= IdType.Drop then
      local config_id = limbo_data.entityData.ConfigId
      if self:check_config_id_valid(config_id) then
        local is_match = table.contains(id_list, config_id)
        if not is_match and 0 < #tag_list then
          is_match = TagUtil.config_has_any_tag_by_uint_list(config_id, tag_list)
        end
        if is_match then
          self:_add_cache_data(limbo_data)
        end
      end
    end
  end
end

function M:is_show_extend()
  return self._show_expand
end

function M:get_check_drag_area_trans()
  if self._show_expand then
    return self._scroll_rect_full.transform
  else
    return self._scroll_rect.transform
  end
end

function M:_is_blueprint_tab()
  return self._select_lv1_tab_info and self._select_lv1_tab_info.id == world_editor_module.lv1_tab.blueprint
end

function M:_switch_scroll_mode(is_blueprint)
  local furniture_parent = self._scroll_rect.transform.parent
  UIUtil.set_active(furniture_parent, not is_blueprint)
  UIUtil.set_active(self._trans_blueprint_group, is_blueprint)
  UIUtil.set_active(self._trans_empty_tips, false)
end

function M:_refresh_blueprint_items()
  if not self._is_blueprint_mode then
    return
  end
  self:_build_blueprint_owned_count_map()
  local lv2_id = self._select_lv2_tab_info and self._select_lv2_tab_info.id
  self._blueprint_show_data = {}
  if not lv2_id or lv2_id == world_editor_module.lv2_tab.all then
    self:_collect_official_blueprint_data(self._blueprint_show_data)
    if new_blueprint_module:is_custom_blueprint_unlocked() then
      self:_collect_custom_blueprint_data(self._blueprint_show_data)
    end
    if new_blueprint_module:is_copied_blueprint_unlocked() then
      self:_collect_copied_blueprint_data(self._blueprint_show_data)
    end
  elseif lv2_id == world_editor_module.lv2_tab.blueprint_official then
    self:_collect_official_blueprint_data(self._blueprint_show_data)
  elseif lv2_id == world_editor_module.lv2_tab.blueprint_custom then
    self:_collect_custom_blueprint_data(self._blueprint_show_data)
  elseif lv2_id == world_editor_module.lv2_tab.blueprint_copied then
    self:_collect_copied_blueprint_data(self._blueprint_show_data)
  end
  local count = #self._blueprint_show_data
  self._scroll_blueprint:Init(pack(self, M._refresh_blueprint_item), count)
  self._scroll_blueprint_full:Init(pack(self, M._refresh_blueprint_item), count)
  UIUtil.set_active(self._trans_empty_tips, count <= 0)
end

function M:_build_blueprint_owned_count_map()
  local map = self._blueprint_owned_count_map
  if map then
    table.clear(map)
  else
    map = {}
    self._blueprint_owned_count_map = map
  end
  local current = RuntimeWorldEditor.Current
  local handler = current and current.eicEntityEditHandler
  if not handler then
    return
  end
  local inventory_datas = dic_to_list_table(handler.inventoryEntities)
  for _, inventory_data in ipairs(inventory_datas) do
    local item_data = inventory_data.itemData
    if item_data then
      local config_id = item_data.ConFigID
      if config_id and 0 < config_id and not self:filter_special_data(config_id) then
        map[config_id] = (map[config_id] or 0) + (item_data.Count or 0)
      end
    end
  end
  local limbo_datas = dic_to_list_table(handler.limboEntities)
  for _, limbo_data in ipairs(limbo_datas) do
    if limbo_data.entityData.protoData.sceneType ~= IdType.Drop then
      local config_id = limbo_data.entityData.ConfigId
      if config_id and 0 < config_id and not self:filter_special_data(config_id) then
        map[config_id] = (map[config_id] or 0) + 1
      end
    end
  end
end

function M:get_blueprint_owned_count(config_id)
  local map = self._blueprint_owned_count_map
  return map and map[config_id] or 0
end

function M:_refresh_blueprint_item(trans, index)
  local instance_id = trans:GetInstanceID()
  local bp_item = self._blueprint_items[instance_id]
  if not bp_item then
    bp_item = self:add_panel("UI/WorldEditor/WorldEditorBlueprintItem", trans)
    self._blueprint_items[instance_id] = bp_item
  end
  local data = self._blueprint_show_data[index + 1]
  bp_item:set_extra_data(data)
  bp_item:refresh_view()
end

function M:_collect_official_blueprint_data(out_list)
  local cfg_table = ExcelDataUtil.get_table(typeof(BNewBlueprintCfg))
  if not cfg_table then
    return
  end
  for _, cfg in pairs(cfg_table) do
    table.insert(out_list, {
      category = "official",
      blueprint_id = cfg.id,
      entity_list = cfg.entityList,
      jsondata = cfg.jsondata,
      tooltableicon = cfg.tooltableicon
    })
  end
end

function M:_collect_custom_blueprint_data(out_list)
  local data_map = CsNewBlueprintModuleUtil.NewBlueprintDataMap
  if not data_map then
    return
  end
  local iter = data_map:GetEnumerator()
  while iter:MoveNext() do
    local kvp = iter.Current
    local bp_data = kvp.Value
    table.insert(out_list, {
      category = "custom",
      bp_guid = bp_data.BpGuid,
      name = bp_data.Name,
      image_key = bp_data.ImageKey,
      entity_list = bp_data.EntityList,
      entity_count = bp_data.EntityList.Count,
      create_timestamp = bp_data.CreateTimestamp,
      share_code = bp_data.BpShareCode
    })
  end
end

function M:_collect_copied_blueprint_data(out_list)
  local data_list = new_blueprint_module:get_copied_sorted_list()
  for _, bp_data in ipairs(data_list) do
    table.insert(out_list, {
      category = "copied",
      bp_guid = bp_data.BpGuid,
      name = bp_data.Name,
      image_key = bp_data.ImageKey,
      entity_list = bp_data.EntityList,
      entity_count = bp_data.EntityList.Count,
      create_timestamp = bp_data.CreateTimestamp,
      share_code = bp_data.BpShareCode
    })
  end
end

function M:on_blueprint_item_begin_drag(evt)
  if not self._show_expand then
    self._scroll_blueprint:OnBeginDrag(evt)
    self._scroll_rect_blueprint:OnBeginDrag(evt)
  else
    self._scroll_blueprint_full:OnBeginDrag(evt)
    self._scroll_rect_blueprint_full:OnBeginDrag(evt)
  end
end

function M:on_blueprint_item_drag(evt)
  if not self._show_expand then
    self._scroll_rect_blueprint:OnDrag(evt)
  else
    self._scroll_rect_blueprint_full:OnDrag(evt)
  end
end

function M:on_blueprint_item_end_drag(evt)
  if not self._show_expand then
    self._scroll_blueprint:OnEndDrag(evt)
    self._scroll_rect_blueprint:OnEndDrag(evt)
  else
    self._scroll_blueprint_full:OnEndDrag(evt)
    self._scroll_rect_blueprint_full:OnEndDrag(evt)
  end
end

function M:on_blueprint_item_scroll(evt)
  if not self._show_expand then
    self._scroll_rect_blueprint:OnScroll(evt)
  else
    self._scroll_rect_blueprint_full:OnScroll(evt)
  end
end

function M:get_check_blueprint_drag_area_trans()
  if self._show_expand then
    return self._scroll_rect_blueprint_full.transform
  else
    return self._scroll_rect_blueprint.transform
  end
end

return M
