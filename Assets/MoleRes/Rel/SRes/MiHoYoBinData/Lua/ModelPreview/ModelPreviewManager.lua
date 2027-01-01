local M = G.Class("ModelPreviewManager")
local LayerMask = CS.UnityEngine.LayerMask
local Bounds = CS.UnityEngine.Bounds
local rota_speed = 0.06
local manual_rota_speed = -0.12
local camera_z_offset = 3
local scale_ratio = 1
local local_angle_x = -26
local hidden_model_y = 10000
local rotator_origin_scale = 1
local avatar_scale_ratio = 2
local avatar_hide_fade_sec = 0.1
local BOUNDS_STABLE_MIN_FRAMES = 2
local BOUNDS_STABLE_FRAMES = 1
local BOUNDS_STABLE_TOLERANCE = 0.02
local BOUNDS_STABLE_MAX_FRAMES = 8
local TEMP_FIXED_LOCAL_BOUNDS = {
  [2066] = {
    cx = 0.0,
    cy = 0.413,
    cz = 0.043,
    sx = 1.178,
    sy = 0.826,
    sz = 1.117
  }
}
ModelPreviewLayout = {Center = 1, Middle = 2}

function M:__ctor()
  self._entity_guid = nil
  self._use_display_root = false
  self._display_guid = nil
  self._display_item_id = nil
  self._use_rack_bounds_request = false
  self._rack_bounds_applied = false
  self._rack_local_center_y = nil
  self._rack_fallback_warned = false
  self._model = nil
  self._model_path = nil
  self._is_show = false
  self._show_item_handler = nil
  self._rotate_trans = nil
  self._rotate_obj = nil
  self._scale_trans = nil
  self._scale_obj = nil
  self._preview_root_trans = nil
  self._preview_root_obj = nil
  self._model_layout_anchor_position = nil
  self._avatar_root_trans_tb = {}
  self._avatar_root_obj_tb = {}
  self._avatar_pose_trans_tb = {}
  self._perform_player_skip_dressup_holdable = false
  self.rect_utility = CS.UnityEngine.RectTransformUtility
  self._model_raw_data = {}
  self._model_rotate_speed = rota_speed
  self._gm_model_id = 0
  self._directional_light = nil
  self.mode_rotatable = true
  self.mode_auto_rotate = true
  self.mode_additional_rotate = 0
  self._use_adaptive_scale = true
  self._go_anim_effect = nil
  self._effect_root_trans = nil
  self._anim_root_trans = nil
  self._anim_root_obj = nil
  self._anim_component = nil
end

function M:get_directional_light()
  return self._directional_light
end

function M:close_directional_light()
  if not is_null(self._directional_light) then
    self._directional_light.enabled = false
  end
end

function M:open_directional_light()
  if not is_null(self._directional_light) then
    self._directional_light.enabled = true
  end
end

function M:_destroy_directional_light()
  if self._directional_light then
    UIUtil.destroy_go(self._directional_light.gameObject)
    self._directional_light = nil
  end
end

function M:_init()
  self._main_camera.transform:SetLocalScale(1, 1, 1)
  local go = CsUIUtil.LoadPrefab("SceneObj/ModelPreviewBaseRoot", self._main_camera.transform, 0)
  local is_loaded_root = not_null(go)
  if not is_loaded_root then
    go = GameObject("ModelPreviewBaseRoot")
    go.transform:SetParent(self._main_camera.transform)
  end
  local root_trans = go.transform
  local effect_root_go = self:_get_root_child_go(root_trans, "ModelEffectRoot", is_loaded_root)
  self._effect_root_trans = effect_root_go.transform
  self._preview_root_obj = self:_get_root_child_go(root_trans, "ModelPreviewRoot", is_loaded_root)
  self._preview_root_trans = self._preview_root_obj.transform
  self._preview_root_trans:SetLocalPosition(0, 0, 0)
  self._preview_root_trans:SetLocalEulerAngles(local_angle_x, 0, 0)
  self._preview_root_trans:SetLocalScale(1, 1, 1)
  self._rotate_obj = self:_get_root_child_go(self._preview_root_trans, "ModelRotateRoot", is_loaded_root)
  self._rotate_trans = self._rotate_obj.transform
  self._rotate_trans:SetLocalEulerAngles(0, 0, 0)
  self._rotate_trans:SetLocalPosition(0, 0, 0)
  self._scale_obj = self:_get_root_child_go(self._rotate_trans, "ModelScaleRoot", is_loaded_root)
  self._scale_trans = self._scale_obj.transform
  self._scale_trans:SetLocalEulerAngles(0, 0, 0)
  self._scale_trans:SetLocalPosition(0, 0, 0)
  self._scale_trans:SetLocalScale(1, 1, 1)
  self._anim_root_obj = self:_get_root_child_go(self._scale_trans, "AnimRoot", is_loaded_root)
  self._anim_root_trans = self._anim_root_obj.transform
  self._anim_component = self._anim_root_obj:GetComponent(typeof(CS.UnityEngine.Animation))
  self:_reset_anim_root()
  self._display_anchor_trans = GameObject("DisplayAnchor").transform
  self._display_anchor_trans:SetParent(self:_get_model_parent(), false)
  self:_reset_display_anchor()
  self._avatar_root_obj_tb[1] = self:_get_root_child_go(self._preview_root_trans, "AvatarRoot_1", is_loaded_root)
  self._avatar_root_trans_tb[1] = self._avatar_root_obj_tb[1].transform
  self._avatar_root_trans_tb[1]:SetLocalEulerAngles(0, 0, 0)
  self._avatar_root_trans_tb[1]:SetLocalPosition(0, 0, 0)
  self._avatar_root_obj_tb[2] = self:_get_root_child_go(self._preview_root_trans, "AvatarRoot_2", is_loaded_root)
  self._avatar_root_trans_tb[2] = self._avatar_root_obj_tb[2].transform
  self._avatar_root_trans_tb[2]:SetLocalEulerAngles(0, 0, 0)
  self._avatar_root_trans_tb[2]:SetLocalPosition(0, 0, 0)
  for i = 1, 2 do
    local pose_go = self:_get_root_child_go(self._avatar_root_trans_tb[i], "AvatarPose_" .. i, is_loaded_root)
    self._avatar_pose_trans_tb[i] = pose_go.transform
    self._avatar_pose_trans_tb[i]:SetLocalEulerAngles(0, 0, 0)
    self._avatar_pose_trans_tb[i]:SetLocalPosition(0, 0, 0)
    self._avatar_pose_trans_tb[i]:SetLocalScale(1, 1, 1)
  end
  ModelPreviewConfig.Preload()
  local_angle_x = ModelPreviewConfig.GetDefaultAngle()
  rota_speed = ModelPreviewConfig.GetDefaultRSpeed()
  scale_ratio = ModelPreviewConfig.GetDefaultModelScale()
  manual_rota_speed = ModelPreviewConfig.GetDefaultManualRSpeed()
  self._model_rotate_speed = rota_speed
end

function M:_get_root_child_go(parent_trans, child_path, is_loaded_root)
  local child_go
  if is_loaded_root then
    local child_trans = UIUtil.find_trans(parent_trans, child_path)
    if not is_null(child_trans) then
      child_go = child_trans.gameObject
    end
  end
  if not is_loaded_root or is_null(child_go) then
    child_go = GameObject(child_path)
    child_go.transform:SetParent(parent_trans)
  end
  return child_go
end

function M:_reset_anim_root()
  if is_null(self._anim_root_trans) then
    return
  end
  if not is_null(self._anim_component) then
    self._anim_component:Stop()
  end
  self._anim_root_trans:SetLocalPosition(0, 0, 0)
  self._anim_root_trans:SetLocalEulerAngles(0, 0, 0)
  self._anim_root_trans:SetLocalScale(1, 1, 1)
end

function M:reset_anim_and_effect_state()
  self:recycle_anim_effect()
  self:_reset_anim_root()
end

function M:play_animation_and_effect(anim_name, effect_name)
  self:recycle_anim_effect()
  self:_reset_anim_root()
  if not is_null(self._anim_component) and string.is_valid(anim_name) then
    self._anim_component:Stop()
    self._anim_component:Play(anim_name)
  end
  if string.is_valid(effect_name) then
    self._go_anim_effect = CsUIParticleManagerUtil.ShowParticleByTrans(effect_name, self._effect_root_trans, 1)
    if not_null(self._go_anim_effect) then
      local trans = self._go_anim_effect.transform
      trans:SetParent(self._effect_root_trans)
      trans:SetLocalPosition(0, 0, 0)
    end
  end
end

function M:recycle_anim_effect()
  if not is_null(self._go_anim_effect) then
    CsUIParticleManagerUtil.Recycle(self._go_anim_effect)
    self._go_anim_effect = nil
  end
  if not is_null(self._anim_component) then
    self._anim_component:Stop()
  end
end

