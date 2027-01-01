local M = G.Class("CookWareItemView", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  self._cookware_id = 0
  if not_null(self._obj_item_v2_basic) then
    local btn = UIUtil.find_button(self._obj_item_v2_basic)
    if not_null(btn) then
      self:bind_callback(btn, pack(self, M._on_click))
    end
  end
end

function M:set_visible(visible)
  UIUtil.set_active(self.trans, visible)
end

function M:refresh(info, _load_proxy)
  local locked = info.locked
  self._cookware_id = info.cookware_id or 0
  if not_null(self._txt_cookware_title) then
    UIUtil.set_text(self._txt_cookware_title, info.title or "")
  end
  if not_null(self._txt_cookware) then
    UIUtil.set_text(self._txt_cookware, info.value or "")
  end
  self:_apply_lock_state(locked)
  local has_cookware = not locked and self._cookware_id > 0
  if not_null(self._obj_item_v2_basic) then
    UIUtil.set_active(self._obj_item_v2_basic, has_cookware)
  end
  if has_cookware then
    self:_refresh_item_icon()
  elseif self._item_cls ~= nil then
    self._item_cls:set_empty()
  end
end

function M:_refresh_item_icon()
  if is_null(self._obj_item_v2_basic) then
    return
  end
  if self._item_cls == nil then
    self._item_cls = self:add_panel(item_module.item_v2_panel_cls_name, self._obj_item_v2_basic)
    self._item_cls:set_use_big_icon(true)
  end
  self._item_cls:set_item_data(self._cookware_id, 0, nil)
end

function M:_on_click()
  if self._cookware_id > 0 then
    item_module:open_item_info_dialog_by_data({
      cfg_id = self._cookware_id,
      owned_num = CsCookModuleUtil.CookwareIsUnlock(self._cookware_id) and 1 or 0
    })
  end
end

function M:_apply_lock_state(locked)
  local sg = self._ui_state_group_lock or self._state_group_lock
  if not_null(sg) then
    sg:SetState(locked and 0 or 1)
  end
end

return M
