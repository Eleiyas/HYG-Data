star_friend_module = star_friend_module or {}
local SaleBoxSocialInfoView = require("UI/Social/SaleBoxSocialInfoView")
star_friend_module.player_pose = star_friend_module.player_pose or {sit = 1, stand = 2}

function star_friend_module:_prefetch_social_sale_info()
  if self._all_friend_info == nil then
    return
  end
  for uid, _ in pairs(self._all_friend_info) do
    SaleBoxSocialInfoView.query(uid, true, function()
    end)
  end
end

function star_friend_module:_get_or_create_info_cache(uid)
  self._info_cache_tbl = self._info_cache_tbl or {}
  local cache = self._info_cache_tbl[uid]
  if cache == nil then
    cache = {}
    self._info_cache_tbl[uid] = cache
  end
  return cache
end

function star_friend_module:_destroy_info_cache(uid)
  if uid == nil or self._info_cache_tbl == nil then
    return
  end
  local cache = self._info_cache_tbl[uid]
  if cache == nil then
    return
  end
  if self._info_friend_uid == uid then
    CsFriendPlanetManagerUtil.PlanetATLClear()
    self._info_friend_uid = nil
    self._player_entity_guid = nil
    self._info_star_obj = nil
  end
  if cache.player_guid ~= nil and cache.player_guid ~= 0 then
    EntityUtil.destroy_entity_by_guid(cache.player_guid)
  end
  if not_null(cache.planet_info) then
    cache.planet_info:DestroyAll()
  end
  self._info_cache_tbl[uid] = nil
end

function star_friend_module:_invalidate_info_cache()
  self._star_detail_request_id = (self._star_detail_request_id or 0) + 1
  local cache_uids = {}
  for uid, _ in pairs(self._info_cache_tbl or {}) do
    table.insert(cache_uids, uid)
  end
  for _, uid in ipairs(cache_uids) do
    local cache = self._info_cache_tbl[uid]
    if uid == self._info_friend_uid then
      cache.invalidated = true
    else
      self:_destroy_info_cache(uid)
    end
  end
end

function star_friend_module:on_friend_info_changed()
  self:update_available_friend_info(nil, true)
end

function star_friend_module:_get_desired_player_pose()
  return self.is_far and self.player_pose.sit or self.player_pose.stand
end

function star_friend_module:_update_cache_state_on_switch_out(uid)
  if uid == nil then
    return
  end
  local cache = self:_get_or_create_info_cache(uid)
  cache.player_pose = self:_get_desired_player_pose()
end

function star_friend_module:_set_player_model_active(cache, is_active)
  if cache == nil or cache.player_guid == nil or cache.player_guid == 0 then
    return
  end
  EntityUtil.set_main_object_active(cache.player_guid, is_active, false)
end

function star_friend_module:_apply_player_pose_if_needed(uid, planet_guid)
  local cache = self:_get_or_create_info_cache(uid)
  local desired_pose = self:_get_desired_player_pose()
  if cache.player_pose == nil then
    cache.player_pose = desired_pose
    return
  end
  if cache.player_pose == desired_pose then
    return
  end
  if not is_null(self._player_entity_guid) then
    CsSocialModuleUtil.SetPerformPlayerATL(self._player_entity_guid, self.is_far, false, self._player_entity_tf.position, self._stand_player.position, planet_guid)
  end
  cache.player_pose = desired_pose
end

function star_friend_module:open_star_friend_page()
  CsFriendPlanetManagerUtil.PlanetATLInit()
  InputManagerIns:lock_input(input_lock_from.Common)
  star_friend_module:init_galaxy_scene(function(success)
    if not success then
      EventCenter.Broadcast(EventID.Performance.OnStarFriendPageEnd, nil)
      return
    end
    self._all_friend_info = self:update_available_friend_info()
    self:_prefetch_social_sale_info()
    success = self:create_galaxy_planets()
    InputManagerIns:unlock_input(input_lock_from.Common)
    if success then
      InputManagerIns:lock_input_while(1.1)
      star_friend_module:to_star_friend_galaxy_camera()
      local data = {
        info = self._all_friend_info,
        planet = self._star_entities
      }
      UIManagerInstance:open("UI/StarFriend/StarFriendPage", data)
    else
      EventCenter.Broadcast(EventID.Performance.OnStarFriendPageEnd, nil)
      self._galaxy_scene_obj:SetActive(false)
    end
  end)