function M:show_item_by_id(rect_trans, item_id, load_callback, layout, from_editor, color_variant_id, auto_rotate)
  if is_null(CsGameplayUtilitiesCameraUtil.GetMainCamera()) or is_null(UIManagerInstance.ui_camera) then
    Logger.LogWarning("show item failed point 5")
    return
  end
  local view_name
  if type(layout) == "table" then
    local opts = layout
    layout = opts.layout
    from_editor = opts.from_editor
    color_variant_id = opts.color_variant_id
    auto_rotate = opts.auto_rotate
    view_name = opts.view_name
  end
  if layout == nil then
    layout = ModelPreviewLayout.Middle
  end
  local request_view_name = type(view_name) == "string" and view_name ~= "" and view_name or nil
  local prev_view_name, prev_item_id = self._current_view_name, self._current_item_id
  self._current_view_name = request_view_name
  self._from_editor = from_editor
  if self._from_editor == nil then
    self._from_editor = false
  end
  if ApplicationUtil.IsEnableGM() and self._gm_model_id and self._gm_model_id ~= 0 then
    item_id = self._gm_model_id
    self._gm_model_id = 0
  end
  self._current_rect_trans = rect_trans
  self._current_item_id = item_id
  self._current_layout = layout
  self._color_variant_id = color_variant_id or 0
  if auto_rotate == nil then
    auto_rotate = true
  end
  self._main_camera = CsGameplayUtilitiesCameraUtil.GetMainCamera()
  self._ui_camera = UIManagerInstance.ui_camera
  self._auto_rotate_enabled = true
  if is_null(self._preview_root_trans) then
    self:_init()
  end
  self:reset_anim_and_effect_state()
  local model_path = self:get_model_asset(item_id)
  if model_path == nil or model_path == "" then
    Logger.LogWarning("show item failed point 6")
    return
  end
  local item_bag_type = item_module:get_item_bag_type_by_id(item_id)
  self.mode_rotatable = true
  self.mode_auto_rotate = auto_rotate
  self.mode_additional_rotate = 0
  if model_path ~= self._model_path or is_null(self._model) then
    self:set_mode_scale(1)
  end
  self:_inter_load_model(model_path, item_bag_type, item_id, function(need_resize)
    self._model_showing = true
    if need_resize then
      self._rotate_trans:SetLocalEulerAngles(0, 180, 0)
      self:set_mode_scale(1)
      self._cached_model_bounds = nil
      self:_set_rack_bounds_request(self:_resolve_use_rack_bounds(item_id, request_view_name or ""))
      self._pending_resize_co = self:_wait_bounds_stable_then_resize(rect_trans, layout, item_id, request_view_name, load_callback)
    elseif not is_null(self._model) then
      if prev_item_id ~= item_id or prev_view_name ~= request_view_name then
        self:_apply_cfg(item_id, request_view_name or "")
      end
      if load_callback then
        load_callback(self:_get_callback_guid())
      end
    end
  end)
  self._show_token = (self._show_token or 0) + 1
  return self._show_token
end

function M:show_react_item_by_id(rect_trans, should_refresh_avatar, item_id, skip_dressup_holdable)
  self:_show_react_item_by_id(rect_trans, should_refresh_avatar, item_id, nil, skip_dressup_holdable)
end

function M:show_react_item_by_id_with_depth(rect_trans, should_refresh_avatar, item_id, avatar_camera_depth_offset, skip_dressup_holdable)
  self:_show_react_item_by_id(rect_trans, should_refresh_avatar, item_id, avatar_camera_depth_offset, skip_dressup_holdable)
end

function M:_show_react_item_by_id(rect_trans, should_refresh_avatar, item_id, avatar_camera_depth_offset, skip_dressup_holdable)
  if is_null(CsGameplayUtilitiesCameraUtil.GetMainCamera()) or is_null(UIManagerInstance.ui_camera) then
    return
  end
  self._main_camera = CsGameplayUtilitiesCameraUtil.GetMainCamera()
  self._ui_camera = UIManagerInstance.ui_camera
  if is_null(self._preview_root_trans) then
    self:_init()
  end
  self:reset_anim_and_effect_state()
  self.mode_rotatable = false
  self.mode_auto_rotate = false
  self.mode_additional_rotate = 0
  local react_card_cfg = ExcelDataUtil.get_value(typeof(BReactionCardCfg), item_id)
  local unlock_reaction_id = react_card_cfg.unlockreactionid
  local reaction_cfg = ExcelDataUtil.get_value(typeof(BReactionCfg), unlock_reaction_id)
  local reaction_atl_name = string.lower(reaction_cfg.hostatltagname)
  if reaction_atl_name == nil or reaction_atl_name == "" then
    reaction_atl_name = string.lower(reaction_cfg.hostinviteatltagname)
  end
  self._reaction_atl = ATLTagTags.Tags[reaction_atl_name]
  self._reaction_cfg = self:get_reaction_cfg_data(self._reaction_atl, false)
  local is_double = reaction_cfg.participant == 2 and string.is_valid(reaction_cfg.guestatltagname)
  if is_double then
    local reaction_atl_name_double = string.lower(reaction_cfg.guestatltagname)
    self._reaction_atl_double = ATLTagTags.Tags[reaction_atl_name_double]
    self._reaction_cfg_double = self:get_reaction_cfg_data(self._reaction_atl_double, false)
  else
    self._reaction_atl_double = nil
    self._reaction_cfg_double = nil
  end
  self:_inter_load_avatar(rect_trans, should_refresh_avatar, is_double, avatar_camera_depth_offset, skip_dressup_holdable)
end

function M:show_entity_by_guid(rect_trans, guid, cfg_id, load_callback, auto_rotate)
  if is_null(CsGameplayUtilitiesCameraUtil.GetMainCamera()) or is_null(UIManagerInstance.ui_camera) then
    return
  end
  self._main_camera = CsGameplayUtilitiesCameraUtil.GetMainCamera()
  self._ui_camera = UIManagerInstance.ui_camera
  if is_null(self._preview_root_trans) then
    self:_init()
  end
  self:reset_anim_and_effect_state()
  self._from_editor = false
  if auto_rotate == nil then
    auto_rotate = true
  end
  self.mode_rotatable = true
  self.mode_auto_rotate = auto_rotate
  self._auto_rotate_enabled = auto_rotate
  self.mode_additional_rotate = 0
  self._current_rect_trans = rect_trans
  self._current_item_id = cfg_id
  self._current_layout = ModelPreviewLayout.Middle
  self._current_view_name = nil
  self:_destroy_model()
  self:_hide_avatar_model()
  self._preview_root_trans:SetLocalPosition(0, 0, 0)
  self._preview_root_trans:SetLocalEulerAngles(local_angle_x, 0, 0)
  self._rotate_trans:SetLocalEulerAngles(0, 0, 0)
  self._rotate_trans:SetLocalPosition(0, 0, 0)
  self._rotate_trans:SetLocalScale(rotator_origin_scale, rotator_origin_scale, rotator_origin_scale)
  self._scale_trans:SetLocalScale(1, 1, 1)
  self._entity_guid = guid
  self._model_path = nil
  self:reset_entity(guid, rect_trans)
  if is_null(self._model) then
    return
  end
  self._cached_model_bounds = nil
  self:_set_rack_bounds_request(self:_resolve_use_rack_bounds(cfg_id))
  self._pending_resize_co = CsCoroutineManagerUtil.InvokeNextFrame(function()
    self._pending_resize_co = nil
    if is_null(self._model) then
      return
    end
    local resize_succeeded, resize_failure_reason = self:_resize_model(rect_trans, ModelPreviewLayout.Middle)
    if not resize_succeeded then
      self:_restore_hidden_model_position(resize_failure_reason)
    end
    if cfg_id ~= nil then
      self:_apply_cfg(cfg_id)
    end
    UIUtil.set_active(self._model, true)
    if load_callback then
      load_callback(self:_get_callback_guid())
    end
  end)
  self._show_token = (self._show_token or 0) + 1
  return self._show_token
end

function M:sync_model_position_to_rect(rect_trans)
  if not self._model_showing or is_null(self._model) or is_null(rect_trans) or self._model_layout_anchor_position == nil then
    return false
  end
  local corners = CsUIUtil.GetWorldCorners(rect_trans)
  if corners.Count ~= 4 then
    return false
  end
  local left_up_pos = self:_get_world_pos(corners[1], true)
  local right_pos = self:_get_world_pos(corners[3], true)
  if left_up_pos == nil or right_pos == nil then
    return false
  end
  local anchor_position = (left_up_pos + right_pos) / 2
  self._preview_root_trans.position = self._preview_root_trans.position + anchor_position - self._model_layout_anchor_position
  self._model_layout_anchor_position = anchor_position
  return true
end

function M:show_centered_model_by_id()
end

function M:_inter_load_model(model_path, item_bag_type, item_id, load_action)
  local same_target
  if self._use_display_root then
    same_target = item_bag_type ~= ItemBagType.BagTypeBiota and item_id == self._display_item_id
  else
    same_target = model_path == self._model_path
  end
  if same_target then
    if not is_null(self._model) then
      if load_action then
        self:set_creature_color_variant(self._color_variant_id)
        self:_set_model_visible(true)
        load_action(false, self._model)
      end
      return
    end
    self._model_path = nil
  end
  self:_destroy_model()
  self:_hide_avatar_model()
  self._preview_root_trans:SetLocalPosition(0, 0, 0)
  self._preview_root_trans:SetLocalEulerAngles(local_angle_x, 0, 0)
  self._rotate_trans:SetLocalEulerAngles(0, 0, 0)
  self._rotate_trans:SetLocalPosition(0, 0, 0)
  self._rotate_trans:SetLocalScale(rotator_origin_scale, rotator_origin_scale, rotator_origin_scale)
  self._scale_trans:SetLocalScale(1, 1, 1)
  self._model_path = model_path
  local cache_path = model_path
  local captured_entity_guid
  if item_bag_type == ItemBagType.BagTypeBiota then
    self._entity_guid = EntityUtil.create_biota_preview_entity(item_id, function(go)
      self:_on_model_load(go, nil, cache_path, load_action, item_bag_type, item_id, nil, nil, captured_entity_guid)
    end)
    captured_entity_guid = self._entity_guid
    self:set_creature_color_variant(self._color_variant_id)
    CsCodexModuleUtil.PlayCreatureATLByEntityGuid(self._entity_guid, item_id)
  else
    self:_create_display_root(item_id, load_action)
  end
end

