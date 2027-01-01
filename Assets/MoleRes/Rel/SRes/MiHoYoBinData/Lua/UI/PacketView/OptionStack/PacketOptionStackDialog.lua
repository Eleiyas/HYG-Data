local M = G.Class("PacketOptionStackDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/OptionStack/PacketOptionStackDialog"
  self.config.type = EUIType.Dialog
  self._is_init = true
  self._stack_data = nil
  self._tbl_item_id = nil
  self._item_cls_cache = nil
  self._locked_guids = nil
  self._btn_ok_callback = nil
  self._all_item_guids = nil
  self._all_item_data = nil
  self._tbl_cur_multi_item = nil
  self._last_select_index = -1
  self._is_select_min_value = false
  self._is_show_sell_coin = false
  self._max_select_num = 0
  self._cur_discount = 1
  self._max_value = 0
  self._min_value = 0
  self._cur_item_select_type = back_bag_module.packet_item_select_type.one_selected
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
  self._grid_scroller:Close()
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_no, pack(self, self.close_self))
  self:bind_callback(self._btn_yes, pack(self, M._on_btn_yes_click))
end

function M:_on_btn_yes_click()
  self:close_self()
  if self._btn_ok_callback then
    self._btn_ok_callback(self._tbl_cur_multi_item)
  end
end

function M:_refresh()
  self._max_value = 0
  self._min_value = 0
  self._last_select_index = -1
  local extra_data = self:get_extra_data()
  self._stack_data = extra_data.stack_data
  self._cur_discount = extra_data.cur_discount or 1
  self._btn_ok_callback = extra_data.btn_ok_callback
  self._locked_guids = extra_data.locked_guids or {}
  self._cur_item_select_type = extra_data.item_select_type
  self._max_select_num = extra_data.max_select_num or 9999999999
  self._is_show_sell_coin = extra_data.is_show_sell_coin or false
  self._is_select_min_value = extra_data.is_select_min_value or false
  self._tbl_cur_multi_item = table.shallow_copy(extra_data.select_items or {})
  if self._stack_data then
    self:_refresh_item_guids()
    self:_refresh_grid_scroller()
  end
  UIUtil.set_active(self._trans_sell_coin_item, self._is_show_sell_coin)
end

function M:_refresh_item_guids()
  CsPacketModuleUtil.StackSortByPrice(self._stack_data)
  self._all_item_guids = list_to_table(self._stack_data.SourceGuids)
  for _, data in pairs(self._all_item_data or {}) do
    data.item_select_type = self._cur_item_select_type
  end
end

function M:_refresh_grid_scroller()
  local max_num = #self._all_item_guids
  if self._cur_item_select_type == back_bag_module.packet_item_select_type.one_selected then
    if table.count(self._tbl_cur_multi_item) <= 0 then
      if self._is_select_min_value then
        self._last_select_index = #self._all_item_guids
      else
        self._last_select_index = 1
      end
      self._tbl_cur_multi_item[self._all_item_guids[self._last_select_index]] = 1
    else
      for i, guid in ipairs(self._all_item_guids) do
        if self._tbl_cur_multi_item[guid] then
          self._last_select_index = i
        end
      end
    end
  end
  self:_refresh_min_and_max_value()
  if self._is_init then
    self._tbl_item_id = {}
    self._all_item_data = {}
    self._item_cls_cache = {}
    self._grid_scroller:Init(pack(self, M._refresh_item), max_num)
    self._is_init = false
  else
    if max_num ~= table.count(self._all_item_data) then
      self._tbl_item_id = {}
      self._all_item_data = {}
    end
    self._grid_scroller:ReLoad(pack(self, M._refresh_item), max_num)
  end
  self:_refresh_sell_coin_ui()
  self:_refresh_size_and_btn_ui()
  for index, guid in ipairs(self._all_item_guids) do
    if self:get_item_select_state_by_guid(guid) then
      self:_update_bag_item_parent_pos(index)
      break
    end
  end
end

function M:_refresh_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local cls = self._item_cls_cache[instance_id]
  self._tbl_item_id[index] = instance_id
  if cls == nil then
    cls = self:add_panel("UI/PacketView/OptionStack/StackItem", trans)
    self:bind_callback(cls:get_btn(), function()
      self:_item_btn_click(cls:get_index())
    end)
    self._item_cls_cache[instance_id] = cls
  end
  local item_data = self:_get_item_by_index(index)
  cls:set_extra_data(item_data)
  cls:refresh()
end

function M:_get_item_by_index(index)
  index = index or 0
  local guid = self._all_item_guids[index]
  if is_null(self._all_item_data[guid]) then
    self._all_item_data[guid] = self:_init_item_extra_data(index)
  end
  local item_data = self._all_item_data[guid]
  item_data.is_lock = not is_null(self._locked_guids[item_data.guid])
  item_data.is_new_tag_visible = not_null(item_data.server_data) and CsPacketModuleUtil.IsNewTagVisible(item_data.server_data.ConFigID)
  return item_data
end

