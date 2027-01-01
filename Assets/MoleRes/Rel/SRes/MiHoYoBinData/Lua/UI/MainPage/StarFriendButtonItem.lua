local M = G.Class("StarFriendButtonItem", G.UIPanel)
local base = G.UIPanel
local radius_offset = 0.86
local display_phase = {
  hidden = 0,
  showing = 1,
  visible = 2,
  hiding = 3
}

function M:init()
  base.init(self)
  self._is_close = false
  self._star_data = nil
  self._curr_star_guid = nil
  self._star_pos = nil
  self.main_camera = nil
  self._screen_width = nil
  self._screen_height = nil
  self._canvas_scale = nil
  self._canvas_size = nil
  self._sphere_world_radius = nil
  self._sphere_radius_guid = nil
  self._star_ui_right_pos = nil
  self._star_ui_center_pos = nil
  self._resolved_layout = nil
  self._plant_btn_rect_transform = nil
  self._look_star_field_btn_padding = Vector2(150, 0)
  self._curr_side = 0
  self._display_phase = display_phase.hidden
  self._requested_visible = false
  self._has_valid_anchor = false
  self._skip_exit_refresh = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  if self._display_phase == display_phase.hidden then
    self:_set_canvas_visible(false)
  end
end

function M:update(deltaTime)
  self:_refresh_display_state()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:exit_anim_call_back()
  base.exit_anim_call_back(self)
  self._display_phase = display_phase.hidden
  if self._skip_exit_refresh then
    self._skip_exit_refresh = false
    return
  end
  self:_refresh_display_state()
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
  self._display_phase = display_phase.visible
  self:_refresh_display_state()
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_look_star_field, pack(self, M._on_btn_look_star_field))
  self:bind_callback(self._btn_star_etiquette, pack(self, M._on_btn_star_etiquette))
end

function M:_on_btn_look_star_field()
  if self.is_active then
    local player_info = CsFriendPlanetManagerUtil.GetPlayerInfoByPlanetGuid(self._curr_star_guid)
    if not_null(player_info) then
      star_friend_module:open_star_friend_info_page(player_info.Uid)
    end
  end
end

function M:_on_btn_star_etiquette()
  if self.is_active then
    if self._curr_star_guid ~= nil then
      local cfg_id = EntityUtil.get_cfg_id_by_guid(self._curr_star_guid)
      EventCenter.Broadcast(EventID.OnEntityTrackingCompleted, cfg_id)
    end
    star_etiquette_module:open_sign_up_page()
  end
end

function M:on_y_press()
  if self:can_interact() then
    if self:_is_secret_santa_target(self._star_data) then
      self:_on_btn_star_etiquette()
    else
      self:_on_btn_look_star_field()
    end
  end
end

function M:show()
  self._requested_visible = true
  self:_refresh_display_state()
end

function M:hide()
  self._requested_visible = false
  self:_refresh_display_state()
end

function M:sync_target(data)
  self._star_data = data
  if is_null(data) then
    self._curr_star_guid = nil
    self._last_is_key_mouse = nil
    self._static_text_set = nil
    UIUtil.set_active(self._obj_star_etiquette, false)
    self._has_valid_anchor = false
    self._requested_visible = false
    self:_force_hidden_immediately()
    return
  end
  self:refresh(data)
  self._requested_visible = true
  self:_refresh_display_state()
end

function M:refresh(data)
  if is_null(data) then
    return
  end
  local is_secret_santa = self:_is_secret_santa_target(data)
  if is_secret_santa then
    self._friend_buttons_hidden = true
    UIUtil.set_active(self._trans_key_mouse_btn, false)
    UIUtil.set_active(self._btn_look_star_field, false)
  elseif self._friend_buttons_hidden then
    self._friend_buttons_hidden = false
    self:check_adaptive()
  end
  UIUtil.set_active(self._obj_star_etiquette, is_secret_santa)
  local is_key_mouse = InputManagerIns:is_key_mouse()
  if self._last_is_key_mouse ~= is_key_mouse then
    self._last_is_key_mouse = is_key_mouse
    if is_secret_santa then
      UIUtil.set_active(self._trans_star_key, is_key_mouse)
    end
  end
  if is_secret_santa then
    local state = 3
    if CsSecretSantaModuleUtil.IsSubmitPhase() then
      state = CsSecretSantaModuleUtil.CanSubmitGift() and 1 or 2
    end
    self._state_star_etiquette:SetState(state)
    if self._curr_star_guid ~= data.guid then
      UIUtil.set_active(self._obj_tags, false)
      self._curr_star_guid = data.guid
      self._last_is_key_mouse = nil
      UIUtil.set_text_by_id(self._txt_starname, "SantaStar_Tab_01")
    end
    return
  end
  if not self._static_text_set then
    self._static_text_set = true
    if self._btn_txt then
      UIUtil.set_text_by_id(self._btn_txt, "Planet_Check")
    end
    if self._txt_interactname then
      UIUtil.set_text_by_id(self._txt_interactname, "Planet_Check")
    end
  end
  if self._curr_star_guid ~= data.guid then
    local curr_star_info = CsFriendPlanetManagerUtil.GetPlayerInfoByPlanetGuid(data.guid)
    if is_null(curr_star_info) then
      return
    end
    self._curr_star_guid = data.guid
    UIUtil.set_text_by_id(self._txt_starname, "RoadName", curr_star_info.MainlandName)
    local title = self:_get_star_friend_title(curr_star_info)
    if title and title ~= "" then
      UIUtil.set_active(self._obj_tags, true)
      UIUtil.set_text(self._txt_star_friend_btn_tag, title)
    else
      UIUtil.set_active(self._obj_tags, false)
    end
  end
