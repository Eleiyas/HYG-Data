local base = require("UI/HairDyeing/HairDyeingColorCellBase")
local M = G.Class("HairDyeingColorItem", base)

function M:init()
  base.init(self)
  self._color_id = nil
  self._is_display_only = false
  self._is_preview_only = false
  self._countdown_font_size_max = nil
  self._on_click = nil
end

function M:refresh(data)
  self._color_id = data.color_id
  self._owned = data.owned == true
  self._is_display_only = data.display_only == true
  self._is_preview_only = data.preview_only == true
  local icon_path = CsDyeingModuleUtil.GetColorBlockIconPath(self._color_id)
  local show_icon = not self._is_display_only and string.is_valid(icon_path)
  UIUtil.set_active(self._img_color, not show_icon)
  UIUtil.set_active(self._img_icon, show_icon)
  if show_icon then
    UIUtil.set_image(self._img_icon, icon_path, self:get_load_proxy())
  else
    local color = CsDyeingModuleUtil.GetDisplayColorByColorBlockId(self._color_id)
    UIUtil.set_image_color(self._img_color, color)
  end
  self:set_selected((not self._is_display_only or self._is_preview_only) and data.selected == true)
  self:refresh_countdown(data.remain_seconds or 0)
end

function M:refresh_countdown(remain_seconds)
  if is_null(self._trans_count_down) then
    return
  end
  local show_countdown = not self._owned and 0 < remain_seconds
  UIUtil.set_active(self._trans_count_down, show_countdown)
  if not show_countdown or is_null(self._txt_countdown) then
    return
  end
  local text_id = "Common_LeftTime_LessOneMinute"
  local count
  if 86400 <= remain_seconds then
    text_id, count = "Common_LeftTime_Day", math.floor(remain_seconds / 86400)
  elseif 3600 <= remain_seconds then
    text_id, count = "Common_LeftTime_Hour", math.floor(remain_seconds / 3600)
  elseif 60 <= remain_seconds then
    text_id, count = "Common_LeftTime_Minute", math.floor(remain_seconds / 60)
  end
  self._countdown_font_size_max = self._countdown_font_size_max or self._txt_countdown.fontSize
  self._txt_countdown.fontSizeMax = self._countdown_font_size_max
  self._txt_countdown.enableWordWrapping = false
  self._txt_countdown.enableAutoSizing = true
  if count ~= nil then
    UIUtil.set_text_by_id(self._txt_countdown, text_id, count)
  else
    UIUtil.set_text_by_id(self._txt_countdown, text_id)
  end
end

function M:get_color_id()
  return self._color_id
end

function M:_notify(is_on)
  if self._is_display_only and not self._is_preview_only then
    return
  end
  if self._on_click then
    self._on_click(self._color_id, self._owned, is_on)
  end
end

return M
