local M = G.Class("FarmingPacketSlotPanel", G.UIPanel)
local base = G.UIPanel

function M:set_data(slot_data)
  self:set_active(slot_data ~= nil)
  if slot_data == nil then
    return
  end
  if self._slot_index ~= slot_data.SlotId then
    self._last_has_item = nil
  end
  self._slot_data = slot_data
  self._slot_index = slot_data.SlotId
  self:_refresh_slot_ui()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnFarmingSlotDataUpdated, function(slot_index)
    if self._slot_index and self._slot_index == slot_index then
      self:_refresh_slot_ui()
    end
  end)
end

function M:on_enable()
  base.on_enable(self)
  self:play_anim("item_inserted")
  self._last_has_item = nil
end

function M:on_disable()
  self:play_anim("item_inserted")
  base.on_disable(self)
end

function M:get_btn()
  return self._btn_bg
end

function M:get_btn_delete()
  return self._btn_delete
end

function M:_refresh_slot_ui()
  if is_null(self._slot_data) then
    return
  end
  local has_item = self._slot_data.ItemGuid > 0
  local play_insert = self._last_has_item == false and has_item == true
  local play_remove = self._last_has_item == true and has_item == false
  self._last_has_item = has_item
  UIUtil.set_active(self._btn_delete, has_item)
  if has_item then
    UIUtil.set_image(self._img_icon, self._slot_data.Icon, self:get_load_proxy())
    UIUtil.set_text(self._txt_slotname, self._slot_data.Name)
    UIUtil.set_text(self._txt_holdnum, tostring(self._slot_data.HoldNum))
    self._state_group:SetState(2)
    if play_insert then
      self:play_anim("item_insert")
    end
  elseif quick_plant_module:is_special_slot(self._slot_data) then
    self:set_active(false)
  else
    self._state_group:SetState(0)
    if play_remove then
      self:play_anim("item_remove")
    end
  end
end

return M
