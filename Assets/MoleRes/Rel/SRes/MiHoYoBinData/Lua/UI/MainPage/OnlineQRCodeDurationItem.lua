local M = G.Class("OnlineQRCodeDurationItem", G.UIBase)
local base = G.UIBase

function M:init()
  base.init(self)
  self._index = 0
  self._on_selected = nil
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._tog, function(is_on)
    if is_on and self._on_selected then
      self._on_selected(self._index)
    end
  end)
end

function M:refresh(index, duration_minutes, selected, on_selected)
  self._index = index
  self._on_selected = on_selected
  if duration_minutes == 0 then
    UIUtil.set_text_by_id(self._txt_type, "VisitCode_Changing_State_Open")
  else
    UIUtil.set_text_by_id(self._txt_type, "VisitCode_Changing_State_Limit", UIUtil.format_left_time(duration_minutes * 60))
  end
  self._tog:SetIsOnWithoutNotify(selected)
end

function M:select()
  self._tog:SetIsOnWithoutNotify(true)
  if self._on_selected then
    self._on_selected(self._index)
  end
end

return M
