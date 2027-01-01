local M = G.Class("NpcDiyCardExchangePacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow
local MAX_EXCHANGE_ITEM_NUM = 2
local slot_state_index = {empty = 0, filled = 2}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Npc12SpGame/Npc12SpGamePacketPage"
  self.config.type = EUIType.Page
  self.bag_show_type = back_bag_module.bag_show_type.npc_diy_card_exchange
  self.cur_item_select_type = back_bag_module.packet_item_select_type.num_multi_selected
  self._slot_list = nil
  self._is_close = false
  self._is_end_broadcast = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_init_item_slots()
  self:_refresh_submit_state()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._is_end_broadcast = false
end

function M:on_disable()
  base.on_disable(self)
end

function M:check_3c_validate()
  local extra_data = self:get_extra_data()
  if extra_data and not extra_data.show_mode then
    extra_data.show_mode = self.bag_show_type
  end
  return base.check_3c_validate(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  if not is_null(self._btn_confirm) then
    self:bind_callback(self._btn_confirm, pack(self, M._on_btn_confirm_click))
  end
end

function M:_on_btn_close_click()
  self:_close_page(0)
end

function M:on_close()
  base.on_close(self)
  self:_broadcast_page_end(0)
end

function M:_on_btn_confirm_click()
  if self._is_close then
    return
  end
  if self:_get_total_select_num() ~= MAX_EXCHANGE_ITEM_NUM then
    return
  end
  local guid_list = self:_get_submit_guid_list()
  if #guid_list ~= MAX_EXCHANGE_ITEM_NUM then
    return
  end
  local send_data = {}
  for _, guid in ipairs(guid_list) do
    send_data[guid] = (send_data[guid] or 0) + 1
  end
  CsPacketModuleUtil.SetDelayDeliveryItems(send_data)
  self:_close_page(1)
end

function M:refresh_data()
  base.refresh_data(self)
  self:_refresh_item_slots()
  self:_refresh_submit_state()
end

function M:get_max_select_item_num(server_data, cur_num)
  local ret_num = cur_num or 0
  if ret_num >= server_data.Count then
    return ret_num
  end
  if self:_get_total_select_num() >= MAX_EXCHANGE_ITEM_NUM then
    return ret_num
  end
  return ret_num + 1
end

function M:subtract_select_item_num(server_data, cur_num)
  cur_num = cur_num or 0
  if cur_num <= 0 then
    return 0
  end
  return cur_num - 1
end

function M:on_update_bag_item_selected_num(server_data)
  base.on_update_bag_item_selected_num(self, server_data)
  self:_refresh_item_slots()
  self:_refresh_submit_state()
end

function M:_on_slot_click(slot_index)
  local slot = self._slot_list and self._slot_list[slot_index]
  if slot == nil or slot.stack_guid == 0 then
    return
  end
  if is_null(self.common_bag_panel) then
    return
  end
  local stack_guid = slot.stack_guid
  self:_set_slot_empty(slot)
  self:change_item_num_by_guid(stack_guid, -1)
  self:_refresh_item_slots()
  self:_refresh_submit_state()
end

function M:_get_select_item_data_list()
  if is_null(self.common_bag_panel) or self.common_bag_panel._tbl_cur_multi_stack == nil then
    return {}
  end
  return self:get_all_select_item_data()
end

function M:_get_total_select_num()
  local total = 0
  for _, item_data in ipairs(self:_get_select_item_data_list()) do
    total = total + item_data.num
  end
  return total
end

function M:_get_submit_guid_list()
  local guid_list = {}
  for _, item_data in ipairs(self:_get_select_item_data_list()) do
    local stack_info = back_bag_module:get_select_stack_info_by_stack_id(item_data.server_data.StackGuid)
    for guid, num in pairs(stack_info or {}) do
      for _ = 1, num do
        table.insert(guid_list, guid)
      end
    end
  end
  return guid_list
end

function M:_init_item_slots()
  if is_null(self._trans_item_group) then
    return
  end
  self._slot_list = {}
  local children_count = math.min(self._trans_item_group.childCount, MAX_EXCHANGE_ITEM_NUM)
  for i = 0, children_count - 1 do
    local slot_trans = self._trans_item_group:GetChild(i)
    local slot = {
      trans = slot_trans,
      state_group_type = UIUtil.find_ui_state_group(slot_trans, "state_group_type"),
      item_panel = self:add_panel(item_module.item_v2_panel_cls_name, slot_trans),
      stack_guid = 0
    }
    local slot_index = #self._slot_list + 1
    self:bind_callback(UIUtil.find_button_ex(slot_trans), function()
      self:_on_slot_click(slot_index)
    end)
    if not is_null(slot.state_group_type) then
      slot.state_group_type:SetState(slot_state_index.empty)
    end
    table.insert(self._slot_list, slot)
  end
end

function M:_refresh_item_slots()
  if self._slot_list == nil then
    return
  end
  local select_map = {}
  for _, item_data in ipairs(self:_get_select_item_data_list()) do
    select_map[item_data.server_data.StackGuid] = {
      num = item_data.num,
      server_data = item_data.server_data
    }
  end
  local claimed = {}
  for _, slot in ipairs(self._slot_list) do
    local guid = slot.stack_guid
    local info = guid ~= 0 and select_map[guid] or nil
    if info ~= nil and (claimed[guid] or 0) < info.num then
      claimed[guid] = (claimed[guid] or 0) + 1
      self:_set_slot_item(slot, info.server_data)
    else
      self:_set_slot_empty(slot)
    end
  end
  for guid, info in pairs(select_map) do
    local remaining = info.num - (claimed[guid] or 0)
    if 0 < remaining then
      for _, slot in ipairs(self._slot_list) do
        if remaining <= 0 then
          break
        end
        if slot.stack_guid == 0 then
          claimed[guid] = (claimed[guid] or 0) + 1
          remaining = remaining - 1
          self:_set_slot_item(slot, info.server_data)
        end
      end
    end
  end
end

function M:_set_slot_item(slot, server_data)
  slot.stack_guid = server_data.StackGuid
  if not is_null(slot.item_panel) then
    slot.item_panel:set_item_data(server_data.ConfigId, 1, server_data)
  end
  if not is_null(slot.state_group_type) then
    slot.state_group_type:SetState(slot_state_index.filled)
  end
end

function M:_set_slot_empty(slot)
  slot.stack_guid = 0
  if not is_null(slot.item_panel) then
    slot.item_panel:set_empty()
  end
  if not is_null(slot.state_group_type) then
    slot.state_group_type:SetState(slot_state_index.empty)
  end
end

function M:_refresh_submit_state()
  local is_full = self:_get_total_select_num() >= MAX_EXCHANGE_ITEM_NUM
  if not is_null(self._btn_confirm) then
    self._btn_confirm.interactable = is_full
  end
  if not is_null(self._txt_num) then
    self._txt_num.text = string.format("%d/%d", self:_get_total_select_num(), MAX_EXCHANGE_ITEM_NUM)
  end
end

function M:_close_page(result)
  if self._is_close then
    return
  end
  self._is_close = true
  self:_broadcast_page_end(result)
  self:close_self()
end

function M:_broadcast_page_end(value)
  if self._is_end_broadcast then
    return
  end
  self._is_end_broadcast = true
  EventCenter.Broadcast(EventID.Performance.OnNpcDiyCardExchangePageEnd, value)
end

return M
