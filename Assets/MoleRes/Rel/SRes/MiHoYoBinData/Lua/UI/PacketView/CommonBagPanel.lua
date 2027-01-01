local M = G.Class("CommonBagPanel", G.UIPanel)
local base = G.UIPanel
local search_group_cls = "UI/CommonUI/SearchFilter/CommonSearchGroupPanel"
local refresh_countdown_ui_max_time = 0.2
local sort_order_state = {ascending = 0, descending = 1}
local sort_dialog_pos_state = 1

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/CommonBagPanel"
  self._bag_show_type = back_bag_module.bag_show_type.bag
  self._cur_tog_type_cache = back_bag_module.bag_main_type.empty
  self.cur_tog_type = back_bag_module.bag_main_type.empty
  self._tbl_all_show_data = nil
  self._tbl_cs_guids = nil
  self._lst_cur_show_data = nil
  self._tbl_item_data_guid_and_index = nil
  self._tbl_cur_multi_stack = nil
  self._tbl_item_id = nil
  self._packet_max_num = 0
  self._is_init = true
  self._is_reload_grid_scroller = false
  self._select_item_index = 0
  self._select_item_index_cache = 0
  self._select_item_guid = 0
  self._tbl_items = nil
  self.cur_item_select_type = back_bag_module.packet_item_select_type.one_selected
  self._tutorial_item_id = 0
  self._is_need_tutorial = false
  self._tutorial_type = nil
  self._bag_scroll_view_height = 0
  self._item_y = 0
  self._bag_item_parent_height = 0
  self._last_move_y = 0
  self._cur_time = 0
  self._is_show_tog_tips = false
  self._row_item_num = 0
  self._col_item_num = 0
  self.all_togs = {}
  self._show_callback = nil
  self._hide_callback = nil
  self.tbl_bag_show_filter_info = nil
  self._tbl_sort_datas = nil
  self._sort_select_index = 1
  self._sort_is_descending = false
  self._tutorial_index = 0
  self._tutorial_key = 0
  self._tutorial_guid = 0
  self._focus_cfg_id = 0
  self._focus_select = false
  self._tbl_dynamic_lock_item_cfg_id = nil
  self._refresh_item_cache = nil
  self._is_cloth_change = false
  self._is_close = false
  self._all_tab_infos = nil
  self._is_need_refresh_tog_tracking_state = false
  self._is_need_refresh_tog_new_tag = false
  self._is_refresh_tog_new_tag_full = false
  self._is_hide_close_listener = false
  self._tbl_new_tag_visible = nil
  self._search_group_panel = nil
  self._search_keyword = ""
end

function M:on_create()
  base.on_create(self)
  self._tbl_items = {}
  self._item_y = self._trans_bag_items:GetHeight() or 0
  self._bag_scroll_view_height = self._grid_scroller.transform:GetHeight() or 0
  self._row_item_num = self._trans_bag_items.childCount
  self._col_item_num = math.floor(self._bag_scroll_view_height / self._trans_bag_items.rect.height)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  if self.cur_tog_type == back_bag_module.bag_main_type.empty then
    local extra_data = self:get_extra_data()
    self:refresh_ui(extra_data)
  end
  lua_event_module:send_event(lua_event_module.event_type.common_bag_panel_enable)
end

function M:on_disable()
  base.on_disable(self)
  self:_set_bag_type_tips_show_state(false)
  self:_clear_sort_data()
  self:_invalidate_cs_guids()
  self:_reset_new_tag_visible()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._is_cloth_change then
    self:_on_cloth_change()
  end
  if self._is_need_refresh_tog_tracking_state then
    self:_refresh_tog_tracking_state()
    self._is_need_refresh_tog_tracking_state = false
  end
  if self._is_need_refresh_tog_new_tag then
    self:_refresh_tog_new_tag_state()
    self._is_need_refresh_tog_new_tag = false
  end
  if self._cur_time < refresh_countdown_ui_max_time then
    self._cur_time = self._cur_time + deltaTime
  else
    if self._tbl_items == nil then
      return
    end
    self._cur_time = 0
  end
  if not is_null(self._refresh_item_cache) and 0 < #self._refresh_item_cache then
    for i = 1, 5 do
      self._refresh_item_cache[1]()
      table.remove(self._refresh_item_cache, 1)
      if 0 >= #self._refresh_item_cache then
        break
      end
    end
  end
end

function M:close_self()
  self._is_close = true
  if string.is_valid(self._search_keyword) then
    self._search_keyword = ""
    CsPacketModuleUtil.RefreshSearchTabCounts(self._bag_show_type, "")
  end
  if self._search_group_panel ~= nil and self._search_group_panel:is_open() then
    self._search_group_panel:close()
  end
end

function M:on_destroy()
  base.on_destroy(self)
  if not is_null(self._grid_scroller) then
    self._grid_scroller:UnregisterValueChangeAction()
  end
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
  if self._show_callback then
    self._show_callback()
    self._show_callback = nil
  end
end

function M:exit_anim_call_back()
  base.exit_anim_call_back(self)
  if self._hide_callback then
    self._hide_callback()
    self._hide_callback = nil
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.Tutorial.OnTutorialStart, function()
    if self._is_close then
      return
    end
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self:refresh_cur_show_data()
      self:refresh_bag()
    end)
  end)
  self:add_evt_listener(EventID.UpdatePacketMaxCount, function()
    if self._is_close then
      return
    end
    self:refresh_bag()
  end)
  self:add_evt_listener(EventID.LuaChangePacketStack, function(change_stack_data)
    if self._is_close then
      return
    end
    self:on_bag_change(change_stack_data)
  end)
  self:add_evt_listener(EventID.LuaClothesChange, function(change_guid)
    if self._is_close then
      return
    end
    self._is_cloth_change = true
  end)
  self:add_evt_listener(EventID.LuaTrackingChange, function()
    if self._is_close then
      return
    end
    self:set_refresh_tog_tracking_state()
    self:refresh_bag()
  end)
end

function M:on_bag_change(change_stack_data)
  if self._is_close then
    return
  end
  local add_items = list_to_table(change_stack_data.addStacks)
  local del_items = list_to_table(change_stack_data.delStacks)
  local change_items = dic_to_table(change_stack_data.changeStacks)
  local transfer_effect_dict = {}
  local is_change = 0 < #add_items or 0 < #del_items or 0 < table.count(change_items)
  if not is_change then
    return
  end
  if self._search_group_panel ~= nil and self._search_group_panel:is_open() then
    CsPacketModuleUtil.ClearSearchNameCache(self._bag_show_type)
  end
  local is_searching = string.is_valid(self._search_keyword)
  if is_searching and not self:_filter_search_matched_changes(add_items, del_items, change_items) then
    return
  end
  self._select_item_index_cache = self._select_item_index
  for i, v in ipairs(self._all_tab_infos) do
    for _, item in ipairs(del_items) do
      self:del_item_data(i, item.StackGuid)
    end
  end
  for i, v in ipairs(self._all_tab_infos) do
    for item, change_num in pairs(change_items) do
      self:change_item_data(i, item)
      if 0 < change_num then
        transfer_effect_dict[i] = true
      end
    end
  end
  for _, add_item in pairs(add_items) do
    CsPacketModuleUtil.InitStackDynamicData(add_item, add_item.firstItem, self._bag_show_type)
  end
  add_items = self:replace_item_data(add_items, transfer_effect_dict)
  if 0 < #add_items then
    for i, v in ipairs(self._all_tab_infos) do
      for _, item in ipairs(add_items) do
        self:add_item_data(i, item)
        transfer_effect_dict[i] = true
      end
    end
  end
  if is_searching then
    self:_refresh_tog_search_count(self._search_keyword)
  end
  self:refresh_cur_show_data()
  self:refresh_bag()
  self:set_select_item_index(self._select_item_index)
  local cls, cls_data = self:_get_item_cls_and_data_by_index(self._select_item_index)
  if self:should_auto_click_selected_item_after_bag_change() and not is_null(cls) and (0 >= cls:get_index() or cls:get_index() == self._select_item_index) then
    self:_item_btn_click(cls)
  end
  self:_show_transfer_effect(transfer_effect_dict)
