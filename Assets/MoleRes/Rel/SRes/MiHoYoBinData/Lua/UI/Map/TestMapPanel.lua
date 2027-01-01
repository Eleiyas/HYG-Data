local M = G.Class("TestMapPanel", G.UIPanel)
local base = G.UIPanel
local MapUtil = require("UI/Map/MapUtil")
local map_icon_prefab_path = "UI/Map/MapIcon"
local map_icon_panel_class_name = "UI/Map/TestMapIconPanel"
local npc_locator_icon_prefab_path = "UI/Map/TestNpcLocatorIcon"
local npc_locator_icon_class_name = "UI/Map/NpcLocatorIconPanel"
local infra_locator_icon_prefab_path = "UI/Map/InfraLocatorIcon"
local infra_locator_icon_class_name = "UI/Map/InfraLocatorIconPanel"
local house_locator_icon_prefab_path = "UI/Map/HouseLocatorIcon"
local house_locator_icon_class_name = "UI/Map/HouseLocatorIconPanel"
local other_player_name_prefab_path = "UI/Map/OtherPlayerIconPanel"
local other_player_name_class_name = "UI/Map/OtherPlayerIconPanel"
local other_player_group_prefab_path = "UI/Map/OtherPlayerGroupPanel"
local other_player_group_class_name = "UI/Map/OtherPlayerGroupPanel"
local other_scene_player_prefab_path = "UI/Map/OtherScenePlayerPanel"
local other_scene_player_class_name = "UI/Map/OtherScenePlayerPanel"
local task_tracking_prefab_path = "UI/Map/TaskTrackIconPanel"
local task_tracking_group_class_name = "UI/Map/TaskTrackIconPanel"
local neighbor_panel_class_name = "UI/Map/MapNeighborPanel"

function M:on_create()
  base.on_create(self)
  self:_prepare_locator_icon_data()
  self:bind_callbacks()
  self._is_hide_close_listener = false
  self._handle_to_locator_panel = {}
  self._handle_to_locator_plan_to_remove = {}
  self._group_index_to_player_handle = {}
  self._group_index_to_group_panel = {}
  self._group_creating = {}
  self._next_group_index = 1
  self._guid_to_other_scene_panel = {}
  self._guid_to_other_scene_panel_creating = {}
  self._guid_to_other_scene_player_names = {}
  self._session_id = 0
  self._neighbor_panel = self:add_panel(neighbor_panel_class_name, self._trans_neighbor)
end

function M:on_enable()
  base.on_enable(self)
  self._session_id = self._session_id + 1
  if not self._enabled then
    EventCenter.Broadcast(EventID.OnMapPageOpened)
    self._enabled = true
  end
  self._slider_zoom.minValue = 0
  self._slider_zoom.maxValue = 1
  self._slider_zoom.value = 0
  self._target_zoom = 0
  self._zoom_sen = CsAssetConfigManagerUtil.MainMapConfig.ZoomSpeed
  self._zoom_att = CsAssetConfigManagerUtil.MainMapConfig.ZoomAtt
  self._pinch_zoom_sensitivity = CsAssetConfigManagerUtil.MainMapConfig.ZoomSpeedPinch
  self:_check_current_map_mode()
  self._map_bubble:Register()
  self._initial_yaw = CsAssetConfigManagerUtil.MainMapConfig.CamInitialYaw
  self._trans_compass_pointer.localRotation = Quaternion.Euler(0, 0, 0)
  if self._extra_data and self._extra_data.select_guid and 0 < self._extra_data.select_guid then
    self:set_icon_selected(self._extra_data.select_guid, true)
  elseif CsAssetConfigManagerUtil.MainMapConfig.LookAtPlayerOnOpen then
    CsMap3DManagerUtil.SelectPlayerMapIcon()
  end
  self:_update_other_player_in_other_scene()
  self._neighbor_panel:set_active(false)
end

function M:set_icon_selected(entity_guid, select)
  local icon = CsMap3DManagerUtil.GetIconByEntityGuid(entity_guid)
  if not icon then
    return
  end
  local handle = icon.Handle
  if select then
    CsMap3DManagerUtil.SelectIcon(handle, nil)
  elseif handle.Value == CsMap3DManagerUtil.SelectedIconHandle.Value then
    CsMap3DManagerUtil.UnselectCurrentIcon()
  end
end

