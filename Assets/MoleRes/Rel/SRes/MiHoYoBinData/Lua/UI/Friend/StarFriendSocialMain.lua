star_friend_social_module = star_friend_social_module or {}
local friend_detail_scene_path = "Scene/Map/4_UI/SceneMap_405_HaoYouZhanShi"
local moment_page_max_photo_count = 15
local moment_page_max_text_count = 3
local main_star_name_transition_path = "UI/MainStarName/PlanetNamingPageTransitionPage"
local main_star_name_page_path = "UI/MainStarName/MainStarNamePage"
local main_star_name_close_hold_duration = 0.3

function star_friend_social_module:_next_main_star_name_transition_token()
  self._main_star_name_transition_token = (self._main_star_name_transition_token or 0) + 1
  return self._main_star_name_transition_token
end

function star_friend_social_module:open_main_star_name_page()
  local transition_token = self:_next_main_star_name_transition_token()
  UIManagerInstance:pre_open(main_star_name_page_path)
  UIManagerInstance:open(main_star_name_transition_path, {
    trigger = "in",
    transition_token = transition_token,
    on_complete = function()
      UIManagerInstance:open(main_star_name_page_path, {main_star_name_transition_token = transition_token})
    end
  })
end

function star_friend_social_module:close_main_star_name_page(page_guid)
  local transition_token = self:_next_main_star_name_transition_token()
  UIManagerInstance:open(main_star_name_transition_path, {
    trigger = "in",
    transition_token = transition_token,
    on_complete = function()
      UIManagerInstance:close(page_guid)
      CsCoroutineManagerUtil.Invoke(main_star_name_close_hold_duration, function()
        lua_event_module:send_event(lua_event_module.event_type.main_star_name_transition_out, transition_token)
      end)
    end
  })
end

local function build_captured_moments(moment_list, uid)
  local captured_moments = CsSocialModuleUtil.GetMomentList()
  for index, moment in ipairs(moment_list) do
    local capture_moment = CapturedSharedMoment()
    capture_moment.Key = index
    capture_moment.MomentId = moment.MomentId
    if string.is_valid(moment.MomentPhotoUrl) then
      capture_moment.Photo = CsAlbumManagerUtil.GetOrCreateMomentPhoto(moment.MomentPhotoUrl)
    end
    local desc_format = CsSocialModuleUtil.GetSharedMomentKeepingGroupDesc(moment.MomentId)
    if desc_format then
      local desc = CsSocialModuleUtil.FormatDesc(desc_format:ToStringExplicit(), moment.LogData)
      capture_moment.Description = CsSocialModuleUtil.ParseEmojiTag(desc, false)
    end
    captured_moments:Add(capture_moment)
  end
  return captured_moments
end

local function build_moment_capture_pages(moment_list, uid)
  local pages = {}
  local page
  local photo_count = 0
  local text_count = 0
  
  local function ensure_page()
    if page == nil then
      page = {
        moment_list = {}
      }
      table.insert(pages, page)
    end
  end
  
  for _, moment in ipairs(moment_list) do
    local is_photo = string.is_valid(moment.MomentPhotoUrl)
    if is_photo and photo_count >= moment_page_max_photo_count or not is_photo and text_count >= moment_page_max_text_count then
      page = nil
      photo_count = 0
      text_count = 0
    end
    ensure_page()
    table.insert(page.moment_list, moment)
    if is_photo then
      photo_count = photo_count + 1
    else
      text_count = text_count + 1
    end
  end
  for _, moment_page in ipairs(pages) do
    moment_page.captured_moments = build_captured_moments(moment_page.moment_list, uid)
  end
  return pages
end

function star_friend_social_module:add_event()
  star_friend_social_module:remove_event()
  self._events = {}
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function star_friend_social_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function star_friend_social_module:init_friend_info_scene(callback)
  if is_null(self._info_scene_obj) then
    CsUIUtil.LoadPrefabAsync(friend_detail_scene_path, function(go, handle)
      if not is_null(go) then
        table.insert(self._handles, handle)
        self._info_scene_obj = go.transform
        local ctrl_comp = UIUtil.find_cmpt(self._info_scene_obj, nil, typeof(CS.GameModules.CompanionStar.CompanionStarCtrl))
        self:_init_friend_attributes(ctrl_comp)
        if callback then
          callback(true)
        else
          self:to_star_friend_info_camera()
        end
      else
        if callback then
          callback(false)
        end
        return
      end
    end)
  else
    self._info_scene_obj:SetActive(true)
    if callback then
      callback(true)
    end
  end
