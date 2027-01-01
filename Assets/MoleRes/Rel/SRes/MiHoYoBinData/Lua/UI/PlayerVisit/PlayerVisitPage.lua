local M = G.Class("PlayerVisitPage", G.UIWindow)
local base = G.UIWindow
local player_visit_per_record_panel_cls = "UI/PlayerVisit/PlayerVisitPerRecordPanel"
local player_visit_info_panel_cls = "UI/PlayerVisit/PlayerVisitInfoPanel"
local PANEL_STATE_MANAGE = 0
local PANEL_STATE_SELECT_PHOTO = 1
local BTN_INNER_OFFSET_X = 34
local BTN_INNER_OFFSET_Y = 50

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PlayerVisit/PlayerVisitPage"
  self.config.type = EUIType.Page
  self._has_board_guid = false
end

function M:on_create()
  base.on_create(self)
  if not self._trans_per_record or not self._trans_visit_info then
    Logger.LogWarning("PlayerVisitPage: Required transforms are missing")
    return
  end
  self._player_visit_per_record_panel = self:add_panel(player_visit_per_record_panel_cls, self._trans_per_record)
  if self._player_visit_per_record_panel then
    self._player_visit_per_record_panel:set_active(true)
  end
  self._player_visit_info_panel = self:add_panel(player_visit_info_panel_cls, self._trans_visit_info)
  if self._player_visit_info_panel then
    self._player_visit_info_panel:set_active(false)
  end
end

function M:on_enable()
  base.on_enable(self)
  if not player_module then
    Logger.LogWarning("PlayerVisitPage: player_module is nil")
    return
  end
  self._player_uid = player_module:get_player_uid()
  if not self._player_uid then
    Logger.LogWarning("PlayerVisitPage: Failed to get player uid")
    return
  end
  self.guide_board_guid = self:get_extra_data()
  if CsPlayerVisitModuleUtil then
    CsPlayerVisitModuleUtil.SocialPlayerQueryMainlandPermissionReq(self._player_uid)
  end
  if self._player_visit_per_record_panel then
    self._player_visit_per_record_panel:refresh_ui()
  end
  self:_reset_panel_state()
  local extra_data = self:get_extra_data()
  local guid = extra_data and extra_data.guid
  self._has_board_guid = guid ~= nil and EntityUtil.is_valid(guid) and player_visit_module:is_upgrade_station()
  UIUtil.set_active(self._btn_switch_photo, false)
  UIUtil.set_active(self._btn_edit_note, self._has_board_guid)
  if self._has_board_guid then
    local entity = EntityUtil.get_entity(guid)
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity("PortSign", entity, entity)
    EntityUtil.hide_or_show_all_avatar(false, 0.1, true)
    self:_cancel_place_btn_timer()
    self._place_btn_timer = CsTimerManagerUtil.StartTimer(0.3, function()
      UIUtil.set_active(self._btn_switch_photo, true)
      self._place_btn_timer = nil
      self:place_btn_switch_photo_to_entity_bottom_left(guid)
    end)
  end
end

function M:on_disable()
  if self._player_visit_info_panel then
    self._player_visit_info_panel:set_active(false)
  end
  base.on_disable(self)
  self:_cancel_place_btn_timer()
  if self._has_board_guid then
    EntityUtil.hide_or_show_all_avatar(true, 0.1, true)
    CsGameplayUtilitiesCameraUtil.PopState("PortSign")
    self._has_board_guid = false
  end
  EventCenter.Broadcast(EventID.Performance.OnPlayerVisitPageEnd, nil)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.see_player_visit_detail, pack(self, self._see_player_visit_detail))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, pack(self, M._on_back_action))
  if self._btn_close then
    self:bind_callback(self._btn_close, function()
      self:close_self()
    end)
  end
  if self._btn_close_detail then
    self:bind_callback(self._btn_close_detail, function()
      if self._player_visit_info_panel then
        self._player_visit_info_panel:set_active(false)
      end
    end)
  end
  self:bind_callback(self._btn_edit_note, pack(self, M._on_btn_edit_note))
  self:bind_callback(self._btn_switch_photo, pack(self, M._on_btn_switch_photo))
