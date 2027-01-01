local M = G.Class("BuildingAreaSelectPage", G.UIWindow)
local base = G.UIWindow
local panel_class_name = "UI/BuildingAreaSelectPage"
local cam_fov = 20
local CheckResult = CS.miHoYo.HYG.Entities.AreaSelectToolBase.CheckResult
local OccupyingItemCheckResult = {
  None = 0,
  RecycleItemToBackpack = 1,
  RecycleItemToWarehouse = 2,
  NoStorageCapacity = 3,
  ClearItem = 4,
  IllegalItem = 5,
  RecycleAndClearItem = 6
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/SiteSelectionPage"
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
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_ok, pack(self, M._on_click_ok))
  self:bind_callback(self._btn_cancel, pack(self, M._on_click_cancel))
  self:bind_callback(self._btn_turn_right, pack(self, M._handle_turn_left))
  self:bind_callback(self._btn_turn_left, pack(self, M._handle_turn_right))
  self:bind_callback(self._btn_preview, pack(self, M._on_btn_preview_clicked))
  self:bind_callback(self._btn_ok_preview, pack(self, M._on_click_ok))
  self:bind_callback(self._btn_cancel_preview, pack(self, M._on_btn_cancel_preview_clicked))
  self:bind_callback(self._tog_blueprint_preview, pack(self, M._on_tog_blueprint_preview_clicked))
  self._load_value_info_panel = self:add_panel_async("UI/LoadValue/LoadValueInfoPanel", nil, self._trans_load_value_root)
  self._habitat_item_cls = self:add_panel(blueprint_habitat_module.habitat_tracking_item_cls, self._trans_habitat_item)
  self._habitat_item_cls:set_open_info_page_call_back(function()
    self:_on_click_cancel()
    UIManagerInstance:close_all_stack_window_without_main_page()
    CsGameplayUtilitiesCameraUtil.PopState("UIBackpack")
  end)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnAreaSelectCheckResultChanged, pack(self, M.on_check_result_changed))
  self:add_evt_listener(EventID.LuaCloseAreaSelectTool, pack(self, M.close_self))
  self:add_evt_listener(EventID.LuaBuildingStartFailed, pack(self, M._on_building_start_failed))
  self:add_evt_listener(EventID.LuaRefreshBlueprintFloatingUI, pack(self, M._refresh_blueprint_floating_ui))
end

function M:on_check_result_changed(check_result)
  self._last_check_result = check_result
  if CsGameplayUtilitiesBuildingUtil.IsRoomBuilding() then
    UIUtil.set_active(self._trans_tips_error, false)
    self._btn_ok.interactable = true
    self._btn_preview.interactable = check_result == CheckResult.Succeed or self._force_show_btn
  else
    self._btn_ok.interactable = true
    self._btn_preview.interactable = true
    self._last_check_result = CheckResult.Succeed
    UIUtil.set_active(self._trans_tips_error, false)
  end
end

function M:_set_short_cut(obj, action_type)
  local short_cut = G.New(require("UI/PlayerCtrl/KeyMouseAndGamepadCom/ShortCut"))
  short_cut:init(obj, self:get_load_proxy())
  local cfg = player_controller:get_short_cut_cfg(action_type)
  short_cut:set_short_cut(cfg)
end

