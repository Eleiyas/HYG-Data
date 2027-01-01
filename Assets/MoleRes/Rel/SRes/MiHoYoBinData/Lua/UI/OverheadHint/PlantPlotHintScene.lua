local M = G.Class("PlantPlotHintScene", "UI/OverheadHint/HintSceneBase")
local base = G.HintSceneBase
local hint_item_cls_name = "UI/OverheadHint/PlantPlotHintItem"
local plant_ui_max_distance = 15

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/OverheadHint/PlantPlotHintScene"
  self.config.type = EUIType.Scene
  self.distance = plant_ui_max_distance
  self.hint_order = overhead_hint_module.overhead_hint_order.gentle_hint
  self.hint_item_cls_name = hint_item_cls_name
end

function M:on_create()
  base.on_create(self)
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

function M:update_all_plant_hint()
  if GameSceneUtility.GetCurrentSceneId() ~= 2 then
    return
  end
  local all_panel_guids = CsCropStatManagerUtil.GetAllManagementPanelGuids()
  local seen = {}
  local panel_guids = list_to_table(all_panel_guids)
  for _, guid in ipairs(panel_guids) do
    seen[guid] = true
    self:update_plant_hint(guid)
  end
  if self.tbl_cur_show_hint_item then
    local to_remove = {}
    for guid, _ in pairs(self.tbl_cur_show_hint_item) do
      if not seen[guid] then
        table.insert(to_remove, guid)
      end
    end
    for _, guid in ipairs(to_remove) do
      self:remove_plant_hint_item(guid)
    end
  end
end

function M:update_plant_hint(guid)
  if GameSceneUtility.GetCurrentSceneId() ~= 2 then
    return
  end
  if plant_plot_module:is_npc_special_plant_plot(guid) then
    return
  end
  local managed_guids = CsCropStatManagerUtil.GetManagedCropGuidsByPanelGuid(guid)
  if not managed_guids or managed_guids.Count == 0 then
    return
  end
  local events = {}
  local bubble_event_id = plant_plot_module.bubble_event_id
  local latest_care_friend_data = plant_plot_module:get_last_care_data(guid, false, true)
  if latest_care_friend_data ~= nil and not CsCropStatModuleUtil.CareTimeHasViewed(guid, latest_care_friend_data.care_timestamp, plant_plot_module.care_time_save_type.hint_bubble) then
    events[bubble_event_id.friend_care] = {
      work_icon_id = latest_care_friend_data.care_type,
      friend_uid = latest_care_friend_data.player_uid
    }
  end
  local npc_delegation = CsCropStatModuleUtil.TryGetDelegationByCropStatGuid(guid)
  if npc_delegation ~= nil then
    events[bubble_event_id.npc_delegation] = {
      work_icon_id = bubble_event_id.need_water,
      npc_id = npc_delegation.NpcCfgId
    }
  end
  local plant_guids = list_to_table(managed_guids)
  for _, plant_guid in ipairs(plant_guids) do
    local info = plant_plot_module:get_crop_info(plant_guid)
    if info then
      if info.need_water then
        events[bubble_event_id.need_water] = {}
      end
      if info.need_fertilize then
        events[bubble_event_id.need_fertilizer] = {}
      end
    end
  end
  local pest_guids = CsFarmingUtil.GetPestGuidsByPanelGuid(guid)
  if pest_guids.Count > 0 then
    events[bubble_event_id.need_deinsect] = {}
  end
  local best_event_id
  local best_weight = -1
  for event_id, _ in pairs(events) do
    local cfg = self:_get_plant_plot_bubble_config(event_id)
    if cfg and 0 < cfg.weight and best_weight < cfg.weight then
      best_weight = cfg.weight
      best_event_id = event_id
    end
  end
  if best_event_id then
    self:_add_plant_hint_item(guid, best_event_id, events[best_event_id])
  else
    self:remove_plant_hint_item(guid)
  end
end

function M:_add_plant_hint_item(guid, event_id, event_data)
  local cls = self:add_hint_item(guid)
  if cls == nil then
    return
  end
  local icon_cfg_id = event_data.work_icon_id or event_id
  local icon_cfg = self:_get_plant_plot_bubble_config(icon_cfg_id)
  local work_icon = icon_cfg and icon_cfg.intericon
  local bubble_event_id = plant_plot_module.bubble_event_id
  if event_id == bubble_event_id.npc_delegation then
    local npc_cfg = npc_module:get_npc_cfg(event_data.npc_id)
    if npc_cfg and work_icon then
      cls:refresh_npc_plant(work_icon, npc_cfg.iconnamesmall)
    end
  elseif event_id == bubble_event_id.friend_care then
    if work_icon then
      cls:refresh_friend_plant(work_icon, event_data.friend_uid)
    end
  elseif work_icon then
    cls:refresh_plant(work_icon)
  end
end

function M:remove_plant_hint_item(guid)
  if self.tbl_cur_show_hint_item and self.tbl_cur_show_hint_item[guid] then
    self:remove_hint_item(guid)
  end
end

function M:_get_plant_plot_bubble_config(config_id)
  return ExcelDataUtil.get_value(typeof(BInteractBubbleCfg), config_id)
end

return M