end

function M:_filter_search_matched_changes(add_items, del_items, change_items)
  for i = #add_items, 1, -1 do
    if not CsPacketModuleUtil.IsSearchCfgIdMatched(self._bag_show_type, add_items[i].ConfigId) then
      table.remove(add_items, i)
    end
  end
  for i = #del_items, 1, -1 do
    if not CsPacketModuleUtil.IsSearchCfgIdMatched(self._bag_show_type, del_items[i].ConfigId) then
      table.remove(del_items, i)
    end
  end
  for stack in pairs(change_items) do
    if not CsPacketModuleUtil.IsSearchCfgIdMatched(self._bag_show_type, stack.ConfigId) then
      change_items[stack] = nil
    end
  end
  return 0 < #add_items or 0 < #del_items or 0 < table.count(change_items)
end

function M:del_item_data(bag_type, guid)
  if self._tbl_item_data_guid_and_index[bag_type] then
    local index = self._tbl_item_data_guid_and_index[bag_type][guid]
    if index and 0 < index then
      self._tbl_all_show_data[bag_type][index] = {}
      self._tbl_item_data_guid_and_index[bag_type][guid] = nil
      self:_invalidate_cs_guids(bag_type)
    end
    if index == self._select_item_index then
      self._select_item_index = 0
    end
    self._tbl_cur_multi_stack[guid] = nil
    back_bag_module:set_select_stack(guid, nil)
  end
end

function M:change_item_data(bag_type, item)
  if self._tbl_item_data_guid_and_index[bag_type] then
    local index = self._tbl_item_data_guid_and_index[bag_type][item.StackGuid]
    if index and 0 < index then
      self._tbl_all_show_data[bag_type][index].server_data = item
    end
  end
end

function M:replace_item_data(add_items, transfer_effect_dict)
  transfer_effect_dict = transfer_effect_dict or {}
  local filter_info, select_index
  for bag_type, item_datas in pairs(self._tbl_all_show_data) do
    if #add_items <= 0 then
      break
    end
    filter_info = self:get_selected_filter_info()
    select_index = 1
    if filter_info and not string.is_valid(self._search_keyword) then
      select_index = filter_info.select_index
    end
    select_index = select_index - 1
    for i, item_data in ipairs(item_datas) do
      if #add_items <= 0 then
        break
      end
      if (is_null(item_data.guid) or 0 >= item_data.guid) and self._all_tab_infos[bag_type]:CheckItemHasTagByFilterIndex(add_items[1].ConfigId, select_index) then
        item_data.guid = add_items[1].StackGuid
        self:_init_item_extra_data(item_data, i)
        self._tbl_item_data_guid_and_index[bag_type][add_items[1].StackGuid] = i
        table.remove(add_items, 1)
        transfer_effect_dict[bag_type] = true
        self:_invalidate_cs_guids(bag_type)
      end
    end
  end
  return add_items
end

function M:add_item_data(bag_type, item)
  if self._tbl_all_show_data[bag_type] == nil or item.firstItem.cfg.isshowinpage ~= 0 then
    return
  end
  local select_index = 1
  local filter_info = self:get_selected_filter_info()
  select_index = 1
  if filter_info and not string.is_valid(self._search_keyword) then
    select_index = filter_info.select_index
  end
  select_index = select_index - 1
  if self._all_tab_infos[bag_type]:CheckItemHasTagByFilterIndex(item.ConfigId, select_index) then
    local stack_id = item.StackGuid
    if self._tbl_item_data_guid_and_index[bag_type][stack_id] ~= nil then
      return
    end
    table.insert(self._tbl_all_show_data[bag_type], {guid = stack_id})
    self._tbl_item_data_guid_and_index[bag_type][stack_id] = #self._tbl_all_show_data[bag_type]
    self:_invalidate_cs_guids(bag_type)
  end
end

function M:_add_ui_listener()
  self._grid_scroller:RegisterValueChangeAction(function(move_dis)
    if math.abs(move_dis - self._last_move_y) <= 2 then
      return
    end
    self._last_move_y = move_dis
    self:_refresh_arrow_show_state()
  end)
  self:bind_callback(self._tog_tab, pack(self, M._on_tog_tab_click))
  self:bind_callback(self._btn_lock, pack(self, M._on_btn_lock_click))
  self:bind_callback(self._tog_sort, function(is_on)
    if is_on then
      self:_open_sort_dialog()
    end
  end)
end

function M:init_togs()
  for i, info in ipairs(self._all_tab_infos) do
    if is_null(self.all_togs[i]) then
      local trans = self._trans_bag_type_tog_parent:AddChildFromPrefab(self._trans_packet_tab_tog_item)
      local cls = self:add_panel("UI/PacketView/PacketTabTogItem", trans)
      self.all_togs[i] = cls
    end
    self.all_togs[i]:refresh(i, info, function(tog_index, info)
      self:on_tog_click(tog_index, info, true)
    end)
  end
end

function M:create_pack_with_param(tog_type)
  return function(...)
    self:on_tog_click(tog_type, ...)
  end
end

function M:on_tog_click(tog_type, tab_info, is_on)
  if is_on then
    if self.cur_tog_type == tog_type then
      return
    end
    lua_event_module:send_event(lua_event_module.event_type.bag_tab_change)
    self:_reset_new_tag_visible()
    self.cur_tog_type = tog_type
    if not_null(tab_info) and not_null(self._txt_title) then
      UIUtil.set_text(self._txt_title, tab_info:GetName())
    end
    self:tog_change()
    self:set_refresh_tog_new_tag_state()
  end
end

function M:_on_tog_tab_click(is_on)
end

function M:_on_btn_lock_click()
end

function M:refresh_data(bag_show_type)
  self._select_item_guid = 0
  self._select_item_index = 0
  self._tbl_dynamic_lock_item_cfg_id = {}
  self.cur_tog_type = back_bag_module.bag_main_type.empty
  self._is_show_tog_tips = false
  self._tbl_all_show_data = {}
  self._tbl_item_data_guid_and_index = {}
  self._tbl_cs_guids = {}
  self._bag_show_type = bag_show_type
  self._all_tab_infos = list_to_table(CsPacketModuleUtil.GetPacketTabInfos(self._bag_show_type))
  if self.tbl_bag_show_filter_info == nil then
    self.tbl_bag_show_filter_info = {}
  end
  for _, v in pairs(self.tbl_bag_show_filter_info) do
    v.select_index = 1
  end
  self._tbl_sort_datas = nil
  self._sort_select_index = 1
  self._sort_is_descending = false
  self._tutorial_item_id = 0
  self._focus_cfg_id = 0
  self._focus_select = false
end

function M:set_cur_item_select_type(select_type)
  self.cur_item_select_type = select_type
end

function M:set_focus_cfg_id(cfg_id, is_select)
  self._focus_cfg_id = cfg_id or 0
  self._focus_select = is_select == true
end

function M:focus_item(cfg_id, is_select)
  if is_null(cfg_id) or cfg_id <= 0 then
    return
  end
  self:set_focus_cfg_id(cfg_id, is_select)
  local target_index = self:_resolve_tog_index(nil)
  if 0 < target_index and target_index ~= self.cur_tog_type and self.all_togs[target_index]:set_is_on(true) then
    return
  end
  self:_refresh_focus_pos()
end

function M:refresh_ui(tog_sort_type)
  self._refresh_item_cache = {}
  self:set_search_active(self:is_search_supported())
  self:init_togs()
  local target_index = self:_resolve_tog_index(tog_sort_type)
  local tog_cls
  if 0 < target_index then
    for i = 1, #self._all_tab_infos do
      if i == target_index then
        tog_cls = self.all_togs[i]
      else
        self.all_togs[i]:set_is_on(false)
      end
    end
  end
  if is_null(tog_cls) or not tog_cls:set_is_on(true) then
    for _, cls in ipairs(self.all_togs) do
      if cls:set_is_on(true) then
        break
      end
    end
  end