function M:clear_loaded_icons_and_guid_icon_dic()
  for _, data in pairs(self._locator_icon_data) do
    data.loaded_icons = {}
    data.guid_icon_dic = {}
  end
end

function M:_prepare_locator_icon_data()
  self._locator_icon_data = {
    [1] = {
      loaded_icons = {},
      parent_trans = self._trans_citizen_list,
      panel_toggle = self._toggle_citizen,
      prefab_path = npc_locator_icon_prefab_path,
      class_name = npc_locator_icon_class_name,
      guid_icon_dic = {}
    },
    [2] = {
      loaded_icons = {},
      parent_trans = self._trans_infra_list,
      panel_toggle = self._toggle_infra,
      prefab_path = infra_locator_icon_prefab_path,
      class_name = infra_locator_icon_class_name,
      guid_icon_dic = {}
    },
    [3] = {
      loaded_icons = {},
      parent_trans = self._trans_house_list,
      panel_toggle = self._toggle_house,
      prefab_path = house_locator_icon_prefab_path,
      class_name = house_locator_icon_class_name,
      guid_icon_dic = {}
    }
  }
end

function M:_check_current_map_mode()
  if CsMap3DManagerUtil.CurrentMapMode == 0 then
    UIUtil.set_active(self._locator_icon_data[1].panel_toggle, true)
    self._locator_icon_data[1].panel_toggle.isOn = false
    self._locator_icon_data[1].panel_toggle.isOn = true
  elseif CsMap3DManagerUtil.CurrentMapMode == 1 then
    UIUtil.set_active(self._locator_icon_data[1].panel_toggle, false)
    self._locator_icon_data[2].panel_toggle.isOn = false
    self._locator_icon_data[2].panel_toggle.isOn = true
  end
end

function M:bind_callbacks()
  for i, data in pairs(self._locator_icon_data) do
    self:bind_callback(data.panel_toggle, function(is_on)
      if is_on then
        self:set_locator_list_active(i)
      end
    end)
  end
  self:bind_callback(self._slider_zoom, pack(self, M._on_slider_zoom_value_changed))
  self:bind_callback(self._btn_reset, pack(self, M._reset_cam_axis))
  self:bind_callback(self._btn_add_zoom, function()
    self:_on_btn_add_zoom_clicked(true)
  end)
  self:bind_callback(self._btn_minus_zoom, function()
    self:_on_btn_add_zoom_clicked(false)
  end)
  self.binder:BindViewCallback(self._trans_minimodel_select_area, EventTriggerType.PointerDown, pack(self, M._on_pointer_down))
  self.binder:BindViewCallback(self._trans_minimodel_select_area, EventTriggerType.Drag, pack(self, M._on_drag))
  self.binder:BindViewCallback(self._trans_minimodel_select_area, EventTriggerType.PointerUp, pack(self, M._on_pointer_up))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.MouseScroll, M._camera_zoom)
  self:bind_input_and_fun(ActionType.Act.Horizontal, M._look_target_horizontal_movement, ActionType.EType.InProgress)
  self:bind_input_and_fun(ActionType.Act.Vertical, M._look_target_vertical_movement, ActionType.EType.InProgress)
end

function M:_camera_zoom(action)
  local wheel_delta = InputManagerIns:get_axis(ActionType.Act.MouseScroll)
  if wheel_delta == 0 then
    return
  end
  self:_set_target_zoom(self._slider_zoom.value + (0 < wheel_delta and self._zoom_sen or -self._zoom_sen))
end

function M:_on_btn_add_zoom_clicked(is_add)
  self:_set_target_zoom(self._slider_zoom.value + (is_add and self._zoom_sen or -self._zoom_sen))
end

function M:_set_target_zoom(target_zoom)
  self._target_zoom = math.max(self._slider_zoom.minValue, math.min(target_zoom, self._slider_zoom.maxValue))
  self._is_lerping = true
end

function M:_look_target_movement(action, axis)
  local move = InputManagerIns:get_axis(axis)
  if move ~= 0 then
    CsMap3DManagerUtil.MoveLookTarget(move, axis == ActionType.Act.Horizontal)
  end
end

function M:_look_target_horizontal_movement(action)
  self:_look_target_movement(action, ActionType.Act.Horizontal)
end

function M:_look_target_vertical_movement(action)
  self:_look_target_movement(action, ActionType.Act.Vertical)
end

