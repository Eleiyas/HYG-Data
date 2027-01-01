local M = G.Class("WorldEditorEntityItem", G.UIBase)
local base = G.UIBase
local TrackingPointStateMap = {
  [tracking_module.tracking_point_style.main_task] = 1,
  [tracking_module.tracking_point_style.npc] = 2,
  [tracking_module.tracking_point_style.feature] = 0,
  [tracking_module.tracking_point_style.feature_and_icon] = 0
}

function M:init()
  base.init(self)
  self._is_pointer_down = false
  self._pointer_click_frame = -1
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:_add_ui_listener()
  self.binder:BindViewCallback(self.trans, EventTriggerType.PointerDown, pack(self, M._on_pointer_down))
  self.binder:BindViewCallback(self.trans, EventTriggerType.PointerUp, pack(self, M._on_pointer_up))
  self.binder:BindViewCallback(self.trans, EventTriggerType.BeginDrag, pack(self, M._on_begin_drag))
  self.binder:BindViewCallback(self.trans, EventTriggerType.Drag, pack(self, M._on_drag))
  self.binder:BindViewCallback(self.trans, EventTriggerType.EndDrag, pack(self, M._on_end_drag))
  self.binder:BindViewCallback(self.trans, EventTriggerType.Scroll, pack(self, M._on_scroll))
  self:_bind_navi_submit()
end

function M:_bind_navi_submit()
  local btn = self.game_obj:GetComponent(typeof(ButtonEx))
  if is_null(btn) then
    Logger.LogError("[WorldEditorEntityItem] 家具格子上无ButtonEx")
    return
  end
  btn.onClick:AddListener(function()
    self:_on_navi_submit()
  end)
end

function M:_on_navi_submit()
  if self._pointer_click_frame == Time.frameCount then
    return
  end
  if self._extra_data == nil or RuntimeWorldEditor.Current == nil then
    return
  end
  local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  if handler.editCtrl.IsHoldSessionActive then
    return
  end
  if handler:UIGetDisplayData(self._extra_data).configId == 0 then
    return
  end
  local data = handler:UIGetGroupLastEntity(self._extra_data)
  if data.source == world_editor_module.edit_entity_source.limbo or data.source == world_editor_module.edit_entity_source.scene then
    local entity_put_type = self:_get_entity_put_type(data.entityData.ConfigId)
    self:_check_change_edit_mode(data.entityData.ConfigId)
    if entity_put_type == 800 then
      handler.editCtrl:TryPlaceDataContainerEntityFromLimbo(data.entityData.Guid)
    else
      handler.editCtrl:BeginHoldEntityFromLimbo(data.entityData.Guid)
    end
  elseif data.source == world_editor_module.edit_entity_source.inventory then
    local entity_put_type = self:_get_entity_put_type(data.itemData.ConFigID)
    self:_check_change_edit_mode(data.itemData.ConFigID)
    if entity_put_type == 800 then
      handler.editCtrl:TryPlaceDataContainerEntityFromInventory(data.itemData.GUID, 1, entity_put_type)
    elseif handler.editCtrl:BeginHoldEntityFromInventory(data.itemData.GUID, entity_put_type, 1) then
      AudioManagerIns:post_event_by_cfg(UEvent.Furniture_PickUp)
    end
  end
end

function M:refresh_view()
  local index = self._extra_data
  local has_data = index ~= nil
  self:set_active(has_data)
  if not has_data then
    return
  end
  local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
  local dd = handler:UIGetDisplayData(index)
  if dd.configId == 0 then
    self:set_active(false)
    return
  end
  local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), dd.configId)
  if item_cfg then
    UIUtil.set_image(self._icon, item_cfg.icon, self:get_load_proxy())
  end
  UIUtil.set_text(self._txt_num, dd.count)
  local lv1_tab_info = self.holder:get_select_lv1_tab_info()
  UIUtil.set_active(self._trans_drop_tag, lv1_tab_info.id == nil)
  UIUtil.set_active(self._trans_dyeing_icon, dd.isDyeing)
  UIUtil.set_active(self._trans_time_count, dd.isTimeLimit)
  UIUtil.set_active(self._trans_applied, false)
  UIUtil.set_active(self._trans_submit_tag, false)
  if dd.isNpcOwned and dd.npcCfgId ~= 0 then
    UIUtil.set_active(self._trans_npc_icon, true)
    local logic_data = CsNPCManagerUtil.GetNPCLogicDataByConfigId(dd.npcCfgId)
    if logic_data then
      npc_module:set_npc_icon_by_id(self._img_npcicon, logic_data.ConfigId, self:get_load_proxy(), false)
    end
  else
    UIUtil.set_active(self._trans_npc_icon, false)
  end
  self:_refresh_tracking_point_state(dd.configId)
end

function M:_on_pointer_down(evt)
  if evt.button ~= 0 then
    return
  end
  if self._is_pointer_down then
    self:_on_pointer_up(evt)
  end
  self._is_dragging = false
  self._is_pointer_down = true
  self._create_new_entity = false
end

function M:_on_begin_drag(evt)
  if evt.button ~= 0 then
    return
  end
  self._is_dragging = true
  self.holder:on_entity_item_begin_drag(evt)
end

