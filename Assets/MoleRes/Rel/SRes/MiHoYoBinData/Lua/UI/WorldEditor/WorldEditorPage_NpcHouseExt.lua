local M = G.WorldEditorPage
local exit_net_tip_delay = 3

function M:schedule_npc_house_exit_net_tip()
  if self._edit_scene_type ~= world_editor_module.edit_scene_type.npc_house then
    return
  end
  local exit_gen = world_editor_module:get_exit_pending_gen()
  CsCoroutineManagerUtil.Invoke(exit_net_tip_delay, function()
    if world_editor_module:get_exit_pending_gen() ~= exit_gen then
      return
    end
    local editor = RuntimeWorldEditor.Current
    if editor ~= nil and not is_null(editor) and editor.IsExitingEditMode then
      UIUtil.show_tips_by_text_id("NpcDecorNetCrushTips")
    end
  end)
end

function M:set_npc_house_panel_active(active)
  if not is_null(self._npc_dream_house_panel) then
    if self._edit_scene_type ~= world_editor_module.edit_scene_type.npc_house then
      self._npc_dream_house_panel:change_state(EUIState.Hide)
      return
    end
    if active and self.is_active then
      if self._npc_dream_house_panel:is_steady_shown() then
        return
      end
      self._npc_dream_house_panel:set_animator_enable(true)
      self._npc_dream_house_panel:change_state(EUIState.Show)
      self._npc_dream_house_panel:replay_open_anim()
    else
      self._npc_dream_house_panel:change_state(EUIState.Hide)
      self._npc_dream_house_panel:set_animator_enable(false)
    end
  end
end

return M
