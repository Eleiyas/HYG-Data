local M = G.Class("CommonSortDialog", G.UIWindow)
local base = G.UIWindow
local sort_item_cls = "UI/CommonUI/CommonSortItem"
local pin_ratio_x = {
  [0] = 0,
  [1] = 0.5,
  [2] = 1
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CommonUI/CommonSortDialog"
  self.config.type = EUIType.Dialog
  self._options = {}
  self._items = {}
  self._selected_index = 1
  self._on_selected = nil
  self._show_order = false
  self._is_descending = false
  self._on_close = nil
end

function M:on_create()
  base.on_create(self)
  self:bind_close_btn(self._btn_close_area)
  if not_null(self._obj_item) then
    UIUtil.set_active(self._obj_item, false)
  end
  self:bind_callback(self._tog_02, function(is_on)
    self:_on_order_changed(is_on == true)
  end)
end

function M:on_enable()
  base.on_enable(self)
  local data = self:get_extra_data()
  self:refresh_data(data)
  self:_align_to_target(data and data.align_target, data and data.offset, data and data.pos_state)
  self:refresh_ui()
end

function M:_align_to_target(align_target, offset, pos_state)
  if is_null(align_target) then
    return
  end
  local state = pos_state or 0
  self._state_group_pos:SetState(state)
  local ratio_y = state <= 2 and 1 or 0
  local ratio_x = pin_ratio_x[state % 3] or 0.5
  local pos = CsUIUtil.CalculateCanvasLocalPosition(align_target, UIManagerInstance.canvas_rect, ratio_x, ratio_y)
  local pos_x, pos_y = pos.x, pos.y
  if not_null(offset) then
    pos_x = pos_x + offset.x
    pos_y = pos_y + offset.y
  end
  self._trans_list.anchoredPosition = CS.UnityEngine.Vector2(pos_x, pos_y)
end

function M:on_close()
  base.on_close(self)
  if self._on_close ~= nil then
    local callback = self._on_close
    self._on_close = nil
    callback()
  end
end

function M:on_destroy()
  self._options = {}
  self._items = {}
  self._on_selected = nil
  self._on_close = nil
  base.on_destroy(self)
end

function M:refresh_data(data)
  self._options = data and data.options or {}
  self._selected_index = data and data.selected_index or 1
  self._on_selected = data and data.on_selected or nil
  self._show_order = data ~= nil and data.show_order == true
  self._is_descending = data ~= nil and data.is_descending == true
  self._on_close = data and data.on_close or nil
end

function M:refresh_ui()
  self:_ensure_items(#self._options)
  for i = 1, #self._items do
    local function on_click()
      self:_on_item_selected(i)
    end
    
    self._items[i]:render(self._options[i], i == self._selected_index, on_click)
  end
  self:_refresh_order_ui()
end

function M:_refresh_order_ui()
  if not_null(self._trans_content2) then
    UIUtil.set_active(self._trans_content2, self._show_order)
  end
  if not self._show_order then
    return
  end
  if not_null(self._tog_01) then
    self._tog_01:SetIsOnWithoutNotify(not self._is_descending)
  end
  if not_null(self._tog_02) then
    self._tog_02:SetIsOnWithoutNotify(self._is_descending)
  end
end

function M:_ensure_items(count)
  for i = #self._items + 1, count do
    if is_null(self._obj_item) or is_null(self._trans_parent_togs) then
      Logger.LogError("CommonSortDialog:_ensure_items _obj_item or _trans_parent_togs is null")
      return
    end
    local trans = self._trans_parent_togs:AddChildFromPrefab(self._obj_item.transform, tostring(i))
    UIUtil.set_active(trans, true)
    self._items[i] = self:add_panel(sort_item_cls, trans.gameObject)
  end
end

function M:_on_item_selected(index)
  local option = self._options[index]
  if option == nil then
    return
  end
  self._selected_index = index
  if self._on_selected ~= nil then
    self._on_selected(option.value, index, self._is_descending)
  end
  self:close_self()
end

function M:_on_order_changed(is_descending)
  if self._is_descending == is_descending then
    return
  end
  self._is_descending = is_descending
  if self._on_selected == nil then
    return
  end
  local option = self._options[self._selected_index]
  self._on_selected(option ~= nil and option.value or nil, self._selected_index, self._is_descending)
end

return M
