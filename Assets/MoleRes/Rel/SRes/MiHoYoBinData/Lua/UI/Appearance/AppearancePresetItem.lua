local M = G.Class("AppearancePresetItem", G.UIBase)
local base = G.UIBase

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_rename, pack(self, M._on_btn_rename_click))
end

function M:set_data(idx, data, rename_callback, name)
  self._data = data
  self._rename_callback = rename_callback
  local can_rename = not is_null(data) and data.IsFromServer
  if idx == 1 then
    self._ui_state_group:SetState(2)
  else
    self._ui_state_group:SetState(can_rename and 0 or 1)
  end
  UIUtil.set_text(self._txt_name, name)
end

function M:_on_btn_rename_click()
  if not is_null(self._data) and self._data.IsFromServer then
    self._rename_callback(self._data)
  end
end

return M
