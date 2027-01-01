local M = G.Class("PlantPlotPage", G.UIWindow)
local base = G.UIWindow
local plant_plot_panel_class_name = "UI/PlantPlot/PlantPlotInfoPanel"
local plant_plot_record_panel_class_name = "UI/PlantPlot/PlantPlotRecordPanel"
local plant_plot_plants_panel_class_name = "UI/PlantPlot/PlantPlotPlantsPanel"
local plant_plot_npc_delegation_panel_class_name = "UI/PlantPlot/NpcDelegation/PlantPlotNpcDelegationPanel"
local plant_plot_setting_panel_class_name = "UI/PlantPlot/PlantPlotSettingPanel"
local plant_plot_dialog_panel_class_name = "UI/PlantPlot/PlantPlotDialogPanel"
local plant_plot_dialog_panel_prefab_path = "UI/PlantPlot/PlantPlotDialog"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PlantPlot/PlantPlotPage"
  self.config.type = EUIType.Page
  self._crop_summary = {}
  self._plot_count = 0
  self._plot_need_water = 0
  self._plot_need_fertilize = 0
  self._plot_need_deinsect = 0
end

function M:on_create()
  base.on_create(self)
  self._map_panel = self:add_panel(plant_plot_panel_class_name, self._trans_plant_plot_panel)
  self._plants_panel = self:add_panel(plant_plot_plants_panel_class_name, self._trans_plants_panel)
  self._npc_delegation_panel = self:add_panel(plant_plot_npc_delegation_panel_class_name, self._trans_npc_delegation)
  self._setting_panel = self:add_panel(plant_plot_setting_panel_class_name, self._trans_setting_panel)
  self:bind_callbacks()
end

function M:on_enable()
  base.on_enable(self)
  if player_module:is_local_player_scene_owner() then
    CsCropStatModuleUtil.CheckDelegationValidOnOpen(function(cancel_success)
      if cancel_success then
        self:_refresh_delegation_panel()
      end
    end)
  end
  self._plant_plot_guid = self:get_extra_data()
  self:hide_or_show_plant_plot_page(true)
  self:_refresh_view()
  self._tog_normal.isOn = true
  self._setting_panel:set_active(false)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_on_btn_return_click()
  self:close_self()
end

function M:_on_btn_show_dialog()
  UIManagerInstance:open("UI/CommonUI/IntroductionDialog", 1)
end

function M:_on_btn_guide()
  tutorial_module:open_tutorial_handbook_page_with_tutorial_id(6, 1, 1)
end

function M:_on_btn_care_record()
  self:hide_or_show_plant_plot_page(false)
  plant_plot_module:open_care_record_page(self._plant_plot_guid)
end

function M:_on_btn_growth_click()
  crop_growth_module:open_page()
end

function M:close_self()
  base.close_self(self)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_return_click))
  self:bind_callback(self._btn_dialog, pack(self, M._on_btn_show_dialog))
  self:bind_callback(self._btn_guide, pack(self, M._on_btn_guide))
  self:bind_callback(self._btn_care_record, pack(self, M._on_btn_care_record))
  self:bind_callback(self._btn_growth, pack(self, M._on_btn_growth_click))
  self:bind_callback(self._tog_setting, function(is_on)
    self._setting_panel:set_active(is_on)
  end)
end

function M:_refresh_view()
  if self._plant_plot_guid == nil or self._plant_plot_guid == 0 then
    return
  end
  local result = plant_plot_module:summarize_crop_stat(self._plant_plot_guid)
  self._crop_summary = result.crop_summary
  self._plot_count = result.plot_count
  self._plot_need_water = result.need_water
  self._plot_need_fertilize = result.need_fertilize
  self._plot_need_deinsect = result.need_deinsect
  local latest_care_friend_data = plant_plot_module:get_last_care_data(self._plant_plot_guid, false, true)
  if latest_care_friend_data ~= nil then
    local time = latest_care_friend_data.care_timestamp
    if not CsCropStatModuleUtil.CareTimeHasViewed(self._plant_plot_guid, time, plant_plot_module.care_time_save_type.hint_bubble) then
      CsCropStatModuleUtil.SaveCareTime(self._plant_plot_guid, time, plant_plot_module.care_time_save_type.hint_bubble)
      EventCenter.Broadcast(EventID.LuaShowPlantPlotTip, self._plant_plot_guid)
    end
  end
  self._plants_panel:set_extra_data(self._crop_summary)
  self._plants_panel:refresh_view()
  self._state_group_type:SetState(0)
  if self._map_panel then
    self._map_panel:set_extra_data({
      crop_stat_guid = self._plant_plot_guid,
      plot_count = self._plot_count,
      need_water = self._plot_need_water,
      need_fertilize = self._plot_need_fertilize,
      need_deinsect = self._plot_need_deinsect,
      friend_care_info = latest_care_friend_data
    })
    self._map_panel:refresh_view()
  end
  self:_refresh_crop_growth()
  self:_refresh_delegation_panel()
  self:_refresh_red_point()
  self:_refresh_setting_panel()
end

function M:_refresh_crop_growth()
  if not player_module:is_local_player_scene_owner() then
    UIUtil.set_active(self._btn_growth, false)
    return
  end
  UIUtil.set_active(self._btn_growth, true)
  UIUtil.set_text(self._txt_growth_lv, tostring(crop_growth_module:get_display_level()))
  if crop_growth_module:is_can_upgrade() then
    self._red_growth:ShowRedPoint(RedPointType.GiftRP)
  else
    self._red_growth:ShowRedPoint(RedPointType.None)
  end
end

function M:_refresh_delegation_panel()
  local can_delegation = CsCropStatModuleUtil.IsNpcDelegationOpen() and GameSceneUtility.GetCurrentSceneId() == 2
  self._npc_delegation_panel:set_active(can_delegation)
  if can_delegation then
    self._npc_delegation_panel:refresh(self._plant_plot_guid)
  end
end

function M:_refresh_red_point()
  local latest_care_data = plant_plot_module:get_last_care_data(self._plant_plot_guid, true, false)
  if latest_care_data and not CsCropStatModuleUtil.CareTimeHasViewed(self._plant_plot_guid, latest_care_data.care_timestamp, plant_plot_module.care_time_save_type.care_log_panel) then
    self._red_point_care_record:ShowRedPoint(RedPointType.NewRp)
  else
    self._red_point_care_record:ShowRedPoint(RedPointType.None)
  end
end

function M:_refresh_setting_panel()
  if is_null(self._state_gourp_setting) then
    return
  end
  if CsCropStatModuleUtil.IsAdvancedFruitHarvestUnlock() and GameSceneUtility.GetCurrentSceneId() == 2 and player_module:is_local_player_scene_owner() then
    self._state_gourp_setting:SetState(1)
    return
  end
  self._state_gourp_setting:SetState(0)
end

function M:get_plot_count()
  return self._plot_count
end

function M:get_plot_need_water()
  return self._plot_need_water
end

function M:get_plot_need_deinsect()
  return self._plot_need_deinsect
end

function M:get_plot_need_fertilize()
  return self._plot_need_fertilize
end

function M:hide_or_show_plant_plot_page(is_show)
  UIUtil.set_active(self._trans_content, is_show)
end

return M
