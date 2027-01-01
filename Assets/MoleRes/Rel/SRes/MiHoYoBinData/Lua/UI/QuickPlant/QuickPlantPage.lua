local M = G.Class("QuickPlantPage", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/QuickPlant/QuickPlantPage"
  self.config.type = EUIType.Page
  self.config.player_ctrl_cfg = {
    ctrl_cfg = {
      move = true,
      camera = true,
      ability = true
    },
    ui_cfg = {
      player_ctrl = true,
      ability = true,
      tip = false
    }
  }
end

function M:on_create()
  base.on_create(self)
  self._close_for_bag = false
  self._slots_panel = self:add_panel_async("UI/QuickPlant/QuickFarmingPanel", nil, self._trans_bottom)
  self._slots_panel:change_state(EUIState.Show)
  self._strength_panel = self:add_panel_async("UI/MainPage/StrengthPanel", nil, self._trans_bottom)
  self._strength_panel:change_state(EUIState.Show)
  self._tool_bar_panel = self:add_panel_async("UI/MainPage/ToolWheelPanel", {is_quick_farming = true}, self._trans_bottom)
  self._tool_bar_panel:change_state(EUIState.Show)
  self._island_ecology_panel = self:add_panel("UI/QuickPlant/QuickPlantIslandEcologyPanel", self._trans_island_ecology)
  self._tog_datas = {
    [quick_plant_module.holding_mode.shovel] = {
      tog = self._tog_shovel,
      action_key = ActionType.Act.Alpha1
    },
    [quick_plant_module.holding_mode.seed_bag] = {
      tog = self._tog_seed_bag,
      action_key = ActionType.Act.Alpha2
    },
    [quick_plant_module.holding_mode.water_pot] = {
      tog = self._tog_water_pot,
      action_key = ActionType.Act.Alpha3
    }
  }
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_back_from_bag = self._close_for_bag == true
  self._close_for_bag = false
  CsQuickFarmingModuleUtil.LuaInQuickFarmMode = true
  UIUtil.set_active(self._trans_run_mask, false)
  self._all_slot_data = quick_plant_module:get_all_slots_data()
  self._show_selected_tips = false
  self._slots_mode = nil
  self._tog_datas[quick_plant_module:get_cur_mode()].tog.isOn = true
  self:_sync_slots_panel_mode(false)
  self._show_selected_tips = true
  self:_refresh_crop_growth()
  local water_pot_unlock = CsPacketModuleUtil.HasItem(CsQuickFarmingModuleUtil.WateringPotConfigId)
  UIUtil.set_active(self._tog_datas[quick_plant_module.holding_mode.water_pot].tog, water_pot_unlock)
  if self._tool_bar_panel.is_active then
    self._tool_bar_panel:reset_is_tab_down()
    self._tool_bar_panel:change_state(EUIState.Hide)
  end
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    self:set_player_ctrl_cfg(true, true, true)
    lua_event_module:send_event(lua_event_module.event_type.hide_packet_page, nil)
  end)
  self._island_ecology_panel:set_active(CsStarSeaUtil.IsCurrentSceneMaterialStar())
  self:_refresh_crop_num()
  self._is_close = false
end

function M:is_back_from_bag()
  return self._is_back_from_bag == true
end

function M:on_disable()
  base.on_disable(self)
  if not self._close_for_bag then
    CsQuickFarmingModuleUtil.LuaInQuickFarmMode = false
  end
  UIUtil.set_active(self._trans_run_mask, false)
end

function M:on_level_destroy()
  base.on_level_destroy(self)
  if CsQuickFarmingModuleUtil.LuaInQuickFarmMode then
    self._close_for_bag = false
    CsQuickFarmingModuleUtil.LuaInQuickFarmMode = false
  end
end

function M:on_destroy()
  CsQuickFarmingModuleUtil.LuaInQuickFarmMode = false
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.show_quick_farming_tool_wheel_panel, function()
    self:_on_tool_wheel_click()
  end)
  self:add_evt_listener(EventID.OnStrengthChange, pack(self, M._on_strength_change))
  self:add_lua_listener(lua_event_module.event_type.before_tool_wheel_bar_put_on_equip, function(configId)
    if self:_in_seed_mode_and_not_equip_item() and CsQuickFarmingModuleUtil.IsEmptySeedBag(configId) then
      quick_plant_module:exit_tps_mode()
      return
    end
    if not CsQuickFarmingModuleUtil.IsFarmTool(configId) then
      quick_plant_module:close_quick_plant_page()
    end
  end)
  self:add_evt_listener(EventID.LuaOnPlayerEquipRsp, function()
    if quick_plant_module:is_holding_page_for_harvest() then
      return
    end
    local saved_tips = self._show_selected_tips
    if not self:_is_equip_farm_item() then
      self._show_selected_tips = false
    end
    self._tog_datas[quick_plant_module:get_cur_mode()].tog.isOn = true
    self:_sync_slots_panel_mode(self._show_selected_tips)
    self._show_selected_tips = saved_tips
    if self:_in_seed_mode_and_not_equip_item() then
      return
    end
  end)
  self:add_evt_listener(EventID.OnReqLeaveIsland, function()
    self:_on_require_leave_island()
  end)
  self:add_evt_listener(EventID.OnMainSceneCropDataUpdate, pack(self, M._refresh_crop_num))
  self:add_lua_listener(lua_event_module.event_type.refresh_crop_growth_red_point, pack(self, M._refresh_crop_growth))
  self:add_evt_listener(EventID.LuaOpenDialogPage, function()
    quick_plant_module:close_quick_plant_page()
  end)
