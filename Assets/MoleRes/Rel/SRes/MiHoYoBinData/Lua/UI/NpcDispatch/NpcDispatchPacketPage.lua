local M = G.Class("NpcDispatchPacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow
local dispatch_item_cls_name = "UI/NpcDispatch/NpcDispatchPacketItem"
local slot_type_enum = {food = 1, material = 2}

local function _get_dispatch_staff_cfg(slot_type)
  if not slot_type then
    return nil
  end
  local cfg_id = slot_type == slot_type_enum.food and 2 or 1
  return ExcelDataUtil.get_value(typeof(BDispatchStaffCfg), cfg_id)
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Dispatch/DispatchPacketPage"
  self.config.type = EUIType.Page
  self.bag_panel_cls_name = "UI/PacketView/NpcDispatchBagPanel"
  self.bag_show_type = back_bag_module.bag_show_type.npc_dispatch
  self.cur_item_select_type = back_bag_module.packet_item_select_type.num_one_selected
  self.bag_tog_hide_type = {
    2,
    3,
    7,
    9,
    10
  }
  self._food_data = {}
  self._extra_material_data = {}
  self._items = {}
  self._food_item_trans = {}
  self._extra_item_trans = {}
  self._last_selected_item = nil
  self._cur_slot_type = nil
  self._special_interaction_id = 0
  self._dispatch_action_atl_cache = {}
  self._dispatch_action_atl_play_cd = 0
  self._dispatch_action_atl_play_interval_min = 5
  self._dispatch_action_atl_play_interval_max = 8
  self._dispatch_action_atl_last_guid = 0
  self._dispatch_action_atl_last_tag = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_init_data()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  UIUtil.set_active(self._btn_put_in, false)
  self._stack_num_panel:change_state(EUIState.Hide)
  self._dispatch_action_atl_play_cd = 0
end

function M:on_disable()
  self:_stop_dispatch_action_atl()
  base.on_disable(self)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  self:_update_dispatch_action_atl(deltaTime)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.WorldLockData.OnOccupiedNpcChangedForLua, pack(self, M._on_occupied_npc_changed))
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:on_before_close()
  base.on_before_close(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close))
  self:bind_callback(self._btn_put_in, pack(self, M._on_btn_put_in))
  self:bind_callback(self._btn_info, pack(self, M._on_btn_info))
  self:bind_callback(self._btn_travel, pack(self, M._on_btn_travel))
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_on_btn_close()
  self:_close_page(0)
end

function M:_on_occupied_npc_changed(npc_config_id)
  if self._is_close then
    return
  end
  local is_get, entity = CsGameplayUtilitiesUtil.TryGetPerformTrigger()
  if not is_get or is_null(entity) or entity.ConfigId ~= npc_config_id then
    return
  end
  self:_close_page(0)
end

function M:_close_page(result)
  if self._is_close then
    return
  end
  self._is_close = true
  EventCenter.Broadcast(EventID.Performance.OnNpcDispatchPacketPageEnd, result)
  self:close_self()
end

function M:_on_btn_put_in()
  if not self:_has_selected_slot() then
    self:_show_no_selected_slot_tip()
    self:_ensure_selected_slot_if_not_full()
    return
  end
  local select_items = self:get_all_select_item_data()
  if not select_items or #select_items == 0 then
    return
  end
  local item_data = select_items[1]
  if self._cur_slot_type == slot_type_enum.food then
    self:_select_food_item(item_data)
    return
  end
  self:_finish_put_in(item_data, item_data.server_data.StackGuid, item_data.num)
end