end

function star_friend_social_module:_init_friend_attributes(ctrl_comp)
  self._info_scene_cls = ctrl_comp
  self._info_camera_target = ctrl_comp.cameraTarget
  self._info_camera_look = ctrl_comp.cameraLook
  self._info_star_tf = ctrl_comp.starRiverRoot
  self._player_entity_tf = ctrl_comp.friendCameraTarget
  self._camera_temp_target = ctrl_comp.cameraTempTarget
  self._camera_temp_look = ctrl_comp.cameraTempLook
  self._stand_player = ctrl_comp.friendCameraLook
  self._camera_player_target = ctrl_comp.cameraPlayerTarget
  self._camera_player_look = ctrl_comp.cameraPlayerLook
  self._camera_chat_target = ctrl_comp.cameraChatTarget
  self._camera_chat_look = ctrl_comp.cameraChatLook
  self._camera_moment_look = ctrl_comp.cameraMomentariumLook
  self._camera_moment_target = ctrl_comp.cameraMomentariumTarget
end

function star_friend_social_module:load_friend_star(friend_uid)
  friend_uid = friend_uid or 0
  if friend_uid <= 0 then
    return
  end
  self:update_available_friend_info(friend_uid)
  self:create_player_model_and_star(friend_uid)
end

function star_friend_social_module:update_available_friend_info(target_uid)
  local all_friend_info = self:_get_all_friend_info()
  local result = {}
  local index = 1
  if target_uid ~= nil then
    result[target_uid] = all_friend_info[target_uid]
    index = 2
  end
  for uid, info in pairs(all_friend_info) do
    if index <= self._available_friend_count then
      result[uid] = info
      index = index + 1
    end
  end
  self._all_friend_info = result
end

function star_friend_social_module:create_player_model_and_star(player_uid, is_avatar)
  if not is_avatar and (self._all_friend_info == nil or is_null(self._all_friend_info[player_uid])) then
    return false
  end
  local previous_uid = self._info_friend_uid
  if previous_uid == player_uid then
    return true
  end
  self:_hide_previous_planet_for_request(previous_uid)
  if self:_try_reuse_player_planet(player_uid, is_avatar) then
    return true
  end
  return self:_request_and_create_player_planet(player_uid, is_avatar, previous_uid)
end

function star_friend_social_module:_try_reuse_player_planet(player_uid, is_avatar)
  local current_planet = self._info_star_obj_tbl[player_uid]
  if is_null(current_planet) or not current_planet:IsValid() then
    return false
  end
  if not is_avatar and not CsSocialModuleUtil.HasValidSocialPlayerDetailCache(player_uid) then
    return false
  end
  self._star_detail_request_id = (self._star_detail_request_id or 0) + 1
  local request_id = self._star_detail_request_id
  self._info_friend_uid = player_uid
  self._is_avatar = is_avatar
  current_planet:SetActive(true)
  CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(current_planet.PlanetEntity.Guid)
  if self.is_far then
    self:play_planet_switch_atl(player_uid, current_planet.PlanetEntity.Guid, request_id)
    self:_create_player_model_on_info_star(player_uid, is_avatar)
  elseif not is_avatar then
    self:_create_player_model_on_info_star(player_uid, is_avatar)
    self:create_moonlets_on_planet(player_uid)
  else
    self:_create_player_model_on_info_star(player_uid, is_avatar)
  end
  return true
end

function star_friend_social_module:_request_and_create_player_planet(player_uid, is_avatar, previous_uid)
  self._star_detail_request_id = (self._star_detail_request_id or 0) + 1
  local request_id = self._star_detail_request_id
  self._info_friend_uid = player_uid
  self._is_avatar = is_avatar
  self:_load_and_show_planet(player_uid, is_avatar, request_id, function(star_ready, planet_info)
    if request_id ~= self._star_detail_request_id or not star_ready then
      return
    end
    if self._is_enter then
      local planet_guid = planet_info and planet_info.PlanetEntity and planet_info.PlanetEntity.Guid or nil
      self._is_enter = false
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        if request_id == self._star_detail_request_id and self._info_friend_uid == player_uid then
          self:play_planet_enter_atl(player_uid, planet_guid, request_id)
          self:_create_player_model_on_info_star(player_uid, is_avatar)
        end
      end)
    elseif self.is_far then
      self:play_planet_switch_atl(player_uid, planet_info.PlanetEntity.Guid, request_id)
      self:_create_player_model_on_info_star(player_uid, is_avatar)
    else
      self:_create_player_model_on_info_star(player_uid, is_avatar)
      if not is_avatar then
        self:create_moonlets_on_planet(player_uid)
      end
    end
  end)
  return true
