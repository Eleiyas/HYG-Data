local M = G.Class("GachaAllCollectItem", G.UIBase)
local base = G.UIBase

function M:init()
  base.init(self)
  self._on_click = nil
  self._unlock_effect_id = nil
end

function M:on_create()
  base.on_create(self)
  if not_null(self._btn_select) then
    self:bind_callback(self._btn_select, pack(self, M._on_btn_select_click))
  end
end

function M:set_on_click(on_click)
  self._on_click = on_click
end

function M:refresh(unlock_effect_id, is_disable)
  self._unlock_effect_id = unlock_effect_id
  if unlock_effect_id == nil then
    return
  end
  self._tog_select.isOn = false
  UIUtil.set_active(self._btn_select, not is_disable)
  UIUtil.set_active(self._tog_select, false)
end

function M:_on_btn_select_click()
  if self._on_click ~= nil then
    self._on_click(self._unlock_effect_id)
  end
end

return M
