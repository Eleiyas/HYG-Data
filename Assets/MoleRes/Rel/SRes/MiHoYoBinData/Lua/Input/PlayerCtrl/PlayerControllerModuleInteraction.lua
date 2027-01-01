player_controller_module = player_controller_module or {}
player_controller_module.special_ui_style = {
  normal = 1,
  gelian = 2,
  player_card = 4,
  starsea_islet_ticket = 5,
  gallery_exchange = 6,
  luck_bag_exchange = 7,
  luck_bag_exchange_tip = 8
}
player_controller_module.souvenir_slot_state = {
  locked = 0,
  available = 1,
  purchased = 2,
  locked_but_visible = 3
}
local special_add_interaction_handler_names, special_remove_interaction_handler_configs

local function remove_list_interaction(player_controller_module_instance, handler_config, remove_data)
  local is_removed = player_controller_module_instance:_remove_interaction_list_item(player_controller_module_instance[handler_config.data_field_name], remove_data.numArg)
  player_controller:refresh_ui()
  return is_removed
end

local function remove_counted_interaction(player_controller_module_instance, handler_config, remove_data)
  local is_removed, data_count
  data_count, is_removed = player_controller_module_instance:_remove_counted_interaction_item(player_controller_module_instance[handler_config.data_field_name], player_controller_module_instance[handler_config.count_field_name], remove_data.numArg)
  player_controller_module_instance[handler_config.count_field_name] = data_count
  return is_removed
end

function player_controller_module:_try_handle_special_add_interaction(add_data)
  if special_add_interaction_handler_names == nil then
    special_add_interaction_handler_names = {
      [InteractShowType.ExitHoldingHand] = "_handle_lua_add_exit_holding_hand_data",
      [InteractShowType.UseFlyTool] = "_handle_lua_add_special_tool_data",
      [InteractShowType.EditFurniture] = "_handle_lua_add_long_press_prop_data",
      [InteractShowType.FriendStarButton] = "_handle_lua_add_star_friend_data",
      [InteractShowType.LanternWish] = "_handle_lua_add_lantern_data",
      [InteractShowType.SecretSanta] = "_handle_lua_add_secret_santa_data"
    }
  end
  local handler_name = special_add_interaction_handler_names[add_data.interactShowType]
  if handler_name == nil then
    return false
  end
  self[handler_name](self, add_data)
  return true
end

function player_controller_module:_try_handle_special_remove_interaction(remove_data)
  if special_remove_interaction_handler_configs == nil then
    special_remove_interaction_handler_configs = {
      [InteractShowType.ExitHoldingHand] = {
        remove_strategy = remove_list_interaction,
        data_field_name = "_exit_holding_hand_data",
        should_always_stop = true
      },
      [InteractShowType.UseFlyTool] = {
        remove_strategy = remove_list_interaction,
        data_field_name = "_special_tool_data",
        should_always_stop = true
      },
      [InteractShowType.EditFurniture] = {
        remove_strategy = remove_list_interaction,
        data_field_name = "_long_press_prop_data",
        should_always_stop = true
      },
      [InteractShowType.FriendStarButton] = {
        remove_strategy = remove_counted_interaction,
        data_field_name = "_star_friend_data",
        count_field_name = "_star_friend_data_count",
        should_always_stop = true
      },
      [InteractShowType.LanternWish] = {
        remove_strategy = remove_counted_interaction,
        data_field_name = "_lantern_data",
        count_field_name = "_lantern_data_count",
        should_always_stop = false
      }
    }
  end
  local handler_config = special_remove_interaction_handler_configs[remove_data.interactShowType]
  if handler_config == nil then
    return false
  end
  local is_removed = handler_config.remove_strategy(self, handler_config, remove_data)
  return handler_config.should_always_stop or is_removed == true
end

