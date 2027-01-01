local M = G.Class("DIYHandbookTabItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  local extra_data = self:get_extra_data() or {}
  self._on_click = extra_data.on_click
  self:bind_callback(self._tog, function(is_on)
    if is_on and self._on_click then
      self._on_click(self)
    end
  end)
end

function M:set_data(id, icon_path)
  self.id = id
  UIUtil.set_image(self._img_select_icon, icon_path, self:get_load_proxy())
  UIUtil.set_image(self._img_unselect_icon, icon_path, self:get_load_proxy())
  self:refresh_red_point(RedPointType.None)
end

function M:set_select(is_select)
  if not_null(self._tog) then
    self._tog:SetIsOnWithoutNotify(is_select or false)
  end
end

function M:refresh_red_point(red_point_type)
  if is_null(self._red_point) then
    return
  end
  self._red_point:ShowRedPoint(red_point_type or RedPointType.None)
end

return M
