local M = G.Class("WorldEditorRoadPanel", G.UIPanel)
local base = G.UIPanel
local TAB_ROAD = 0
local TAB_DECAL = 1
local DECAL_VIEW_DETAIL = 2
local DIRECTION_ANGLES = {
  [0] = 0,
  [1] = 90,
  [2] = 180,
  [3] = 270
}

function M:init()
  base.init(self)
  self._all_road_cfg = {}
  self._road_item_list = {}
  self._select_road_id = 0
  self._cur_tab = TAB_ROAD
  self._all_decal_set_cfg = {}
  self._cur_decal_set_id = 0
  self._all_decal_cfg = {}
  self._select_decal_id = 0
  self._cur_decal_direction = 0
  self._decal_type_item_list = {}
  self._decal_item_list = {}
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_active(self._trans_item_prefab, false)
  UIUtil.set_text(self._txt_road_name, "")
  self._is_touch = InputManagerIns:is_touch()
  if not self._is_touch then
    UIUtil.set_active(self._btn_rotate, false)
  end
  self:_bind_tab_listeners()
end

function M:on_enable()
  self:_refresh_unlock_road_datas()
  self:_refresh_unlock_decal_datas()
  if not self._initialized then
    self._initialized = true
    self._cur_tab = TAB_ROAD
    local road_id = self._all_road_cfg[1] and self._all_road_cfg[1].id or 0
    self:set_select_road_id(road_id)
    self:_init_default_decal_selection()
  end
  self:_apply_tab_toggle(self._cur_tab == TAB_DECAL)
  CsGroundSettingModuleUtil.SetCurBrushMode(self._cur_tab)
  self:_set_road_items()
  if self._cur_tab == TAB_DECAL then
    self:_set_decal_type_items()
    if 0 < self._cur_decal_set_id then
      self:_refresh_decal_cfg_for_set(self._cur_decal_set_id)
      self:_set_decal_items()
      if not is_null(self._state_group_type) then
        self._state_group_type:SetState(DECAL_VIEW_DETAIL)
      end
    else
      self:_switch_tab_view(TAB_DECAL)
    end
  else
    self:_switch_tab_view(TAB_ROAD)
  end
  self:_refresh_name_display()
  self:_refresh_printing_tips()
  self:_notify_refresh_brush()
end

function M:on_disable()
  base.on_disable(self)
  if self.holder then
    if self.holder:is_scene_cursor_active() and self.holder.edit_type == world_editor_module.edit_type.road then
      self:_refresh_printing_tips()
    else
      self.holder:set_printing_tips_active(false)
    end
  end
  if not is_null(self._scroll_road_items) then
    self._scroll_road_items:Close()
  end
  if not is_null(self._scroll_printing_type_list) then
    self._scroll_printing_type_list:Close()
  end
  if not is_null(self._scroll_printing_detail_list) then
    self._scroll_printing_detail_list:Close()
  end
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.L2, M._on_gamepad_switch_tab, ActionType.EType.ButtonReleased)
  self:bind_input_and_fun(ActionType.Act.R2, M._on_gamepad_switch_tab, ActionType.EType.ButtonReleased)
end

function M:register_events()
  self:add_evt_listener(EventID.ControllerUIChange, pack(self, M._on_controller_ui_change))
  self:add_lua_listener(lua_event_module.event_type.on_world_editor_switch_cursor_mode, pack(self, M._refresh_printing_tips))
end

function M:_bind_tab_listeners()
  if not is_null(self._tog_tab_road) then
    self:bind_callback(self._tog_tab_road, pack(self, M._on_tog_tab_road))
  end
  if not is_null(self._tog_tab_printing) then
    self:bind_callback(self._tog_tab_printing, pack(self, M._on_tog_tab_decal))
  end
  if not is_null(self._btn_rotate) then
    self:bind_callback(self._btn_rotate, pack(self, M._on_btn_rotate))
  end
  if not is_null(self._btn_decal_back) then
    self:bind_callback(self._btn_decal_back, pack(self, M.on_back_to_decal_types))
  end
end

