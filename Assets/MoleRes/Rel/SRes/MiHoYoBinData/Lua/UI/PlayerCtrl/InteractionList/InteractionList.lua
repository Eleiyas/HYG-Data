local M = G.Class("InteractionList", G.PlayerControlInputElementBase)
local base = G.PlayerControlInputElementBase
local long_pick_item_cls = "UI/PlayerCtrl/InteractionList/LongPickItem"
local interaction_item_cls = "UI/PlayerCtrl/InteractionList/InteractionItem"
local use_prop_cls = "UI/PlayerCtrl/InteractionList/UsePropItem"
local delay_show_tip_after_move = 0.2
local important_interaction_types = {
  [InteractShowType.NpcTalk] = true,
  [InteractShowType.GetInTo] = true,
  [InteractShowType.ToolTable] = true,
  [InteractShowType.Leave] = true,
  [InteractShowType.TvBox] = true,
  [InteractShowType.Cook] = true,
  [InteractShowType.MakeCoffee] = true,
  [InteractShowType.OpenWarehouse] = true,
  [InteractShowType.UseFlyTool] = true
}

function M:init()
  base.init(self)
  self.interactions = {}
  self.long_pick_up = nil
  self.select_data = nil
  self.select_index = 0
  self._available_index = 0
  self._player_move_delay = 0
  self._is_long_pick_sink_pending = false
  self._interaction_list_state = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self.long_pick_up = self:add_panel(long_pick_item_cls, self._btn_pick_up_obj)
  if self._use_prop_tip_obj then
    self.use_prop_tip = self:add_panel(use_prop_cls, self._use_prop_tip_obj)
    self.use_prop_tip:set_active(true)
  end
  UIUtil.set_active(self._btn_main_interact, false)
end

function M:on_enable()
  base.on_enable(self)
  self.select_data = nil
  UIUtil.set_active(self._content_trans, true)
end

function M:on_disable()
  base.on_disable(self)
  self._locked_item = nil
  click_and_long_press_flow:abort()
  player_controller_module:set_selected_interaction(nil, nil)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.interaction_list_up_down, function(val)
    self:_down_and_up(val)
  end)
  self:add_lua_listener(lua_event_module.event_type.interaction_list_select_next, function()
    self:_select_next_interaction_item()
  end)
  self:add_lua_listener(lua_event_module.event_type.interaction_list_refresh, function()
    self:refresh()
  end)
  self:add_lua_listener(lua_event_module.event_type.press_interaction, function()
    self:_press_interaction()
  end)
  self:add_evt_listener(EventID.LuaSetLoadingState, function(is_loading)
    if is_loading then
      UIUtil.set_active(self._content_trans, false)
    else
      UIUtil.set_active(self._content_trans, true)
    end
  end)
  self:add_evt_listener(EventID.SpringFestivalLuckBagHoldingChanged, function()
    self:refresh()
  end)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  self:_tick_move_delay(deltaTime)
  self:_tick_click_and_long_press_pressing()
  self:_hide_items_when_move()
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
end

function M:_hide_when_move(deltaTime)
  if player_controller:is_player_moving() then
    self:_set_obj_active(self._content_trans, false)
    self._player_move_delay = delay_show_tip_after_move
  else
    self._player_move_delay = self._player_move_delay - deltaTime
    if self._player_move_delay > 0 then
      return
    end
    self:_set_obj_active(self._content_trans, true)
  end
end

function M:_hide_items_when_move()
  if self._locked_item ~= nil or click_and_long_press_flow:is_active() then
    return
  end
  if player_controller:is_player_moving() and not self._interaction_list_state then
    self:_items_to_move_state()
  elseif self._player_move_delay <= 0 and self._interaction_list_state then
    self:_items_to_stand_state()
  end
end

function M:_items_to_move_state()
  if is_null(self.game_obj) then
    return
  end
  self._interaction_list_state = true
  if not self:_any_available_items() then
    return
  end
  local important_item_idx_list = {}
  local important_items = {}
  for i = 1, self._available_index do
    local item = self.interactions[i]
    if not self:_is_important_interaction(item:get_data()) then
      item:set_active(false)
    else
      table.insert(important_item_idx_list, i)
      important_items[i] = item
    end
  end
  if 1 < self._available_index and #important_item_idx_list == 1 then
    local item_index = important_item_idx_list[1]
    local item = important_items[item_index]
    item.more_than_one = false
    self:_select_interaction_item(item_index)
  elseif 1 < self._available_index and 1 < #important_item_idx_list and important_items[self.select_index] == nil then
    local item_index = important_item_idx_list[1]
    self:_select_interaction_item(item_index)
  end
  if self.use_prop_tip and not is_null(self.use_prop_tip.game_obj) then
    self.use_prop_tip:refresh()
  end
