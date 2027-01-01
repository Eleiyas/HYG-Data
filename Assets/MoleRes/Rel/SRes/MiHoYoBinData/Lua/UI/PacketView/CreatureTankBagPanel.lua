local M = G.Class("CreatureTankBagPanel", "UI/PacketView/CommonBagPanel")
local base = G.CommonBagPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/CommonBagPanel"
end

function M:on_create()
  base.on_create(self)
  self._remove_guid = 0
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaTakeFromToCreatureTankOrganisms, function(change_guid)
    self._remove_guid = change_guid
    CsPacketModuleUtil.ClearTempStacks()
    for i, _ in ipairs(self._all_tab_infos) do
      self:del_item_data(i, change_guid)
    end
  end)
end

function M:on_bag_change(change_stack_data)
  base.on_bag_change(self, change_stack_data)
  if self._remove_guid <= 0 then
    return
  end
  self._remove_guid = 0
  local target_guid = 0
  for _, stack in ipairs(list_to_table(change_stack_data.addStacks)) do
    target_guid = stack.StackGuid
    break
  end
  if target_guid <= 0 then
    for stack, change_num in pairs(dic_to_table(change_stack_data.changeStacks)) do
      if 0 < change_num then
        target_guid = stack.StackGuid
        break
      end
    end
  end
  local guid_indexes = self._tbl_item_data_guid_and_index[self.cur_tog_type]
  local select_index = guid_indexes and guid_indexes[target_guid] or 0
  if 0 < select_index then
    self:_select_item(select_index, nil, true)
  end
end

return M
