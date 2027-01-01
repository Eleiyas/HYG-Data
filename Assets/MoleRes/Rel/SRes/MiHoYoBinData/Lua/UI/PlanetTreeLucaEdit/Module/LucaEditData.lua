luca_edit_module = luca_edit_module or {}

function luca_edit_module:create_edit_session()
  self:update_orig_data()
  self:reset_editing_slots()
end

function luca_edit_module:update_orig_data()
  self:_update_orig_luca()
  self:_update_orig_slots()
end

function luca_edit_module:reset_editing_slots()
  self._editing_slots = {}
  for i = 1, self:get_slot_num() do
    self._editing_slots[i] = self:get_orig_slot(i)
  end
end

function luca_edit_module:clear_edit_session()
  self._orig_luca_list = {}
  self._orig_luca_map = {}
  self._orig_group_cache = {}
  self._orig_slots = {}
  self._orig_unlock_slot_num = 0
  self._editing_slots = {}
end

function luca_edit_module:_update_orig_luca()
  self._orig_luca_list = {}
  self._orig_luca_map = {}
  self._orig_group_cache = {}
  local cs_data = CsLucaHeartModuleUtil.LucaHeartData
  if is_null(cs_data) then
    Logger.Log("[LucaEdit] update orig luca failed: LucaHeartData is nil")
    return
  end
  for _, single in pairs(list_to_table(cs_data:GetAllLucaData()) or {}) do
    local data = {
      id = single.id,
      cfg = single.cfg,
      is_unlock = single.bUnlock,
      is_equipped = single.bEquiped,
      slot_idx = single.slotIdx,
      unlock_timestamp = single.unlockTimestamp,
      effect_id = self:get_luca_effect_id(single.id),
      category_id = self:get_luca_category_id(single.id)
    }
    table.insert(self._orig_luca_list, data)
    self._orig_luca_map[single.id] = data
  end
end

function luca_edit_module:get_orig_luca(luca_id)
  return self._orig_luca_map[luca_id]
end

function luca_edit_module:get_orig_luca_list()
  return self._orig_luca_list
end

function luca_edit_module:get_orig_group_list(category_id)
  local selected_galaxy_type = CsGameplayUtilitiesGalaxyUtil.GetSelectedGalaxyType() or 0
  local galaxy_group_cache = self._orig_group_cache[selected_galaxy_type]
  if galaxy_group_cache == nil then
    galaxy_group_cache = {}
    self._orig_group_cache[selected_galaxy_type] = galaxy_group_cache
  end
  if galaxy_group_cache[category_id] ~= nil then
    return galaxy_group_cache[category_id]
  end
  local group_map = {}
  local groups = {}
  for _, data in ipairs(self._orig_luca_list) do
    local luca_galaxy_id = data.cfg and data.cfg.lucagalaxyid or 0
    if data.category_id == category_id and data.effect_id ~= 0 and (luca_galaxy_id == 0 or luca_galaxy_id ~= selected_galaxy_type) then
      local group = group_map[data.effect_id]
      if group == nil then
        group = {
          effect_id = data.effect_id,
          name = self:get_effect_name(data.effect_id),
          lucas = {}
        }
        group_map[data.effect_id] = group
        table.insert(groups, group)
      end
      table.insert(group.lucas, data)
    end
  end
  table.sort(groups, function(a, b)
    return a.effect_id < b.effect_id
  end)
  for _, group in ipairs(groups) do
    table.sort(group.lucas, function(a, b)
      local rank_a = a.is_equipped and 1 or a.is_unlock and 2 or 3
      local rank_b = b.is_equipped and 1 or b.is_unlock and 2 or 3
      if rank_a ~= rank_b then
        return rank_a < rank_b
      end
      if rank_a == 1 then
        return a.slot_idx < b.slot_idx
      end
      if rank_a == 2 and a.unlock_timestamp ~= b.unlock_timestamp then
        return a.unlock_timestamp > b.unlock_timestamp
      end
      return a.id < b.id
    end)
  end
  galaxy_group_cache[category_id] = groups
  return groups
end

