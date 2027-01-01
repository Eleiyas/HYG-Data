little_corner_module = little_corner_module or {}

function little_corner_module:add_event()
  little_corner_module:remove_event()
  self._events = {}
  self._events[EventID.OnXhsPostCreated] = pack(self, little_corner_module._on_my_post_created)
  self._events[EventID.OnXhsIdCardProfileUpdated] = pack(self, little_corner_module._on_id_card_profile_updated)
  self._events[EventID.OnXhsCreatorLevelUpdated] = pack(self, little_corner_module._on_creator_level_updated)
  self._events[EventID.OnXhsCreatorLevelRewardReceived] = pack(self, little_corner_module._on_creator_level_reward_received)
  self._events[EventID.LuaOpenStateAllDataNotify] = pack(self, little_corner_module._on_open_state_all_data_notify)
  self._events[EventID.LuaOpenStateNotify] = pack(self, little_corner_module._on_open_state_notify)
  self._events[EventID.OnXhsRedDotUpdated] = pack(self, little_corner_module._on_post_red_dot_updated)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function little_corner_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function little_corner_module:is_little_corner_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseXhs)
end

function little_corner_module:try_block_little_corner_with_tip()
  if not self:is_little_corner_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function little_corner_module:is_post_blocked()
  return self:is_little_corner_blocked() or CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseXhsPost)
end

function little_corner_module:try_block_post_with_tip()
  if not self:is_post_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function little_corner_module:is_search_blocked()
  return self:is_little_corner_blocked() or CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseXhsSearch)
end

function little_corner_module:try_block_search_with_tip()
  if not self:is_search_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function little_corner_module:try_block_blueprint_post_with_tip()
  local draft = self._post_draft
  if draft == nil or draft.category ~= self.little_corner_category.blueprint then
    return false
  end
  return new_blueprint_module:try_block_blueprint_share_with_tip()
end

function little_corner_module:open_little_corner_page(source)
  if self:try_block_little_corner_with_tip() then
    return false
  end
  self:request_post_red_dot()
  local extra_data = {source = source}
  self:open_window(extra_data)
  return true
end

function little_corner_module:open_little_corner_page_with_tab(category, source)
  if self:try_block_little_corner_with_tip() then
    return false
  end
  self:request_post_red_dot()
  self:open_window({source = source, tab_category = category})
  return true
end

function little_corner_module:reset_post_draft_with_category(category)
  self:clear_post_draft()
  local draft = self:try_init_post_draft()
  draft.category = category
  return draft
end

function little_corner_module:open_post_with_category(category)
  if self:try_block_post_with_tip() then
    return false
  end
  self:reset_post_draft_with_category(category)
  self:send_draft_changed_event()
  UIManagerInstance:open("UI/LittleCorner/LittleCornerPublishDialog")
  return true
end

function little_corner_module:open_post_with_blueprint(ctx)
  if not self:_can_start_blueprint_post(ctx) then
    return false
  end
  if not self:open_little_corner_page(self.post_source.blueprint_detail) then
    return false
  end
  self:_start_blueprint_post(ctx)
  return true
end

function little_corner_module:post_blueprint_in_corner(ctx)
  if not self:_can_start_blueprint_post(ctx) then
    return false
  end
  self:_start_blueprint_post(ctx)
  return true
end

function little_corner_module:_can_start_blueprint_post(ctx)
  if not (ctx ~= nil and string.is_valid(ctx.share_code)) or not string.is_valid(ctx.cover_file_key) then
    Logger.LogWarning("[LittleCorner] blueprint post: invalid ctx")
    return false
  end
  if self:try_block_post_with_tip() then
    return false
  end
  return true
end

function little_corner_module:_start_blueprint_post(ctx)
  local draft = self:reset_post_draft_with_category(self.little_corner_category.blueprint)
  draft.photos = {
    {
      file_key = ctx.cover_file_key
    }
  }
  draft.locked_pictures = true
  draft.extra_segments = {
    [self.post_extra_segment_key.blueprint_code] = ctx.share_code
  }
  draft.blueprint_guid = ctx.bp_guid
  self:send_draft_changed_event()
  UIManagerInstance:open("UI/LittleCorner/LittleCornerPublishDialog", {locked_pictures = true})
