local M = G.Class("MiTaiOrderPageNew", G.UIWindow)
local base = G.UIWindow
local MiTaiUtil = require("UI/MiTai/MiTaiUtil")
local background_ramp_lerp_duration = 1
local background_ramp_day = 0
local background_ramp_night = 0.667
local background_ramp_next_day = 1
local furniture_dyeing_time_morning = 1
local furniture_dyeing_time_night = 3
local exclude_mono_types = {
  MultiPassLodRenderer = true,
  MiTaiHouseMaterialChangeTool = true,
  LightingControl = true
}
local sub_panel_type = {
  welcome = 1,
  detail = 2,
  ongoing_order = 3,
  contract = 4,
  purchase = 5,
  settlement = 6
}
local sub_panel_data = {
  [sub_panel_type.welcome] = {
    name = "_mitai_welcome_panel",
    class_name = "UI/MiTai/MiTaiOrderWelcomePanel",
    panel_cam_states = "MiTaiOrder0"
  },
  [sub_panel_type.detail] = {
    name = "_mitai_order_detail_panel",
    class_name = "UI/MiTai/MiTaiOrderDetailPanel",
    panel_cam_states = "MiTaiOrder1"
  },
  [sub_panel_type.ongoing_order] = {
    name = "_mitai_ongoing_order_panel",
    class_name = "UI/MiTai/MiTaiOngoingOrderPanel",
    panel_cam_states = "MiTaiOrder2"
  },
  [sub_panel_type.contract] = {
    name = "_mitai_contract_panel",
    class_name = "UI/MiTai/MiTaiContractPanel",
    panel_cam_states = "MiTaiOrderContract"
  },
  [sub_panel_type.purchase] = {
    name = "_mitai_order_purchase_panel",
    class_name = "UI/MiTai/MiTaiOrderPurchasePanel",
    panel_cam_states = nil
  },
  [sub_panel_type.settlement] = {
    name = "_mitai_order_settlement_panel",
    class_name = "UI/MiTai/MiTaiOrderSettlementPanel",
    panel_cam_states = nil
  }
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MiTai/MiTaiAppPageNew"
  self.config.type = EUIType.Page
  local ui_scene_cfg = ExcelDataUtil.get_value(typeof(BUISceneCfg), 2)
  self.config.scene_prefab_path = ui_scene_cfg and ui_scene_cfg.assetpath or "Scene/Map/4_UI/SceneMap_UI_Mitai"
  self.config.input_lock_type = input_lock_type.lock_all
end

function M:on_create()
  base.on_create(self)
  self._panel_display_order_lists_by_housetype = {}
  self._unlocked_and_released_order_lists_by_housetype = {}
  self._current_active_panel_type = nil
  self._is_loading_house = false
  MiTaiUtil = require("UI/MiTai/MiTaiUtil")
end

function M:play_enter_anim()
  self:enter_anim_call_back()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, M.handle_back)
end

function M:handle_back(action)
  action:handle()
  if self._current_active_panel_type == sub_panel_type.detail then
    self:close_self()
  elseif self._current_active_panel_type == sub_panel_type.ongoing_order then
    self:on_btn_back_ongoing_order_clicked()
  elseif self._current_active_panel_type == sub_panel_type.contract then
    self:on_btn_contract_back_clicked()
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnSyncMiTaiOrderNotify, pack(self, M.on_order_update))
  self:add_evt_listener(EventID.LuaOnMiTaiOrderUpdateNotify, pack(self, M.on_order_update))
end

function M:on_enable()
  if self._hide_panels_by_holder then
    table.clear(self._hide_panels_by_holder)
  end
  base.on_enable(self)
  self._ret_code = 0
  self._is_loading_house = false
  self:_refresh_scene_root()
  self:_reset_background_ramp_lerp()
  CsDyeingModuleUtil.SetFurnitureDyeingBackgroundRamp(background_ramp_day)
  CsDyeingModuleUtil.ChangeFurnitureDyeingTime(furniture_dyeing_time_morning)
  self:update_order_lists()
  self._current_active_panel_type = nil
  for _, data in pairs(sub_panel_data) do
    local panel = self[data.name]
    if panel then
      panel:change_state(EUIState.Hide)
    end
  end
  local target_house_type = 1
  local extra_data = self:get_extra_data()
  if extra_data and extra_data.houseType then
    target_house_type = extra_data.houseType
  end
  if target_house_type < 1 or target_house_type > #MiTaiUtil.housetype_titles then
    target_house_type = 1
  end
  self._is_transitioning = false
  self:show_welcome_panel(target_house_type)
  self._house_obj = nil
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
end

