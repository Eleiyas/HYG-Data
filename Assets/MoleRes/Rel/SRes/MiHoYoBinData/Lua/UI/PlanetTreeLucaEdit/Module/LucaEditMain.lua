luca_edit_module = luca_edit_module or {}
local WEATHER_BLOCKED_TEXT_ID = {
  "PlanetTreeLucaEditNewPage_txt_33",
  "PlanetTreeLucaEditNewPage_txt_34",
  "PlanetTreeLucaEditNewPage_txt_35"
}

function luca_edit_module:open_edit_page()
  UIManagerInstance:open("UI/PlanetTreeLucaEdit/PlanetTreeLucaEditPage")
end

function luca_edit_module:open_check_luca_dialog(luca_id)
  UIManagerInstance:open("UI/PlanetTreeLucaEdit/PlanetTreeCheckLucaDialog", {luca_id = luca_id})
end

function luca_edit_module:is_luca_in_bag(luca_id)
  local item_id = self:get_luca_item_id(luca_id)
  if item_id == 0 then
    return false
  end
  return 0 < (back_bag_module:get_item_num(item_id) or 0)
end

function luca_edit_module:is_luca_available(luca_id)
  return self:is_luca_in_bag(luca_id) or self:is_orig_equipped(luca_id)
end

function luca_edit_module:is_luca_new(luca_id)
  return not red_point_module:is_recorded_with_id(red_point_module.red_point_type.new_luca, luca_id)
end

function luca_edit_module:mark_luca_read(luca_id)
  red_point_module:record_with_id(red_point_module.red_point_type.new_luca, luca_id)
end

function luca_edit_module:has_new_luca()
  local cs_data = CsLucaHeartModuleUtil.LucaHeartData
  if is_null(cs_data) then
    return false
  end
  for _, single in pairs(list_to_table(cs_data:GetAllLucaData()) or {}) do
    if single.bUnlock and self:is_luca_new(single.id) then
      return true
    end
  end
  return false
end

function luca_edit_module:has_new_in_category(category_id)
  for _, data in ipairs(self:get_orig_luca_list()) do
    if data.category_id == category_id and data.is_unlock and self:is_luca_new(data.id) then
      return true
    end
  end
  return false
end

function luca_edit_module:get_detail_state(luca_id)
  local state = self.detail_state
  if self:is_editing_equipped(luca_id) then
    return state.unequip
  end
  if not self:is_luca_available(luca_id) then
    return state.not_in_bag
  end
  if self:find_editing_slot_by_effect(self:get_luca_effect_id(luca_id), luca_id) ~= nil then
    return state.replace
  end
  if self:get_editing_empty_slot() == nil then
    return state.slot_full
  end
  return state.equip
end

function luca_edit_module:try_equip(luca_id, force_replace)
  local result = self.equip_result
  local data = self:get_orig_luca(luca_id)
  if data == nil or not data.is_unlock then
    return result.invalid
  end
  if self:is_editing_equipped(luca_id) then
    return result.ok, self:find_editing_slot_by_luca(luca_id), 0
  end
  if not self:is_luca_available(luca_id) then
    return result.not_in_bag
  end
  local conflict_slot = self:find_editing_slot_by_effect(data.effect_id, luca_id)
  if conflict_slot ~= nil then
    local replaced_luca_id = self:get_editing_slot(conflict_slot)
    if not force_replace then
      return result.replace, conflict_slot, replaced_luca_id
    end
    self:set_editing_slot(conflict_slot, luca_id)
    return result.ok, conflict_slot, replaced_luca_id
  end
  local empty_slot = self:get_editing_empty_slot()
  if empty_slot == nil then
    return result.slot_full
  end
  self:set_editing_slot(empty_slot, luca_id)
  return result.ok, empty_slot, 0
end

function luca_edit_module:unequip(luca_id)
  local slot_index = self:find_editing_slot_by_luca(luca_id)
  if slot_index == nil then
    return false
  end
  self:set_editing_slot(slot_index, 0)
  return true
end

function luca_edit_module:clear_all()
  for i = 1, self:get_slot_num() do
    self:set_editing_slot(i, 0)
  end
end

function luca_edit_module:submit(callback)
  self:record_submit_for_tips()
  CsPlanetTreeUtil.SubmitLucaEdit(self:get_editing_slot_array(), function(success)
    if success then
      self:update_orig_data()
      self:reset_editing_slots()
    else
      self:clear_submit_tips()
    end
    if callback ~= nil then
      callback(success)
    end
  end)
end

function luca_edit_module:record_submit_for_tips()
  self._tips_new_equipped = {}
  for i = 1, self:get_slot_num() do
    local luca_id = self:get_editing_slot(i)
    if luca_id ~= 0 and not self:is_orig_equipped(luca_id) then
      table.insert(self._tips_new_equipped, luca_id)
    end
  end
end

function luca_edit_module:clear_submit_tips()
  self._tips_new_equipped = nil
end

function luca_edit_module:show_submit_tips()
  local new_equipped = self._tips_new_equipped
  self:clear_submit_tips()
  if new_equipped == nil then
    return
  end
  local blocked_names = {}
  for _, luca_id in ipairs(new_equipped) do
    if self:is_luca_weather_blocked(luca_id) then
      table.insert(blocked_names, self:get_luca_name(luca_id))
    end
  end
  if 0 < #blocked_names then
    self:_show_name_list_tips(WEATHER_BLOCKED_TEXT_ID, blocked_names)
    return
  end
  UIUtil.show_tips_by_text_id("Tips_LUCA_TakeEffect")
end

function luca_edit_module:_show_name_list_tips(text_ids, names)
  local count = #names
  if count == 0 then
    return
  end
  if count > #text_ids then
    count = #text_ids
  end
  UIUtil.show_tips_by_text_id(text_ids[count], table.unpack(names, 1, count))
end

return luca_edit_module
