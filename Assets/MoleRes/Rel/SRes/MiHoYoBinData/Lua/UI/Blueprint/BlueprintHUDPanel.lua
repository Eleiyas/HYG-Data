local M = G.Class("BlueprintHUDPanel", G.UIPanel)
local base = G.UIPanel
local tracking_state = {
  incomplete = 1,
  complete = 2,
  star_up = 3
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Blueprint/BlueprintHud"
  self._bp_state = tracking_state.incomplete
  self._bp_type = blueprint_module.blueprint_type.none
end

function M:on_create()
  base.on_create(self)
  self._profile_panel = self:add_panel("UI/Blueprint/BlueprintHUDProfilePanel", self._trans_profile)
  self._detail_panel = self:add_panel("UI/Blueprint/BlueprintHUDDetailPanel", self._trans_detail)
  self._detail_tag_panel = self:add_panel("UI/Blueprint/BlueprintTagPanel", self._trans_detail_tag)
  self._detail_placement_panel = self:add_panel("UI/Blueprint/BlueprintHUDDetailPanel", self._trans_placement_detail)
  self._tracking_panel = self:add_panel("UI/Blueprint/BlueprintHUDTrackingPanel", self._trans_tracking)
  self._detail_npc_panel = self:add_panel("UI/Blueprint/BlueprintHUDDetailNpcPanel", self._trans_detail_npc)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:refresh()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.V, self._btn_manage)
end

function M:refresh()
  self:refresh_data()
  self:refresh_view()
end

function M:refresh_data()
  local guid = CsBlueprintModuleUtil.GetFloatingBlueprintGUID()
  if guid <= 0 then
    guid = CsBlueprintModuleUtil.CurrentOpenBlueprintGUID
  end
  self._extra_data = self._extra_data or {}
  self._extra_data.blueprint_guid = guid
end

local UPDATE_INTERVAL = 0.1

function M:update(deltaTime)
  base.update(self, deltaTime)
  self._update_time = (self._update_time or 0) + deltaTime
  if self._update_time >= UPDATE_INTERVAL then
    self._update_time = 0
    self:_update_blueprint_task()
    self:_update_entity_tag_count()
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaBlueprintConditionTrigger, pack(self, M._on_condition_trigger))
  self:add_evt_listener(EventID.OnNpcBlueprintStateChanged, function(is_on)
    self:refresh_view()
  end)
  self:add_evt_listener(EventID.LuaRefreshBlueprintFloatingUI, function()
    self:refresh_data()
    self:refresh_view()
  end)
end

function M:_on_condition_trigger(guid)
  if guid == (self._extra_data and self._extra_data.blueprint_guid) then
    self:refresh_view()
  end
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_manage, pack_with_3c(self, M._on_btn_manage_click))
end

function M:_on_btn_manage_click()
  UIManagerInstance:open("UI/Blueprint/BlueprintManagerPage", {
    blueprint_guid = self._extra_data and self._extra_data.blueprint_guid,
    state = self._bp_state,
    type = self._bp_type
  })
end

function M:_update_blueprint_task()
  local blueprint_guid = self._extra_data and self._extra_data.blueprint_guid
  if not (blueprint_guid and 0 < blueprint_guid) or blueprint_guid ~= CsBlueprintModuleUtil.CurrentOpenBlueprintGUID then
    return
  end
  local success, blueprint_data = CsBlueprintModuleUtil.SceneBlueprintMap:TryGetValue(blueprint_guid)
  if not success or not blueprint_data then
    return
  end
  local success, blueprint_task = CsBlueprintModuleUtil.BlueprintTaskMap:TryGetValue(blueprint_guid)
  if not success or not blueprint_task then
    return
  end
  self:_update_bp_state(blueprint_data)
  blueprint_task:UpdateCondition()
  self:_refresh_tracking_panel(blueprint_data, nil, nil, nil, true)
end

function M:_update_entity_tag_count()
  local blueprint_guid = self._extra_data and self._extra_data.blueprint_guid
  if not (blueprint_guid and 0 < blueprint_guid) or blueprint_guid ~= CsBlueprintModuleUtil.CurrentOpenBlueprintGUID then
    return
  end
  self._detail_tag_panel:update_entity_tag_count()
end