function player_controller_module:_try_handle_gameplay_interact_add(add_data)
  if not self:should_use_gameplay_interact_item(add_data.gameplayInteractCfgId) then
    return false
  end
  if self:_check_interact_type(add_data.interactShowType) == false then
    return true
  end
  self._gameplay_interact_data = self._gameplay_interact_data or {}
  local add_item = self:_create_base_interaction_item(add_data)
  self:_add_named_interaction_fields(add_item, add_data)
  self:_add_guid_interaction_fields(add_item, add_data)
  self:_add_pick_interaction_fields(add_item, add_data)
  add_item.lock_pass_through = add_data.shouldLockPassthrough
  add_item.ui_style = self:get_ui_style(add_data.interactShowType)
  add_item.entity = GameplayUtilities_Entities.GetEntity(add_data.targetGuid)
  add_item.sort_index = add_data.sortIndex == 0 and add_data.numArg or add_data.sortIndex
  self:remove_same_type_interaction(add_item.numArg)
  local candidates = self:_collect_gameplay_interact_data()
  table.insert(candidates, add_item)
  local overflow = self:_assign_gameplay_interact_slots(candidates)
  for i = 1, #overflow do
    self:_append_overflow_interaction(overflow[i])
  end
  if player_controller then
    player_controller:refresh_ui()
  end
  lua_event_module:send_event(lua_event_module.event_type.interaction_list_refresh)
  return true
end

function player_controller_module:_try_handle_gameplay_interact_remove(remove_data)
  local candidates = self:_collect_gameplay_interact_data()
  local removed = false
  for i = #candidates, 1, -1 do
    if candidates[i].numArg == remove_data.numArg then
      table.remove(candidates, i)
      removed = true
    end
  end
  if not removed then
    return false
  end
  local overflow = self:_assign_gameplay_interact_slots(candidates)
  for _, data in ipairs(overflow) do
    self:_append_overflow_interaction(data)
  end
  if player_controller then
    player_controller:refresh_ui()
  end
  lua_event_module:send_event(lua_event_module.event_type.interaction_list_refresh)
  return true
end

function player_controller_module:_handle_lua_add_interact_list(add_data)
  if is_null(add_data) or add_data.interactShowType == nil then
    return
  end
  if self:_try_handle_special_add_interaction(add_data) then
    return
  end
  if self:_try_handle_gameplay_interact_add(add_data) then
    return
  end
  if add_data.interactShowType == InteractShowType.StallBuy then
    lua_event_module:send_event(lua_event_module.event_type.on_sale_box_btn_show, add_data.targetGuid)
  end
  if self:_check_interact_type(add_data.interactShowType) == false then
    return
  end
  local add_item = self:_create_base_interaction_item(add_data)
  self:_add_named_interaction_fields(add_item, add_data)
  self:_add_guid_interaction_fields(add_item, add_data)
  self:_add_pick_interaction_fields(add_item, add_data)
  add_item.lock_pass_through = add_data.shouldLockPassthrough
  add_item.ui_style = self:get_ui_style(add_data.interactShowType)
  add_item.entity = GameplayUtilities_Entities.GetEntity(add_data.targetGuid)
  add_item.sort_index = add_data.sortIndex == 0 and add_data.numArg or add_data.sortIndex
  if add_data.interactShowType == InteractShowType.GalleryItem then
    self:_apply_gallery_souvenir_state(add_item)
    lua_event_module:send_event(lua_event_module.event_type.refresh_gallery_coin_panel)
  end
  if add_data.interactShowType == InteractShowType.PlayerCard then
    add_item.sort_index = math.mininteger
  end
  if add_item.is_long_pick then
    self:remove_same_type_interaction(add_data.numArg)
    table.insert(self._long_pick_data, add_item)
  else
    self:remove_same_type_interaction(add_data.numArg)
    table.insert(self._interact_data, add_item)
    table.sort(self._interact_data, function(a, b)
      return a.sort_index > b.sort_index
    end)
  end
  lua_event_module:send_event(lua_event_module.event_type.interaction_list_refresh)
  lua_event_module:send_event(lua_event_module.event_type.update_name_hint_arrow)
