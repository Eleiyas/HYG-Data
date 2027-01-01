local M = G.Class("GiftStaffBagPanel", "UI/LitePacketView/LiteCommonBagPanel")
local base = G.LiteCommonBagPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LitePacketView/LiteCommonBagPanel"
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self._extra_item_data = {}
  self._virtual_guids = {}
  self._virtual_guids_item = {}
  self._souvenir_item_guid = {}
  local souvenir_list = CsMainLandStationModuleUtil.GetStationSouvenirList()
  if souvenir_list then
    for i = 0, souvenir_list.Count - 1 do
      local souvenir = souvenir_list[i]
      if not souvenir.IsTaken then
        if self._extra_item_data[souvenir.ItemId] == nil then
          self._extra_item_data[souvenir.ItemId] = {
            num = 0,
            item_id = souvenir.ItemId,
            guid = {
              souvenir.Guid
            },
            index = -1
          }
        else
          table.insert(self._extra_item_data[souvenir.ItemId].guid, souvenir.Guid)
        end
        self._extra_item_data[souvenir.ItemId].num = self._extra_item_data[souvenir.ItemId].num + souvenir.ItemNum
        if not CsPacketModuleUtil.HasItem(souvenir.ItemId) then
          self._virtual_guids[souvenir.Guid] = souvenir.ItemId
        end
      end
    end
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:_init_item_extra_data(item_data, index)
  base._init_item_extra_data(self, item_data, index)
  if not item_data.server_data then
    return
  end
  local first_item = item_data.server_data.firstItem
  local cfg_id = first_item.cfg.id
  if self._extra_item_data[cfg_id] and (self._extra_item_data[cfg_id].index == -1 or self._extra_item_data[cfg_id].index == index) then
    item_data.show_count = item_data.server_data.Count + self._extra_item_data[cfg_id].num
    self._tbl_cur_multi_stack[item_data.guid] = self._extra_item_data[cfg_id].num
    self._extra_item_data[cfg_id].index = index
    for _, souvenir_guid in ipairs(self._extra_item_data[cfg_id].guid) do
      self._souvenir_item_guid[souvenir_guid] = item_data.guid
    end
  end
end

function M:get_gift_count(server_data)
  local cfg_id = server_data.firstItem.cfg.id
  if self._extra_item_data[cfg_id] then
    return server_data.Count + self._extra_item_data[cfg_id].num
  end
  return server_data.Count
end

function M:remove_gift(guid)
  if self._souvenir_item_guid[guid] then
    guid = self._souvenir_item_guid[guid]
  end
  local index = self._tbl_item_data_guid_and_index[self.cur_tog_type][guid]
  if index == nil then
    return
  end
  local cls, cls_data = self:_get_item_cls_and_data_by_index(index)
  if is_null(cls_data) or is_null(cls_data.server_data) then
    return
  end
  self:_subtract_btn_click(cls)
end

function M:refresh_ui(tog_sort_type)
  self._tbl_item_id = {}
  self._refresh_item_cache = {}
  self._all_tab_infos = list_to_table(CsPacketModuleUtil.GetPacketTabInfos(self._bag_show_type))
  self:on_tog_click(1, self._all_tab_infos[1], true)
  self._state_group_tab:SetState(1)
end

function M:_set_tog_is_on(tog_cls)
  self:on_tog_click(tog_cls.tog_type, true)
end

function M:init_filter_info()
  if self.tbl_bag_show_filter_info[self.cur_tog_type] == nil then
    local filter_data = {}
    self.tbl_bag_show_filter_info[self.cur_tog_type] = {
      filter_datas = filter_data,
      select_index = -1,
      select_filter_data = filter_data[1]
    }
  end
  return true
end

function M:get_item_guids(select_index)
  return list_to_table(CsPacketModuleUtil.GetItemGuids(self._bag_show_type, 0, 0))
end

function M:get_item_by_guid(guid)
  local item = self._all_tab_infos[self.cur_tog_type]:GetItemStackByGuid(guid)
  if is_null(item) and self._bag_show_type == back_bag_module.bag_show_type.gift_staff and self._virtual_guids[guid] then
    item = self._virtual_guids_item[guid]
    if is_null(item) then
      local cfg_id = self._virtual_guids[guid]
      local first_item = CS.Proto.Item()
      first_item.GUID = guid
      first_item.ConFigID = cfg_id
      first_item.Count = 0
      first_item.isLock = false
      item = CsPacketModuleUtil.AddTempStack(first_item)
      self._virtual_guids_item[guid] = item
    end
  end
  return item
end

return M
