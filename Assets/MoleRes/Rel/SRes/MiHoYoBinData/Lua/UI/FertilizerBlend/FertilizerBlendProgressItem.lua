local M = G.Class("FertilizerBlendProgressItem", G.UIPanel)
local base = G.UIPanel
local TWEEN_DURATION = 0.5

function M:init()
  base.init(self)
  self._cur_percent = 0
  self._from_percent = 0
  self._to_percent = 0
  self._elapsed = 0
  self._is_tweening = false
end

function M:on_create()
  base.on_create(self)
  self._unlocked_fill_color = self._round_progress.fillColor
end

function M:on_enable()
  base.on_enable(self)
  self:refresh()
end

function M:set_type(type)
  self._type = type
  self:refresh()
end

function M:set_precent(percent)
  percent = 100 < percent and 100 or percent
  self._from_percent = self._cur_percent
  self._to_percent = percent
  self._elapsed = 0
  self._is_tweening = true
end

function M:set_precent_immediately(percent)
  percent = 100 < percent and 100 or percent
  self._cur_percent = percent
  self._from_percent = percent
  self._to_percent = percent
  self._elapsed = 0
  self._is_tweening = false
  UIUtil.set_text(self._txt_num, TextMapFormatUtil.FormatPercent(percent / 100, 0))
  self._slider.value = percent / 100
  self._round_progress:SetProgress(percent / 100)
end

function M:get_btn()
  return self._btn
end

function M:is_unlocked()
  return self._is_unlocked
end

function M:refresh()
  if self._type == nil then
    return
  end
  self._is_unlocked = fertilizer_blend_module:is_element_unlocked(self._type)
  self._state_group:SetState(self._is_unlocked and 1 or 0)
  self._round_progress.fillColor = self._is_unlocked and self._unlocked_fill_color or Color.gray
  self._img_round_progress:SetMaterialDirty()
  local show_new = self._is_unlocked and not red_point_module:is_recorded_with_id(red_point_module.red_point_type.fertilizer_blend_knp, self._type)
  self._reddot:ShowRedPoint(show_new and RedPointType.NewRp or RedPointType.None)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if not self._is_tweening then
    return
  end
  self._elapsed = self._elapsed + deltaTime
  if self._elapsed >= TWEEN_DURATION then
    self._cur_percent = self._to_percent
    self._is_tweening = false
  else
    local t = self._elapsed / TWEEN_DURATION
    t = 1 - (1 - t) * (1 - t) * (1 - t)
    self._cur_percent = self._from_percent + (self._to_percent - self._from_percent) * t
  end
  UIUtil.set_text(self._txt_num, TextMapFormatUtil.FormatPercent(self._cur_percent / 100, 0))
  self._slider.value = self._cur_percent / 100
  self._round_progress:SetProgress(self._cur_percent / 100)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  if self._unlocked_fill_color ~= nil and not is_null(self._round_progress) then
    self._round_progress.fillColor = self._unlocked_fill_color
  end
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

return M
