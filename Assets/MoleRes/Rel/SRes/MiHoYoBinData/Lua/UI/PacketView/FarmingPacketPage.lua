local M = G.Class("FarmingPacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow
local farming_slot_panel_class_name = "UI/QuickPlant/FarmingPacketSlotPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/FarmingPacketPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self.bag_panel_cls_name = "UI/PacketView/FarmingBagPanel"
  self.bag_show_type = back_bag_module.bag_show_type.farming
  self.cur_item_select_type = back_bag_module.packet_item_select_type.one_selected
  self._slot_panels = {}
  self._cur_select_item_data = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._state_group_platform:SetState(InputManagerIns.is_touch() and 1 or 0)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnFarmingSlotDataUpdated, pack(self, M._on_farming_slot_data_updated))
  self:add_evt_listener(EventID.LuaChangePacket, function()
    if self._is_close then
      return
    end
    self.common_bag_panel:set_refresh_tog_tracking_state()
  end)
  self:add_evt_listener(EventID.LuaTrackingChange, function()
    if self._is_close then
      return
    end
    self.common_bag_panel:set_refresh_tog_tracking_state()
    self:grid_scroller_refresh_current()
  end)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
end

function M:on_close()
  if self.common_bag_panel then
    self.common_bag_panel:close_self()
  end
  base.on_close(self)
end

function M:refresh_ui()
  base.refresh_ui(self)
  self:refresh_slots()
  self.common_bag_panel:set_refresh_tog_tracking_state()
end

function M:refresh_data()
  base.refresh_data(self)
end

function M:_on_farming_slot_data_updated()
  if self.cur_select_item then
    self:refresh_option_panel(self.cur_select_item)
  end
  self:refresh_slots()
  self:grid_scroller_refresh_current()
end

function M:get_lock_state(item)
  return base.get_lock_state(self, item) or not CsQuickFarmingModuleUtil.IsAvailableInFarmingBag(item)
end

function M:refresh_slots()
  self._cur_slots_data = quick_plant_module:get_current_slots_data()
  for slot_id = 1, self._cur_slots_data.SlotNum do
    local slot_panel = self._slot_panels[slot_id]
    if slot_panel == nil then
      local go = slot_id == 1 and self._obj_slot or UIUtil.load_prefab_set_parent(self._obj_slot, self._trans_slot_group)
      slot_panel = self:add_panel(farming_slot_panel_class_name, go.transform)
      self._slot_panels[slot_id] = slot_panel
      self:bind_callback(slot_panel:get_btn(), function()
        quick_plant_module:unequip_item_by_slot_id(slot_id)
      end)
      self:bind_callback(slot_panel:get_btn_delete(), function()
        quick_plant_module:unequip_item_by_slot_id(slot_id)
      end)
    end
    if self._cur_slots_data:IsCommonSlot(slot_id) then
      slot_panel:set_data(self._cur_slots_data:GetSlotData(slot_id))
    else
      slot_panel:set_data(nil)
    end
  end
  for slot_id = self._cur_slots_data.SlotNum + 1, #self._slot_panels do
    self._slot_panels[slot_id]:set_data(nil)
  end
end

function M:refresh_selected_ui(select_item_data)
  self:refresh_detail_panel(select_item_data)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

return M