function M:_select_food_item(item_data)
  local stack = item_data.server_data
  if is_null(stack) then
    return
  end
  if stack:IsSingle() or stack.Count <= 1 then
    self:_finish_put_in(item_data, stack.FirstGuid, 1)
    return
  end
  local locked_guids = {}
  local select_items = {}
  for _, guid in ipairs(list_to_table(stack.SourceGuids)) do
    if self:_get_item_remain_count(guid) > 0 then
      if next(select_items) == nil then
        select_items[guid] = 1
      end
    else
      locked_guids[guid] = true
    end
  end
  local selected_slot = self._last_selected_item
  local stack_guid = stack.StackGuid
  UIManagerInstance:open("UI/NpcDispatch/NpcDispatchOptionStackDialog", {
    stack_data = stack,
    locked_guids = locked_guids,
    select_items = select_items,
    item_select_type = back_bag_module.packet_item_select_type.one_selected,
    btn_ok_callback = function(selected_items)
      if self._is_close or self._last_selected_item ~= selected_slot then
        return
      end
      for guid, _ in pairs(selected_items or {}) do
        local selected_stack = self.common_bag_panel:get_item_by_guid(stack_guid)
        local current_stack = back_bag_module:get_stack_by_item_guid(guid)
        if not_null(selected_stack) and not_null(current_stack) and current_stack.StackGuid == stack_guid and self:_get_item_remain_count(guid) > 0 then
          item_data.server_data = selected_stack
          self:_finish_put_in(item_data, guid, 1)
        end
        break
      end
    end
  })
end

function M:_finish_put_in(item_data, item_guid, item_num)
  if not self:_put_in_selected_slot(item_guid, item_num) then
    return
  end
  local bag_type = self._cur_slot_type
  self:_select_empty_slot_after_put_in()
  self:clear_all_select_item_data()
  self:set_item_select_state(0)
  self:_refresh_bag_after_put_in(bag_type, item_data)
end

function M:_on_btn_info()
  common_ui_module:show_introduction_dialog(common_ui_module.introduction_dialog_type.npc_dispatch)
end

function M:_on_btn_travel()
  self:_close_page(1)
end

function M:_put_in_selected_slot(item_guid, item_num)
  if not self._last_selected_item then
    return false
  end
  self._last_selected_item:fill({guid = item_guid, num = item_num})
  self:refresh_btn_travel()
  return true
end

function M:_refresh_bag_after_put_in(bag_type, changed_item_data)
  local remain_count = self.common_bag_panel:get_stack_remain_count(changed_item_data.server_data)
  if 0 < remain_count then
    self.common_bag_panel:change_item_data(bag_type, changed_item_data.server_data)
  else
    self.common_bag_panel:del_item_data(bag_type, changed_item_data.server_data.StackGuid)
  end
  self.common_bag_panel:refresh_cur_show_data()
  self.common_bag_panel:refresh_bag()
  self.common_bag_panel:set_select_item_index(0)
end

function M:_init_data()
  self._food_item_trans = {
    [1] = self._trans_food_1,
    [2] = self._trans_food_2
  }
  self._extra_item_trans = {
    [1] = self._trans_supplies_1
  }
  table.clear(self._food_data)
  table.clear(self._extra_material_data)
  for i = 1, #self._food_item_trans do
    self._food_data[i] = {guid = 0, num = 0}
  end
  for i = 1, #self._extra_item_trans do
    self._extra_material_data[i] = {guid = 0, num = 0}
  end
end

function M:refresh()
  if not self._extra_data then
    self._special_interaction_id = 9
  else
    self._special_interaction_id = self._extra_data.special_interaction_id
  end
  self.common_bag_panel:set_special_interaction_id(self._special_interaction_id)
  self._dispatch_action_atl_play_cd = 0
  base.refresh(self)
  self:_ensure_selected_slot_if_not_full()
end

