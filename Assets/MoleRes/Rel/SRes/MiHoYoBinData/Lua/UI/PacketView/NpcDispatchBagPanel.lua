local M = G.Class("NpcDispatchBagPanel", "UI/LitePacketView/LiteCommonBagPanel")
local base = G.LiteCommonBagPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LitePacketView/LiteCommonBagPanel"
  self._special_interaction_id = 9
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_text_by_id(self._txt_title, "NpcSpGameBag_1013_1")
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:set_title_by_text_id(text_id)
  UIUtil.set_text_by_id(self._txt_title, text_id)
end

function M:set_special_interaction_id(id)
  self._special_interaction_id = id
end

function M:_refresh_tab_sidebar_state()
  if not is_null(self._state_group_tab) then
    self._state_group_tab:SetState(1)
  end
end

function M:get_stack_remain_count(stack)
  if is_null(stack) then
    return 0
  end
  if stack:IsSingle() then
    return CsNPCPersonaGameModuleUtil.GetItemRemainNumByGuid(self._special_interaction_id, stack.FirstGuid)
  end
  local remain_count = 0
  for _, guid in ipairs(list_to_table(stack.SourceGuids)) do
    remain_count = remain_count + CsNPCPersonaGameModuleUtil.GetItemRemainNumByGuid(self._special_interaction_id, guid)
  end
  return remain_count
end

function M:get_all_select_item_data()
  local ret_tbl = {}
  for guid, num in pairs(self._tbl_cur_multi_stack) do
    local item = self:get_item_by_guid(guid)
    if not is_null(item) and 0 < num then
      local remain_count = self:get_stack_remain_count(item)
      table.insert(ret_tbl, {
        server_data = item,
        num = num,
        remain_count = remain_count
      })
    end
  end
  return ret_tbl
end

function M:change_item_data(bag_type, item)
  base.change_item_data(self, bag_type, item)
  if self._tbl_item_data_guid_and_index[bag_type] then
    local index = self._tbl_item_data_guid_and_index[bag_type][item.StackGuid]
    if index and 0 < index then
      self._tbl_all_show_data[bag_type][index].show_count = self:get_stack_remain_count(item)
    end
  end
end

function M:_init_item_extra_data(item_data, index)
  base._init_item_extra_data(self, item_data, index)
  if not is_null(item_data.server_data) then
    item_data.show_count = self:get_stack_remain_count(item_data.server_data)
  end
  item_data.is_lock = false
end

function M:get_item_guids(select_index)
  local guids = base.get_item_guids(self, select_index)
  local ret_guids = {}
  for i = 1, #guids do
    local stack = CsPacketModuleUtil.GetStackByGuid(guids[i])
    if not is_null(stack) and CsGameplayTagUtilUtil.ConfigHasTag(stack.ConfigId, EntityTagTags.Tags.food_food_variety_kingdish) then
      Logger.Log(string.format("DispatchBag filter kingdish stack, stack_guid=%s, cfg_id=%s", tostring(guids[i]), tostring(stack.ConfigId)))
    else
      table.insert(ret_guids, guids[i])
    end
  end
  return ret_guids
end

return M
