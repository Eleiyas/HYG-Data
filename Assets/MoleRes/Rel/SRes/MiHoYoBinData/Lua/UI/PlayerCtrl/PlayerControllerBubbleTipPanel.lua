local M = G.Class("PlayerControllerBubbleTipPanel", G.UIPanel)
local base = G.UIPanel
local delay_show_tip_after_move = 0.2

local function set_state_if_changed(state_group, state)
  if state_group.CurState ~= state then
    state_group:SetState(state)
  end
end

function M:init()
  base.init(self)
  self.rect_utility = CS.UnityEngine.RectTransformUtility
  self._feast_hint_order = overhead_hint_module.overhead_hint_order.feast_food_mark
  self._feast_hint_item_cls_name = "UI/OverheadHint/FeastFoodMarkHintItem"
  self._feast_distance = -1
  self._feast_height = nil
  self._feast_offset_x = 0
  self._feast_offset_y = 0
  self._tbl_feast_hint_item_cache = {}
  self._tbl_cur_feast_hint_item = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._tip_trans = UIUtil.find_trans(self._tip, "")
  self._tip_rect_trans = UIUtil.find_rect_trans(self._tip, "")
  self._plant_tip_trans = UIUtil.find_trans(self._plant_tip, "")
  self._plant_tip_rect_trans = UIUtil.find_rect_trans(self._plant_tip, "")
  self._local_pos = Vector3.zero
  self._plant_local_pos = Vector3.zero
  self._player_move_delay = 0
  UIUtil.set_active(self._tip, false)
  UIUtil.set_active(self._plant_tip, false)
end

function M:on_enable()
  base.on_enable(self)
  self._main_camera = Camera.main
  self._ui_camera = UIManagerInstance.ui_camera
  self._player_move_delay = 0
  self:refresh()
  self:refresh_feast_hint()
end

function M:on_disable()
  base.on_disable(self)
  self._target = nil
  self._plant_target_guid = nil
  self._plant_target_config_id = nil
  self:remove_all_feast_hint()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaShowPlantInfo, function(guid)
    self._plant_target_bounds = nil
    self._plant_target_info = EntityUtil.get_plant_info_by_guid(guid)
    self._plant_target_config_id = EntityUtil.get_cfg_id_by_guid(guid)
    self._plant_target_guid = guid
    self._need_refresh = true
  end)
  self:add_evt_listener(EventID.LuaHidePlantInfo, function(guid)
    self:_reset_plant_target()
  end)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:update(deltaTime)
  self:_inner_refresh()
  self:update_tip_pos(deltaTime)
  self:update_plant_tip_pos(deltaTime)
end

function M:_add_ui_listener()
  self:add_lua_listener(lua_event_module.event_type.interaction_list_refresh, function()
    self._need_refresh = true
  end)
end

function M:refresh()
  self._need_refresh = true
end

