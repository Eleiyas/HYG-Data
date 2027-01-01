local friend_data = G.Class("FriendDataBase")

function friend_data:init_with_server_data(server_data, friend_data_type)
  if is_null(server_data) then
    return
  end
  self.friend_data_type = friend_data_type
  self.uid = server_data.Uid
  self.avatar_id = server_data.AvatarId
  self.nick_name = server_data.Nickname
  self.is_online = server_data.IsOnline
  self.current_title_list = list_to_table(server_data.CurrentTitleList)
  local gp = server_data.GenderPreference
  self.gender_preference = social_module:proto_gp_to_gender_tag(gp)
  Logger.Log("[GenderPreference] FriendDataBase.init: uid=" .. tostring(self.uid) .. " proto_gp=" .. tostring(gp) .. " => " .. tostring(self.gender_preference))
  self.galaxy_id = server_data.GalaxyType
  self.signature = server_data.Signature
  self.main_land_name = server_data.MainLandName
  self.last_online_time = server_data.LastOnlineTime
  self.is_theme_season_open = server_data.IsThemeSeasonOpen
  self.theme_season_id = server_data.ThemeSeasonId
  self.has_single_bp = server_data.HasSingleBp
  self.forbid_bp_gift_reason = server_data.ForbidBpGiftReason
  self.chat_permission = server_data.ChatPermission
  self.daily_up_lucky_bag_id = server_data.DailyUpLuckyBagId
  self.request_time = 0
  self.scene_info = {scene_id = 0}
  self.scene_info.player_scene = nil
  self.scene_info.public_scene = nil
  if not is_null(server_data.SceneInfo) then
    self.scene_info.scene_id = server_data.SceneInfo.SceneId
    if not is_null(server_data.SceneInfo.PlayerScene) then
      self.scene_info.player_scene = {}
      self.scene_info.player_scene.owner_uid = server_data.SceneInfo.PlayerScene.OwnerUid
      self.scene_info.player_scene.is_star = server_data.SceneInfo.PlayerScene.IsStar
    end
    if not is_null(server_data.SceneInfo.PublicScene) then
      self.scene_info.public_scene = {}
    end
  end
end

function friend_data:in_other_world()
  if is_null(self.scene_info.player_scene) then
    return false
  end
  return self.scene_info.player_scene.owner_uid ~= self.uid
end

function friend_data:in_self_world()
  if is_null(self.scene_info.player_scene) then
    return false
  end
  return self.scene_info.player_scene.owner_uid == self.uid
end

function friend_data:in_public_scene()
  return not is_null(self.scene_info.public_scene)
end

function friend_data:get_signature()
  return string.is_valid(self.signature) and self.signature or UIUtil.get_text_by_id("Signature_Empty")
end

function friend_data:is_material_star()
  local cfg = level_module:get_world_cfg_by_id(self.scene_info.scene_id)
  if is_null(cfg) then
    return false
  end
  return cfg.GameSceneType == GameSceneType.MaterialStar
end

function friend_data:update_player_info(player_info)
  friend_data.init_with_server_data(self, player_info, self.friend_data_type)
end

return friend_data