end

function M:_can_focus_on_tog(info)
  return info.IsShow and not info.isHideInUI and not info.isLock
end

function M:_resolve_tog_index(tog_sort_type)
  local specified_index = 0
  if not_null(tog_sort_type) then
    for i, info in ipairs(self._all_tab_infos) do
      if info.packetTabId == tog_sort_type then
        specified_index = i
        break
      end
    end
  end
  if 0 >= self._focus_cfg_id then
    return specified_index
  end
  if 0 < specified_index and self:_can_focus_on_tog(self._all_tab_infos[specified_index]) and self._all_tab_infos[specified_index]:ContainsNewTagCfgId(self._focus_cfg_id, self._bag_show_type) then
    return specified_index
  end
  for i, info in ipairs(self._all_tab_infos) do
    if self:_can_focus_on_tog(info) and info:ContainsNewTagCfgId(self._focus_cfg_id, self._bag_show_type) then
      return i
    end
  end
  Logger.LogWarning(string.format("背包定位：道具%s不在任何可进入的页签内，按默认页签打开", tostring(self._focus_cfg_id)))
  self._focus_cfg_id = 0
  return specified_index
end

function M:_set_tog_is_on(tog_cls)
  if tog_cls.tog.isOn then
    self:on_tog_click(tog_cls.tog_type, true)
  else
    tog_cls.tog.isOn = true
  end
end

function M:grid_scroller_refresh_current()
  self._grid_scroller:RefreshCurrent()
end

function M:set_tog_active(active)
  UIUtil.set_active(self._trans_bag_type_tog_parent, active)
end

function M:reload_data(reload_data_types)
  if not_null(reload_data_types) and 0 < #reload_data_types then
    for _, tog_type in ipairs(reload_data_types) do
      self._tbl_all_show_data[tog_type] = nil
      self:_invalidate_cs_guids(tog_type)
    end
  end
end

function M:_invalidate_cs_guids(bag_type)
  if self._tbl_cs_guids == nil then
    return
  end
  if bag_type == nil then
    self._tbl_cs_guids = {}
    return
  end
  self._tbl_cs_guids[bag_type] = nil
end

function M:reload_bag()
  self.cur_tog_type = self._cur_tog_type_cache
  self._is_reload_grid_scroller = true
  self:tog_change()
end

function M:get_item_select_state_by_guid(guid)
  return self._tbl_cur_multi_stack[guid] ~= nil
end

function M:get_item_select_num_by_guid(guid)
  return self._tbl_cur_multi_stack[guid] or 0
end

function M:should_auto_click_selected_item_after_bag_change()
  return self.cur_item_select_type ~= back_bag_module.packet_item_select_type.multi_selected
end

function M:get_fixed_select_item_num(server_data)
  return server_data.Count
end

function M:should_handle_fixed_num_select(by_click, is_force_refresh)
  return true
end

function M:get_cur_select_item_guid()
  return self._select_item_guid or 0
end

function M:get_cur_select_item_num()
  return self:get_item_select_num_by_guid(self._select_item_guid)
end

function M:refresh_cur_select_item_num(new_num)
  if self._tbl_cur_multi_stack[self._select_item_guid] == nil then
    return
  end
  local cls, cls_data = self:_get_item_cls_and_data_by_index(self._select_item_index)
  if new_num <= 0 then
    self._tbl_cur_multi_stack[cls_data.guid] = nil
    back_bag_module:set_select_stack(cls_data.guid, nil)
    self:set_select_item_index(0)
    if not is_null(cls) then
      cls:refresh()
    end
  else
    self._tbl_cur_multi_stack[cls_data.guid] = new_num
    back_bag_module:change_select_stack(cls_data.server_data, new_num)
    if not is_null(cls) then
      cls:set_cur_num_txt(new_num, true)
    end
  end
end

function M:change_item_num_by_guid(guid, change_num)
  if self._tbl_cur_multi_stack[guid] == nil then
    self._tbl_cur_multi_stack[guid] = 0
  end
  self._tbl_cur_multi_stack[guid] = self._tbl_cur_multi_stack[guid] + change_num
  if self._tbl_cur_multi_stack[guid] <= 0 then
    self._tbl_cur_multi_stack[guid] = nil
    back_bag_module:set_select_stack(guid, nil)
  end
  if self._tbl_item_data_guid_and_index[self.cur_tog_type] == nil then
    self._tbl_item_data_guid_and_index[self.cur_tog_type] = {}
  end
  local index = self._tbl_item_data_guid_and_index[self.cur_tog_type][guid]
  if index == nil then
    back_bag_module:change_select_stack(self:get_item_by_guid(guid), self._tbl_cur_multi_stack[guid] or 0)
    return
  end
  local cls = self:_get_item_cls_and_data_by_index(index)
  local stack = self._lst_cur_show_data[index]
  if is_null(stack.server_data) then
    self:_init_item_extra_data(stack, index)
  end
  back_bag_module:change_select_stack(stack.server_data, self._tbl_cur_multi_stack[guid] or 0)
  if self._tbl_cur_multi_stack[guid] then
    if not is_null(cls) then
      cls:set_cur_num_txt(self._tbl_cur_multi_stack[stack.guid], false)
      cls:refresh_select()
    end
  else
    if self._select_item_index == index then
      self:set_select_item_index(0)
    end
    if not is_null(cls) then
      cls:refresh()
    end
  end
  lua_event_module:send_event(lua_event_module.event_type.update_bag_item_selected_num, stack.server_data)
end

function M:set_select_item_index(index)
  self._select_item_index = index or 0
  local item_data = self._lst_cur_show_data[index]
  if self._select_item_index <= 0 or is_null(item_data.server_data) then
    self._select_item_guid = 0
  else
    self._select_item_guid = item_data.guid
  end
  self.holder:refresh_selected_ui(self._lst_cur_show_data[index])
end

function M:get_all_select_item_data()
  local ret_tbl = {}
  if self._tbl_cur_multi_stack == nil then
    return ret_tbl
  end
  for guid, num in pairs(self._tbl_cur_multi_stack) do
    local item = self:get_item_by_guid(guid)
    if not is_null(item) and 0 < num then
      table.insert(ret_tbl, {server_data = item, num = num})
    end
  end
  return ret_tbl
end

function M:get_item_by_guid(guid)
  local item = self._all_tab_infos[self.cur_tog_type]:GetItemStackByGuid(guid)
  if is_null(item) and self._bag_show_type == back_bag_module.bag_show_type.creature_tank then
    item = CsPacketModuleUtil.GetTempStack(guid)
  end
  return item
end

function M:clear_all_select_item_data()
  self._tbl_cur_multi_stack = {}
  back_bag_module:clear_all_stack()
end

function M:set_refresh_tog_tracking_state()
  self._is_need_refresh_tog_tracking_state = true
end

function M:_refresh_tog_tracking_state()
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  for _, tog_cls in ipairs(self.all_togs) do
    tog_cls:refresh_tracking_ui(self._bag_show_type, tracking_data)
  end
end

function M:select_next_item()
  local select_index = self._select_item_index_cache
  if 0 < select_index then
    for i = select_index, #self._lst_cur_show_data do
      if not is_null(self._lst_cur_show_data[i].server_data) and not self._lst_cur_show_data[i].is_lock and not self._lst_cur_show_data[i].dynamic_lock_state then
        select_index = i
        break
      end
    end
  end
  self:_select_item(select_index, nil, true)
end

function M:tog_change()
  self._cur_tog_type_cache = self.cur_tog_type
  self:_refresh_dropdown()
  self:_refresh_sort_btn()
  self:refresh_cur_show_data()
  self:set_select_item_index(0)
  self._is_reload_grid_scroller = true
  self:refresh_bag()
  self.holder:bag_panel_tog_change(self.cur_tog_type)
  self:_set_bag_type_tips_show_state(true)
