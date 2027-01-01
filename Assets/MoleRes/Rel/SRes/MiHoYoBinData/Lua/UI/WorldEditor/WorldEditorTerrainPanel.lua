local M = G.Class("WorldEditorTerrainPanel", G.UIPanel)
local base = G.UIPanel
local MAX_BRUSH_SIZE = 3
local MIN_BRUSH_SIZE = 1
local BRUSH_SIZE_CONST = 5
local OPERATE_NAME_TEXT_ID = {
  terrain = {
    brush = "WorldEditorPage_Name_22",
    eraser = "WorldEditorPage_Name_23"
  },
  road = {
    brush = "WorldEditor_RoadDecal_Brush",
    eraser = "WorldEditor_RoadDecal_Eraser"
  }
}

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._slider_brush_size.maxValue = MAX_BRUSH_SIZE
  self._slider_brush_size.value = 1
  self._is_mouse_active = nil
  self._cache_mode_setting = {
    [world_editor_module.edit_type.mountain] = self._toggle_brush,
    [world_editor_module.edit_type.river] = self._toggle_brush,
    [world_editor_module.edit_type.road] = self._toggle_brush
  }
end

function M:on_enable()
  base.on_enable(self)
  if self.holder.edit_type == world_editor_module.edit_type.mountain then
    self._ui_transition_brush:SetState(2)
  elseif self.holder.edit_type == world_editor_module.edit_type.river then
    self._ui_transition_brush:SetState(3)
  elseif self.holder.edit_type == world_editor_module.edit_type.road then
    self._ui_transition_brush:SetState(1)
  end
  self:refresh_mode_setting()
  UIUtil.set_text_by_id(self._txt_brush_size, "WorldEditor_BrushSize_Format", math.floor(self._slider_brush_size.value))
  self:_refresh_operate_name_texts()
  self._is_mouse_active = nil
end

function M:on_disable()
  base.on_disable(self)
  self:clear_world_editor_settings()
end

function M:_add_ui_listener()
  self:bind_callback(self._slider_brush_size, pack(self, self._on_slider_brush_size_change))
  self:bind_callback(self._toggle_cursor, pack(self, self._on_toggle_cursor_click))
  self:bind_callback(self._toggle_variant, pack(self, self._on_toggle_variant_click))
  self:bind_callback(self._toggle_brush, pack(self, self._on_toggle_brush_click))
  self:bind_callback(self._toggle_eraser, pack(self, self._on_toggle_eraser_click))
end

function M:bind_input_action()
  self:bind_input_and_fun(ActionType.Act.Alpha1, function()
    self:_select_operate_toggle(self._toggle_brush)
  end)
  self:bind_input_and_fun(ActionType.Act.Alpha2, function()
    self:_select_operate_toggle(self._toggle_eraser)
  end)
  self:bind_input_and_fun(ActionType.Act.Alpha3, function()
    self:_select_operate_toggle(self._toggle_variant)
  end)
  self:bind_input_and_fun(ActionType.Act.Alpha4, function()
    self:_select_operate_toggle(self._toggle_cursor)
  end)
  self:bind_input_and_fun(ActionType.Act.L1, M._on_gamepad_prev_operate)
  self:bind_input_and_fun(ActionType.Act.R1, M._on_gamepad_next_operate)
  self:bind_input_and_fun(ActionType.Act.WorldEditorExpandBrush, M._on_gamepad_brush_expand, ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.WorldEditorShrinkBrush, M._on_gamepad_brush_shrink, ActionType.EType.ButtonPressed)
end

local function is_landable(item)
  return item ~= nil and item.active and item.interactable
end

local function to_item(toggle)
  return {
    active = toggle.gameObject.activeInHierarchy,
    interactable = toggle.interactable
  }
end

local function is_toggle_selectable(toggle)
  return is_landable(to_item(toggle))
end

