local M = G.Class("WorldEditorEntityLv2TabItem", G.UIBase)
local base = G.UIBase

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._toggle, pack(self, M._on_toggle_click))
end

function M:refresh_view()
  self:set_active(self._extra_data ~= nil)
  if not self._extra_data then
    return
  end
  local info = self._extra_data
  UIUtil.set_image(self._icon_select, info.iconPath, self:get_load_proxy())
  UIUtil.set_image(self._icon_unselect, info.iconPath, self:get_load_proxy())
  UIUtil.set_text(self._txt_name, info.name)
end

function M:_on_toggle_click(is_on)
  if is_on then
    self._animator:SetTrigger("click")
    self.holder:set_select_lv2_tab(self._extra_data)
  else
    self._animator:SetTrigger("out")
  end
end

function M:set_select(is_select)
  if self._toggle.isOn ~= is_select then
    self._toggle.isOn = is_select
  else
    self:_on_toggle_click(is_select)
  end
end

function M:set_toggle_interactable(interactable)
  self._toggle.interactable = interactable
  self._toggle.enabled = interactable
end

function M:is_selectable()
  return self._extra_data ~= nil and self._toggle.interactable
end

function M:get_tab_info()
  return self._extra_data
end

return M