end

function star_friend_social_module:_hide_previous_planet_for_request(previous_uid)
  CsFriendPlanetManagerUtil.PlanetATLSwitchOutCurrent()
  if not is_null(self._player_entity_guid) then
    EntityUtil.destroy_entity_by_guid(self._player_entity_guid)
    self._player_entity_guid = nil
  end
  local previous_planet = self._info_star_obj_tbl[previous_uid]
  if not_null(previous_planet) and previous_planet:IsValid() then
    previous_planet:SetActive(false)
  end
  local previous_orbit = self._info_moonlets_orbit_tbl[previous_uid]
  if not_null(previous_orbit) then
    previous_orbit:Reset()
    self._info_moonlets_orbit_tbl[previous_uid] = nil
  end
end

function star_friend_social_module:reset_planet_transform(planet_guid, uid)
  local target_uid = uid or self._info_friend_uid
  planet_guid = planet_guid or self._info_star_obj_tbl[target_uid].PlanetEntity.Guid
  local position = self._info_star_tf.position
  EntityUtil.set_entity_position_by_guid(planet_guid, position.x, position.y, position.z)
  if not self._is_avatar and target_uid then
    self:create_moonlets_on_planet(target_uid)
  end
end

function star_friend_social_module:_create_player_model_on_info_star(uid, is_avatar)
  if not is_null(self._player_entity_guid) then
    EntityUtil.destroy_entity_by_guid(self._player_entity_guid)
    self._player_entity_guid = nil
  end
  local request_id = self._star_detail_request_id
  local star_info = self._info_star_obj_tbl[uid]
  if star_info then
    CsFriendPlanetManagerUtil.GeneratePlayerEntityCallback(uid, star_info, self.is_far, function(entity)
      if request_id ~= self._star_detail_request_id or self._info_friend_uid ~= uid then
        if not is_null(entity) then
          EntityUtil.destroy_entity_by_guid(entity.Guid)
        end
        return
      end
      if not is_null(entity) then
        EventCenter.Broadcast(EventID.LuaRemoveBubblePage, nil)
        self._player_entity_guid = entity.Guid
        self._info_friend_uid = uid
        if is_avatar then
          self:set_player_info_star_distance(true, star_info)
        elseif star_friend_social_module.is_chat_panel_open then
          self:to_star_friend_chat_camera(self.is_far)
          self:play_planet_idle_atl()
        else
          self:ste_info_star_distance(self.is_far, true, star_info)
        end
      end
    end)
  end
  return self._player_entity_guid ~= nil and self._player_entity_guid ~= ""
end

function star_friend_social_module:_load_and_show_planet(uid, is_avatar, request_id, callback)
  local position = self.is_far and Vector3(10000, 10000, 10000) or self._info_star_tf.position
  if is_avatar then
    self:_create_planet(uid, self._avatar_diy_entity_list, position, request_id, callback)
    return
  end
  CsSocialModuleUtil.QuerySocialPlayerDetail(uid, function(detail)
    if request_id ~= self._star_detail_request_id then
      return
    end
    local diy_entity_list = detail and detail.LittlePlanet and detail.LittlePlanet.EntityList or nil
    self:_create_planet(uid, diy_entity_list, position, request_id, callback)
  end)
end

function star_friend_social_module:_create_planet(uid, diy_entity_list, create_position, request_id, callback)
  if request_id ~= self._star_detail_request_id then
    return
  end
  local planet_info
  if diy_entity_list ~= nil then
    planet_info = CS.miHoYo.HYG.MiniPlanetDIYPlanetFactory.CreateEditedPlanetByUid(uid, diy_entity_list, true, create_position, self._info_star_tf.localRotation, self._info_star_tf.localScale)
  else
    planet_info = CsFriendPlanetManagerUtil.CreateStaticPlanetEntity(uid, 1, true, create_position, self._info_star_tf.localRotation, self._info_star_tf.localScale)
  end
  if is_null(planet_info) or not planet_info:IsValid() then
    if callback then
      callback(false, nil)
    end
    return
  end
  local old_planet = self._info_star_obj_tbl[uid]
  self._info_star_obj_tbl[uid] = planet_info
  CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(planet_info.PlanetEntity.Guid)
  if not_null(old_planet) and old_planet ~= planet_info then
    old_planet:DestroyAllImmediately()
  end
  if callback then
    callback(true, planet_info)
  end