end

function player_controller_module:remove_same_type_interaction(numArg)
  for i = #self._interact_data, 1, -1 do
    if self._interact_data[i].numArg == numArg then
      table.remove(self._interact_data, i)
    end
  end
  for i = #self._long_pick_data, 1, -1 do
    if self._long_pick_data[i].numArg == numArg then
      table.remove(self._long_pick_data, i)
    end
  end
  self:_remove_gameplay_interact_by_num_arg(numArg)
end

function player_controller_module:_apply_gallery_souvenir_state(add_item)
  local slot_state = CsInteractionUtil.GetSouvenirSlotStateByGuid(add_item.guid)
  local token_id = CsInteractionUtil.GetSouvenirTokenIdByGuid(add_item.guid)
  local is_locked = slot_state ~= player_controller_module.souvenir_slot_state.available
  self:_handle_lua_add_gallery_interaction_data(is_locked and {} or {token_id})
  add_item.gallery_token_id = token_id
  add_item.is_gallery_souvenir_unavailable = is_locked
end

function player_controller_module:_on_souvenir_slot_refreshed()
  local gallery_item
  for _, data in ipairs(self._interact_data) do
    if data.action_type == InteractShowType.GalleryItem then
      gallery_item = data
      break
    end
  end
  if gallery_item == nil then
    return
  end
  self:_apply_gallery_souvenir_state(gallery_item)
  lua_event_module:send_event(lua_event_module.event_type.refresh_gallery_coin_panel)
  lua_event_module:send_event(lua_event_module.event_type.interaction_list_refresh)
end

function player_controller_module:get_ui_style(interact_show_type)
  if interact_show_type == InteractShowType.GeLianShopBuy then
    return self.special_ui_style.gelian
  elseif interact_show_type == InteractShowType.PlayerCard then
    return self.special_ui_style.player_card
  elseif interact_show_type == InteractShowType.StarseaIsletTicket then
    return self.special_ui_style.starsea_islet_ticket
  elseif interact_show_type == InteractShowType.GalleryItem then
    return self.special_ui_style.gallery_exchange
  elseif interact_show_type == InteractShowType.ExchangeLuckBag then
    return self.special_ui_style.luck_bag_exchange
  elseif interact_show_type == InteractShowType.ExchangeLuckBagTip then
    return self.special_ui_style.luck_bag_exchange_tip
  else
    return self.special_ui_style.normal
  end
end

function player_controller_module:_handle_lua_remove_interact_list(remove_data)
  if is_null(remove_data) or remove_data.interactShowType == nil then
    return
  end
  if self:_try_handle_special_remove_interaction(remove_data) then
    return
  end
  if self:_try_handle_gameplay_interact_remove(remove_data) then
    return
  end
  if remove_data.interactShowType == InteractShowType.StallBuy then
    lua_event_module:send_event(lua_event_module.event_type.on_sale_box_btn_hide, remove_data.targetGuid)
  end
  if remove_data.interactShowType == InteractShowType.GalleryItem then
    self:_handle_lua_remove_gallery_interaction_data()
    lua_event_module:send_event(lua_event_module.event_type.refresh_gallery_coin_panel)
  end
  if remove_data.interactShowType == InteractShowType.SecretSanta then
    self:_handle_lua_remove_secret_santa_data()
  end
  if self:_check_interact_type(remove_data.interactShowType) == false then
    return
  end
  self:_remove_interaction_list_item(self._long_pick_data, remove_data.numArg)
  self:_remove_interaction_list_item(self._interact_data, remove_data.numArg)
  table.sort(self._interact_data, function(a, b)
    return a.sort_index > b.sort_index
  end)
  lua_event_module:send_event(lua_event_module.event_type.interaction_list_refresh)
  lua_event_module:send_event(lua_event_module.event_type.update_name_hint_arrow)