function M:_on_pointer_down(evt)
  if evt.button == 0 and not self._is_pinching then
    self._is_dragging = false
    CsMap3DManagerUtil.RecordMouseWorldPos()
  end
end

function M:_on_drag(evt)
  if evt.button == 0 and not self._is_pinching then
    self._is_dragging = true
    CsMap3DManagerUtil.MoveLookTargetDuringDrag()
  end
end

function M:_on_pointer_up(evt)
  if evt.button == 0 and not self._is_pinching then
    if not self._is_dragging then
      self:_select_renderer()
    end
    self._is_dragging = false
  end
end

function M:_select_renderer()
  local renderer = CsMap3DManagerUtil.GetFirstRendererUnderMouse()
  if renderer then
    CsMap3DManagerUtil.ToggleMapIcon(renderer.Handle, renderer)
  end
end

function M:_on_slider_zoom_value_changed(value)
  CsMap3DManagerUtil.Zoom(value)
  if self._handle_to_task_tracking_icon_panel then
    for handle, panel in pairs(self._handle_to_task_tracking_icon_panel) do
      if panel and not_null(panel.trans) then
        panel:update_range_size_with_zoom(value)
      end
    end
  end
end

function M:_reset_cam_axis()
  CsMap3DManagerUtil.ResetCamera()
end

function M:set_locator_list_active(i)
  for j, data in pairs(self._locator_icon_data) do
    UIUtil.set_active(data.parent_trans, i == j)
    if i ~= j then
      self:turn_off_all_toggles_in_tab(data.loaded_icons)
    end
  end
end

function M:turn_off_all_toggles_in_tab(loaded_icons)
  for _, icon_panel in pairs(loaded_icons) do
    local toggle = not_null(icon_panel.trans) and icon_panel:get_toggle() or nil
    if not_null(toggle) and toggle.isOn then
      toggle.isOn = false
    end
  end
end

function M:on_disable()
  self._session_id = self._session_id + 1
  if self._handle_to_icon_panel then
    for handle, panel in pairs(self._handle_to_icon_panel) do
      if panel and not_null(panel.trans) then
        UIUtil.destroy_go(panel.trans.gameObject)
        self:remove_panel(panel)
      end
    end
    self._handle_to_icon_panel = {}
  end
  if self._handle_to_player_name_panel then
    for handle, panel in pairs(self._handle_to_player_name_panel) do
      if panel and not_null(panel.trans) then
        UIUtil.destroy_go(panel.trans.gameObject)
        self:remove_panel(panel)
      end
    end
    self._handle_to_player_name_panel = {}
  end
  if self._handle_to_task_tracking_icon_panel then
    for handle, panel in pairs(self._handle_to_task_tracking_icon_panel) do
      if panel and not_null(panel.trans) then
        UIUtil.destroy_go(panel.trans.gameObject)
        self:remove_panel(panel)
      end
    end
    self._handle_to_task_tracking_icon_panel = {}
  end
  if self._guid_to_other_scene_panel then
    for guid, panel in pairs(self._guid_to_other_scene_panel) do
      if panel and not_null(panel.trans) then
        UIUtil.destroy_go(panel.trans.gameObject)
        self:remove_panel(panel)
      end
    end
    self._guid_to_other_scene_panel = {}
    self._guid_to_other_scene_panel_creating = {}
  end
  self._enabled = false
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaRegisterLocatorIconPanel, function(obj)
    self:register_locator_panel(obj.handle, obj.config)
  end)
  self:add_evt_listener(EventID.LuaUnregisterLocatorIconPanel, function(handle)
    self:unregister_locator_panel(handle)
  end)
  self:add_evt_listener(EventID.OnMapIconSelected, function(handle)
    self:on_map_icon_selected(handle)
  end)
  self:add_evt_listener(EventID.OnMapIconUnselected, function(prev_handle)
    self:on_map_icon_unselected(prev_handle)
  end)
  self:add_evt_listener(EventID.LuaRegisterMap2DIcon, function(renderer)
    self:register_2d_icon(renderer)
  end)
  self:add_evt_listener(EventID.LuaUnregisterMap2DIcon, function(handle)
    self:unregister_2d_icon(handle)
  end)
  self:add_evt_listener(EventID.LuaRegisterOtherPlayerName, function(renderer)
    self:register_other_player_name(renderer)
  end)
  self:add_evt_listener(EventID.LuaUnRegisterOtherPlayerName, function(handle)
    self:unregister_other_player_name(handle)
  end)
  self:add_evt_listener(EventID.OnWorldPlayerBriefInfoChanged, function()
    self:on_other_player_info_change()
  end)
  self:add_evt_listener(EventID.OnVisitorInfoChange, function()
    self:on_other_player_info_change()
  end)
  self:add_evt_listener(EventID.LuaRegisterBlurryTrackingIcon, function(renderer)
    self:register_task_tracking_icon(renderer, false)
  end)
  self:add_evt_listener(EventID.LuaUnRegisterBlurryTrackingIcon, function(handle)
    self:unregister_task_tracking_icon(handle)
  end)
  self:add_evt_listener(EventID.LuaRegisterExactTrackingIcon, function(renderer)
    self:register_task_tracking_icon(renderer, true)
  end)
  self:add_evt_listener(EventID.LuaUnRegisterExactTrackingIcon, function(handle)
    self:unregister_task_tracking_icon(handle)
  end)
