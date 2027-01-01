local M = G.Class("StarExploreIslandIcon", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  self._tog = UIUtil.find_cmpt(self.trans, nil, typeof(Toggle))
  if not is_null(self._tog) then
    self._tog:SetIsOnWithoutNotify(false)
    self:bind_callback(self._tog, function(is_on)
      if self._on_toggle_changed ~= nil then
        self._on_toggle_changed(is_on, self._data, self)
      end
    end)
  end
end

function M:set_toggle_callback(callback)
  self._on_toggle_changed = callback
end

function M:set_data(data)
  self._data = data or {}
  UIUtil.set_image(self._img_icon, self._data.iconPath, self:get_load_proxy())
  local is_clickable = self._data.isClickable == true
  if not is_null(self._ui_state_click) then
    self._ui_state_click:SetState(is_clickable and 0 or 1)
  end
  if not is_null(self._ui_state_complete) then
    self._ui_state_complete:SetState(self._data.isCollectComplete and 1 or 0)
  end
  if not is_null(self._tog) then
    self._tog:SetIsOnWithoutNotify(false)
    self._tog.interactable = is_clickable
  end
end

function M:set_selected(is_on)
  if not is_null(self._tog) then
    self._tog:SetIsOnWithoutNotify(is_on)
  end
end

return M