function M:_create_display_root(item_id, load_action)
  self._use_display_root = true
  self._display_item_id = item_id
  local ok, guid = pcall(EntityUtil.create_ui_preview_display_root, item_id, self._display_anchor_trans)
  if not ok or guid == nil or guid == 0 then
    self._use_display_root = false
    self._display_item_id = nil
    self._model_path = nil
    if load_action then
      load_action(false)
    end
    Logger.LogError("[ModelPreviewManager] create_ui_preview_display_root failed, item_id=" .. tostring(item_id) .. ", err=" .. tostring(guid))
    return
  end
  self._display_guid = guid
  self._entity_guid = guid
  local shown_once = false
  
  local function handle_state(state, degrade_reason)
    if not EntityUtil.is_display_state_success(state) then
      Logger.LogWarning("[ModelPreviewManager] display root failed, item_id=" .. tostring(item_id) .. ", reason=" .. tostring(degrade_reason))
      if not shown_once and load_action then
        load_action(false)
      end
      return
    end
    if not EntityUtil.is_display_state_visible(state) then
      if shown_once then
        EntityUtil.set_display_root_visible(guid, false)
      end
      return
    end
    if not shown_once then
      shown_once = true
      self:_on_display_root_ready(guid, item_id, load_action)
    else
      self:_on_display_root_replaced(guid, item_id)
    end
  end
  
  local function on_state_changed(cb_guid, state, degrade_reason)
    if cb_guid ~= self._display_guid then
      return
    end
    handle_state(state, degrade_reason)
  end
  
  local state = EntityUtil.get_display_root_state(guid)
  if not EntityUtil.is_display_state_success(state) then
    handle_state(state, EntityUtil.get_display_root_degrade_reason(guid))
    return
  end
  EntityUtil.subscribe_display_root_state(guid, on_state_changed)
end

function M:_on_display_root_ready(guid, config_id, load_action)
  self:_hide_avatar_model()
  self._is_cloth = item_module:get_item_bag_type_by_id(config_id) == ItemBagType.BagTypeCloth and not item_module:is_clothing_handheld(config_id)
  self._preview_root_trans:SetLocalPosition(0, 0, 0)
  self:_reset_display_anchor()
  self._model = self._display_anchor_trans
  if load_action then
    load_action(true)
  end
end

function M:_on_display_root_replaced(guid, item_id)
  if guid ~= self._display_guid or not self._model_showing then
    return
  end
  local rect_trans = self:get_current_rect_trans()
  self._cached_model_bounds = nil
  if rect_trans ~= nil then
    local resize_succeeded, resize_failure_reason = self:_resize_model(rect_trans, self._current_layout or ModelPreviewLayout.Middle)
    if not resize_succeeded then
      self:_restore_hidden_model_position(resize_failure_reason)
    end
    self:_apply_cfg(item_id)
  end
  EntityUtil.set_display_root_visible(guid, true)
end

function M:_reset_display_anchor()
  if is_null(self._display_anchor_trans) then
    return
  end
  self._display_anchor_trans:SetLocalPosition(0, 0, 0)
  self._display_anchor_trans:SetLocalEulerAngles(0, 0, 0)
  self._display_anchor_trans:SetLocalScale(1, 1, 1)
end

function M:_set_model_visible(visible)
  if self._use_display_root then
    EntityUtil.set_display_root_visible(self._display_guid, visible)
    return
  end
  if not is_null(self._model) then
    UIUtil.set_active(self._model, visible)
  end
end

function M:_get_callback_guid()
  return self._entity_guid or 0
end

function M:_inter_load_avatar(rect_trans, should_refresh_avatar, is_double, avatar_camera_depth_offset, skip_dressup_holdable)
  self:_destroy_model()
  local skip_holdable = skip_dressup_holdable == true
  if self._avatar_model ~= nil and not is_null(self._avatar_model[1]) and self._perform_player_skip_dressup_holdable ~= skip_holdable then
    self:destroy_avatar_model()
  end
  self._preview_root_trans:SetLocalPosition(0, 0, 0)
  self._preview_root_trans:SetLocalEulerAngles(local_angle_x, 0, 0)
  self._rotate_trans:SetLocalEulerAngles(0, 0, 0)
  self._rotate_trans:SetLocalPosition(0, 0, 0)
  self._rotate_trans:SetLocalScale(rotator_origin_scale, rotator_origin_scale, rotator_origin_scale)
  self._scale_trans:SetLocalScale(1, 1, 1)
  if self._perform_player_guid == nil then
    self._perform_player_guid = {}
    self._perform_player_creating = {}
    self._perform_player_hide = {}
    self._avatar_model = {}
  end
  self._perform_player_hide[1] = false
  self:_set_avatar_position(rect_trans, is_double, avatar_camera_depth_offset)
  if is_null(self._avatar_model[1]) and not self._perform_player_creating[1] then
    self._perform_player_creating[1] = true
    self._perform_player_skip_dressup_holdable = skip_holdable
    self._perform_player_guid[1] = EntityUtil.create_perform_player(true, function(avatar_go)
      self:_init_avatar(avatar_go, rect_trans, 1)
      self:_set_avatar_position(rect_trans, is_double, avatar_camera_depth_offset)
      if not is_double or not is_null(self._avatar_model[2]) then
        self:_avatar_play_atl()
      end
      if self._perform_player_hide[1] then
        if self._perform_player_guid ~= nil and self._perform_player_guid[1] ~= nil then
          EntityUtil.play_atl_with_tag(self._perform_player_guid[1], ATLTagTags.Tags.atlstate_avatar_basicperform_idleaction)
          EntityUtil.hide_or_show_avatar(self._perform_player_guid[1], false, self._perform_player_hide[1])
        end
        self._perform_player_hide[1] = false
      end
      self._perform_player_creating[1] = false
    end, skip_dressup_holdable)
    CsUIUtil.SetEntityIKActiveByGuid(self._perform_player_guid[1], false)
    EntityUtil.play_atl_with_tag(self._perform_player_guid[1], ATLTagTags.Tags.atlstate_avatar_fullbody_move_idle_locomotion_idleing)
  elseif not is_null(self._avatar_model[1]) then
    if should_refresh_avatar then
      EntityUtil.put_on_avatar_by_real_player(self._perform_player_guid[1])
    end
    if not is_null(self._perform_player_guid[1]) then
      EntityUtil.hide_or_show_avatar(self._perform_player_guid[1], true, 0.1)
    end
    if not is_double or not is_null(self._avatar_model[2]) then
      self:_avatar_play_atl()
    end
  end
  if is_double then
    self._perform_player_hide[2] = false
    if is_null(self._avatar_model[2]) and not self._perform_player_creating[2] then
      self._perform_player_creating[2] = true
      self._perform_player_guid[2] = EntityUtil.create_perform_player(false, function(avatar_go)
        self:_init_avatar(avatar_go, rect_trans, 2)
        self:_set_avatar_position(rect_trans, is_double, avatar_camera_depth_offset)
        if not is_null(self._avatar_model[1]) then
          self:_avatar_play_atl()
        end
        if self._perform_player_hide[2] then
          if self._perform_player_guid ~= nil and self._perform_player_guid[2] ~= nil then
            EntityUtil.play_atl_with_tag(self._perform_player_guid[2], ATLTagTags.Tags.atlstate_avatar_basicperform_idleaction)
            EntityUtil.hide_or_show_avatar(self._perform_player_guid[2], false, self._perform_player_hide[2])
          end
          self._perform_player_hide[2] = false
        end
        if self._perform_player_guid ~= nil and self._perform_player_guid[2] ~= nil then
          local pe2 = EntityUtil.get_entity(self._perform_player_guid[2])
          if not is_null(pe2) then
            CsGameplayUtilitiesDressupUtil.SetOverrideMaterial(pe2, "Avatar/PlayerAllBlack.mat")
          end
        end
        self._perform_player_creating[2] = false
      end, skip_dressup_holdable)
      CsUIUtil.SetEntityIKActiveByGuid(self._perform_player_guid[2], false)
      EntityUtil.play_atl_with_tag(self._perform_player_guid[2], ATLTagTags.Tags.atlstate_avatar_fullbody_move_idle_locomotion_idleing)
      local wearing_clothes = {}
      local data = ExcelDataUtil.get_value(typeof(BPlayerCfg), 168).paramstr
      if data then
        wearing_clothes = lua_str_split(data, ",", true)
      end
      local entity = EntityUtil.get_entity(self._perform_player_guid[2])
      for _, v in pairs(wearing_clothes) do
        CsGameplayUtilitiesDressupUtil.PutOnClothAndStyle(entity, v)
      end
    elseif not is_null(self._avatar_model[2]) and not is_null(self._perform_player_guid[2]) then
      EntityUtil.hide_or_show_avatar(self._perform_player_guid[2], true, 0.1)
      if not is_null(self._avatar_model[1]) then
        self:_avatar_play_atl()
      end
    end
  elseif not is_null(self._avatar_model[2]) and not is_null(self._perform_player_guid[2]) then
    EntityUtil.hide_or_show_avatar(self._perform_player_guid[2], false, 0.1)
  end
end

function M:_avatar_play_atl()
  if self._avatar_model == nil then
    return
  end
  if self._reaction_atl ~= nil and not is_null(self._avatar_model[1]) then
    EntityUtil.play_atl_with_tag(self._perform_player_guid[1], self._reaction_atl, function()
      EntityUtil.play_atl_with_tag(self._perform_player_guid[1], ATLTagTags.Tags.atlstate_avatar_fullbody_move_idle_locomotion_idleing)
    end)
    self._reaction_atl = nil
  end
  if self._reaction_atl_double ~= nil and not is_null(self._avatar_model[2]) then
    EntityUtil.play_atl_with_tag(self._perform_player_guid[2], self._reaction_atl_double, function()
      EntityUtil.play_atl_with_tag(self._perform_player_guid[2], ATLTagTags.Tags.atlstate_avatar_fullbody_move_idle_locomotion_idleing)
    end)
    self._reaction_atl_double = nil
  end
end

function M:_init_avatar(avatar_go, rect_trans, index)
  if self._avatar_model == nil then
    self._avatar_model = {}
  end
  self._avatar_model[index] = avatar_go.transform
  self._avatar_model[index]:SetParent(nil)
  avatar_go:SetLayer(LayerMask.NameToLayer("SceneProp"), true)
  CsUIUtil.DisableSphere(self._avatar_model[index])
  self._avatar_pose_trans_tb[index]:SetLocalEulerAngles(0, 0, 0)
  self._avatar_pose_trans_tb[index]:SetLocalPosition(0, 0, 0)
  self._avatar_pose_trans_tb[index]:SetLocalScale(1, 1, 1)
  self:_sync_avatar_entity_transform(index)
  self:_resize_avatar(index, rect_trans)
end

