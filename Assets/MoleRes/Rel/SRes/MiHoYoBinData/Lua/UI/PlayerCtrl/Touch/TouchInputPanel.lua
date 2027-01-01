local M = G.Class("TouchInputPanel", G.PlayerControlInputPanelBase)
local base = G.PlayerControlInputPanelBase
local common_cls = "UI/PlayerCtrl/Base/PlayerControlInputElementBase"
local fish_cast_cls = "UI/PlayerCtrl/Common/TouchFishCastTip"

local function _is_tool_wheel_panel_showing(panel)
  return panel and panel.is_showing and panel:is_showing()
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PlayerCtrl/TouchInput"
  self._show_pick = false
  self._show_interact = false
  self._is_tool_bar_showing = false
end

function M:on_create()
  base.on_create(self)
  self.parent_trans = self.trans.parent
  self._load_value_info_panel = self:add_panel_async("UI/LoadValue/LoadValueInfoPanel", {auto_hide = true}, self._trans_load_value_root)
end

function M:on_enable()
  base.on_enable(self)
  self._show_hide_state:SetState(0)
  self:_sync_tool_wheel_showing_state("on_enable")
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnEnterQuickFarmingMode, pack(self, M.refresh_quick_farming_icon))
  self:add_evt_listener(EventID.OnExitQuickFarmingMode, pack(self, M.refresh_quick_farming_icon))
  self:add_evt_listener(EventID.Performance.OnRollerBrushEnterTPS, pack(self, M._on_roller_brush_enter_tps))
  self:add_evt_listener(EventID.Performance.OnRollerBrushExitTPS, pack(self, M._on_roller_brush_exit_tps))
  self:add_evt_listener(EventID.LuaOnPlayerEquipRsp, function()
    self:refresh_quick_farming_icon()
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
  self._legacy_elements = {}
  self.fish_cast = self:add_panel(fish_cast_cls, self._fish_cast_obj)
  self.fish_cast.ctrl_mode_item_type = PlayerCtrlUIItem.FishCast
  table.insert(self._legacy_elements, self.fish_cast)
  self._fish_cast_normal = self:add_panel(common_cls, self._obj_fish_cast_normal)
  self._fish_cast_normal.ctrl_mode_item_type = PlayerCtrlUIItem.FishCastChild
  table.insert(self._legacy_elements, self._fish_cast_normal)
  self._fish_frame = self:add_panel(common_cls, self._obj_fish_frame)
  self._fish_frame.ctrl_mode_item_type = PlayerCtrlUIItem.FishJayStick
  table.insert(self._legacy_elements, self._fish_frame)
  if not is_null(self._snow_ball_obj) then
    UIUtil.set_active(self._snow_ball_obj, false)
  end
  self:_refresh_legacy_active()
end

function M:_refresh_legacy_active()
  for _, element in ipairs(self._legacy_elements) do
    if element and element.ctrl_mode_item_type then
      local should_active = player_controller_module:is_ctrl_ui_item_active(element.ctrl_mode_item_type)
      element.ui_ctrl_mode_active = should_active
      if element.is_active ~= should_active then
        element:set_active(should_active)
      end
    end
  end
end

function M:refresh_ui_ctrl_mode()
  base.refresh_ui_ctrl_mode(self)
  self:_refresh_legacy_active()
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
end

function M:_on_roller_brush_enter_tps()
  self._in_roller_brush_tps = true
  local farming_mode_switch = self:get_element(PlayerCtrlUIItem.SwitchPlantMode)
  if farming_mode_switch and farming_mode_switch.set_switch_state then
    farming_mode_switch:set_switch_state(2)
  end
end

function M:_on_roller_brush_exit_tps()
  self._in_roller_brush_tps = false
  local farming_mode_switch = self:get_element(PlayerCtrlUIItem.SwitchPlantMode)
  if farming_mode_switch and farming_mode_switch.set_switch_state then
    farming_mode_switch:set_switch_state(0)
  end
end

function M:set_touch_parent_by_mask_active(parent, active)
  if active then
    self.trans:SetParent(parent)
    self:set_last_sibling()
  else
    self.trans:SetParent(self.parent_trans)
    self:set_last_sibling()
  end
end

function M:_sync_tool_wheel_showing_state(reason)
  local is_showing = false
  local source = "none"
  if UIManagerInstance then
    local main_page = UIManagerInstance:is_show_by_guid(UIManagerInstance.main_page_guid)
    if main_page and main_page.get_panel then
      local tool_wheel_panel = main_page:get_panel(MainPanelType.ToolBar)
      if _is_tool_wheel_panel_showing(tool_wheel_panel) then
        is_showing = true
        source = "MainPage.ToolBar"
      end
    end
    if not is_showing then
      local quick_plant_page = UIManagerInstance:is_show_by_guid(UIManagerInstance.quick_plant_page_guid)
      if quick_plant_page and _is_tool_wheel_panel_showing(quick_plant_page._tool_bar_panel) then
        is_showing = true
        source = "QuickPlant.ToolBar"
      end
    end
  end
  if self._is_tool_bar_showing ~= is_showing then
    self._is_tool_bar_showing = is_showing
  end
end

function M:inner_refresh()
  if self._need_refresh then
    self._need_refresh = false
    self:_sync_tool_wheel_showing_state("inner_refresh")
    local ui_cfg = self:get_extra_data()
    if ui_cfg == nil then
      UIUtil.set_active(self._bottom_right_btns, false)
      UIUtil.set_active(self._interact_list_obj, false)
      UIUtil.set_active(self._joy_stick_obj, false)
      UIUtil.set_active(self._drag_area_obj, false)
      return
    end
    if not self._is_tool_bar_showing then
      UIUtil.set_active(self._bottom_right_btns, ui_cfg.ability ~= nil and ui_cfg.ability)
    end
    UIUtil.set_active(self._interact_list_obj, ui_cfg.ability ~= nil and ui_cfg.ability)
    UIUtil.set_active(self._joy_stick_obj, ui_cfg.player_ctrl)
    local show_drag_area = ui_cfg.camera_drag_area
    if show_drag_area == nil then
      show_drag_area = ui_cfg.player_ctrl
    end
    UIUtil.set_active(self._drag_area_obj, show_drag_area)
    self:refresh_all_element()
    self:refresh_quick_farming_icon()
    self:update_btn_state()
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self.is_active then
    self:update_btn_state()
  end
end

function M:update_btn_state()
end

function M:on_tool_wheel_panel_show()
  if self._is_tool_bar_showing then
    return
  end
  self._is_tool_bar_showing = true
  UIUtil.set_active(self._bottom_right_btns, false)
end

function M:on_tool_wheel_panel_hide()
  if not self._is_tool_bar_showing then
    return
  end
  self._is_tool_bar_showing = false
  UIUtil.set_active(self._bottom_right_btns, true)
end

return M
