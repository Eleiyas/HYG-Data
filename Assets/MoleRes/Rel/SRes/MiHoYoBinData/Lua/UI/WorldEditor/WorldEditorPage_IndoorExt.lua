local M = G.WorldEditorPage

function M:_on_tog_edit_mode_click(is_on)
  if not RuntimeWorldEditor.Exists then
    return
  end
  RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:ResetEditMode()
  if is_on then
    RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:EnableCeilingEditMode()
  else
    RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:EnableWallAndFloorEditMode()
  end
end

function M:reapply_indoor_edit_mode()
  if is_null(self._tog_edit_mode) then
    return
  end
  self:_on_tog_edit_mode_click(self._tog_edit_mode.isOn)
end

function M:_on_btn_retrieve_all_click()
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Edit_Furniture_Tip17"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    RuntimeWorldEditor.Current.eicEntityEditHandler.editCtrl:RetrieveAllEICEntitiesWithRecord()
  end)
  popup:show()
end

function M:_ensure_room_view_panel()
  if is_null(self._room_view_panel) then
    self._room_view_panel = self:add_panel_async("UI/WorldEditor/WorldEditorRoomViewPanel", nil, self.trans)
  end
  return self._room_view_panel
end

function M:_should_show_multi_room_ui()
  if is_null(RuntimeWorldEditor.Current) then
    return false
  end
  if EditorViewModeController.GetIndoorRoomCount() <= 1 then
    return false
  end
  if RuntimeWorldEditor.Current.IsInOverview then
    return true
  end
  if self._single_entity_panel and self._single_entity_panel:is_entity_selected() then
    return false
  end
  return not self:is_other_edit_ui_force_hidden()
end

function M:refresh_multi_room_ui()
  if self._is_closing then
    return
  end
  local should_show = self:_should_show_multi_room_ui()
  if should_show == self._multi_room_ui_shown then
    return
  end
  if should_show then
    local panel = self:_ensure_room_view_panel()
    if is_null(panel) then
      return
    end
    self._multi_room_ui_shown = true
    panel:change_state(EUIState.Show)
  else
    self._multi_room_ui_shown = false
    if not is_null(self._room_view_panel) then
      self._room_view_panel:change_state(EUIState.Hide)
    end
  end
end

return M