function M:on_disable()
  self:_reset_background_ramp_lerp()
  CsDyeingModuleUtil.SetFurnitureDyeingBackgroundRamp(background_ramp_day)
  CsDyeingModuleUtil.ChangeFurnitureDyeingTime(furniture_dyeing_time_morning)
  CsDyeingModuleUtil.ClearFurnitureDyeingEnvCache()
  base.on_disable(self)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if not self._is_background_ramp_lerping then
    return
  end
  self._background_ramp_lerp_time = self._background_ramp_lerp_time + deltaTime
  local lerp_factor = math.min(self._background_ramp_lerp_time / background_ramp_lerp_duration, 1)
  local ramp_value = self._background_ramp_from + (self._background_ramp_to - self._background_ramp_from) * lerp_factor
  self._background_ramp_value = ramp_value
  CsDyeingModuleUtil.SetFurnitureDyeingBackgroundRamp(ramp_value)
  if 1 <= lerp_factor then
    self._is_background_ramp_lerping = false
    self._background_ramp_lerp_time = 0
    self._background_ramp_from = ramp_value
    self._background_ramp_to = ramp_value
  end
end

function M:_get_or_load_panel(panel_type, callback)
  local data = sub_panel_data[panel_type]
  if not data then
    return
  end
  local panel = self[data.name]
  if panel then
    if callback then
      callback(panel)
    end
    return
  end
  self[data.name] = self:add_panel_async(data.class_name, nil, self._trans_root, function(p)
    if callback then
      callback(p)
    end
  end)
end

function M:get_btn_closearea()
  return self._btn_closearea
end

function M:get_order_list_by_house_type(house_type, include_locked)
  local order_lists = include_locked and self._panel_display_order_lists_by_housetype or self._unlocked_and_released_order_lists_by_housetype
  return order_lists[house_type] or {}
end

function M:switch_to_panel(panel_type, on_enter_complete, on_panel_activated)
  Logger.Log("[MiTaiOrderTrace] switch request, current=" .. tostring(self._current_active_panel_type) .. ", target=" .. tostring(panel_type))
  if panel_type == self._current_active_panel_type or self._is_transitioning then
    Logger.Log("[MiTaiOrderTrace] switch blocked, same_panel=" .. tostring(panel_type == self._current_active_panel_type) .. ", transitioning=" .. tostring(self._is_transitioning) .. ", target=" .. tostring(panel_type))
    return
  end
  self._is_transitioning = true
  self:_guard_all_buttons(false)
  local current_type = self._current_active_panel_type
  
  local function do_enter()
    Logger.Log("[MiTaiOrderTrace] exit done, load target=" .. tostring(panel_type))
    self:_get_or_load_panel(panel_type, function(panel)
      Logger.Log("[MiTaiOrderTrace] panel ready, target=" .. tostring(panel_type) .. ", panel=" .. tostring(sub_panel_data[panel_type].class_name) .. ", loaded=" .. tostring(panel ~= nil))
      local data = sub_panel_data[panel_type]
      if data.panel_cam_states then
        CsUISceneManagerUtil.ChangeCameraState(data.panel_cam_states)
      end
      if panel and panel.guard_buttons then
        panel:guard_buttons(false)
      end
      self:_show_panel_with_anim(panel, function()
        Logger.Log("[MiTaiOrderTrace] enter done, target=" .. tostring(panel_type))
        self._is_transitioning = false
        self:_guard_all_buttons(true)
        self._current_active_panel_type = panel_type
        if on_enter_complete then
          on_enter_complete()
        end
      end)
      if on_panel_activated then
        on_panel_activated()
      end
    end)
  end
  
  if current_type then
    local current_panel = self[sub_panel_data[current_type].name]
    if current_panel and current_panel:is_showing() then
      self:_hide_panel_with_anim(current_panel, do_enter)
    else
      do_enter()
    end
  else
    do_enter()
  end
end

function M:_show_panel_with_anim(panel, on_done)
  if not panel then
    if on_done then
      on_done()
    end
    return
  end
  if panel:is_showing() then
    if on_done then
      on_done()
    end
    return
  end
  panel:set_on_enter_anim_done(on_done)
  panel:change_state(EUIState.Show)
end

function M:_hide_panel_with_anim(panel, on_done)
  if not panel then
    if on_done then
      on_done()
    end
    return
  end
  if not panel:is_showing() then
    if on_done then
      on_done()
    end
    return
  end
  panel:set_on_exit_anim_done(on_done)
  panel:change_state(EUIState.Hide)
end

function M:_guard_all_buttons(interactable)
  for _, data in pairs(sub_panel_data) do
    local panel = self[data.name]
    if panel and panel.guard_buttons then
      panel:guard_buttons(interactable)
    end
  end