function M:_sync_avatar_entity_transform(index)
  local pose_trans = self._avatar_pose_trans_tb[index]
  local avatar_trans = self._avatar_model and self._avatar_model[index]
  if is_null(pose_trans) or is_null(avatar_trans) then
    return
  end
  local pos = pose_trans.position
  local rot = pose_trans.rotation
  local scale = pose_trans.lossyScale
  avatar_trans.position = pos
  avatar_trans.rotation = rot
  avatar_trans:SetLocalScale(scale.x, scale.y, scale.z)
  local guid = self._perform_player_guid and self._perform_player_guid[index]
  if guid == nil then
    return
  end
  EntityUtil.set_entity_position_by_guid(guid, pos.x, pos.y, pos.z)
  EntityUtil.set_entity_rotation_by_guid(guid, rot.x, rot.y, rot.z, rot.w)
  EntityUtil.set_entity_scale_by_guid(guid, scale.x, scale.y, scale.z)
end

function M:_on_model_load(go, handle, cache_path, load_action, item_bag_type, config_id, cloth_preview, _use_animator, callback_entity_guid)
  local wait_fish_animation_back = false
  if self._model_path ~= cache_path then
    if callback_entity_guid then
      EntityUtil.destroy_entity_by_guid(callback_entity_guid)
      if self._entity_guid == callback_entity_guid then
        self._entity_guid = nil
      end
    end
    Logger.LogWarning("show item failed point 7")
    return
  end
  if is_null(go) then
    Logger.LogWarning("show item failed point 8, go is nil for config_id: " .. tostring(config_id))
    return
  end
  if not is_null(self._model) then
    self:_destroy_model()
  end
  self:_hide_avatar_model()
  self._cloth_preview = cloth_preview
  self._is_cloth = item_bag_type == ItemBagType.BagTypeCloth and not item_module:is_clothing_handheld(config_id)
  self._preview_root_trans:SetLocalPosition(0, 0, 0)
  self._model = go.transform
  self:set_creature_color_variant(self._color_variant_id)
  self._model:SetParent(self:_get_model_parent())
  if self._model then
    local cmpt = UIUtil.find_cmpt(self._model, nil, typeof(CS.UnityEngine.Rigidbody))
    if not is_null(cmpt) then
      UIUtil.destroy_go(cmpt)
    end
    UIUtil.set_active(self._model, true)
    self._model:SetLocalPosition(0, hidden_model_y, 0)
    self._model:SetLocalEulerAngles(0, 0, 0)
    self:_lock_model_lod0(self._model)
    if config_id == 90021 then
      CsUIUtil.HideLineRender(self._model)
    end
  end
  self._model.gameObject:SetLayer(LayerMask.NameToLayer("SceneProp"), true)
  CsUIUtil.DisableSphere(self._model)
  self._show_item_handler = handle
  if load_action and wait_fish_animation_back == false then
    load_action(true)
  end
end

function M:_wait_bounds_stable_then_resize(rect_trans, layout, item_id, view_name, load_callback)
  local last_size = -1
  local stable_frames = 0
  local elapsed_frames = 0
  
  local function step()
    self._pending_resize_co = nil
    if is_null(self._model) then
      return
    end
    local bounds_size = self:_get_current_bounds_size_for_stability()
    elapsed_frames = elapsed_frames + 1
    if 0 < bounds_size and 0 < last_size and math.abs(bounds_size - last_size) <= last_size * BOUNDS_STABLE_TOLERANCE then
      stable_frames = stable_frames + 1
    else
      stable_frames = 0
    end
    last_size = bounds_size
    local settled = stable_frames >= BOUNDS_STABLE_FRAMES and elapsed_frames >= BOUNDS_STABLE_MIN_FRAMES
    local timed_out = elapsed_frames >= BOUNDS_STABLE_MAX_FRAMES
    if not settled and not timed_out then
      self._pending_resize_co = CsCoroutineManagerUtil.InvokeAfterFrames(1, step)
      return
    end
    if timed_out and not settled then
      Logger.LogWarning("[ModelPreviewManager] 等待包围盒稳定超时(" .. elapsed_frames .. " 帧), 按当前值自适应. item_id=" .. tostring(item_id) .. ", bounds=" .. tostring(bounds_size))
    end
    local resize_succeeded, resize_failure_reason = self:_resize_model(rect_trans, layout)
    if not resize_succeeded then
      self:_restore_hidden_model_position(resize_failure_reason)
    end
    self:_apply_cfg(item_id, view_name or "")
    self:_set_model_visible(true)
    if load_callback then
      load_callback(self:_get_callback_guid())
    end
  end
  
  return CsCoroutineManagerUtil.InvokeAfterFrames(1, step)
end

function M:_get_temp_fixed_local_bounds()
  if not self._use_display_root then
    return nil
  end
  return TEMP_FIXED_LOCAL_BOUNDS[self._display_item_id]
end

function M:_get_current_bounds_size_for_stability()
  local fixed_bounds = self:_get_temp_fixed_local_bounds()
  if fixed_bounds ~= nil then
    return math.max(fixed_bounds.sx, math.max(fixed_bounds.sy, fixed_bounds.sz))
  end
  if self._use_display_root and self._display_guid ~= nil and self._display_guid ~= 0 then
    local bounds = EntityUtil.get_display_root_local_bounds(self._display_guid)
    if self:_is_valid_bounds(bounds) then
      local s = bounds.size
      return math.max(s.x, math.max(s.y, s.z))
    end
    return 0
  end
  if is_null(self._model) then
    return 0
  end
  local bounds = CsUIUtil.GetStableCombinedBounds(self._model)
  if not self:_is_valid_bounds(bounds) then
    return 0
  end
  local s = bounds.size
  return math.max(s.x, math.max(s.y, s.z))
end

function M:_restore_hidden_model_position(reason)
  if is_null(self._model) then
    return
  end
  Logger.LogWarning("restore hidden model position, reason: " .. tostring(reason) .. ", path: " .. tostring(self._model_path))
  self._model:SetLocalPosition(0, 0, 0)
  self._rotate_trans:SetLocalPositionY(0)
  if self._inner_scale == nil or self._inner_scale ~= self._inner_scale then
    self._inner_scale = 1
  end
  self:_set_raw_data()
end

function M:_resize_model(rect_trans, layout, new_mode)
  if is_null(self._main_camera) or is_null(self._ui_camera) or is_null(rect_trans) then
    return false, "invalid camera or rect_trans"
  end
  local corners = CsUIUtil.GetWorldCorners(rect_trans)
  if corners.Count ~= 4 then
    return false, "invalid rect corners"
  end
  local left_pos = self:_get_world_pos(corners[0], new_mode)
  local left_up_pos = self:_get_world_pos(corners[1], new_mode)
  local right_pos = self:_get_world_pos(corners[3], new_mode)
  if right_pos == nil or left_pos == nil or left_up_pos == nil then
    return false, "invalid world position"
  end
  local model_middle_pos = (left_up_pos + right_pos) / 2
  local side = (right_pos - left_pos).magnitude
  local height = (left_pos - left_up_pos).magnitude
  local combined_bounds
  combined_bounds = self:get_combined_bounds(self._model, false)
  if combined_bounds == nil then
    Logger.LogWarning("no bounds found" .. self._model_path)
    return false, "no bounds found"
  end
  if combined_bounds.size.magnitude < 1.0E-4 then
    Logger.LogWarning("bounds size too small: " .. self._model_path)
    return false, "bounds size too small"
  end
  if layout == ModelPreviewLayout.Middle then
    local model_pos = model_middle_pos
    self._model_layout_anchor_position = model_pos
    local length = Vector2(combined_bounds.size.x, combined_bounds.size.z).magnitude
    local mode_height = combined_bounds.size.y + 0.5 * length * self:_calculate_offset()
    local vertical_ratio = height / mode_height
    local horizontal_ratio = side / length
    local ratio = math.min(vertical_ratio, horizontal_ratio)
    self:set_mode_scale(ratio * scale_ratio)
    self._inner_scale = ratio * scale_ratio
    local root_pos = model_pos
    self._preview_root_trans:SetLocalPosition(0, 0, 0)
    self._preview_root_trans:LookAt(root_pos)
    self._preview_root_trans:SetLocalEulerAnglesZ(0)
    self._preview_angle_offset = self._preview_root_trans.localEulerAngles
    self._preview_angle_offset_q = self._preview_root_trans.localRotation
    self._preview_root_trans:AddLocalEulerAnglesX(local_angle_x)
    self._preview_root_trans.position = root_pos
    local model_offset_y = self:_get_model_pivot_offset_y(combined_bounds)
    self._rotate_trans:SetLocalPositionY(0)
    self._model:SetLocalPositionY(-model_offset_y)
  elseif layout == ModelPreviewLayout.Center then
    local ratio = side / combined_bounds.size.magnitude
    self:set_mode_scale(ratio * scale_ratio)
    self._inner_scale = ratio * scale_ratio
    self._preview_root_trans:SetLocalEulerAngles(0, 0, 0)
    self._preview_angle_offset = self._preview_root_trans.localEulerAngles
    self._preview_angle_offset_q = self._preview_root_trans.localRotation
    local model_offset_y = self:_get_model_pivot_offset_y(combined_bounds)
    local offset_y = model_offset_y * self._inner_scale
    self._preview_root_trans.position = model_middle_pos
    self._preview_root_trans:AddLocalPositionY(-offset_y)
    self._rotate_trans:SetLocalPositionY(offset_y)
    self._model:SetLocalPositionY(-model_offset_y)
  else
    return false, "unsupported layout"
  end
  self:_set_raw_data()
  return true
end