end

function M:refresh_cur_show_data()
  local filter_info = self:get_selected_filter_info()
  local select_index = 1
  if filter_info then
    select_index = filter_info.select_index
  end
  if self._tbl_all_show_data[self.cur_tog_type] == nil then
    local show_datas = {}
    local guid_indexes = {}
    self._tbl_all_show_data[self.cur_tog_type] = show_datas
    self._tbl_item_data_guid_and_index[self.cur_tog_type] = guid_indexes
    local guids = self:get_item_guids(select_index)
    for i = 1, #guids do
      local guid = guids[i]
      show_datas[i] = {guid = guid}
      guid_indexes[guid] = i
    end
  end
  self._lst_cur_show_data = self._tbl_all_show_data[self.cur_tog_type] or {}
  self._tutorial_index, self._tutorial_key, self._tutorial_guid = self:_find_tutorial_item()
end

function M:_resort_cur_show_data()
  local show_datas = self._tbl_all_show_data[self.cur_tog_type]
  local guid_indexes = self._tbl_item_data_guid_and_index[self.cur_tog_type]
  if show_datas == nil or guid_indexes == nil then
    return false
  end
  local filter_info = self:get_selected_filter_info()
  local guids = self:get_item_guids(filter_info and filter_info.select_index or 1)
  if #guids ~= #show_datas then
    return false
  end
  local new_datas = {}
  for i = 1, #guids do
    local guid = guids[i]
    local item_data = show_datas[guid_indexes[guid]]
    if item_data == nil or item_data.guid ~= guid then
      return false
    end
    item_data.index = i
    new_datas[i] = item_data
    guid_indexes[guid] = i
  end
  self._tbl_all_show_data[self.cur_tog_type] = new_datas
  return true
end

function M:set_state_online(state)
  self._state_online:SetState(state)
end

function M:get_item_guids(select_index)
  if string.is_valid(self._search_keyword) then
    select_index = 1
  end
  local sort_data = self:_get_custom_sort_data()
  local guids = self._tbl_cs_guids and self._tbl_cs_guids[self.cur_tog_type]
  local positive = not self._sort_is_descending
  if is_null(guids) then
    guids = CsPacketModuleUtil.GetItemGuids(self._bag_show_type, self.cur_tog_type - 1, select_index - 1, sort_data == nil)
    if self._tbl_cs_guids then
      self._tbl_cs_guids[self.cur_tog_type] = guids
    end
  elseif sort_data == nil then
    sort_data = self._tbl_sort_datas and self._tbl_sort_datas[1]
    positive = true
  end
  if self:_is_valid_sort_data(sort_data) then
    guids = sort_data.sortFuncClass:Sort(guids, positive)
  end
  if is_null(guids) then
    return {}
  end
  local list = {}
  for i = 0, guids.Count - 1 do
    list[i + 1] = guids[i]
  end
  return list
end

function M:_get_custom_sort_data()
  if not self:can_sort() then
    return nil
  end
  if self._sort_select_index <= 1 and not self._sort_is_descending then
    return nil
  end
  local sort_data = self._tbl_sort_datas[self._sort_select_index]
  if not self:_is_valid_sort_data(sort_data) then
    return nil
  end
  return sort_data
end

function M:refresh_bag()
  local count = #self._lst_cur_show_data
  count = math.max(count, self._col_item_num * self._row_item_num)
  self:_refresh_grid_scroller(count)
  UIUtil.set_active(self._obj_is_empty, count <= 0)
  self:_refresh_arrow_show_state()
  self:_refresh_tutorial_pos()
  self:_refresh_focus_pos()
  self:set_refresh_tog_new_tag_state()
end

function M:set_dropdown_active(active)
  if not is_null(self._dropdown_item_filter) then
    UIUtil.set_active(self._dropdown_item_filter, active)
  end
  if not is_null(self._tog_sort) then
    if active then
      self:_refresh_sort_btn()
    else
      UIUtil.set_active(self._tog_sort, false)
    end
  end
end

function M:_refresh_grid_scroller(item_count)
  self._tbl_item_id = {}
  local new_cell_num = math.ceil(item_count / self._row_item_num)
  if self._is_init then
    self._grid_scroller:Init(pack(self, M._refresh_items), new_cell_num)
    self._packet_max_num = item_count
    self._is_init = false
    self._is_reload_grid_scroller = false
  else
    if self._is_reload_grid_scroller then
      self._is_reload_grid_scroller = false
      self._grid_scroller:ReLoad(pack(self, M._refresh_items), new_cell_num)
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        self._rect_bag_item_parent:SetAnchoredPosY(0)
      end)
    else
      local last_cell_num = math.ceil(self._packet_max_num / self._row_item_num)
      if new_cell_num > last_cell_num then
        self._grid_scroller:ReLoadNoStaggeredLoad(pack(self, M._refresh_items), new_cell_num)
      else
        self._grid_scroller:RefreshCurrent()
      end
    end
    self._packet_max_num = item_count
  end
  local select_index = self._select_item_index
  if item_count < self._select_item_index then
    self:_select_item(item_count)
  else
    self:_select_item(select_index)
  end
  self._bag_item_parent_height = self._rect_bag_item_parent:GetHeight()
end

function M:_refresh_items(trans, index)
  for i = 1, self._row_item_num do
    if self._is_init then
      table.insert(self._refresh_item_cache, function()
        self:_refresh_item(trans, index, i)
      end)
    else
      self:_refresh_item(trans, index, i)
    end
  end
end

function M:_refresh_item(trans, index, i)
  local item_id = string.format("%s_%s", trans:GetInstanceID(), i)
  local new_index = index * self._row_item_num + i
  self._tbl_item_id[new_index] = item_id
  local cls = self._tbl_items[item_id]
  if cls == nil then
    local item_trans = trans:GetChild(i - 1)
    cls = self:add_panel(back_bag_module.packet_stack_item_cls_name, item_trans)
    self:bind_callback(cls:get_btn(), function()
      self:_item_btn_click(cls)
    end)
    self:bind_callback(cls:get_btn_subtract(), function()
      self:_subtract_btn_click(cls)
    end)
    self._tbl_items[item_id] = cls
  end
  local item_data = self._lst_cur_show_data[new_index] or {}
  if is_null(item_data) or is_null(item_data.server_data) or is_null(item_data.index) then
    self:_init_item_extra_data(item_data, new_index)
  end
  cls:deactive_tutorial()
  if self._tutorial_guid and self._tutorial_guid == item_data.guid then
    item_data.is_set_tutorial = true
    item_data.tutorial_ui_key = self._tutorial_key
  end
  if self.cur_item_select_type == back_bag_module.packet_item_select_type.num_multi_selected then
    cls:set_cur_num_txt(self._tbl_cur_multi_stack[item_data.guid] or 0)
  elseif self.cur_item_select_type == back_bag_module.packet_item_select_type.fixed_num_multi_selected then
    cls:set_cur_num_txt(self:get_item_select_num_by_guid(item_data.guid))
  end
  if not_null(item_data) and not_null(item_data.server_data) then
    local dynamic_lock_state = self:_get_item_dynamic_lock_state(item_data.server_data)
    if item_data.dynamic_lock_state ~= dynamic_lock_state then
      item_data.dynamic_lock_state = dynamic_lock_state
    end
    item_data.is_new_tag_visible = self:_check_new_tag_visible(item_data.server_data.ConfigId)
  end
  cls:set_extra_data(item_data)
  cls:refresh()
  cls:refresh_tracking_point_state(self._bag_show_type)
end