function M:_on_drag(evt)
  if evt.button ~= 0 then
    return
  end
  if not self._create_new_entity then
    self.holder:on_entity_item_drag(evt)
    local check_area = self.holder:get_check_drag_area_trans()
    if not RectTransformUtility.RectangleContainsScreenPoint(check_area, evt.position, UIManagerInstance.ui_camera) then
      self._create_new_entity = true
      local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
      local data = handler:UIGetGroupLastEntity(self._extra_data)
      if data.source == world_editor_module.edit_entity_source.limbo or data.source == world_editor_module.edit_entity_source.scene then
        local entity_put_type = self:_get_entity_put_type(data.entityData.ConfigId)
        self:_check_change_edit_mode(data.entityData.ConfigId)
        handler.editCtrl:BeginHoldEntityFromLimbo(data.entityData.Guid)
      elseif data.source == world_editor_module.edit_entity_source.inventory then
        local entity_put_type = self:_get_entity_put_type(data.itemData.ConFigID)
        self:_check_change_edit_mode(data.itemData.ConFigID)
        handler.editCtrl:BeginHoldEntityFromInventory(data.itemData.GUID, entity_put_type, 1)
        AudioManagerIns:post_event_by_cfg(UEvent.Furniture_PickUp)
      end
      self.holder:on_entity_item_end_drag(evt)
    end
  end
end

function M:_on_pointer_up(evt)
  if evt.button ~= 0 then
    return
  end
  self._is_pointer_down = false
  self._pointer_click_frame = Time.frameCount
  if not self._create_new_entity and evt.button == 0 and not self._is_dragging then
    local handler = RuntimeWorldEditor.Current.eicEntityEditHandler
    local data = handler:UIGetGroupLastEntity(self._extra_data)
    if data.source == world_editor_module.edit_entity_source.limbo or data.source == world_editor_module.edit_entity_source.scene then
      local entity_put_type = self:_get_entity_put_type(data.entityData.ConfigId)
      local ray = CsGameplayUtilitiesCameraUtil.GetMainCamera():ViewportPointToRay(Vector3(0.5, 0.5, 0))
      self:_check_change_edit_mode(data.entityData.ConfigId)
      if entity_put_type == 800 then
        handler.editCtrl:TryPlaceDataContainerEntityFromLimbo(data.entityData.Guid)
      else
        handler.editCtrl:BeginHoldEntityFromLimbo(data.entityData.Guid, ray)
        handler.editCtrl:EndHold(CsGameplayUtilitiesCameraUtil.GetMainCamera(), ray)
      end
    elseif data.source == world_editor_module.edit_entity_source.inventory then
      local entity_put_type = self:_get_entity_put_type(data.itemData.ConFigID)
      local ray = CsGameplayUtilitiesCameraUtil.GetMainCamera():ViewportPointToRay(Vector3(0.5, 0.5, 0))
      self:_check_change_edit_mode(data.itemData.ConFigID)
      if entity_put_type == 800 then
        handler.editCtrl:TryPlaceDataContainerEntityFromInventory(data.itemData.GUID, 1, entity_put_type)
      else
        handler.editCtrl:BeginHoldEntityFromInventory(data.itemData.GUID, entity_put_type, 1, ray)
        handler.editCtrl:EndHold(CsGameplayUtilitiesCameraUtil.GetMainCamera(), ray)
      end
    end
  end
end

function M:_on_end_drag(evt)
  if evt.button ~= 0 then
    return
  end
  if not self._create_new_entity then
    self.holder:on_entity_item_end_drag(evt)
  end
end

function M:_on_scroll(evt)
  self.holder:on_entity_item_scroll(evt)
end

function M:_check_change_edit_mode(config_id)
  local entity_put_type = GameplayUtilities.Furniture.GetEntityTypeFromClassification(config_id)
  local entity_cfg
  if entity_put_type and entity_put_type ~= 0 then
    entity_cfg = BEntityCfg.GetConfig(config_id, entity_put_type)
  end
  entity_cfg = entity_cfg or BEntityCfg.GetConfig(config_id)
  self.holder.holder:set_ceiling_edit_mode(entity_cfg.placecfgid == 203)
end

function M:_get_entity_put_type(config_id)
  local entity_put_type = GameplayUtilities.Furniture.GetEntityTypeFromClassification(config_id)
  if not entity_put_type or entity_put_type == 0 then
    local entity_cfg = BEntityCfg.GetConfig(config_id)
    entity_put_type = entity_cfg.type
  end
  return entity_put_type
end

function M:_refresh_tracking_point_state(config_id)
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  local is_show_point = self:_is_feast_tracking(tracking_data) and level_module:cur_level_is_player_house() and tracking_module:is_show_tracking_point_by_item_id(config_id, tracking_data, true)
  UIUtil.set_active(self._obj_tracking_point, is_show_point)
  if is_show_point then
    local style = tracking_module:get_tracking_point_style(tracking_data.track_type, tracking_data.source_type, tracking_data.source_id)
    self._ui_state_group_hint_type:SetState(TrackingPointStateMap[style] or 0)
  end
end

function M:_is_feast_tracking(tracking_data)
  if is_null(tracking_data) then
    return false
  end
  if tracking_data.track_type ~= tracking_module.track_type.memo or tracking_data.source_type ~= tracking_module.data_source_type.npc_daily_event then
    return false
  end
  local npc_id, affair_id = CsNpcGrowthModuleUtil.Unpack(tracking_data.source_id)
  return affair_id == HYGConstants.Cfg.Npc.FeastAffairID
end

return M
