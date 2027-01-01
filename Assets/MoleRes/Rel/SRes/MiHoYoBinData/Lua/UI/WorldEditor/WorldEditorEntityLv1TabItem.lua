local M = G.Class("WorldEditorEntityLv1TabItem", G.UIBase)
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
  UIUtil.set_text(self._txt_select, info.name)
  UIUtil.set_text(self._txt_unselect, info.name)
end

function M:_on_toggle_click(is_on)
  if is_on then
    if self:_try_block_star_blueprint_tab() then
      return
    end
    self._animator:SetTrigger("click")
    self.holder:set_select_lv1_tab(self._extra_data)
  else
    self._animator:SetTrigger("out")
  end
end

function M:_try_block_star_blueprint_tab()
  if self._extra_data == nil or self._extra_data.id ~= world_editor_module.lv1_tab.blueprint then
    return false
  end
  if not blueprint_habitat_module:is_habitat_blocked() then
    return false
  end
  self._toggle.isOnValue = false
  self.holder:restore_selected_lv1_tab_visual()
  blueprint_habitat_module:try_block_habitat_with_tip()
  return true
end

function M:force_toggle_visual(is_on)
  self._toggle.isOnValue = is_on
  if is_on then
    self._animator:SetTrigger("click")
  end
end

function M:set_select(is_select)
  if not self._toggle.isOn then
    self._toggle.isOn = is_select
  else
    self:_on_toggle_click(true)
  end
end

function M:set_toggle_interactable(interactable)
  self._toggle.interactable = interactable
  self._toggle.enabled = interactable
end

function M:is_selectable()
  return self._extra_data ~= nil and self._toggle.interactable
end

return M
