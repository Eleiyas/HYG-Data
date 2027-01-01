local base_cls = require("UI/ThemeSeason/Stage/NpcExchangeStageBase")
local M = G.Class("SphereLandStage", base_cls)
local base = base_cls
local MODE = theme_season_module.EXCHANGE_STAGE_MODE
local CLICK_MOVE_THRESHOLD = 8
local STAR_OWNER_PAGE_CLS = "UI/CompanionStarDetail/StarBayPage"
local STAGE_LIGHT_LEVEL = 3
local LOAD_TIMEOUT_SEC = 15

function M:__ctor(page)
  self._page = page
  self._cur_npc_id = 0
  self._cur_star_id = 0
  self._loading_seq = 0
  self._is_loading = false
  self._entered = false
  self._prev_star_id = 0
  self._prev_camera_state = nil
  self._press_pos = nil
  self._last_pos = nil
  self._press_dragged = false
end

function M:enter()
  if self._entered then
    return
  end
  self._entered = true
  self._disposed = false
  local cur_star_id = CsNPCSphereLandManagerUtil.GetCurStarId()
  local has_owner_below = UIManagerInstance:is_in_stack(STAR_OWNER_PAGE_CLS) ~= nil
  self._prev_star_id = 0 < cur_star_id and has_owner_below and cur_star_id or 0
  self._prev_camera_state = self._prev_star_id > 0 and CsNPCSphereLandManagerUtil.GetCurrentCameraState() or nil
  CsNPCSphereLandManagerUtil.SetStageOverride(STAGE_LIGHT_LEVEL)
  companion_star_module:_init_screen_setting_obj(function(success)
    if success and self._entered then
      companion_star_module:set_screen_light_enable()
    end
  end)
end

function M:suspend()
  if self._cur_star_id > 0 then
    CsNPCSphereLandManagerUtil.SetStarObjectActive(false)
  end
  self:_reset_pointer()
end

function M:resume()
  if self._cur_star_id > 0 then
    CsNPCSphereLandManagerUtil.SetStarObjectActive(true)
    self:_apply_mode(self._mode)
    self:_apply_npc_visible()
  end
end

function M:dispose()
  if not self._entered then
    base.dispose(self)
    return
  end
  self._entered = false
  self._loading_seq = self._loading_seq + 1
  self._is_loading = false
  self:_reset_pointer()
  CsNPCSphereLandManagerUtil.SetDragRotationLocked(false)
  self:release_content_visible()
  CsNPCSphereLandManagerUtil.SetStageOverride(0)
  if 0 < self._prev_star_id then
    CsNPCSphereLandManagerUtil.SetStarObjectActive(true)
    local prev_camera_state = self._prev_camera_state
    CsNPCSphereLandManagerUtil.ShowStar(self._prev_star_id, function()
      if prev_camera_state then
        companion_star_module:change_camera_state(prev_camera_state)
      end
    end)
  else
    CsNPCSphereLandManagerUtil.HideStar()
    if CsNPCSphereLandManagerUtil.GetCurrentCameraState() ~= companion_star_module.camera_state.None then
      CsNPCSphereLandManagerUtil.ChangeCameraState(companion_star_module.camera_state.None)
    end
    CsNPCSphereLandManagerUtil.UnloadAll()
    companion_star_module:set_screen_light_disable()
  end
  self._cur_npc_id = 0
  self._cur_star_id = 0
  self._prev_star_id = 0
  self._prev_camera_state = nil
  self._mode = MODE.IDLE
  base.dispose(self)
end

function M:unload()
  if self._prev_star_id == 0 and CsNPCSphereLandManagerUtil.GetCurStarId() == 0 then
    CsNPCSphereLandManagerUtil.Unload()
  end
end

function M:is_ready()
  return self._entered and not self._is_loading and self._cur_star_id > 0 and CsNPCSphereLandManagerUtil.GetCurStarId() == self._cur_star_id
end

function M:is_loading()
  return self._is_loading
end

function M:get_npc_id()
  return self._cur_npc_id or 0
end

