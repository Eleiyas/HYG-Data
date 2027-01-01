local M = G.Class("WorldEditorSingleEntityPanel", G.UIPanel)
local base = G.UIPanel
local LOCATE_FOCUS_DURATION = 0.4
local HINT_FOLLOW_OFFSET_X = 90
local HINT_FOLLOW_OFFSET_Y = -120
local HINT_FOLLOW_SCREEN_PADDING = 20

function M:init()
  base.init(self)
  self._is_hide_close_listener = false
end

function M:on_create()
  base.on_create(self)
  self._locating = false
  self._hover_data = nil
  self:_init_hint_follow()
  self:_add_ui_listener()
  self:refresh_view()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.WorldEdit.LuaUI.SelectSingleEntity, pack(self, M._on_select_single_entity))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.HoverSingleEntity, pack(self, M._on_hover_single_entity))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.UnhoverSingleEntity, pack(self, M._on_unhover_single_entity))
end

function M:_on_select_single_entity()
  if self:_is_hover_only_state() then
    return
  end
  self:_refresh_action_availability()
  self:_refresh_hint_follow()
end

function M:_can_switch_to_hover()
  local is_in_closing_anim = false
  local is_in_multiselect_mode = true
  if self.holder and self.holder._is_single_closing then
    is_in_closing_anim = true
  end
  if self.holder and not self.holder:_is_multi_select_mode() then
    is_in_multiselect_mode = false
  end
  return InputManagerIns:is_joystick() and (is_in_closing_anim or self._extra_data == nil) and not is_in_multiselect_mode
end

function M:_is_hover_only_state()
  return self:_can_switch_to_hover() and self._hover_data ~= nil
end

function M:_on_hover_single_entity(entity)
  if not self:_can_switch_to_hover() then
    return
  end
  self._hover_data = entity
  self:refresh_view()
end

function M:_on_unhover_single_entity()
  if self._hover_data == nil then
    return
  end
  self._hover_data = nil
  self:refresh_view()
end

function M:is_entity_selected()
  return self._extra_data ~= nil
end

function M:_is_multi_mode()
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  return editCtrl.IsInMultiSelectMode and editCtrl.MultiSelectedCount > 0
end

function M:_is_object_adjust_state()
  if not InputManagerIns:is_joystick() then
    return false
  end
  if is_null(RuntimeWorldEditor.Current) then
    return false
  end
  local edit_handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  if is_null(edit_handler) or edit_handler.editCtrl == nil then
    return false
  end
  if self:_is_multi_mode() then
    return false
  end
  return edit_handler.editCtrl.IsHoldSessionActive
end

function M:_can_locate()
  if self._locating then
    return false
  end
  if self:_is_multi_mode() then
    return false
  end
  if InputManagerIns:is_joystick() then
    if not self:_is_object_adjust_state() then
      return false
    end
    return self:_get_current_object_world_pos() ~= nil
  end
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  return editCtrl.IsAnyEntitySelected and not editCtrl.IsDraging and not editCtrl.IsHolding
end

function M:_can_open_object_info()
  local data = self._extra_data
  if data == nil or data.source == "multi_select" then
    return false
  end
  if data.source == world_editor_module.edit_entity_source.scene or data.source == world_editor_module.edit_entity_source.limbo then
    return data.entityData ~= nil and item_module:has_cfg_by_id(data.entityData.ConfigId)
  elseif data.source == world_editor_module.edit_entity_source.inventory then
    return data.itemData ~= nil and data.itemData.cfg ~= nil
  end
  return false
end

function M:late_update(deltaTime)
  if base.late_update then
    base.late_update(self, deltaTime)
  end
  if self:_is_hover_only_state() then
    self:_refresh_hint_follow()
    self:_refresh_hover_only_view(true)
    return
  end
  self:_refresh_hover_only_view(false)
  if self._hover_data ~= nil then
    self._hover_data = nil
    if self._extra_data == nil then
      self:refresh_view()
    end
  end
  self:_refresh_action_availability()
  self:_refresh_hint_follow()
end