end

function M:_refresh_crop_num()
  local is_owner_main_island = GameSceneUtility.GetCurrentSceneId() == 2 and player_module:is_local_player_scene_owner()
  UIUtil.set_active(self._txt_land_max_tips, is_owner_main_island)
  if is_owner_main_island then
    UIUtil.set_text_by_id(self._txt_land_max_tips, "CropManagement_PlantMax_Num", tostring(CsWorldInfoLuaBridgeUtil.GetCurCropNum()) .. "/" .. tostring(CsWorldInfoLuaBridgeUtil.GetMaxCropNum()))
  end
end

function M:_refresh_crop_growth()
  local is_owner_main_island = GameSceneUtility.GetCurrentSceneId() == 2 and player_module:is_local_player_scene_owner()
  UIUtil.set_active(self._btn_plant_app, is_owner_main_island)
  if not is_owner_main_island then
    return
  end
  UIUtil.set_text(self._txt_growth_lv, tostring(crop_growth_module:get_display_level()))
  if crop_growth_module:is_can_upgrade() then
    self._red_growth:ShowRedPoint(RedPointType.GiftRP)
  else
    self._red_growth:ShowRedPoint(RedPointType.None)
  end
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_plant_app, pack(self, M._on_btn_plant_app_click))
  for mode, tog_data in pairs(self._tog_datas) do
    self:bind_callback(tog_data.tog, function(is_on)
      if not is_on then
        return
      end
      if mode == quick_plant_module.holding_mode.water_pot and not CsPacketModuleUtil.HasItem(CsQuickFarmingModuleUtil.WateringPotConfigId) then
        return
      end
      if quick_plant_module:is_in_action() then
        if mode ~= quick_plant_module:get_cur_mode() then
          self._tog_datas[quick_plant_module:get_cur_mode()].tog.isOn = true
        end
        return
      end
      if self._strength_panel.is_active then
        self._strength_panel:show_strength_ui(2, false)
      end
      quick_plant_module:change_holding_mode(mode)
      self:_refresh_slots_panel(self._show_selected_tips)
    end)
    self:bind_input_and_fun(tog_data.action_key, function()
      if quick_plant_module:is_in_action() then
        return
      end
      if mode == quick_plant_module.holding_mode.water_pot and not CsPacketModuleUtil.HasItem(CsQuickFarmingModuleUtil.WateringPotConfigId) then
        return
      end
      tog_data.tog.isOn = true
    end, ActionType.EType.ButtonPressed)
  end
end

function M:_on_btn_plant_app_click()
  if not self:_check_3c_with_tip() then
    return
  end
  crop_growth_module:open_page()
end

function M:_refresh_slots_panel(show_selected_tips)
  self._slots_mode = quick_plant_module:get_cur_mode()
  self._slots_panel:refresh_panel(show_selected_tips)
end

function M:_sync_slots_panel_mode(show_selected_tips)
  if self._slots_mode ~= nil and self._slots_mode == quick_plant_module:get_cur_mode() then
    return
  end
  self:_refresh_slots_panel(show_selected_tips)
end

function M:_on_strength_change()
  self._strength_panel:show_strength_ui(2, true)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Bag, pack(self, M.on_btn_open_bag_click), ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.Esc, pack(self, M._on_btn_close_click), ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.FarmingModeSwitch, pack(self, M._close_on_seed_mode_and_not_equip_item), ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.PutAwayTools, pack(self, M._on_put_away_tool_click), ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.ToolWheel, pack(self, M._on_tool_wheel_click), ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.MouseScroll, M._on_mouse_scroll)
end

function M:_close_on_seed_mode_and_not_equip_item()
  if not self:_in_seed_mode_and_not_equip_item() then
    return
  end
  if GameplayUtilities_Shovel.CanSwitchToolInTps() then
    CsQuickFarmingModuleUtil.ExitQuickFarmingModeByAbility()
  end
end

function M:_on_mouse_scroll(action)
  if quick_plant_module:is_in_action() then
    return
  end
  if player_controller:is_exist_multiple_interact_options() then
    return
  end
  local wheel_delta = InputManagerIns:get_axis(ActionType.Act.MouseScroll)
  if wheel_delta == 0 then
    return
  end
  if 0 < wheel_delta then
    quick_plant_module:select_last_slot()
  else
    quick_plant_module:select_next_slot()
  end
