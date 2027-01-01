local M = G.Class("CommonMenuItem", G.UIBase)
local base = G.UIBase

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn, pack(self, M._on_btn))
  self._valid = self._extra_data.valid
  self._selected = self._extra_data.selected
  self._state = self._extra_data.state or 0
  self._desc = self._extra_data.desc
  self._icon = self._extra_data.icon
  self._is_highlight = self._extra_data.is_highlight
  self._click_call_back = self._extra_data.call_back_action
  self:_refresh_view()
end

function M:_on_btn()
  if is_null(self._click_call_back) then
    return
  end
  local should_close = self._extra_data ~= nil and self._extra_data.close
  local holder = self.holder
  self._click_call_back()
  if should_close and not is_null(holder) then
    holder:_on_btn_close_click()
  end
end

function M:_refresh_view()
  UIUtil.set_text(self._text, self._desc)
  self._state_group_icon:SetState(self._icon and 1 or 0)
  self._transition_group:SetState(self._state)
  self._btn.interactable = self._valid
  self._transition_group:SetSelect(self._selected or false)
  if not_null(self._obj_highlight) then
    UIUtil.set_active(self._obj_highlight, self._is_highlight == true)
  end
  if self._icon then
    UIUtil.set_image(self._img_icon_dynamic, self._icon, self:get_load_proxy())
  end
end

return M