end

function M:on_map_icon_selected(handle)
  self._is_from_code_callback = true
  local icon = CsMap3DManagerUtil.GetIcon(handle)
  if not icon then
    return
  end
  local config = icon.Config
  local locator_type = config:GetLocatorType()
  if locator_type == 0 then
    return
  end
  if locator_type == 1 then
    self._neighbor_panel:set_extra_data({
      npc_id = config.ConfigId
    })
    self._neighbor_panel:refresh()
  else
    self._neighbor_panel:set_extra_data(nil)
    self._neighbor_panel:refresh()
  end
  local panel_data = self._locator_icon_data[locator_type]
  if panel_data then
    local panel_toggle = panel_data.panel_toggle
    if panel_toggle then
      panel_toggle.isOn = true
    end
  end
  local panel = self._handle_to_locator_panel[handle.Value]
  if panel and not_null(panel.trans) then
    local toggle = panel:get_toggle()
    if not_null(toggle) then
      toggle.isOn = true
    end
  end
  self._is_from_code_callback = false
end

function M:on_map_icon_unselected(handle)
  self._is_from_code_callback = true
  local panel = self._handle_to_locator_panel[handle.Value]
  if panel and not_null(panel.trans) then
    local toggle = panel:get_toggle()
    if not_null(toggle) then
      toggle.isOn = false
    end
  end
  local icon = CsMap3DManagerUtil.GetIcon(handle)
  local config = icon and icon.Config or nil
  if config ~= nil then
    local locator_type = config:GetLocatorType()
    if locator_type == 1 and self._neighbor_panel:get_npc_id() == config.ConfigId then
      self._neighbor_panel:set_extra_data(nil)
      self._neighbor_panel:refresh()
    end
  end
  self._is_from_code_callback = false
end

function M:register_locator_panel(handle, config)
  if self._handle_to_locator_panel[handle.Value] then
    return
  end
  if is_null(config.SideIconSprite) or is_null(config.MiniModelPrefab) then
    return
  end
  local locator_type = config:GetLocatorType()
  local icon_data = self._locator_icon_data[locator_type]
  if not icon_data then
    return
  end
  self:load_locator_panel(icon_data.parent_trans, icon_data.loaded_icons, icon_data.prefab_path, function(obj)
    local panel = self:add_panel(icon_data.class_name, obj)
    panel:refresh_view(config)
    local toggle = panel:get_toggle()
    toggle.group = self._toggle_group_icon
    toggle.isOn = false
    self:bind_callback(toggle, function(is_on)
      if self._is_from_code_callback then
        return
      end
      local inner_panel = self._handle_to_locator_panel[handle.Value]
      if not_null(inner_panel) and inner_panel.pre_process_select and not inner_panel:pre_process_select() then
        self._is_from_code_callback = true
        toggle.isOn = false
        self._is_from_code_callback = false
        return
      end
      if is_on then
        CsMap3DManagerUtil.SelectIcon(handle, nil)
      elseif handle.Value == CsMap3DManagerUtil.SelectedIconHandle.Value then
        CsMap3DManagerUtil.UnselectCurrentIcon()
      end
    end)
    self._handle_to_locator_panel[handle.Value] = panel
    local selected_handle = CsMap3DManagerUtil.SelectedIconHandle
    if selected_handle.Value == handle.Value and toggle and not toggle.isOn then
      self._is_from_code_callback = true
      toggle.isOn = true
      self._is_from_code_callback = false
    end
    return panel, handle
  end)