end

function little_corner_module:preview_little_corner_post(post_id)
  if self:try_block_little_corner_with_tip() then
    return
  end
  CsLittleCornerModuleUtil.GetXhsPostDetail(post_id, function(post_view)
    if not_null(post_view) then
      UIManagerInstance:open("UI/LittleCorner/LittleCornerViewDialog", post_view)
    end
  end)
end

function little_corner_module:open_award_page()
  UIManagerInstance:open("UI/LittleCorner/LittleCornerAwardPage")
end

function little_corner_module:open_setup_dialog()
  UIManagerInstance:open("UI/LittleCorner/LittleCornerSetUpDialog")
end

function little_corner_module:open_my_info_card_select_page(close_callback)
  UIManagerInstance:open("UI/LittleCorner/LittleCornerMyInfoCardSelectPage", {close_callback = close_callback})
end

little_corner_module._bg_photo_cache = {}

function little_corner_module:acquire_profile_bg_photo(pic_key, callback)
  if not string.is_valid(pic_key) then
    callback(false, nil)
    return
  end
  local entry = self._bg_photo_cache[pic_key]
  if entry ~= nil then
    entry.ref = entry.ref + 1
    if not_null(entry.photo) then
      callback(true, entry.photo)
    else
      table.insert(entry.pending, callback)
    end
    return
  end
  entry = {
    photo = nil,
    ref = 1,
    pending = {callback}
  }
  self._bg_photo_cache[pic_key] = entry
  CsAlbumManagerUtil.PrepareTemporaryCloudPhotoForPreview(pic_key, function(success, photo_data)
    local cur = self._bg_photo_cache[pic_key]
    if cur == nil or cur.ref <= 0 then
      if not_null(photo_data) then
        CsAlbumManagerUtil.ReleaseTemporaryCloudPhotoForPreview(photo_data)
      end
      self._bg_photo_cache[pic_key] = nil
      return
    end
    if not success or is_null(photo_data) then
      self._bg_photo_cache[pic_key] = nil
      for _, cb in ipairs(cur.pending) do
        cb(false, nil)
      end
      return
    end
    cur.photo = photo_data
    local callbacks = cur.pending
    cur.pending = {}
    for _, cb in ipairs(callbacks) do
      cb(true, photo_data)
    end
  end)
end

function little_corner_module:release_profile_bg_photo(pic_key)
  local entry = self._bg_photo_cache[pic_key]
  if entry == nil then
    return
  end
  entry.ref = entry.ref - 1
  if entry.ref > 0 then
    return
  end
  if not_null(entry.photo) then
    CsAlbumManagerUtil.ReleaseTemporaryCloudPhotoForPreview(entry.photo)
    self._bg_photo_cache[pic_key] = nil
  end
end

function little_corner_module:release_all_profile_bg_photo()
  for _, entry in pairs(self._bg_photo_cache) do
    if not_null(entry.photo) then
      CsAlbumManagerUtil.ReleaseTemporaryCloudPhotoForPreview(entry.photo)
    end
  end
  self._bg_photo_cache = {}
end

function little_corner_module:open_lv_rights_dialog(level)
  UIManagerInstance:open("UI/LittleCorner/LittleCornerLvRightsDialog", {level = level})
end

function little_corner_module:query_creator_level_info()
  CsLittleCornerModuleUtil.GetXhsCreatorLevelInfo()
end

function little_corner_module:_on_open_state_all_data_notify()
  self:ensure_creator_level_info()
end

function little_corner_module:_on_open_state_notify(state_type)
  if state_type ~= OpenStateType.OpenStateXhs then
    return
  end
  self:ensure_creator_level_info()
end

function little_corner_module:ensure_creator_level_info()
  if not self:is_little_corner_unlocked() then
    return
  end
  if CsLittleCornerModuleUtil.HasCreatorLevelInfo then
    return
  end
  self:query_creator_level_info()
end

function little_corner_module:get_creator_level()
  return CsLittleCornerModuleUtil.CreatorLevel, CsLittleCornerModuleUtil.CreatorExp, CsLittleCornerModuleUtil.CreatorExpToNextLevel
end

