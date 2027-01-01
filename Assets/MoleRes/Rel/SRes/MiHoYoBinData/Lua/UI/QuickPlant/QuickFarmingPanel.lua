local M = G.Class("QuickFarmingPanel", G.UIPanel)
local base = G.UIPanel
local farming_slot_panel_class_name = "UI/QuickPlant/FarmingSlotPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/QuickPlant/QuickPlant_HUD"
  self.config.type = EUIType.Panel
  self._is_showing = nil
end

function M:register_events()
  base.register_events(self)
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
  self:_add_ui_listener()
  UIUtil.set_active(self._trans_slot, false)
  self._slot_panels = {}
end

function M:on_enable()
  base.on_enable(self)
  local show_tips = quick_plant_module:consume_open_by_equip() and not self.holder:is_back_from_bag()
  self:refresh_panel(show_tips, true)
end

function M:bind_callbacks()
  self:add_evt_listener(EventID.OnSelectedFarmingSlotChanged, function(slot_id)
    self:_refresh_slot_tips(slot_id)
  end)
  self:add_evt_listener(EventID.OnFarmingSlotDataUpdated, function(slot_id)
    self:_refresh_slot_tips(slot_id)
    self:_handle_select_slot(quick_plant_module:get_cur_selected_index())
  end)
end

function M:refresh_panel(show_selected_tips, is_from_enable)
  if self._slot_panels == nil then
    return
  end
  self._cur_slots_data = quick_plant_module:get_current_slots_data()
  for slot_id = 1, self._cur_slots_data.SlotNum do
    local slot_panel = self._slot_panels[slot_id]
    if slot_panel == nil then
      local go = UIUtil.load_prefab_set_parent(self._obj_slot, self._trans_slot_group)
      slot_panel = self:add_panel(farming_slot_panel_class_name, go.transform)
      self._slot_panels[slot_id] = slot_panel
      self:bind_callback(slot_panel:get_btn(), function()
        if quick_plant_module:is_in_action() then
          return
        end
        self:_handle_select_slot(slot_id)
      end)
    end
    slot_panel:set_data(self._cur_slots_data:GetSlotData(slot_id), show_selected_tips)
  end
  for slot_id = self._cur_slots_data.SlotNum + 1, #self._slot_panels do
    self._slot_panels[slot_id]:set_data(nil)
  end
  UIUtil.set_active(self._btn_open_bag, quick_plant_module:get_cur_mode() ~= quick_plant_module.holding_mode.water_pot)
  self._state_group_platform:SetState(InputManagerIns.is_touch() and 1 or 0)
  self:_refresh_slot_tips(self._cur_slots_data.SelectedSlotIndex)
  if show_selected_tips and not is_from_enable and self._has_binder then
    self.binder:PlayEnterAnim(nil)
  end
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_open_bag, pack(self, M._on_btn_open_bag_click))
end

function M:_on_btn_open_bag_click()
  self.holder:on_btn_open_bag_click()
end

function M:_handle_select_slot(slot_id)
  if self._cur_slots_data == nil then
    return
  end
  local need_equip = true
  if quick_plant_module:get_cur_mode() == quick_plant_module.holding_mode.seed_bag then
    local cur_slot = self._cur_slots_data:GetSlotData(self._cur_slots_data.SelectedSlotIndex)
    local new_slot = self._cur_slots_data:GetSlotData(slot_id)
    if cur_slot and new_slot and cur_slot.ItemId > 0 and cur_slot.ItemId == new_slot.ItemId then
      need_equip = false
    end
  end
  self._cur_slots_data:SetSelectedSlot(slot_id, true, need_equip)
end

function M:_refresh_slot_tips(slot_id)
  if self._slot_panels[slot_id] == nil or not self._slot_panels[slot_id]:is_selected() then
    return
  end
  local item_id = self._slot_panels[slot_id]:get_item_id()
  if item_id == 0 then
    UIUtil.set_active(self._trans_tips, false)
  end
  local is_seed_bag = item_module:is_seed_bag(item_id)
  local is_fert_bag = item_module:is_fertilizer_bag(item_id)
  UIUtil.set_active(self._trans_tips, is_seed_bag or is_fert_bag)
  if is_seed_bag then
    local mature_time, round = quick_plant_module:get_seed_growth_info(item_id)
    if mature_time ~= 0 and round ~= 0 then
      local tip = string.format(UIUtil.get_text_by_id("Bag_Crop_Seed_Func"), mature_time, round)
      UIUtil.set_text(self._txt_tips, tip)
    else
      UIUtil.set_active(self._trans_tips, false)
    end
  elseif is_fert_bag then
    local des = item_module:get_item_des_by_id(item_id)
    UIUtil.set_text(self._txt_tips, des)
  end
end

return M