function M:_check_new_tag_visible(config_id)
  if config_id == nil or config_id <= 0 then
    return false
  end
  if self._tbl_new_tag_visible == nil then
    self._tbl_new_tag_visible = {}
  end
  local is_visible = self._tbl_new_tag_visible[config_id]
  if is_visible ~= nil then
    return is_visible
  end
  is_visible = CsPacketModuleUtil.IsNewTagVisible(config_id)
  self._tbl_new_tag_visible[config_id] = is_visible
  if is_visible then
    CsPacketModuleUtil.RecordNewTagExposed(config_id)
    self:set_refresh_tog_new_tag_state(true)
  end
  return is_visible
end

function M:_reset_new_tag_visible()
  if self._tbl_new_tag_visible == nil then
    return
  end
  table.clear(self._tbl_new_tag_visible)
end

function M:_get_item_dynamic_lock_state(server_data)
  if self._tbl_dynamic_lock_item_cfg_id == nil then
    return false
  end
  if is_null(server_data) then
    return true
  end
  return self._tbl_dynamic_lock_item_cfg_id[server_data.ConfigId] ~= nil and not self:get_item_select_state_by_guid(server_data.StackGuid)
end

function M:_init_item_extra_data(item_data, index)
  item_data.index = index
  item_data.tutorial_ui_key = 0
  item_data.is_show_new_tag = true
  item_data.is_set_tutorial = false
  item_data.tutorial_type = self._tutorial_type
  item_data.item_select_type = self.cur_item_select_type
  item_data.is_insect_battle = false
  if is_null(item_data.guid) then
    item_data.guid = 0
    return
  end
  if 0 >= item_data.guid then
    item_data.guid = 0
    return
  end
  if is_null(item_data.server_data) then
    item_data.server_data = self:get_item_by_guid(item_data.guid)
  end
  if item_data ~= nil and item_data.server_data ~= nil then
    item_data.trend_value = item_data.server_data.trendValue
    item_data.is_lock = item_data.server_data.isLock
    item_data.dynamic_lock_state = false
  end
end

function M:_select_item(index, by_click, is_force_refresh)
  if index <= 0 then
    return
  end
  if self.cur_item_select_type == back_bag_module.packet_item_select_type.one_selected then
    self:_refresh_one_selected_item(index, is_force_refresh)
  elseif self.cur_item_select_type == back_bag_module.packet_item_select_type.multi_selected then
    if by_click or is_force_refresh then
      self:_refresh_multi_selected_item(index, is_force_refresh)
    end
  elseif self.cur_item_select_type == back_bag_module.packet_item_select_type.num_multi_selected then
    self:_refresh_num_multi_selected_item(index, is_force_refresh)
  elseif self.cur_item_select_type == back_bag_module.packet_item_select_type.fixed_num_multi_selected then
    if self:should_handle_fixed_num_select(by_click, is_force_refresh) then
      self:_refresh_fixed_num_multi_selected_item(index, is_force_refresh)
    end
  elseif self.cur_item_select_type == back_bag_module.packet_item_select_type.has_arrow_one_selected then
    self:_refresh_has_arrow_one_selected_item(index, by_click, is_force_refresh)
  elseif self.cur_item_select_type == back_bag_module.packet_item_select_type.num_one_selected then
    self:_refresh_num_one_selected_item(index, is_force_refresh)
  end
end

function M:_refresh_one_selected_item(index, is_force_refresh)
  local cls, cls_data = self:_get_item_cls_and_data_by_index(index)
  if is_null(cls_data) or is_null(cls_data.server_data) then
    return
  end
  self._tbl_cur_multi_stack[cls_data.guid] = cls_data.server_data.Count
  back_bag_module:reset_select_stack(cls_data.server_data, cls_data.server_data.Count)
  if self._select_item_index ~= index or is_force_refresh then
    self:set_item_select_state(index)
  end
  cls:refresh_select()
  cls:set_as_last_sibling()
end

function M:_refresh_multi_selected_item(index, is_force_refresh)
  local cls, cls_data = self:_get_item_cls_and_data_by_index(index)
  if is_null(cls_data) or is_null(cls_data.server_data) then
    return
  end
  local is_change = true
  if self._tbl_cur_multi_stack[cls_data.guid] == nil or is_force_refresh then
    if self.holder.select_item_by_multi_selected then
      is_change = self.holder:select_item_by_multi_selected(cls_data.server_data)
    end
    if not is_change then
      return
    end
    self._tbl_cur_multi_stack[cls_data.guid] = 1
    back_bag_module:reset_select_stack(cls_data.server_data, 1)
    self:set_item_select_state(index)
  else
    if self.holder.unselect_item_by_multi_selected then
      is_change = self.holder:unselect_item_by_multi_selected(cls_data.server_data)
    end
    if not is_change then
      return
    end
    self._tbl_cur_multi_stack[cls_data.guid] = nil
    back_bag_module:set_select_stack(cls_data.server_data, nil)
    self:set_select_item_index(0)
  end
  cls:refresh()
  if self.holder.is_need_lock_other_item then
    if self._tbl_dynamic_lock_item_cfg_id == nil then
      self._tbl_dynamic_lock_item_cfg_id = {}
    end
    if self:get_item_select_state_by_guid(cls_data.server_data.StackGuid) then
      self._tbl_dynamic_lock_item_cfg_id[cls_data.server_data.ConfigId] = 1
    else
      self._tbl_dynamic_lock_item_cfg_id[cls_data.server_data.ConfigId] = nil
    end
    local extra_data
    for _, v in pairs(self._tbl_items) do
      extra_data = v:get_extra_data()
      if extra_data and extra_data.server_data and extra_data.server_data.ConfigId == cls_data.server_data.ConfigId and extra_data.index ~= index then
        extra_data.dynamic_lock_state = self:_get_item_dynamic_lock_state(extra_data.server_data)
        v:refresh()
      end
    end
  end
end

function M:_refresh_num_multi_selected_item(index, is_force_refresh)
  local cls, cls_data = self:_get_item_cls_and_data_by_index(index)
  if is_null(cls_data) or is_null(cls_data.server_data) then
    return
  end
  local max_num = self.holder:get_max_select_item_num(cls_data.server_data, self._tbl_cur_multi_stack[cls_data.guid])
  back_bag_module:change_select_stack(cls_data.server_data, max_num)
  if max_num <= 0 then
    if self.holder.should_show_zero_num_item_detail and self.holder:should_show_zero_num_item_detail(cls_data.server_data) then
      self:set_select_item_index(index)
      cls:set_cur_num_txt(0, false)
      cls:refresh()
      lua_event_module:send_event(lua_event_module.event_type.update_bag_item_selected_num, cls_data.server_data)
    end
    return
  end
  self._tbl_cur_multi_stack[cls_data.guid] = max_num
  back_bag_module:reset_select_stack(cls_data.server_data, max_num)
  if self._select_item_index ~= index or is_force_refresh then
    self:set_item_select_state(index)
  end
  cls:set_cur_num_txt(max_num)
  cls:refresh()
  lua_event_module:send_event(lua_event_module.event_type.update_bag_item_selected_num, cls_data.server_data)
end

function M:_refresh_fixed_num_multi_selected_item(index, is_force_refresh)
  local cls, cls_data = self:_get_item_cls_and_data_by_index(index)
  if is_null(cls_data) or is_null(cls_data.server_data) then
    return
  end
  local is_change = true
  if not self:get_item_select_state_by_guid(cls_data.guid) or is_force_refresh then
    local fixed_num = self.holder.get_fixed_select_num and self.holder:get_fixed_select_num(cls_data.server_data) or 1
    local item_num = self:get_fixed_select_item_num(cls_data.server_data)
    if fixed_num <= 0 or fixed_num > item_num then
      if self.holder.show_not_enough_tip then
        self.holder:show_not_enough_tip(cls_data.server_data)
      end
      return
    end
    if self.holder.select_item_by_multi_selected then
      is_change = self.holder:select_item_by_multi_selected(cls_data.server_data)
    end
    if not is_change then
      return
    end
    self._tbl_cur_multi_stack[cls_data.guid] = fixed_num
    back_bag_module:reset_select_stack(cls_data.server_data, fixed_num)
    self:set_item_select_state(index)
    cls:set_cur_num_txt(fixed_num)
  else
    if self.holder.unselect_item_by_multi_selected then
      is_change = self.holder:unselect_item_by_multi_selected(cls_data.server_data)
    end
    if not is_change then
      return
    end
    self._tbl_cur_multi_stack[cls_data.guid] = nil
    back_bag_module:set_select_stack(cls_data.server_data, nil)
    self:set_select_item_index(0)
  end
  cls:refresh()
  lua_event_module:send_event(lua_event_module.event_type.update_bag_item_selected_num, cls_data.server_data)