function little_corner_module:has_creator_level_info()
  return CsLittleCornerModuleUtil.HasCreatorLevelInfo
end

function little_corner_module:has_creator_level_reward(level)
  local cfg = self:get_creator_level_cfg(level)
  return cfg ~= nil and cfg.rewarditemidlistLength > 0
end

function little_corner_module:has_creator_level_reward_claimed(level)
  return CsLittleCornerModuleUtil.HasReceivedLevelReward(level)
end

function little_corner_module:can_claim_creator_level_reward(level)
  local current = CsLittleCornerModuleUtil.CreatorLevel
  return level <= current and self:has_creator_level_reward(level) and not self:has_creator_level_reward_claimed(level)
end

function little_corner_module:claim_creator_level_reward(level)
  if self:try_block_little_corner_with_tip() then
    return
  end
  CsLittleCornerModuleUtil.ReceiveXhsCreatorLevelReward(level)
end

function little_corner_module:get_creator_exam_cur_value(exam_type)
  return CsLittleCornerModuleUtil.GetCreatorExamCurValue(exam_type)
end

function little_corner_module:try_show_creator_level_up_dialog()
  if not CsLittleCornerModuleUtil.HasPendingCreatorLevelUp then
    return
  end
  local before_level = CsLittleCornerModuleUtil.PendingCreatorLevelUpBeforeLevel
  local after_level = CsLittleCornerModuleUtil.PendingCreatorLevelUpAfterLevel
  UIManagerInstance:open("UI/LittleCorner/LittleCornerLvRemoveDialog", {
    before_level = before_level,
    after_level = after_level,
    before_limit = self:get_album_limit_by_level(before_level),
    after_limit = self:get_album_limit_by_level(after_level)
  })
  CsLittleCornerModuleUtil.ConsumeCreatorLevelUp()
end

function little_corner_module:try_init_post_draft()
  if not self._post_draft then
    self._post_draft = {}
  end
  return self._post_draft
end

function little_corner_module:get_post_draft()
  return self._post_draft
end

function little_corner_module:set_post_draft_photos(photos)
  self:try_init_post_draft()
  self._post_draft.photos = photos
  local replaced_extra_data_ootd = {}
  local is_ootd_post = self._post_draft.category == self.little_corner_category.ootd
  for photo_index, photo_info in ipairs(photos) do
    local photo_id = photo_info.photo_id
    local photo_ootd_info = is_ootd_post and photo_id and CsAlbumManagerUtil.GetPhotoOotdData(photo_id) or ""
    if photo_ootd_info ~= "" then
      local found = false
      if self._post_draft.extra_data_ootd then
        for _, ootd_info in pairs(self._post_draft.extra_data_ootd) do
          if ootd_info.photo_id == photo_id then
            replaced_extra_data_ootd[photo_index] = {
              photo_id = photo_id,
              ootd_info_str = ootd_info.ootd_info_str
            }
            found = true
            break
          end
        end
      end
      if not found then
        replaced_extra_data_ootd[photo_index] = {photo_id = photo_id, ootd_info_str = photo_ootd_info}
      end
    end
  end
  self._post_draft.extra_data_ootd = replaced_extra_data_ootd
  little_corner_module:send_draft_changed_event()
end

function little_corner_module:set_post_draft_title(title)
  self:try_init_post_draft()
  self._post_draft.title = title
  little_corner_module:send_draft_changed_event()
end

function little_corner_module:set_post_draft_content(content)
  self:try_init_post_draft()
  self._post_draft.content = content or ""
  little_corner_module:send_draft_changed_event()
end

function little_corner_module:set_draft_tags(tags)
  self:try_init_post_draft()
  self._post_draft.tag_list = tags
  little_corner_module:send_draft_changed_event()
end

function little_corner_module:get_draft_tags()
  if self._post_draft then
    return self._post_draft.tag_list
  end
  return nil
end

function little_corner_module:set_draft_ootd(photo_index, photo_id, ootd_info_str)
  self:try_init_post_draft()
  if not self._post_draft.extra_data_ootd then
    self._post_draft.extra_data_ootd = {}
  end
  if ootd_info_str == nil then
    self._post_draft.extra_data_ootd[photo_index] = nil
  else
    self._post_draft.extra_data_ootd[photo_index] = {photo_id = photo_id, ootd_info_str = ootd_info_str}
  end
  little_corner_module:send_draft_changed_event()