end

function star_friend_module:create_galaxy_planets()
  if not self:is_galaxy_scene_init() then
    return false
  end
  if self._all_friend_info == nil then
    return true
  end
  self:_clear_galaxy_stars()
  local index = 1
  for friend_uid, info in pairs(self._all_friend_info) do
    if index <= #self._star_tfs then
      local planet_info = CsFriendPlanetManagerUtil.CreateStaticPlanetEntity(friend_uid, 2, false, self._star_tfs[index].position, nil, self._star_tfs[index].localScale)
      if not_null(planet_info) and planet_info:IsValid() then
        self._star_entities[friend_uid] = planet_info
        index = index + 1
      else
      end
    end
  end
  return true
end

local star_friend_info_transition_path = "UI/Friend/StarFriendSocialTransitionPage"
local CLOUD_FADE_DURATION = 0.25
local _cloud_fade_seq = 0

local function fade_cloud_out()
  _cloud_fade_seq = _cloud_fade_seq + 1
  local seq = _cloud_fade_seq
  local start_time = Time.unscaledTime
  
  local function step()
    if seq ~= _cloud_fade_seq then
      return
    end
    local t = math.min((Time.unscaledTime - start_time) / CLOUD_FADE_DURATION, 1.0)
    CsUIUtil.SetCloudGlobalFade(t)
    if t < 1.0 then
      CsCoroutineManagerUtil.InvokeNextFrame(step)
    end
  end
  
  step()
end

local function restore_cloud()
  _cloud_fade_seq = _cloud_fade_seq + 1
  CsUIUtil.SetCloudGlobalFade(0)
end

function star_friend_module:open_star_friend_info_page(friend_uid, delay)
  local pending_page = UIManagerInstance:is_show("UI/StarFriend/StarFriendInfoPage")
  if pending_page ~= nil then
    pending_page:force_finish_pending_close()
  end
  CsFriendPlanetManagerUtil.PlanetATLInit()
  InputManagerIns:lock_input(input_lock_from.Common)
  star_friend_module.is_far = true
  local scene_loaded = false
  local scene_ok = false
  local model_ok = false
  local cover_done = false
  local planet_done = false
  local activated = false
  
  local function try_activate()
    if not (scene_loaded and cover_done) or not planet_done then
      return
    end
    if activated then
      return
    end
    activated = true
    if not scene_ok then
      restore_cloud()
      InputManagerIns:unlock_input(input_lock_from.Common)
      local tp = UIManagerInstance:is_show(star_friend_info_transition_path)
      if tp then
        tp:play("out")
      end
      return
    end
    self:activate_info_env()
    restore_cloud()
    InputManagerIns:unlock_input(input_lock_from.Common)
    if model_ok then
      InputManagerIns:lock_input_while(1.1)
      local data = {
        target_uid = friend_uid,
        info = self._all_friend_info
      }
      UIManagerInstance:open("UI/StarFriend/StarFriendInfoPage", data)
    else
      self:deactivate_info_env()
      self._info_scene_obj.gameObject:SetActive(false)
      local tp = UIManagerInstance:is_show(star_friend_info_transition_path)
      if tp then
        tp:play("out")
      end
    end
  end
  
  local function on_planet_ready(ok)
    if planet_done then
      return
    end
    model_ok = ok and true or false
    planet_done = true
    try_activate()
  end
  
  fade_cloud_out()
  star_friend_module:init_info_scene(function(success)
    scene_loaded = true
    scene_ok = success
    if success then
      self._all_friend_info = self:update_available_friend_info(friend_uid)
      self:_prefetch_social_sale_info()
      self:to_star_friend_info_camera()
      self:create_player_model_and_star(friend_uid, on_planet_ready)
    else
      on_planet_ready(false)
    end
  end)
  local tp_already_show = UIManagerInstance:is_show(star_friend_info_transition_path) ~= nil
  UIManagerInstance:open(star_friend_info_transition_path, {
    trigger = "in",
    on_complete = function()
      cover_done = true
      try_activate()
    end
  })
  if tp_already_show then
    local tp_show = UIManagerInstance:is_show(star_friend_info_transition_path)
    if tp_show ~= nil then
      tp_show:play("in", function()
        cover_done = true
        try_activate()
      end)
    end
  end