function M:_refresh_hover_only_view(is_hover)
  local is_hovered_ui_visable = is_hover
  local is_selected_ui_visable = not is_hover
  if self._canvas_group_left and is_hover then
    self._canvas_group_left.alpha = 1
  end
  UIUtil.set_active(self._trans_name_furniture, is_selected_ui_visable)
  UIUtil.set_active(self._btn_info, is_selected_ui_visable)
  UIUtil.set_active(self._trans_locate_tip, is_selected_ui_visable)
  UIUtil.set_active(self._btn_rotate, is_selected_ui_visable)
  UIUtil.set_active(self._trans_rotate_tip, is_selected_ui_visable)
  UIUtil.set_active(self._btn_cancel, is_selected_ui_visable)
  UIUtil.set_active(self._trans_cancel_tip, is_selected_ui_visable)
  UIUtil.set_active(self._btn_withdraw, is_selected_ui_visable)
  UIUtil.set_active(self._trans_withdraw_tip, is_selected_ui_visable)
  UIUtil.set_active(self._btn_interact, is_selected_ui_visable)
  UIUtil.set_active(self._trans_interact_tip, is_selected_ui_visable)
  UIUtil.set_active(self._btn_locate, is_selected_ui_visable)
  UIUtil.set_active(self._trans_hovered_tip, is_hovered_ui_visable)
end

function M:_refresh_action_availability()
  if not RuntimeWorldEditor.Current then
    return
  end
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  local is_joystick_control = InputManagerIns:is_joystick()
  if self:_is_multi_mode() then
    local is_holding = editCtrl.IsMultiHolding
    local can_rotate = editCtrl:CanRotateMultiSelection()
    local can_cancel = is_holding and editCtrl:CanRevertMultiHold() or editCtrl.MultiSelectedCount > 0
    local can_withdraw = editCtrl:CanRetrieveMultiSelection()
    local can_confirm = is_holding and editCtrl:CanApplyMultiHold()
    self._btn_rotate.interactable = can_rotate
    UIUtil.set_active(self._trans_rotate_tip, can_rotate)
    self._btn_cancel.interactable = can_cancel
    UIUtil.set_active(self._trans_cancel_tip, can_cancel)
    self._btn_withdraw.interactable = can_withdraw
    UIUtil.set_active(self._trans_withdraw_tip, can_withdraw)
    self._btn_confirm.interactable = can_confirm
    if self._btn_locate then
      self._btn_locate.interactable = false
      UIUtil.set_active(self._trans_locate_tip, false)
    end
    UIUtil.set_active(self._btn_interact, false)
    UIUtil.set_active(self._trans_interact_tip, false)
  else
    local is_draging = editCtrl.IsDraging
    local can_rotate = editCtrl:CanRotateCurHold() or editCtrl:CanRotateCurSelect()
    local can_cancel = (is_joystick_control or not is_draging) and (editCtrl:CanRevertHold() or editCtrl.IsAnyEntitySelected)
    local can_withdraw = editCtrl:CanRetrieveHold() or editCtrl:CanRetrieveCurSelect()
    local can_confirm = not is_draging and (editCtrl:CanApplyHold() or editCtrl.IsAnyEntitySelected)
    self._btn_rotate.interactable = can_rotate
    UIUtil.set_active(self._trans_rotate_tip, can_rotate)
    self._btn_cancel.interactable = can_cancel
    UIUtil.set_active(self._trans_cancel_tip, can_cancel)
    self._btn_withdraw.interactable = can_withdraw
    UIUtil.set_active(self._trans_withdraw_tip, can_withdraw)
    self._btn_confirm.interactable = can_confirm
    if self._btn_locate then
      local can_locate = self:_can_locate()
      self._btn_locate.interactable = can_locate
      UIUtil.set_active(self._trans_locate_tip, can_locate)
    end
    local can_interact = editCtrl:CanShowInteractionButton()
    if is_joystick_control and not self:_is_object_adjust_state() then
      can_interact = false
    end
    UIUtil.set_active(self._btn_interact, can_interact)
    UIUtil.set_active(self._trans_interact_tip, can_interact)
    if can_interact then
      local interact_text = editCtrl:GetCurrentInteractionButtonText()
      UIUtil.set_text(self._txt_interact, interact_text)
      UIUtil.set_text(self._txt_interact2, interact_text)
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  self._locating = false
  self._hover_data = nil
  self:_reset_hint_follow()