end

function little_corner_module:clear_post_draft()
  self._post_draft = nil
  little_corner_module:send_draft_changed_event()
end

function little_corner_module:gen_post_draft_extra_data()
  if not self._post_draft.photos or #self._post_draft.photos == 0 then
    return ""
  end
  local entries = {}
  for photo_index, photo_info in ipairs(self._post_draft.photos) do
    if photo_info.photo_id and 0 < photo_info.photo_id then
      local parts = {
        tostring(photo_info.photo_id)
      }
      if self._post_draft.extra_data_ootd then
        local ootd = self._post_draft.extra_data_ootd[photo_index]
        if ootd and ootd.ootd_info_str ~= nil then
          table.insert(parts, "ootd=" .. ootd.ootd_info_str)
        end
      end
      table.insert(entries, table.concat(parts, "~"))
    end
  end
  local extra_data = ""
  if 0 < #entries then
    extra_data = string.format("pdata#%s#", table.concat(entries, ";"))
  end
  if self._post_draft.extra_segments then
    for key, value in pairs(self._post_draft.extra_segments) do
      if string.is_valid(key) and string.is_valid(value) then
        extra_data = extra_data .. string.format("%s#%s#", key, value)
      end
    end
  end
  return extra_data
end

function little_corner_module:parse_post_extra_segment(extra_data, key)
  if not string.is_valid(extra_data) or not string.is_valid(key) then
    return nil
  end
  return string.match(extra_data, key .. "#(.-)#")
end

function little_corner_module:parse_post_pdata(extra_data)
  local result = {}
  local pdata_str = string.match(extra_data, "pdata#(.-)#")
  if not pdata_str then
    return result
  end
  for entry_str in string.gmatch(pdata_str, "([^;]+)") do
    local fields = {}
    for field in string.gmatch(entry_str, "([^~]+)") do
      table.insert(fields, field)
    end
    if 0 < #fields then
      local id = tonumber(fields[1])
      if id and 0 < id then
        local props = {}
        for i = 2, #fields do
          local k, v = string.match(fields[i], "^([^=]+)=(.*)$")
          if k then
            props[k] = v
          end
        end
        table.insert(result, {photo_id = id, props = props})
      end
    end
  end
  return result
end

function little_corner_module:send_draft_changed_event()
  lua_event_module:send_event(lua_event_module.event_type.on_little_corner_draft_changed)
end

function little_corner_module:_combine_post_pick_key(draft_photos, uploaded_file_keys)
  local ordered_keys = {}
  local upload_cursor = 0
  for _, photo_info in ipairs(draft_photos) do
    if string.is_valid(photo_info.file_key) then
      table.insert(ordered_keys, photo_info.file_key)
    elseif not_null(photo_info.photo_data) then
      upload_cursor = upload_cursor + 1
      local uploaded_key = uploaded_file_keys and uploaded_file_keys[upload_cursor]
      if string.is_valid(uploaded_key) then
        table.insert(ordered_keys, uploaded_key)
      end
    end
  end
  return table.concat(ordered_keys, "|")
end

function little_corner_module:publish_post()
  if self:try_block_post_with_tip() then
    return
  end
  if self:try_block_blueprint_post_with_tip() then
    return
  end
  if not self._post_draft then
    Logger.LogWarning("Failed to get post draft！")
    return
  end
  local title = self._post_draft.title or ""
  local content = self._post_draft.content or ""
  if not self._post_draft.photos or #self._post_draft.photos == 0 then
    UIUtil.show_tips_by_text_id("Xhs_UI_Tips3")
    return
  end
  local tag_list = self._post_draft.tag_list
  tag_list = tag_list and self:filter_available_tags(tag_list)
  local extra_data = self:gen_post_draft_extra_data()
  local draft_photos = self._post_draft.photos
  local photos = {}
  for _, photo_info in ipairs(draft_photos) do
    if not string.is_valid(photo_info.file_key) and not_null(photo_info.photo_data) then
      table.insert(photos, photo_info.photo_data)
    end
  end
  local category = self._post_draft.category or self.little_corner_category.photo
  if #photos == 0 then
    CsLittleCornerModuleUtil.CreateXhsPost(self:_combine_post_pick_key(draft_photos, nil), title, content, category, tag_list, extra_data)
    return
  end
  CsAlbumManagerUtil.UploadPhotoForLittleCornerPost(photos, function(success, photo_file_keys)
    if success then
      local combined_pick_key = self:_combine_post_pick_key(draft_photos, list_to_table(photo_file_keys))
      CsLittleCornerModuleUtil.CreateXhsPost(combined_pick_key, title, content, category, tag_list, extra_data)
    else
      UIUtil.show_tips_by_text_id("Xhs_UI_Text27")
      Logger.LogWarning("[LittleCorner] Failed to upload photos to cloud. Stop publish post")
    end
  end)