end

function star_friend_module:exit_star_friend_page()
  CsFriendPlanetManagerUtil.PlanetATLClear()
  self:exit_star_friend_galaxy_camera()
  self:_clear_galaxy_stars()
  self._galaxy_scene_obj:SetActive(false)
end

function star_friend_module:exit_star_friend_info_page(do_clear)
  self._star_detail_request_id = (self._star_detail_request_id or 0) + 1
  restore_cloud()
  CsFriendPlanetManagerUtil.PlanetATLClear()
  if not self.is_far then
    self:exit_star_friend_near_camera()
  else
    self:exit_star_friend_info_camera()
  end
  if do_clear then
    self:_clear_info_objs()
  end
  self:deactivate_info_env()
  self._info_scene_obj:SetActive(false)
end

function star_friend_module:to_star_friend_galaxy_camera()
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("CompanionStar", self._camera_target, self._camera_look)
end

function star_friend_module:to_star_friend_info_camera()
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("FriendStar", self._info_camera_target, self._info_camera_look)
end

function star_friend_module:exit_star_friend_camera()
  CsGameplayUtilitiesCameraUtil.PopState("FriendStar")
end

function star_friend_module:to_star_friend_near_camera()
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform("FriendStarNear", self._camera_temp_target, self._camera_temp_look)
end

function star_friend_module:exit_star_friend_near_camera()
  CsGameplayUtilitiesCameraUtil.PopState("FriendStarNear")
end

function star_friend_module:exit_star_friend_galaxy_camera()
  CsGameplayUtilitiesCameraUtil.PopState("CompanionStar")
end

function star_friend_module:exit_star_friend_info_camera()
  CsGameplayUtilitiesCameraUtil.PopState("FriendStar")
end

function star_friend_module:disable_galaxy_sphere()
  CsUIUtil.DisableSphere(self._galaxy_scene_obj)
end

function star_friend_module:get_player_entity_guid()
  return self._player_entity_guid
end

function star_friend_module:update_available_friend_info(target_uid, invalidate_cache)
  local all_friend_info = self:_get_all_friend_info()
  local result = {}
  local index = 1
  if target_uid ~= nil and all_friend_info[target_uid] then
    result[target_uid] = all_friend_info[target_uid]
    index = 2
  end
  for uid, info in pairs(all_friend_info) do
    if index <= self._available_friend_count then
      result[uid] = info
      index = index + 1
    end
  end
  if invalidate_cache then
    self:_invalidate_info_cache()
  end
  self._all_friend_info = result
  return result
end

function star_friend_module:create_player_model_and_star(player_uid, on_complete)
  if self._all_friend_info == nil or is_null(self._all_friend_info[player_uid]) or not self:is_info_scene_init() then
    Logger.Log(string.format("[StarFriend] create_player_model_and_star 前置条件不满足 uid=%s info=%s scene_init=%s", tostring(player_uid), tostring(self._all_friend_info ~= nil and not is_null(self._all_friend_info[player_uid])), tostring(self:is_info_scene_init())))
    if on_complete then
      on_complete(false)
    end
    return false
  end
  self._star_detail_request_id = (self._star_detail_request_id or 0) + 1
  local cache = self:_get_or_create_info_cache(player_uid)
  if cache.invalidated then
    self:_destroy_info_cache(player_uid)
    cache = self:_get_or_create_info_cache(player_uid)
  end
  local cached_planet = cache.planet_info
  local has_cached = not_null(cached_planet) and cached_planet:IsValid()
  if has_cached then
    local star_obj = self:_try_get_info_star_obj(player_uid)
    if star_obj == 0 then
      Logger.Log(string.format("[StarFriend] create_player_model_and_star 缓存星球复用失败 uid=%s", tostring(player_uid)))
      if on_complete then
        on_complete(false)
      end
      return false
    end
    local ok, success = pcall(function()
      return self:_finish_player_model_and_star(player_uid)
    end)
    if on_complete then
      on_complete(ok and success)
    end
    return ok and success
  end
  self:_switch_out_current_planet(player_uid)
  Logger.Log(string.format("[StarFriend] create_player_model_and_star 无缓存,异步查DIY uid=%s", tostring(player_uid)))
  self:_query_and_create_planet(player_uid, function(planet_info)
    if planet_info == 0 or is_null(planet_info) or not planet_info:IsValid() then
      Logger.Log(string.format("[StarFriend] create_player_model_and_star 异步建星球失败 uid=%s", tostring(player_uid)))
      if on_complete then
        on_complete(false)
      end
      return
    end
    local ok, success = pcall(function()
      return self:_finish_player_model_and_star(player_uid)
    end)
    if on_complete then
      on_complete(ok and success)
    end
  end)
  return nil