function M:_resize_avatar(index, rect_trans)
  local avatar_trans = self._avatar_model and self._avatar_model[index]
  local pose_trans = self._avatar_pose_trans_tb[index]
  if is_null(avatar_trans) or is_null(pose_trans) then
    return
  end
  local corners = CsUIUtil.GetWorldCorners(rect_trans)
  if corners.Count == 4 then
    local left_pos = self:_get_world_pos(corners[0], true)
    local left_up_pos = self:_get_world_pos(corners[1], true)
    local right_pos = self:_get_world_pos(corners[3], true)
    if right_pos and left_pos then
      local combined_bounds
      combined_bounds = self:get_combined_bounds(avatar_trans, false)
      if self._avatar_inner_scale == nil then
        local side = (right_pos - left_pos).magnitude
        local height = (left_pos - left_up_pos).magnitude
        local length = Vector2(combined_bounds.size.x, combined_bounds.size.z).magnitude
        local mode_height = combined_bounds.size.y + 0.5 * length * self:_calculate_offset()
        local vertical_ratio = height / mode_height
        local horizontal_ratio = side / length
        local ratio = math.min(vertical_ratio, horizontal_ratio)
        self._avatar_inner_scale = ratio * avatar_scale_ratio
      end
      pose_trans:SetLocalScale(self._avatar_inner_scale, self._avatar_inner_scale, self._avatar_inner_scale)
      local offset_y = combined_bounds.size.y * self._avatar_inner_scale * 0.5
      pose_trans:SetLocalPositionY(-offset_y)
      pose_trans:SetLocalPositionZ(0)
      pose_trans:SetLocalPositionX(0)
      self:_sync_avatar_entity_transform(index)
    end
  end
end

function M:_set_avatar_position(rect_trans, is_double, avatar_camera_depth_offset)
  if self._avatar_model == nil or is_null(self._avatar_model[1]) then
    return
  end
  local corners = CsUIUtil.GetWorldCorners(rect_trans)
  if corners.Count == 4 then
    local left_pos = self:_get_world_pos(corners[0], true, avatar_camera_depth_offset)
    local left_up_pos = self:_get_world_pos(corners[1], true, avatar_camera_depth_offset)
    local right_pos = self:_get_world_pos(corners[3], true, avatar_camera_depth_offset)
    if right_pos and left_pos then
      local model_middle_pos = (left_up_pos + right_pos) / 2
      local model_pos = model_middle_pos
      local root_pos = model_pos
      self._rotate_trans:SetLocalPositionY(0)
      self._preview_root_trans:SetLocalPosition(0, 0, 0)
      self._preview_root_trans:LookAt(root_pos)
      self._preview_root_trans:SetLocalEulerAnglesZ(0)
      self._preview_angle_offset = self._preview_root_trans.localEulerAngles
      self._preview_angle_offset_q = self._preview_root_trans.localRotation
      self._preview_root_trans:AddLocalEulerAnglesX(local_angle_x)
      self._preview_root_trans.position = root_pos
    end
  end
  if self._avatar_inner_scale == nil then
    self._avatar_inner_scale = 1
  end
  if not is_double or is_null(self._avatar_model[2]) then
    self._avatar_root_trans_tb[1]:SetLocalPosition(0, 0, 0)
    self._avatar_root_trans_tb[1]:SetLocalEulerAngles(local_angle_x, 180, 0)
    self._avatar_pose_trans_tb[1]:SetLocalScale(self._avatar_inner_scale, self._avatar_inner_scale, self._avatar_inner_scale)
  else
    self._avatar_root_trans_tb[1]:SetLocalPosition(-0.25, 0, 0)
    self._avatar_root_trans_tb[2]:SetLocalPosition(0.25, 0, 0)
    self._avatar_root_trans_tb[1]:SetLocalEulerAngles(0, 90, -local_angle_x)
    self._avatar_root_trans_tb[2]:SetLocalEulerAngles(0, -90, local_angle_x)
    self._avatar_pose_trans_tb[1]:SetLocalScale(self._avatar_inner_scale, self._avatar_inner_scale, self._avatar_inner_scale)
    self._avatar_pose_trans_tb[2]:SetLocalScale(self._avatar_inner_scale, self._avatar_inner_scale, self._avatar_inner_scale)
  end
  if self._reaction_cfg ~= nil then
    self:set_avatar_cfg_data(self._reaction_cfg, 1)
  end
  if self._reaction_cfg_double ~= nil then
    self:set_avatar_cfg_data(self._reaction_cfg_double, 2)
  end
  self:_sync_avatar_entity_transform(1)
  self:_sync_avatar_entity_transform(2)
end

function M:_hide_avatar_model(instant)
  local fade_sec = instant and 0 or avatar_hide_fade_sec
  if self._avatar_model ~= nil and not is_null(self._avatar_model[1]) then
    if self._perform_player_guid ~= nil and self._perform_player_guid[1] ~= nil then
      EntityUtil.play_atl_with_tag(self._perform_player_guid[1], ATLTagTags.Tags.atlstate_avatar_basicperform_idleaction)
      EntityUtil.hide_or_show_avatar(self._perform_player_guid[1], false, fade_sec)
    end
    if not is_null(self._avatar_model[2]) and self._perform_player_guid ~= nil and self._perform_player_guid[2] ~= nil then
      EntityUtil.play_atl_with_tag(self._perform_player_guid[2], ATLTagTags.Tags.atlstate_avatar_basicperform_idleaction)
      EntityUtil.hide_or_show_avatar(self._perform_player_guid[2], false, fade_sec)
    end
  end
  if self._perform_player_creating ~= nil then
    if self._perform_player_creating[1] then
      self._perform_player_hide[1] = fade_sec
    end
    if self._perform_player_creating[2] then
      self._perform_player_hide[2] = fade_sec
    end
  end
  self._reaction_cfg = nil
  self._reaction_cfg_double = nil
end

function M:destroy_avatar_model()
  if self._avatar_model ~= nil and not is_null(self._avatar_model[1]) then
    if self._perform_player_guid ~= nil and self._perform_player_guid[1] ~= nil then
      EntityUtil.destroy_entity_by_guid(self._perform_player_guid[1])
      self._perform_player_guid[1] = nil
    else
      UIUtil.destroy_go(self._avatar_model[1].gameObject)
    end
    if not is_null(self._avatar_model[2]) then
      if self._perform_player_guid ~= nil and self._perform_player_guid[2] ~= nil then
        EntityUtil.destroy_entity_by_guid(self._perform_player_guid[2])
        self._perform_player_guid[2] = nil
      else
        UIUtil.destroy_go(self._avatar_model[2].gameObject)
      end
    end
    self._avatar_model = nil
    self._perform_player_guid = nil
    self._perform_player_creating = nil
    self._perform_player_hide = nil
    self._avatar_inner_scale = nil
  end
end

function M:reset_entity(guid)
  local is_get, entity_go = CsUIUtil.TryGetEntityMainObjectByGuid(guid)
  if not is_get or is_null(entity_go) then
    Logger.LogWarning("[ModelPreviewManager:reset_entity] entity main object not ready, guid=" .. tostring(guid))
    return
  end
  entity_go:SetLayer(LayerMask.NameToLayer("SceneProp"), true)
  self._model = entity_go.transform
  self._model_showing = true
  self._model:SetParent(self:_get_model_parent())
  CsUIUtil.DisableSphere(self._model)
  self._model:SetLocalPosition(0, hidden_model_y, 0)
  self._model:SetLocalEulerAngles(0, 0, 0)
  self:_lock_model_lod0(self._model)
  self:set_mode_scale(1)
end

function M:_lock_model_lod0(model_trans)
  if is_null(model_trans) then
    return
  end
  local loaders = model_trans:GetComponentsInChildren(typeof(CS.UnityEngine.MiHoYoLodLoader), true)
  if loaders == nil then
    return
  end
  for i = 0, loaders.Length - 1 do
    local loader = loaders[i]
    if not is_null(loader) then
      loader:PauseLodLoaderWithSpecificLodLevel(0)
      loader:ChangeToLodImmediately(0)
    end
  end
end

function M:record_model_data(position_rect_trans, size_rect_trans, new_mode, size_ratio)
  self._main_camera = CsGameplayUtilitiesCameraUtil.GetMainCamera()
  self._ui_camera = UIManagerInstance.ui_camera
  if is_null(self._main_camera) or is_null(self._ui_camera) or is_null(position_rect_trans) or is_null(size_rect_trans) then
    return
  end
  local position_corners = CsUIUtil.GetWorldCorners(position_rect_trans)
  local size_corners = CsUIUtil.GetWorldCorners(size_rect_trans)
  self._inner_scale = size_ratio * scale_ratio
  if position_corners.Count == 4 and size_corners.Count == 4 then
    self._left_pos = self:_get_world_pos(position_corners[0], new_mode)
    self._left_up_pos = self:_get_world_pos(position_corners[1], new_mode)
    self._right_pos = self:_get_world_pos(position_corners[3], new_mode)
    self._size_left_pos = self:_get_world_pos(size_corners[0], new_mode)
    self._size_up_pos = self:_get_world_pos(size_corners[1], new_mode)
    self._size_right_pos = self:_get_world_pos(size_corners[3], new_mode)
    if self._right_pos and self._left_pos and self._size_left_pos and self._size_right_pos then
      self._model_middle_pos = (self._left_up_pos + self._right_pos) / 2
      self._size_rect_width = (self._size_right_pos - self._size_left_pos).magnitude
    end
  end
end

function M:_resize_model_for_position_scale(position_rect_trans, size_rect_trans, layout, new_mode, size_ratio)
  if is_null(self._main_camera) or is_null(self._ui_camera) then
    return false, "invalid camera"
  end
  local combined_bounds = self:get_combined_bounds(self._model, false)
  if combined_bounds == nil then
    Logger.LogWarning("no bounds found" .. self._model_path)
    return false, "no bounds found"
  end
  local model_width = combined_bounds.size.x
  if model_width == nil or model_width < 1.0E-4 then
    return false, "model width too small"
  end
  if self._size_rect_width == nil then
    self:record_model_data(position_rect_trans, size_rect_trans, new_mode, size_ratio)
  end
  if self._size_rect_width == nil then
    return false, "invalid size rect"
  end
  local model_scale_ratio = self._size_rect_width * size_ratio / model_width
  if layout == ModelPreviewLayout.Center then
    if self._model_middle_pos == nil then
      return false, "invalid middle position"
    end
    self:set_mode_scale(model_scale_ratio)
    self._preview_root_trans:SetLocalEulerAngles(0, 0, 0)
    self._preview_angle_offset = self._preview_root_trans.localEulerAngles
    self._preview_angle_offset_q = self._preview_root_trans.localRotation
    self._rotate_trans:SetLocalPositionY(0)
    self._preview_root_trans.position = self._model_middle_pos
  else
    return false, "unsupported layout"
  end
  self:_set_raw_data()
  return true