end

function M:_init_hint_follow()
  if is_null(self.trans) then
    return
  end
  self._hint_follow_inited = true
  self._trans_panel_root = UIUtil.find_rect_trans(self.trans)
  self._hint_follow_applied = false
  self._hint_default_valid = false
  if self._trans_hint_root ~= nil then
    local min = self._trans_hint_root.offsetMin
    local max = self._trans_hint_root.offsetMax
    self._hint_default_min_x = min.x
    self._hint_default_min_y = min.y
    self._hint_default_max_x = max.x
    self._hint_default_max_y = max.y
    self._hint_default_valid = true
  end
end

function M:_reset_hint_follow()
  if not self._hint_follow_applied then
    return
  end
  local hint_root = self._trans_hint_root
  if hint_root == nil or not self._hint_default_valid then
    return
  end
  hint_root.offsetMin = Vector2(self._hint_default_min_x, self._hint_default_min_y)
  hint_root.offsetMax = Vector2(self._hint_default_max_x, self._hint_default_max_y)
  self._hint_follow_applied = false
end

function M:_get_current_object_world_pos()
  if not RuntimeWorldEditor.Current then
    return nil
  end
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  if editCtrl.IsHolding then
    local holding_guid = editCtrl.curHoldingEntityGuid
    if holding_guid ~= nil then
      local ok, is_get, wx, wy, wz = pcall(EntityUtil.try_get_entity_position_by_guid, holding_guid)
      if ok and is_get then
        return wx, wy, wz
      end
    end
  end
  local entity = editCtrl.curSelectdEntity
  if entity ~= nil and entity.IsValid then
    local pos = entity:GetPosition()
    return pos.x, pos.y, pos.z
  end
  local hover_entity = self._hover_data
  if hover_entity ~= nil and hover_entity.IsValid then
    local pos = hover_entity:GetPosition()
    return pos.x, pos.y, pos.z
  end
  return nil
end

function M:_measure_hint_inner_offset()
  local root = self._trans_panel_root
  local hint_root = self._trans_hint_root
  local block = self._trans_hint_block
  if root == nil or hint_root == nil or block == nil then
    return 0, 0
  end
  local hr = hint_root.rect
  local br = block.rect
  local hint_pivot = root:InverseTransformPoint(hint_root.position)
  local block_pivot = root:InverseTransformPoint(block.position)
  local inner_x = block_pivot.x + br.xMin - (hint_pivot.x + hr.xMin)
  local inner_y = hint_pivot.y + hr.yMax - (block_pivot.y + br.yMax)
  return inner_x, inner_y
end