end

function star_friend_module:_switch_out_current_planet(player_uid)
  if self._info_friend_uid == nil or self._info_friend_uid == player_uid then
    return
  end
  local current_uid = self._info_friend_uid
  local curr_cache = self:_get_or_create_info_cache(current_uid)
  local curr_star = curr_cache.planet_info
  if not_null(curr_star) and curr_star:IsValid() then
    self:_update_cache_state_on_switch_out(current_uid)
    CsFriendPlanetManagerUtil.PlanetATLSwitchOutCurrent()
    curr_star:SetActive(false)
    self:_set_player_model_active(curr_cache, false)
  end
  if curr_cache.invalidated then
    self:_destroy_info_cache(current_uid)
  end
end

function star_friend_module:_finish_player_model_and_star(player_uid)
  local success = self:_create_player_model_on_info_star(player_uid)
  if not success then
    Logger.Log(string.format("[StarFriend] _finish_player_model_and_star 玩家创建失败 uid=%s, 但星球已创建", tostring(player_uid)))
    return false
  end
  local cache = self:_get_or_create_info_cache(player_uid)
  local planet_info = cache.planet_info
  if planet_info ~= nil and planet_info:IsValid() then
    self:_apply_player_pose_if_needed(player_uid, planet_info.PlanetEntity.Guid)
  end
  self._info_friend_uid = player_uid
  Logger.Log(string.format("[StarFriend] _finish_player_model_and_star 成功 uid=%s player_guid=%s", tostring(player_uid), tostring(self._player_entity_guid)))
  return true
end

function star_friend_module:ste_info_star_distance(far, direct)
  local pos = self._info_star_tf.position
  local cache = self._info_friend_uid ~= nil and self:_get_or_create_info_cache(self._info_friend_uid) or nil
  local planet_info = cache ~= nil and cache.planet_info or nil
  if planet_info == nil then
    return
  end
  if far then
    self:exit_star_friend_near_camera()
    self:to_star_friend_info_camera()
    if not is_null(self._player_entity_guid) then
      CsSocialModuleUtil.SetPerformPlayerATL(self._player_entity_guid, true, direct, self._player_entity_tf.position, self._stand_player.position, planet_info.PlanetEntity.Guid)
    end
    if cache ~= nil then
      cache.player_pose = self.player_pose.sit
    end
  else
    self:exit_star_friend_camera()
    self:to_star_friend_near_camera()
    if not is_null(self._player_entity_guid) then
      CsSocialModuleUtil.SetPerformPlayerATL(self._player_entity_guid, false, direct, self._player_entity_tf.position, self._stand_player.position, planet_info.PlanetEntity.Guid)
    end
    CsFriendPlanetManagerUtil.RotatePlanetTowards(planet_info, self._info_star_tf.localRotation, 1)
    if cache ~= nil then
      cache.player_pose = self.player_pose.stand
    end
  end
end

function star_friend_module:play_planet_enter_atl()
  local cache = self._info_friend_uid ~= nil and self:_get_or_create_info_cache(self._info_friend_uid) or nil
  local planetInfo = cache ~= nil and cache.planet_info or nil
  if not planetInfo then
    return
  end
  local guid = planetInfo.PlanetEntity.Guid
  CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(guid)
  CsFriendPlanetManagerUtil.PlanetATLTryPlayEnter()
  CsCoroutineManagerUtil.Invoke(0.1, function()
    self:reset_planet_transform(guid)
  end)