function M:show_npc(npc_id, on_ready)
  if not (self._entered and npc_id) or npc_id <= 0 then
    if on_ready then
      on_ready(false)
    end
    return
  end
  if npc_id == self._cur_npc_id and 0 < self._cur_star_id and not self._is_loading then
    if on_ready then
      on_ready(true)
    end
    return
  end
  local star_cfg = companion_star_module:get_star_map_cfg_by_npc_id(npc_id)
  if star_cfg == nil then
    Logger.LogWarning("[SphereLandStage] npc has no star map cfg: " .. tostring(npc_id))
    if on_ready then
      on_ready(false)
    end
    return
  end
  self._cur_npc_id = npc_id
  self._cur_star_id = star_cfg.npcstarid
  self._is_loading = true
  self._loading_seq = self._loading_seq + 1
  local seq = self._loading_seq
  CsCoroutineManagerUtil.Invoke(LOAD_TIMEOUT_SEC, function()
    if seq ~= self._loading_seq or not self._is_loading then
      return
    end
    Logger.LogWarning("[SphereLandStage] star load timeout, npc: " .. tostring(npc_id))
    self._loading_seq = self._loading_seq + 1
    self._is_loading = false
    self._cur_npc_id = 0
    self._cur_star_id = 0
    if on_ready then
      on_ready(false)
    end
  end)
  
  local function on_star_loaded()
    if seq ~= self._loading_seq then
      return
    end
    self._is_loading = false
    if self._mode ~= MODE.PREVIEW then
      CsNPCSphereLandManagerUtil.PlayTabATL(companion_star_module.panel_type.exchange_panel, nil)
    end
    self:_apply_mode(self._mode)
    self:_apply_npc_visible()
    if on_ready then
      on_ready(true)
    end
  end
  
  local function show_star()
    if seq ~= self._loading_seq then
      return
    end
    CsNPCSphereLandManagerUtil.ShowStar(star_cfg.npcstarid, on_star_loaded)
    self:_try_take_camera_early()
  end
  
  if CsNPCSphereLandManagerUtil.curMap ~= nil then
    show_star()
  else
    CsNPCSphereLandManagerUtil.LoadMap(star_cfg.npcstarmapid, show_star)
  end
end

function M:_apply_mode(mode)
  if not self:is_ready() then
    self:_try_take_camera_early()
    return
  end
  base._apply_mode(self, mode)
end

function M:_try_take_camera_early()
  if not self._entered or CsNPCSphereLandManagerUtil.curMap == nil then
    return
  end
  if CsNPCSphereLandManagerUtil.GetCurrentCameraState() ~= companion_star_module.camera_state.None then
    return
  end
  self:_change_camera_for_mode(self._mode)
end

function M:is_camera_settling()
  if self._entered and self._is_loading then
    return true
  end
  return base.is_camera_settling(self)
end

function M:tick(delta_time)
  if not self._entered or self._mode == MODE.PERFORM or not self:is_ready() then
    self:_reset_pointer()
    return
  end
  local down_pos = self:_get_pointer_down_position()
  if down_pos then
    if not CsUIUtil.IsPointerOverGameObject() then
      self._press_pos = down_pos
      self._last_pos = down_pos
      self._press_dragged = false
    end
    return
  end
  if self._press_pos == nil then
    return
  end
  if self:_is_pointer_pressed() then
    local cur = self:_get_current_pointer_position()
    if cur then
      local delta_x = cur.x - self._last_pos.x
      self._last_pos = cur
      if not self._press_dragged then
        local dx = cur.x - self._press_pos.x
        local dy = cur.y - self._press_pos.y
        if dx * dx + dy * dy > CLICK_MOVE_THRESHOLD * CLICK_MOVE_THRESHOLD then
          self._press_dragged = true
        end
      end
      if self._press_dragged and self._mode == MODE.IDLE and delta_x ~= 0 then
        CsNPCSphereLandManagerUtil.SetStarYawDelta(-delta_x)
      end
    end
    return
  end
  local was_dragged = self._press_dragged
  self:_reset_pointer()
  if was_dragged or not CsNPCSphereLandManagerUtil.CheckNpcClicked() then
    return
  end
  if self._mode == MODE.PREVIEW then
    self:_notify_npc_click()
  elseif self._mode == MODE.IDLE and self._npc_visible and self:is_presenting() then
    CsNPCSphereLandManagerUtil.PlayRandomATL(nil)
  end
end

function M:_reset_pointer()
  self._press_pos = nil
  self._last_pos = nil
  self._press_dragged = false
end

function M:_get_pointer_down_position()
  if Input.GetMouseButtonDown(0) then
    return Input.mousePosition
  end
  if 0 < Input.touchCount then
    local touch = Input.GetTouch(0)
    if touch.phase == TouchPhase.Began then
      return touch.position
    end
  end
  return nil
end

function M:_get_current_pointer_position()
  if Input.touchCount > 0 then
    return Input.GetTouch(0).position
  end
  return Input.mousePosition
end

function M:_is_pointer_pressed()
  return Input.GetMouseButton(0) or 0 < Input.touchCount
end

function M:hide_host_ui(on_end)
  if self._page and self._page.play_stage_hide then
    self._page:play_stage_hide(on_end)
    return
  end
  base.hide_host_ui(self, on_end)
end

function M:show_host_ui(on_end)
  if self._page and self._page.play_stage_show then
    self._page:play_stage_show(on_end)
    return
  end
  base.show_host_ui(self, on_end)
end

return M