end

function star_friend_social_module:ste_info_star_distance(far, direct, star_info)
  if self._info_friend_uid == nil then
    return
  end
  local planet_info = star_info or self._info_star_obj_tbl[self._info_friend_uid]
  if far then
    self:exit_star_friend_near_camera()
    self:exit_star_friend_chat_camera()
    self:to_star_friend_info_camera()
    if not is_null(self._player_entity_guid) then
      CsSocialModuleUtil.SetPerformPlayerATL(self._player_entity_guid, true, direct, self._player_entity_tf.position, self._stand_player.position, planet_info.PlanetEntity.Guid)
    end
  else
    self:exit_star_friend_camera()
    self:exit_star_friend_chat_camera()
    self:to_star_friend_near_camera()
    if not is_null(self._player_entity_guid) then
      CsSocialModuleUtil.SetPerformPlayerATL(self._player_entity_guid, false, direct, self._player_entity_tf.position, self._stand_player.position, planet_info.PlanetEntity.Guid)
    end
    CsFriendPlanetManagerUtil.RotatePlanetTowards(planet_info, self._info_star_tf.localRotation, 1)
  end
end

function star_friend_social_module:set_player_info_star_distance(direct, star_info)
  self:to_star_player_camera()
  local planet_info = star_info or self._info_star_obj_tbl[self._info_friend_uid]
  if not is_null(self._player_entity_guid) then
    CsSocialModuleUtil.SetPerformPlayerATL(self._player_entity_guid, true, direct, self._player_entity_tf.position, self._stand_player.position, planet_info.PlanetEntity.Guid)
  end
end

function star_friend_social_module:exit_star_friend_info_page(do_clear)
  self._star_detail_request_id = (self._star_detail_request_id or 0) + 1
  CsFriendPlanetManagerUtil.PlanetATLClear()
  self:exit_star_friend_info_camera()
  if do_clear then
    self:clear_friend_info_scene()
    if self._info_star_obj_tbl ~= nil then
      for _, planet_info in pairs(self._info_star_obj_tbl) do
        planet_info:DestroyAllImmediately()
      end
    end
    self._info_star_obj_tbl = {}
    if not is_null(self._info_scene_obj) then
      GameObject.Destroy(self._info_scene_obj.gameObject)
    end
  end
  if not is_null(self._info_scene_obj) then
    self._info_scene_obj:SetActive(false)
  end
  self._is_enter = true
end

function star_friend_social_module:clear_friend_info_scene()
  self._star_detail_request_id = (self._star_detail_request_id or 0) + 1
  if not is_null(self._player_entity_guid) then
    EntityUtil.destroy_entity_by_guid(self._player_entity_guid)
    star_friend_social_module._player_entity_guid = nil
  end
  if 0 < star_friend_social_module.cur_friend_uid then
    if self._info_star_obj_tbl[star_friend_social_module.cur_friend_uid] then
      self._info_star_obj_tbl[star_friend_social_module.cur_friend_uid]:DestroyAllImmediately()
    end
    self._info_star_obj_tbl[star_friend_social_module.cur_friend_uid] = nil
    star_friend_social_module:set_cur_friend_uid(-1)
  end
  self._info_friend_uid = nil
end

function star_friend_social_module:to_star_friend_galaxy_camera()
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("CompanionStar", self._camera_target, self._camera_look)
end

function star_friend_social_module:to_star_friend_info_camera()
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("FriendStar", self._info_camera_target, self._info_camera_look)
end

function star_friend_social_module:to_star_friend_near_camera()
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("FriendStarNear", self._camera_temp_target, self._camera_temp_look)
end

function star_friend_social_module:to_star_player_camera()
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("PlayerStar", self._camera_player_target, self._camera_player_look)
end

function star_friend_social_module:to_star_player_left_camera()
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("PlayerStarLeft", self._camera_player_target, self._camera_player_look)
end

function star_friend_social_module:to_moment_space_camera()
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("Momentarium", self._camera_moment_target, self._camera_moment_look)
end