end

function M:unregister_locator_panel(handle)
  local panel = self._handle_to_locator_panel[handle.Value]
  if panel then
    local locator_type = panel.config and panel.config:GetLocatorType()
    local icon_data = locator_type and self._locator_icon_data[locator_type]
    if icon_data then
      for i, loaded_panel in ipairs(icon_data.loaded_icons) do
        if loaded_panel == panel then
          table.remove(icon_data.loaded_icons, i)
          break
        end
      end
    end
    if not_null(panel.trans) then
      UIUtil.destroy_go(panel.trans.gameObject)
      self:remove_panel(panel)
    end
    self._handle_to_locator_panel[handle.Value] = nil
  else
    self._handle_to_locator_plan_to_remove[handle.Value] = true
  end
end

function M:load_locator_panel(parent_trans, loaded_icons, prefab_path, panel_initializer)
  self.holder:load_prefab_async(prefab_path, function(obj)
    local new_panel, handle = panel_initializer(obj)
    local index_to_insert = 1
    for _, panel in ipairs(loaded_icons) do
      if new_panel:compare_to(panel) then
        break
      end
      index_to_insert = index_to_insert + 1
    end
    table.insert(loaded_icons, index_to_insert, new_panel)
    new_panel.trans:SetSiblingIndex(index_to_insert - 1)
    for i, icon in ipairs(loaded_icons) do
      if icon and icon.refresh_tutorial_key then
        icon:refresh_tutorial_key(i)
      end
    end
    if self._handle_to_locator_plan_to_remove[handle.Value] then
      self:unregister_locator_panel(handle)
      self._handle_to_locator_plan_to_remove[handle.Value] = false
    end
  end, parent_trans, true)
end

function M:_handle_pinch_zoom()
  if Input.touchCount == 2 then
    local touch0 = Input.GetTouch(0)
    local touch1 = Input.GetTouch(1)
    if touch0.phase == TouchPhase.Began or touch1.phase == TouchPhase.Began then
      self._prev_pinch_dist = Vector2.Distance(touch0.position, touch1.position)
      self._is_pinching = true
    elseif self._is_pinching and (touch0.phase == TouchPhase.Moved or touch1.phase == TouchPhase.Moved) then
      if touch0.fingerId == -1 or touch1.fingerId == -1 then
        self._is_pinching = false
        return
      end
      local current_pinch_dist = Vector2.Distance(touch0.position, touch1.position)
      if self._prev_pinch_dist == 0 then
        self._prev_pinch_dist = current_pinch_dist
        return
      end
      local delta_dist = current_pinch_dist - self._prev_pinch_dist
      local zoom_amount = delta_dist * self._pinch_zoom_sensitivity
      if math.abs(zoom_amount) > 1.0E-5 then
        local current_slider_value = self._slider_zoom.value
        self:_set_target_zoom(current_slider_value + zoom_amount)
      end
      self._prev_pinch_dist = current_pinch_dist
    elseif touch0.phase == TouchPhase.Ended or touch1.phase == TouchPhase.Ended then
      self._is_pinching = false
    end
  else
    self._is_pinching = false
  end
end

function M:update(delta_time)
  base.update(self, delta_time)
  self:_handle_pinch_zoom()
  if self._is_lerping then
    local zoom_diff = math.abs(self._target_zoom - self._slider_zoom.value)
    if zoom_diff < 0.01 then
      self._slider_zoom.value = self._target_zoom
      self._is_lerping = false
    else
      self._slider_zoom.value = self:_lerp(self._slider_zoom.value, self._target_zoom, self._zoom_att)
    end
  end
  if self._trans_compass_pointer then
    local cam_map_control = CsMap3DManagerUtil.CamMapControl
    if cam_map_control then
      local current_yaw = cam_map_control.Yaw
      local relative_rotation = current_yaw - self._initial_yaw
      self._trans_compass_pointer.localRotation = Quaternion.Euler(0, 0, relative_rotation)
    end
  end
  if self._handle_to_player_name_panel then
    self:_update_player_group()
  end
end

