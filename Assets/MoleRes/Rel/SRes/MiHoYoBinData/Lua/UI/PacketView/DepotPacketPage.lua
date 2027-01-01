local M = G.Class("DepotPacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow
local SelectType = {
  None = 0,
  Bag = 1,
  Depot = 2
}
local DetailShowType = {Hide = 1, Show = 2}
local DetailShowType2Offset = {
  [DetailShowType.Hide] = -830,
  [DetailShowType.Show] = -1280
}
local DetailState = {
  Hide = 0,
  Empty = 1,
  Show = 2
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/DepotPacketPage"
  self.config.type = EUIType.Page
  self.config.scene_prefab_path = "UI/UIBackgroundScene"
  self._is_close = false
  self.bag_show_type = back_bag_module.bag_show_type.depot_bag
  self.cur_item_select_type = back_bag_module.packet_item_select_type.has_arrow_one_selected
  self._cur_warehouse_type = nil
  self._sort_type = nil
  self._select_type = SelectType.None
  self._detail_show_type = DetailShowType.Show
  self._cur_show_datas = nil
  self._all_togs = nil
  self._all_depot_items = nil
  self._cur_select_index = 0
  self._all_item_id = nil
  self._cur_select_bag_item_data = nil
  self._tbl_cur_multi_item = {}
  self._guid2index = {}
end

function M:on_create()
  base.on_create(self)
  self:_init_bag_type_togs()
  self:_init_sort_panel()
  self:_add_ui_listener()
  UIUtil.set_text_by_id(self._txt_tips, "Stock_DoubleClick")
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  if self._cur_warehouse_type ~= nil then
    self._cur_warehouse_type = nil
  end
  self._all_togs[warehouse_module.warehouse_item_type.all].tog.isOn = true
  self:_on_tog_warehouse_type_click(warehouse_module.warehouse_item_type.all)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaUpdateDepotData, function(change_data)
    if is_null(change_data) then
      self:_refresh_depot()
      return
    end
    local add_items = list_to_table(change_data.addItems)
    local del_items = list_to_table(change_data.delItems)
    local change_items = dic_key_to_list_table(change_data.changeItems)
    local transfer_effect_dict = {}
    for _, item in ipairs(del_items) do
      local index = self._guid2index[item.GUID]
      if index and 0 < index then
        self._cur_show_datas[index] = nil
        self._guid2index[item.GUID] = nil
      end
    end
    for _, item in ipairs(change_items) do
      local index = self._guid2index[item.GUID]
      if index and 0 < index and warehouse_module:check_item_type_show(item.cfg.bagtype, self._cur_warehouse_type) then
        self._cur_show_datas[index] = item
      else
        transfer_effect_dict[item.cfg.bagtype] = true
      end
    end
    local add_index = 1
    while 0 < #add_items do
      local item = table.remove(add_items, 1)
      if warehouse_module:check_item_type_show(item.cfg.bagtype, self._cur_warehouse_type) then
        while not_null(self._cur_show_datas[add_index]) and add_index <= CsWarehouseModuleUtil.WarehouseMaxNum do
          add_index = add_index + 1
        end
        self._cur_show_datas[add_index] = item
        self._guid2index[item.GUID] = add_index
      else
        transfer_effect_dict[item.cfg.bagtype] = true
      end
    end
    self:_refresh_depot_ui()
    self:_show_transfer_effect(transfer_effect_dict)
  end)
  self:add_evt_listener(EventID.UpdateWarehouseMaxNum, function()
    self:_refresh_depot_num_ui()
  end)
  self:add_evt_listener(EventID.OnSortBagRsp, function()
    self:refresh_data_by_back_pack_type(self.common_bag_panel:get_cur_tog_type())
    self:refresh_btn()
    self:reload_bag()
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Bag_Tips_ArrangeDone"))
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.sort_packet_success, "SortPacketSuccess", {
      back_pack_type = self.common_bag_panel:get_cur_tog_type()
    })
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_transfer, pack(self, M._on_btn_transfer_click))
  self:bind_callback(self._btn_fold, pack(self, M._on_btn_fold_click))
  self:bind_callback(self._slider_num, pack(self, M._on_slider_num_change))
  self:bind_callback(self._btn_add, pack(self, self._on_btn_add_click))
  self:bind_callback(self._btn_subtract, pack(self, self._on_btn_subtract_click))
  self:bind_callback(self._btn_merge, pack(self, self._on_btn_merge_clik))
  self:bind_callback(self._btn_sort, pack(self, self._on_btn_sort_clik))
end