end

function little_corner_module:_on_post_created(post_id)
  local draft = self._post_draft
  self._last_created_post = {
    post_id = post_id,
    category = draft and draft.category or nil,
    blueprint_guid = draft and draft.blueprint_guid or nil
  }
  local public_dialog = UIManagerInstance:get_window_by_class("UI/LittleCorner/LittleCornerPublishDialog")
  if public_dialog then
    UIManagerInstance:close(public_dialog.guid)
  end
  self:clear_post_draft()
  UIManagerInstance:open("UI/LittleCorner/LittleCornerLoadingPage")
  lua_event_module:send_event(lua_event_module.event_type.on_little_corner_post_created, post_id)
end

function little_corner_module:get_last_created_post()
  return self._last_created_post
end

function little_corner_module:_on_my_post_created(post_id)
  self:_on_post_created(post_id)
end

function little_corner_module:open_window(extra_data)
  UIManagerInstance:open("UI/LittleCorner/LittleCornerJoinEventPage", extra_data)
end

function little_corner_module:get_current_valid_activity()
  return 0
end

function little_corner_module:has_any_claimable_creator_level_reward()
  if not CsLittleCornerModuleUtil.HasCreatorLevelInfo then
    return false
  end
  local cfgs = self:get_creator_level_cfgs()
  for _, cfg in ipairs(cfgs) do
    if self:can_claim_creator_level_reward(cfg.level) then
      return true
    end
  end
  return false
end

function little_corner_module:get_creator_level_reward_red_dot_type()
  return self:has_any_claimable_creator_level_reward() and RedPointType.GiftRP or RedPointType.None
end

function little_corner_module:_on_creator_level_updated()
  self:_invalidate_reward_red_state()
end

function little_corner_module:_on_creator_level_reward_received(level)
  self:_invalidate_reward_red_state()
  local cfg = self:get_creator_level_cfg(level)
  if cfg == nil then
    return
  end
  local items = {}
  local count = cfg.rewarditemidlistLength
  for i = 0, count - 1 do
    local item_id = cfg:rewarditemidlist(i)
    local item_num = cfg:rewarditemcountlist(i)
    if 0 < item_id then
      table.insert(items, {id = item_id, num = item_num})
    end
  end
  if #items == 0 then
    return
  end
  common_ui_module:show_reward_dialog(nil, nil, items)
end

little_corner_module.profile_tab_visibility = {
  public = 0,
  mutual = 1,
  self_only = 2
}

function little_corner_module:is_target_profile_tab_visible(visibility)
  local vis = self.profile_tab_visibility
  if visibility == vis.self_only then
    return false
  end
  if visibility == vis.mutual then
    return CsLittleCornerModuleUtil.TargetProfileIsFollowed and CsLittleCornerModuleUtil.TargetProfileIsFollowingMe
  end
  return true
end

function little_corner_module:_invalidate_reward_red_state()
  self.reward_red_state = nil
  red_point_util:mark_mobile_red_point_state_dirty("little_corner")
  lua_event_module:send_event(lua_event_module.event_type.on_little_corner_reward_notify_reddot_state_event)
end

function little_corner_module:get_little_corner_reward_red_dot_state()
  if self.reward_red_state == nil then
    self.reward_red_state = self:get_creator_level_reward_red_dot_type()
  end
  return self.reward_red_state