function M:_update_player_group()
  self:_update_exist_group()
  local group_to_remove = {}
  for handle_a, panel_a in pairs(self._handle_to_player_name_panel) do
    for handle_b, panel_b in pairs(self._handle_to_player_name_panel) do
      if handle_a < handle_b and panel_a.group_index ~= nil and panel_b.group_index ~= nil and self:_check_player_name_panel_collision(panel_a, panel_b) then
        local a_group_index = panel_a.group_index
        local b_group_index = panel_b.group_index
        if a_group_index == -1 and b_group_index == -1 then
          panel_a.group_index = self._next_group_index
          panel_b.group_index = self._next_group_index
          self._group_index_to_player_handle[self._next_group_index] = {handle_a, handle_b}
          self._next_group_index = self._next_group_index + 1
        elseif a_group_index == -1 and b_group_index ~= -1 then
          panel_a.group_index = b_group_index
          table.insert(self._group_index_to_player_handle[b_group_index], handle_a)
        elseif a_group_index ~= -1 and b_group_index == -1 then
          panel_b.group_index = a_group_index
          table.insert(self._group_index_to_player_handle[a_group_index], handle_b)
        elseif a_group_index ~= -1 and b_group_index ~= -1 and a_group_index ~= b_group_index then
          local smaller_group = math.min(a_group_index, b_group_index)
          local larger_group = math.max(a_group_index, b_group_index)
          for _, handle in ipairs(self._group_index_to_player_handle[smaller_group]) do
            self._handle_to_player_name_panel[handle].group_index = larger_group
            table.insert(self._group_index_to_player_handle[larger_group], handle)
          end
          table.insert(group_to_remove, smaller_group)
        end
      end
    end
  end
  for _, group_index in ipairs(group_to_remove) do
    self:_remove_group(group_index)
  end
  for group_index, player_handle_list in pairs(self._group_index_to_player_handle) do
    if not self._group_index_to_group_panel[group_index] and not self._group_creating[group_index] then
      self._group_creating[group_index] = true
      local handle_to_player_panel = {}
      for _, handle in pairs(player_handle_list) do
        handle_to_player_panel[handle] = self._handle_to_player_name_panel[handle]
      end
      self.holder:load_prefab_async(other_player_group_prefab_path, function(obj)
        local panel = self:add_panel(other_player_group_class_name, obj, {handle_to_player_panel = handle_to_player_panel})
        self._group_index_to_group_panel[group_index] = panel
        self._group_creating[group_index] = nil
        panel:set_active(true)
      end, self._trans_map_2d_name_root, true)
    elseif not self._group_creating[group_index] then
      local group_panel = self._group_index_to_group_panel[group_index]
      if group_panel and group_panel:get_player_number() < #self._group_index_to_player_handle[group_index] then
        local handle_to_player_panel = {}
        for _, handle in pairs(player_handle_list) do
          handle_to_player_panel[handle] = self._handle_to_player_name_panel[handle]
        end
        group_panel:update_group(handle_to_player_panel)
      end
    end
  end
end

function M:_update_exist_group()
  for group_index, player_handle_list in pairs(self._group_index_to_player_handle) do
    local player_panel_to_remove = {}
    for i = 1, #player_handle_list do
      local handle_a = player_handle_list[i]
      local panel_a = self._handle_to_player_name_panel[handle_a]
      local has_any_collision = false
      if panel_a then
        for j = 1, #player_handle_list do
          if i ~= j then
            local handle_b = player_handle_list[j]
            local panel_b = self._handle_to_player_name_panel[handle_b]
            if panel_b and self:_check_player_name_panel_collision(panel_a, panel_b) then
              has_any_collision = true
              break
            end
          end
        end
        if not has_any_collision then
          self:_remove_group(group_index)
          break
        end
      end
    end
  end
end

function M:_remove_group(group_index)
  if group_index and group_index ~= -1 then
    local player_handle_list = self._group_index_to_player_handle[group_index]
    if player_handle_list then
      for _, player_handle in ipairs(player_handle_list) do
        local player_panel = self._handle_to_player_name_panel[player_handle]
        if player_panel and not_null(player_panel.trans) then
          player_panel.group_index = -1
          player_panel:on_exit_group()
        end
      end
    end
    local group_panel = self._group_index_to_group_panel[group_index]
    if group_panel and not_null(group_panel.trans) then
      UIUtil.destroy_go(group_panel.trans.gameObject)
      self:remove_panel(group_panel)
    end
    self._group_index_to_group_panel[group_index] = nil
    self._group_index_to_player_handle[group_index] = nil
  end
end

