new_blueprint_module = new_blueprint_module or {}
new_blueprint_module.custom_own_state = {
  none = 0,
  partial = 1,
  all = 2,
  blocked = 3,
  scene_invalid = 4
}
new_blueprint_module.review_status = {
  none = 0,
  pending = 1,
  approved = 2,
  rejected = 3
}

function new_blueprint_module:init_data()
  self._place_mode = false
  self._place_origin = nil
  self._entering_place_req = nil
  self._pending_place_request = nil
  self._next_place_request_id = 0
  self._import_dialog_guid = nil
end

function new_blueprint_module:clear_data()
  self._place_mode = nil
  self._place_origin = nil
  self._entering_place_req = nil
  self._pending_place_request = nil
  self._place_report_ctx = nil
  self._import_dialog_guid = nil
  if world_editor_module ~= nil then
    world_editor_module:clear_blueprint_pending_intents()
  end
end

new_blueprint_module.place_origin = {handbook = 1, world_editor = 2}

function new_blueprint_module:is_in_blueprint_place_mode()
  return self._place_mode == true
end

function new_blueprint_module:set_blueprint_place_mode(on)
  self._place_mode = on == true
end

function new_blueprint_module:set_blueprint_place_origin(origin)
  self._place_origin = origin
end

function new_blueprint_module:get_blueprint_place_origin()
  return self._place_origin or self.place_origin.handbook
end

function new_blueprint_module:try_block_place_with_tip(domain, key, scene_type)
  local own_state = CsNewBlueprintModuleUtil.GetBlueprintOwnState(domain, key, scene_type)
  local states = self.custom_own_state
  if own_state == states.none then
    UIUtil.show_tips_by_text_id("Blueprint_UI_009")
    return true
  end
  if own_state == states.blocked then
    UIUtil.show_tips_by_text_id("WorldEditor_BatchHold_ItemNotEnough_2")
    return true
  end
  if own_state == states.scene_invalid then
    UIUtil.show_tips_by_text_id("WorldEditor_Blueprint_HasInvalidEntity")
    return true
  end
  return false
end

function new_blueprint_module:show_place_notice_tips(domain, key, scene_type)
  if CsNewBlueprintModuleUtil.GetBlueprintOwnState(domain, key, scene_type) == self.custom_own_state.partial then
    UIUtil.show_tips_by_text_id("Blueprint_UI_010")
  end
  if CsNewBlueprintModuleUtil.HasBlueprintSceneInvalidEntity(domain, key, scene_type) then
    UIUtil.show_tips_by_text_id("WorldEditor_Blueprint_HasInvalidEntity")
  end
end

function new_blueprint_module:try_block_island_build_with_tip()
  if level_module:cur_world_type_is_main() and CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseIslandBuild) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return true
  end
  return false
end

function new_blueprint_module:request_place_session(req)
  if req == nil then
    return false
  end
  if blueprint_habitat_module:try_block_habitat_with_tip() then
    return false
  end
  if self._pending_place_request ~= nil then
    return false
  end
  if req.origin == self.place_origin.handbook then
    return world_editor_module:enter_world_editor(false, function()
      self._entering_place_req = req
      self:set_blueprint_place_mode(true)
      self:set_blueprint_place_origin(req.origin)
      if req.report_ctx then
        self:set_place_report_ctx(req.domain, req.key)
      end
      local source_type = self:get_tracking_source_by_domain(req.domain)
      if source_type ~= nil and CsTrackingModuleUtil.IsTrackingByTrackType(tracking_module.track_type.feature, source_type, req.key) then
        tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, source_type, req.key, false, true)
      end
      UIManagerInstance:close_all_stack_window_without_main_page()
    end)
  end
  self._next_place_request_id = self._next_place_request_id + 1
  req.request_id = self._next_place_request_id
  self._pending_place_request = req
  self:set_blueprint_place_origin(req.origin)
  if req.report_ctx then
    self:set_place_report_ctx(req.domain, req.key)
  end
  self:_dispatch_batch_hold(req)
  return true