function M:refresh_view()
  local blueprint_guid = self._extra_data and self._extra_data.blueprint_guid
  if not blueprint_guid or blueprint_guid <= 0 then
    if self.holder.set_tracking_area_panel_active then
      self.holder:set_tracking_area_panel_active(MainPanelType.Blueprint, false)
    else
      self:change_state(EUIState.Hide)
    end
    return
  end
  local success, blueprint_data = CsBlueprintModuleUtil.SceneBlueprintMap:TryGetValue(blueprint_guid)
  if not success or not blueprint_data then
    return
  end
  local config_id = blueprint_data.BasicData.ConfigId
  local level = blueprint_data.BasicData.Level
  local blueprint_cfg = ExcelDataUtil.get_value(typeof(BBlueprintCfg), config_id)
  local blueprint_level_cfg = ExcelDataUtil.get_value(typeof(BBlueprintLevelCfg), config_id, level)
  local item_id = blueprint_cfg and blueprint_cfg.itemid
  local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), item_id)
  if not (blueprint_cfg and blueprint_level_cfg) or not item_cfg then
    return
  end
  self:_update_bp_state(blueprint_data)
  self:_update_bp_type(blueprint_guid)
  self:_refresh_tracking_panel(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
  self._profile_panel:refresh_view(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
  if self._bp_type == blueprint_module.blueprint_type.npc then
    self._detail_npc_panel:refresh_view(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
  else
    self._detail_panel:refresh_view(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
    self._detail_placement_panel:refresh_view(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
    self:_refresh_detail_tag_panel(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
  end
  UIUtil.set_active(self._trans_btn_group, self:is_main_page_host())
  self:_reset_detail_show_status()
end

function M:is_main_page_host()
  return self.holder ~= nil and self.holder.__cname == "MainPage"
end

function M:_reset_detail_show_status()
  local blueprint_guid = self._extra_data and self._extra_data.blueprint_guid
  if not blueprint_guid or blueprint_guid <= 0 then
    return
  end
  local success, blueprint_data = CsBlueprintModuleUtil.SceneBlueprintMap:TryGetValue(blueprint_guid)
  if not success or not blueprint_data then
    return
  end
  if blueprint_module.cache_show_status[blueprint_guid] == nil then
    local is_detail_show = not_null(blueprint_data.ScoreData) and 0 >= blueprint_data.ScoreData.MaxStarLevel or true
    self:set_detail_show(is_detail_show, true)
  else
    self:set_detail_show(blueprint_module.cache_show_status[blueprint_guid], true)
  end
end

function M:_refresh_detail_tag_panel(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
  local blueprint_guid = blueprint_data.BasicData.Guid
  local success, blueprint_task = CsBlueprintModuleUtil.BlueprintTaskMap:TryGetValue(blueprint_guid)
  if not success or not blueprint_task then
    return
  end
  local cur_group_index = blueprint_task.curGroupIndex
  local _, tag_item_type = blueprint_level_cfg.tagitemtypemap:TryGetValue(cur_group_index)
  local _, bonus_tag_list = blueprint_level_cfg.bonustagmap:TryGetValue(cur_group_index)
  bonus_tag_list = list_to_table(bonus_tag_list)
  if self._detail_tag_panel then
    self._detail_tag_panel:set_extra_data({
      blueprint_guid = blueprint_guid,
      type = tag_item_type,
      bonus_list = bonus_tag_list
    })
    self._detail_tag_panel:refresh_view()
  end
end

function M:set_detail_show(is_show, instant)
  local blueprint_guid = self._extra_data and self._extra_data.blueprint_guid
  if blueprint_guid and 0 < blueprint_guid then
    blueprint_module.cache_show_status[blueprint_guid] = is_show
  end
  local from_main_page = self.holder.__cname == "MainPage"
  if self._bp_type == blueprint_module.blueprint_type.npc then
    self._detail_npc_panel:set_active(is_show)
    self._tracking_panel:set_active(is_show)
    self._detail_panel:set_active(false)
    self._detail_tag_panel:set_active(false)
    self._profile_panel:set_active(not is_show)
  else
    self._detail_npc_panel:set_active(false)
    self._detail_panel:set_active(from_main_page and is_show)
    self._detail_placement_panel:set_active(not from_main_page and is_show)
    self._detail_tag_panel:set_active(is_show)
    self._tracking_panel:set_active(is_show)
    self._profile_panel:set_active(not is_show)
  end
  local trigger_name
  if is_show then
    trigger_name = instant and "opened" or "open"
  else
    trigger_name = instant and "closed" or "close"
  end
  self._animator:SetTrigger(trigger_name)
end

function M:_update_bp_type(blueprint_guid)
  local blueprint_type = CsBlueprintModuleUtil.GetBlueprintType(blueprint_guid)
  self._bp_type = blueprint_type
end

function M:_update_bp_state(bp_data)
  local blueprint_guid = bp_data.BasicData.Guid
  if CsBlueprintModuleUtil.IsNpcBlueprintInUse(bp_data.BasicData.Guid) then
    self._bp_state = tracking_state.star_up
    return
  end
  local success, blueprint_task = CsBlueprintModuleUtil.BlueprintTaskMap:TryGetValue(blueprint_guid)
  if success and blueprint_task then
    for _, condition_group in ipairs(list_to_table(blueprint_task.conditionGroups)) do
      for _, condition in ipairs(list_to_table(condition_group.conditions)) do
        if not condition.IsFinish then
          self._bp_state = tracking_state.incomplete
          return
        end
      end
    end
  end
  self._bp_state = tracking_state.complete
end

function M:_refresh_tracking_panel(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg, play_vx)
  if play_vx then
    self._tracking_panel:refresh_view_with_vx(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
  else
    self._tracking_panel:refresh_view(blueprint_data, blueprint_cfg, blueprint_level_cfg, item_cfg)
  end
end

function M:get_blueprint_state()
  return self._bp_state
end

function M:get_blueprint_type()
  return self._bp_type
end

return M
