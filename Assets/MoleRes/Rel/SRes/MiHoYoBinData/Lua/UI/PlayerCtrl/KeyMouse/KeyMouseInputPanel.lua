local M = G.Class("KeyMouseInputPanel", G.PlayerControlInputPanelBase)
local base = G.PlayerControlInputPanelBase

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PlayerCtrl/KeyMouseInput"
end

function M:on_create()
  base.on_create(self)
  self._load_value_info_panel = self:add_panel_async("UI/LoadValue/LoadValueInfoPanel", {auto_hide = true}, self._trans_load_value_root)
end

function M:on_enable()
  base.on_enable(self)
  self._show_hide_state:SetState(0)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnEnterQuickFarmingMode, pack(self, M.refresh_quick_farming_icon))
  self:add_evt_listener(EventID.OnExitQuickFarmingMode, pack(self, M.refresh_quick_farming_icon))
  self:add_evt_listener(EventID.Performance.OnRollerBrushEnterTPS, pack(self, M._on_roller_brush_enter_tps))
  self:add_evt_listener(EventID.Performance.OnRollerBrushExitTPS, pack(self, M._on_roller_brush_exit_tps))
  self:add_evt_listener(EventID.OnKiteGameFail, function()
    local kite = self:get_element(PlayerCtrlUIItem.KiteCtrl)
    if kite then
      kite:reset()
    end
  end)
  self:add_evt_listener(EventID.LuaOnPlayerEquipRsp, function()
    self:refresh_quick_farming_icon()
  end)
  self:add_evt_listener(EventID.LuaSetLoadingState, function(is_loading)
    if not is_loading and (CsStarSeaUtil.IsCurrentSceneMaterialStar() or CsStarSeaUtil.IsCurrentSceneStarSea()) then
      self:_refrsh_common_tps()
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.set_left_right_show_state, function(state)
    self._show_hide_state:SetState(state and 0 or 1)
  end)
end

function M:init_all_element()
  self:_init_slots()
  self:auto_load_elements()
  self:_preload_elements({
    PlayerCtrlUIItem.FishCast,
    PlayerCtrlUIItem.SwitchPlantMode,
    PlayerCtrlUIItem.TPSTip
  })
end

function M:refresh_quick_farming_icon()
  local farming_mode_switch = self:get_element(PlayerCtrlUIItem.SwitchPlantMode)
  if farming_mode_switch and farming_mode_switch.set_switch_state then
    if self._in_roller_brush_tps then
      farming_mode_switch:set_switch_state(2)
    elseif GameplayUtilities_Avatar.IsPlayerInTpsFarmMode() then
      farming_mode_switch:set_switch_state(2)
    elseif CsQuickFarmingModuleUtil.CanPlayerHoldingToolEnterQuickFarmingMode() then
      farming_mode_switch:set_switch_state(1)
    else
      farming_mode_switch:set_switch_state(0)
    end
  end
  local can_show_load_value = CsQuickFarmingModuleUtil.CanPlayerHoldingToolShowLoadValue()
  if self._load_value_info_panel then
    self._load_value_info_panel:change_state(can_show_load_value and EUIState.Show or EUIState.Hide)
  end
  self:_refrsh_common_tps()
end

function M:_on_roller_brush_enter_tps()
  self._in_roller_brush_tps = true
  local farming_mode_switch = self:get_element(PlayerCtrlUIItem.SwitchPlantMode)
  if farming_mode_switch and farming_mode_switch.set_switch_state then
    farming_mode_switch:set_switch_state(2)
  end
  self:_refrsh_common_tps()
end

function M:_on_roller_brush_exit_tps()
  self._in_roller_brush_tps = false
  local farming_mode_switch = self:get_element(PlayerCtrlUIItem.SwitchPlantMode)
  if farming_mode_switch and farming_mode_switch.set_switch_state then
    farming_mode_switch:set_switch_state(0)
  end
  self:_refrsh_common_tps()
end

function M:_refrsh_common_tps()
  local tps_tip = self:get_element(PlayerCtrlUIItem.TPSTip)
  if tps_tip then
    tps_tip:refrsh_common_tps()
  end
end

function M:inner_refresh()
  local ui_cfg = self:get_extra_data()
  if ui_cfg == nil or ui_cfg.ability == nil or ui_cfg.ability == false then
    UIUtil.set_active(self.game_obj, false)
    return
  end
  UIUtil.set_active(self.game_obj, true)
  self:refresh_all_element()
  self:refresh_quick_farming_icon()
  self:update_btn_state()
  self:_refrsh_common_tps()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self.is_active then
    self:update_btn_state()
  end
end

function M:update_btn_state()
end

function M:is_exist_multiple_interact_options()
  local inter_action_list = self:get_element(PlayerCtrlUIItem.Interact)
  return inter_action_list and inter_action_list.is_exist_multiple_interact_options and inter_action_list:is_exist_multiple_interact_options()
end

return M