end

function star_friend_module:play_planet_switch_atl()
  local cache = self._info_friend_uid ~= nil and self:_get_or_create_info_cache(self._info_friend_uid) or nil
  local planetInfo = cache ~= nil and cache.planet_info or nil
  if not planetInfo then
    return
  end
  local guid = planetInfo.PlanetEntity.Guid
  CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(guid)
  CsFriendPlanetManagerUtil.PlanetATLTryPlaySwitch()
  self:reset_planet_transform(guid)
end

function star_friend_module:play_planet_idle_atl()
  local cache = self._info_friend_uid ~= nil and self:_get_or_create_info_cache(self._info_friend_uid) or nil
  local planetInfo = cache ~= nil and cache.planet_info or nil
  if not planetInfo then
    return
  end
  local guid = planetInfo.PlanetEntity.Guid
  CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(guid)
  CsFriendPlanetManagerUtil.PlanetATLTryPlayIdle()
  self:reset_planet_transform(guid)
end

function star_friend_module:rotate_planet(delta_y)
  local cache = self._info_friend_uid ~= nil and self:_get_or_create_info_cache(self._info_friend_uid) or nil
  local planetInfo = cache ~= nil and cache.planet_info or nil
  if planetInfo == nil then
    return
  end
  local is_get, x, y, z, w = EntityUtil.try_get_entity_rotation_by_guid(planetInfo.PlanetEntity.Guid)
  if not is_get then
    return
  end
  local deltaRotation = Quaternion.Euler(0, delta_y, 0)
  local currRotation = Quaternion(x, y, z, w)
  local newRotation = currRotation * deltaRotation
  EntityUtil.set_entity_rotation_by_guid(planetInfo.PlanetEntity.Guid, newRotation.x, newRotation.y, newRotation.z, newRotation.w)
end

function star_friend_module:_try_get_info_star_obj(uid)
  local curr_star_info
  local current_uid = self._info_friend_uid
  local current_cache
  if current_uid ~= nil then
    current_cache = self:_get_or_create_info_cache(current_uid)
    local curr_cache = current_cache
    curr_star_info = curr_cache.planet_info
    if uid == current_uid and not_null(curr_star_info) then
      curr_star_info:SetActive(true)
      if curr_star_info:IsValid() then
        CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(curr_star_info.PlanetEntity.Guid)
      end
      Logger.Log(string.format("[StarFriend] _try_get_info_star 复用当前星球 uid=%s", tostring(uid)))
      return curr_star_info
    end
  end
  if not_null(curr_star_info) and curr_star_info:IsValid() then
    self:_update_cache_state_on_switch_out(current_uid)
    CsFriendPlanetManagerUtil.PlanetATLSwitchOutCurrent()
    curr_star_info:SetActive(false)
    self:_set_player_model_active(current_cache, false)
  end
  if current_cache ~= nil and current_cache.invalidated then
    self:_destroy_info_cache(current_uid)
  end
  local cache = self:_get_or_create_info_cache(uid)
  local target_star_info = cache.planet_info
  if not_null(target_star_info) and target_star_info:IsValid() then
    target_star_info:SetActive(true)
    self:reset_planet_transform(target_star_info.PlanetEntity.Guid)
    CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(target_star_info.PlanetEntity.Guid)
    cache.planet_info = target_star_info
    Logger.Log(string.format("[StarFriend] _try_get_info_star 复用缓存星球 uid=%s", tostring(uid)))
    return target_star_info
  end
  Logger.Log(string.format("[StarFriend] _try_get_info_star 需要新建星球 uid=%s is_far=%s", tostring(uid), tostring(self.is_far)))
  local planet_info = self:_create_planet(uid)
  return planet_info
end