end

function M:_refresh_has_arrow_one_selected_item(index, by_click, is_force_refresh)
  local cls, cls_data = self:_get_item_cls_and_data_by_index(index)
  if is_null(cls_data.server_data) then
    return
  end
  self._tbl_cur_multi_stack[cls_data.guid] = cls_data.server_data.Count
  back_bag_module:reset_select_stack(cls_data.server_data, cls_data.server_data.Count)
  if self._select_item_index ~= index or is_force_refresh then
    self:set_item_select_state(index)
    cls:refresh_select()
    cls:set_as_last_sibling()
  elseif by_click then
    local items_for_move = {}
    local items_for_check = {}
    for id, num in pairs(self._tbl_cur_multi_stack) do
      items_for_move[id] = num
      items_for_check[cls_data.server_data.ConfigId] = (items_for_check[cls_data.server_data.ConfigId] or 0) + num
    end
    self:clear_all_select_item_data()
    warehouse_module:add_item_to_warehouse_req(warehouse_module.add_item_to_warehouse_type.home, items_for_move, items_for_check)
  end
end

function M:_refresh_num_one_selected_item(index, is_force_refresh)
  local cls, cls_data = self:_get_item_cls_and_data_by_index(index)
  if is_null(cls_data) or is_null(cls_data.server_data) then
    return
  end
  local max_num = self.holder:get_max_select_item_num(cls_data.server_data, cls_data.server_data.Count)
  back_bag_module:clear_all_stack()
  back_bag_module:reset_select_stack(cls_data.server_data, max_num)
  if max_num <= 0 then
    return
  end
  table.clear(self._tbl_cur_multi_stack)
  self._tbl_cur_multi_stack[cls_data.guid] = max_num
  if self._select_item_index ~= index or is_force_refresh then
    self:set_item_select_state(index)
  end
  cls:set_cur_num_txt(max_num)
  cls:refresh_select()
  cls:set_as_last_sibling()
  lua_event_module:send_event(lua_event_module.event_type.update_bag_item_selected_num, cls_data.server_data)
end

function M:_item_btn_click(cls)
  local cls_data = cls:get_extra_data()
  self:_select_item(cls_data.index, true)
  if not cls:is_new() then
    return
  end
  local config_id = cls_data.server_data.ConfigId
  CsPacketModuleUtil.RecordNewTagExposed(config_id)
  if self._tbl_new_tag_visible ~= nil then
    self._tbl_new_tag_visible[config_id] = false
  end
  self:set_refresh_tog_new_tag_state(true)
  cls_data.is_new_tag_visible = false
  cls:refresh_new_tag()
end

function M:_subtract_btn_click(cls)
  if self._tbl_cur_multi_stack == nil then
    return
  end
  local cls_data = cls:get_extra_data()
  local guid = cls_data.guid
  if self._tbl_cur_multi_stack[guid] == nil then
    return
  end
  local cur_num = self.holder:subtract_select_item_num(cls_data.server_data, self._tbl_cur_multi_stack[guid])
  back_bag_module:change_select_stack(cls_data.server_data, cur_num)
  self._tbl_cur_multi_stack[guid] = cur_num
  if 0 <= cur_num then
    if cur_num == 0 then
      self._tbl_cur_multi_stack[guid] = nil
      if guid == self._select_item_guid then
        self:set_select_item_index(0)
      end
      cls:refresh()
    else
      cls:set_cur_num_txt(cur_num, true)
    end
  end
  lua_event_module:send_event(lua_event_module.event_type.update_bag_item_selected_num, cls_data.server_data)
end

function M:_get_item_cls_and_data_by_index(index)
  local item_id = self._tbl_item_id[index]
  if item_id == nil then
    return
  end
  local cls = self._tbl_items[item_id]
  if cls == nil then
    return
  end
  local item_data = self._lst_cur_show_data[index]
  return cls, item_data
end

function M:set_item_select_state(index)
  local last_index = self._select_item_index
  local last_cls, last_data = self:_get_item_cls_and_data_by_index(last_index)
  if last_index ~= 0 and last_index ~= index and (self.cur_item_select_type == back_bag_module.packet_item_select_type.one_selected or self.cur_item_select_type == back_bag_module.packet_item_select_type.has_arrow_one_selected or self.cur_item_select_type == back_bag_module.packet_item_select_type.num_one_selected) then
    self._tbl_cur_multi_stack[self._select_item_guid] = nil
  end
  self:set_select_item_index(index)
  if not is_null(last_cls) then
    last_cls:refresh_select()
  end
end

function M:_update_bag_item_parent_pos(index)
  local col = math.ceil(index / self._row_item_num)
  local item_pos_y = (self._item_y + 10) * col
  local move_value = math.max(0, math.min(item_pos_y - self._bag_scroll_view_height, self._rect_bag_item_parent.rect.height))
  local time = math.ceil(move_value / self._bag_scroll_view_height) * 0.3
  self._rect_bag_item_parent:SetAnchoredPosY(move_value)
end

function M:_refresh_arrow_show_state()
  if is_null(self._obj_arrow_top) then
    return
  end
  local pos_y = self._rect_bag_item_parent:GetAnchoredPosY()
  UIUtil.set_active(self._obj_arrow_top, pos_y >= self._item_y)
  UIUtil.set_active(self._obj_arrow_bottom, pos_y < self._bag_item_parent_height - self._bag_scroll_view_height - self._item_y)
end

function M:set_refresh_tog_new_tag_state(is_shrink_only)
  self._is_need_refresh_tog_new_tag = true
  if not is_shrink_only then
    self._is_refresh_tog_new_tag_full = true
  end
end

function M:_refresh_tog_new_tag_state()
  CsPacketModuleUtil.RefreshNewTagTabState(self._bag_show_type, self._is_refresh_tog_new_tag_full == true)
  self._is_refresh_tog_new_tag_full = false
  for _, tog_cls in ipairs(self.all_togs) do
    tog_cls:refresh_new_tag_ui()
  end
end

function M:_show_transfer_effect(show_types)
end

function M:_set_bag_type_tips_show_state(is_show)
  if not self._is_show_tog_tips then
    self._is_show_tog_tips = true
    return
  end
  if is_null(self._obj_bag_type) then
    return
  end
  UIUtil.set_active(self._obj_bag_type, is_show)
  if is_show then
    local str = back_bag_module.bag_main_type_title[self.cur_tog_type] or ""
    if string.is_valid(str) then
      UIUtil.set_text_by_id(self._txt_bag_type, str)
    end
    if self._anim_bag_type.isPlaying then
      self._anim_bag_type:Stop()
    end
    self._anim_bag_type:Play("CommonBagCutTogAnim")
  end
end

function M:get_cur_tog_type()
  return self.cur_tog_type
end

function M:_find_tutorial_item()
  local ui_key = 0
  for i, v in ipairs(self._lst_cur_show_data) do
    ui_key = back_bag_module:check_tutorial_dynamic_key_by_guid(v.guid)
    if ui_key ~= 0 then
      return i, ui_key, v.guid
    end
    ui_key = back_bag_module:check_tutorial_dynamic_key_by_tags(v.guid)
    if ui_key ~= 0 then
      return i, ui_key, v.guid
    end
  end
  return 0, 0, 0
end

function M:_refresh_tutorial_pos()
  if self._tutorial_index > 0 then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self:_update_bag_item_parent_pos(self._tutorial_index)
      self._tutorial_index = 0
    end)
  end