function M:_get_random_dispatch_action_atl_tag()
  if not self._special_interaction_id or self._special_interaction_id == 0 then
    return 0
  end
  local cached = self._dispatch_action_atl_cache[self._special_interaction_id]
  if cached == nil then
    cached = {}
    local cfg_table = ExcelDataUtil.get_table(typeof(BDispatchActionCfg))
    for _, cfg in pairs(cfg_table) do
      if cfg.spinteractionid == self._special_interaction_id and string.is_valid(cfg.atltag) then
        table.insert(cached, string.lower(cfg.atltag))
      end
    end
    self._dispatch_action_atl_cache[self._special_interaction_id] = cached
  end
  if #cached <= 0 then
    return 0
  end
  return cached[math.random(1, #cached)]
end

function M:_stop_dispatch_action_atl()
  if self._dispatch_action_atl_last_guid and self._dispatch_action_atl_last_guid ~= 0 and self._dispatch_action_atl_last_tag and self._dispatch_action_atl_last_tag ~= 0 then
    EntityUtil.move_atl_block_with_tag(self._dispatch_action_atl_last_guid, self._dispatch_action_atl_last_tag, 2)
  end
  self._dispatch_action_atl_last_guid = 0
  self._dispatch_action_atl_last_tag = 0
  self._dispatch_action_atl_play_cd = 6
end

function M:_update_dispatch_action_atl(deltaTime)
  self._dispatch_action_atl_play_cd = (self._dispatch_action_atl_play_cd or 0) - deltaTime
  if self._dispatch_action_atl_play_cd > 0 then
    return
  end
  if self._dispatch_action_atl_last_tag and self._dispatch_action_atl_last_tag ~= 0 then
    self:_stop_dispatch_action_atl()
    return
  end
  self:_play_dispatch_action_atl()
end

function M:_play_dispatch_action_atl()
  local atl_tag = self:_get_random_dispatch_action_atl_tag()
  self:_play_performer_atl(atl_tag)
end

function M:_play_idle_atl()
  local atl_tag = ATLTagTags.Tags.atlstate_avatar_default_idle
  self:_play_performer_atl(atl_tag)
end

function M:_play_performer_atl(atl_tag)
  if atl_tag == 0 then
    return
  end
  local is_get, entity = CsGameplayUtilitiesUtil.TryGetPerformTrigger()
  if not is_get or is_null(entity) then
    return
  end
  local guid = entity.Guid
  if guid == 0 then
    return
  end
  EntityUtil.play_atl_with_tag(guid, ATLTagTags.Tags[atl_tag])
  self._dispatch_action_atl_last_guid = guid
  self._dispatch_action_atl_last_tag = ATLTagTags.Tags[atl_tag]
  self._dispatch_action_atl_play_cd = math.random(self._dispatch_action_atl_play_interval_min or 5, self._dispatch_action_atl_play_interval_max or 8)
end

function M:refresh_data()
  base.refresh_data(self)
end

function M:get_lock_state(item)
  if base.get_lock_state(self, item) then
    return true
  end
  if not item_module:is_seed_bag(item.ConFigID, item.idCfg) then
    return true
  end
  return false
end

function M:refresh_ui()
  self:set_extra_data({
    show_mode = self.bag_show_type,
    bag_main_type = back_bag_module.bag_main_type.normal
  })
  base.refresh_ui(self)
  self._stack_num_panel:change_state(EUIState.Hide)
  self.common_bag_panel:set_dropdown_active(false)
  self:_refresh_dispatch_ui()
end

function M:_ensure_dispatch_ui()
  self:_ensure_food_item_ui()
  self:_ensure_extra_item_ui()
end

function M:_ensure_dispatch_item(item_idx, trans, extra_data)
  local item_cls = self._items[item_idx]
  if not item_cls then
    item_cls = self:add_panel(dispatch_item_cls_name, trans, extra_data)
    self._items[item_idx] = item_cls
    item_cls:refresh({guid = 0, num = 0})
  end
end

function M:_ensure_food_item_ui()
  for i, trans in ipairs(self._food_item_trans) do
    self:_ensure_dispatch_item(i, trans, {
      slot_id = i,
      slot_type = slot_type_enum.food
    })
  end
end

function M:_ensure_extra_item_ui()
  for i, trans in ipairs(self._extra_item_trans) do
    local item_idx = i + #self._food_item_trans
    self:_ensure_dispatch_item(item_idx, trans, {
      slot_id = i,
      slot_type = slot_type_enum.material
    })
  end
end

function M:refresh_selected_ui(select_item_data)
  base.refresh_selected_ui(self, select_item_data)
  if is_null(select_item_data) then
    self._stack_num_panel:change_state(EUIState.Hide)
  end
end

function M:refresh_detail_panel(select_item_data)
  if not is_null(select_item_data) then
    self.item_detail_panel:change_state(EUIState.Show)
    self.item_detail_panel:show(select_item_data.server_data)
    UIUtil.set_active(self._btn_put_in, true)
  else
    self.item_detail_panel:change_state(EUIState.Hide)
    UIUtil.set_active(self._btn_put_in, false)
  end
end

function M:refresh_option_panel(select_item_data)
end

function M:on_update_bag_item_selected_num(server_data)
  base.on_update_bag_item_selected_num(self, server_data)
  if is_null(server_data) then
    return
  end
  local selected_item_guid = self:get_cur_select_item_guid()
  if selected_item_guid <= 0 or selected_item_guid ~= server_data.StackGuid then
    self._stack_num_panel:change_state(EUIState.Hide)
    return
  end
  local cur_num = self:get_cur_select_item_num()
  if cur_num <= 0 then
    self._stack_num_panel:change_state(EUIState.Hide)
    return
  end
  local dispatch_staff_cfg = _get_dispatch_staff_cfg(self._cur_slot_type)
  if is_null(dispatch_staff_cfg) then
    return
  end
  local remain_num = self.common_bag_panel:get_stack_remain_count(server_data)
  local max_num = math.min(remain_num, dispatch_staff_cfg.dispatchstaffcount)
  self:_show_item_select_panel(server_data, max_num)
end

function M:_show_item_select_panel(item_data, max_num)
  if self._cur_slot_type == slot_type_enum.food then
    self._state_group_type:SetState(0)
    self._stack_num_panel:change_state(EUIState.Hide)
    self:refresh_cur_select_item_num(1)
  elseif self._cur_slot_type == slot_type_enum.material then
    self._state_group_type:SetState(1)
    self._stack_num_panel:change_state(EUIState.Show)
    self._stack_num_panel:show({
      cur_num = max_num,
      max_num = max_num,
      server_data = item_data,
      price = 0,
      num_change_callback = function(new_num)
        self:refresh_cur_select_item_num(new_num)
      end
    })
  end
end

function M:select_item(item_cls)
  if self._last_selected_item then
    self._last_selected_item:un_select()
  end
  if item_cls then
    local old_slot_type = self._cur_slot_type
    local extra_data = item_cls:get_extra_data()
    local new_slot_type = extra_data and extra_data.slot_type or slot_type_enum.food
    self._cur_slot_type = new_slot_type
    self._last_selected_item = item_cls
    item_cls:select()
    if old_slot_type ~= new_slot_type then
      local tog_cls = self.common_bag_panel.all_togs[new_slot_type]
      if not is_null(tog_cls) then
        tog_cls:set_is_on(true)
      else
        Logger.LogWarning(string.format("DispatchBag select_item: all_togs[%s] not ready", tostring(new_slot_type)))
      end
    end
  end
end

function M:refresh_btn_travel()
  local prepared = CsNPCPersonaGameModuleUtil.IsDispatchPrepared(self._special_interaction_id)
  self._state_group_travel:SetState(prepared and 1 or 0)
  if not prepared then
    self:_set_travel_time_unprepared()
    return
  end
  local travel_time = CsNPCPersonaGameModuleUtil.GetDispatchTravelTime(self._special_interaction_id)
  self:_set_travel_time_text(travel_time)
end

function M:_set_travel_time_unprepared()
  UIUtil.set_text_by_id(self._txt_travel_time, "Npc_1013_Dispatch_Countdown_UIText1")
end

function M:_set_travel_time_text(travel_time)
  if travel_time < 60 then
    UIUtil.set_text_by_id(self._txt_travel_time, "Npc_1013_Dispatch_Countdown_UIText", travel_time)
    return
  end
  local hours = math.floor(travel_time / 60)
  local minutes = travel_time % 60
  if 0 < minutes then
    UIUtil.set_text_by_id(self._txt_travel_time, "Npc_1013_Dispatch_Countdown_UIText2", hours, minutes)
    return
  end
  UIUtil.set_text_by_id(self._txt_travel_time, "Npc_1013_Dispatch_Countdown_UIText3", hours)
end

function M:refresh_by_item_type()
end

function M:_refresh_food_items()
  local food_guids, food_counts = CsNPCPersonaGameModuleUtil.GetDispatchFoodMaterialData(self._special_interaction_id)
  food_guids = list_to_table(food_guids)
  food_counts = list_to_table(food_counts)
  for i = 1, #self._food_item_trans do
    local item_cls = self._items[i]
    if item_cls then
      item_cls:refresh({
        guid = food_guids[i] or 0,
        num = food_counts[i] or 0
      })
    end
  end
end

function M:_refresh_extra_items()
  local extra_guids, extra_counts = CsNPCPersonaGameModuleUtil.GetDispatchExtraMaterialData(self._special_interaction_id)
  extra_guids = list_to_table(extra_guids)
  extra_counts = list_to_table(extra_counts)
  for i = 1, #self._extra_item_trans do
    local item_idx = i + #self._food_item_trans
    local item_cls = self._items[item_idx]
    if item_cls then
      item_cls:refresh({
        guid = extra_guids[i] or 0,
        num = extra_counts[i] or 0
      })
    end
  end
end

function M:_refresh_dispatch_ui()
  self:_ensure_dispatch_ui()
  self:refresh_btn_travel()
  self:_refresh_food_items()
  self:_refresh_extra_items()
end

function M:_get_item_remain_count(guid)
  return CsNPCPersonaGameModuleUtil.GetItemRemainNumByGuid(self._special_interaction_id, guid)
end

function M:get_special_interaction_id()
  return self._special_interaction_id
end

function M:on_bag_item_change(item)
  local bag_type = self._cur_slot_type
  self.common_bag_panel:change_item_data(bag_type, item)
  self.common_bag_panel:refresh_cur_show_data()
  self.common_bag_panel:refresh_bag()
  self.common_bag_panel:set_select_item_index(0)
end

function M:on_bag_item_add(item)
  local bag_type = self._cur_slot_type
  local add_items = {item}
  add_items = self.common_bag_panel:replace_item_data(add_items)
  if 0 < #add_items then
    self.common_bag_panel:add_item_data(bag_type, add_items[1])
  end
  self.common_bag_panel:refresh_cur_show_data()
  self.common_bag_panel:refresh_bag()
  self.common_bag_panel:set_select_item_index(0)
end

function M:_get_total_slot_count()
  return #self._food_item_trans + #self._extra_item_trans
end

function M:_has_selected_slot()
  return self._last_selected_item and self._last_selected_item:is_selected() or false
end

function M:_show_no_selected_slot_tip()
  UIUtil.show_tips_by_text_id("Npc_1013_Dispatch_Tips1")
end

function M:_clear_selected_slot()
  if self._last_selected_item then
    self._last_selected_item:un_select()
  end
  self._last_selected_item = nil
  self._cur_slot_type = nil
end

function M:_find_first_empty_slot(exclude_item)
  local total_count = self:_get_total_slot_count()
  for i = 1, total_count do
    local item_cls = self._items[i]
    if item_cls and item_cls ~= exclude_item and item_cls:is_empty() then
      return item_cls
    end
  end
  return nil
end

function M:_ensure_selected_slot_if_not_full()
  if self:_has_selected_slot() then
    return true
  end
  local empty_item = self:_find_first_empty_slot(nil)
  if empty_item then
    self:select_item(empty_item)
    return true
  end
  self:_clear_selected_slot()
  return false
end

function M:_select_empty_slot_after_put_in()
  local exclude_item = self._last_selected_item
  local empty_item = self:_find_first_empty_slot(exclude_item)
  if empty_item then
    self:select_item(empty_item)
    return
  end
  self:_clear_selected_slot()
end

return M
