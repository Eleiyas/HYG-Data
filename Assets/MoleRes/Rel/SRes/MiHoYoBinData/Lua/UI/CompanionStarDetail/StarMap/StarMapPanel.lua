local M = G.Class("StarMapPanel", G.StarPanelBase)
local base = G.StarPanelBase
local PANEL_STATE = {DEFAULT = 0, DETAIL = 1}
local star_map_trans_duration = 0.5
local detail_panel_cls = "UI/CompanionStarDetail/StarMap/StarMapNodeDetailPanel"
local item_cls = "UI/CompanionStarDetail/StarMap/StarMapNodeItem"
local line_cls = "UI/CompanionStarDetail/StarMap/StarMapLineItem"
local preview_panel_rate = 1
local default_editor = 2
local min_panel_rate = 0.5
local max_panel_rate = 1

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CompanionStar/StarBay/StarBayAtlasPanel"
  self._normal_node = {}
  self._special_node = {}
  self._lines = {}
  self._all_nodes = {}
  self._all_lines = {}
end

function M:on_create()
  base.on_create(self)
  self._detail_panel = self:add_panel(detail_panel_cls, self._obj_popup_panel)
  self._detail_panel:set_active(false)
  local center_obj = UIUtil.load_prefab_set_parent(self._obj_node_center, self._trans_node_root)
  if not_null(center_obj) then
    self._center_node = self:add_panel(item_cls, center_obj)
    self._center_node:set_active(false)
  end
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:show()
  local is_refresh = self._is_showing
  base.show(self)
  if is_refresh then
    CsNPCSphereLandManagerUtil.SetRotationImmediate(0, 180, 0)
  else
    CsNPCSphereLandManagerUtil.RotateTo(0, 180, 0, 1.0)
  end
  self._is_showing = true
  CsNPCSphereLandManagerUtil.SetDragRotationLocked(true)
  self._drag_background:SetCamera(UIManagerInstance.ui_camera)
  self._drag_background:SetBoundaryRect(self._trans_overview_mask)
  self._drag_background:SetBoundaryConstraint(true)
  UIUtil.set_active(self._btn_background, false)
end

function M:on_destroy()
  base.on_destroy(self)
  CsNPCSphereLandManagerUtil.ShowStarBackground(true)
  self._drag_background:SetDragCallback(nil)
end

function M:on_disable()
  base.on_disable(self)
  self._is_showing = false
  CsNPCSphereLandManagerUtil.SetDragRotationLocked(false)
  CsNPCSphereLandManagerUtil.ShowStarBackground(true)
  self:_reset_select_state()
end

function M:_reset_select_state()
  if self._cur_item then
    self._cur_item:set_select(false)
    self._cur_item = nil
  end
  if self._detail_panel.is_active then
    self._detail_panel:set_active(false, true)
  end
  self._state_group_panel:SetState(PANEL_STATE.DEFAULT)
  self._drag_background:SetDragResponseEnabled(false)
  self._drag_background:SetBoundaryRect(self._trans_overview_mask)
  UIUtil.set_active(self._btn_preview, true)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, M._handle_back_action)
  self:bind_input_and_fun(ActionType.Act.CameraZoom, M._camera_zoom, ActionType.EType.InProgress)
end

function M:_handle_back_action(action)
  if self._btn_background.gameObject.activeInHierarchy then
    self:_close_preview()
    return
  end
  if self._detail_panel.is_active then
    self._detail_panel:close_popup()
    return
  end
  action.handled = false
end

function M:_camera_zoom(action)
  if self._wheel_down then
    return
  end
  local wheel_delta = InputManagerIns:get_axis(ActionType.Act.CameraZoom)
  if 1 < wheel_delta then
    wheel_delta = 1
  elseif wheel_delta < -1 then
    wheel_delta = -1
  end
  if wheel_delta == 0 then
    return
  end
  self._drag_background:AddScaleDeltaAtMousePosition(wheel_delta * 0.1, UIManagerInstance.ui_camera)
end

function M:get_topbar_config()
  return {type = "star_map"}
end

function M:_add_btn_listener()
  self._drag_background:SetDragCallback(function()
    if self._detail_panel.is_active then
      self._detail_panel:close_popup()
    end
  end)
  self:bind_callback(self._btn_preview, pack(self, M._press_preview_btn))
  self:bind_callback(self._btn_background, pack(self, M._close_preview))
end

function M:_press_preview_btn()
  if self.is_previewing then
    self:_close_preview()
  else
    InputManagerIns:lock_input(input_lock_from.Common)
    self.holder:play_animation("anim_starbaypage_out", function()
      InputManagerIns:unlock_input(input_lock_from.Common)
    end)
    if self._detail_panel.is_active then
      self._detail_panel:set_active(false)
      self._state_group_panel:SetState(PANEL_STATE.DEFAULT)
      self._drag_background:SetDragResponseEnabled(false)
      self._drag_background:SetBoundaryRect(self._trans_overview_mask)
    end
    self._cache_panel_scale = self._trans_node_root.localScale.x
    self._cache_panel_position = self._trans_node_root.localPosition
    companion_star_module:change_camera_state(companion_star_module.camera_state.StarAtlasMap)
    self._drag_background:AnimateToTarget(self._cached_fit_scale, self._cached_center_pos, 0.4)
    UIUtil.set_active(self._btn_preview, false)
    UIUtil.set_active(self._btn_background, true)
    self.is_previewing = true
  end
