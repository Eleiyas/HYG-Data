local EntityUtil = {}
EntityUtil.entity_lock_target_bits_type = {
  none = 0,
  player = 1,
  npc = 2
}

local function get_player_entity_guid()
  return CsUIUtil.GetPlayerEntityGuid()
end

local function get_entity(guid)
  return GameplayUtilities_Entities.GetEntity(guid)
end

local function get_entity_cfg_id(guid)
  return CsUIUtil.GetEntityCfgId(guid)
end

local function try_get_entity_position_by_guid(guid)
  return CsUIUtil.TryGetEntityPositionByGuid(guid)
end

local function set_entity_position_by_guid(guid, x, y, z)
  CsUIUtil.SetEntityPositionByGuid(guid, x, y, z)
end

local function set_entity_rotation_by_guid(guid, x, y, z, w)
  CsUIUtil.SetEntityRotationByGuid(guid, x, y, z, w)
end

local function set_entity_local_rotation_by_guid(guid, x, y, z, w)
  CsUIUtil.SetEntityLocalRotationByGuid(guid, x, y, z, w)
end

local function set_entity_scale_by_guid(guid, x, y, z)
  CsUIUtil.SetEntityScaleByGuid(guid, x, y, z)
end

local function try_get_entity_rotation_by_guid(guid)
  return CsUIUtil.TryGetEntityRotationByGuid(guid)
end

local function try_get_entity_local_rotation_by_guid(guid)
  return CsUIUtil.TryGetEntityLocalRotationByGuid(guid)
end

local function try_get_entity_scale_by_guid(guid)
  return CsUIUtil.TryGetEntityScaleByGuid(guid)
end

local function try_get_avatar_hand_tool_info(guid)
  return CsUIUtil.TryGetAvatarHandToolInfo(guid)
end

local function get_avatar_hand_tool_id(guid)
  return CsUIUtil.GetAvatarHandToolId(guid)
end

local function get_avatar_hand_tool_make_guid(guid)
  return CsUIUtil.GetAvatarHandToolMakeGuid(guid)
end

local function is_avatar_holding_axe(guid)
  return CsUIUtil.IsAvatarHoldingAxe(guid)
end

local function set_player_move(isActive)
  CsUIUtil.SetPlayerMove(isActive)
end

local function set_player_ability_input_active(isActive)
  CsUIUtil.SetPlayerAbilityInputActive(isActive)
end

local function is_player_run_active()
  return CsUIUtil.GetPlayerIsFastRun()
end

local function is_player_limit_run()
  return CsUIUtil.IsPlayerLimitFastRun()
end

local function is_npc(guid)
  return CsUIUtil.IsNpc(guid)
end

local function is_player(guid)
  return CsUIUtil.IsPlayer(guid)
end

local function is_valid(guid)
  return CsUIUtil.IsValid(guid)
end

local function is_authority_ready(guid)
  return CsUIUtil.IsAuthorityReady(guid)
end

local function create_biota_preview_entity(cfg_id, callback)
  return CsUIUtil.CreateBiotaPreviewEntity(cfg_id, callback)
end

local function create_ui_preview_display_root(cfg_id, anchor)
  return CsDisplayUtil.CreateUIPreviewDisplayRoot(cfg_id, anchor)
end

local function subscribe_display_root_state(guid, on_state_changed)
  CsDisplayUtil.SubscribeDisplayRootState(guid, on_state_changed)
end

local function get_display_root_degrade_reason(guid)
  return CsDisplayUtil.GetDisplayRootDegradeReason(guid)
end

local function destroy_display_root(guid)
  return CsDisplayUtil.DestroyDisplayRoot(guid)
end

local function switch_display_item(guid, cfg_id)
  return CsDisplayUtil.SwitchDisplayItem(guid, cfg_id)
end

local function get_display_root_state(guid)
  return CsDisplayUtil.GetDisplayRootState(guid)
end

local function get_display_preview_asset_path(cfg_id)
  return CsDisplayUtil.GetPreviewAssetPath(cfg_id)
end