function luca_edit_module:_update_orig_slots()
  self._orig_slots = {}
  self._orig_unlock_slot_num = CsPlanetTreeUtil.GetUnlockedLucaSlotNum() or 0
  local layout = list_to_table(CsPlanetTreeUtil.GetLucaSlotLayout()) or {}
  for i = 1, self:get_slot_num() do
    self._orig_slots[i] = layout[i] or 0
  end
end

function luca_edit_module:get_slot_num()
  return self.slot_num
end

function luca_edit_module:get_unlock_slot_num()
  return self._orig_unlock_slot_num
end

function luca_edit_module:is_slot_unlocked(index)
  return index <= self._orig_unlock_slot_num
end

function luca_edit_module:get_orig_slot(index)
  return self._orig_slots[index] or 0
end

function luca_edit_module:is_orig_equipped(luca_id)
  if luca_id == nil or luca_id == 0 then
    return false
  end
  for i = 1, self:get_slot_num() do
    if self._orig_slots[i] == luca_id then
      return true
    end
  end
  return false
end

function luca_edit_module:get_editing_slot(index)
  return self._editing_slots[index] or 0
end

function luca_edit_module:set_editing_slot(index, luca_id)
  if index == nil or index < 1 or index > self:get_slot_num() then
    return
  end
  self._editing_slots[index] = luca_id or 0
end

function luca_edit_module:find_editing_slot_by_luca(luca_id)
  if luca_id == nil or luca_id == 0 then
    return nil
  end
  for i = 1, self:get_slot_num() do
    if self._editing_slots[i] == luca_id then
      return i
    end
  end
  return nil
end

function luca_edit_module:get_editing_conflict_slot(luca_id)
  if luca_id == nil or luca_id == 0 or self:is_editing_equipped(luca_id) then
    return nil
  end
  return self:find_editing_slot_by_effect(self:get_luca_effect_id(luca_id), luca_id)
end

function luca_edit_module:find_editing_slot_by_effect(effect_id, exclude_luca_id)
  if effect_id == nil or effect_id == 0 then
    return nil
  end
  for i = 1, self:get_slot_num() do
    local slot_luca_id = self._editing_slots[i]
    if slot_luca_id ~= 0 and slot_luca_id ~= exclude_luca_id and self:get_luca_effect_id(slot_luca_id) == effect_id then
      return i
    end
  end
  return nil
end

function luca_edit_module:is_editing_equipped(luca_id)
  return self:find_editing_slot_by_luca(luca_id) ~= nil
end

function luca_edit_module:get_editing_equipped_count()
  local count = 0
  for i = 1, self:get_slot_num() do
    if self._editing_slots[i] ~= 0 then
      count = count + 1
    end
  end
  return count
end

function luca_edit_module:get_editing_equipped_count_in_category(category_id)
  if category_id == nil or category_id == 0 then
    return 0
  end
  local count = 0
  for i = 1, self:get_slot_num() do
    local luca_id = self._editing_slots[i]
    if luca_id ~= 0 and self:get_luca_category_id(luca_id) == category_id then
      count = count + 1
    end
  end
  return count
end

function luca_edit_module:get_editing_empty_slot()
  for i = 1, self:get_unlock_slot_num() do
    if self._editing_slots[i] == 0 then
      return i
    end
  end
  return nil
end

function luca_edit_module:get_editing_slot_array()
  local arr = {}
  for i = 1, self:get_slot_num() do
    arr[i] = self._editing_slots[i]
  end
  return arr
end

function luca_edit_module:is_editing_dirty()
  local orig_set = {}
  local orig_count = 0
  for i = 1, self:get_slot_num() do
    local luca_id = self._orig_slots[i]
    if luca_id ~= 0 then
      orig_set[luca_id] = true
      orig_count = orig_count + 1
    end
  end
  local editing_count = 0
  for i = 1, self:get_slot_num() do
    local luca_id = self._editing_slots[i]
    if luca_id ~= 0 then
      if not orig_set[luca_id] then
        return true
      end
      editing_count = editing_count + 1
    end
  end
  return editing_count ~= orig_count
end

return luca_edit_module