function M:_on_click_ok()
  local check_result = CsGameplayUtilitiesBuildingUtil.CheckBuildingResult()
  local is_house = CsGameplayUtilitiesBuildingUtil.IsRoomBuilding()
  
  local function select_tip(fur_id, house_id)
    if is_house and house_id then
      return UIUtil.get_text_by_id(house_id)
    end
    return UIUtil.get_text_by_id(fur_id)
  end
  
  if check_result ~= CheckResult.Succeed then
    if check_result == CheckResult.NoPlane then
      EventCenter.Broadcast(EventID.LuaShowTips, select_tip("FurnitureAreaSelect_NoPlane", nil))
    elseif check_result == CheckResult.Occupied then
      EventCenter.Broadcast(EventID.LuaShowTips, select_tip("FurnitureAreaSelect_Occupied", "AreaSelect_Occupied"))
    elseif check_result == CheckResult.OtherPlayerInArea then
      EventCenter.Broadcast(EventID.LuaShowTips, select_tip("FurnitureAreaSelect_Avatar", "AreaSelect_OtherPlayerInArea"))
    elseif check_result == CheckResult.ZoneForbidden then
      EventCenter.Broadcast(EventID.LuaShowTips, select_tip("FurnitureAreaSelect_Zone", "AreaSelect_ZoneForbidden"))
    elseif check_result == CheckResult.OutOfBorder then
      EventCenter.Broadcast(EventID.LuaShowTips, select_tip("FurnitureAreaSelect_OutOfBorder", "AreaSelect_OutOfBorder"))
    elseif check_result == CheckResult.Overload then
      EventCenter.Broadcast(EventID.LuaShowTips, select_tip("FurnitureAreaSelect_OverLoad", nil))
    elseif check_result == CheckResult.PlayerEnteredNonBuildableZone then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("no_place_area"))
    elseif check_result == CheckResult.TerrainCheckFailed or check_result == CheckResult.TerrainHeightInconsistent then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("AreaSelect_TerrainCheckFailed"))
    elseif check_result == CheckResult.FrontDoorTerrainInvalid then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("AreaSelect_FrontDoorTerrainInvalid"))
    elseif check_result == CheckResult.TooCloseToInfrastructure then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("AreaSelect_TooCloseToInfrastructure"))
    elseif check_result == CheckResult.TooCloseToSquare then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("AreaSelect_TooCloseToSquare"))
    elseif check_result == CheckResult.ExtraRuleCheckFailed then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("AreaSelect_ExtraRuleCheckFailed"))
    elseif check_result == CheckResult.InvalidSeaStationPos then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Station_Place_Tips1"))
    elseif check_result == CheckResult.HabitatSiteSelectionNoFreshWater then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Habitat_SiteSelectionFail_NoWater"))
    elseif check_result == CheckResult.HabitatSiteSelectionNeedFreshWater then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Habitat_SiteSelectionFail_NeedWater"))
    elseif check_result == CheckResult.HabitatSiteSelectionNeedFreshWaterEdge then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Habitat_SiteSelectionFail_NeedWaterSpecial"))
    elseif check_result == CheckResult.HabitatSiteSelectionNeedFallWater then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Habitat_SiteSelectionFail_NeedWaterfall"))
    elseif check_result == CheckResult.HabitatSiteSelectionAllBeach then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Habitat_SiteSelectionFail_AllSand"))
    elseif check_result == CheckResult.HabitatSiteSelectionCommon then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Habitat_SiteSelectionFail_Common"))
    elseif check_result == CheckResult.InvalidExpansionBoardPos then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("AreaSelect_ExtraRuleCheckFailed"))
    end
    return
  end
  local result = CsGameplayUtilitiesBuildingUtil.CheckChosenAreaItems()
  
  local function process_and_close()
    CsGameplayUtilitiesMoveUtil.LuaRemoveMoveBlockTag()
    CsGameplayUtilitiesBuildingUtil.BuildingCommit()
    if not CsGameplayUtilitiesBuildingUtil.CanContinueBuilding() then
      CsGameplayUtilitiesBuildingUtil.StopBuildingTask()
      self:_on_click_cancel()
    end
  end
  
  local function cancel_popup()
    CsGameplayUtilitiesMoveUtil.LuaRemoveMoveBlockTag()
  end
  
  local function show_confirm_dialog(text_id)
    CsGameplayUtilitiesMoveUtil.LuaAddMoveBlockTag()
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id(text_id), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"))
    popup:set_callbacks(process_and_close, cancel_popup, cancel_popup)
    popup:show()
  end
  
  local actions = {
    [OccupyingItemCheckResult.None] = process_and_close,
    [OccupyingItemCheckResult.RecycleItemToBackpack] = function()
      show_confirm_dialog("AreaSelect_RecycleToBackpack")
    end,
    [OccupyingItemCheckResult.RecycleItemToWarehouse] = function()
      show_confirm_dialog("AreaSelect_RecycleToWarehouse")
    end,
    [OccupyingItemCheckResult.NoStorageCapacity] = function()
      UIUtil.show_tips_by_text_id("AreaSelect_NoStorageCapacity")
    end,
    [OccupyingItemCheckResult.ClearItem] = function()
      show_confirm_dialog("AreaSelect_ClearItems")
    end,
    [OccupyingItemCheckResult.IllegalItem] = function()
      UIUtil.show_tips_by_text_id("AreaSelect_Occupied")
    end,
    [OccupyingItemCheckResult.RecycleAndClearItem] = function()
      show_confirm_dialog("AreaSelect_RecycleAndClearItems")
    end
  }
  local action = actions[result]
  if action then
    action()
  else
    Logger.LogError("Unknown OccupyingItemCheckResult: " .. tostring(result))
  end
end

function M:_on_btn_preview_clicked()
  CsGameplayUtilitiesBuildingUtil.EnterPreviewMode()
  if CsGameplayUtilitiesBuildingUtil.InPreviewMode() then
    self._state_change_group_mode:SetState(1)
  end
end

function M:_on_btn_cancel_preview_clicked()
  CsGameplayUtilitiesBuildingUtil.ExitPreviewMode()
  self._state_change_group_mode:SetState(0)
end

function M:_on_tog_blueprint_preview_clicked(is_on)
  CsBlueprintModuleUtil.ShowHideBlueprintPreview(CsBlueprintModuleUtil.GetFloatingBlueprintGUID(), is_on)