local function set_display_root_visible(guid, visible)
  CsDisplayUtil.SetDisplayRootVisible(guid, visible)
end

local function get_display_root_local_bounds(guid)
  return CsDisplayUtil.GetDisplayRootLocalBounds(guid)
end

local function get_display_root_bounds(guid)
  return CsDisplayUtil.TryGetDisplayRootBounds(guid)
end

local function get_display_rack_local_bounds(guid)
  return CsDisplayUtil.GetDisplayRackLocalBounds(guid)
end

local function get_display_rack_bounds(guid)
  return CsDisplayUtil.TryGetDisplayRackBounds(guid)
end

local function is_display_state_success(state)
  return CsDisplayUtil.IsStateSuccess(state)
end

local function is_display_state_visible(state)
  return CsDisplayUtil.IsStateVisible(state)
end

local function destroy_entity_by_guid(guid)
  return CsUIUtil.DestroyEntityByGuid(guid)
end

local function start_ui_ability(ability_name)
  CsUIUtil.StartUIAbility(ability_name)
end

local function stop_ui_ability(ability_name)
  CsUIUtil.StopUIAbility(ability_name)
end

local function stop_phone_ability(ability_name)
  CsUIUtil.StopPhoneAbility()
end

local function create_virtual_npc(cfg_id, init_pos, init_rotation, on_main_game_obj_init, on_atl_init, lock_position)
  init_pos = init_pos or Vector3.zero
  init_rotation = init_rotation or Quaternion.identity
  lock_position = lock_position or false
  return CsUIUtil.CreateVirtualNpc(cfg_id, init_pos, init_rotation, on_main_game_obj_init, on_atl_init, lock_position)
end

local function play_atl_with_tag(guid, tag, on_end)
  CsUIUtil.PlayATLWithTag(guid, tag, on_end)
end

local function stop_atl_with_tag(guid, tag)
  CsUIUtil.StopATLWithTag(guid, tag)
end

local function move_atl_block_with_tag(guid, tag, block_index)
  CsUIUtil.MoveATLBlockWithTag(guid, tag, block_index)
end

local function hide_or_show_avatar(guid, isActive, lerpTime)
  CsUIUtil.HideOrShowAvatar(guid, isActive, lerpTime)
end

local function avatar_lerp_move_cam(guid, callback)
  CsUIUtil.AvatarLerpMoveCam(guid, callback)
end

local function hide_or_show_all_avatar(isActive, lerpTime, useDither)
  CsUIUtil.HideOrShowAllAvatar(isActive, lerpTime, useDither)
end

local function stop_avavar_move(guid)
  CsUIUtil.StopAvatarMove(guid)
end

local function get_display_name_by_guid(guid)
  return CsUIUtil.GetEntityDisplayNameByGuid(guid)
end

local function get_plant_info_by_guid(guid)
  return CsUIUtil.GetPlantInfoByCropStatPanelGuid(guid)
end

local function get_flower_info_by_guid(guid)
  return CsUIUtil.GetFlowerInfoByGuid(guid)
end

local function get_crop_care_record_info_by_guid(guid)
  return CsUIUtil.GetCropCareRecordInfoByCropStatPanelGuid(guid)
end

local function get_fertilizer_blend_info_by_guid(guid)
  return CsUIUtil.GetFertilizerBlendInfoByGuid(guid)
end

local function get_cfg_id_by_guid(guid)
  return CsUIUtil.GetEntityConfigIdByGuid(guid)
end

local function get_entity_name(guid)
  return CsUIUtil.GetEntityName(guid)
end

local function get_entity_title(guid)
  return CsUIUtil.GetDisplayTitle(guid)
end

local function get_player_name_by_player_uid(uid)
  return CsUIUtil.GetPlayerNameByPlayerUid(uid)
end

local function get_all_player_entity_guids()
  return CsUIUtil.GetAllPlayerEntityGuid()
end

local function get_player_uid_by_entity_guid(guid)
  return CsUIUtil.GetPlayerUidByEntityGuid(guid)
end