end

function M:_items_to_stand_state()
  if is_null(self.game_obj) then
    return
  end
  self._interaction_list_state = false
  if not self:_any_available_items() then
    return
  end
  local important_item_idx_list = {}
  local important_items = {}
  for i = 1, self._available_index do
    local item = self.interactions[i]
    if not self:_is_important_interaction(item:get_data()) then
      item:set_active(true)
      if i ~= self.select_index then
        if item:is_locked() then
          item:locked()
        else
          item:default()
        end
      end
    else
      table.insert(important_item_idx_list, i)
      important_items[i] = item
    end
  end
  if 1 < self._available_index and #important_item_idx_list == 1 then
    local item_index = important_item_idx_list[1]
    local item = important_items[item_index]
    item.more_than_one = true
    if self.select_index == item_index then
      self:_select_interaction_item(item_index)
    elseif item:is_locked() then
      item:locked()
    else
      item:default()
    end
  end
  if self.use_prop_tip and not is_null(self.use_prop_tip.game_obj) then
    self.use_prop_tip:refresh()
  end
end

function M:_any_available_items()
  return self._available_index > 0 and self._available_index <= #self.interactions
end

function M:_tick_move_delay(deltaTime)
  if player_controller:is_player_moving() then
    self._player_move_delay = delay_show_tip_after_move
  elseif self._player_move_delay > 0 then
    self._player_move_delay = self._player_move_delay - deltaTime
  end
end

function M:_select_interaction_item(item_index)
  if item_index <= 0 or item_index > #self.interactions then
    return
  end
  self.select_index = item_index
  self.select_data = self.interactions[item_index]:select()
  player_controller_module:set_selected_interaction(self.select_data, self.interactions[item_index])
end

function M:_set_obj_active(game_obj, active)
  if is_null(game_obj) == false and game_obj.activeInHierarchy ~= active then
    UIUtil.set_active(game_obj, active)
  end
end

function M:_press_interaction()
  local interaction_item = self.interactions[self.select_index]
  local interaction_data = interaction_item and interaction_item:get_data() or nil
  if interaction_item == nil then
    return
  end
  if interaction_data and interaction_data.is_click_and_long_press then
    return
  end
  interaction_item:press_with_audio()
end

function M:_hide_other_items_during_press(locked_item)
  if locked_item == nil then
    return
  end
  for _, item in ipairs(self.interactions) do
    if item and item ~= locked_item and item.is_active then
      item:set_active(false)
    end
  end
end

function M:_tick_click_and_long_press_pressing()
  if click_and_long_press_flow:is_active() then
    local item = click_and_long_press_flow:get_item()
    if item ~= nil and self._locked_item ~= item then
      self._locked_item = item
      self:_hide_other_items_during_press(item)
    end
    return
  end
  if self._locked_item == nil then
    return
  end
  self._locked_item = nil
  for i = 1, self._available_index do
    local item = self.interactions[i]
    if item and not item.is_active then
      item:set_active(true)
    end
  end
  self._interaction_list_state = false
  self:_hide_items_when_move()
  self:refresh()
end

function M:_down_and_up(value)
  if not value then
    return
  end
  if InputManagerIns:is_touch() then
    return
  end
  local last_index = self.select_index
  if value < 0 then
    for i = self.select_index + 1, #self.interactions do
      if self.interactions[i] and self.interactions[i].is_active then
        self:_select_interaction_item(i)
        break
      end
    end
  elseif 0 < value then
    for i = self.select_index - 1, 1, -1 do
      if self.interactions[i] and self.interactions[i].is_active then
        self:_select_interaction_item(i)
        break
      end
    end
  end
  if last_index ~= self.select_index then
    self.interactions[last_index]:default()
  end
  lua_event_module:send_event(lua_event_module.event_type.update_name_hint_arrow)
end

