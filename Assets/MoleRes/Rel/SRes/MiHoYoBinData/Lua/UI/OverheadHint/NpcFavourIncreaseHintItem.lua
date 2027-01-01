local M = G.Class("NpcFavourIncreaseHintItem", G.UIPanel)
local base = G.UIPanel
local AnimTrigger = {
  Normal = "normal",
  Normal2 = "normal2",
  Upgrade = "upgrade",
  Upgrade2 = "upgrade2",
  Max = "max",
  Lock = "lock",
  Unlock = "unlock"
}
local water_line_property_name = "_LineVOffset"
local animation_frame_rate = 60
local increase_start_time = 10 / animation_frame_rate
local increase_duration = 30 / animation_frame_rate

function M:init()
  base.init(self)
  self._npc_favour_data = nil
  self._cur_exp_percentage = 0
  self._prev_exp_percentage = 0
  self._water_progress_timer = increase_start_time + increase_duration
  self._water_progress_setter = nil
  self._play_token = 0
  self._on_play_finished = nil
  self._on_play_aborted = nil
  self._delay_refresh = false
end

function M:on_enable()
  base.on_enable(self)
  self._npc_favour_data = self._extra_data and self._extra_data.tip_data
end

function M:on_destroy()
  self._play_token = self._play_token + 1
  self._on_play_finished = nil
  self._on_play_aborted = nil
  base.on_destroy(self)
end

function M:update(deltaTime)
  if not self.is_showing then
    return
  end
  if self._delay_refresh and self.game_obj.activeInHierarchy then
    self:refresh(self._npc_favour_data, self._on_play_finished, self._on_play_aborted)
    self._delay_refresh = false
  end
  if self._delay_refresh then
    return
  end
  self:_update_water_progress(deltaTime)
end

function M:refresh(tip_data, on_play_finished, on_play_aborted)
  self._play_token = self._play_token + 1
  self._on_play_finished = on_play_finished
  self._on_play_aborted = on_play_aborted
  self._npc_favour_data = tip_data
  self.is_showing = true
  self._delay_refresh = false
  if not self.game_obj.activeInHierarchy then
    self._delay_refresh = true
    return
  end
  local max_lv = npc_favour_module:get_npc_max_lv(tip_data.npcId)
  if self:_init_tip(tip_data, max_lv) then
    local trigger = self:_resolve_anim_trigger(tip_data, max_lv)
    self:_set_animator_trigger(trigger, self._play_token)
  else
    Logger.Log("好感度等级异常,无法显示动效 lv:" .. tostring(tip_data.level) .. " pre_lv:" .. tostring(tip_data.prevLevel))
    self:_notify_play_finished(self._play_token)
  end
end

function M:stop_play()
  self._play_token = self._play_token + 1
  self._on_play_finished = nil
  self._on_play_aborted = nil
  self._delay_refresh = false
  self.is_showing = false
end

function M:_set_animator_trigger(trigger_name, token)
  if is_null(self._animator_helper) or not string.is_valid(trigger_name) then
    self:_notify_play_finished(token)
    return
  end
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if token ~= self._play_token then
      return
    end
    if is_null(self.game_obj) or not self.game_obj.activeInHierarchy then
      self:_notify_play_aborted(token)
      return
    end
    self:_start_water_progress()
    self._animator_helper:SetTriggerWithCallback(trigger_name, function()
      if token ~= self._play_token then
        return
      end
      self:_notify_play_finished(token)
    end, true)
  end)
end

function M:_notify_play_finished(token)
  if token ~= self._play_token then
    return
  end
  self.is_showing = false
  local on_play_finished = self._on_play_finished
  self._on_play_finished = nil
  self._on_play_aborted = nil
  if on_play_finished then
    on_play_finished()
  end
end

function M:_notify_play_aborted(token)
  if token ~= self._play_token then
    return
  end
  self.is_showing = false
  self._delay_refresh = false
  local on_play_aborted = self._on_play_aborted
  self._on_play_finished = nil
  self._on_play_aborted = nil
  if on_play_aborted then
    on_play_aborted()
  end
end