end

function M:_is_secret_santa_target(data)
  return data and data.action_type == InteractShowType.SecretSanta
end

function M:_refresh_display_state()
  if self._is_play_anim then
    return
  end
  local layout = self:_resolve_target_layout()
  local should_show = self._requested_visible and layout ~= nil
  if self._display_phase == display_phase.hidden then
    if not should_show then
      self._has_valid_anchor = false
      self:_set_canvas_visible(false)
      if self.is_active then
        self:_force_hidden_immediately()
      end
      return
    end
    self:_apply_layout(layout)
    if self.is_active then
      self:_force_hidden_immediately()
    end
    self:_begin_show()
    return
  end
  if self._display_phase == display_phase.showing or self._display_phase == display_phase.hiding then
    return
  end
  if not should_show then
    self:_begin_hide()
    return
  end
  if layout.side ~= self._curr_side then
    self:_begin_hide()
    return
  end
  self:_apply_layout(layout)
end

function M:_resolve_target_layout()
  if not self._requested_visible or is_null(self._star_data) then
    return nil
  end
  local guid = self._star_data.guid
  local is_get, x, y, z = EntityUtil.try_get_entity_position_by_guid(guid)
  if not is_get then
    return nil
  end
  if not self._star_pos then
    self._star_pos = Vector3(0, 0, 0)
  end
  self._star_pos:Set(x, y, z)
  local camera = self:_get_main_camera()
  local star_viewport_pos = camera:WorldToViewportPoint(self._star_pos)
  local canvas_scale = UIManagerInstance:get_canvas().scaleFactor
  local canvas_size = UIManagerInstance:get_canvas_size()
  local indent = UIManagerInstance:get_indent()
  local sphere_world_radius = self:_get_get_current_plant_scale(guid)
  if not sphere_world_radius or sphere_world_radius <= 0 then
    return nil
  end
  local screen_width = Screen.width / canvas_scale
  local screen_height = Screen.height / canvas_scale
  local right_viewport_pos = camera:WorldToViewportPoint(self._star_pos + camera.transform.right * sphere_world_radius)
  if not self._star_ui_right_pos or not self._star_ui_center_pos then
    self._star_ui_right_pos = Vector2(0, 0)
    self._star_ui_center_pos = Vector2(0, 0)
  end
  self._star_ui_right_pos:Set(right_viewport_pos.x * screen_width - indent, right_viewport_pos.y * screen_height)
  self._star_ui_center_pos:Set(star_viewport_pos.x * screen_width - indent, star_viewport_pos.y * screen_height)
  local sphere_screen_radius = (self._star_ui_right_pos.x - self._star_ui_center_pos.x) / radius_offset
  local rect_transform = self:_get_plant_btn_rect_transform()
  local btn_size = rect_transform.sizeDelta
  local horizontal_offset = sphere_screen_radius * (math.sqrt(8) / 3)
  local vertical_offset = sphere_screen_radius / 3
  if not self._star_ui_btn_pos then
    self._star_ui_btn_pos = Vector2(0, 0)
  end
  local new_x
  local new_side = 0
  if self._curr_side == 1 and 0 < self._star_ui_center_pos.x - btn_size.x - horizontal_offset - self._look_star_field_btn_padding.x or self._star_ui_center_pos.x + horizontal_offset + btn_size.x + self._look_star_field_btn_padding.x > canvas_size.x then
    new_x = self._star_ui_center_pos.x - horizontal_offset
    new_side = 1
  else
    new_x = self._star_ui_center_pos.x + horizontal_offset
    new_side = 0
  end
  self._star_ui_btn_pos.x = new_x
  self._star_ui_btn_pos.y = math.max(btn_size.y / 2, math.min(canvas_size.y - self._look_star_field_btn_padding.y - btn_size.y / 2, self._star_ui_center_pos.y - vertical_offset))
  local is_valid_anchor = sphere_screen_radius >= math.abs(self._star_ui_btn_pos.y - self._star_ui_center_pos.y)
  if not is_valid_anchor then
    return nil
  end
  if not self._resolved_layout then
    self._resolved_layout = {}
  end
  self._resolved_layout.side = new_side
  self._resolved_layout.pos_x = self._star_ui_btn_pos.x
  self._resolved_layout.pos_y = self._star_ui_btn_pos.y
  return self._resolved_layout