end

little_corner_module.red_dot_max_display_num = 99

function little_corner_module:_on_post_red_dot_updated()
  red_point_util:mark_mobile_red_point_state_dirty("little_corner")
  lua_event_module:send_event(lua_event_module.event_type.on_little_corner_reward_notify_reddot_state_event)
end

function little_corner_module:get_little_corner_entrance_red_dot_state()
  local reward_type = self:get_little_corner_reward_red_dot_state()
  if reward_type ~= RedPointType.None then
    return reward_type, 0
  end
  local num = CsLittleCornerModuleUtil.XhsRedDotTotalNum
  if 0 < num then
    return RedPointType.NumRP, num
  end
  return RedPointType.None, 0
end

function little_corner_module:get_post_red_dot_num(post_id)
  return CsLittleCornerModuleUtil.GetPostRedDotNum(post_id)
end

function little_corner_module:apply_red_point(container, red_point_type, num)
  if red_point_type == RedPointType.NumRP then
    container:ShowNumRedPoint(math.min(num, self.red_dot_max_display_num))
    return
  end
  container:ShowRedPoint(red_point_type)
end

function little_corner_module:request_post_red_dot()
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateXhs) then
    return
  end
  if self:is_little_corner_blocked() then
    return
  end
  CsLittleCornerModuleUtil.GetXhsRedDot()
end

function little_corner_module:clear_post_red_dot(post_view)
  if is_null(post_view) or post_view.Uid ~= player_module:get_player_uid() then
    return
  end
  CsLittleCornerModuleUtil.ClearXhsPostRedDot(post_view.PostId)
end

function little_corner_module:parse_ootd_segment(seg)
  if not seg or seg == "" then
    return nil
  end
  local prefix = string.sub(seg, 1, 2)
  if prefix == "s:" then
    local rest = string.sub(seg, 3)
    local sid_str, cids_str = string.match(rest, "^(%d+):(.+)$")
    if sid_str then
      local sid = tonumber(sid_str)
      local cids = {}
      for cid_str in string.gmatch(cids_str, "(%d+)") do
        table.insert(cids, tonumber(cid_str))
      end
      return {
        seg = seg,
        config_id = sid,
        is_appearance = true,
        style_id = sid,
        color_ids = cids
      }
    else
      local sid = tonumber(rest)
      if sid then
        return {
          seg = seg,
          config_id = sid,
          is_appearance = true,
          style_id = sid
        }
      end
    end
  elseif prefix == "c:" then
    local rest = string.sub(seg, 3)
    local src_id_str, cids_str = string.match(rest, "^(%d+):(.+)$")
    local src_id = tonumber(src_id_str)
    if src_id and cids_str then
      local cids = {}
      for cid_str in string.gmatch(cids_str, "(%d+)") do
        table.insert(cids, tonumber(cid_str))
      end
      return {
        seg = seg,
        config_id = src_id,
        is_appearance = true,
        source_style_id = src_id,
        color_ids = cids
      }
    end
  else
    local id = tonumber(seg)
    if id then
      return {
        seg = seg,
        config_id = id,
        is_appearance = false
      }
    end
  end
  return nil
end

function little_corner_module:parse_ootd_segment_v2(seg)
  if not seg or seg == "" then
    return nil
  end
  local cid_str, fid_str = string.match(seg, "^(%d+):(%d+)$")
  if cid_str then
    return {
      seg = seg,
      config_id = tonumber(cid_str),
      fst_id = tonumber(fid_str),
      is_appearance = false
    }
  end
  local first_char = string.sub(seg, 1, 1)
  if first_char == "c" then
    local rest = string.sub(seg, 3)
    local src_id_str, cids_str = string.match(rest, "^(%d+):(.+)$")
    local src_id = tonumber(src_id_str)
    if src_id and cids_str then
      local cids = {}
      for cid_str in string.gmatch(cids_str, "(%d+)") do
        table.insert(cids, tonumber(cid_str))
      end
      return {
        seg = seg,
        config_id = src_id,
        is_appearance = true,
        source_style_id = src_id,
        color_ids = cids
      }
    end
  end
  local attr_type = string.match(seg, "^([hebs]):")
  if attr_type then
    local rest = string.sub(seg, 3)
    local sid_str, cids_str = string.match(rest, "^(%d+):(.+)$")
    if sid_str then
      local sid = tonumber(sid_str)
      local cids = {}
      for cid_str in string.gmatch(cids_str, "(%d+)") do
        table.insert(cids, tonumber(cid_str))
      end
      return {
        seg = seg,
        config_id = sid,
        is_appearance = true,
        attr_type = attr_type,
        style_id = sid,
        color_ids = cids
      }
    else
      local sid = tonumber(rest)
      if sid then
        return {
          seg = seg,
          config_id = sid,
          is_appearance = true,
          attr_type = attr_type,
          style_id = sid
        }
      end
    end
  end
  return nil
