local M = G.Class("HairDyeingFlowerFilterItem", G.UIBase)
local base = G.UIBase

function M:init()
  base.init(self)
  self._key = nil
  self._on_change = nil
end

function M:on_create()
  base.on_create(self)
  if not is_null(self._tog_color) then
    self:bind_callback(self._tog_color, pack(self, M._on_toggle))
  end
end

function M:refresh(data)
  self._key = data.key
  self:set_selected_without_notify(data.is_on == true)
  if not is_null(self._img_color) then
    if string.is_valid(data.icon_path) then
      UIUtil.set_image(self._img_color, data.icon_path, self:get_load_proxy())
    elseif data.color then
      UIUtil.set_image_color(self._img_color, data.color)
    end
  end
  local has_count = data.count ~= nil and data.count > 0
  if not is_null(self._txt_num) then
    UIUtil.set_active(self._txt_num, has_count)
    if has_count then
      UIUtil.set_text(self._txt_num, tostring(data.count))
    end
  end
  if not_null(self._trans_num_bg) then
    UIUtil.set_active(self._trans_num_bg, has_count)
  end
end

function M:set_key(key)
  self._key = key
end

function M:get_key()
  return self._key
end

function M:set_selected_without_notify(is_on)
  if is_null(self._tog_color) then
    return
  end
  if self._tog_color.SetIsOnWithoutNotify ~= nil then
    self._tog_color:SetIsOnWithoutNotify(is_on == true)
  else
    self._tog_color.isOnValue = is_on == true
  end
end

function M:_on_toggle(is_on)
  if not self._on_change then
    return
  end
  self._on_change(self._key, is_on == true)
end

function M:set_on_change(callback)
  self._on_change = callback
end

return M