end

function M:_apply_layout(layout)
  self._curr_side = layout.side
  self:_update_side_state()
  self._star_ui_btn_pos.x = layout.pos_x
  self._star_ui_btn_pos.y = layout.pos_y
  self._has_valid_anchor = true
  self:_set_canvas_visible(true)
  self:_get_plant_btn_rect_transform().anchoredPosition = self._star_ui_btn_pos
end

function M:_begin_show()
  self._display_phase = display_phase.showing
  self:_set_canvas_visible(true)
  self:set_active(true)
end

function M:_begin_hide()
  if self._display_phase == display_phase.hidden or self._display_phase == display_phase.hiding then
    return
  end
  self._display_phase = display_phase.hiding
  self._has_valid_anchor = false
  self:set_active(false)
end

function M:_force_hidden_immediately()
  self._skip_exit_refresh = true
  self:set_active(false, true)
  self._display_phase = display_phase.hidden
  self._has_valid_anchor = false
  self:_set_canvas_visible(false)
end

function M:can_interact()
  return self._display_phase == display_phase.visible and self._requested_visible and self.is_active and self._has_valid_anchor
end

function M:_set_canvas_visible(is_visible)
  self._canvas_group.alpha = is_visible and 1 or 0
end

function M:_get_star_friend_title(info)
  local title_list = list_to_table(info.CurrTitleList)
  if table.count(title_list) <= 1 or title_list[1] == 0 then
    return ""
  end
  local player_pref = social_module:proto_gp_to_gender_tag(info.GenderPreference)
  local title = social_module:get_display_title_by_title_list(title_list, player_pref)
  return title
end

function M:_get_get_current_plant_scale(guid)
  if not (self._sphere_radius_guid == guid and self._sphere_world_radius) or self._sphere_world_radius <= 0 then
    local bounds = CsUIUtil.GetEntityBoundsByGuid(guid)
    if is_null(bounds) then
      self._sphere_world_radius = nil
      self._sphere_radius_guid = nil
      return nil
    end
    self._sphere_world_radius = bounds.extents.x / 2
    self._sphere_radius_guid = guid
  end
  return self._sphere_world_radius
end

function M:_get_main_camera()
  if is_null(self._main_camera) then
    self.main_camera = CsGameplayUtilitiesCameraUtil.GetMainCamera()
  end
  return self.main_camera
end

function M:_get_screen_size()
  if not self._screen_width or not self._screen_height then
    self._screen_width = Screen.width
    self._screen_height = Screen.height
  end
  return self._screen_width, self._screen_height
end

function M:_get_plant_btn_rect_transform()
  if is_null(self._plant_btn_rect_transform) then
    self._plant_btn_rect_transform = self.trans:GetComponent(typeof(RectTransform))
  end
  return self._plant_btn_rect_transform
end

function M:_update_side_state()
  local state = self._curr_side
  self._state_group:SetState(state)
  if state == 0 then
    self._layout.childAlignment = CS.UnityEngine.TextAnchor.UpperLeft
    self._txt_starname.horizontalAlignment = CS.TMPro.HorizontalAlignmentOptions.Left
    self._txt_star_friend_btn_tag.horizontalAlignment = CS.TMPro.HorizontalAlignmentOptions.Left
  else
    self._layout.childAlignment = CS.UnityEngine.TextAnchor.UpperRight
    self._txt_starname.horizontalAlignment = CS.TMPro.HorizontalAlignmentOptions.Right
    self._txt_star_friend_btn_tag.horizontalAlignment = CS.TMPro.HorizontalAlignmentOptions.Right
  end
end

return M