end

function M:_on_back_action()
  if self._player_visit_info_panel and self._player_visit_info_panel.is_active then
    self._player_visit_info_panel:set_active(false)
    return
  end
  if self._btn_close and self._btn_close.gameObject.activeInHierarchy then
    self:close_self()
  end
end

function M:_see_player_visit_detail(data)
  local visitor_uid = data.uid
  local time = data.time
  if not visitor_uid then
    Logger.LogWarning("PlayerVisitPage: visitor_uid is nil")
    return
  end
  if not self._player_visit_info_panel then
    Logger.LogWarning("PlayerVisitPage: _player_visit_info_panel is nil")
    return
  end
  self._player_visit_info_panel:set_active(true)
  self._player_visit_info_panel:refresh_ui(visitor_uid, time)
end

function M:_cancel_place_btn_timer()
  if self._place_btn_timer then
    CsTimerManagerUtil.StopTimer(self._place_btn_timer)
    self._place_btn_timer = nil
  end
end

function M:_on_btn_edit_note()
  player_visit_module:open_edit_host_note_dialog()
end

function M:_on_btn_switch_photo()
  if player_visit_module:try_block_station_poster_with_tip() then
    return
  end
  self:open_select_photo()
end

function M:open_select_photo()
  self._state_panel:SetState(PANEL_STATE_SELECT_PHOTO)
  self._player_visit_select_photo_panel:change_state(EUIState.Show)
end

function M:close_select_photo()
  self:_reset_panel_state()
end

function M:_reset_panel_state()
  if self._player_visit_info_panel then
    self._player_visit_info_panel:set_active(false)
  end
  self._player_visit_select_photo_panel:change_state(EUIState.Hide)
  self._state_panel:SetState(PANEL_STATE_MANAGE)
end

function M:place_btn_switch_photo_to_entity_bottom_left(guid)
  if not guid or not EntityUtil.is_valid(guid) then
    return
  end
  local bounds = CsUIUtil.GetEntityBoundsByGuid(guid)
  local extents = bounds.extents
  if extents.x <= 0 and 0 >= extents.y and 0 >= extents.z then
    return
  end
  local main_camera = CsGameplayUtilitiesCameraUtil.GetMainCamera()
  if is_null(main_camera) then
    return
  end
  local bmin, bmax = bounds.min, bounds.max
  local xs, ys, zs = {
    bmin.x,
    bmax.x
  }, {
    bmin.y,
    bmax.y
  }, {
    bmin.z,
    bmax.z
  }
  local min_screen_x, min_screen_y
  for i = 1, 2 do
    for j = 1, 2 do
      for k = 1, 2 do
        local sp = main_camera:WorldToScreenPoint(Vector3(xs[i], ys[j], zs[k]))
        if 0 < sp.z then
          min_screen_x = min_screen_x and math.min(min_screen_x, sp.x) or sp.x
          min_screen_y = min_screen_y and math.min(min_screen_y, sp.y) or sp.y
        end
      end
    end
  end
  if not min_screen_x then
    return
  end
  local btn_rect = self._btn_switch_photo.transform
  local parent_rect = btn_rect.parent
  local btn_size = btn_rect.rect.size
  local half_w = btn_size.x * 0.5
  local half_h = btn_size.y * 0.5
  local sx = math.max(half_w, math.min(Screen.width - half_w, min_screen_x + BTN_INNER_OFFSET_X))
  local sy = math.max(half_h, math.min(Screen.height - half_h, min_screen_y + BTN_INNER_OFFSET_Y))
  local screen_point = Vector2(sx, sy)
  local success, local_point = RectTransformUtility.ScreenPointToLocalPointInRectangle(parent_rect, screen_point, UIManagerInstance.ui_camera)
  if success then
    btn_rect.anchoredPosition = local_point
  end
end

return M