end

function player_controller_module:_handle_lua_add_primary_key_option(add_data)
  if is_null(add_data) or add_data.interactShowType == nil then
    return
  end
  local add_item = self:_create_base_interaction_item(add_data)
  self:_add_named_interaction_fields(add_item, add_data)
  self:_add_guid_interaction_fields(add_item, add_data)
  self:_add_pick_interaction_fields(add_item, add_data)
  self:_replace_interaction_list_item(self._primary_key_data, add_item)
  table.sort(self._primary_key_data, function(a, b)
    return a.sort_index > b.sort_index
  end)
  player_controller:refresh_ui()
end

function player_controller_module:_handle_lua_remove_primary_key_option(remove_data)
  if is_null(remove_data) or remove_data.interactShowType == nil then
    return
  end
  if self:_remove_interaction_list_item(self._primary_key_data, remove_data.numArg) then
    player_controller:refresh_ui()
  end
end

function player_controller_module:get_primary_key_data()
  return self._primary_key_data[1]
end

function player_controller_module:_check_interact_type(show_type)
  if show_type ~= InteractShowType.PutBack then
    return true
  end
  return false
end

function player_controller_module:has_any_interaction_data()
  return #self._interact_data > 0 or 0 < #self._long_pick_data
end

function player_controller_module:get_pick_data()
  if #self._interact_data <= 0 then
    return nil
  end
  for _, data in ipairs(self._interact_data) do
    if data and data.is_pick then
      return data
    end
  end
  return nil
end

function player_controller_module:get_interaction_data()
  return self._interact_data
end

function player_controller_module:get_all_option_item_arrow_data()
  local option_data = {}
  if player_controller:is_ability_active() then
    for _, data in ipairs(self._interact_data) do
      if not data.is_pick then
        table.insert(option_data, data)
      end
    end
    return option_data
  end
  return {}
end

function player_controller_module:get_all_option_item_entity()
  if (self._interact_data == nil or #self._interact_data == 0) and (self._long_pick_data == nil or #self._long_pick_data == 0) then
    return {}
  end
  local option_data = {}
  if InputManagerIns:is_touch() then
    for _, data in ipairs(self._interact_data) do
      if data and not data.is_pick and is_null(data.entity) == false then
        table.insert(option_data, data.entity)
      end
    end
  elseif self.list_select_index ~= 0 then
    local data = self._interact_data[self.list_select_index]
    if data and not data.is_pick and is_null(data.entity) == false then
      table.insert(option_data, data.entity)
    end
  end
  local long_pick_data = self:get_long_pick_data()
  if long_pick_data and not_null(long_pick_data.entity) and not table.contains(option_data, long_pick_data.entity) then
    table.insert(option_data, long_pick_data.entity)
  end
  return option_data
end

function player_controller_module:set_select_index(index)
  self.list_select_index = index
end

function player_controller_module:set_selected_interaction(interaction_data, interaction_item)
  self._selected_interaction_data = interaction_data
  self._selected_interaction_item = interaction_item
end

function player_controller_module:set_selected_interaction_data(interaction_data)
  self:set_selected_interaction(interaction_data, nil)
end

function player_controller_module:get_selected_interaction_data()
  return self._selected_interaction_data
end

function player_controller_module:get_selected_interaction_item()
  return self._selected_interaction_item
end

function player_controller_module:get_long_pick_data()
  if #self._long_pick_data == 0 then
    return nil
  end
  return self._long_pick_data[1]
end

function player_controller_module:press_long_pick()
  local long_pick_data = self:get_long_pick_data()
  if long_pick_data and not long_pick_data.is_locked then
    CsUIUtil.OnOptionItemClick(long_pick_data.arg_type, long_pick_data.numArg)
  end
end

return player_controller_module