function M:_init_item_extra_data(index)
  local item_data = {}
  item_data.index = index
  item_data.is_show_new_tag = true
  item_data.item_select_type = self._cur_item_select_type
  item_data.guid = self._all_item_guids[index] or 0
  item_data.server_data = back_bag_module:get_item_by_guid(item_data.guid)
  return item_data
end

function M:_item_btn_click(index)
  if is_null(index) or index <= 0 then
    return
  end
  if self._cur_item_select_type == back_bag_module.packet_item_select_type.one_selected then
    if not self:_refresh_one_selected_item(index) then
      return
    end
  elseif self._cur_item_select_type == back_bag_module.packet_item_select_type.multi_selected and not self:_refresh_multi_selected_item(index) then
    return
  end
  self:_refresh_sell_coin_ui()
  self:_refresh_size_and_btn_ui()
end

function M:_refresh_one_selected_item(index)
  local cls_data = self:_get_item_data_by_index(index)
  if is_null(cls_data) or is_null(cls_data.server_data) then
    return false
  end
  if self:get_item_select_state_by_guid(cls_data.guid) then
    self._tbl_cur_multi_item[cls_data.guid] = nil
    self._last_select_index = -1
  else
    self._tbl_cur_multi_item[cls_data.guid] = cls_data.server_data.Count
    self:set_last_cls_select_state()
    self._last_select_index = index
    self:_refresh_min_and_max_value()
  end
  local cls = self:_get_item_cls_by_index(index)
  if not_null(cls) then
    cls:refresh_select()
  end
  return true
end

function M:_refresh_multi_selected_item(index)
  local cls_data = self:_get_item_data_by_index(index)
  if is_null(cls_data) or is_null(cls_data.server_data) then
    return false
  end
  if self:get_item_select_state_by_guid(cls_data.guid) then
    self._tbl_cur_multi_item[cls_data.guid] = nil
  else
    if table.count(self._tbl_cur_multi_item) >= self._max_select_num then
      return false
    end
    self._tbl_cur_multi_item[cls_data.guid] = cls_data.server_data.Count
  end
  self:_refresh_min_and_max_value()
  local cls = self:_get_item_cls_by_index(index)
  if not_null(cls) then
    cls:refresh_select()
  end
  return true
end

function M:_refresh_min_and_max_value()
  if self._cur_item_select_type == back_bag_module.packet_item_select_type.one_selected then
    local guid = self._all_item_guids[self._last_select_index]
    local item = back_bag_module:get_item_by_guid(guid)
    self._max_value = item_module:get_item_sell_price(item)
    self._min_value = self._max_value
  elseif self._cur_item_select_type == back_bag_module.packet_item_select_type.multi_selected then
    local max_guid, min_guid
    for _, guid in ipairs(self._all_item_guids) do
      if self._tbl_cur_multi_item[guid] and self._tbl_cur_multi_item[guid] > 0 then
        max_guid = max_guid or guid
        min_guid = guid
      end
    end
    if max_guid then
      local item = back_bag_module:get_item_by_guid(max_guid)
      self._max_value = item_module:get_item_sell_price(item)
      if max_guid == min_guid then
        self._min_value = self._max_value
      else
        item = back_bag_module:get_item_by_guid(min_guid)
        self._min_value = item_module:get_item_sell_price(item)
      end
    end
  end
end

function M:set_last_cls_select_state()
  local last_index = self._last_select_index
  local last_cls = self:_get_item_cls_by_index(last_index)
  local last_cla_data = self:_get_item_data_by_index(last_index)
  if not is_null(last_cla_data) then
    self._tbl_cur_multi_item[last_cla_data.guid] = nil
  end
  if not is_null(last_cls) then
    last_cls:refresh_select()
  end
end

function M:_refresh_size_and_btn_ui()
  self._btn_yes.interactable = table.count(self._tbl_cur_multi_item) > 0
end

function M:_get_item_cls_by_index(index)
  local item_id = self._tbl_item_id[index]
  if item_id == nil then
    return
  end
  return self._item_cls_cache[item_id]
end

function M:_get_item_data_by_index(index)
  local guid = self._all_item_guids[index]
  if guid == nil then
    return
  end
  return self._all_item_data[guid]
end

function M:_update_bag_item_parent_pos(index)
  self._grid_scroller:MoveTo(index)
  self._grid_scroller:RefreshCurrent()
end

function M:_refresh_sell_coin_ui()
  if not self._is_show_sell_coin then
    return
  end
  local all_price = 0
  for item_guid, num in pairs(self._tbl_cur_multi_item) do
    all_price = all_price + CsPacketModuleUtil.GetItemPrice(item_guid) * num
  end
  all_price = all_price * self._cur_discount
  item_module:set_item_icon(self._img_coin_icon, back_bag_module.coin_type.gold, nil, nil, self:get_load_proxy())
  UIUtil.set_text(self._txt_coin_num, TextMapFormatUtil.FormatInteger(all_price))
end

function M:get_item_select_state_by_guid(guid)
  return not is_null(self._tbl_cur_multi_item[guid]) and self._tbl_cur_multi_item[guid] > 0
end

return M