function M:_apply_tab_toggle(is_decal)
  if is_decal then
    if not is_null(self._tog_tab_printing) then
      self._tog_tab_printing:SetIsOnWithoutNotify(true)
    end
    if not is_null(self._tog_tab_road) then
      self._tog_tab_road:SetIsOnWithoutNotify(false)
    end
  else
    if not is_null(self._tog_tab_road) then
      self._tog_tab_road:SetIsOnWithoutNotify(true)
    end
    if not is_null(self._tog_tab_printing) then
      self._tog_tab_printing:SetIsOnWithoutNotify(false)
    end
  end
end

function M:_on_tog_tab_road(is_on)
  if is_on and self._cur_tab ~= TAB_ROAD then
    self._cur_tab = TAB_ROAD
    CsGroundSettingModuleUtil.SetCurBrushMode(TAB_ROAD)
    self:_switch_tab_view(TAB_ROAD)
    self:_refresh_printing_tips()
    self:_refresh_name_display()
    self:_notify_refresh_brush()
    self:_focus_cur_list_view()
  end
end

function M:_on_tog_tab_decal(is_on)
  if is_on and self._cur_tab ~= TAB_DECAL then
    self._cur_tab = TAB_DECAL
    CsGroundSettingModuleUtil.SetCurBrushMode(TAB_DECAL)
    self._cur_decal_set_id = 0
    self:_refresh_unlock_decal_datas()
    self:_set_decal_type_items()
    self:_switch_tab_view(TAB_DECAL)
    self:_refresh_printing_tips()
    self:_refresh_name_display()
    self:_notify_refresh_brush()
    self:_focus_cur_list_view()
  end
end

function M:_focus_cur_list_view()
  local world_editor_page = self.holder
  if not world_editor_page then
    return
  end
  world_editor_page:refresh_ui_group()
end

function M:_switch_tab_view(tab)
  if not is_null(self._state_group_type) then
    self._state_group_type:SetState(tab)
  end
end

local function is_tab_selectable(toggle)
  if is_null(toggle) then
    return false
  end
  return toggle.gameObject.activeInHierarchy and toggle.interactable
end