local function step_index(items, cur_index, dir)
  local landable = {}
  local cur_pos = 0
  for i = 1, #items do
    if is_landable(items[i]) then
      landable[#landable + 1] = i
      if i == cur_index then
        cur_pos = #landable
      end
    end
  end
  local count = #landable
  if count == 0 then
    return nil, 0
  end
  local target_pos
  if cur_pos == 0 then
    target_pos = 0 < dir and 1 or count
  else
    target_pos = cur_pos + dir
  end
  if target_pos < 1 or count < target_pos then
    return nil, count
  end
  return landable[target_pos], count
end

local function step_brush_value(cur, delta, min_v, max_v)
  local v = cur + delta
  if min_v > v then
    v = min_v
  end
  if max_v < v then
    v = max_v
  end
  return v
end

function M:_select_operate_toggle(toggle)
  if not is_toggle_selectable(toggle) then
    return false
  end
  UIUtil.set_toggle_ison(toggle, true)
  return true
end

function M:_get_operate_toggles()
  return {
    self._toggle_brush,
    self._toggle_eraser,
    self._toggle_variant,
    self._toggle_cursor
  }
end

function M:_step_operate_toggle(dir)
  local toggles = self:_get_operate_toggles()
  local items = {}
  local cur_index
  for i = 1, #toggles do
    items[i] = to_item(toggles[i])
    if toggles[i].isOn then
      cur_index = i
    end
  end
  local target_index, count = step_index(items, cur_index, dir)
  if count == 0 then
    return false
  end
  if target_index then
    UIUtil.set_toggle_ison(toggles[target_index], true)
  end
end

function M:_on_gamepad_next_operate()
  return self:_step_operate_toggle(1)
end

function M:_on_gamepad_prev_operate()
  return self:_step_operate_toggle(-1)
end

function M:_on_gamepad_brush_expand()
  return self:_step_brush_size(1)
end

function M:_on_gamepad_brush_shrink()
  return self:_step_brush_size(-1)
end

function M:_step_brush_size(delta)
  local slider = self._slider_brush_size
  if not slider.gameObject.activeInHierarchy then
    return
  end
  slider.value = step_brush_value(slider.value, delta, MIN_BRUSH_SIZE, MAX_BRUSH_SIZE)
end

function M:_on_slider_brush_size_change(value)
  UIUtil.set_text_by_id(self._txt_brush_size, "WorldEditor_Brush_Size", value)
  RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.brushShape = BrushShape.Square
  RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editRadiusPercent = (value - 1) / (BRUSH_SIZE_CONST - 1)
  if WType.RTPC.RTPC_Obj_IC_BrushSize then
    AudioManagerIns:set_rtpc(WType.RTPC.RTPC_Obj_IC_BrushSize, RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editRadiusPercent, 0)
  end
end

function M:_on_toggle_cursor_click(is_on)
  if is_on then
    self._cache_mode_setting[self.holder.edit_type] = self._toggle_cursor
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:SetEditTool(EditTool.None)
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.None
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:Disable()
    RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:Enable()
    self.holder:set_mobile_rotate_active(false)
    self.holder:set_load_value_active(true)
    UIUtil.set_active(self._slider_brush_size, false)
  else
    RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:Disable()
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:Enable()
    self.holder:set_mobile_rotate_active(true)
    self.holder:set_load_value_active(false)
    UIUtil.set_active(self._slider_brush_size, not self:_is_decal_mode())
  end
end

function M:_deselect_entity_if_needed()
  if RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl.IsAnyEntitySelected then
    RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:DeselectCurEntity()
  end
end

function M:_on_toggle_variant_click(is_on)
  if is_on then
    self:_deselect_entity_if_needed()
    self._cache_mode_setting[self.holder.edit_type] = self._toggle_variant
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:SetEditTool(EditTool.Brush)
    self:_refresh_edit_target()
    if self.holder.edit_type == world_editor_module.edit_type.mountain then
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.Tile
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.changeTileToNextVariation = true
    elseif self.holder.edit_type == world_editor_module.edit_type.river then
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.Tile
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.changeTileToNextVariation = true
    elseif self.holder.edit_type == world_editor_module.edit_type.road then
      local brush_mode = self.holder:get_cur_brush_mode()
      if brush_mode ~= 1 then
        RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.changeOverlayToNextVariation = true
      end
    end
    self:_on_slider_brush_size_change(1)
    UIUtil.set_active(self._slider_brush_size, false)
  else
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.changeTileToNextVariation = false
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.changeOverlayToNextVariation = false
    self:_on_slider_brush_size_change(self._slider_brush_size.value)
    UIUtil.set_active(self._slider_brush_size, not self:_is_decal_mode())
  end
end

function M:_on_toggle_brush_click(is_on)
  if is_on then
    self:_deselect_entity_if_needed()
    self._cache_mode_setting[self.holder.edit_type] = self._toggle_brush
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:SetEditTool(EditTool.Brush)
    self:_refresh_edit_target()
    if self.holder.edit_type == world_editor_module.edit_type.mountain then
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.elevationOffset = 1
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.tileCornerElevationHandleMode = TileCornerElevationHandleMode.RelativeToStartTileCorner
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.converseElevationOperationHandleMode = ConverseElevationOperationHandleMode.Ignore
    elseif self.holder.edit_type == world_editor_module.edit_type.river then
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.elevationOffset = 0
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.tileCornerElevationHandleMode = TileCornerElevationHandleMode.RelativeToStartTileCorner
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.converseElevationOperationHandleMode = ConverseElevationOperationHandleMode.Ignore
    elseif self.holder.edit_type == world_editor_module.edit_type.road then
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.elevationOffset = 0
      local brush_mode = self.holder:get_cur_brush_mode()
      if brush_mode == 1 then
        RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.targetDecalDirection = self.holder:get_select_decal_direction()
      end
    end
    UIUtil.set_active(self._slider_brush_size, not self:_is_decal_mode())
  end
end

function M:_on_toggle_eraser_click(is_on)
  if is_on then
    self:_deselect_entity_if_needed()
    self._cache_mode_setting[self.holder.edit_type] = self._toggle_eraser
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:SetEditTool(EditTool.Brush)
    UIUtil.set_active(self._slider_brush_size, not self:_is_decal_mode())
    if self.holder.edit_type == world_editor_module.edit_type.mountain then
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.TileCorner
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.elevationOffset = -1
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.targetTileCornerType = TerrainTileCornerType.Land
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.tileCornerElevationHandleMode = TileCornerElevationHandleMode.RelativeToStartTileCorner
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.converseElevationOperationHandleMode = ConverseElevationOperationHandleMode.Ignore
    elseif self.holder.edit_type == world_editor_module.edit_type.river then
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.TileCorner
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.elevationOffset = 0
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.targetTileCornerType = TerrainTileCornerType.Land
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.tileCornerElevationHandleMode = TileCornerElevationHandleMode.RelativeToStartTileCorner
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.converseElevationOperationHandleMode = ConverseElevationOperationHandleMode.Ignore
    elseif self.holder.edit_type == world_editor_module.edit_type.road then
      local brush_mode = self.holder:get_cur_brush_mode()
      if brush_mode == 1 then
        RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.Decal
        RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.elevationOffset = 0
        RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.targetDecalId = 0
      else
        RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.Overlay
        RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.elevationOffset = 0
        RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.targetOverlayId = 0
      end
    end
  end
end

function M:_refresh_edit_target()
  if self.holder.edit_type == world_editor_module.edit_type.mountain then
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.TileCorner
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.targetTileCornerType = TerrainTileCornerType.Land
  elseif self.holder.edit_type == world_editor_module.edit_type.river then
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.TileCorner
    RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.targetTileCornerType = TerrainTileCornerType.River
  elseif self.holder.edit_type == world_editor_module.edit_type.road then
    local brush_mode = self.holder:get_cur_brush_mode()
    if brush_mode == 1 then
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.Decal
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.targetDecalId = self.holder:get_select_decal_id()
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.targetDecalDirection = self.holder:get_select_decal_direction()
    else
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.Overlay
      RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.targetOverlayId = self.holder:get_select_road_id()
    end
  end
end

function M:refresh_world_editor_settings()
  self:_refresh_variant_toggle_visibility()
  self:_refresh_operate_name_texts()
  self:_on_toggle_cursor_click(self._toggle_cursor.isOn)
  self:_on_toggle_variant_click(self._toggle_variant.isOn)
  self:_on_toggle_brush_click(self._toggle_brush.isOn)
  self:_on_toggle_eraser_click(self._toggle_eraser.isOn)
end

function M:_refresh_operate_name_texts()
  local text_ids = self.holder.edit_type == world_editor_module.edit_type.road and OPERATE_NAME_TEXT_ID.road or OPERATE_NAME_TEXT_ID.terrain
  UIUtil.set_text_by_id(self._txt_brush_name, text_ids.brush)
  UIUtil.set_text_by_id(self._txt_eraser_name, text_ids.eraser)
end

function M:_refresh_variant_toggle_visibility()
  local hide = self:_is_decal_mode()
  if hide and self._toggle_variant.isOn then
    UIUtil.set_toggle_ison(self._toggle_brush, true)
  end
  UIUtil.set_active(self._toggle_variant, not hide)
end

function M:clear_world_editor_settings()
  if not RuntimeWorldEditor.Current then
    return
  end
  RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl:SetEditTool(EditTool.None)
  RuntimeWorldEditor.Current.tileGridEditHandler.editCtrl.editTarget = TGridEditTarget.None
end

function M:reset_mode_setting()
  self._cache_mode_setting = {
    [world_editor_module.edit_type.mountain] = self._toggle_brush,
    [world_editor_module.edit_type.river] = self._toggle_brush,
    [world_editor_module.edit_type.road] = self._toggle_brush
  }
end

function M:_is_decal_mode()
  return self.holder.edit_type == world_editor_module.edit_type.road and self.holder:get_cur_brush_mode() == 1
end

function M:is_brush_active()
  return self._toggle_brush.isOn
end

function M:refresh_mode_setting()
  UIUtil.set_toggle_ison(self._toggle_brush, true)
  self._ui_transition_brush:SetSelect(true)
end

return M
