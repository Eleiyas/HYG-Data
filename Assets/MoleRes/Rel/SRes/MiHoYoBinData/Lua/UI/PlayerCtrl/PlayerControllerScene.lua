local input_panel = {
  [ActionType.ControlModeType.TouchScreen] = "UI/PlayerCtrl/Touch/TouchInputPanel",
  [ActionType.ControlModeType.KeyboardWithMouse] = "UI/PlayerCtrl/KeyMouse/KeyMouseInputPanel",
  [ActionType.ControlModeType.Joypad] = "UI/PlayerCtrl/GamePad/JayStickInputPanel"
}
CamRotateValFrom = {
  Touch = 0,
  Mouse = 1,
  Joystick = 2
}
local M = G.Class("PlayerControllerScene", G.UIWindow)
local base = G.UIWindow
local tips_panel_cls_name = "UI/PlayerCtrl/PlayerControllerTipPanel"
local bubble_tips_panel_cls_name = "UI/PlayerCtrl/PlayerControllerBubbleTipPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PlayerCtrl/PlayerControllerScene"
  self.config.type = EUIType.Scene
end

function M:on_create()
  base.on_create(self)
  local ctrl_mode = player_controller_module:get_cur_ctrl_mode()
  if ctrl_mode and input_panel[ctrl_mode] then
    self.input_action_ui = self:add_panel_async(input_panel[ctrl_mode], self:get_extra_data(), self.trans)
    self.input_action_ui:change_state(EUIState.Show)
  end
  self.tips_panel = self:add_panel(tips_panel_cls_name, self._tips_panel)
  self.tips_panel:set_active(true)
  self.bubble_tips_panel = self:add_panel(bubble_tips_panel_cls_name, self._bubble_tip_panel)
end

function M:on_destroy()
  local ElementPool = require("UI/PlayerCtrl/Base/PlayerCtrlElementPool")
  if self.input_action_ui and self.input_action_ui.recycle_all_elements then
    self.input_action_ui:recycle_all_elements()
  end
  ElementPool:clear()
  base.on_destroy(self)
end

function M:reload_ctrl_ui()
  local ElementPool = require("UI/PlayerCtrl/Base/PlayerCtrlElementPool")
  if self.input_action_ui then
    if self.input_action_ui.recycle_all_elements then
      self.input_action_ui:recycle_all_elements()
    end
    self:remove_panel_async(self.input_action_ui)
    self.input_action_ui = nil
  end
  ElementPool:clear()
  local ctrl_mode = player_controller_module:get_cur_ctrl_mode()
  if ctrl_mode and input_panel[ctrl_mode] then
    self.input_action_ui = self:add_panel_async(input_panel[ctrl_mode], self:get_extra_data(), self.trans)
    self.input_action_ui:change_state(EUIState.Show)
    self.input_action_ui:set_extra_data(self.ui_cfg or self:get_extra_data())
  end
  if self.tips_panel and self.ui_cfg then
    self.tips_panel:set_active(self.ui_cfg.tip == true)
  end
  if self.bubble_tips_panel and self.ui_cfg then
    self.bubble_tips_panel:set_extra_data(self.ui_cfg)
    self.bubble_tips_panel:refresh()
  end
end

function M:on_enable()
  base.on_enable(self)
  self.ui_cfg = self:get_extra_data()
  if self.input_action_ui and not is_null(self.input_action_ui.game_obj) then
    local sm = self.input_action_ui._state_machine
    if sm and sm._state_machine_enable then
      local effective_state = sm._target_state or sm._cur_state
      if effective_state ~= EUIState.Show then
        self.input_action_ui:change_state(EUIState.Show, true)
      end
    end
    self.input_action_ui:set_extra_data(self.ui_cfg)
    self.input_action_ui:refresh_ui_ctrl_mode()
    self.input_action_ui:refresh()
  end
  if self.bubble_tips_panel then
    if self.bubble_tips_panel.is_active == false then
      self.bubble_tips_panel:set_active(true)
    end
    self.bubble_tips_panel:set_extra_data(self.ui_cfg)
  end
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if not_null(self.game_obj) and not player_controller.is_active then
      self:change_state(EUIState.Hide)
    end
  end)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.FeastFoodDetailStateChanged, function(state_data)
    if self.bubble_tips_panel then
      self.bubble_tips_panel:on_feast_food_detail_state_changed(state_data)
    end
  end)
  self:add_evt_listener(EventID.FeastFoodSelectionChanged, function()
    if self.bubble_tips_panel then
      self.bubble_tips_panel:on_feast_food_selection_changed()
    end
  end)
  self:add_evt_listener(EventID.LuaSetLoadingState, function(is_loading)
    if self.bubble_tips_panel then
      self.bubble_tips_panel:on_loading_state_changed(is_loading)
    end
  end)
end

function M:set_last_sibling()
  self.trans:SetAsLastSibling()
end

function M:_update_time_process_mask_ui(deltaTime)
  if self._is_show_time_process_mask and self._cur_process_mask_time < self._max_process_mask_time then
    self._cur_process_mask_time = self._cur_process_mask_time + deltaTime
    self._img_pickup_plan.fillAmount = self._cur_process_mask_time / self._max_process_mask_time
  end
end

function M:refresh()
  self.ui_cfg = self:get_extra_data()
  if self.input_action_ui then
    self.input_action_ui:set_extra_data(self.ui_cfg)
    self.input_action_ui:refresh()
  end
  if self.tips_panel then
    self.tips_panel:set_active(self.ui_cfg.tip == true)
  end
  if self.bubble_tips_panel then
    self.bubble_tips_panel:set_extra_data(self.ui_cfg)
    self.bubble_tips_panel:refresh()
  end
end

function M:refresh_ui_ctrl_mode()
  if self.input_action_ui and not is_null(self.input_action_ui.game_obj) then
    self.input_action_ui:refresh_ui_ctrl_mode()
  end
end

function M:set_touch_parent_by_mask_active(parent, active)
  if self.input_action_ui and self.input_action_ui.set_touch_parent_by_mask_active then
    self.input_action_ui:set_touch_parent_by_mask_active(parent, active)
  end
end

function M:update_shortcut_pressed_state(common_btns)
  if self.input_action_ui then
    self.input_action_ui:update_shortcut_pressed_state(common_btns)
  end
end

function M:on_tool_wheel_panel_show()
  if self.input_action_ui and self.input_action_ui.on_tool_wheel_panel_show then
    self.input_action_ui:on_tool_wheel_panel_show()
  end
end

function M:on_tool_wheel_panel_hide()
  if self.input_action_ui and self.input_action_ui.on_tool_wheel_panel_hide then
    self.input_action_ui:on_tool_wheel_panel_hide()
  end
end

function M:is_exist_multiple_interact_options()
  if self.input_action_ui and self.input_action_ui.is_exist_multiple_interact_options then
    return self.input_action_ui:is_exist_multiple_interact_options()
  end
  return false
end

return M