end

function new_blueprint_module:is_entering_shared_place()
  return self._entering_place_req ~= nil and self._entering_place_req.domain == self.BLUEPRINT_DOMAIN.shared
end

function new_blueprint_module:on_world_editor_entered_for_place()
  local req = self._entering_place_req
  self._entering_place_req = nil
  if req == nil then
    local origin = self:get_blueprint_place_origin()
    self:clear_entering_place()
    self:_restore_ui_on_place_failed(origin)
    return
  end
  self._next_place_request_id = self._next_place_request_id + 1
  req.request_id = self._next_place_request_id
  self._pending_place_request = req
  local scene_type = world_editor_module.edit_scene_type.outdoor
  self:show_place_notice_tips(req.domain, req.key, scene_type)
  local editor = RuntimeWorldEditor.Current
  if not is_null(editor) and editor.eicEntityEditHandler ~= nil then
    editor.eicEntityEditHandler:UISetEditSceneType(scene_type)
  end
  self:_dispatch_batch_hold(req)
end

function new_blueprint_module:clear_entering_place()
  if self._entering_place_req == nil and not self._place_mode and self._place_report_ctx == nil then
    return
  end
  self._entering_place_req = nil
  self:set_blueprint_place_mode(false)
  self:set_blueprint_place_origin(nil)
  self:clear_place_report_ctx()
end

function new_blueprint_module:_dispatch_batch_hold(req)
  if req.follow_pointer then
    CsNewBlueprintModuleUtil.BeginBlueprintBatchHoldFollowPointer(req.domain, req.key, req.request_id)
  else
    CsNewBlueprintModuleUtil.BeginBlueprintBatchHoldAtViewportCenter(req.domain, req.key, req.request_id)
  end
end

function new_blueprint_module:_on_batch_hold_result(payload)
  local req = self._pending_place_request
  if req == nil or payload == nil then
    return
  end
  if payload.x ~= req.request_id then
    return
  end
  self._pending_place_request = nil
  if payload.y ~= 1 then
    local origin = self:get_blueprint_place_origin()
    self:set_blueprint_place_mode(false)
    self:set_blueprint_place_origin(nil)
    self:clear_place_report_ctx()
    self:_restore_ui_on_place_failed(origin)
    UIUtil.show_tips_by_text_id("WorldEditor_Blueprint_DataNotReady")
    return
  end
  self:_report_place_use(req)
  world_editor_module:set_pending_exit_multi_select(true)
  if req.locate_on_return then
    world_editor_module:set_pending_locate_blueprint(req.domain, req.key)
  end
  if req.on_success then
    req.on_success()
  end
end

function new_blueprint_module:_report_place_use(req)
  local fields
  if req.entity_list ~= nil then
    local is_official = req.domain == self.BLUEPRINT_DOMAIN.official
    fields = self:build_blueprint_report_fields_by_entities(is_official, req.key, req.entity_list)
  else
    fields = self:build_blueprint_report_fields_by_key(req.domain, req.key)
  end
  fields.access_method = req.access_method
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.new_blueprint_use, "NewBlueprintUse", fields)
end

function new_blueprint_module:get_custom_data_map()
  return CsNewBlueprintModuleUtil.NewBlueprintDataMap
end

function new_blueprint_module:get_custom_data(bp_guid)
  local ok, data = CsNewBlueprintModuleUtil.TryGetNewBlueprintData(bp_guid)
  if ok then
    return data
  end
  return nil
end

function new_blueprint_module:find_custom_data_by_share_code(share_code)
  if not string.is_valid(share_code) then
    return nil
  end
  local data_map = self:get_custom_data_map()
  if data_map == nil then
    return nil
  end
  local iter = data_map:GetEnumerator()
  while iter:MoveNext() do
    local data = iter.Current.Value
    if data ~= nil and data.BpShareCode == share_code then
      return data
    end
  end
  return nil