end

function little_corner_module:parse_ootd_segment_by_version(seg, version)
  if version == 2 then
    return self:parse_ootd_segment_v2(seg)
  else
    return self:parse_ootd_segment(seg)
  end
end

function little_corner_module:get_appearance_display_id(app)
  return app.style_id or app.source_style_id
end

function little_corner_module:apply_ootd(clothing_data, appearance_data)
  if (not clothing_data or #clothing_data == 0) and (not appearance_data or #appearance_data == 0) then
    return
  end
  local owned_config_ids = {}
  if clothing_data then
    for _, config_id in ipairs(clothing_data) do
      if 0 < back_bag_module:get_item_num(config_id) or little_corner_module:is_default_outfit(config_id) then
        table.insert(owned_config_ids, config_id)
      end
    end
  end
  local owned_appearances = {}
  if appearance_data then
    for _, app in ipairs(appearance_data) do
      local display_id = little_corner_module:get_appearance_display_id(app)
      if display_id and appearance_module:is_style_unlocked(display_id) then
        if app.color_ids then
          local unlocked_color_sets = {}
          local fixed_color_ids = {}
          local has_change = false
          for region_idx, color_id in ipairs(app.color_ids) do
            local unlocked_set = unlocked_color_sets[region_idx]
            if unlocked_set == nil then
              unlocked_set = {}
              local unlocked_colors = appearance_module:get_unlocked_color_ids_by_style_id(display_id, region_idx)
              for _, unlocked_color_id in ipairs(unlocked_colors) do
                unlocked_set[unlocked_color_id] = true
              end
              unlocked_color_sets[region_idx] = unlocked_set
            end
            if unlocked_set[color_id] then
              fixed_color_ids[region_idx] = color_id
            else
              local default_cid = CsDyeingModuleUtil.GetHairAssetDefaultColorBlockByRegionId(display_id, region_idx)
              fixed_color_ids[region_idx] = default_cid ~= 0 and default_cid or color_id
              has_change = true
            end
          end
          if has_change then
            local fixed_app = {}
            for k, v in pairs(app) do
              fixed_app[k] = v
            end
            fixed_app.color_ids = fixed_color_ids
            app = fixed_app
          end
        end
        table.insert(owned_appearances, app)
      end
    end
  end
  if #owned_config_ids == 0 and #owned_appearances == 0 then
    return
  end
  local extra_data = {
    type = appearance_module.tab_type.cloth,
    preset_config_ids = owned_config_ids,
    preset_appearances = owned_appearances,
    from_little_corner = true
  }
  appearance_module:open_appearance_page_with_preset(extra_data)
end

little_corner_module._first_info_page_guid = nil
little_corner_module._first_info_page_win = nil
little_corner_module._second_info_page_guid = nil
little_corner_module._second_info_page_win = nil

function little_corner_module:open_my_info_page()
  if self:try_block_little_corner_with_tip() then
    return
  end
  self:_close_all_info_pages()
  self:_open_info_page(player_module:get_player_uid(), nil)
end

function little_corner_module:open_user_id_card(user_id)
  if self:try_block_little_corner_with_tip() then
    return
  end
  local self_uid = player_module:get_player_uid()
  if user_id == self_uid then
    self:_open_info_page(self_uid, nil)
    return
  end
  self._pending_id_card_user_id = user_id
  CsLittleCornerModuleUtil.GetXhsUserIdCardProfile(user_id)
end

function little_corner_module:_on_id_card_profile_updated(rsp_uid)
  if self._pending_id_card_user_id and rsp_uid == self._pending_id_card_user_id then
    self._pending_id_card_user_id = nil
    UIManagerInstance:open("UI/LittleCorner/LittleCornerIDCardDialog", {
      user_id = rsp_uid,
      is_followed = CsLittleCornerModuleUtil.IdCardProfileIsFollowed
    })
  end
end

function little_corner_module:is_little_corner_unlocked()
  return OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateXhs)