function M:_refresh_hint_follow()
  if not self._hint_follow_inited then
    self:_init_hint_follow()
  end
  local hint_root = self._trans_hint_root
  local root = self._trans_panel_root
  local block = self._trans_hint_block
  if hint_root == nil or root == nil or block == nil then
    return
  end
  if not self._hint_default_valid then
    return
  end
  if not InputManagerIns:is_joystick() or self:_is_multi_mode() then
    self:_reset_hint_follow()
    return
  end
  local wx, wy, wz = self:_get_current_object_world_pos()
  if wx == nil then
    self:_reset_hint_follow()
    return
  end
  local ux, uy = UIUtil.world_to_ui(wx, wy, wz)
  if ux == nil or uy == nil then
    self:_reset_hint_follow()
    return
  end
  local root_rect = root.rect
  local root_w = root_rect.width
  local root_h = root_rect.height
  local target_x = ux + root_w * 0.5 + HINT_FOLLOW_OFFSET_X
  local target_y = root_h * 0.5 - uy + HINT_FOLLOW_OFFSET_Y
  local block_rect = block.rect
  local pad = HINT_FOLLOW_SCREEN_PADDING
  local max_x = math.max(pad, root_w - block_rect.width - pad)
  local max_y = math.max(pad, root_h - block_rect.height - pad)
  target_x = math.clamp(target_x, pad, max_x)
  target_y = math.clamp(target_y, pad, max_y)
  local inner_x, inner_y = self:_measure_hint_inner_offset()
  local px = target_x - inner_x
  local top = target_y - inner_y
  local width = self._hint_default_max_x - self._hint_default_min_x
  local bottom = self._hint_default_min_y
  hint_root.offsetMin = Vector2(px, bottom)
  hint_root.offsetMax = Vector2(px + width, -top)
  self._hint_follow_applied = true
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_cancel, pack(self, M.on_btn_cancel_click))
  self:bind_callback(self._btn_rotate, pack(self, M.on_btn_rotate_click))
  self:bind_callback(self._btn_withdraw, pack(self, M.on_btn_withdraw_click))
  self:bind_callback(self._btn_confirm, pack(self, M.on_btn_confirm_click))
  self:bind_callback(self._btn_info, pack(self, M.on_btn_info_click))
  self:bind_callback(self._btn_locate, pack(self, M.on_btn_locate_click))
  self:bind_callback(self._btn_interact, pack(self, M.on_btn_interact_click))
end

function M:bind_input_action()
  self:bind_input_and_fun(ActionType.Act.E, function()
    self:on_btn_rotate_click()
  end)
  self:bind_input_and_fun(ActionType.Act.R, function()
    local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
    if self:_is_multi_mode() then
      if editCtrl.IsMultiDraging then
        return
      end
      self:on_btn_withdraw_click()
      return
    end
    if editCtrl.IsDraging then
      return
    end
    self:on_btn_withdraw_click()
  end)
  self:bind_input_and_fun(ActionType.Act.F, function()
    self:on_btn_locate_click()
  end)
  self:bind_input_and_fun(ActionType.Act.T, function()
    self:on_btn_interact_click()
  end)
  self:bind_input_and_fun(ActionType.Act.L3, function()
    if not self:_is_object_adjust_state() then
      return false
    end
    if not self:_can_locate() then
      return false
    end
    self:on_btn_locate_click()
    return true
  end, ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.R3, function()
    if not self:_is_object_adjust_state() then
      return false
    end
    if not self:_can_open_object_info() then
      return false
    end
    self:on_btn_info_click()
    return true
  end, ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.Touchpad, function()
    if not self:_is_object_adjust_state() then
      return false
    end
    local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
    if not editCtrl:CanShowInteractionButton() then
      return false
    end
    self:on_btn_interact_click()
    return true
  end, ActionType.EType.ButtonPressed)
end

function M:try_handle_back()
  if not self._extra_data then
    return false
  end
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  if self:_is_multi_mode() then
    if editCtrl.IsMultiDraging then
      return true
    end
    self:on_btn_cancel_click()
    return true
  end
  if editCtrl.IsDraging then
    editCtrl:RequestCancelHold()
    return true
  end
  self:on_btn_cancel_click()
  return true
end

function M:on_btn_cancel_click()
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  if self:_is_multi_mode() then
    if editCtrl:CanRevertMultiHold() then
      editCtrl:RevertMultiHold()
    else
      editCtrl:DeselectAllMulti()
    end
    return
  end
  if editCtrl:CanRevertHold() then
    editCtrl:RevertHold()
  elseif editCtrl.IsAnyEntitySelected then
    editCtrl:DeselectCurEntity()
  end
end

function M:on_btn_rotate_click()
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  if self:_is_multi_mode() then
    if editCtrl:CanRotateMultiSelection() then
      editCtrl:RotateMultiSelection()
    end
    return
  end
  if editCtrl:CanRotateCurHold() then
    editCtrl:RotateCurHold()
  elseif editCtrl:CanRotateCurSelect() then
    editCtrl:RotateCurSelect()
  end
end

