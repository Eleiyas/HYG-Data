local M = G.Class("ToolBarTip", G.PlayerControlInputElementBase)
local base = G.PlayerControlInputElementBase
local tick_time = 0.2

function M:init()
  base.init(self)
  self._new_tool_item_ids = {}
  self.tick_timer = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_tool_wheel_open = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateToolRing)
  self.binder:ClearAnimationCallback()
  UIUtil.set_active(self._obj_new_tool, false)
  self._obj_red_dot.transform:SetLocalScale(1, 1, 1)
  self.tick_timer = 0
  if not is_null(self.game_obj) then
    self._show_tool_bar_btn = self:_can_show_tool_bar_btn()
    UIUtil.set_active(self.game_obj, self._show_tool_bar_btn)
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.open_tool_wheel, pack(self, self.on_open_tool_wheel))
  self:add_evt_listener(EventID.LuaCutPlayerEquipTool, pack(self, self.refresh))
  self:add_evt_listener(EventID.LuaShowNewToolTip, pack(self, self._show_new_tool_tip))
  self:add_evt_listener(EventID.OnUpdatePlayTool, pack(self, self.refresh))
  self:add_evt_listener(EventID.LuaOpenStateNotify, function()
    if not self._is_tool_wheel_open then
      self._is_tool_wheel_open = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateToolRing)
      self:refresh()
    end
  end)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:update(deltaTime)
  if self.is_active then
    if is_null(self.game_obj) then
      return
    end
    self.tick_timer = self.tick_timer + deltaTime
    if self.tick_timer > tick_time then
      self.tick_timer = 0
      self._show_tool_bar_btn = self:_can_show_tool_bar_btn()
      UIUtil.set_active(self.game_obj, self._show_tool_bar_btn)
    end
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_callback(UIUtil.find_button_ex(self.game_obj), pack(self, self._on_tool_btn_click))
end

function M:_on_tool_btn_click()
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.open_tool_wheel_panel, "OpenToolWheelPanel", {
    info = "on_tool_btn_click"
  })
  if not CsQuickFarmingModuleUtil.LuaInQuickFarmMode then
    lua_event_module:send_event(lua_event_module.event_type.show_tool_wheel_panel)
  else
    lua_event_module:send_event(lua_event_module.event_type.show_quick_farming_tool_wheel_panel)
  end
end

function M:_can_show_tool_bar_btn()
  if not self._is_tool_wheel_open then
    return false
  end
  local ui_cfg = player_controller.ui_config
  if ui_cfg ~= nil and ui_cfg.tool_wheel == false then
    return false
  end
  return CsInteractionUtil.CanLocalPlayerShowButton()
end

function M:inner_refresh()
  if is_null(self.game_obj) or is_null(self._icon) then
    return
  end
  self:show()
  self._show_tool_bar_btn = self:_can_show_tool_bar_btn()
  UIUtil.set_active(self.game_obj, self._show_tool_bar_btn)
  local equip_tool = player_module:get_cur_equip_item()
  local color_a = 1
  local hand_config_id = 0
  local player_guid = EntityUtil.get_player_entity_guid()
  if EntityUtil.is_valid(player_guid) then
    hand_config_id = EntityUtil.get_avatar_hand_tool_id(player_guid)
  end
  if hand_config_id == 0 then
    UIUtil.set_image(self._icon, "UISprite/Load/Common/system_10", self:get_load_proxy())
  elseif not is_null(equip_tool) then
    if item_module:is_tool(equip_tool.ConFigID) then
      item_module:set_item_icon(self._icon, nil, equip_tool.cfg, nil, self:get_load_proxy())
    else
      UIUtil.set_image(self._icon, "UISprite/Load/Common/Icon_ToolWheel_Tab_Icon", self:get_load_proxy())
    end
  elseif item_module:is_tool(hand_config_id) then
    item_module:set_item_icon(self._icon, hand_config_id, nil, nil, self:get_load_proxy())
  else
    UIUtil.set_image(self._icon, "UISprite/Load/Common/Icon_ToolWheel_Tab_Icon", self:get_load_proxy())
  end
  self._icon:SetColorA(color_a)
  self:refresh_tool_new_dot()
end

function M:refresh_tool_new_dot()
  if is_null(self._img_tool) or is_null(self._obj_red_dot) then
    return
  end
  table.clear(self._new_tool_item_ids)
  local all_tools = player_module:get_all_tool()
  for _, data in ipairs(all_tools) do
    local item_id = data.ConfigId
    if item_id ~= 0 then
      local is_new = not red_point_module:is_recorded_with_id(red_point_module.red_point_type.new_tool, item_id)
      if is_new then
        item_module:set_item_icon(self._img_tool, item_id, nil, nil, self:get_load_proxy())
        table.insert(self._new_tool_item_ids, item_id)
      end
    end
  end
  UIUtil.set_active(self._obj_red_dot, #self._new_tool_item_ids > 0)
end

function M:_show_new_tool_tip()
  if is_null(self._obj_new_tool) or is_null(self._obj_red_dot) or is_null(self.binder) then
    return
  end
  UIUtil.set_active(self._obj_new_tool, true)
  self._obj_red_dot.transform:SetLocalScale(0, 0, 0)
  self.binder:PlayAnimation("ToolNewBubbleAnim", function()
    if is_null(self._obj_red_dot) then
      return
    end
    self._obj_red_dot.transform:SetLocalScale(1, 1, 1)
  end)
end

function M:on_open_tool_wheel()
  if is_null(self._obj_new_tool) then
    return
  end
  UIUtil.set_active(self._obj_new_tool, false)
end

function M:set_statues(state)
  if not (state ~= nil and self.is_active) or not self._show_tool_bar_btn then
    return
  end
  if state == PlayerControlButtonState.Disabled then
    self:disable()
  elseif state == PlayerControlButtonState.Enabled then
    self:show()
  elseif state == PlayerControlButtonState.Hidden then
    self:hide()
  end
end

return M