function M:_init_bag_type_togs()
  self._all_togs = {}
  for i = 0, self._trans_tog_parent.childCount - 1 do
    local index = i + 1
    if warehouse_module.warehouse_show_order[index] ~= nil then
      do
        local trans = self._trans_tog_parent:GetChild(i)
        local toggle = UIUtil.find_toggle_ex(trans)
        self:bind_callback(toggle, function(is_on)
          if is_on then
            self:_on_tog_warehouse_type_click(warehouse_module.warehouse_show_order[index])
          end
        end)
        self._all_togs[warehouse_module.warehouse_show_order[index]] = {
          index = index,
          tog = toggle,
          anim = UIUtil.find_animation(trans, "unselect")
        }
      end
    end
  end
end

function M:_init_sort_panel()
  local sort_data = {}
  for _, v in ipairs(warehouse_module.warehouse_sort_type_list) do
    table.insert(sort_data, {
      sort_type = v,
      name = warehouse_module.warehouse_sort_type_txt[v]
    })
  end
  self._sort_panel = self:add_panel(item_module.sort_panel, self._item_sort_panel.transform)
  self._sort_panel:refresh(sort_data, function(sort_type)
    self:_on_sort_type_item_click(sort_type)
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
end

function M:_on_btn_transfer_click()
  if self._select_type == SelectType.Depot then
    local data = self._cur_show_datas and self._cur_show_datas[self._cur_select_index]
    if not data then
      return
    end
    local items_for_move = {
      [data.GUID] = self._slider_num.value
    }
    local items_for_check = {
      [data.ConFigID] = self._slider_num.value
    }
    warehouse_module:get_item_from_warehouse_req(items_for_move, items_for_check)
  elseif self._select_type == SelectType.Bag then
    if is_null(self._cur_select_bag_item_data) then
      return
    end
    local data = self._cur_select_bag_item_data.server_data
    local items_for_move = {
      [data.GUID] = self._slider_num.value
    }
    local items_for_check = {
      [data.ConFigID] = self._slider_num.value
    }
    warehouse_module:add_item_to_warehouse_req(warehouse_module.add_item_to_warehouse_type.home, items_for_move, items_for_check)
  end
end

function M:_on_btn_fold_click()
  self:_set_detail_show_type(self._detail_show_type == DetailShowType.Hide and DetailShowType.Show or DetailShowType.Hide)
end

function M:_on_slider_num_change(value)
  value = math.tointeger(value)
  UIUtil.set_text(self._txt_slider_num, value)
  self:_set_slider_btn_interactable()
end

function M:_on_btn_add_click()
  self._slider_num.value = self._slider_num.value + 1
end

function M:_on_btn_subtract_click()
  self._slider_num.value = self._slider_num.value - 1
end

function M:_on_btn_merge_clik()
  local items_for_move = {}
  local items_for_check = {}
  local item_list = {}
  for guid, item in pairs(CsPacketModuleUtil.GetAllPacketItems()) do
    if CsWarehouseModuleUtil.GetWarehouseItemNumByCfgId(item.ConFigID) > 0 then
      items_for_move[guid] = item.Count
      items_for_check[item.ConFigID] = (items_for_check[item.ConFigID] or 0) + item.Count
      table.insert(item_list, {
        server_data = item,
        num = item.Count
      })
    end
  end
  if not next(items_for_move) then
    UIUtil.show_tips_by_text_id("Stock_QuickMove_Nothing")
    return
  end
  common_ui_module:show_item_confirm_dialog(UIUtil.get_text_by_id("Stock_QuickTransConfirm_Tips"), item_list, UIUtil.get_text_by_id("Stock_QuickTransConfirm_Cancle"), nil, UIUtil.get_text_by_id("Stock_QuickTransConfirm_OK"), function()
    warehouse_module:add_item_to_warehouse_req(warehouse_module.add_item_to_warehouse_type.home, items_for_move, items_for_check)
  end, true, nil)
end

function M:_on_btn_sort_clik()
  if CsPacketModuleUtil.GetItemCountByBackPackType(self.common_bag_panel:get_cur_tog_type()) <= 0 then
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Bag_Tips_ArrangeEmpty"))
    return
  end
  CsPacketModuleUtil.SendSortBagReq(self.common_bag_panel:get_cur_tog_type())
  self:_refresh_depot()
end

function M:_on_sort_type_item_click(sort_type)
  self._sort_type = sort_type
  self._cur_show_datas = warehouse_module:sort_warehouse_item(sort_type, self._cur_show_datas)
  self:_refresh_grid_scroller()
end

function M:_on_tog_warehouse_type_click(warehouse_type)
  if self._cur_warehouse_type == warehouse_type then
    return
  end
  self._cur_warehouse_type = warehouse_type
  self:_set_cur_tog_type_txt(warehouse_type)
  self:_refresh_depot()
end

function M:refresh()
  base.refresh(self)
end

function M:refresh_data()
  base.refresh_data(self)
end

function M:refresh_ui()
  base.refresh_ui(self)
end

function M:_refresh_depot()
  self:_refresh_depot_data()
  self:_refresh_depot_ui()
end

function M:_refresh_depot_data()
  self._cur_show_datas = warehouse_module:get_warehouse_items_by_warehouse_item_type(self._cur_warehouse_type)
  self._cur_show_datas = warehouse_module:sort_warehouse_item(self._sort_type or warehouse_module.warehouse_sort_type.bag_type, self._cur_show_datas)
  for index, item in ipairs(self._cur_show_datas) do
    self._guid2index[item.GUID] = index
  end
end

function M:_refresh_depot_ui()
  self:_refresh_grid_scroller()
  self:_refresh_depot_num_ui()
end

function M:_refresh_depot_num_ui()
  UIUtil.set_text(self._txt_depot_num, string.format("%s/%s", warehouse_module:get_cur_warehouse_num(), CsWarehouseModuleUtil.WarehouseMaxNum))
end

function M:_show_transfer_effect(show_types)
  for show_type, _ in pairs(show_types) do
    if not warehouse_module:check_item_type_show(show_type, self._cur_warehouse_type) then
      local warehouse_type = warehouse_module.bag_type2warehous_item_type[show_type]
      local tog = self._all_togs[warehouse_type] or self._all_togs[warehouse_module.warehouse_item_type.other]
      tog.anim:Play()
      UIUtil.set_active(self._trans_fx_tog, true)
      self._trans_fx_tog:SetParentAndReset(UIUtil.find_trans(tog.tog))
      for i = 0, UIUtil.find_trans(self._trans_fx_tog).childCount - 1 do
        CsParticleManagerUtil.PlayParticle(UIUtil.get_child(self._trans_fx_tog, i).gameObject)
      end
    end
  end
end

function M:refresh_selected_ui(select_item_data)
  if not_null(select_item_data) then
    local last_select_type = self._select_type
    self._select_type = SelectType.Bag
    UIUtil.set_text_by_id(self._txt_transfer, "Stock_Btn_ToStock")
    if last_select_type == SelectType.Depot then
      self:_set_select(0)
    end
  end
  base.refresh_selected_ui(self, select_item_data)
  self._cur_select_bag_item_data = select_item_data
  if is_null(select_item_data) or is_null(select_item_data.server_data) then
    return
  end
  self._slider_num.minValue = math.min(1, select_item_data.server_data.Count - 1)
  self._slider_num.maxValue = select_item_data.server_data.Count
  self._slider_num.value = select_item_data.server_data.Count
  self._slider_num.interactable = 1 < self._slider_num.maxValue
  self:_set_slider_btn_interactable()
end

function M:refresh_detail_panel(select_item_data)
  if self._detail_show_type == DetailShowType.Hide or self._select_type ~= SelectType.Bag then
    return
  end
  self:_refresh_detail_panel(select_item_data and select_item_data.server_data)
end

function M:_refresh_detail_panel(server_data)
  if self._set_detail_show_type == DetailShowType.Hide then
    return
  end
  local state = is_null(server_data) and DetailState.Empty or DetailState.Show
  self._detail_state_change_group:SetState(state)
  if not_null(server_data) then
    self.item_detail_panel:change_state(EUIState.Show)
    self.item_detail_panel:show(server_data)
  end
end

function M:_refresh_grid_scroller()
  self._all_item_id = {}
  self._cur_select_index = 0
  self._select_item_guid = 0
  self._tbl_cur_multi_item = {}
  if self._all_depot_items == nil then
    self._all_depot_items = {}
    self._grid_scroller:Init(pack(self, M._refresh_depot_item), CsWarehouseModuleUtil.WarehouseMaxNum)
  else
    self._grid_scroller:ReLoad(pack(self, M._refresh_depot_item), CsWarehouseModuleUtil.WarehouseMaxNum)
  end
  UIUtil.set_active(self._item_sort_panel, table.next(self._guid2index))
  UIUtil.set_active(self._obj_is_empty, not table.next(self._guid2index))
  self:_refresh_item_info()
end

function M:_refresh_depot_item(trans, index)
  index = index + 1
  local trans_id = trans:GetInstanceID()
  local data = self._cur_show_datas[index]
  local cls = self._all_depot_items[trans_id]
  self._all_item_id[index] = trans_id
  if cls == nil then
    cls = self:add_panel(back_bag_module.new_packet_item_cls_name, UIUtil.find_trans(trans, "NewPacketItem"))
    self:bind_callback(cls:get_btn(), function()
      local cls_data = cls:get_extra_data()
      self:_set_select(cls_data.index, true)
    end)
    self._all_depot_items[trans_id] = cls
  end
  local extra_data = self:_get_item_extra_data(data, index)
  cls:set_extra_data(extra_data)
  cls:refresh()
end

function M:_get_item_extra_data(data, index)
  local res = {
    guid = data and data.GUID or 0,
    index = index,
    is_lock = false,
    server_data = data,
    tutorial_type = nil,
    is_set_tutorial = false,
    item_select_type = self.cur_item_select_type
  }
  return res
end

function M:get_item_select_state_by_guid(guid)
  return self._tbl_cur_multi_item[guid] ~= nil
end

function M:get_cur_select_item_guid(...)
  return self._select_item_guid or 0
end

function M:_set_cur_tog_type_txt(warehouse_type)
  UIUtil.set_text_by_id(self._txt_cur_type, warehouse_module.warehous_item_type2display_name[warehouse_type or warehouse_module.warehouse_item_type.all])
end

function M:_set_select(index, by_click)
  if self._all_item_id == nil then
    return
  end
  local cls = self._all_depot_items[self._all_item_id[index]]
  if self._cur_select_index == index and 0 < index then
    if cls and by_click then
      local cls_data = cls:get_extra_data()
      local items_for_move = {
        [cls_data.guid] = cls_data.server_data.Count
      }
      local items_for_check = {
        [cls_data.server_data.ConFigID] = cls_data.server_data.Count
      }
      warehouse_module:get_item_from_warehouse_req(items_for_move, items_for_check)
    end
    return
  end
  local last_cls
  if self._cur_select_index > 0 then
    table.clear(self._tbl_cur_multi_item)
    last_cls = self._all_depot_items[self._all_item_id[self._cur_select_index]]
  end
  self._cur_select_index = index
  if cls then
    local cls_data = cls:get_extra_data()
    self._tbl_cur_multi_item[cls_data.guid] = cls_data.server_data.Count
    self._select_item_guid = cls_data.guid
    local last_select_type = self._select_type
    self._select_type = SelectType.Depot
    UIUtil.set_text_by_id(self._txt_transfer, "Stock_Btn_ToBag")
    if last_select_type == SelectType.Bag then
      self.common_bag_panel:_refresh_last_item_state(0)
    end
    cls:refresh_select()
    cls:set_as_last_sibling()
    self:_refresh_item_info()
  else
    self._select_item_guid = 0
  end
  if last_cls then
    last_cls:refresh_select()
  end
end

function M:_refresh_item_info()
  if self._detail_show_type == DetailShowType.Hide or self._select_type == SelectType.Bag then
    return
  end
  local cls = self._all_depot_items[self._all_item_id[self._cur_select_index]]
  self:_refresh_detail_panel(cls and cls:get_extra_data().server_data)
  if not cls then
    return
  end
  local server_data = cls:get_extra_data().server_data
  self._slider_num.minValue = math.min(1, server_data.Count - 1)
  self._slider_num.maxValue = server_data.Count
  self._slider_num.value = server_data.Count
  self._slider_num.interactable = 1 < self._slider_num.maxValue
  self:_set_slider_btn_interactable()
end

function M:_set_detail_show_type(show_type)
  self._detail_show_type = show_type
  self._rect_scroll:SetOffsetMax(DetailShowType2Offset[show_type], -140)
  self._grid_scroller:ReLoad(pack(self, M._refresh_depot_item), CsWarehouseModuleUtil.WarehouseMaxNum)
  if show_type == DetailShowType.Show then
    if self._select_type == SelectType.Depot then
      self:_refresh_item_info()
    elseif self._select_type == SelectType.Bag then
      self:_refresh_detail_panel(self._cur_select_bag_item_data and self._cur_select_bag_item_data.server_data)
    else
      self:_refresh_detail_panel(nil)
    end
  else
    self._detail_state_change_group:SetState(DetailState.Hide)
  end
end

function M:_set_slider_btn_interactable()
  self._btn_add.interactable = self._slider_num.value < self._slider_num.maxValue and self._slider_num.maxValue > 1
  self._btn_subtract.interactable = self._slider_num.value > 1
end

return M
