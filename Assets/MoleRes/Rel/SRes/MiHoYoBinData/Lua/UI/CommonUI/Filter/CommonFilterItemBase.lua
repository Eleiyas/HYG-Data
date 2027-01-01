local M = G.Class("CommonFilterItemBase", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._tog, pack(self, M._on_toggle_change))
end

function M:refresh(item_data, is_on, on_change)
  self._key = item_data.key
  self._on_change = on_change
  self:set_on(is_on)
  self:on_refresh(item_data)
end

function M:on_refresh(item_data)
end

function M:get_key()
  return self._key
end

function M:is_on()
  return self._tog.isOn
end

function M:set_on(is_on)
  self._tog:SetIsOnWithoutNotify(is_on == true)
end

function M:_on_toggle_change(is_on)
  if self._on_change then
    self._on_change(self, is_on == true)
  end
end

return M
