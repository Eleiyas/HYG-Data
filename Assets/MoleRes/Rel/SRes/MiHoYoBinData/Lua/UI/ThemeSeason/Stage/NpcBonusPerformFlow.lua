local M = G.Class("NpcBonusPerformFlow")
local MODE = theme_season_module.EXCHANGE_STAGE_MODE
local CAMERA_SETTLE_SEC = 0.8
local ITEM_TIP_PAUSE_KEY = "NpcBonusPerformFlow"
local ITEM_TIP_PAUSE_DURATION = 120
local STEP_TIMEOUT = {
  hide_host_ui = 3,
  archpor_arrive = 15,
  npc_talk = 60,
  show_host_ui = 3
}
local STEP_BUSY = {
  npc_talk = function()
    return CsPerformanceManagerUtil.IsPerformanceShowing()
  end
}
local STEPS = {
  "lock_input",
  "hide_host_ui",
  "camera_overview",
  "archpor_arrive",
  "npc_talk",
  "reward_dialog",
  "restore_mode",
  "show_host_ui"
}

function M:__ctor(ctx)
  self._ctx = ctx
  self._stage = ctx.stage
  self._step_index = 0
  self._finished = false
  self._input_locked = false
end

function M:start()
  hud_info_module:pause_area(hud_info_module.hud_area_type.gain_area, ITEM_TIP_PAUSE_KEY, ITEM_TIP_PAUSE_DURATION)
  self:_next()
end

function M:is_finished()
  return self._finished
end

function M:abort()
  if self._finished then
    return
  end
  self:_restore_immediately()
  self:_finish()
end

function M:_next()
  if self._finished then
    return
  end
  self._step_index = self._step_index + 1
  local name = STEPS[self._step_index]
  if name == nil then
    self:_finish()
    return
  end
  local fn = M["_step_" .. name]
  local consumed = false
  
  local function step_next()
    if consumed then
      return
    end
    consumed = true
    self:_next()
  end
  
  local timeout = STEP_TIMEOUT[name]
  if timeout then
    local function arm_timeout()
      CsCoroutineManagerUtil.Invoke(timeout, function()
        if consumed or self._finished then
          return
        end
        local busy = STEP_BUSY[name]
        if busy and busy() then
          arm_timeout()
          return
        end
        Logger.LogWarning("[NpcBonusPerformFlow] step timeout: " .. name)
        step_next()
      end)
    end
    
    arm_timeout()
  end
  local ok, err = pcall(fn, self, step_next)
  if not ok then
    Logger.LogError("[NpcBonusPerformFlow] step failed: " .. name .. " " .. tostring(err))
    self:_restore_immediately()
    self:_finish()
  end
end

function M:_finish()
  if self._finished then
    return
  end
  self._finished = true
  self:_unlock_input()
  hud_info_module:resume_area(hud_info_module.hud_area_type.gain_area, ITEM_TIP_PAUSE_KEY)
  if self._ctx.on_finish then
    self._ctx.on_finish()
  end
end

function M:_unlock_input()
  if self._input_locked then
    self._input_locked = false
    InputManagerIns:unlock_input(input_lock_from.Common)
  end
end

function M:_restore_immediately()
  if self._stage and not self._stage:is_disposed() then
    self._stage:set_mode(self._ctx.prev_mode or MODE.PREVIEW)
    self._stage:show_host_ui(nil)
  end
end

function M:_step_lock_input(next)
  InputManagerIns:lock_input(input_lock_from.Common)
  self._input_locked = true
  next()
end

function M:_step_hide_host_ui(next)
  self._stage:hide_host_ui(next)
end

function M:_step_camera_overview(next)
  self._stage:set_mode(MODE.PERFORM)
  CsCoroutineManagerUtil.Invoke(CAMERA_SETTLE_SEC, next)
end

function M:_step_archpor_arrive(next)
  self._stage:play_archpor_arrive(self._ctx.archpor_ids, next)
end

function M:_step_npc_talk(next)
  if 0 < (self._ctx.performance_id or 0) then
    self:_unlock_input()
  end
  self._stage:show_npc_talk(self._ctx.performance_id, next)
end

function M:_step_reward_dialog(next)
  self:_unlock_input()
  theme_season_module:open_npc_goods_reward_dialog(self._ctx.reward_items, next)
end

function M:_step_restore_mode(next)
  self._stage:set_mode(self._ctx.prev_mode or MODE.PREVIEW)
  next()
end

function M:_step_show_host_ui(next)
  self._stage:show_host_ui(next)
end

return M