end

function M:_on_click_cancel()
  CsGameplayUtilitiesBuildingUtil.StopBuildingTask()
  self:close_self()
end

function M:_on_building_start_failed()
  lua_event_module:send_event(lua_event_module.event_type.hide_packet_page, nil)
  self:close_self()
end

function M:on_disable()
  if not self._hide_by_stack then
    CsGameplayUtilitiesBuildingUtil.StopBuildingTask()
  end
  base.on_disable(self)
  if self._blueprint_floating_ui then
    self._blueprint_floating_ui:change_state(EUIState.Hide)
  end
  if self._load_value_info_panel then
    self._load_value_info_panel:change_state(EUIState.Hide)
  end
end

function M:on_destroy()
  CsGameplayUtilitiesBuildingUtil.StopBuildingTask()
  base.on_destroy(self)
end

function M:handle_back(action)
  action.handled = true
  if CsGameplayUtilitiesBuildingUtil.InPreviewMode() then
    self:_on_btn_cancel_preview_clicked()
  else
    self:_on_click_cancel()
  end
end

function M:update_ui_visibility()
  local show_turn = false
  show_turn = CsGameplayUtilitiesBuildingUtil.ShowTurnUI()
  if self._item ~= nil and self._item.ConFigID == 20007 then
    show_turn = false
  end
  local show_preview = CsGameplayUtilitiesBuildingUtil.ShowPreviewUI()
  self._force_show_btn = CsGameplayUtilitiesBuildingUtil.ForceShowBtn()
  if not is_null(self._trans_rotation_panel) then
    UIUtil.set_active(self._trans_rotation_panel, show_turn)
  end
  if not is_null(self._btn_preview) then
    UIUtil.set_active(self._btn_preview.gameObject, show_preview)
  end
end

function M:on_enable()
  base.on_enable(self)
  self._item = self._extra_data.item
  if self._item and not self._show_by_stack then
    CsGameplayUtilitiesBuildingUtil.TryCreateRoomBuildingTask(self._item)
  end
  UIUtil.set_active(self._trans_tips_error, false)
  self._btn_ok.interactable = true
  self._btn_preview.interactable = true
  self._state_change_group_mode:SetState(0)
  self:_refresh_blueprint_floating_ui()
  if self._load_value_info_panel and level_module:cur_level_is_main() then
    self._load_value_info_panel:change_state(EUIState.Show)
  end
  self._habitat_item_cls:refresh()
  if self._last_check_result ~= nil then
    self:on_check_result_changed(self._last_check_result)
  end
end

function M:set_active(active)
  base.set_active(self, active)
end

function M:update(deltaTime)
  self:update_ui_visibility()
  if self.is_active == false then
    return
  end
  base.update(self, deltaTime)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.ButtonEast, M._handle_exit)
  self:bind_input_and_fun(ActionType.Act.ButtonSouth, M._handle_ok)
  self:bind_input_and_fun(ActionType.Act.InterAction, M._handle_ok)
  self:bind_input_and_fun(ActionType.Act.Back, M.handle_back)
  self:bind_input_and_fun(ActionType.Act.PutAwayTools, M.handle_back)
  self:bind_input_and_btn(ActionType.Act.Q, self._btn_turn_left)
  self:bind_input_and_btn(ActionType.Act.E, self._btn_turn_right)
  self:bind_input_and_fun(ActionType.Act.Tab, M._on_act_tab)
end

function M:_handle_ok(action)
  self:_on_click_ok()
end

function M:_handle_turn_left()
  CsGameplayUtilitiesBuildingUtil.BuildingTurnLeft()
end

function M:_handle_turn_right()
  CsGameplayUtilitiesBuildingUtil.BuildingTurnRight()
end

function M:_on_act_tab()
  self._tog_blueprint_preview.isOn = not self._tog_blueprint_preview.isOn
end

function M:_refresh_blueprint_floating_ui()
  local blueprint_guid = CsBlueprintModuleUtil.GetFloatingBlueprintGUID()
  UIUtil.set_active(self._trans_blueprint_preview, 0 < blueprint_guid)
  if 0 < blueprint_guid then
    if self._blueprint_floating_ui then
      self._blueprint_floating_ui:change_state(EUIState.Show)
    else
      self._blueprint_floating_ui = self:add_panel_async("UI/Blueprint/BlueprintHUDPanel", nil, self.trans, nil)
    end
    local success, blueprint_data = CsBlueprintModuleUtil.SceneBlueprintMap:TryGetValue(blueprint_guid)
    if success and blueprint_data then
      self._tog_blueprint_preview.isOnValue = blueprint_data.BasicData.IsShowPreview
    end
  elseif self._blueprint_floating_ui then
    self._blueprint_floating_ui:change_state(EUIState.Hide)
  end
end

return M