end

function M:show_welcome_panel(target_house_type)
  self:switch_to_panel(sub_panel_type.welcome, function()
    self:switch_to_panel(sub_panel_type.detail, nil, function()
      if self._mitai_order_detail_panel then
        self._mitai_order_detail_panel:reset_time_to_day()
        self._mitai_order_detail_panel:set_toggle(target_house_type)
        self._mitai_order_detail_panel:refresh_red_points()
      end
    end)
  end)
end

function M:on_switch_time(is_night, force)
  if self._is_background_ramp_lerping and not force then
    return false
  end
  self:_set_house_light(is_night)
  self._is_background_ramp_lerping = true
  self._background_ramp_lerp_time = 0
  self._background_ramp_from = self._background_ramp_value
  self._background_ramp_to = is_night and background_ramp_night or background_ramp_next_day
  CsDyeingModuleUtil.ChangeFurnitureDyeingTime(is_night and furniture_dyeing_time_night or furniture_dyeing_time_morning)
  return true
end

function M:is_time_switching()
  return self._is_background_ramp_lerping
end

function M:_reset_background_ramp_lerp()
  self._is_background_ramp_lerping = false
  self._background_ramp_lerp_time = 0
  self._background_ramp_from = background_ramp_day
  self._background_ramp_to = background_ramp_day
  self._background_ramp_value = background_ramp_day
end

function M:_refresh_scene_root()
  CsDyeingModuleUtil.InitMiTaiEnv(self.ui_scene_obj.transform)
end

function M:_set_house_light(is_night)
  if is_null(self._house_obj) then
    return
  end
  local lighting_control = self._house_obj:GetComponentInChildren(typeof(LightingControl), true)
  if not is_null(lighting_control) then
    lighting_control:SetSkipEventUpdate(true)
    lighting_control:SetLightState(is_night)
  end
end

function M:show_contract_panel(order, selected_color_id)
  self:switch_to_panel(sub_panel_type.contract, nil, function()
    if self._mitai_contract_panel then
      self._mitai_contract_panel:refresh_panel(order, selected_color_id)
    end
  end)
end

function M:on_btn_contract_back_clicked()
  self:switch_to_panel(sub_panel_type.detail)
end

function M:show_ongoing_order_panel()
  self:switch_to_panel(sub_panel_type.ongoing_order, nil, function()
    if self._mitai_ongoing_order_panel then
      self._mitai_ongoing_order_panel:refresh_panel()
    end
  end)
end

function M:on_btn_back_ongoing_order_clicked()
  self:switch_to_panel(sub_panel_type.detail, nil, function()
    if self._mitai_order_detail_panel then
      self._mitai_order_detail_panel:refresh_panel()
    end
  end)
end

function M:on_place_order_finished(order, result_code, is_success)
  self._ret_code = result_code
  if not is_success then
    self:close_self()
    return
  end
  self:switch_to_panel(sub_panel_type.purchase, nil, function()
    if self._mitai_order_purchase_panel then
      self._mitai_order_purchase_panel:refresh_panel(order, 1)
    end
  end)
end

function M:show_settlement_panel()
  self:switch_to_panel(sub_panel_type.settlement, function()
    if self._mitai_order_settlement_panel then
      self._mitai_order_settlement_panel:refresh_panel(self._ret_code)
    end
  end, function()
    self:clear_house_obj()
  end)
end

function M:close_self()
  Logger.Log("[MiTaiOrderTrace] close_self, result=" .. tostring(self._ret_code) .. ", current=" .. tostring(self._current_active_panel_type) .. ", transitioning=" .. tostring(self._is_transitioning))
  self:clear_house_obj()
  self._is_loading_house = false
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
  EventCenter.Broadcast(EventID.Performance.OnMiTaiOrderPageEnd, self._ret_code)
  base.close_self(self)
end

function M:on_order_update(order)
  self:update_order_lists()
  if self._mitai_order_detail_panel then
    local house_type = self._mitai_order_detail_panel:get_current_house_type()
    self._mitai_order_detail_panel:update_order_detail(self:get_order_list_by_house_type(house_type, false))
  end
  if order then
    local house_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), order.Id)
    if house_cfg and house_cfg.housetype ~= 2 and self._mitai_order_detail_panel and self._mitai_order_detail_panel:get_selected_order() and self._mitai_order_detail_panel:get_selected_order().Id == order.Id then
      local is_met = MiTaiUtil.is_saving_requirement_met(order)
      if is_met then
        self._mitai_order_detail_panel:reset_house_model()
        self:show_contract_panel(order, self._mitai_order_detail_panel:get_selected_color_id())
        return
      end
      return
    end
  end
