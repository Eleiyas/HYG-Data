local M = G.Class("NpcExchangeStageBase")
local MODE = theme_season_module.EXCHANGE_STAGE_MODE
local MAX_ARCHPOR_COUNT = 10
local CAMERA_SETTLE_GRACE_SEC = 0.3
local DIARY_STAR_SIDE_YAW = -20
local STAR_ROTATE_SEC = 1.0

function M:__ctor()
  self._mode = MODE.IDLE
  self._npc_click_handler = nil
  self._npc_visible = true
  self._force_content_visible = false
  self._camera_change_time = nil
  self._disposed = false
  self._pose_star_id = 0
end

function M:get_mode()
  return self._mode
end

function M:set_mode(mode)
  if self._disposed then
    return
  end
  self._mode = mode
  self._force_content_visible = mode == MODE.PERFORM
  self:_apply_npc_visible()
  self:_apply_mode(mode)
end

function M:reset_mode_silently()
  self._mode = MODE.IDLE
  self._force_content_visible = false
  CsNPCSphereLandManagerUtil.SetDragRotationLocked(false)
  self:_apply_model_light(false)
  self._pose_star_id = 0
end

function M:invalidate_npc_pose()
  self._pose_star_id = 0
end

function M:_apply_mode(mode)
  self:_change_camera_for_mode(mode)
  CsNPCSphereLandManagerUtil.SetDragRotationLocked(mode ~= MODE.IDLE)
  self:_apply_model_light(mode == MODE.PREVIEW)
  self:_apply_npc_pose(mode)
end

function M:_apply_npc_pose(mode)
  local page_type = companion_star_module.panel_type
  if mode == MODE.PREVIEW then
    local star_id = CsNPCSphereLandManagerUtil.GetCurStarId()
    if star_id <= 0 or star_id == self._pose_star_id then
      return
    end
    self._pose_star_id = star_id
    CsNPCSphereLandManagerUtil.RotateTo(0, DIARY_STAR_SIDE_YAW, 0, STAR_ROTATE_SEC)
    CsNPCSphereLandManagerUtil.PlayTabATL(page_type.star_map_panel, nil)
    return
  end
  if self._pose_star_id == 0 then
    return
  end
  self._pose_star_id = 0
  CsNPCSphereLandManagerUtil.ResetRotate(STAR_ROTATE_SEC)
  CsNPCSphereLandManagerUtil.PlayTabATL(page_type.exchange_panel, nil)
end

function M:_apply_model_light(visible)
  CsNPCSphereLandManagerUtil.ShowModelLight(visible)
end

function M:_change_camera_for_mode(mode)
  local camera_state = companion_star_module.camera_state
  local target = camera_state.BP
  if mode == MODE.PREVIEW then
    target = CsNPCSphereLandManagerUtil.HasCameraState(camera_state.BPPreview) and camera_state.BPPreview or camera_state.NpcDiary
  elseif mode == MODE.PERFORM and CsNPCSphereLandManagerUtil.HasCameraState(camera_state.ActiveLevel2) then
    target = camera_state.ActiveLevel2
  end
  if target ~= CsNPCSphereLandManagerUtil.GetCurrentCameraState() then
    self._camera_change_time = Time.realtimeSinceStartup
  end
  companion_star_module:change_camera_state(target)
end

function M:is_camera_blending()
  return CsNPCSphereLandManagerUtil.IsCameraBlending()
end

function M:is_camera_settling()
  if self:is_camera_blending() then
    return true
  end
  return self._camera_change_time ~= nil and Time.realtimeSinceStartup - self._camera_change_time < CAMERA_SETTLE_GRACE_SEC
end

function M:is_ready()
  return not self._disposed and CsNPCSphereLandManagerUtil.GetCurStarId() > 0
end

function M:show_npc(npc_id, on_ready)
  if on_ready then
    on_ready(true)
  end
end

function M:get_npc_id()
  return 0
end

function M:set_npc_visible(visible)
  self._npc_visible = visible
  self:_apply_npc_visible()
end

function M:is_presenting()
  return self._force_content_visible or theme_season_module:is_npc_stage_enabled()
end

function M:refresh_content_visible()
  self:_apply_npc_visible()
end

function M:release_content_visible()
  self._npc_visible = true
  self._force_content_visible = false
  self:_apply_content_visible(true)
  self:_apply_model_light(false)
  self._pose_star_id = 0
end

function M:_apply_npc_visible()
  self:_apply_content_visible(self._npc_visible and self:is_presenting())
end

function M:_apply_content_visible(visible)
  CsNPCSphereLandManagerUtil.ShowStageContent(visible)
end

function M:bind_npc_click(handler)
  self._npc_click_handler = handler
end

function M:_notify_npc_click()
  if self._npc_click_handler then
    self._npc_click_handler()
  end
end

function M:tick(delta_time)
end

function M:play_archpor_arrive(archpor_ids, on_end)
  if not self:is_ready() or archpor_ids == nil or #archpor_ids == 0 then
    if on_end then
      on_end()
    end
    return
  end
  local cs_list = CS.System.Collections.Generic.List(CS.System.UInt32)()
  for i = 1, math.min(#archpor_ids, MAX_ARCHPOR_COUNT) do
    cs_list:Add(archpor_ids[i])
  end
  CsNPCSphereLandManagerUtil.PlayArchporArrive(cs_list, function()
    if on_end then
      on_end()
    end
  end)
end

function M:skip_archpor_arrive()
  CsNPCSphereLandManagerUtil.FastForwardLevelUp()
end

function M:show_npc_talk(performance_id, on_end)
  if not (self:is_ready() and performance_id) or performance_id <= 0 then
    if on_end then
      on_end()
    end
    return
  end
  CsNPCSphereLandManagerUtil.SetNPCPerforming(true)
  CsPerformanceManagerUtil.ShowPerformance(performance_id, function()
    CsNPCSphereLandManagerUtil.SetNPCPerforming(false)
    if on_end then
      on_end()
    end
  end, companion_star_module:get_cur_npc_guid())
end

function M:hide_host_ui(on_end)
  if on_end then
    on_end()
  end
end

function M:show_host_ui(on_end)
  if on_end then
    on_end()
  end
end

function M:is_disposed()
  return self._disposed
end

function M:dispose()
  self._disposed = true
  self:_apply_model_light(false)
  self._pose_star_id = 0
end

return M
