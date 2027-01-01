level_module = level_module or {}

function level_module:_init_data()
  self._is_loading = false
end

local function is_cur_scene_of_type(game_scene_type)
  if not GameSceneUtility.HasScene() then
    return false
  end
  return GameSceneUtility.GetCurrentSceneType() == game_scene_type
end

local function get_cur_scene_id()
  return GameSceneUtility.GetCurrentSceneId()
end

local function get_cur_scene_type()
  return GameSceneUtility.GetCurrentSceneType()
end

function level_module:get_cur_scene_id()
  return get_cur_scene_id()
end

function level_module:cur_world_type_is_star_core()
  return is_cur_scene_of_type(GameSceneType.StarCore)
end

function level_module:cur_world_type_is_main()
  return is_cur_scene_of_type(GameSceneType.MainLevel)
end

function level_module:cur_world_type_is_material_star()
  return is_cur_scene_of_type(GameSceneType.MaterialStar)
end

function level_module:cur_world_type_is_on_line_square()
  return is_cur_scene_of_type(GameSceneType.OnlineSquare)
end

function level_module:cur_level_is_player_house()
  return GameSceneUtility.IsCurrentScenePlayerHome()
end

function level_module:cur_level_is_npc_house()
  return TagUtil.scene_config_has_tag(get_cur_scene_id(), SceneTags.Tags.special_npchome)
end

function level_module:cur_level_is_fish_island()
  return false
end

function level_module:cur_level_is_main()
  return get_cur_scene_id() == GameSceneCfg.MainLevelId
end

local NEIGHBOR_HUB_EXTRA_SCENE_ID = 10031

function level_module:is_in_self_main_island_or_indoor()
  if not CsGameplayUtilitiesWorldUtil.IsSelfWorld() then
    return false
  end
  local scene_id = get_cur_scene_id()
  if scene_id == GameSceneCfg.MainLevelId or scene_id == GameSceneCfg.PlayerHomeId or scene_id == GameSceneCfg.NeighborHubId or scene_id == NEIGHBOR_HUB_EXTRA_SCENE_ID then
    return true
  end
  return TagUtil.scene_config_has_tag(scene_id, SceneTags.Tags.special_npchome) or TagUtil.scene_config_has_tag(scene_id, SceneTags.Tags.special_omnigallery) or TagUtil.scene_config_has_tag(scene_id, SceneTags.Tags.special_glenngoods)
end

local COFFEE_RP_SCENE_ID = 10027
local COFFEE_RP_PRIVATE_SCENE_ID = 10029

function level_module:cur_level_is_coffee_rp()
  local scene_id = get_cur_scene_id()
  return scene_id == COFFEE_RP_SCENE_ID or scene_id == COFFEE_RP_PRIVATE_SCENE_ID
end

function level_module:get_cur_world_type(is_number)
  if is_number then
    return get_cur_scene_type()
  end
  return get_cur_scene_type()
end

function level_module:is_cur_public_scene()
  return GameSceneUtility.IsCurrentScenePublic()
end

function level_module:set_is_loading(is_loading)
  self._is_loading = is_loading or false
end

function level_module:get_is_loading()
  return self._is_loading
end

return level_module or {}