end

function M:update_order_lists()
  local all_orders = list_to_table(CsMiTaiModuleUtil.GetMiTaiOrderPanelDataList())
  self._panel_display_order_lists_by_housetype = {}
  self._unlocked_and_released_order_lists_by_housetype = {}
  for _, order in ipairs(all_orders) do
    local house_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), order.Id)
    if house_cfg then
      if not self._panel_display_order_lists_by_housetype[house_cfg.housetype] then
        self._panel_display_order_lists_by_housetype[house_cfg.housetype] = {}
        self._unlocked_and_released_order_lists_by_housetype[house_cfg.housetype] = {}
      end
      table.insert(self._panel_display_order_lists_by_housetype[house_cfg.housetype], order)
      if order.UnlockOrder or order.ReleasedOrder then
        table.insert(self._unlocked_and_released_order_lists_by_housetype[house_cfg.housetype], order)
      end
    end
  end
end

function M:clear_house_obj()
  local binder = UIUtil.get_mono_binder_field(self.ui_scene_obj)
  local house_obj_root = binder._trans_house_obj_root
  UIUtil.remove_all_child(house_obj_root)
  self._house_obj = nil
end

function M:load_house_obj(order, use_order_color)
  if self._current_loaded_order and self._current_loaded_order.Id == order.Id and not is_null(self._house_obj) then
    return
  end
  if self._is_loading_house then
    return
  end
  local binder = UIUtil.get_mono_binder_field(self.ui_scene_obj)
  local house_obj_root = binder._trans_house_obj_root
  local server_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), order.Id)
  if server_cfg then
    local house_cfg = ExcelDataUtil.get_value(typeof(BHouseBuildingCfg), server_cfg.houseid)
    if house_cfg then
      local next_level_cfg
      local all_house_cfg = ExcelDataUtil.get_table(typeof(BHouseBuildingCfg)) or {}
      for _, cfg in pairs(all_house_cfg) do
        if cfg.globalid == house_cfg.globalid and cfg.level == house_cfg.level + 1 then
          next_level_cfg = cfg
          break
        end
      end
      if next_level_cfg then
        local entity_config_id = next_level_cfg.entityconfigid
        if entity_config_id then
          self._is_loading_house = true
          self:clear_house_obj()
          UIUtil.set_active(house_obj_root, true)
          self:load_prefab_async(BEntityCfg.GetDisplayAssetPath(entity_config_id), function(go)
            self._house_obj = go
            self._current_loaded_order = order
            go.transform:SetParent(house_obj_root, false)
            UIUtil.set_active(go, true)
            self:remove_all_monobehaviors(go)
            for _, panel_data in pairs(sub_panel_data) do
              local p = self[panel_data.name]
              if p and p._trans_drag_area then
                CsUISceneManagerUtil.SetupModelOrbitViewer(go, p._trans_drag_area, 0.1, 0.0, 0.0)
              end
            end
            local color_id
            if use_order_color and order.ColorId then
              color_id = order.ColorId
            elseif self._mitai_order_detail_panel then
              color_id = self._mitai_order_detail_panel:get_selected_color_id()
            end
            if color_id and 0 < color_id then
              local color_cfg = ExcelDataUtil.get_value(typeof(BMiTaiColorCfg), color_id)
              if color_cfg then
                self:change_house_obj_material(color_cfg.materialpath, color_cfg.doormaterialpath)
              end
            end
            local is_night = self._mitai_order_detail_panel and self._mitai_order_detail_panel:is_night()
            self:_set_house_light(is_night)
            self._is_loading_house = false
          end, house_obj_root, false)
          return
        end
      end
    end
  end
  UIUtil.set_active(house_obj_root, false)
end

function M:remove_all_monobehaviors(go)
  local monos = go:GetComponentsInChildren(typeof(CS.UnityEngine.MonoBehaviour), true)
  for i = 0, monos.Length - 1 do
    local mono = monos[i]
    local mono_type = mono:GetType().Name
    if not exclude_mono_types[mono_type] then
      GameObject.DestroyImmediate(mono)
    end
  end
end

function M:change_house_obj_material(roof_material_path, door_material_path)
  if not is_null(self._house_obj) then
    local material_change_tool = self._house_obj:GetComponentInChildren(typeof(MiTaiHouseMaterialChangeTool))
    if not is_null(material_change_tool) then
      material_change_tool:ChangeMaterials(roof_material_path, door_material_path)
    else
      Logger.LogWarning("MiTaiHouseMaterialChangeTool component not found on the house object")
    end
  end
end

function M:is_loading_house()
  return self._is_loading_house
end

return M