end

function M:_close_preview()
  UIUtil.set_active(self._btn_preview, true)
  UIUtil.set_active(self._btn_background, false)
  self.is_previewing = false
  self:set_camera()
  InputManagerIns:lock_input(input_lock_from.Common)
  self.holder:play_animation("anim_starbaypage_in", function()
    InputManagerIns:unlock_input(input_lock_from.Common)
  end)
  self._drag_background:AnimateToTarget(self._cache_panel_scale, self._cache_panel_position, 0.4)
end

function M:refresh()
  CsNPCSphereLandManagerUtil.ShowStarBackground(false)
  if self.holder.cur_star_data then
    local star_data = self.holder.cur_star_data
    self.npc_id = star_data.npcid
    self.star_map_data = CsCompanionStarModuleUtil.GetStarMapGraph(self.npc_id)
    self._trans_node_root:SetLocalScale(1, 1, 1)
    self._trans_node_root:SetLocalPosition(0, 0, 0)
    table.clear(self._all_nodes)
    if not_null(self.star_map_data) then
      UIUtil.set_active(self._trans_drag_area, true)
      local pos_scale = self.star_map_data.scaleRatio * default_editor
      local all_nodes = list_to_table(self.star_map_data.nodes)
      local sizeX, sizeY, centerX, centerY = self:calculate_size_and_center(all_nodes, pos_scale)
      local cell_size_x = self._center_node.trans.sizeDelta.x
      self._trans_node_root:SetSizeDelta(sizeX + cell_size_x, sizeY + cell_size_x)
      self._trans_node_root:SetLocalPosition(0, 0, 0)
      self:_calculate_size_scale(sizeX + cell_size_x, sizeY + cell_size_x)
      self._drag_background:SetScaleRange(self._min_scale, self._max_scale)
      local normal_node_count = 0
      local special_node_count = 0
      for i, node_data in ipairs(all_nodes) do
        if node_data then
          if node_data.type == NodeType.Center then
            self._center_node:set_active(true)
            self._center_node:refresh(self.npc_id, node_data, pos_scale, -centerX, -centerY)
            self._all_nodes[self._center_node.node_id] = self._center_node
          elseif node_data.type == NodeType.Normal then
            normal_node_count = normal_node_count + 1
            if normal_node_count > #self._normal_node then
              local node_obj = UIUtil.load_prefab_set_parent(self._obj_node_normal, self._trans_node_root)
              local item = self:add_panel(item_cls, node_obj)
              table.insert(self._normal_node, item)
            end
            local item = self._normal_node[normal_node_count]
            item:set_active(true)
            item:refresh(self.npc_id, node_data, pos_scale, -centerX, -centerY)
            self._all_nodes[item.node_id] = item
          elseif node_data.type == NodeType.Special then
            special_node_count = special_node_count + 1
            if special_node_count > #self._special_node then
              local node_obj = UIUtil.load_prefab_set_parent(self._obj_node_special, self._trans_node_root)
              local item = self:add_panel(item_cls, node_obj)
              table.insert(self._special_node, item)
            end
            local item = self._special_node[special_node_count]
            item:set_active(true)
            item:refresh(self.npc_id, node_data, pos_scale, -centerX, -centerY)
            self._all_nodes[item.node_id] = item
          end
        end
      end
      for i = normal_node_count + 1, #self._normal_node do
        self._normal_node[i]:set_active(false)
      end
      for i = special_node_count + 1, #self._special_node do
        self._special_node[i]:set_active(false)
      end
      local line_count = 0
      table.clear(self._all_lines)
      for id, node in pairs(self._all_nodes) do
        if node and node.node_data and node.node_data.connections and 0 < node.node_data.connections.Count then
          for i = 0, node.node_data.connections.Count - 1 do
            local other_id = node.node_data.connections[i]
            local other_node = self._all_nodes[other_id]
            local line_id, is_valid = self:check_line_valid(self._all_lines, id, other_id)
            if is_valid and other_node then
              line_count = line_count + 1
              if line_count > #self._lines then
                local obj = UIUtil.load_prefab_set_parent(self._obj_achievement_line, self._trans_node_root)
                local item = self:add_panel(line_cls, obj)
                table.insert(self._lines, item)
              end
              local item = self._lines[line_count]
              item:set_active(true)
              item:refresh(node, other_node)
              self._all_lines[line_id] = item
            end
          end
        end
      end
      if line_count < #self._lines then
        for i = line_count + 1, #self._lines do
          self._lines[i]:set_active(false)
        end
      end
      self._trans_node_root:SetLocalScale(self._preview_panel_scale, self._preview_panel_scale, self._preview_panel_scale)
    else
      UIUtil.set_active(self._trans_drag_area, false)
    end
  end
  self._cached_fit_scale = self._drag_background:CalcFitScale()
  self._cached_center_pos = self._drag_background:CalcBoundaryCenter()
  self._drag_background:SetScale(self._cached_fit_scale, true)
  self._trans_node_root.localPosition = self._cached_center_pos
