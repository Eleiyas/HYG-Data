local M = G.Class("FunctionBuildingRequirementPanel", G.UIWindow)
local base = G.UIWindow
local FunctionBuildingUtil = require("UI/FunctionBuilding/FunctionBuildingUtil")

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/FunctionBuilding/FunctionBuilding_RequirementPanel"
  self.config.type = EUIType.Page
  self._requirement_entry_pool = {}
  self._active_requirement_entries = {}
  self._title_entry_pool = {}
  self._active_title_entries = {}
  self._unfinished_entry_pool = {}
  self._active_unfinished_entries = {}
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_active(self._trans_entry_title, false)
  UIUtil.set_active(self._trans_entry_requirement, false)
  UIUtil.set_active(self._trans_entry_unfinished, false)
  self:bind_callbacks()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnConstructionSiteRequirementMatchRebuilt, pack(self, M._refresh))
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh()
end

function M:on_disable()
  self:clear_and_recycle_entries()
  base.on_disable(self)
end

function M:_refresh()
  self:_refresh_outdoor_furniture_requirement_list()
  self:_refresh_building_requirements()
  self:_refresh_progress()
  self:_refresh_construction_site_name()
end

function M:_refresh_construction_site_name()
  local construction_site_name = CsConstructionSiteManagerUtil.ActiveConstructionSite.Config.DefaultName
  UIUtil.set_text(self._txt_buildingname, construction_site_name)
end

function M:_refresh_building_requirements()
  local active_construction_site = CsConstructionSiteManagerUtil.ActiveConstructionSite
  if active_construction_site then
    local building_requirements = active_construction_site.Config.BuildingRequirements
    local count = building_requirements.Count
    for i = 0, count - 1 do
      local building_requirement = building_requirements[i]
      self:add_building_entry(building_requirement)
    end
  end
end

function M:_refresh_progress()
  local percent_text = TextMapFormatUtil.FormatPercentFloor(CsConstructionSiteManagerUtil.ActiveConstructionSiteData:GetTotalProgress(), 0)
  local progress_text = string.gsub(percent_text, "%%", "<size=16>%%</size>")
  UIUtil.set_text(self._txt_progressnum, progress_text)
end

function M:_refresh_outdoor_furniture_requirement_list()
  self:add_title_entry(UIUtil.get_text_by_id("FuncBuild_Outdoor_Area"), nil)
  local active_construction_site_data = CsConstructionSiteManagerUtil.ActiveConstructionSiteData
  if active_construction_site_data then
    self:add_furniture_requirement_list(active_construction_site_data.CachedOutdoorFurnitureRequirementMatch)
  end
end

function M:add_furniture_requirement_list(furniture_requirement_match)
  if furniture_requirement_match then
    furniture_requirement_groups = list_to_table(furniture_requirement_match.MergeableGroups)
    for _, furniture_requirement_group in ipairs(furniture_requirement_groups) do
      self:add_requirement_entry(furniture_requirement_group)
    end
  end
end

function M:add_entry(entry_pool, active_entries, prefab_transform)
  local entry
  if 0 < #entry_pool then
    entry = table.remove(entry_pool)
  else
    entry = GameObject.Instantiate(prefab_transform.gameObject, self._trans_content)
  end
  UIUtil.set_active(entry, true)
  entry.transform:SetSiblingIndex(self._trans_content.childCount - 1)
  table.insert(active_entries, entry)
  return entry
end

function M:add_requirement_entry(furniture_requirement_group)
  local entry = self:add_entry(self._requirement_entry_pool, self._active_requirement_entries, self._trans_entry_requirement)
  self:set_requirement_entry_data(entry, furniture_requirement_group)
end

function M:add_title_entry(building_area, icon_path)
  local entry = self:add_entry(self._title_entry_pool, self._active_title_entries, self._trans_entry_title)
  self:set_title_entry_data(entry, building_area, icon_path)
end

function M:add_unfinished_entry()
  self:add_entry(self._unfinished_entry_pool, self._active_unfinished_entries, self._trans_entry_unfinished)
end

function M:add_building_entry(building_requirement)
  local building_name
  local building_id_config = ExcelDataUtil.get_value(typeof(BIdCfg), building_requirement.BuildingConfigId)
  if building_id_config then
    building_name = building_id_config.name
  else
    building_name = "Unknown Building"
  end
  self:add_title_entry(UIUtil.get_text_by_id("FuncBuild_Indoor_Format", building_name), FunctionBuildingUtil.build_req_icon_path)
  local active_construction_site_data = CsConstructionSiteManagerUtil.ActiveConstructionSiteData
  local building_state = active_construction_site_data:GetBuildingState(building_requirement)
  if building_state == FunctionBuildingUtil.BuildingState.BuildFinish then
    self:add_furniture_requirement_list(active_construction_site_data.CachedIndoorFurnitureRequirementMatches[building_requirement.Id])
  else
    self:add_unfinished_entry()
  end
end

function M:set_title_entry_data(entry, building_area, icon_path)
  local entry_fields = UIUtil.get_mono_binder_field(entry)
  UIUtil.set_text(entry_fields._txt_buildingarea, building_area)
end

function M:set_requirement_entry_data(entry, furniture_requirement_group)
  local entry_fields = UIUtil.get_mono_binder_field(entry)
  local requirement_txt = furniture_requirement_group.Name
  local progress_txt = string.format("%d/%d", furniture_requirement_group.SatisfiedRequirementNum, furniture_requirement_group.TotalRequirementNum)
  local is_finished = furniture_requirement_group.IsFinished
  entry_fields._state_change_group:SetState(is_finished and 1 or 0)
  UIUtil.set_text(entry_fields._txt_requirement, requirement_txt)
  UIUtil.set_text(entry_fields._txt_progress, progress_txt)
  UIUtil.set_image(entry_fields._img_icon, furniture_requirement_group.IconPath, self:get_load_proxy())
  local req = furniture_requirement_group.Requirements[0]
  if req.IsFixedPosition then
    UIUtil.set_active(entry_fields._trans_condition, true)
    UIUtil.set_text_by_id(entry_fields._txt_condition, "FuncBuild_Fixed_Position")
  else
    UIUtil.set_active(entry_fields._trans_condition, false)
  end
  entry_fields._state_change_group_icon:SetState(req.UseEntityTag and 0 or 1)
end

function M:clear_and_recycle_entries()
  for _, entry in ipairs(self._active_requirement_entries) do
    entry.gameObject:SetActive(false)
    table.insert(self._requirement_entry_pool, entry)
  end
  self._active_requirement_entries = {}
  for _, entry in ipairs(self._active_title_entries) do
    entry.gameObject:SetActive(false)
    table.insert(self._title_entry_pool, entry)
  end
  self._active_title_entries = {}
  for _, entry in ipairs(self._active_unfinished_entries) do
    entry.gameObject:SetActive(false)
    table.insert(self._unfinished_entry_pool, entry)
  end
  self._active_unfinished_entries = {}
end

function M:bind_callbacks()
  self:bind_callback(self._btn_close_normal, pack(self, M.close_self))
end

return M