function M:_inner_refresh()
  if self._need_refresh then
    self._need_refresh = false
    local ui_cfg = self:get_extra_data()
    if ui_cfg == nil or ui_cfg.ability == nil or ui_cfg.ability == false or CsGameManagerUtil.headPickBubble then
      UIUtil.set_active(self.game_obj, false)
      return
    end
    UIUtil.set_active(self.game_obj, true)
    local pick_data = player_controller_module:get_pick_data()
    if pick_data and pick_data.entity and is_null(pick_data.entity) == false and pick_data.entity.IsValid and CsGameplayUtilitiesNpcDailyEventUtil.IsEntityFeastFood(pick_data.entity.Guid) then
      return
    end
    if pick_data and is_null(self._plant_target_guid) then
      UIUtil.set_active(self._locked_obj, pick_data.is_locked)
      local target = pick_data.entity
      if is_null(target) == false and target.IsValid and not item_module:is_flower_plant_item(target.ConfigId) then
        self._target = target
        self._target_bounds = nil
        local tool_tip_name = self:_get_tip_name(self._target.ConfigId)
        if tool_tip_name then
          UIUtil.set_text(self._item_name, tool_tip_name)
        else
          UIUtil.set_text(self._item_name, self._target:GetDisplayName())
        end
        if is_null(self._target.data) == false and is_null(self._target.data.count) == false and self._target.data.count > 1 then
          UIUtil.set_active(self._item_num_root, true)
          UIUtil.set_text(self._txt_num, item_module:get_item_num_str(self._target.data.count))
        else
          UIUtil.set_active(self._item_num_root, false)
        end
      else
        self:_reset_target()
      end
      self:_reset_plant_target()
    elseif is_null(self._plant_target_guid) == false then
      self:_reset_target()
      UIUtil.set_text(self._txt_plant_name, EntityUtil.get_display_name_by_guid(self._plant_target_guid))
      if item_module:is_flower_plant_item(self._plant_target_config_id) then
        if task_module:task_is_finish(7028) and level_module:cur_level_is_main() then
          local flower_info = EntityUtil.get_flower_info_by_guid(self._plant_target_guid)
          local guest_count = flower_info and flower_info.GuestUidList.Count or 0
          local water_state = 1
          if flower_info and flower_info.IsWateredToday then
            local water_source_mask = flower_info.WaterSourceMask or 0
            local has_npc_water = water_source_mask & 1 << FlowerWaterSourceType.Npc ~= 0
            if has_npc_water then
              water_state = 0 < guest_count and 4 or 5
            else
              water_state = 0 < guest_count and 3 or 2
            end
          end
          set_state_if_changed(self._state_change_group_plant_tip, 5)
          set_state_if_changed(self._state_group_flower_watering, water_state)
          local progress_text = ""
          if 0 < guest_count then
            local guest_table = CsExcelDataUtil.GetTable(typeof(CS.miHoYo.HYG.ExcelData.BFlowerGuestWaterParticipCfgTable))
            local guest_limit = not (not guest_table or guest_table.__empty) and guest_table.RowsLength or 0
            progress_text = tostring(guest_count) .. "/" .. (0 < guest_limit and tostring(guest_limit) or "--")
          end
          UIUtil.set_text(self._txt_flower_water_progress, progress_text)
        else
          set_state_if_changed(self._state_group_flower_watering, 0)
          set_state_if_changed(self._state_change_group_plant_tip, 1)
        end
      elseif self._plant_target_info then
        set_state_if_changed(self._state_group_flower_watering, 0)
        if self._plant_target_info.SeedConfigId == 0 then
          set_state_if_changed(self._state_change_group_plant_tip, 1)
        else
          local crop_config = self:_get_crop_config(self._plant_target_info.SeedConfigId)
          if crop_config then
            local config_id = EntityUtil.get_cfg_id_by_guid(self._plant_target_guid)
            local current_round = self._plant_target_info.Round
            local total_round = crop_config.growthround
            local matured = self:_is_crop_matured(crop_config, config_id)
            local remain_time = 0
            if matured then
              set_state_if_changed(self._state_change_group_plant_tip, 0)
            else
              remain_time = self:_get_crop_remain_time(crop_config, config_id, current_round)
              if remain_time == 0 then
                set_state_if_changed(self._state_change_group_plant_tip, 1)
              else
                set_state_if_changed(self._state_change_group_plant_tip, 2)
                UIUtil.set_text_by_id(self._txt_plant_remain_time, "CropManager_Time_day", tostring(remain_time))
              end
            end
            UIUtil.set_text_by_id(self._txt_plant_round, "CropManager_Information_Round", tostring(current_round + 1) .. "/" .. tostring(total_round))
          else
            self:_reset_plant_target()
          end
        end
      else
        set_state_if_changed(self._state_group_flower_watering, 0)
      end
    else
      self:_reset_target()
      self:_reset_plant_target()
    end
  end
end

function M:_get_tip_name(item_id)
  local cfg = ExcelDataUtil.get_value(typeof(BTooltipCfg), item_id)
  if cfg then
    return cfg.tooltipname
  end
  return nil
end

function M:_get_crop_config(seed_id)
  local cfg = ExcelDataUtil.get_value(typeof(BCropPlantCfg), seed_id)
  return cfg
end

function M:_is_crop_matured(crop_config, config_id)
  if not crop_config or not config_id then
    return false
  end
  if crop_config.fruitplantidlist then
    for i = 0, crop_config.fruitplantidlistLength do
      local planet_config_id = crop_config:fruitplantidlist(i)
      if planet_config_id == config_id then
        return true
      end
    end
  end
  return false
end

function M:_get_crop_remain_time(crop_config, config_id, current_round)
  if not crop_config or not config_id then
    return 0
  end
  if current_round == 0 then
    for i = 0, crop_config.stageseedlingidlistLength do
      if crop_config:stageseedlingidlist(i) == config_id then
        return crop_config.stageseedlingidlistLength - i
      end
    end
  else
    for i = 0, crop_config.nonfirstroundseedlingidlistLength do
      if crop_config:nonfirstroundseedlingidlist(i) == config_id then
        return crop_config.nonfirstroundseedlingidlistLength - i
      end
    end
  end
  return 0
end

