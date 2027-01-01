local M = G.Class("ChefLevelUpItem", G.UIPanel)
local base = G.UIPanel
local SLIDER_FULL_DURATION = 1.2
local SLIDER_MIN_DURATION = 0.3

function M:init()
  base.init(self)
  self._change_info = nil
  self._dt_slider = nil
end

function M:on_create()
  base.on_create(self)
end

function M:on_disable()
  base.on_disable(self)
  self:_dt_slider_kill()
end

function M:on_destroy()
  self:_dt_slider_kill()
  base.on_destroy(self)
  self._change_info = nil
end

function M:refresh(change_info, start_delay)
  self:_dt_slider_kill()
  self._change_info = change_info
  if change_info == nil then
    self:set_active(false)
    return
  end
  local cur_level = change_info.curLevel or 0
  local last_level = change_info.lastLevel or 0
  local cur_total_exp = change_info.curExp or 0
  local last_total_exp = change_info.lastExp or 0
  local is_level_up = change_info.IsLevelUp == true
  local last_progress = cooking_module:get_chef_level_exp_progress(last_level, last_total_exp)
  local cur_progress = cooking_module:get_chef_level_exp_progress(cur_level, cur_total_exp)
  self:set_active(true)
  self._slider.minValue = 0
  self._slider.maxValue = 1
  if not is_level_up and cur_total_exp <= last_total_exp and cur_level <= last_level then
    self:_refresh_level(cur_level)
    UIUtil.set_text(self._txt_add_exp, "")
    UIUtil.set_active(self._obj_lv_up, false)
    self._slider.value = cur_progress
    return
  end
  self:_refresh_level(last_level)
  UIUtil.set_text(self._txt_add_exp, string.format("+%d", math.max(0, cur_total_exp - last_total_exp)))
  self._slider.value = last_progress
  UIUtil.set_active(self._obj_lv_up, is_level_up)
  if is_level_up then
    UIUtil.set_text(self._txt_last_lv, tostring(last_level))
    UIUtil.set_text(self._txt_cur_lv, tostring(cur_level))
  end
  self:_play_level_step(last_level, last_progress, cur_level, cur_progress, start_delay or 0)
end

function M:_refresh_level(level)
  UIUtil.set_text(self._txt_lv, tostring(level))
  local cfg = ExcelDataUtil.get_value(typeof(BChefLevelCfg), level)
  UIUtil.set_text(self._txt_name, not is_null(cfg) and cfg.cheftitle or "")
end

function M:_play_level_step(level, from, target_level, target_progress, delay)
  if target_level <= level then
    self:_do_slider(from, target_progress, delay, function()
      self:_dt_slider_kill()
    end)
    return
  end
  self:_do_slider(from, 1, delay, function()
    local next_level = level + 1
    self:_refresh_level(next_level)
    self:_play_level_step(next_level, 0, target_level, target_progress, 0)
  end)
end

function M:_do_slider(from, to, delay, callback)
  self:_dt_slider_kill()
  self._slider.value = from
  local duration = math.max(SLIDER_MIN_DURATION, math.abs(to - from) * SLIDER_FULL_DURATION)
  self._dt_slider = self._slider:DOValue(to, duration):SetEase(Ease.Linear):SetDelay(delay or 0):OnComplete(function()
    if callback then
      callback()
    end
  end)
end

function M:_dt_slider_kill()
  if self._dt_slider then
    self._dt_slider:Kill()
    self._dt_slider:OnComplete(nil)
    self._dt_slider = nil
  end
end

return M
