local M = G.Class("SellItemConfirmDialog", "UI/ConfirmView/ItemConfirmWindowBase")
local base = G.ItemConfirmWindowBase

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/ConfirmView/SellItemConfirmDialog"
  self.config.type = EUIType.Dialog
  self._coin_type = 0
  self._all_price = 0
  self._is_npc_cloth = false
  self._reward_item_id = nil
  self._has_protected_item = false
  self._item_data = {}
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:refresh_data(data)
  base.refresh_data(self, data)
  self._has_protected_item = false
  for _, item_data in ipairs(self._lst_cur_show_data) do
    if item_data.server_data.isShowProtectedTag then
      self._has_protected_item = true
      break
    end
  end
  table.sort(self._lst_cur_show_data, function(a, b)
    if a.server_data.isShowProtectedTag and not b.server_data.isShowProtectedTag then
      return true
    elseif not a.server_data.isShowProtectedTag and b.server_data.isShowProtectedTag then
      return false
    end
    return a.server_data.StackGuid < b.server_data.StackGuid
  end)
  self._coin_type = data.coin_type
  self._all_price = data.all_price
  self._is_npc_cloth = data.is_npc_cloth == true
  self._reward_item_id = data.reward_item_id
end

function M:refresh_ui()
  local set_text_func = self._enable_dynamic_sprite and UIUtil.set_text_with_dynamic_sprite or UIUtil.set_text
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
  UIUtil.set_active(self._obj_protected_title, self._has_protected_item)
  if self._has_protected_item then
    set_text_func(self._txt_protected_title, self._title_str)
  end
  self:refresh_grid_scroller(#self._lst_cur_show_data)
  if self._state_group_npc and not is_null(self._state_group_npc) then
    self._state_group_npc:SetState(self._is_npc_cloth and 1 or 0)
  end
  item_module:set_item_icon(self._img_coin, self._reward_item_id or self._coin_type, nil, nil, self:get_load_proxy())
  UIUtil.set_text(self._txt_all_price, self._all_price or 0)
end

function M:get_item_data_at(index)
  local data = base.get_item_data_at(self, index)
  if is_null(data) then
    return
  end
  table.clear(self._item_data)
  self._item_data.config_id = data.server_data.ConfigId
  self._item_data.num = data.num
  self._item_data.server_data = back_bag_module:get_item_by_guid(data.server_data.FirstGuid)
  self._item_data.is_protected = data.server_data.isShowProtectedTag
  return self._item_data
end

function M:refresh_grid_scroller(item_count)
  if self._is_init then
    self._tbl_items = {}
    self._is_init = false
    self._is_wait_init = true
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self._is_wait_init = false
      if not_null(self.game_obj) then
        Canvas.ForceUpdateCanvases()
        LayoutRebuilder.ForceRebuildLayoutImmediate(self._grid_scroller.transform.parent)
        self._grid_scroller:Init(pack(self, M.refresh_item), #self._lst_cur_show_data)
        self._grid_scroller:MoveTo(0)
      end
    end)
  elseif not self._is_wait_init then
    self._grid_scroller:ReLoad(pack(self, M.refresh_item), item_count)
    self._grid_scroller:MoveTo(0)
  end
end

function M:refresh_item(trans, index)
  base.refresh_item(self, trans, index)
  local cls = self._tbl_items[trans:GetInstanceID()]
  local item_data = self:get_item_data_at(index + 1)
  if not_null(cls) then
    cls:set_important(not_null(item_data) and item_data.is_protected)
  end
end

return M
