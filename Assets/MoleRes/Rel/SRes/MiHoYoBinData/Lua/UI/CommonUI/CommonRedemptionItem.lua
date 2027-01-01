local M = G.Class("CommonRedemptionItem", G.UIBase)
local base = G.UIBase

function M:init()
  base.init(self)
  self._data = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_destroy()
  self._data = nil
  base.on_destroy(self)
end

function M:_add_ui_listener()
  if not_null(self._btn_circle_s_dark) then
    self:bind_callback(self._btn_circle_s_dark, pack(self, M._on_btn_jump_click))
  end
end

function M:set_data(data)
  if data == nil then
    return
  end
  self._data = data
  self:_refresh_icon(data.item_id)
  if not_null(self._textex) then
    UIUtil.set_text(self._textex, data.item_desc or "")
  end
  self:set_double_tips(data.show_double)
end

function M:set_double_tips(show)
  if is_null(self._obj_double_tips) then
    return
  end
  UIUtil.set_active(self._obj_double_tips, show == true)
end

function M:_refresh_icon(item_id)
  if is_null(self._img_coin_icon) then
    return
  end
  local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), item_id)
  if is_null(item_cfg) or not string.is_valid(item_cfg.icon) then
    return
  end
  UIUtil.set_image(self._img_coin_icon, item_cfg.icon, self:get_load_proxy())
end

function M:_on_btn_jump_click()
  if self._data == nil then
    return
  end
  if type(self._data.on_jump_click) == "function" and not self._data.on_jump_click() then
    return
  end
  if type(self._data.on_jump) == "function" then
    self._data.on_jump()
  end
end

return M