function M:_check_player_name_panel_collision(panel_a, panel_b)
  local a_x = panel_a:get_screen_pos_x()
  local a_y = panel_a:get_screen_pos_y()
  local a_width = panel_a:get_name_item_width()
  local a_height = panel_a:get_name_item_height()
  local b_x = panel_b:get_screen_pos_x()
  local b_y = panel_b:get_screen_pos_y()
  local b_width = panel_b:get_name_item_width()
  local b_height = panel_b:get_name_item_height()
  local a_left = a_x - a_width * 0.5
  local a_right = a_x + a_width * 0.5
  local a_top = a_y + a_height * 0.5
  local a_bottom = a_y - a_height * 0.5
  local b_left = b_x - b_width * 0.5
  local b_right = b_x + b_width * 0.5
  local b_top = b_y + b_height * 0.5
  local b_bottom = b_y - b_height * 0.5
  if a_left < b_right and a_right > b_left and a_top > b_bottom and a_bottom < b_top then
    return true
  end
  return false
end

function M:_lerp(a, b, t)
  return a + (b - a) * t
end

function M:register_2d_icon(renderer)
  local handle = renderer.Handle
  if self._handle_to_icon_panel and self._handle_to_icon_panel[handle.Value] then
    return
  end
  if not self._handle_to_icon_panel then
    self._handle_to_icon_panel = {}
  end
  local session_id = self._session_id
  self.holder:load_prefab_async(map_icon_prefab_path, function(obj)
    if session_id ~= self._session_id then
      UIUtil.destroy_go(obj)
      return
    end
    local panel = self:add_panel(map_icon_panel_class_name, obj, {renderer = renderer})
    self._handle_to_icon_panel[handle.Value] = panel
    panel:set_active(true)
  end, self._trans_map_icon_2d_root, true)
end

function M:unregister_2d_icon(handle)
  if not self._handle_to_icon_panel then
    return
  end
  local panel = self._handle_to_icon_panel[handle.Value]
  if panel then
    if not_null(panel.trans) then
      UIUtil.destroy_go(panel.trans.gameObject)
      self:remove_panel(panel)
    end
    self._handle_to_icon_panel[handle.Value] = nil
  end
end

function M:register_other_player_name(renderer)
  local handle = renderer.Handle
  if self._handle_to_player_name_panel and self._handle_to_player_name_panel[handle.Value] then
    return
  end
  if not self._handle_to_player_name_panel then
    self._handle_to_player_name_panel = {}
  end
  local session_id = self._session_id
  self.holder:load_prefab_async(other_player_name_prefab_path, function(obj)
    if session_id ~= self._session_id then
      UIUtil.destroy_go(obj)
      return
    end
    local panel = self:add_panel(other_player_name_class_name, obj, {
      renderer = renderer,
      trans_hot_zone = self._trans_map_2d_name_hot_zone
    })
    self._handle_to_player_name_panel[handle.Value] = panel
    panel:set_active(true)
  end, self._trans_map_2d_name_root, true)
end

function M:unregister_other_player_name(handle)
  if not self._handle_to_player_name_panel then
    return
  end
  local panel = self._handle_to_player_name_panel[handle.Value]
  if panel then
    local group_index = panel.group_index
    self:_remove_group(group_index)
    if not_null(panel.trans) then
      UIUtil.destroy_go(panel.trans.gameObject)
      self:remove_panel(panel)
    end
    self._handle_to_player_name_panel[handle.Value] = nil
  end
end

function M:on_other_player_info_change()
  self:_update_other_player_in_other_scene()
end