end

function M:move_model_to_rect(duration, mode)
  if is_null(self._main_camera) or is_null(self._ui_camera) then
    return
  end
  if self._right_pos and self._left_pos then
    local target_pos
    if mode == "screen_middle" then
      target_pos = (self._size_up_pos + self._size_right_pos) / 2
    else
      target_pos = self._model_middle_pos
    end
    CsCoroutineManagerUtil.InvokeAfterFrames(2, function()
      self:_smooth_move_model(target_pos, duration)
    end)
  end
end

function M:_smooth_move_model(target_pos, duration)
  local start_pos = self._preview_root_trans.position
  local elapsed_time = 0
  
  local function move_step()
    if self._model == nil then
      return
    end
    elapsed_time = elapsed_time + Time.deltaTime
    local t = math.min(elapsed_time / duration, 1)
    self._preview_root_trans.position = Vector3.Lerp(start_pos, target_pos, t)
    self:_set_raw_data()
    if t < 1 then
      CsCoroutineManagerUtil.InvokeAfterFrames(1, move_step)
    end
  end
  
  move_step()
end

function M:_apply_cfg(item_id, view_name)
  if item_id == nil then
    return
  end
  self.model_preview_data = self:get_cfg_data(item_id, false, view_name)
  if self.model_preview_data ~= nil then
    self:set_cfg_data(self.model_preview_data)
  else
    local raw = self._model_raw_data
    local default_data = raw ~= nil and raw.preview_pos ~= nil and self:get_cfg_data(item_id, true, view_name) or nil
    if default_data ~= nil then
      self:set_cfg_data(default_data)
    else
      self._model_rotate_speed = rota_speed
    end
  end
end

function CalculateAngle(vectorA, vectorB)
  local dotProduct = vector3.Dot(vectorA.normalized, vectorB.normalized)
  local angle = math.acos(dotProduct) * 180 / math.pi
  return angle
end

function M:_set_raw_data()
  self._model_raw_data = {}
  self._model_raw_data.preview_pos = self._preview_root_trans.localPosition
  self._model_raw_data.preview_angle = self._preview_root_trans.localEulerAngles.x
  self._model_raw_data.model_euler_angle = self._model.localEulerAngles
  self._model_raw_data.model_center_pos = self._model.localPosition
  self._model_raw_data.inner_scale = self._inner_scale
  self._model_raw_data._preview_angle_offset = self._preview_angle_offset
  self._model_raw_data._preview_angle_offset_q = self._preview_angle_offset_q
end

function M:_calculate_offset()
  local angle_a = math.rad(math.abs(local_angle_x))
  return math.abs(math.sin(angle_a))
end

function M:_get_y_ratio(size)
  local longer = size.x > size.z and size.x or size.z
  return math.min(size.y / longer, 1)
end

function M:_is_valid_bounds(bounds)
  return bounds ~= nil and bounds.size ~= nil and bounds.size.magnitude >= 1.0E-4
end

function M:_get_entity_combined_bounds()
  if self._entity_guid == nil or self._entity_guid == 0 then
    return nil
  end
  local bounds = CsUIUtil.GetEntityBoundsByGuid(self._entity_guid)
  if self:_is_valid_bounds(bounds) then
    return bounds
  end
  return nil
end

function M:get_combined_bounds(model)
  if model == self._model and self._cached_model_bounds then
    return self._cached_model_bounds
  end
  if model == self._model and self._use_display_root then
    local bounds = self:_get_display_bounds_at_identity()
    self._cached_model_bounds = bounds
    return bounds
  end
  if model == self._model then
    self._rack_bounds_applied = false
    self._rack_local_center_y = nil
    if self._use_rack_bounds_request then
      self:_warn_rack_fallback("当前展示不走 DisplayRoot(无展架)")
    end
  end
  self:set_mode_scale(1)
  self:reset_mode_rotate()
  local bounds = CsUIUtil.GetStableCombinedBounds(model)
  if not self:_is_valid_bounds(bounds) and model == self._model then
    bounds = self:_get_entity_combined_bounds()
  end
  self:reset_mode_local_rotate()
  if model == self._model then
    self._cached_model_bounds = bounds
  end
  return bounds
end

function M:_get_display_bounds_at_identity()
  local local_bounds
  self._rack_bounds_applied = false
  self._rack_local_center_y = nil
  local fixed_bounds = self:_get_temp_fixed_local_bounds()
  if fixed_bounds ~= nil then
    self:set_mode_scale(1)
    self:reset_mode_rotate()
    local fixed_anchor_pos = self._model.position
    self:reset_mode_local_rotate()
    return Bounds(fixed_anchor_pos + Vector3(fixed_bounds.cx, fixed_bounds.cy, fixed_bounds.cz), Vector3(fixed_bounds.sx, fixed_bounds.sy, fixed_bounds.sz))
  end
  if self._use_rack_bounds_request then
    local rack_bounds = EntityUtil.get_display_rack_local_bounds(self._display_guid)
    if self:_is_valid_bounds(rack_bounds) then
      local_bounds = rack_bounds
      self._rack_bounds_applied = true
      self._rack_local_center_y = rack_bounds.center.y
    else
      self:_warn_rack_fallback("未获取到展架 bounds(无展架 / 展架未就绪)")
    end
  end
  if local_bounds == nil then
    local_bounds = EntityUtil.get_display_root_local_bounds(self._display_guid)
  end
  if not self:_is_valid_bounds(local_bounds) then
    return nil
  end
  self:set_mode_scale(1)
  self:reset_mode_rotate()
  local anchor_pos = self._model.position
  self:reset_mode_local_rotate()
  return Bounds(anchor_pos + local_bounds.center, local_bounds.size)
end

function M:_resolve_use_rack_bounds(item_id, view_name)
  if item_id == nil or item_id <= 0 then
    return false
  end
  local data = self:get_cfg_data(item_id, false, view_name)
  return data ~= nil and data.useRackBounds == true
end

function M:_set_rack_bounds_request(use_rack)
  self._use_rack_bounds_request = use_rack == true
  self._rack_fallback_warned = false
end

function M:_warn_rack_fallback(reason)
  if self._rack_fallback_warned then
    return
  end
  self._rack_fallback_warned = true
  Logger.LogWarning("[ModelPreviewManager] 配置要求按展架包围盒摆放, 但" .. reason .. ", 已回退整体包围盒. item_id=" .. tostring(self._current_item_id) .. ", view=" .. tostring(self._current_view_name or ""))
end

function M:_get_model_pivot_offset_y(combined_bounds)
  if self._rack_bounds_applied and self._rack_local_center_y ~= nil then
    return self._rack_local_center_y
  end
  return combined_bounds.size.y * 0.5
end

function M:_ensure_bounds_mode(use_rack)
  use_rack = use_rack == true
  if self._use_rack_bounds_request == true == use_rack then
    return
  end
  if is_null(self._model) or not self._model_showing then
    return
  end
  local rect_trans = self:get_current_rect_trans()
  if rect_trans == nil then
    return
  end
  self:_set_rack_bounds_request(use_rack)
  self._cached_model_bounds = nil
  local ok, reason = self:_resize_model(rect_trans, self._current_layout or ModelPreviewLayout.Middle)
  if not ok then
    self:_restore_hidden_model_position(reason)
  end
end

function M:_get_raw_size_bounds()
  if self._rack_bounds_applied and self._use_display_root then
    local b = EntityUtil.get_display_root_local_bounds(self._display_guid)
    if self:_is_valid_bounds(b) then
      return b
    end
  end
  return self._cached_model_bounds
end

function M:_get_display_world_bounds()
  local ok, cx, cy, cz, sx, sy, sz = EntityUtil.get_display_root_bounds(self._display_guid)
  if not ok then
    return nil
  end
  return Bounds(Vector3(cx, cy, cz), Vector3(sx, sy, sz))
end

function M:set_use_adaptive_scale(enabled)
  self._use_adaptive_scale = enabled ~= false
end

function M:_get_model_parent()
  if not_null(self._anim_root_trans) then
    return self._anim_root_trans
  end
  if not_null(self._scale_trans) then
    return self._scale_trans
  end
  return self._rotate_trans
end

function M:set_mode_scale(scale)
  if is_null(self._scale_trans) then
    return
  end
  self._scale_trans:SetLocalScale(scale, scale, scale)
end

function M:reset_mode_rotate()
  if self._model == nil then
    return
  end
  self._model.rotation = Quaternion.identity
end

function M:reset_mode_local_rotate()
  if self._model == nil then
    return
  end
  self._model.localRotation = Quaternion.identity
end

function M:_get_world_pos(pos, new_mode, camera_depth_offset)
  local vector = CsUIUtil.WorldToScreenPoint(self._ui_camera, pos)
  local world_pos = self:get_world_pos_by_ui(vector, new_mode, camera_depth_offset)
  return world_pos
end

function M:get_world_pos_by_ui(ui_pos, _new_mode, camera_depth_offset)
  local camera_depth = camera_z_offset + (camera_depth_offset or 0)
  if camera_depth <= 0 then
    Logger.LogWarning("[ModelPreviewManager] avatar camera depth must be greater than zero")
    camera_depth = camera_z_offset
  end
  return CsUIUtil.ScreenToWorldPoint(self._main_camera, Vector3(ui_pos.x, ui_pos.y, camera_depth))
end

function M:get_cam_local_pos_by_ui(ui_pos)
  local world_pos = self:get_world_pos_by_ui(ui_pos)
  local local_pos = self._main_camera.transform:InverseTransformPoint(world_pos)
  return local_pos
end