end

function M:_on_btn_close_click()
  if not GameplayUtilities_Shovel.CanSwitchToolInTps() then
    return
  end
  quick_plant_module:exit_tps_mode()
end

function M:_on_put_away_tool_click()
  if quick_plant_module:is_in_action() then
    return
  end
  if quick_plant_module:get_cur_mode() == quick_plant_module.holding_mode.seed_bag then
    local tool = player_module:get_cur_equip_item()
    if tool ~= nil and tool.MakeGUID ~= 0 then
      quick_plant_module:init_all_select_slot()
      CsQuickFarmingModuleUtil.TryFillAllItemsToSlots()
      quick_plant_module:close_quick_plant_page()
    end
  else
    quick_plant_module:init_all_select_slot()
    CsQuickFarmingModuleUtil.TryFillAllItemsToSlots()
  end
end

function M:on_btn_open_bag_click()
  if quick_plant_module:is_in_action() or quick_plant_module:get_cur_mode() == quick_plant_module.holding_mode.water_pot then
    return
  end
  self._close_for_bag = true
  quick_plant_module:open_farming_bag()
end

function M:_on_tool_wheel_click()
  if not GameplayUtilities_Shovel.CanSwitchToolInTps() then
    return
  end
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.open_tool_wheel_panel, "OpenToolWheelPanel", {
    info = "on_press_tool_wheel"
  })
  self._tool_bar_panel:_show_tool_wheel_panel()
end

function M:_check_3c_with_tip()
  if GameplayUtilities_Avatar.UIDefaultValidatePlayerStates() then
    return true
  end
  UIUtil.show_tips_by_text_id("Common_Page_Lock_Tip")
  return false
end

function M:_in_seed_mode_and_not_equip_item()
  if quick_plant_module:get_cur_mode() == quick_plant_module.holding_mode.seed_bag then
    local tool = player_module:get_cur_equip_item()
    if tool == nil or tool.MakeGUID == 0 then
      return true
    end
    if tool.ConFigID ~= nil and CsToolUtil.IsDressupHoldable(tool.ConFigID) then
      return true
    end
  end
  return false
end

function M:_is_equip_farm_item()
  local tool = player_module:get_cur_equip_item()
  if tool == nil or tool.MakeGUID == 0 then
    return false
  end
  if tool.ConFigID == nil or not CsQuickFarmingModuleUtil.IsFarmTool(tool.ConFigID) then
    return false
  end
  return true
end

function M:set_player_ctrl_cfg(move_ctrl, camera_ctrl, ability_ctrl)
  if not UIManagerInstance:is_top(self.guid) then
    return
  end
  self.config.player_ctrl_cfg.ctrl_cfg = {
    move = move_ctrl,
    camera = camera_ctrl,
    ability = ability_ctrl
  }
  player_controller:apply_player_ctrl_cfg(self, self.config.player_ctrl_cfg)
end

function M:refresh_ability_availability()
  if not UIManagerInstance:is_top(self.guid) then
    return
  end
  local state = player_module:get_ability_availability_state()
  if state == false then
    self.config.player_ctrl_cfg = {
      ctrl_cfg = {
        move = true,
        camera = true,
        ability = false
      },
      ui_cfg = {
        player_ctrl = true,
        ability = false,
        tip = false
      }
    }
    if self.is_active then
      player_controller:apply_player_ctrl_cfg(self, self.config.player_ctrl_cfg)
    end
  else
    self.config.player_ctrl_cfg = {
      ctrl_cfg = {
        move = true,
        camera = true,
        ability = true
      },
      ui_cfg = {
        player_ctrl = true,
        ability = true,
        tip = true
      }
    }
    if self.is_active then
      player_controller:apply_player_ctrl_cfg(self, self.config.player_ctrl_cfg)
    end
  end
end

function M:get_panel(type)
  return nil
end

local function show_exit_material_star_page()
  local data = {}
  if star_explore_module:is_have_npc_reward_event() then
    data = {
      content = UIUtil.get_text_by_id("StarSettlement_Island_Tips", star_explore_module:get_encounter_npc_name()),
      icon = star_explore_module:get_encounter_npc_head(),
      yes_callback = function()
        star_explore_module:open_material_star_explore_page()
      end
    }
    UIManagerInstance:open("UI/CommonUI/CommonIconConfirmDialog", data)
  else
    star_explore_module:open_material_star_explore_page()
  end
end

function M:_on_require_leave_island()
  if CsStarSeaUtil.IsCurrentSceneMaterialStar() then
    CsCoroutineManagerUtil.Invoke(0.5, function()
      quick_plant_module:exit_tps_mode()
      quick_plant_module:close_quick_plant_page()
      show_exit_material_star_page()
    end)
  end
end

return M