function M:_update_other_player_in_other_scene()
  local valid_player_info = {}
  local visitor_infos_dic = CsSocialModuleUtil.GetAllVisitorInfos()
  local visitor_infos = dic_to_list_table(visitor_infos_dic)
  for _, visitor_info in ipairs(visitor_infos) do
    valid_player_info[visitor_info.VisitorUid] = {
      scene_id = visitor_info.SceneId,
      player_name = visitor_info.NickName
    }
  end
  local world_owner_uid = CsGameplayUtilitiesPlayerUtil.GetWorldOwnerUid()
  local world_owner_info = CsWorldInfoLuaBridgeUtil.GetWorldOwnerInfo()
  if world_owner_info ~= nil and world_owner_info.PlayerUid ~= 0 then
    valid_player_info[world_owner_info.PlayerUid] = {
      scene_id = world_owner_info.SceneId,
      player_name = world_owner_info.NickName
    }
  elseif world_owner_uid ~= 0 then
    valid_player_info[world_owner_uid] = {scene_id = 0, player_name = nil}
  end
  local player_infos_dic = CsSocialModuleUtil.GetWorldPlayerBriefInfos()
  local player_infos = dic_to_list_table(player_infos_dic)
  for _, info in ipairs(player_infos) do
    local player_info = valid_player_info[info.PlayerUid]
    if player_info ~= nil then
      player_info.scene_id = info.SceneId
      player_info.player_name = info.NickName
    end
  end
  self._guid_to_other_scene_player_names = {}
  for player_uid, player_info in pairs(valid_player_info) do
    local scene_id = player_info.scene_id
    local is_local = CsMap3DManagerUtil.IsLocalPlayerByUid(player_uid)
    if not is_local and scene_id ~= 0 and scene_id ~= GameSceneCfg.MainLevelId and scene_id ~= GameSceneCfg.LoginSceneId then
      local guid = CsMiTaiModuleUtil.GetHouseEntityGuidBySceneId(scene_id)
      if guid ~= 0 and self._guid_to_other_scene_panel[guid] == nil and not self._guid_to_other_scene_panel_creating[guid] then
        self._guid_to_other_scene_panel_creating[guid] = true
        self.holder:load_prefab_async(other_scene_player_prefab_path, function(obj)
          local scene_name = EntityUtil.get_entity_name(guid)
          local panel = self:add_panel(other_scene_player_class_name, obj, {guid = guid, scene_name = scene_name})
          if self._guid_to_other_scene_player_names[guid] ~= nil then
            panel:clear_player_name()
            for _, player_name in ipairs(self._guid_to_other_scene_player_names[guid]) do
              panel:add_player_name(player_name)
            end
            panel:refresh_view()
          end
          self._guid_to_other_scene_panel[guid] = panel
          self._guid_to_other_scene_panel_creating[guid] = false
        end, self._trans_other_scene_root, true)
      end
      if self._guid_to_other_scene_player_names[guid] == nil then
        self._guid_to_other_scene_player_names[guid] = {}
      end
      table.insert(self._guid_to_other_scene_player_names[guid], player_info.player_name)
    end
  end
  local guids_to_remove = {}
  for guid, panel in pairs(self._guid_to_other_scene_panel) do
    if not self._guid_to_other_scene_panel_creating[guid] and panel ~= nil and not_null(panel.trans) then
      panel:clear_player_name()
      local player_names = self._guid_to_other_scene_player_names[guid]
      if player_names ~= nil and 0 < #player_names then
        for _, player_name in ipairs(player_names) do
          panel:add_player_name(player_name)
        end
        panel:refresh_view()
      else
        table.insert(guids_to_remove, guid)
      end
    end
  end
  for _, guid in ipairs(guids_to_remove) do
    local panel = self._guid_to_other_scene_panel[guid]
    if panel and not_null(panel.trans) then
      UIUtil.destroy_go(panel.trans.gameObject)
      self:remove_panel(panel)
    end
    self._guid_to_other_scene_panel[guid] = nil
  end
end

function M:register_task_tracking_icon(renderer, is_exact)
  local handle = renderer.Handle
  if self._handle_to_task_tracking_icon_panel and self._handle_to_task_tracking_icon_panel[handle.Value] then
    return
  end
  if not self._handle_to_task_tracking_icon_panel then
    self._handle_to_task_tracking_icon_panel = {}
  end
  local session_id = self._session_id
  self.holder:load_prefab_async(task_tracking_prefab_path, function(obj)
    if session_id ~= self._session_id then
      UIUtil.destroy_go(obj)
      return
    end
    local panel = self:add_panel(task_tracking_group_class_name, obj, {renderer = renderer, is_exact = is_exact})
    self._handle_to_task_tracking_icon_panel[handle.Value] = panel
    panel:set_active(true)
  end, self._trans_map_icon_2d_root, true)
end

function M:unregister_task_tracking_icon(handle)
  if not self._handle_to_task_tracking_icon_panel then
    return
  end
  local panel = self._handle_to_task_tracking_icon_panel[handle.Value]
  if panel then
    if not_null(panel.trans) then
      UIUtil.destroy_go(panel.trans.gameObject)
      self:remove_panel(panel)
    end
    self._handle_to_task_tracking_icon_panel[handle.Value] = nil
  end
end

return M
