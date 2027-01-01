local M = G.Class("PlantPlotInfoPanel", G.UIPanel)
local base = G.UIPanel
local player_care_tips = {
  [plant_plot_module.crop_care_type.water] = {
    single = "CropManagement_HelpTips_Player_Single_Watering",
    multi = "CropManagement_HelpTips_Player_Plural_Watering"
  },
  [plant_plot_module.crop_care_type.fertilizer] = {
    single = "CropManagement_HelpTips_Player_Single_Fertilize",
    multi = "CropManagement_HelpTips_Player_Plural_Fertilize"
  },
  [plant_plot_module.crop_care_type.pest_remove] = {
    single = "CropManagement_HelpTips_Player_Single_Pests",
    multi = "CropManagement_HelpTips_Player_Plural_Pests"
  }
}

function M:init()
  base.init(self)
  self._plant_plot_item_info = {}
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:refresh_view()
  local data = self:get_extra_data()
  if not data then
    return
  end
  local plot_count = data.plot_count or 0
  UIUtil.set_text(self._txt_plot_num, "<color=#8c8771>" .. tostring(plot_count) .. "</color>/" .. tostring(CsCropStatManagerUtil.GroupSizeThreshold))
  UIUtil.set_active(self._trans_info_empty, plot_count < 1)
  self:_refresh_tips(data)
  self:_refresh_need_item(data)
  self:_refresh_max_crop_num()
end

function M:_refresh_need_item(data)
  local plot_count = data.plot_count or 0
  if plot_count == 0 then
    UIUtil.set_text_by_id(self._txt_health, "CropManagement_Healthy_Nothing")
    UIUtil.set_active(self._txt_empty, true)
    UIUtil.set_text_by_id(self._txt_empty, "CropManagement_UI_State_NoCrop")
    UIUtil.set_active(self._trans_need_panel, false)
    UIUtil.set_active(self._trans_need_water, false)
    UIUtil.set_active(self._trans_need_fertilize, false)
    UIUtil.set_active(self._trans_need_deinsect, false)
    return
  end
  local need_water = data.need_water or 0
  local need_deinsect = data.need_deinsect or 0
  local need_fertilize = data.need_fertilize or 0
  UIUtil.set_active(self._trans_need_panel, true)
  UIUtil.set_active(self._trans_need_water, need_water ~= 0)
  if need_water ~= 0 then
    UIUtil.set_text(self._txt_need_water_num, need_water)
  end
  UIUtil.set_active(self._trans_need_fertilize, need_fertilize ~= 0)
  if need_fertilize ~= 0 then
    UIUtil.set_text(self._txt_need_fertilize_num, need_fertilize)
  end
  UIUtil.set_active(self._trans_need_deinsect, need_deinsect ~= 0)
  if need_deinsect ~= 0 then
    UIUtil.set_text(self._txt_need_deinsect_num, need_deinsect)
  end
  if 0 < need_water or 0 < need_deinsect then
    UIUtil.set_text_by_id(self._txt_health, "CropManagement_Healthy_Half")
  else
    UIUtil.set_text_by_id(self._txt_health, "CropManagement_Healthy_Full")
  end
  if need_water == 0 and need_fertilize == 0 and need_deinsect == 0 and plot_count ~= 0 then
    UIUtil.set_active(self._txt_empty, true)
    UIUtil.set_text_by_id(self._txt_empty, "CropManagement_UI_State_HealthyCrop")
  else
    UIUtil.set_active(self._txt_empty, false)
  end
end

function M:_refresh_tips(data)
  if data.friend_care_info ~= nil then
    UIUtil.set_active(self._trans_care_tip, true)
    self._state_care:SetState(1)
    local all_data = plant_plot_module:get_care_record_data(data.crop_stat_guid)
    local tip_text_id
    local has_multi = false
    for _, record_list in ipairs(all_data) do
      for _, record in ipairs(record_list.records) do
        if record.player_uid ~= data.friend_care_info.player_uid then
          has_multi = true
          break
        end
      end
      if has_multi then
        break
      end
    end
    if has_multi then
      tip_text_id = player_care_tips[data.friend_care_info.care_type].multi
    else
      tip_text_id = player_care_tips[data.friend_care_info.care_type].single
    end
    plant_plot_module:set_player_name_and_head(data.friend_care_info.player_uid, self._img_care_player_head, self:get_load_proxy(), self._txt_info, tip_text_id)
    return
  end
  local delegation_data = CsCropStatModuleUtil.TryGetDelegationByCropStatGuid(data.crop_stat_guid)
  if delegation_data ~= nil then
    UIUtil.set_active(self._trans_care_tip, true)
    self._state_care:SetState(0)
    local npc_cfg = npc_module:get_npc_cfg(delegation_data.NpcCfgId)
    if npc_cfg then
      UIUtil.set_image(self._img_care_npc, npc_cfg.iconnamesmall, self:get_load_proxy())
    end
    if data.need_water == nil or data.need_water == 0 then
      UIUtil.set_text_by_id(self._txt_info, "CropManagement_NPCState_Tips_Done")
    else
      local npc_is_watering = CsCropStatModuleUtil.IsNpcWatering(plant_plot_module.can_delegation_npc_id)
      if npc_is_watering then
        UIUtil.set_text_by_id(self._txt_info, "CropManagement_NPCState_Tips_InProgress")
      else
        UIUtil.set_text_by_id(self._txt_info, "CropManagement_NPCState_Tips_Notyet")
      end
    end
    return
  end
  UIUtil.set_active(self._trans_care_tip, false)
end

function M:_refresh_max_crop_num()
  if GameSceneUtility.GetCurrentSceneId() ~= 2 or not player_module:is_local_player_scene_owner() then
    UIUtil.set_active(self._txt_max_crop_num, false)
    return
  end
  UIUtil.set_active(self._txt_max_crop_num, true)
  UIUtil.set_text_by_id(self._txt_max_crop_num, "CropManagement_PlantMax_Num", tostring(CsWorldInfoLuaBridgeUtil.GetCurCropNum()) .. "/" .. tostring(CsWorldInfoLuaBridgeUtil.GetMaxCropNum()))
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnMainSceneCropDataUpdate, function()
    self:_refresh_max_crop_num()
  end)
end

return M