end

function M:_find_item_index_by_cfg_id(cfg_id)
  if is_null(self._lst_cur_show_data) then
    return 0
  end
  for i, v in ipairs(self._lst_cur_show_data) do
    if not_null(v.guid) and 0 < v.guid then
      local server_data = v.server_data or self:get_item_by_guid(v.guid)
      if not_null(server_data) and server_data.ConfigId == cfg_id then
        return i
      end
    end
  end
  return 0
end

local focus_wait_frame_limit = 30

function M:_refresh_focus_pos()
  if self._focus_cfg_id <= 0 then
    return
  end
  local cfg_id = self._focus_cfg_id
  local is_select = self._focus_select
  self._focus_cfg_id = 0
  self._focus_select = false
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    self:_focus_when_refresh_done(cfg_id, is_select, focus_wait_frame_limit)
  end)
end

function M:_focus_when_refresh_done(cfg_id, is_select, remain_frames)
  if self._is_close then
    return
  end
  if 0 < remain_frames and not_null(self._refresh_item_cache) and 0 < #self._refresh_item_cache then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self:_focus_when_refresh_done(cfg_id, is_select, remain_frames - 1)
    end)
    return
  end
  local index = self:_find_item_index_by_cfg_id(cfg_id)
  if index <= 0 then
    Logger.LogWarning(string.format("背包定位：道具%s不在当前页签的可见列表内，仅切换页签", tostring(cfg_id)))
    return
  end
  self:_update_bag_item_parent_pos(index)
  self:_refresh_arrow_show_state()
  if is_select then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if self._is_close then
        return
      end
      local cur_index = self:_find_item_index_by_cfg_id(cfg_id)
      if 0 < cur_index then
        local is_multi_selected = self.cur_item_select_type == back_bag_module.packet_item_select_type.multi_selected
        if is_multi_selected and self._tbl_cur_multi_stack[self._lst_cur_show_data[cur_index].guid] ~= nil then
          return
        end
        self:_select_item(cur_index, is_multi_selected)
      end
    end)
  end
end

function M:cur_tab_info_has_tag(tag)
  if is_null(self._all_tab_infos[self.cur_tog_type]) then
    return false
  end
  return self._all_tab_infos[self.cur_tog_type]:HasTag(tag)
end

function M:get_cur_tab_info()
  return self._all_tab_infos[self.cur_tog_type]
end

function M:is_search_supported()
  return not_null(self._search_group) and CsPacketModuleUtil.IsPacketSearchEnabled(self._bag_show_type)
end

function M:set_search_active(is_active)
  if is_null(self._search_group) then
    return
  end
  is_active = is_active == true
  UIUtil.set_active(self._search_group, is_active)
  if not is_active then
    return
  end
  if self._search_group_panel == nil then
    self._search_group_panel = self:add_panel(search_group_cls, self._search_group)
    self._search_group_panel:set_history_source(function()
      return self:_get_search_history()
    end)
    self._search_group_panel:set_suggestion_source(function(keyword)
      return self:_get_search_suggestions(keyword)
    end)
    self._search_group_panel:set_callbacks(function(keyword)
      return self:_on_search(keyword)
    end, pack(self, M._on_search_exit), pack(self, M._on_search_open), pack(self, M._on_search_exit))
  else
    self._search_group_panel:close()
  end
end

function M:_get_search_history()
  return list_to_table(CsPacketModuleUtil.GetSearchHistory(self._bag_show_type))
end

function M:_on_search_open()
  CsPacketModuleUtil.ClearSearchNameCache(self._bag_show_type)
end

function M:_on_search_exit()
  if self._is_close then
    return
  end
  if not string.is_valid(self._search_keyword) then
    self:_refresh_tog_search_count("")
    return
  end
  self:_refresh_search_result("")
end

function M:_get_search_suggestions(keyword)
  return list_to_table(CsPacketModuleUtil.GetSearchSuggestions(self._bag_show_type, keyword))
end

function M:_on_search(keyword)
  Logger.Log("[BuriedPoint] PacketSearch 1200, keyword = " .. tostring(keyword))
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.packet_search, "PacketSearch", {})
  local total_count = CsPacketModuleUtil.RefreshSearchTabCounts(self._bag_show_type, keyword)
  if total_count <= 0 then
    if string.is_valid(self._search_keyword) then
      self:_refresh_search_result("")
    end
    UIUtil.show_tips_by_text_id("Bag_Search_Fail")
    return false
  end
  self:_refresh_search_result(keyword, total_count)
  CsPacketModuleUtil.AddSearchHistory(self._bag_show_type, keyword)
  return true
end

function M:_refresh_search_result(keyword, total_count)
  self._search_keyword = keyword or ""
  self:_invalidate_cs_guids()
  self._tbl_all_show_data = {}
  self._tbl_item_data_guid_and_index = {}
  local has_result, is_tog_changed = self:_refresh_tog_search_count(self._search_keyword, total_count)
  if not is_tog_changed then
    self:refresh_cur_show_data()
    self:set_select_item_index(0)
    self._is_reload_grid_scroller = true
    self:refresh_bag()
  end
  return has_result
end

function M:_refresh_tog_search_count(keyword, total_count)
  total_count = total_count or CsPacketModuleUtil.RefreshSearchTabCounts(self._bag_show_type, keyword)
  local is_searching = string.is_valid(keyword)
  for _, tog_cls in ipairs(self.all_togs) do
    tog_cls:refresh_search_count(is_searching)
  end
  local is_tog_changed = self:_refresh_search_tog_selection()
  return 0 < total_count, is_tog_changed
end

function M:_refresh_search_tog_selection()
  local cur_tog = self.all_togs[self.cur_tog_type]
  if not_null(cur_tog) and cur_tog:can_select() then
    cur_tog:set_is_on(true)
    return false
  end
  local last_tog_type = self.cur_tog_type
  for _, tog_cls in ipairs(self.all_togs) do
    if tog_cls:can_select() then
      tog_cls:set_is_on(true)
      return self.cur_tog_type ~= last_tog_type
    end
  end
  for _, tog_cls in ipairs(self.all_togs) do
    tog_cls:set_is_on(false)
  end
  return false
end

function M:get_selected_filter_info()
  return self.tbl_bag_show_filter_info[self.cur_tog_type]
end

function M:init_filter_info()
  if self.tbl_bag_show_filter_info[self.cur_tog_type] == nil then
    local filter_cfg = CsPacketModuleUtil.GetPacketTabInfoByIndex(self._bag_show_type, self.cur_tog_type - 1)
    if is_null(filter_cfg) then
      return false
    end
    self.tbl_bag_show_filter_info[self.cur_tog_type] = {
      filter_datas = list_to_table(filter_cfg.FilterDatas),
      select_index = 1
    }
  end
  return true
end

function M:_refresh_dropdown()
  if is_null(self._dropdown_item_filter) then
    self:init_filter_info()
    return
  end
  local tab_info = self:get_cur_tab_info()
  if not self:init_filter_info() or tab_info.isHideFilterUI then
    UIUtil.set_active(self._dropdown_item_filter, false)
    return
  end
  UIUtil.set_active(self._dropdown_item_filter, true)
  local filter_info = self:get_selected_filter_info()
  local filter_datas = (filter_info or {}).filter_datas
  self._dropdown_item_filter.options:Clear()
  local index = 0
  for i, data in ipairs(filter_datas) do
    if filter_info.select_index == i then
      index = i - 1
    end
    self:_add_drop_item(self._dropdown_item_filter, data.name)
  end
  self:bind_callback(self._dropdown_item_filter, function(index)
    self:_on_filter_select(index)
  end)
  self._dropdown_item_filter.value = index
  self._dropdown_item_filter:RefreshShownValue()
end

function M:_add_drop_item(drop_down, text)
  local drop_item = Dropdown.OptionData()
  drop_item.text = UIUtil.get_text_by_id(text)
  drop_down.options:Add(drop_item)