end

function new_blueprint_module:get_custom_sorted_list()
  local list = {}
  local data_map = CsNewBlueprintModuleUtil.NewBlueprintDataMap
  if data_map then
    local iter = data_map:GetEnumerator()
    while iter:MoveNext() do
      table.insert(list, iter.Current.Value)
    end
  end
  table.sort(list, function(a, b)
    return a.CreateTimestamp > b.CreateTimestamp
  end)
  return list
end

local DEFAULT_CUSTOM_SLOT_LIMIT = 0

function new_blueprint_module:get_custom_used_count()
  local data_map = self:get_custom_data_map()
  if data_map == nil then
    return 0
  end
  return data_map.Count
end

function new_blueprint_module:get_current_habitat_level()
  local level = blueprint_habitat_module:get_architect_level()
  return level or 1
end

function new_blueprint_module:get_custom_slot_limit()
  local level = self:get_current_habitat_level()
  local cfg = ExcelDataUtil.get_value(typeof(BHabitatLevelCfg), level)
  if cfg == nil then
    return DEFAULT_CUSTOM_SLOT_LIMIT
  end
  return cfg.diyblueprintslotnum or DEFAULT_CUSTOM_SLOT_LIMIT
end

function new_blueprint_module:is_custom_slot_full()
  return self:get_custom_used_count() >= self:get_custom_slot_limit()
end

function new_blueprint_module:is_under_review(data)
  if data == nil then
    return false
  end
  local info = data.ReviewInfo
  if is_null(info) then
    return false
  end
  local pending = self.review_status.pending
  return info.NameReviewStatus == pending or info.CoverReviewStatus == pending or info.EntityReviewStatus == pending
end

function new_blueprint_module:get_content_version(data)
  if data == nil then
    return 0
  end
  local info = data.ReviewInfo
  if is_null(info) then
    return 0
  end
  return info.ContentVersion or 0
end

function new_blueprint_module:try_import_blueprint_by_code(code)
  if self:try_block_blueprint_import_with_tip() then
    return false
  end
  if CsNewBlueprintModuleUtil.IsNull() then
    return false
  end
  self:clear_entering_place()
  CsNewBlueprintModuleUtil.ImportNewBlueprint(code)
  return true
end

function new_blueprint_module:copy_shared_blueprint(replace_bp_guid)
  if blueprint_habitat_module:try_block_habitat_with_tip() then
    return
  end
  if self:try_block_blueprint_import_with_tip() then
    return
  end
  if CsNewBlueprintModuleUtil.IsNull() then
    return
  end
  CsNewBlueprintModuleUtil.CopyNewBlueprint(replace_bp_guid or 0)
end

function new_blueprint_module:delete_copied_blueprint(bp_guid)
  if bp_guid == nil or bp_guid == 0 then
    return
  end
  if CsNewBlueprintModuleUtil.IsNull() then
    return
  end
  CsNewBlueprintModuleUtil.DeleteCopiedNewBlueprint(bp_guid)
end

function new_blueprint_module:check_little_corner_unlocked()
  if not little_corner_module:is_little_corner_unlocked() then
    UIUtil.show_tips_by_text_id("Blueprint_LittleCornerNotUnlock")
    return false
  end
  return true
end

function new_blueprint_module:try_make_little_corner_post_ctx(data)
  if data == nil then
    return nil
  end
  if self:try_block_blueprint_share_with_tip() then
    return nil
  end
  if self:is_under_review(data) then
    return nil
  end
  if not self:check_little_corner_unlocked() then
    return nil
  end
  if not string.is_valid(data.BpShareCode) then
    Logger.LogWarning("[Blueprint] upload to little corner failed: empty share code")
    return nil
  end
  if not string.is_valid(data.ImageKey) then
    UIUtil.show_tips_by_text_id("Blueprint_UploadNeedCover")
    return nil
  end
  return {
    share_code = data.BpShareCode,
    cover_file_key = data.ImageKey,
    cover_uploader_uid = data.CreatorUid or 0,
    bp_guid = data.BpGuid
  }