function star_friend_social_module:to_star_friend_chat_camera(is_far)
  CsGameplayUtilitiesCameraUtil.PopState("FriendStarNear")
  CsGameplayUtilitiesCameraUtil.PopState("FriendStar")
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("FriendStarChat", self._camera_chat_target, self._camera_chat_look)
  if is_far then
    local planet_info = self._info_star_obj_tbl[self._info_friend_uid]
    if not is_null(self._player_entity_guid) then
      CsSocialModuleUtil.SetPerformPlayerATL(self._player_entity_guid, false, false, self._player_entity_tf.position, self._stand_player.position, planet_info.PlanetEntity.Guid)
      CsFriendPlanetManagerUtil.RotatePlanetTowards(planet_info, self._info_star_tf.localRotation, 1)
    end
  else
    local planet_info = self._info_star_obj_tbl[self._info_friend_uid]
    if not is_null(self._player_entity_guid) then
      CsSocialModuleUtil.SetPerformPlayerATL(self._player_entity_guid, false, true, self._player_entity_tf.position, self._stand_player.position, planet_info.PlanetEntity.Guid)
      CsFriendPlanetManagerUtil.RotatePlanetTowards(planet_info, self._info_star_tf.localRotation, 0)
    end
  end
  star_friend_social_module.is_far = false
end

function star_friend_social_module:reset_planet_rotation()
  local planet_info = self._info_star_obj_tbl[self._info_friend_uid]
  if not is_null(self._player_entity_guid) then
    CsFriendPlanetManagerUtil.RotatePlanetTowards(planet_info, self._info_star_tf.localRotation, 1)
  end
end

function star_friend_social_module:exit_star_friend_near_camera()
  CsGameplayUtilitiesCameraUtil.PopState("FriendStarNear")
end

function star_friend_social_module:exit_star_friend_camera()
  CsGameplayUtilitiesCameraUtil.PopState("FriendStar")
end

function star_friend_social_module:exit_star_friend_chat_camera()
  CsGameplayUtilitiesCameraUtil.PopState("FriendStarChat")
end

function star_friend_social_module:exit_star_friend_info_camera()
  CsGameplayUtilitiesCameraUtil.PopState("FriendStarNear")
  CsGameplayUtilitiesCameraUtil.PopState("FriendStarChat")
  CsGameplayUtilitiesCameraUtil.PopState("FriendStar")
  CsGameplayUtilitiesCameraUtil.PopState("PlayerStar")
  CsGameplayUtilitiesCameraUtil.PopState("PlayerStarLeft")
end

function star_friend_social_module:exit_star_moment_camera()
  CsGameplayUtilitiesCameraUtil.PopState("Momentarium")
end

function star_friend_social_module:rotate_planet(delta_y)
  if not self._info_friend_uid then
    return
  end
  local planet = self._info_star_obj_tbl[self._info_friend_uid]
  if is_null(planet) then
    return
  end
  local is_get, x, y, z, w = EntityUtil.try_get_entity_rotation_by_guid(planet.PlanetEntity.Guid)
  if not is_get then
    return
  end
  local deltaRotation = Quaternion.Euler(0, delta_y, 0)
  local currRotation = Quaternion(x, y, z, w)
  local newRotation = currRotation * deltaRotation
  EntityUtil.set_entity_rotation_by_guid(self._info_star_obj_tbl[self._info_friend_uid].PlanetEntity.Guid, newRotation.x, newRotation.y, newRotation.z, newRotation.w)
end

function star_friend_social_module:play_planet_enter_atl(expected_uid, expected_guid, request_id)
  local uid = expected_uid or self._info_friend_uid
  if request_id and request_id ~= self._star_detail_request_id then
    return
  end
  local planetInfo = self._info_star_obj_tbl[uid]
  if not (planetInfo and planetInfo:IsValid()) or is_null(planetInfo.PlanetEntity) then
    return
  end
  local guid = planetInfo.PlanetEntity.Guid
  if expected_guid and expected_guid ~= guid then
    return
  end
  CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(guid)
  CsFriendPlanetManagerUtil.PlanetATLTryPlayEnter()
  CsCoroutineManagerUtil.Invoke(0.1, function()
    if (not request_id or request_id == self._star_detail_request_id) and self._info_friend_uid == uid and not is_null(self._info_star_tf) then
      self:reset_planet_transform(guid, uid)
    end
  end)