function M:_reset_target()
  self._target = nil
  self._target_bounds = nil
  UIUtil.set_text(self._item_name, "")
  self:_set_obj_active(self._tip, false)
end

local BOUNDS_DEGENERATE_SQR_THRESHOLD = 1.0E-6

local function is_bounds_degenerate(bounds)
  return bounds == nil or bounds.size.sqrMagnitude < BOUNDS_DEGENERATE_SQR_THRESHOLD
end

function M:_reset_plant_target()
  self._plant_target_guid = nil
  self._plant_target_info = nil
  self._plant_target_config_id = nil
  self._plant_target_bounds = nil
  set_state_if_changed(self._state_group_flower_watering, 0)
  UIUtil.set_text(self._txt_plant_name, "")
  self:_set_obj_active(self._plant_tip, false)
end

function M:update_tip_pos(deltaTime)
  if is_null(self._target) or not self._target.IsValid then
    self:_set_obj_active(self._tip, false)
    return
  end
  if is_null(self._main_camera) then
    self._main_camera = Camera.main
    self:_set_obj_active(self._tip, false)
    return
  end
  if is_null(self._ui_camera) then
    self._ui_camera = UIManagerInstance.ui_camera
    self:_set_obj_active(self._tip, false)
    return
  end
  if player_controller:is_player_moving() then
    self:_set_obj_active(self._tip, false)
    self._player_move_delay = delay_show_tip_after_move
  else
    self._player_move_delay = self._player_move_delay - deltaTime
    if self._player_move_delay > 0 then
      return
    end
    local pos = self._target:GetPosition()
    self:_set_obj_active(self._tip, true)
    if is_bounds_degenerate(self._target_bounds) and self._target:IsMainObjectInstantiated() then
      local bounds = CsUIUtil.GetEntityBounds(self._target)
      if not is_bounds_degenerate(bounds) then
        self._target_bounds = bounds
        local size = bounds.size
        self._target_size = Vector3(0, size.y / 2, 0)
        self._target_center_diff = bounds.center - pos
        self._target_center_diff.x = 0
        self._target_center_diff.z = 0
      end
    end
    local world_pos
    if not is_bounds_degenerate(self._target_bounds) then
      world_pos = self._target_center_diff + self._target_size + pos
    else
      world_pos = pos
    end
    local ux, uy = UIUtil.world_to_ui(world_pos.x, world_pos.y, world_pos.z)
    self._local_pos:Set(ux, uy + self._tip_rect_trans.sizeDelta.y / 2, 0)
    self._tip_trans.localPosition = self._local_pos
  end
end

function M:update_plant_tip_pos(deltaTime)
  if is_null(self._plant_target_guid) then
    self:_set_obj_active(self._plant_tip, false)
    return
  end
  if not EntityUtil.is_valid(self._plant_target_guid) then
    self:_set_obj_active(self._plant_tip, false)
    self:_reset_plant_target()
    return
  end
  if is_null(self._main_camera) then
    self._main_camera = Camera.main
    self:_set_obj_active(self._plant_tip, false)
    return
  end
  if is_null(self._ui_camera) then
    self._ui_camera = UIManagerInstance.ui_camera
    self:_set_obj_active(self._plant_tip, false)
    return
  end
  if player_controller:is_player_moving() then
    self:_set_obj_active(self._plant_tip, false)
    self._player_move_delay = delay_show_tip_after_move
  else
    self._player_move_delay = self._player_move_delay - deltaTime
    if self._player_move_delay > 0 then
      return
    end
    local is_get_pos, x, y, z = EntityUtil.try_get_entity_position_by_guid(self._plant_target_guid)
    if is_get_pos then
      local pos = {
        x = x,
        y = y,
        z = z
      }
      self:_set_obj_active(self._plant_tip, true)
      if self._plant_target_bounds == nil or self._plant_target_bounds.center == Vector3.zero then
        local bounds = CsUIUtil.GetEntityBoundsByGuid(self._plant_target_guid)
        self._plant_target_bounds = bounds
        local size = bounds.size
        self._plant_target_size = Vector3(0, size.y / 4, 0)
        self._plant_target_center_diff = bounds.center - pos
        self._plant_target_center_diff.x = 0
        self._plant_target_center_diff.z = 0
      end
      if self._plant_target_bounds and self._plant_target_bounds.center ~= Vector3.zero then
        local world_pos = self._plant_target_center_diff + self._plant_target_size + pos
        local ux, uy = UIUtil.world_to_ui(world_pos.x, world_pos.y, world_pos.z)
        self._plant_local_pos:Set(ux, uy + self._plant_tip_rect_trans.sizeDelta.y, 0)
        self._plant_tip_trans.localPosition = self._plant_local_pos
      else
        local world_pos = pos
        local ux, uy = UIUtil.world_to_ui(world_pos.x, world_pos.y, world_pos.z)
        self._plant_local_pos:Set(ux, uy + self._plant_tip_rect_trans.sizeDelta.y, 0)
        self._plant_tip_trans.localPosition = self._plant_local_pos
      end
    end
  end