function M:_destroy_model()
  self._cached_model_bounds = nil
  self._model_layout_anchor_position = nil
  self:_set_rack_bounds_request(false)
  self._rack_bounds_applied = false
  self._rack_local_center_y = nil
  if self._pending_resize_co then
    CsCoroutineManagerUtil.StopCoroutine(self._pending_resize_co)
    self._pending_resize_co = nil
  end
  if self._pending_rebind_co then
    CsCoroutineManagerUtil.StopCoroutine(self._pending_rebind_co)
    self._pending_rebind_co = nil
  end
  if self._use_display_root then
    local guid = self._display_guid
    self._use_display_root = false
    self._display_guid = nil
    self._display_item_id = nil
    self._model_showing = false
    if guid ~= nil and guid ~= 0 then
      EntityUtil.destroy_display_root(guid)
    end
    if self._entity_guid == guid then
      self._entity_guid = nil
    end
    self._model = nil
    self._model_path = nil
    self._is_cloth = false
    self:_reset_display_anchor()
    return
  end
  if not is_null(self._model) then
    self._model_showing = false
    CsUIUtil.EnableSphere(self._model)
    if self._entity_guid then
      EntityUtil.destroy_entity_by_guid(self._entity_guid)
      self._entity_guid = nil
    else
      UIUtil.destroy_go(self._model.gameObject)
    end
    self._model = nil
    self._model_path = nil
    if self._is_cloth then
      if is_null(self._cloth_preview) == false then
        self._cloth_preview:Release()
      end
      self._cloth_preview = nil
    elseif self._show_item_handler and self._show_item_handler ~= 0 then
      CsUIUtil.DismissResource(self._show_item_handler)
    end
  elseif self._entity_guid then
    EntityUtil.destroy_entity_by_guid(self._entity_guid)
    self._entity_guid = nil
    self._model_path = nil
  end
  self._model = nil
end

function M:rebind_if_model_replaced(rect_trans, item_id, layout)
  if self._use_display_root then
    return true
  end
  if self._entity_guid == nil or self._entity_guid == 0 then
    return false
  end
  if layout == nil then
    layout = ModelPreviewLayout.Middle
  end
  if self._pending_rebind_co then
    CsCoroutineManagerUtil.StopCoroutine(self._pending_rebind_co)
    self._pending_rebind_co = nil
  end
  local guid = self._entity_guid
  local tries = 0
  
  local function try_bind()
    self._pending_rebind_co = nil
    if self._entity_guid ~= guid or not self._model_showing then
      return
    end
    local is_get, go = CsUIUtil.TryGetEntityMainObjectByGuid(guid)
    if is_get and not is_null(go) then
      if not is_null(self._model) and go.transform == self._model then
        return
      end
      self:reset_entity(guid, rect_trans)
      self._cached_model_bounds = nil
      self:_set_rack_bounds_request(self:_resolve_use_rack_bounds(item_id))
      local resize_succeeded, resize_failure_reason = self:_resize_model(rect_trans, layout)
      if not resize_succeeded then
        self:_restore_hidden_model_position(resize_failure_reason)
      end
      if item_id then
        self:_apply_cfg(item_id)
      end
      if not is_null(self._model) then
        UIUtil.set_active(self._model, true)
      end
      return
    end
    tries = tries + 1
    if 30 <= tries then
      return
    end
    self._pending_rebind_co = CsCoroutineManagerUtil.InvokeNextFrame(try_bind)
  end
  
  try_bind()
  return true
end

function M:hide(token, instant)
  if token ~= nil and token ~= self._show_token then
    return
  end
  self._hidden_token = self._show_token
  self._model_showing = false
  self.mode_rotatable = true
  self.mode_auto_rotate = true
  self.mode_additional_rotate = 0
  self:_destroy_model()
  self:_hide_avatar_model(instant)
  self:close_directional_light()
  self._current_rect_trans = nil
  self._current_item_id = 0
  self._current_view_name = nil
end

function M:is_preview_active(token)
  return token ~= nil and token == self._show_token and token ~= self._hidden_token
end

function M:update(deltaTime)
  if not self._model_showing or is_null(self._model) then
    return
  end
  if self.mode_rotatable and self.mode_auto_rotate then
    self._rotate_trans:AddLocalEulerAnglesY(360 * deltaTime * self._model_rotate_speed)
  end
end

function M:manual_rotate_model(delta)
  if self.mode_rotatable and not_null(self._rotate_trans) then
    self._rotate_trans:AddLocalEulerAnglesY(delta * manual_rota_speed)
  end
end

function M:on_pointer_down_on_model(evt)
  if evt.button ~= 0 then
    return
  end
  self.mode_auto_rotate = false
end

function M:on_drag_model(evt)
  if evt.button ~= 0 or self.mode_auto_rotate or not self.mode_rotatable then
    return
  end
  ModelPreviewManagerIns:manual_rotate_model(evt.delta.x)
end

function M:on_pointer_up_on_model(evt)
  if evt.button ~= 0 then
    return
  end
  if self._auto_rotate_enabled == false then
    return
  end
  self.mode_auto_rotate = true
end

function M:scale_model_parent(delta_scale, min_ratio, max_ratio)
  if not self._model_showing or is_null(self._model) then
    return
  end
  if is_null(self._scale_trans) then
    return
  end
  local local_scale = self._scale_trans.localScale.x
  local target_scale = local_scale + delta_scale
  local final_scale = math.min(math.max(min_ratio, target_scale), max_ratio)
  self._scale_trans:SetLocalScale(final_scale, final_scale, final_scale)
end

function M:play_pop_in(duration)
  if not self._model_showing or is_null(self._rotate_trans) then
    return
  end
  self._rotate_trans:SetLocalScale(0, 0, 0)
  self._rotate_trans:DOScale(rotator_origin_scale, duration or 0.15)
end

function M:reset_model_rotation()
  if self._rotate_trans then
    self._rotate_trans:SetLocalEulerAnglesY(0)
  end
end

function M:set_model_additional_rotation(y)
  if self._rotate_trans and self.cfg_data then
    self.mode_additional_rotate = y
    self._rotate_trans.localEulerAngles = self.cfg_data.objRotate
    if self:_apply_additional_rotate() then
      self._rotate_trans:AddLocalEulerAnglesY(self.mode_additional_rotate)
    end
  end
end

function M:_apply_additional_rotate()
  return self.mode_rotatable == false or self.mode_auto_rotate == false
end

function M:get_pos_offset_ratio()
  if self._use_adaptive_scale == false then
    return 1
  end
  local inner = self._inner_scale
  if inner == nil or inner ~= inner or inner <= 0 then
    return 1
  end
  return inner
end

function M:get_rotate_offset_ratio()
  if is_null(self._scale_trans) then
    return 1
  end
  local s = self._scale_trans.localScale.x
  if s == nil or s ~= s or s <= 0 then
    return 1
  end
  return s
end

function M:get_current_rect_trans()
  if is_null(self._current_rect_trans) then
    return nil
  end
  return self._current_rect_trans
end

function M:get_current_item_id()
  return self._current_item_id or 0
end

local function write_screen_point(tbl, prefix, camera, world_pos)
  local sp = CsUIUtil.WorldToScreenPoint(camera, world_pos)
  tbl[prefix .. "x"] = sp.x
  tbl[prefix .. "y"] = sp.y
end

function M:get_editor_state()
  local st = {}
  local showing = self._model_showing == true and not is_null(self._model)
  st.showing = showing
  st.item_id = self._current_item_id or 0
  st.model_path = self._model_path or ""
  st.layout = self._current_layout or ModelPreviewLayout.Middle
  st.view_name = self._current_view_name or ""
  st.inner_scale = self._inner_scale or 1
  st.real_size_factor = self._real_size_factor or 1
  st.pos_offset_ratio = self:get_pos_offset_ratio()
  st.rotate_offset_ratio = self:get_rotate_offset_ratio()
  st.mode_rotatable = self.mode_rotatable == true
  st.mode_auto_rotate = self.mode_auto_rotate == true
  st.additional_rotate = self.mode_additional_rotate or 0
  st.ready_item = self._editor_ready_item or 0
  st.screen_w = Screen.width
  st.screen_h = Screen.height
  st.has_rect = false
  local rect_trans = self:get_current_rect_trans()
  if rect_trans ~= nil and not is_null(self._ui_camera) then
    local corners = CsUIUtil.GetWorldCorners(rect_trans)
    if corners.Count == 4 then
      st.has_rect = true
      for i = 0, 3 do
        write_screen_point(st, "rect" .. i .. "_", self._ui_camera, corners[i])
      end
    end
  end
  st.has_bounds = false
  if showing and not is_null(self._main_camera) then
    local b
    if self._use_display_root then
      b = self:_get_display_world_bounds()
    else
      b = CsUIUtil.GetStableCombinedBounds(self._model)
      if not self:_is_valid_bounds(b) then
        b = self:_get_entity_combined_bounds()
      end
    end
    if self:_is_valid_bounds(b) then
      local min_x, min_y, max_x, max_y = math.huge, math.huge, -math.huge, -math.huge
      local c, e = b.center, b.extents
      for sx = -1, 1, 2 do
        for sy = -1, 1, 2 do
          for sz = -1, 1, 2 do
            local p = Vector3(c.x + e.x * sx, c.y + e.y * sy, c.z + e.z * sz)
            local sp = CsUIUtil.WorldToScreenPoint(self._main_camera, p)
            if 0 < sp.z then
              if min_x > sp.x then
                min_x = sp.x
              end
              if max_x < sp.x then
                max_x = sp.x
              end
              if min_y > sp.y then
                min_y = sp.y
              end
              if max_y < sp.y then
                max_y = sp.y
              end
            end
          end
        end
      end
      if min_x <= max_x and min_y <= max_y then
        st.has_bounds = true
        st.bounds_min_x, st.bounds_min_y = min_x, min_y
        st.bounds_max_x, st.bounds_max_y = max_x, max_y
      end
      st.bounds_size_x, st.bounds_size_y, st.bounds_size_z = b.size.x, b.size.y, b.size.z
    end
  end
  st.has_raw_size = false
  local raw_bounds = showing and self:_get_raw_size_bounds() or nil
  if raw_bounds ~= nil and self:_is_valid_bounds(raw_bounds) then
    local rs = raw_bounds.size
    st.has_raw_size = true
    st.raw_size_x, st.raw_size_y, st.raw_size_z = rs.x, rs.y, rs.z
  end
  st.use_rack_bounds = self._use_rack_bounds_request == true
  st.rack_bounds_applied = self._rack_bounds_applied == true
  st.host_window = ""
  if UIManagerInstance ~= nil and UIManagerInstance._window_stack ~= nil then
    local stack = UIManagerInstance._window_stack
    for i = #stack, 1, -1 do
      local w = stack[i]
      if w ~= nil and w.config ~= nil and w.config.prefab_path ~= nil then
        st.host_window = w.config.prefab_path
        break
      end
    end
  end
  return st