function M:on_btn_withdraw_click()
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  if self:_is_multi_mode() then
    if not editCtrl:CanRetrieveMultiSelection() then
      return
    end
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("WorldEditor_MultiSelect_RetrieveTip"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
    popup:set_callbacks(function()
      AudioManagerIns:post_event_by_cfg(UEvent.Furniture_SmokeDel)
      editCtrl:RetrieveMultiSelection()
    end)
    popup:show()
    return
  end
  if editCtrl:CanRetrieveHold() then
    AudioManagerIns:post_event_by_cfg(UEvent.Furniture_SmokeDel)
    editCtrl:RetrieveHold()
  elseif editCtrl:CanRetrieveCurSelect() then
    AudioManagerIns:post_event_by_cfg(UEvent.Furniture_SmokeDel)
    editCtrl:RetrieveCurSelect()
  end
end

function M:on_btn_locate_click()
  if not self:_can_locate() then
    return
  end
  local wx, wy, wz = self:_get_current_object_world_pos()
  if wx == nil then
    return
  end
  local pos = Vector3(wx, wy, wz)
  self._locating = true
  CsGameplayUtilitiesCameraUtil.FocusOnFurniture(pos, LOCATE_FOCUS_DURATION, function(success)
    if not is_null(RuntimeWorldEditor.Current) then
      RuntimeWorldEditor.Current:RecenterSceneCursor()
    end
    self._locating = false
  end)
end

function M:on_btn_interact_click()
  if self:_is_multi_mode() then
    return
  end
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  if editCtrl:CanShowInteractionButton() then
    editCtrl:TriggerCurrentInteraction()
  end
end

function M:on_btn_confirm_click()
  local editCtrl = RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl
  if self:_is_multi_mode() then
    if editCtrl:CanApplyMultiHold() then
      editCtrl:ApplyMultiHold()
    end
    return
  end
  if editCtrl:CanApplyHold() or editCtrl.IsAnyEntitySelected then
    editCtrl:ApplyHold()
  end
end

function M:refresh_view()
  local is_hover = self:_is_hover_only_state()
  self:_refresh_hover_only_view(is_hover)
  if is_hover then
    self:set_active(true)
    return
  end
  self:set_active(self._extra_data ~= nil)
  if not self._extra_data then
    return
  end
  if self._extra_data.source == "multi_select" then
    UIUtil.set_text(self._txt_name, "多选(" .. tostring(self._extra_data.count or 0) .. ")")
    UIUtil.set_active(self._btn_info, false)
    return
  end
  if self._extra_data.source == world_editor_module.edit_entity_source.scene or self._extra_data.source == world_editor_module.edit_entity_source.limbo then
    local entityData = self._extra_data.entityData
    local cfg = ExcelDataUtil.get_value(typeof(BIdCfg), entityData.ConfigId)
    UIUtil.set_text(self._txt_name, cfg and cfg.name)
    UIUtil.set_active(self._btn_info, self:_can_open_object_info())
  elseif self._extra_data.source == world_editor_module.edit_entity_source.inventory then
    local itemData = self._extra_data.itemData
    local cfg = itemData.cfg
    UIUtil.set_text(self._txt_name, cfg and cfg.name)
    UIUtil.set_active(self._btn_info, self:_can_open_object_info())
  end
end

function M:on_btn_info_click()
  if not self:_can_open_object_info() then
    return
  end
  local cfg_id = 0
  if self._extra_data.source == world_editor_module.edit_entity_source.scene or self._extra_data.source == world_editor_module.edit_entity_source.limbo then
    cfg_id = self._extra_data.entityData.ConfigId
  elseif self._extra_data.source == world_editor_module.edit_entity_source.inventory then
    cfg_id = self._extra_data.itemData.ConFigID
  end
  local owned_num
  local editor = RuntimeWorldEditor.Current
  if not is_null(editor) then
    owned_num = editor.eicEntityEditHandler:UIGetPlayerPendingCountByConfigId(cfg_id)
  end
  item_module:open_item_info_dialog_by_data({
    cfg_id = cfg_id,
    num = 1,
    owned_num = owned_num
  })
end

function M:is_locating()
  return self._locating == true
end

return M