end

function M:_set_obj_active(game_obj, active)
  if is_null(game_obj) == false and game_obj.activeInHierarchy ~= active then
    UIUtil.set_active(game_obj, active)
  end
end

function M:on_feast_food_detail_state_changed(state_data)
  if is_null(state_data) or is_null(self._tbl_cur_feast_hint_item) then
    return
  end
  local cls = self._tbl_cur_feast_hint_item[state_data.guid]
  if cls then
    cls:set_detail_visible(state_data.isInDistance)
  end
end

function M:on_feast_food_selection_changed()
  self:refresh_feast_hint()
end

function M:on_loading_state_changed(is_loading)
  if is_loading then
    self:remove_all_feast_hint()
  else
    self:refresh_feast_hint()
  end
end

function M:_get_feast_food_guids()
  local cs_list = CsGameplayUtilitiesNpcDailyEventUtil.GetFeastFoodGuidList()
  if is_null(cs_list) then
    return nil
  end
  return list_to_table(cs_list)
end

function M:refresh_feast_hint()
  local remove_guids = {}
  self._tbl_cur_feast_hint_item = self._tbl_cur_feast_hint_item or {}
  if not GameSceneUtility.IsCurrentScenePlayerHome() then
    self:remove_all_feast_hint()
    return
  end
  local new_guids = self:_get_feast_food_guids() or {}
  for guid, _ in pairs(self._tbl_cur_feast_hint_item) do
    if not table.contains(new_guids, guid) then
      table.insert(remove_guids, guid)
    end
  end
  for _, guid in ipairs(remove_guids) do
    self:remove_feast_hint_item(guid)
  end
  for _, guid in ipairs(new_guids) do
    if not self._tbl_cur_feast_hint_item[guid] then
      local item_cls = self:add_feast_hint_item(guid)
      if item_cls then
        item_cls:refresh(guid)
      end
    end
  end
end

function M:add_feast_hint_item(guid)
  if self._tbl_cur_feast_hint_item == nil then
    self._tbl_cur_feast_hint_item = {}
  end
  if not EntityUtil.is_valid(guid) then
    return
  end
  local is_player = EntityUtil.is_player(guid)
  if is_player and not EntityUtil.is_authority_ready(guid) then
    return
  end
  local cls = self._tbl_cur_feast_hint_item[guid]
  if cls == nil then
    cls = self:_get_feast_hint_item()
    self._tbl_cur_feast_hint_item[guid] = cls
    if cls and cls.game_obj and not is_null(cls.game_obj) then
      UIUtil.set_active(cls.game_obj, true)
    end
    overhead_hint_module:add_overhand_hint_set_offset_by_guid(guid, self._feast_hint_order, cls.trans, self._feast_distance, self._feast_offset_x, self._feast_offset_y, self._feast_height)
  end
  return cls
end

function M:remove_feast_hint_item(guid)
  local cls = self._tbl_cur_feast_hint_item and self._tbl_cur_feast_hint_item[guid] or nil
  if cls == nil then
    return
  end
  overhead_hint_module:remove_overhand_hint(guid, self._feast_hint_order)
  self._tbl_cur_feast_hint_item[guid] = nil
  table.insert(self._tbl_feast_hint_item_cache, cls)
  if cls.on_hint_remove then
    cls:on_hint_remove()
  end
end

function M:_get_feast_hint_item()
  if #self._tbl_feast_hint_item_cache <= 0 then
    local obj = UIUtil.load_prefab_set_parent(self._trans_dining_bubble, self.trans)
    UIUtil.set_active(obj, true)
    return self:add_panel(self._feast_hint_item_cls_name, obj.transform)
  end
  local cls = self._tbl_feast_hint_item_cache[1]
  table.remove(self._tbl_feast_hint_item_cache, 1)
  if cls and cls.game_obj and not is_null(cls.game_obj) then
    UIUtil.set_active(cls.game_obj, true)
  end
  return cls
end

function M:remove_all_feast_hint()
  table.clear_table(self._tbl_cur_feast_hint_item, pack(self, M.remove_feast_hint_item))
end

return M