end

function little_corner_module:is_target_little_corner_unlocked(user_id)
  local friend_info = CsSocialModuleUtil.GetFirendByUid(user_id)
  if is_null(friend_info) or is_null(friend_info.PlayerInfo) then
    return false
  end
  return friend_info.PlayerInfo.IsXhsOpen
end

function little_corner_module:open_friend_little_corner_card(user_id)
  if not self:is_target_little_corner_unlocked(user_id) then
    UIUtil.show_tips_by_text_id("Xhs_UI_Tips8")
    return
  end
  self:open_user_id_card(user_id)
end

function little_corner_module:open_user_info_page(user_id)
  if self:try_block_little_corner_with_tip() then
    return
  end
  self:_open_info_page(user_id, {target_uid = user_id})
end

function little_corner_module:close_view_dialog_if_showing()
  local win = UIManagerInstance:is_show("UI/LittleCorner/LittleCornerViewDialog")
  if win then
    win:close_self()
  end
end

function little_corner_module:_open_info_page(request_uid, extra_data)
  self:close_view_dialog_if_showing()
  local target_uid = extra_data and extra_data.target_uid or 0
  CsLittleCornerModuleUtil.SetProfileTarget(target_uid)
  CsLittleCornerModuleUtil.GetXhsUserProfile(request_uid)
  if self._first_info_page_guid == nil then
    local guid, win = UIManagerInstance:open("UI/LittleCorner/LittleCornerMyInfoPage", extra_data)
    self._first_info_page_guid = guid
    self._first_info_page_win = win
    return
  end
  self:_close_info_page_intermediate_dialogs()
  self:_close_info_slot(true)
  if self._first_info_page_win then
    self._first_info_page_win:set_data_active(false)
  end
  local guid, win = UIManagerInstance:open("UI/LittleCorner/LittleCornerMyInfoPage", extra_data)
  self._second_info_page_guid = guid
  self._second_info_page_win = win
end

function little_corner_module:on_info_page_closed(page_instance)
  if page_instance == self._second_info_page_win then
    self._second_info_page_guid = nil
    self._second_info_page_win = nil
    if self._first_info_page_win then
      self._first_info_page_win:set_data_active(true)
      self._first_info_page_win:restore_data_context()
    end
  elseif page_instance == self._first_info_page_win then
    self._first_info_page_guid = nil
    self._first_info_page_win = nil
    self:_close_info_slot(true)
  end
end

function little_corner_module:_close_info_slot(is_second)
  local guid
  if is_second then
    guid = self._second_info_page_guid
    self._second_info_page_guid = nil
    self._second_info_page_win = nil
  else
    guid = self._first_info_page_guid
    self._first_info_page_guid = nil
    self._first_info_page_win = nil
  end
  if guid then
    UIManagerInstance:close(guid)
  end
end

function little_corner_module:_close_all_info_pages()
  self:_close_info_page_intermediate_dialogs()
  self:_close_info_slot(true)
  self:_close_info_slot(false)
end

function little_corner_module:_close_info_page_intermediate_dialogs()
  local following_dialog = UIManagerInstance:is_show("UI/LittleCorner/LittleCornerFollowingListDialog")
  if following_dialog then
    UIManagerInstance:close(following_dialog.guid)
  end
end

function little_corner_module:close_all_related_windows()
  self:_close_all_info_pages()
  self:release_all_profile_bg_photo()
  local window_paths = {
    "UI/LittleCorner/LittleCornerViewDialog",
    "UI/LittleCorner/LittleCornerJoinEventPage"
  }
  for _, path in ipairs(window_paths) do
    local win = UIManagerInstance:is_show(path)
    if win then
      win:close_self()
    end
  end
end

return little_corner_module