function star_friend_module:_create_planet(uid, diy_entity_list)
  local position = self.is_far and Vector3(10000, 10000, 10000) or self._info_star_tf.position
  local has_diy = not_null(diy_entity_list) and diy_entity_list.Count ~= nil and diy_entity_list.Count > 0
  local ok, planet_info = pcall(function()
    if has_diy then
      return CS.miHoYo.HYG.MiniPlanetDIYPlanetFactory.CreateEditedPlanetByUid(uid, diy_entity_list, true, position, self._info_star_tf.localRotation, self._info_star_tf.localScale)
    else
      return CsFriendPlanetManagerUtil.CreateStaticPlanetEntity(uid, 1, true, position, self._info_star_tf.localRotation, self._info_star_tf.localScale)
    end
  end)
  if not ok or is_null(planet_info) or not planet_info:IsValid() then
    Logger.Log(string.format("[StarFriend] _create_planet 创建无效 uid=%s diy=%s err=%s", tostring(uid), tostring(has_diy), tostring(not ok and planet_info or "invalid")))
    return 0
  end
  CsFriendPlanetManagerUtil.PlanetATLSetCurrentPlanet(planet_info.PlanetEntity.Guid)
  local cache = self:_get_or_create_info_cache(uid)
  cache.planet_info = planet_info
  Logger.Log(string.format("[StarFriend] _create_planet 创建成功 uid=%s diy=%s pos=(%s,%s,%s)", tostring(uid), tostring(has_diy), tostring(position.x), tostring(position.y), tostring(position.z)))
  return planet_info
end

function star_friend_module:_query_and_create_planet(uid, callback)
  local request_id = self._star_detail_request_id
  CsSocialModuleUtil.QuerySocialPlayerDetail(uid, function(detail)
    if request_id ~= self._star_detail_request_id then
      return
    end
    local diy_entity_list = detail and detail.LittlePlanet and detail.LittlePlanet.EntityList or nil
    local planet_info = self:_create_planet(uid, diy_entity_list)
    if callback then
      callback(planet_info)
    end
  end)
end

function star_friend_module:reset_planet_transform(planet_guid)
  if not planet_guid then
    if self._info_friend_uid == nil then
      return
    end
    local cache = self:_get_or_create_info_cache(self._info_friend_uid)
    local planet_info = cache.planet_info
    if planet_info == nil then
      return
    end
    planet_guid = planet_info.PlanetEntity.Guid
  end
  local position = self._info_star_tf.position
  local rotation = self._info_star_tf.rotation
  EntityUtil.set_entity_position_by_guid(planet_guid, position.x, position.y, position.z)
  EntityUtil.set_entity_rotation_by_guid(planet_guid, rotation.x, rotation.y, rotation.z, rotation.w)
end

function star_friend_module:_create_player_model_on_info_star(uid)
  if self._info_friend_uid == uid and self._player_entity_guid ~= nil and self._player_entity_guid ~= 0 then
    Logger.Log(string.format("[StarFriend] _create_player 复用当前实体 uid=%s guid=%s", tostring(uid), tostring(self._player_entity_guid)))
    local cache = self:_get_or_create_info_cache(uid)
    self:_set_player_model_active(cache, true)
    return true
  end
  local cache = self:_get_or_create_info_cache(uid)
  if cache.player_guid ~= nil and cache.player_guid ~= 0 then
    Logger.Log(string.format("[StarFriend] _create_player 复用缓存实体 uid=%s guid=%s", tostring(uid), tostring(cache.player_guid)))
    self._player_entity_guid = cache.player_guid
    self:_set_player_model_active(cache, true)
    return true
  end
  local planet_info = cache.planet_info
  if planet_info == nil then
    Logger.Log(string.format("[StarFriend] _create_player planet_info为nil uid=%s", tostring(uid)))
    return false
  end
  local atl = self.is_far and ATLTagTags.Tags.atlstate_avatar_default_sit_sitonplanet or ATLTagTags.Tags.atlstate_avatar_basicperform_idle
  local guid = CsFriendPlanetManagerUtil.GeneratePlayerEntity(uid, planet_info, self.is_far, atl)
  if guid ~= nil and guid ~= 0 then
    cache.player_guid = guid
    cache.player_pose = self:_get_desired_player_pose()
    self._player_entity_guid = guid
    Logger.Log(string.format("[StarFriend] _create_player 新建成功 uid=%s guid=%s is_far=%s", tostring(uid), tostring(guid), tostring(self.is_far)))
    return true
  end
  Logger.Log(string.format("[StarFriend] _create_player GeneratePlayerEntity失败 uid=%s returned=%s", tostring(uid), tostring(guid)))
  return false
end

return star_friend_module