local function get_all_npc_entity_guids()
  return CsUIUtil.GetAllNpcEntityGuid()
end

local function get_avatar_server_data_by_guid(guid)
  return CsUIUtil.GetAvatarServerDataByGuid(guid)
end

local function turn_avatar(guid, target, withLerpAnim, speed, callback)
  CsUIUtil.TurnAvatar(guid, target, withLerpAnim, speed, callback)
end

local function set_main_object_active(guid, is_active, is_recursive)
  CsUIUtil.SetMainObjectActiveByGuid(guid, is_active, is_recursive)
end

local function broadcast_entity_event(event_tag, custom_data)
  CsUIUtil.BroadcastEntityEvent(event_tag, custom_data)
end

local function send_entity_event(guid, event_tag, instigator, target, custom_data)
  CsUIUtil.SendEntityEvent(guid, event_tag, instigator, target, custom_data)
end

local function get_all_equip_clothe_guids_by_guid(guid)
  return list_to_table(CsUIUtil.GetAllEquipClotheGuidsByGuid(guid))
end

local function get_entities_by_config_id(cfg_id)
  return CsUIUtil.GetEntityByConfigId(cfg_id)
end

local function show_entity_bubble(guid, content, duration, distance)
  CsUIUtil.ShowEntityBubble(guid, content, duration, distance)
end

local function pause_npc_ai(guid)
  CsUIUtil.PauseNpcAI(guid)
end

local function resume_npc_ai(guid)
  CsUIUtil.ResumeNpcAI(guid)
end

local function get_entity_scene_type_by_guid(guid)
  return CsUIUtil.GetEntitySceneTypeByGuid(guid)
end

local function get_npc_guid_by_config_id(npc_id)
  return CsUIUtil.GetNpcGuidByConfigId(npc_id)
end

local function create_perform_player(use_real_player, callback, skip_dressup_holdable)
  return CsUIUtil.CreatePerformPlayer(use_real_player, callback, skip_dressup_holdable == true)
end

local function put_on_avatar_by_real_player(guid)
  return CsUIUtil.PutOnAvatarByRealPlayer(guid)
end

local function get_player_entity_guid_by_uid(uid)
  return CsUIUtil.GetPlayerEntityGuidByUid(uid)
end

local function get_stall_info_by_guid(guid)
  return CsUIUtil.GetStallInfoByGuid(guid)
end