end

function M:_calculate_size_scale(drag_area_size_x, drag_area_size_y)
  local max_size = self.trans.rect
  local max_scale = math.min(max_size.width / drag_area_size_x, max_size.height / drag_area_size_y)
  self._max_scale = math.min(1, max_panel_rate) * max_scale
  self._min_scale = math.min(1, min_panel_rate) * max_scale
  self._preview_panel_scale = math.min(1, preview_panel_rate) * max_scale
end

function M:calculate_size_and_center(all_nodes, pos_scale)
  if not all_nodes or #all_nodes == 0 then
    return 0, 0, 0, 0
  end
  local min_x, min_y = math.huge, math.huge
  local max_x, max_y = -math.huge, -math.huge
  for _, node in pairs(all_nodes) do
    if node and node.position then
      local pos = node.position
      local scaled_x = pos.x * pos_scale
      local scaled_y = pos.y * pos_scale
      min_x = math.min(min_x, scaled_x)
      min_y = math.min(min_y, scaled_y)
      max_x = math.max(max_x, scaled_x)
      max_y = math.max(max_y, scaled_y)
    end
  end
  return max_x - min_x, max_y - min_y, (min_x + max_x) * 0.5, (min_y + max_y) * 0.5
end

function M:check_line_valid(id_set, id1, id2)
  local line_id = self:_get_line_id(id1, id2)
  return line_id, line_id ~= 0 and id_set[line_id] == nil
end

function M:_get_line_id(id1, id2)
  local line_id = 0
  if id1 < id2 then
    line_id = id1 * 1000 + id2
  elseif id2 < id1 then
    line_id = id2 * 1000 + id1
  end
  return line_id
end

function M:on_press_node(item)
  self._cur_item = item
  self:_refresh_select()
end

function M:clear_select()
  if self._cur_item then
    self._cur_item:set_select(false)
    self._cur_item = nil
  end
  self._state_group_panel:SetState(PANEL_STATE.DEFAULT)
  self._drag_background:SetDragResponseEnabled(false)
  self._drag_background:SetBoundaryRect(self._trans_overview_mask)
  self._drag_background:AnimateToTarget(self._cached_fit_scale, self._cached_center_pos, star_map_trans_duration, nil, false)
  UIUtil.set_active(self._btn_preview, true)
end

function M:_refresh_select()
  local id = self._cur_item.node_id
  self._center_node:set_select(id == self._center_node.node_id)
  for _, item in ipairs(self._normal_node) do
    if item.is_active then
      item:set_select(id == item.node_id)
    end
  end
  for _, item in ipairs(self._special_node) do
    if item.is_active then
      item:set_select(id == item.node_id)
    end
  end
  if not self._detail_panel.is_active then
    InputManagerIns:lock_input(input_lock_from.Common)
    self.holder:play_animation("anim_starbaypage_out", function()
      InputManagerIns:unlock_input(input_lock_from.Common)
    end)
    self._detail_panel:set_active(true)
    self._detail_panel:refresh(self._cur_item, self.npc_id)
    self._state_group_panel:SetState(PANEL_STATE.DETAIL)
    self._drag_background:SetDragResponseEnabled(true)
    self._drag_background:SetBoundaryRect(self._trans_drag_area_mask)
    companion_star_module:change_camera_state(companion_star_module.camera_state.StarAtlasTips)
    UIUtil.set_active(self._btn_preview, false)
  else
    self._detail_panel:refresh(self._cur_item, self.npc_id)
  end
  self._drag_background:CenterOnChild(self._cur_item.rect_trans, 0.7, 0.5, nil, false)
end

function M:refresh_node(item)
  if not item then
    return
  end
  local node_id = item.node_id
  item:refresh(item.npc_id, item.node_data, item.pos_scale)
  if self._cur_item and self._cur_item.node_id == node_id then
    item:set_select(true)
  end
  if item.node_data and item.node_data.connections and item.node_data.connections.Count > 0 then
    for i = 0, item.node_data.connections.Count - 1 do
      local other_id = item.node_data.connections[i]
      local line_id = self:_get_line_id(node_id, other_id)
      if self._all_lines[line_id] then
        self._all_lines[line_id]:refresh_state()
      end
    end
  end
end

function M:play_enter(callback)
  self:play_animation("anim_starbaypage_staratlas_in", callback)
end

function M:play_exit(callback)
  if callback then
    callback()
  end
end

function M:set_camera()
  companion_star_module:change_camera_state(companion_star_module.camera_state.StarAtlas)
end

return M
