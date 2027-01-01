local M = G.Class("TVShoppingTopTab", G.UIBase)
local base = G.UIBase

function M:on_create()
  base.on_create(self)
  local extra = self:get_extra_data() or {}
  self._parent_binder = extra.binder
  if not self._has_binder then
    self._toggle_ex = UIUtil.find_toggle_ex(self.trans, "")
    self._txt_title = UIUtil.find_text(self.trans, "txt_title")
    self._obj_time_limit = UIUtil.find_gameobject(self.trans, "Icon_TimeLimit")
  end
  if not_null(self._toggle_ex) and self._parent_binder then
    self._parent_binder:BindViewCallback(self._toggle_ex, pack(self, M._on_toggle_changed))
  end
end

function M:_on_toggle_changed(is_on)
  if is_on and self._on_click then
    self._on_click(self._tab_data)
  end
end

function M:refresh_data(tab_type, tab_data, on_click)
  self._tab_type = tab_type
  self._tab_data = tab_data
  self._on_click = on_click
  if not_null(self._txt_title) then
    UIUtil.set_text(self._txt_title, tab_data.name or "")
  end
  self:refresh_red_dot()
end

function M:get_main_tab_id()
  return self._tab_data and self._tab_data.id or nil
end

function M:refresh_red_dot()
  local has_red = self._tab_data ~= nil and tvshop_module:main_tab_has_new_item(self._tab_type, self._tab_data.id)
  if not_null(self._red_point) then
    self._red_point:ShowRedPoint(has_red and RedPointType.NewRp or RedPointType.None)
  end
  if not_null(self._obj_time_limit) then
    local is_event = self._tab_data ~= nil and self._tab_data.is_event == true
    UIUtil.set_active(self._obj_time_limit, is_event and not has_red)
  end
end

function M:set_toggle_ison(is_on)
  if not_null(self._toggle_ex) then
    self._toggle_ex.isOn = is_on
  end
end

return M