EntityUtil.get_player_entity_guid = get_player_entity_guid
EntityUtil.get_entity = get_entity
EntityUtil.get_entity_cfg_id = get_entity_cfg_id
EntityUtil.get_entities_by_config_id = get_entities_by_config_id
EntityUtil.try_get_entity_position_by_guid = try_get_entity_position_by_guid
EntityUtil.try_get_entity_scale_by_guid = try_get_entity_scale_by_guid
EntityUtil.try_get_entity_rotation_by_guid = try_get_entity_rotation_by_guid
EntityUtil.try_get_entity_local_rotation_by_guid = try_get_entity_local_rotation_by_guid
EntityUtil.set_entity_local_rotation_by_guid = set_entity_local_rotation_by_guid
EntityUtil.set_entity_rotation_by_guid = set_entity_rotation_by_guid
EntityUtil.set_entity_position_by_guid = set_entity_position_by_guid
EntityUtil.set_entity_scale_by_guid = set_entity_scale_by_guid
EntityUtil.try_get_avatar_hand_tool_info = try_get_avatar_hand_tool_info
EntityUtil.get_avatar_hand_tool_make_guid = get_avatar_hand_tool_make_guid
EntityUtil.get_avatar_hand_tool_id = get_avatar_hand_tool_id
EntityUtil.is_avatar_holding_axe = is_avatar_holding_axe
EntityUtil.set_player_move = set_player_move
EntityUtil.set_player_ability_input_active = set_player_ability_input_active
EntityUtil.is_player_run_active = is_player_run_active
EntityUtil.is_player_limit_run = is_player_limit_run
EntityUtil.stop_avavar_move = stop_avavar_move
EntityUtil.create_biota_preview_entity = create_biota_preview_entity
EntityUtil.create_ui_preview_display_root = create_ui_preview_display_root
EntityUtil.subscribe_display_root_state = subscribe_display_root_state
EntityUtil.get_display_root_degrade_reason = get_display_root_degrade_reason
EntityUtil.destroy_display_root = destroy_display_root
EntityUtil.switch_display_item = switch_display_item
EntityUtil.get_display_root_state = get_display_root_state
EntityUtil.get_display_preview_asset_path = get_display_preview_asset_path
EntityUtil.set_display_root_visible = set_display_root_visible
EntityUtil.get_display_root_local_bounds = get_display_root_local_bounds
EntityUtil.get_display_root_bounds = get_display_root_bounds
EntityUtil.get_display_rack_local_bounds = get_display_rack_local_bounds
EntityUtil.get_display_rack_bounds = get_display_rack_bounds
EntityUtil.is_display_state_success = is_display_state_success
EntityUtil.is_display_state_visible = is_display_state_visible
EntityUtil.destroy_entity_by_guid = destroy_entity_by_guid
EntityUtil.turn_avatar = turn_avatar
EntityUtil.pause_npc_ai = pause_npc_ai
EntityUtil.resume_npc_ai = resume_npc_ai
EntityUtil.is_npc = is_npc
EntityUtil.is_player = is_player
EntityUtil.is_valid = is_valid
EntityUtil.is_authority_ready = is_authority_ready
EntityUtil.hide_or_show_avatar = hide_or_show_avatar
EntityUtil.avatar_lerp_move_cam = avatar_lerp_move_cam
EntityUtil.hide_or_show_all_avatar = hide_or_show_all_avatar
EntityUtil.create_virtual_npc = create_virtual_npc
EntityUtil.play_atl_with_tag = play_atl_with_tag
EntityUtil.stop_atl_with_tag = stop_atl_with_tag
EntityUtil.move_atl_block_with_tag = move_atl_block_with_tag
EntityUtil.get_entity_name = get_entity_name
EntityUtil.get_entity_title = get_entity_title
EntityUtil.get_player_name_by_player_uid = get_player_name_by_player_uid
EntityUtil.get_all_player_entity_guids = get_all_player_entity_guids
EntityUtil.get_player_uid_by_entity_guid = get_player_uid_by_entity_guid
EntityUtil.get_all_npc_entity_guids = get_all_npc_entity_guids
EntityUtil.get_avatar_server_data_by_guid = get_avatar_server_data_by_guid
EntityUtil.get_plant_info_by_guid = get_plant_info_by_guid
EntityUtil.get_flower_info_by_guid = get_flower_info_by_guid
EntityUtil.get_crop_care_record_info_by_guid = get_crop_care_record_info_by_guid
EntityUtil.get_fertilizer_blend_info_by_guid = get_fertilizer_blend_info_by_guid
EntityUtil.get_display_name_by_guid = get_display_name_by_guid
EntityUtil.get_cfg_id_by_guid = get_cfg_id_by_guid
EntityUtil.set_main_object_active = set_main_object_active
EntityUtil.broadcast_entity_event = broadcast_entity_event
EntityUtil.send_entity_event = send_entity_event
EntityUtil.get_all_equip_clothe_guids_by_guid = get_all_equip_clothe_guids_by_guid
EntityUtil.start_ui_ability = start_ui_ability
EntityUtil.stop_ui_ability = stop_ui_ability
EntityUtil.stop_phone_ability = stop_phone_ability
EntityUtil.show_entity_bubble = show_entity_bubble
EntityUtil.get_entity_scene_type_by_guid = get_entity_scene_type_by_guid
EntityUtil.get_npc_guid_by_config_id = get_npc_guid_by_config_id
EntityUtil.create_perform_player = create_perform_player
EntityUtil.put_on_avatar_by_real_player = put_on_avatar_by_real_player
EntityUtil.get_player_entity_guid_by_uid = get_player_entity_guid_by_uid
EntityUtil.get_stall_info_by_guid = get_stall_info_by_guid
return EntityUtil