function M:_on_gamepad_switch_tab(action)
  local ordered = {
    {
      TAB_ROAD,
      self._tog_tab_road
    },
    {
      TAB_DECAL,
      self._tog_tab_printing
    }
  }
  local selectable = {}
  local cur_pos = 0
  for _, entry in ipairs(ordered) do
    local tab, toggle = entry[1], entry[2]
    if is_tab_selectable(toggle) then
      selectable[#selectable + 1] = toggle
      if tab == self._cur_tab then
        cur_pos = #selectable
      end
    end
  end
  if #selectable == 0 then
    return false
  end
  local is_l2 = action.type == ActionType.Act.L2
  if is_l2 and not is_null(RuntimeWorldEditor.Current) and RuntimeWorldEditor.Current:IsGamepadModifierPressConsumed() then
    return true
  end
  local dir = action.type == ActionType.Act.R2 and 1 or -1
  local target_pos
  if cur_pos == 0 then
    target_pos = 0 < dir and 1 or #selectable
  else
    target_pos = cur_pos + dir
  end
  if target_pos < 1 or target_pos > #selectable then
    return true
  end
  selectable[target_pos]:SetValueWithAudio(true)
end

function M:_refresh_unlock_road_datas()
  self._all_road_cfg = {}
  local ids = list_to_table(CsGroundSettingModuleUtil.GetAllUnLockUgcGridStyles())
  for i, id in ipairs(ids) do
    self._all_road_cfg[i] = ExcelDataUtil.get_value(typeof(BRoadCfg), id)
  end
  table.sort(self._all_road_cfg, function(a, b)
    return a.roadindex < b.roadindex
  end)
end

function M:_set_road_items()
  self._scroll_road_items:Init(pack(self, M._refresh_road_item), #self._all_road_cfg)
end

function M:_refresh_road_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local road_item = self._road_item_list[instance_id]
  if not road_item then
    road_item = self:add_panel("UI/WorldEditor/WorldEditorRoadItem", trans)
    self._road_item_list[instance_id] = road_item
  end
  road_item:set_extra_data(self._all_road_cfg[index])
  road_item:refresh_view()
end

function M:set_select_road_id(road_id)
  if self._select_road_id == road_id then
    return
  end
  self._select_road_id = road_id
  CsGroundSettingModuleUtil.SetCurRoadCfgId(road_id)
  local cfg = ExcelDataUtil.get_value(typeof(BRoadCfg), road_id)
  UIUtil.set_text(self._txt_road_name, cfg and cfg.name or "")
  self:_reset_operate_to_brush()
  self:_notify_refresh_brush()
end

function M:get_select_road_id()
  return self._select_road_id
end

function M:_refresh_unlock_decal_datas()
  self._all_decal_set_cfg = {}
  self._decal_count_by_set = {}
  local set_ids = list_to_table(CsGroundSettingModuleUtil.GetAllUnLockDecalSets())
  if set_ids then
    for _, set_id in ipairs(set_ids) do
      local cfg = ExcelDataUtil.get_value(typeof(BDecalSetCfg), set_id)
      if cfg then
        self._all_decal_set_cfg[#self._all_decal_set_cfg + 1] = cfg
      end
    end
  end
  local all_decals = ExcelDataUtil.get_table(typeof(BDecalCfg))
  if all_decals then
    for _, cfg in pairs(all_decals) do
      local sid = cfg.decalsetid
      self._decal_count_by_set[sid] = (self._decal_count_by_set[sid] or 0) + 1
    end
  end
end

function M:get_decal_count_for_set(set_id)
  return self._decal_count_by_set and self._decal_count_by_set[set_id] or 0
end

function M:_set_decal_type_items()
  if is_null(self._scroll_printing_type_list) then
    return
  end
  self._scroll_printing_type_list:Init(pack(self, M._refresh_decal_type_item), #self._all_decal_set_cfg)
end

function M:_refresh_decal_type_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local item = self._decal_type_item_list[instance_id]
  if not item then
    item = self:add_panel("UI/WorldEditor/WorldEditorDecalTypeItem", trans)
    self._decal_type_item_list[instance_id] = item
  end
  item:set_extra_data(self._all_decal_set_cfg[index])
  item:refresh_view()
end

function M:on_select_decal_type(set_id)
  self._cur_decal_set_id = set_id
  self:_refresh_decal_cfg_for_set(set_id)
  self:_set_decal_items()
  if not is_null(self._state_group_type) then
    self._state_group_type:SetState(DECAL_VIEW_DETAIL)
  end
  self:_focus_cur_list_view()
end

function M:on_back_to_decal_types()
  self._cur_decal_set_id = 0
  if not is_null(self._state_group_type) then
    self._state_group_type:SetState(TAB_DECAL)
  end
  self:_focus_cur_list_view()
end

function M:try_handle_back()
  if self._cur_tab == TAB_DECAL and self._cur_decal_set_id > 0 then
    self:on_back_to_decal_types()
    return true
  end
  return false
end

function M:get_cur_decal_set_id()
  return self._cur_decal_set_id
end

function M:_init_default_decal_selection()
  self._cur_decal_set_id = 0
  self._select_decal_id = 0
  self._cur_decal_direction = 0
  if 0 < #self._all_decal_set_cfg then
    self._cur_decal_set_id = self._all_decal_set_cfg[1].decalsetid
    self:_refresh_decal_cfg_for_set(self._cur_decal_set_id)
    local first_decal_id = self._all_decal_cfg[1] and self._all_decal_cfg[1].decalid or 0
    self:set_select_decal_id(first_decal_id)
  end
end

function M:_refresh_decal_cfg_for_set(set_id)
  self._all_decal_cfg = {}
  local all_decals = ExcelDataUtil.get_table(typeof(BDecalCfg))
  if all_decals then
    for _, cfg in pairs(all_decals) do
      if cfg.decalsetid == set_id then
        self._all_decal_cfg[#self._all_decal_cfg + 1] = cfg
      end
    end
  end
end

function M:_set_decal_items()
  if is_null(self._scroll_printing_detail_list) then
    return
  end
  self._scroll_printing_detail_list:Init(pack(self, M._refresh_decal_item), #self._all_decal_cfg)
end

function M:_refresh_decal_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local item = self._decal_item_list[instance_id]
  if not item then
    item = self:add_panel("UI/WorldEditor/WorldEditorDecalItem", trans)
    self._decal_item_list[instance_id] = item
  end
  item:set_extra_data(self._all_decal_cfg[index])
  item:refresh_view()
end

function M:set_select_decal_id(decal_id)
  if self._select_decal_id == decal_id then
    return
  end
  self._select_decal_id = decal_id
  self._cur_decal_direction = 0
  CsGroundSettingModuleUtil.SetCurDecalCfgId(decal_id)
  CsGroundSettingModuleUtil.SetCurDecalDirection(0)
  if self._cur_tab == TAB_DECAL then
    local cfg = ExcelDataUtil.get_value(typeof(BDecalCfg), decal_id)
    UIUtil.set_text(self._txt_road_name, cfg and cfg.name or "")
  end
  self:_update_decal_preview()
  self:_refresh_printing_tips()
  self:_reset_operate_to_brush()
  self:_notify_refresh_brush()
end

function M:get_select_decal_id()
  return self._select_decal_id
end

function M:get_select_decal_direction()
  return self._cur_decal_direction
end

function M:_on_btn_rotate()
  self._cur_decal_direction = (self._cur_decal_direction + 1) % 4
  CsGroundSettingModuleUtil.SetCurDecalDirection(self._cur_decal_direction)
  self:_update_decal_preview()
  self:_notify_refresh_brush()
end

function M:rotate_current_decal()
  self:_on_btn_rotate()
end

function M:_update_decal_preview()
  if is_null(self._img_pringting_dynamic) then
    return
  end
  if self._select_decal_id > 0 then
    local cfg = ExcelDataUtil.get_value(typeof(BDecalCfg), self._select_decal_id)
    if cfg then
      UIUtil.set_image(self._img_pringting_dynamic, cfg.icon, self:get_load_proxy())
    end
  end
  local angle = DIRECTION_ANGLES[self._cur_decal_direction] or 0
  self._img_pringting_dynamic.transform.localEulerAngles = Vector3(0, 0, -angle)
end

function M:get_cur_brush_mode()
  return self._cur_tab
end

function M:get_cur_list_view()
  if self._cur_tab ~= TAB_DECAL then
    return TAB_ROAD
  end
  if self._cur_decal_set_id > 0 then
    return DECAL_VIEW_DETAIL
  end
  return TAB_DECAL
end

function M:_refresh_name_display()
  if self._cur_tab == TAB_ROAD then
    local cfg = ExcelDataUtil.get_value(typeof(BRoadCfg), self._select_road_id)
    UIUtil.set_text(self._txt_road_name, cfg and cfg.name or "")
  else
    local cfg = ExcelDataUtil.get_value(typeof(BDecalCfg), self._select_decal_id)
    UIUtil.set_text(self._txt_road_name, cfg and cfg.name or "")
  end
end

function M:_refresh_printing_tips()
  if self._is_touch or not self.holder then
    return
  end
  local active = self._cur_tab == TAB_DECAL and self._select_decal_id > 0
  if active and InputManagerIns:is_joystick() then
    active = self.holder:is_scene_cursor_active()
  end
  self.holder:set_printing_tips_active(active)
end

function M:_on_controller_ui_change()
  self:_refresh_printing_tips()
end

function M:enter_scene_cursor_from_item()
  if not self.holder then
    return
  end
  self.holder:set_scene_cursor_active(true)
end

function M:_notify_refresh_brush()
  if self.holder and self.holder._terrain_panel then
    self.holder._terrain_panel:refresh_world_editor_settings()
  end
end

function M:_reset_operate_to_brush()
  local terrain_panel = self.holder and self.holder._terrain_panel
  if not terrain_panel or not terrain_panel:is_showing() then
    return
  end
  terrain_panel:refresh_mode_setting()
end

return M