end

function M:get_camera_z_offset()
  return camera_z_offset
end

function M:refit_current(layout)
  if is_null(self._model) or not self._model_showing then
    return false, "no model"
  end
  local rect_trans = self:get_current_rect_trans()
  if rect_trans == nil then
    return false, "no rect"
  end
  if layout == nil then
    layout = self._current_layout or ModelPreviewLayout.Middle
  end
  self._current_layout = layout
  self._cached_model_bounds = nil
  self:_set_rack_bounds_request(self:_resolve_use_rack_bounds(self._current_item_id))
  local ok, reason = self:_resize_model(rect_trans, layout)
  if not ok then
    self:_restore_hidden_model_position(reason)
    return false, reason
  end
  if self._current_item_id ~= nil and self._current_item_id > 0 then
    self:_apply_cfg(self._current_item_id)
  end
  return true, ""
end

function M:set_cfg_data(cfg_data)
  if cfg_data == nil then
    return
  end
  self.cfg_data = cfg_data
  self:_ensure_bounds_mode(cfg_data.useRackBounds)
  if self._inner_scale == nil then
    self._inner_scale = 1
  end
  if self._inner_scale ~= self._inner_scale then
    return
  end
  local ratio = self:get_pos_offset_ratio()
  if self._model_raw_data._preview_angle_offset_q ~= nil then
    self._preview_root_trans.localRotation = self._model_raw_data._preview_angle_offset_q
  elseif self._model_raw_data._preview_angle_offset ~= nil then
    local a_offset = self._model_raw_data._preview_angle_offset
    self._preview_root_trans:SetLocalEulerAngles(a_offset.x, a_offset.y, a_offset.z)
  else
    self._preview_root_trans:SetLocalEulerAngles(0, 0, 0)
  end
  self._preview_root_trans:AddLocalEulerAnglesX(cfg_data.angle)
  self._real_size_factor = self:_get_real_size_factor(cfg_data)
  local model_scale = self._inner_scale * cfg_data.scale * self._real_size_factor
  self:set_mode_scale(model_scale)
  local preview_pos = cfg_data.posOffset * ratio + self._model_raw_data.preview_pos
  self._preview_root_trans.localPosition = preview_pos
  local model_offset = cfg_data.objRotatePosOffset + self._model_raw_data.model_center_pos
  self._model.localPosition = model_offset
  self._rotate_trans.localEulerAngles = cfg_data.objRotate
  if self:_apply_additional_rotate() then
    self._rotate_trans:AddLocalEulerAnglesY(self.mode_additional_rotate)
  end
  self._model_rotate_speed = cfg_data.rSpeed
end

function M:_get_real_size_factor(cfg_data)
  local preset = cfg_data and cfg_data.previewRealSizeFactor or 0
  if type(preset) == "number" and 0 < preset then
    return preset
  end
  local item_id = self._current_item_id
  if item_id == nil or item_id <= 0 then
    return 1
  end
  local bounds = self:_get_raw_size_bounds()
  if bounds == nil or not self:_is_valid_bounds(bounds) then
    return 1
  end
  local size = bounds.size
  local factor = ModelPreviewConfig.GetRealSizeFactor(item_id, self._current_view_name or "", size.x, size.y, size.z)
  if type(factor) ~= "number" or factor ~= factor or factor <= 0 then
    return 1
  end
  return factor
end

function M:set_avatar_cfg_data(cfg_data, index)
  if cfg_data == nil then
    return
  end
  if self._avatar_inner_scale == nil then
    self._avatar_inner_scale = 1
  end
  local scale = self._avatar_inner_scale * cfg_data.scale
  self._avatar_pose_trans_tb[index]:SetLocalScale(scale, scale, scale)
  local pos_x, pos_y, pos_z = self._avatar_root_trans_tb[index]:GetLocalPosition()
  self._avatar_root_trans_tb[index]:SetLocalPosition(pos_x + cfg_data.posOffset.x, pos_y + cfg_data.posOffset.y, pos_z + cfg_data.posOffset.z)
  local rota_x = self._avatar_root_trans_tb[index]:GetLocalEulerAnglesX()
  local rota_y = self._avatar_root_trans_tb[index]:GetLocalEulerAnglesY()
  local rota_z = self._avatar_root_trans_tb[index]:GetLocalEulerAnglesZ()
  self._avatar_root_trans_tb[index]:SetLocalEulerAngles(cfg_data.objRotate.x + rota_x, cfg_data.objRotate.y + rota_y, cfg_data.objRotate.z + rota_z)
  self:_sync_avatar_entity_transform(index)
end

function M:set_model_rotate(speed)
  self._model_rotate_speed = speed
end

function M:get_cfg_data(item_id, get_default_data, view_name)
  if item_id == nil then
    return
  end
  local data
  if data == nil then
    local effective_view_name = view_name
    if effective_view_name == nil then
      effective_view_name = self._current_view_name or ""
    end
    data = ModelPreviewConfig.GetConfigForView(item_id, effective_view_name, self._from_editor, get_default_data)
  else
    data.initialized = true
  end
  return data
end

function M:get_reaction_cfg_data(atl_tag, get_default_data)
  if atl_tag == nil then
    return
  end
  return ModelPreviewConfig.GetInteractionConfigByAtlTag(atl_tag, false, get_default_data)
end

function M:get_model_asset(item_id)
  local model_path
  if item_id == 20003 then
    model_path = "Item/1_Tool/20003_Item_1tool_fishploeDrop"
  elseif item_id == 20007 then
    model_path = "Entity/Item/1_Tool/107_ExtensionBoard/20007_Item_3SpecialTool_slope_preview"
  else
    model_path = EntityUtil.get_display_preview_asset_path(item_id)
    if string.is_valid(model_path) == false and item_module:is_furniture(item_id) then
      local cfg = BEntityCfg.GetConfig(item_id, IdType.Furniture)
      model_path = cfg and cfg.assetpath or nil
    end
  end
  return model_path
end

function M:set_gm_model_id(id)
  self._gm_model_id = id
end

function M:get_model()
  return self._model
end

function M:get_entity_guid()
  return self._entity_guid
end

function M:set_creature_color_variant(color_variant_id)
  self._color_variant_id = color_variant_id or 0
  if self._entity_guid == nil or self._entity_guid == 0 or self._use_display_root then
    return false
  end
  return CsUIUtil.SetCreatureColorVariantByEntityGuid(self._entity_guid, self._color_variant_id)
end

function M:show_model_by_path(path, rect_trans, load_callback, use_animator)
  self:_destroy_model()
  self:_hide_avatar_model()
  if string.is_valid(path) == false then
    return
  end
  if is_null(CsGameplayUtilitiesCameraUtil.GetMainCamera()) or is_null(UIManagerInstance.ui_camera) then
    return
  end
  self._main_camera = CsGameplayUtilitiesCameraUtil.GetMainCamera()
  self._ui_camera = UIManagerInstance.ui_camera
  if is_null(self._preview_root_trans) then
    self:_init()
  end
  self:reset_anim_and_effect_state()
  self._model_path = path
  self._current_view_name = nil
  local cache_path = path
  CsUIUtil.LoadPrefabAsync(path, function(go, handle)
    self:_on_model_load(go, handle, cache_path, function()
      self._model_showing = true
      self._rotate_trans:SetLocalEulerAngles(0, 180, 0)
      self:set_mode_scale(1)
      self._cached_model_bounds = nil
      self._pending_resize_co = CsCoroutineManagerUtil.InvokeNextFrame(function()
        self._pending_resize_co = nil
        if is_null(self._model) then
          return
        end
        local resize_succeeded, resize_failure_reason = self:_resize_model(rect_trans, ModelPreviewLayout.Center, true)
        if not resize_succeeded then
          self:_restore_hidden_model_position(resize_failure_reason)
        end
        self:_apply_cfg(-1)
        UIUtil.set_active(self._model, true)
        if load_callback then
          load_callback(self:_get_callback_guid())
        end
      end)
    end, 0, 0, nil, use_animator)
  end)
  self._show_token = (self._show_token or 0) + 1
  return self._show_token
end

function M:load_gallery_book_model(path, position_rect_trans, size_rect_trans, ratio, load_callback, use_animator)
  if string.is_valid(path) == false then
    return
  end
  if is_null(CsGameplayUtilitiesCameraUtil.GetMainCamera()) or is_null(UIManagerInstance.ui_camera) then
    return
  end
  self._main_camera = CsGameplayUtilitiesCameraUtil.GetMainCamera()
  self._ui_camera = UIManagerInstance.ui_camera
  if is_null(self._preview_root_trans) then
    self:_init()
  end
  self:reset_anim_and_effect_state()
  self._model_path = path
  local cache_path = path
  CsUIUtil.LoadPrefabAsync(path, function(go, handle)
    self:_on_model_load(go, handle, cache_path, function()
      self._model_showing = true
      self._rotate_trans:SetLocalEulerAngles(0, 180, 0)
      self:set_mode_scale(1)
      self._cached_model_bounds = nil
      self._pending_resize_co = CsCoroutineManagerUtil.InvokeNextFrame(function()
        self._pending_resize_co = nil
        if is_null(self._model) then
          return
        end
        local resize_succeeded, resize_failure_reason = self:_resize_model_for_position_scale(position_rect_trans, size_rect_trans, ModelPreviewLayout.Center, true, ratio)
        if not resize_succeeded then
          self:_restore_hidden_model_position(resize_failure_reason)
        end
        self._model:SetLocalPosition(0, 0, 0)
        UIUtil.set_active(self._model, true)
        if load_callback then
          load_callback(self:_get_callback_guid())
        end
      end)
    end, 0, 0, nil, use_animator)
  end)
end

return M