end

function new_blueprint_module:has_shared_xhs_post(data)
  if data == nil or data.SharedXhsPostList == nil then
    return false
  end
  return data.SharedXhsPostList.Count > 0
end

function new_blueprint_module:_on_xhs_post_created(post_id)
  local origin = little_corner_module:get_last_created_post()
  if origin == nil or origin.blueprint_guid == nil or origin.blueprint_guid == 0 then
    return
  end
  if origin.post_id ~= post_id then
    Logger.LogWarning("[Blueprint] bind xhs post skipped: origin snapshot mismatch")
    return
  end
  CsNewBlueprintModuleUtil.BindXhsPost(origin.blueprint_guid, origin.post_id)
end

function new_blueprint_module:get_copied_data_map()
  return CsNewBlueprintModuleUtil.CopiedBlueprintDataMap
end

function new_blueprint_module:get_copied_data(bp_guid)
  local ok, data = CsNewBlueprintModuleUtil.TryGetCopiedBlueprintData(bp_guid)
  if ok then
    return data
  end
  return nil
end

function new_blueprint_module:find_copied_data_by_share_code(share_code)
  if not string.is_valid(share_code) then
    return nil
  end
  local data_map = self:get_copied_data_map()
  if data_map == nil then
    return nil
  end
  local iter = data_map:GetEnumerator()
  while iter:MoveNext() do
    local data = iter.Current.Value
    if data ~= nil and data.BpShareCode == share_code then
      return data
    end
  end
  return nil
end

function new_blueprint_module:get_copied_sorted_list()
  local list = {}
  local data_map = CsNewBlueprintModuleUtil.CopiedBlueprintDataMap
  if data_map then
    local iter = data_map:GetEnumerator()
    while iter:MoveNext() do
      table.insert(list, iter.Current.Value)
    end
  end
  table.sort(list, function(a, b)
    return a.CopyTimestamp > b.CopyTimestamp
  end)
  return list
end

function new_blueprint_module:refresh_stat_by_domain(domain)
  if domain == nil then
    return
  end
  if CsNewBlueprintModuleUtil.IsNull() then
    return
  end
  CsNewBlueprintModuleUtil.QueryNewBlueprintStatByDomain(domain)
end

function new_blueprint_module:refresh_stat_by_share_code(domain, share_code)
  if domain == nil then
    return
  end
  if not string.is_valid(share_code) then
    return
  end
  if CsNewBlueprintModuleUtil.IsNull() then
    return
  end
  CsNewBlueprintModuleUtil.QueryNewBlueprintStat(domain, share_code)
end

local DEFAULT_COPIED_SLOT_LIMIT = 0

function new_blueprint_module:get_copied_used_count()
  local data_map = self:get_copied_data_map()
  if data_map == nil then
    return 0
  end
  return data_map.Count
end

function new_blueprint_module:get_copied_slot_limit()
  local level = self:get_current_habitat_level()
  local cfg = ExcelDataUtil.get_value(typeof(BHabitatLevelCfg), level)
  if cfg == nil then
    return DEFAULT_COPIED_SLOT_LIMIT
  end
  return cfg.copyblueprintslotnum or DEFAULT_COPIED_SLOT_LIMIT
end

new_blueprint_module.blueprint_use_access = {handbook = 0, furnish = 1}