function M:_ease_in_out_back(t)
  local back_strength = 1.70158
  local scaled_strength = back_strength * 1.525
  if t < 0.5 then
    local scaled_time = 2 * t
    return scaled_time * scaled_time * ((scaled_strength + 1) * scaled_time - scaled_strength) / 2
  end
  local scaled_time = 2 * t - 2
  return (scaled_time * scaled_time * ((scaled_strength + 1) * scaled_time + scaled_strength) + 2) / 2
end

function M:_init_tip(tip_data, max_lv)
  local pre_favour_level_cfg = npc_favour_module:get_npc_favour_level_cfg(tip_data.prevLevel, tip_data.npcId)
  local favour_level_cfg = npc_favour_module:get_npc_favour_level_cfg(tip_data.level, tip_data.npcId)
  if is_null(pre_favour_level_cfg) or is_null(favour_level_cfg) then
    return false
  end
  self._water_progress_setter = nil
  self._prev_exp_percentage = self:_get_exp_percentage(tip_data.prevExp, pre_favour_level_cfg)
  self._cur_exp_percentage = self:_get_exp_percentage(tip_data.exp, favour_level_cfg)
  if self:_is_level_up(tip_data) then
    self._cur_exp_percentage = 1
  end
  if max_lv <= tip_data.prevLevel then
    self._prev_exp_percentage = 1
    self._cur_exp_percentage = 1
  else
    self._water_progress_setter = self._pink_wave_property_setter
  end
  self:_set_water_progress(self._pink_wave_property_setter, self._prev_exp_percentage)
  self:_set_water_progress(self._rainbow_wave_property_setter, 1)
  local add_num_text = tip_data.delta > 0 and "+" .. tip_data.delta or ""
  UIUtil.set_text(self._txt_add_num, add_num_text)
  return true
end

function M:_get_exp_percentage(exp, favour_level_cfg)
  if favour_level_cfg.favorupexp <= 0 then
    return 1
  end
  return math.clamp(exp / favour_level_cfg.favorupexp, 0, 1)
end

function M:_start_water_progress()
  self._water_progress_timer = 0
end

function M:_update_water_progress(delta_time)
  if is_null(self._water_progress_setter) then
    return
  end
  self._water_progress_timer = self._water_progress_timer + delta_time
  if self._water_progress_timer <= increase_start_time then
    return
  end
  local normalized_time = math.clamp((self._water_progress_timer - increase_start_time) / increase_duration, 0, 1)
  local eased_time = self:_ease_in_out_back(normalized_time)
  local progress = self._prev_exp_percentage + (self._cur_exp_percentage - self._prev_exp_percentage) * eased_time
  self:_set_water_progress(self._water_progress_setter, progress)
  if 1 <= normalized_time then
    self._water_progress_setter = nil
  end
end

function M:_set_water_progress(property_setter, progress)
  if not_null(property_setter) then
    property_setter:SetFloatProperty(water_line_property_name, 1 - progress)
  end
end

function M:_resolve_anim_trigger(tip_data, max_lv)
  if self:_is_level_up(tip_data) then
    if tip_data.level == max_lv then
      return AnimTrigger.Upgrade2
    end
    if tip_data.wasLocked then
      return AnimTrigger.Unlock
    end
    return AnimTrigger.Upgrade
  end
  if tip_data.showLock then
    return AnimTrigger.Max
  end
  if tip_data.level == max_lv then
    return AnimTrigger.Normal2
  end
  if self:_should_play_lock_after_normal(tip_data) then
    return AnimTrigger.Lock
  end
  return AnimTrigger.Normal
end

function M:_is_level_up(tip_data)
  return tip_data.level > tip_data.prevLevel or tip_data.firstExchange
end

function M:_should_play_lock_after_normal(tip_data)
  if not tip_data.hasMission or tip_data.showLock then
    return false
  end
  local favour_level_cfg = npc_favour_module:get_npc_favour_level_cfg(tip_data.level, tip_data.npcId)
  if is_null(favour_level_cfg) then
    return false
  end
  return tip_data.exp >= favour_level_cfg.favorupexp
end

return M