function M:_select_next_interaction_item()
  if InputManagerIns:is_touch() then
    return
  end
  local count = self._available_index
  if count <= 0 then
    return
  end
  local last_index = self.select_index
  for offset = 1, count do
    local index = (last_index + offset - 1) % count + 1
    local item = self.interactions[index]
    if item and item.is_active then
      if index ~= last_index then
        self:_select_interaction_item(index)
      end
      break
    end
  end
  if last_index ~= self.select_index and self.interactions[last_index] then
    self.interactions[last_index]:default()
  end
  lua_event_module:send_event(lua_event_module.event_type.update_name_hint_arrow)
end

function M:inner_refresh()
  if is_null(self.game_obj) or is_null(self._content_trans) then
    return
  end
  if click_and_long_press_flow:is_active() then
    return
  end
  local all_interaction = player_controller_module:get_interaction_data()
  local index = 0
  local new_item = false
  click_and_long_press_flow:abort()
  self._locked_item = nil
  self.select_index = 0
  player_controller_module:set_selected_interaction(nil, nil)
  local active_count = 0
  if all_interaction then
    local sort_interaction = {}
    for i, interact in ipairs(all_interaction) do
      if interact and (interact.ui_style == player_controller_module.special_ui_style.gelian or interact.ui_style == player_controller_module.special_ui_style.gallery_exchange) then
        table.insert(sort_interaction, 1, interact)
      else
        table.insert(sort_interaction, interact)
      end
    end
    local more_than_one = 1 < #sort_interaction
    for i, interact in ipairs(sort_interaction) do
      if interact then
        if i > #self.interactions then
          local obj = UIUtil.load_prefab_set_parent(self._btn_main_interact, self._content_trans)
          local item = self:add_panel(interaction_item_cls, obj)
          item:set_active(false)
          table.insert(self.interactions, item)
          new_item = true
        end
        local interaction_item = self.interactions[i]
        if self:_should_not_hide(interact) then
          interaction_item:set_active(true)
          active_count = active_count + 1
        end
        interaction_item:refresh(interact, more_than_one)
        index = index + 1
      end
    end
    self._available_index = index
    if self.select_index == 0 then
      for i, interact in ipairs(sort_interaction) do
        self.select_index = i
        break
      end
    end
    if self.select_index ~= 0 then
      self:_select_interaction_item(self.select_index)
    else
      player_controller_module:set_selected_interaction(nil, nil)
    end
    player_controller_module:set_select_index(self.select_index)
  end
  if new_item and self.use_prop_tip and not is_null(self.use_prop_tip.game_obj) then
    self.use_prop_tip:set_last_index()
  end
  if new_item then
    self._is_long_pick_sink_pending = true
  end
  local long_pick_data = player_controller_module:get_long_pick_data()
  if long_pick_data then
    self.long_pick_up:set_active(true)
    self.long_pick_up:refresh(long_pick_data)
    if self._is_long_pick_sink_pending then
      self._is_long_pick_sink_pending = false
      self.long_pick_up:set_last_index()
      if self.use_prop_tip and not is_null(self.use_prop_tip.game_obj) then
        self.use_prop_tip:set_last_index()
      end
    end
  else
    self.long_pick_up:set_active(false)
  end
  local locked_item = self._locked_item or click_and_long_press_flow:get_item()
  for i = index + 1, #self.interactions do
    local item = self.interactions[i]
    if item and item ~= locked_item then
      item:set_active(false)
    end
  end
  if 0 < active_count then
    for i, item in pairs(self.interactions) do
      if item.is_active then
        if active_count == 1 then
          item.more_than_one = false
        end
        self:_select_interaction_item(i)
        break
      end
    end
  end
  if self.use_prop_tip and not is_null(self.use_prop_tip.game_obj) then
    self.use_prop_tip:refresh()
  end
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
end

function M:exit_anim_call_back()
  base.exit_anim_call_back(self)
end

function M:_should_not_hide(interact)
  local action_type = interact.action_type
  if player_controller:is_player_moving() then
    return important_interaction_types[action_type] or false
  else
    if self._player_move_delay > 0 then
      return important_interaction_types[action_type] or false
    end
    return true
  end
end

function M:_is_important_interaction(interact)
  local action_type = interact.action_type
  return important_interaction_types[action_type] or false
end

function M:has_any_active_item()
  for i, item in ipairs(self.interactions) do
    if item and item.is_active then
      return true
    end
  end
  return false
end

function M:is_exist_multiple_interact_options()
  local active_count = 0
  for i, item in ipairs(self.interactions) do
    if item and item.is_active and active_count < 2 then
      active_count = active_count + 1
    end
  end
  return 1 < active_count
end

return M