end

function star_friend_social_module:play_planet_switch_atl(expected_uid, expected_guid, request_id)
  local uid = expected_uid or self._info_friend_uid
  if request_id and request_id ~= self._star_detail_request_id then
    return
  end
  local planetInfo = self._info_star_obj_tbl[uid]
  if not (planetInfo and planetInfo:IsValid()) or is_null(planetInfo.PlanetEntity) then
    return
  end
  local guid = planetInfo.PlanetEntity.Guid
  if expected_guid and expected_guid ~= guid then
    return
  end
  CsFriendPlanetManagerUtil.RotatePlanetTowards(planetInfo, self._info_star_tf.localRotation, 0)
  CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(guid)
  CsFriendPlanetManagerUtil.PlanetATLTryPlaySwitch()
  CsCoroutineManagerUtil.Invoke(0.15, function()
    if (not request_id or request_id == self._star_detail_request_id) and self._info_friend_uid == uid and not is_null(self._info_star_tf) then
      self:reset_planet_transform(guid, uid)
    end
  end)
end

function star_friend_social_module:play_planet_idle_atl()
  local planetInfo = self._info_star_obj_tbl[self._info_friend_uid]
  if not planetInfo then
    return
  end
  local guid = planetInfo.PlanetEntity.Guid
  CsFriendPlanetManagerUtil.RotatePlanetTowards(planetInfo, self._info_star_tf.localRotation, 0)
  CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(guid)
  CsFriendPlanetManagerUtil.PlanetATLTryPlayIdle()
end

function star_friend_social_module:load_player_star(diy_entity_list)
  local uid = player_module:get_player_uid()
  self._avatar_diy_entity_list = diy_entity_list
  self:create_player_model_and_star(uid, true)
  self._avatar_diy_entity_list = nil
end

function star_friend_social_module:get_info_star_info(uid)
  if self._info_star_obj_tbl == nil then
    return nil
  end
  return self._info_star_obj_tbl[uid or self._info_friend_uid]
end

function star_friend_social_module:try_get_info_star_sphere(uid)
  local planet = self:get_info_star_info(uid)
  if not (not is_null(planet) and planet:IsValid()) or is_null(planet.PlanetEntity) then
    return false
  end
  return CsFriendPlanetManagerUtil.GetStaticPlanetSphereRadius(planet)
end

function star_friend_social_module:get_info_star_init_rotation()
  if is_null(self._info_star_tf) then
    return nil
  end
  return self._info_star_tf.localRotation
end

function star_friend_social_module:create_moonlets_on_planet(uid)
  local planet = self._info_star_obj_tbl[uid]
  if not (not is_null(planet) and planet:IsValid()) or is_null(planet.PlanetEntity) then
    return
  end
  local orbit_obj = self._info_moonlets_orbit_tbl[uid]
  if not orbit_obj or is_null(orbit_obj) then
    orbit_obj = FriendshipMoonletOrbit()
    self._info_moonlets_orbit_tbl[uid] = orbit_obj
  else
    orbit_obj:Reset()
  end
  CsSocialModuleUtil.CreateMoonletAndOrbit(uid, planet, orbit_obj)
end

function star_friend_social_module:wait_moonlets_orbit_ready(uid, callback, timeout)
  if type(callback) ~= "function" then
    Logger.LogWarning("[StarFriendSocialMain] wait_moonlets_orbit_ready callback 无效 uid=" .. tostring(uid))
    return
  end
  local max_wait_seconds = timeout or 5
  local poll_interval = 0.2
  local waited = 0
  self._orbit_wait_token = (self._orbit_wait_token or 0) + 1
  local token = self._orbit_wait_token
  
  local function check()
    if token ~= self._orbit_wait_token then
      return
    end
    local orbit = self._info_moonlets_orbit_tbl[uid]
    if not is_null(orbit) and orbit.IsInitialized then
      callback(true)
      return
    end
    if waited >= max_wait_seconds then
      callback(false)
      return
    end
    waited = waited + poll_interval
    CsCoroutineManagerUtil.Invoke(poll_interval, check)
  end
  
  check()
end

function star_friend_social_module:cancel_wait_moonlets_orbit_ready()
  self._orbit_wait_token = (self._orbit_wait_token or 0) + 1
end

