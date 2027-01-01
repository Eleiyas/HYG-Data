local M = G.Class("ItemConfirmWindowBase", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self._is_close = false
  self._is_init = true
  self._tbl_items = nil
  self._title_str = nil
  self._content_str = nil
  self._lst_cur_show_data = nil
  self._left_txt = nil
  self._left_callback = nil
  self._right_txt = nil
  self._right_callback = nil
  self._is_show_close_btn = false
  self._close_callback = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self:refresh_data(self:get_extra_data())
  self:refresh_ui()
end

function M:on_disable()
  base.on_disable(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close_2, pack(self, M._on_btn_close_2_click))
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_right, pack(self, M._on_btn_right_click))
  self:bind_callback(self._btn_left, pack(self, M._on_btn_left_click))
end

function M:_on_btn_close_2_click()
  self:_on_btn_close_click()
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
  if self._close_callback then
    self._close_callback()
  end
end

function M:_on_btn_right_click()
  if self._right_callback then
    self._right_callback()
  end
  self:_on_btn_close_click()
end

function M:_on_btn_left_click()
  if self._left_callback then
    self._left_callback()
  end
  self:_on_btn_close_click()
end

function M:refresh_data(data)
  self._title_str = data.title_txt
  self._content_str = data.content_txt or ""
  self._lst_cur_show_data = data.items or {}
  self._left_txt = data.left_txt
  self._left_callback = data.left_callback
  self._right_txt = data.right_txt
  self._right_callback = data.right_callback
  self._is_show_close_btn = data.is_show_close_btn
  self._close_callback = data.close_callback
  self._enable_dynamic_sprite = data.enable_dynamic_sprite or false
end

function M:refresh_ui()
  local set_text_func
  if self._enable_dynamic_sprite then
    set_text_func = UIUtil.set_text_with_dynamic_sprite
  else
    set_text_func = UIUtil.set_text
  end
  set_text_func(self._txt_title, self._title_str)
  UIUtil.set_active(self._btn_left, string.is_valid(self._left_txt))
  UIUtil.set_active(self._btn_right, string.is_valid(self._right_txt))
  UIUtil.set_active(self._btn_close, self._is_show_close_btn)
  self._btn_close_2.interactable = self._is_show_close_btn
  if string.is_valid(self._left_txt) then
    set_text_func(self._txt_btn_left_title, self._left_txt)
  end
  if string.is_valid(self._right_txt) then
    set_text_func(self._txt_btn_right_title, self._right_txt)
  end
  if not_null(self._txt_content) then
    set_text_func(self._txt_content, self._content_str)
  end
  self:refresh_grid_scroller(#self._lst_cur_show_data)
end

function M:refresh_grid_scroller(item_count)
  if self._is_init then
    self._tbl_items = {}
    self._is_init = false
    self._is_wait_init = true
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self._is_wait_init = false
      if not_null(self.game_obj) then
        self._grid_scroller:Init(pack(self, M.refresh_item), #self._lst_cur_show_data)
      end
    end)
  elseif not self._is_wait_init then
    self._grid_scroller:Init(pack(self, M.refresh_item), item_count)
  end
end

function M:refresh_item(trans, index)
  index = index + 1
  local item_id = trans:GetInstanceID()
  local cls = self._tbl_items[item_id]
  if cls == nil then
    cls = self:add_panel(item_module.item_v2_panel_cls_name, trans)
    self._tbl_items[item_id] = cls
  end
  local item_data = self:get_item_data_at(index)
  if item_data ~= nil then
    cls:set_item_data(item_data.config_id, item_data.num, item_data.server_data)
    cls:bind_item_info_btn(item_data.config_id)
    cls:set_active(true)
  else
    cls:set_active(false)
  end
end

function M:get_item_data_at(index)
  return self._lst_cur_show_data[index]
end

return M