end

function M:on_filter_select(index)
  self._is_code_filter_select = true
  self._dropdown_item_filter.value = index - 1
  self._is_code_filter_select = false
  self._dropdown_item_filter:RefreshShownValue()
end

function M:_on_filter_select(index)
  index = index + 1
  local filter_info = self:get_selected_filter_info()
  if is_null(filter_info) then
    return
  end
  local select_index = filter_info.select_index
  if select_index == index then
    return
  end
  filter_info.select_index = index
  Logger.Log("[BuriedPoint] PacketFilter 1202, index = " .. tostring(index) .. ", is_code = " .. tostring(self._is_code_filter_select == true))
  if not self._is_code_filter_select then
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.packet_filter, "PacketFilter", {})
  end
  self._tbl_all_show_data[self.cur_tog_type] = nil
  self:_invalidate_cs_guids(self.cur_tog_type)
  self:refresh_cur_show_data()
  self:set_select_item_index(0)
  self._is_reload_grid_scroller = true
  self:refresh_bag()
  lua_event_module:send_event(lua_event_module.event_type.change_bag_filter, index)
end

function M:init_sort_type_info()
  if self._tbl_sort_datas == nil then
    self._tbl_sort_datas = {}
    local sort_cfg = LocalDataUtil.get_value(typeof(CS.PacketSortCfg), self._bag_show_type)
    if is_null(sort_cfg) then
      return false
    end
    if is_null(sort_cfg.defSortTypeCfg) then
      return false
    end
    table.insert(self._tbl_sort_datas, sort_cfg.defSortTypeCfg)
    for _, data in ipairs(list_to_table(sort_cfg:GetSortTypeCfgs())) do
      if self:_is_valid_sort_data(data) then
        table.insert(self._tbl_sort_datas, data)
      end
    end
    self._sort_select_index = CsPacketModuleUtil.GetSortSelectIndex(self._bag_show_type)
    if self._sort_select_index < 1 or self._sort_select_index > #self._tbl_sort_datas then
      self._sort_select_index = 1
    end
    self._sort_is_descending = CsPacketModuleUtil.GetSortIsDescending(self._bag_show_type)
  end
  return #self._tbl_sort_datas > 1
end

function M:can_sort()
  if not self:init_sort_type_info() then
    return false
  end
  local tab_info = self:get_cur_tab_info()
  return not not_null(tab_info) or not tab_info.isHideFilterUI
end

function M:_is_valid_sort_data(sort_data)
  return not_null(sort_data) and not_null(sort_data.sortFuncClass)
end

function M:_get_sort_title(sort_data)
  if not self:_is_valid_sort_data(sort_data) or is_null(sort_data.sortTitle) then
    return ""
  end
  return UIUtil.get_text_by_id(sort_data.sortTitle) or ""
end

function M:_refresh_sort_btn()
  if is_null(self._tog_sort) then
    return
  end
  if not self:can_sort() then
    UIUtil.set_active(self._tog_sort, false)
    return
  end
  UIUtil.set_active(self._tog_sort, true)
  if not_null(self._txt_select_sort_name) then
    UIUtil.set_text(self._txt_select_sort_name, self:_get_sort_title(self._tbl_sort_datas[self._sort_select_index]))
  end
  if not_null(self._state_group) then
    self._state_group:SetState(self._sort_is_descending and sort_order_state.descending or sort_order_state.ascending)
  end
end

function M:_open_sort_dialog()
  if not self:can_sort() then
    return
  end
  local options = {}
  for i, data in ipairs(self._tbl_sort_datas) do
    table.insert(options, {
      title = self:_get_sort_title(data),
      value = i
    })
  end
  common_ui_module:open_sort_dialog({
    options = options,
    selected_index = self._sort_select_index,
    show_order = true,
    is_descending = self._sort_is_descending,
    on_selected = function(_, index, is_descending)
      self:_on_sort_type_selected(index, is_descending)
    end,
    on_close = function()
      if not_null(self._tog_sort) then
        self._tog_sort:SetIsOnWithoutNotify(false)
      end
    end,
    align_target = self._tog_sort.transform,
    pos_state = sort_dialog_pos_state
  })
end

function M:_clear_sort_data()
  if self._tbl_sort_datas == nil then
    return
  end
  local sort_cfg = LocalDataUtil.get_value(typeof(CS.PacketSortCfg), self._bag_show_type)
  if not is_null(sort_cfg) then
    sort_cfg:Clear()
  end
end

function M:_on_sort_type_selected(index, is_descending)
  index = index or self._sort_select_index
  if self._tbl_sort_datas == nil or index < 1 or index > #self._tbl_sort_datas then
    return
  end
  is_descending = is_descending == true
  if self._sort_select_index == index and self._sort_is_descending == is_descending then
    return
  end
  self._sort_select_index = index
  self._sort_is_descending = is_descending
  Logger.Log("[BuriedPoint] PacketSort 1201, index = " .. tostring(index) .. ", is_descending = " .. tostring(is_descending))
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.packet_sort, "PacketSort", {})
  CsPacketModuleUtil.SaveSortSelection(self._bag_show_type, index, is_descending)
  self:_refresh_sort_btn()
  local resorted = self:_resort_cur_show_data()
  for tog_type in pairs(self._tbl_all_show_data) do
    if not resorted or tog_type ~= self.cur_tog_type then
      self._tbl_all_show_data[tog_type] = nil
      self._tbl_item_data_guid_and_index[tog_type] = nil
    end
  end
  self:refresh_cur_show_data()
  self:set_select_item_index(0)
  self._is_reload_grid_scroller = true
  self:refresh_bag()
end

function M:_on_cloth_change()
  self._is_cloth_change = false
  local is_searching = string.is_valid(self._search_keyword)
  if is_searching then
    CsPacketModuleUtil.ClearSearchNameCache(self._bag_show_type)
    for i, tab_info in ipairs(self._all_tab_infos) do
      if i ~= self.cur_tog_type and tab_info:HasTag(EntityTagTags.Tags.clothing) then
        self._tbl_all_show_data[i] = nil
        self._tbl_item_data_guid_and_index[i] = nil
        self:_invalidate_cs_guids(i)
      end
    end
  end
  if not self:cur_tab_info_has_tag(EntityTagTags.Tags.clothing) then
    if is_searching then
      self:_refresh_tog_search_count(self._search_keyword)
    end
    return
  end
  local all_make_guid = dic_to_table(appearance_module:get_player_all_cloth_make_guid_and_num())
  local add_items = {}
  local del_guids = {}
  for _, guid in ipairs(list_to_table(CsPacketModuleUtil.GetItemGuidList(back_bag_module.bag_main_type.clothes))) do
    if 0 < guid then
      if all_make_guid[guid] == 1 and back_bag_module:clothe_is_equip_by_make_guid(guid) then
        table.insert(del_guids, guid)
      else
        if self._tbl_item_data_guid_and_index[self.cur_tog_type] == nil then
          self._tbl_item_data_guid_and_index[self.cur_tog_type] = {}
        end
        local index = self._tbl_item_data_guid_and_index[self.cur_tog_type][guid]
        if index == nil or index <= 0 then
          local item = self:get_item_by_guid(guid)
          if not is_searching or not_null(item) and CsPacketModuleUtil.IsSearchCfgIdMatched(self._bag_show_type, item.ConfigId) then
            table.insert(add_items, item)
          end
        end
      end
    end
  end
  self._select_item_index_cache = self._select_item_index
  for _, guid in ipairs(del_guids) do
    self:del_item_data(self.cur_tog_type, guid)
  end
  add_items = self:replace_item_data(add_items)
  if 0 < #add_items then
    for _, item in ipairs(add_items) do
      self:add_item_data(self.cur_tog_type, item)
    end
  end
  if is_searching then
    self:_refresh_tog_search_count(self._search_keyword)
  end
  self:set_select_item_index(0)
  self:refresh_cur_show_data()
  self:refresh_bag()
end

return M