function star_friend_social_module:create_moment_sphere(uid)
  local orbit = self._info_moonlets_orbit_tbl[uid]
  if is_null(orbit) or not orbit.IsInitialized then
    return false
  end
  local friend_data = social_module:get_friend_info_by_uid(uid)
  if not friend_data then
    return false
  end
  local moment_sphere = self._moment_sphere_tbl[uid]
  if not moment_sphere or is_null(moment_sphere) then
    moment_sphere = SharedMomentSphere()
    self._moment_sphere_tbl[uid] = moment_sphere
  end
  CsSocialModuleUtil.CreateMomentSphereWithMoonletOrbit(orbit, moment_sphere)
  if not moment_sphere.IsInitialized then
    self._moment_sphere_tbl[uid] = nil
    return false
  end
  local moment_list = list_to_table(friend_data.moment_list)
  local pages = build_moment_capture_pages(moment_list, uid)
  self._moment_capture_page_tbl[uid] = pages
  if 0 < #pages then
    self._moment_capture_page_index_tbl[uid] = 1
    moment_sphere:SetCapturedMoments(pages[1].captured_moments)
    self:refresh_all_photo_new_state(uid)
  else
    self._moment_capture_page_index_tbl[uid] = 0
    moment_sphere:SetCapturedMoments(nil)
  end
  return true
end

function star_friend_social_module:get_moment_sphere_page_count(uid)
  local pages = self._moment_capture_page_tbl[uid]
  return pages and #pages or 0
end

function star_friend_social_module:get_moment_sphere_page_index(uid)
  return self._moment_capture_page_index_tbl[uid] or 0
end

function star_friend_social_module:get_moment_sphere_page_moments(uid, page_index)
  local pages = self._moment_capture_page_tbl[uid]
  local target_page_index = page_index or self:get_moment_sphere_page_index(uid)
  local page = pages and pages[target_page_index]
  return page and page.moment_list or nil
end

function star_friend_social_module:rebuild_moment_sphere_pages(uid, preferred_page_index, preferred_moment_guid)
  local friend_data = social_module:get_friend_info_by_uid(uid)
  if not friend_data then
    return nil
  end
  local pages = build_moment_capture_pages(list_to_table(friend_data.moment_list), uid)
  self._moment_capture_page_tbl[uid] = pages
  local page_count = #pages
  if page_count <= 0 then
    self._moment_capture_page_index_tbl[uid] = 0
    local moment_sphere = self._moment_sphere_tbl[uid]
    if moment_sphere and not is_null(moment_sphere) then
      moment_sphere:SetCapturedMoments(nil)
    end
    return {}, nil
  end
  local page_index = math.clamp(preferred_page_index or 1, 1, page_count)
  local moment_index
  if preferred_moment_guid ~= nil then
    for target_page_index, moment_page in ipairs(pages) do
      for target_moment_index, moment_data in ipairs(moment_page.moment_list) do
        if moment_data.MomentGuid == preferred_moment_guid then
          page_index = target_page_index
          moment_index = target_moment_index
          break
        end
      end
      if moment_index ~= nil then
        break
      end
    end
  end
  self:switch_moment_sphere_page(uid, page_index)
  return pages[page_index].moment_list, moment_index
end

function star_friend_social_module:switch_moment_sphere_page(uid, page_index, callback)
  local moment_sphere = self._moment_sphere_tbl[uid]
  local pages = self._moment_capture_page_tbl[uid]
  if not (moment_sphere and not is_null(moment_sphere) and pages) or not pages[page_index] then
    if callback then
      callback(false)
    end
    return false
  end
  self._moment_capture_page_index_tbl[uid] = page_index
  moment_sphere:SetCapturedMomentsWithTransition(pages[page_index].captured_moments, function()
    self:refresh_all_photo_new_state(uid)
  end)
  if callback then
    callback(true)
  end
  return true
end

function star_friend_social_module:switch_moment_photo_url(moment_data, moment_photo_url, uid)
  local moment_sphere = self._moment_sphere_tbl[uid]
  if not moment_sphere or is_null(moment_sphere) then
    return
  end
  local pages = self._moment_capture_page_tbl[uid]
  if not pages then
    return
  end
  local changed_page_index
  for page_index, page in ipairs(pages) do
    for index, page_moment in ipairs(page.moment_list) do
      if page_moment.MomentGuid == moment_data.MomentGuid then
        local photo = CsAlbumManagerUtil.GetOrCreateMomentPhoto(moment_photo_url)
        CsSocialModuleUtil.SetCapturedMomentPhoto(page.captured_moments, index - 1, photo)
        changed_page_index = page_index
        break
      end
    end
    if changed_page_index then
      break
    end
  end
  if changed_page_index == self:get_moment_sphere_page_index(uid) then
    moment_sphere:SetCapturedMoments(pages[changed_page_index].captured_moments)
  end