local function build_item_list_and_percent(need_map)
  local parts = {}
  local total_need = 0
  local owned_capped = 0
  for cfg_id, need in pairs(need_map) do
    parts[#parts + 1] = string.format("{\"id\":%d,\"count\":%d}", cfg_id, need)
    local owned = item_module:get_item_total_num_by_cfg_id(cfg_id) or 0
    total_need = total_need + need
    owned_capped = owned_capped + math.min(owned, need)
  end
  local percent = 0 < total_need and math.floor(owned_capped / total_need * 100) or 0
  return "[" .. table.concat(parts, ",") .. "]", percent
end

local function make_report_fields(is_official, key, need_map)
  local item_list, percent = build_item_list_and_percent(need_map)
  return {
    id = is_official and key or 0,
    guid = is_official and 0 or key,
    type = is_official and 0 or 1,
    percent = percent,
    item_list = item_list
  }
end

function new_blueprint_module:build_blueprint_report_fields_by_key(domain, key)
  local items = CsNewBlueprintModuleUtil.GetBlueprintItems(domain, key)
  local need_map = {}
  local count = items and items.Count or 0
  for i = 0, count - 1 do
    local data = items[i]
    need_map[data.x] = (need_map[data.x] or 0) + data.y
  end
  return make_report_fields(domain == self.BLUEPRINT_DOMAIN.official, key, need_map)
end

function new_blueprint_module:build_blueprint_report_fields_by_entities(is_official, key, entity_list)
  local need_map = {}
  if entity_list then
    for i = 0, entity_list.Count - 1 do
      local entity_data = entity_list[i]
      local cfg_id = entity_data and entity_data.ConfigId or 0
      if 0 < cfg_id then
        need_map[cfg_id] = (need_map[cfg_id] or 0) + 1
      end
    end
  end
  return make_report_fields(is_official, key, need_map)
end

function new_blueprint_module:set_place_report_ctx(domain, key)
  self._place_report_ctx = {domain = domain, key = key}
end

function new_blueprint_module:get_place_report_ctx()
  return self._place_report_ctx
end

function new_blueprint_module:clear_place_report_ctx()
  local ctx = self._place_report_ctx
  self._place_report_ctx = nil
  if ctx ~= nil and ctx.domain == self.BLUEPRINT_DOMAIN.shared and not CsNewBlueprintModuleUtil.IsNull() then
    CsNewBlueprintModuleUtil.ClearSharedPreview()
  end
end

function new_blueprint_module:is_unlocked()
  return OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateNewBlueprint)
end

function new_blueprint_module:get_unlock_architect_level()
  return CsNewBlueprintModuleUtil.GetBlueprintUnlockArchitectLevel()
end

function new_blueprint_module:is_custom_blueprint_unlocked()
  return OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateDiyNewBlueprint)
end

function new_blueprint_module:get_custom_unlock_architect_level()
  return CsNewBlueprintModuleUtil.GetCustomBlueprintUnlockArchitectLevel()
end

function new_blueprint_module:is_copied_blueprint_unlocked()
  return self:is_custom_blueprint_unlocked()
end

function new_blueprint_module:get_copied_unlock_architect_level()
  return self:get_custom_unlock_architect_level()
end

function new_blueprint_module:is_blueprint_unlocked(blueprint_id)
  if CsNewBlueprintModuleUtil.IsNull() then
    return false
  end
  return CsNewBlueprintModuleUtil.IsOfficialBlueprintUnlocked(blueprint_id)
end

function new_blueprint_module:is_discovered(blueprint_id)
  return self:is_blueprint_unlocked(blueprint_id)
end

function new_blueprint_module:record_blueprint_unlock(blueprint_id)
  red_point_module:record_with_id(red_point_module.red_point_type.blueprint_unlock, blueprint_id)
end

function new_blueprint_module:is_blueprint_unlock_recorded(blueprint_id)
  return red_point_module:is_recorded_with_id(red_point_module.red_point_type.blueprint_unlock, blueprint_id)
end

function new_blueprint_module:has_any_blueprint_unlock_not_recorded()
  local cfg_list = self:get_discovered_sorted_list()
  for _, cfg in ipairs(cfg_list) do
    if not self:is_blueprint_unlock_recorded(cfg.id) then
      return true
    end
  end
  return false
end

return new_blueprint_module