end

function star_friend_social_module:process_click_ray()
  if not Input.GetMouseButtonUp(0) then
    return
  end
  local moment_sphere = self._moment_sphere_tbl[self._info_friend_uid]
  if not_null(moment_sphere) then
    local hit, raycast_result = moment_sphere:Raycast()
    return hit, raycast_result
  end
end

function star_friend_social_module:process_click_moonlet_ray()
  if not Input.GetMouseButtonUp(0) then
    return
  end
  local orbit = self._info_moonlets_orbit_tbl[self._info_friend_uid]
  if not_null(orbit) then
    local hit, moonlet_index = orbit:Raycast()
    return hit, moonlet_index
  end
end

function star_friend_social_module:clear_info_moonlets_orbit()
  for i, orbit in pairs(self._info_moonlets_orbit_tbl) do
    if not_null(orbit) then
      orbit:Reset()
    end
  end
  table.clear(self._info_moonlets_orbit_tbl)
end

function star_friend_social_module:play_moment_explosion(uid, callback)
  local moment_sphere = self._moment_sphere_tbl[uid]
  if not moment_sphere or is_null(moment_sphere) or not moment_sphere.IsInitialized then
    if callback then
      callback(false)
    end
    return
  end
  star_friend_social_module:to_moment_space_camera()
  moment_sphere:PlayExplosion(function(result)
    if callback then
      callback(result)
    end
  end)
end

function star_friend_social_module:rewind_moment_explosion(uid, callback)
  local moment_sphere = self._moment_sphere_tbl[uid]
  self:exit_star_moment_camera()
  if not moment_sphere or is_null(moment_sphere) or not moment_sphere.IsInitialized then
    self._moment_capture_page_tbl[uid] = nil
    self._moment_capture_page_index_tbl[uid] = nil
    if callback then
      callback(false)
    end
    return
  end
  moment_sphere:RewindExplosion(function(result)
    if callback then
      callback(result)
    end
    if result then
      moment_sphere:Reset()
      self._moment_capture_page_tbl[uid] = nil
      self._moment_capture_page_index_tbl[uid] = nil
    end
  end)
end

function star_friend_social_module:force_clear_moment_sphere(uid)
  local moment_sphere = self._moment_sphere_tbl[uid]
  if moment_sphere and not is_null(moment_sphere) then
    moment_sphere:Reset()
  end
  self._moment_capture_page_tbl[uid] = nil
  self._moment_capture_page_index_tbl[uid] = nil
end

function star_friend_social_module:rotate_planet_to_select(uid, key, callback)
  local moment_sphere = self._moment_sphere_tbl[uid]
  if not moment_sphere then
    return
  end
  CsSocialModuleUtil.RotateSoMomentWithKeyPointsToTarget(moment_sphere, key, callback)
end

function star_friend_social_module:re_enter()
  self._is_enter = true
  CsFriendPlanetManagerUtil.PlanetATLInit()
  self:clear_info_moonlets_orbit()
end

function star_friend_social_module:set_photo_new(uid, key, enable)
  local moment_sphere = self._moment_sphere_tbl[uid]
  if not moment_sphere then
    return
  end
  moment_sphere:SetPhotoNew(key, enable)
end

function star_friend_social_module:refresh_all_photo_new_state(uid)
  local moment_sphere = self._moment_sphere_tbl[uid]
  if not moment_sphere then
    return
  end
  local moment_list = self:get_moment_sphere_page_moments(uid)
  for i, moment in ipairs(moment_list or {}) do
    local guid = moment.MomentGuid
    local is_new = CsSocialModuleUtil.IsMomentUnread(uid, guid) or CsSocialModuleUtil.HasMomentNewComment(uid, guid)
    moment_sphere:SetPhotoNew(i, is_new)
  end
end

function star_friend_social_module:rotate_moonlet(uid, angle)
  local moment_sphere = self._moment_sphere_tbl[uid]
  if not moment_sphere then
    return
  end
  moment_sphere:Rotate(angle, Vector3.up)
end

return star_friend_social_module
