little_corner_module = little_corner_module or {}
little_corner_module.follow_btn_text_id = {
  unfollow = "LittleCornerFollowingListDialog_txt_1",
  mutual_follow = "LittleCornerFollowingListDialog_txt_3"
}

function little_corner_module:get_activity_cfg(activity_id)
  return ExcelDataUtil.get_value(typeof(BXhsActivityCfg), activity_id)
end

function little_corner_module:get_max_character_count_cfg()
  local cfg = ExcelDataUtil.get_value(typeof(BXhsConstantCfg), 1)
  return cfg.titlecharslimit, cfg.contentcharslimit
end

function little_corner_module:get_max_photos_in_one_post(activity_id, category)
  if activity_id ~= 0 then
    return little_corner_module.max_photo_in_one_activity_post
  end
  local max_count = 0
  if category ~= nil and category ~= little_corner_module.little_corner_category.photo then
    local category_cfg = ExcelDataUtil.get_value(typeof(BXhsCategoryCfg), category)
    max_count = category_cfg and category_cfg.maxpiccount or 0
  end
  if max_count <= 0 then
    return little_corner_module.max_photo_in_one_post
  end
  return max_count
end

function little_corner_module:get_refresh_post_list_cd()
  local cfg = ExcelDataUtil.get_value(typeof(BXhsConstantCfg), 1)
  return cfg.pullfeedcdseconds
end

function little_corner_module:get_content_chars_limit()
  local cfg = ExcelDataUtil.get_value(typeof(BXhsConstantCfg), 1)
  return cfg.contentcharslimit
end

function little_corner_module:get_pinned_post_max_count()
  local cfg = ExcelDataUtil.get_value(typeof(BXhsConstantCfg), 1)
  return cfg.pinnedpostlimit
end

little_corner_module.ootd_sort_order = {
  fst_id = {
    [1] = 22,
    [2] = 18,
    [3] = 17,
    [4] = 19,
    [5] = 20,
    [6] = 21,
    [7] = 16,
    [8] = 1,
    [9] = 2,
    [10] = 3,
    [11] = 4,
    [12] = 6,
    [13] = 5,
    [14] = 13,
    [15] = 7,
    [16] = 9,
    [17] = 10,
    [18] = 8,
    [19] = 15,
    [20] = 14,
    [21] = 12,
    [22] = 11
  },
  attr_type = {
    h = 16,
    b = 17,
    e = 18,
    s = 22
  },
  default_fst = 999,
  default_attr = 999
}
local _default_outfit_set

local function _ensure_default_outfit_set()
  if not _default_outfit_set then
    _default_outfit_set = {}
    local fst_table = ExcelDataUtil.get_table(typeof(CS.miHoYo.HYG.ExcelData.BFstClassifyCfg)) or {}
    for _, cfg in pairs(fst_table) do
      if cfg.defaultoutfits and cfg.defaultoutfits ~= 0 then
        _default_outfit_set[cfg.defaultoutfits] = true
      end
    end
  end
end

function little_corner_module:is_default_outfit(config_id)
  _ensure_default_outfit_set()
  return _default_outfit_set[config_id] == true
end

function little_corner_module:is_hidden_share_outfit(config_id)
  return little_corner_module.hidden_share_outfits[config_id] == true
end

function little_corner_module:get_tag_name(tag_id)
  local tag_cfg = ExcelDataUtil.get_value(typeof(BXhsTagCfg), tag_id)
  local name = tag_cfg and tag_cfg.name
  return name and name ~= "" and string.format("#%s", name) or ""
end

function little_corner_module:get_tag_activity_id(tag_id)
  local tag_cfg = ExcelDataUtil.get_value(typeof(BXhsTagCfg), tag_id)
  return tag_cfg and tag_cfg.activityid or 0
end

function little_corner_module:is_activity_open(activity_id)
  return activity_center_module:get_activity_state(activity_id) ~= activity_center_module.activity_state.None
end

function little_corner_module:is_tag_available(tag_id)
  local activity_id = self:get_tag_activity_id(tag_id)
  if activity_id == 0 then
    return true
  end
  return self:is_activity_open(activity_id)
end

function little_corner_module:get_tag_icon(tag_id)
  local tag_cfg = ExcelDataUtil.get_value(typeof(BXhsTagCfg), tag_id)
  return tag_cfg and tag_cfg.icon or ""
end

function little_corner_module:get_post_open_activity_tag(tag_id_list)
  if tag_id_list == nil then
    return 0
  end
  for _, tag_id in ipairs(tag_id_list) do
    local activity_id = self:get_tag_activity_id(tag_id)
    if activity_id ~= 0 and self:is_activity_open(activity_id) then
      return tag_id
    end
  end
  return 0
end

function little_corner_module:get_post_festival_mark(tag_id_list)
  local tag_id = self:get_post_open_activity_tag(tag_id_list)
  if tag_id == 0 then
    return false, ""
  end
  local tag_cfg = ExcelDataUtil.get_value(typeof(BXhsTagCfg), tag_id)
  return true, tag_cfg and tag_cfg.posticon or ""
end

function little_corner_module:get_post_thumb_select_icon(tag_id_list)
  local tag_id = self:get_post_open_activity_tag(tag_id_list)
  if tag_id ~= 0 then
    local tag_cfg = ExcelDataUtil.get_value(typeof(BXhsTagCfg), tag_id)
    local icon = tag_cfg and tag_cfg.thumbicon
    if string.is_valid(icon) then
      return icon
    end
  end
  return little_corner_module.default_thumb_select_icon
end

function little_corner_module:filter_available_tags(tag_list)
  local result = {}
  if tag_list == nil then
    return result
  end
  for _, tag_id in ipairs(tag_list) do
    if self:is_tag_available(tag_id) then
      table.insert(result, tag_id)
    end
  end
  return result
end

function little_corner_module:get_available_tags_in_group(group_cfg)
  local entries = {}
  for i = 0, group_cfg.tagsLength - 1 do
    local tag_id = group_cfg:tags(i)
    if self:is_tag_available(tag_id) then
      local tag_cfg = ExcelDataUtil.get_value(typeof(BXhsTagCfg), tag_id)
      table.insert(entries, {
        id = tag_id,
        rank = tag_cfg and tag_cfg.rank or 0,
        index = i
      })
    end
  end
  table.sort(entries, function(a, b)
    if a.rank ~= b.rank then
      return a.rank < b.rank
    end
    return a.index < b.index
  end)
  local result = {}
  for _, entry in ipairs(entries) do
    table.insert(result, entry.id)
  end
  return result
end

function little_corner_module:is_activity_tag_group(group_cfg)
  return group_cfg ~= nil and group_cfg.type == little_corner_module.tag_group_type.activity
end

function little_corner_module:get_sorted_tag_group_cfgs()
  local all_groups = ExcelDataUtil.get_table(typeof(CS.miHoYo.HYG.ExcelData.BXhsTagGroupCfg)) or {}
  local sorted = {}
  for _, group_cfg in pairs(all_groups) do
    table.insert(sorted, group_cfg)
  end
  table.sort(sorted, function(a, b)
    if a.rank ~= b.rank then
      return a.rank < b.rank
    end
    return a.id < b.id
  end)
  return sorted
end

function little_corner_module:get_post_layout_state(category)
  if category == nil then
    return little_corner_module.default_post_layout_state
  end
  local state = little_corner_module.post_layout_state[category]
  if state == nil then
    return little_corner_module.default_post_layout_state
  end
  return state
end

function little_corner_module:is_share_group_visible(category)
  if category == nil then
    return false
  end
  return little_corner_module.post_share_group_visible[category] == true
end

function little_corner_module:get_tab_behavior(tab_cfg)
  if tab_cfg == nil then
    return nil
  end
  if self:is_festival_tab(tab_cfg) then
    return little_corner_module.festival_tab_behavior
  end
  return little_corner_module.tab_behavior[tab_cfg.type]
end

function little_corner_module:is_festival_tab(tab_cfg)
  return tab_cfg ~= nil and (tab_cfg.activityid or 0) ~= 0
end

function little_corner_module:is_tab_available(tab_cfg)
  if not self:is_festival_tab(tab_cfg) then
    return true
  end
  return self:is_activity_open(tab_cfg.activityid)
end

function little_corner_module:get_festival_tab_tag_id(tab_cfg, silent)
  local tag_id = tab_cfg.tagid or 0
  if tag_id == 0 and not silent then
    Logger.LogWarning(string.format("[LittleCorner] festival tab id=%s has no TagID", tostring(tab_cfg.id)))
  end
  return tag_id
end

function little_corner_module:get_sorted_tab_cfgs()
  local all_tabs = ExcelDataUtil.get_table(typeof(CS.miHoYo.HYG.ExcelData.BXhsTabCfg)) or {}
  local sorted = {}
  for _, cfg in pairs(all_tabs) do
    if self:get_tab_behavior(cfg) ~= nil then
      table.insert(sorted, cfg)
    else
      Logger.LogWarning(string.format("[LittleCorner] unsupported tab type %s in XhsTabCfg, tab id=%s is skipped", tostring(cfg.type), tostring(cfg.id)))
    end
  end
  table.sort(sorted, function(a, b)
    return a.rank < b.rank
  end)
  return sorted
end

local POSTER_TYPE = {default = 1, activity = 2}

local function _is_poster_prior(cfg, current)
  if current == nil then
    return true
  end
  if cfg.rank ~= current.rank then
    return cfg.rank < current.rank
  end
  return cfg.id < current.id
end

function little_corner_module:get_poster()
  local all_posters = ExcelDataUtil.get_table(typeof(CS.miHoYo.HYG.ExcelData.BXhsPosterCfg)) or {}
  local activity_poster, default_poster
  for _, cfg in pairs(all_posters) do
    if string.is_valid(cfg.path) then
      if cfg.type == POSTER_TYPE.activity then
        if self:is_activity_open(cfg.activityid) and _is_poster_prior(cfg, activity_poster) then
          activity_poster = cfg
        end
      elseif cfg.type == POSTER_TYPE.default and _is_poster_prior(cfg, default_poster) then
        default_poster = cfg
      end
    end
  end
  local poster = activity_poster or default_poster
  if poster == nil then
    return nil, nil
  end
  local bg_color = string.is_valid(poster.bgcolor) and poster.bgcolor or nil
  return poster.path, bg_color
end

little_corner_module.exam_progress_text_id = {
  [1] = "LittleCorner_UI_001",
  [2] = "LittleCorner_UI_002",
  [3] = "LittleCorner_UI_003",
  [4] = "LittleCorner_UI_004",
  [5] = "LittleCorner_UI_005"
}

function little_corner_module:get_creator_level_cfgs()
  local all = ExcelDataUtil.get_table(typeof(CS.miHoYo.HYG.ExcelData.BXhsLevelCfg)) or {}
  local sorted = {}
  for _, cfg in pairs(all) do
    table.insert(sorted, cfg)
  end
  table.sort(sorted, function(a, b)
    return a.level < b.level
  end)
  return sorted
end

function little_corner_module:get_creator_level_cfg(level)
  return ExcelDataUtil.get_value(typeof(BXhsLevelCfg), level)
end

function little_corner_module:get_max_creator_level()
  local cfgs = self:get_creator_level_cfgs()
  return 0 < #cfgs and cfgs[#cfgs].level or 0
end

function little_corner_module:get_album_limit_by_level(level)
  local limit = 0
  if level == nil or level <= 0 then
    return limit
  end
  for _, cfg in ipairs(self:get_creator_level_cfgs()) do
    if level < cfg.level then
      break
    end
    if limit < cfg.albumlimit then
      limit = cfg.albumlimit
    end
  end
  return limit
end

function little_corner_module:get_cur_album_limit()
  local level = CsLittleCornerModuleUtil.CreatorLevel
  return self:get_album_limit_by_level(math.max(level, 1))
end

function little_corner_module:get_exam_progress_text(cfg, is_achieved)
  if cfg == nil then
    return ""
  end
  local exam_type = cfg.examtype
  if exam_type == nil or exam_type == self.exam_type.none then
    return ""
  end
  local text_id = self.exam_progress_text_id[exam_type]
  if text_id == nil then
    return ""
  end
  local current
  if is_achieved then
    current = cfg.examparam
  else
    current = math.min(self:get_creator_exam_cur_value(exam_type), cfg.examparam)
  end
  return UIUtil.get_text_by_id(text_id, current, cfg.examparam)
end

function little_corner_module:get_homepage_bg_cfgs()
  local all = ExcelDataUtil.get_table(typeof(CS.miHoYo.HYG.ExcelData.BXhsHomepageBgCfg)) or {}
  local sorted = {}
  for _, cfg in pairs(all) do
    table.insert(sorted, cfg)
  end
  table.sort(sorted, function(a, b)
    return a.id < b.id
  end)
  return sorted
end

function little_corner_module:get_homepage_bg_cfg(bg_id)
  return ExcelDataUtil.get_value(typeof(BXhsHomepageBgCfg), bg_id)
end

function little_corner_module:get_custom_homepage_bg_unlock_level()
  local cfgs = self:get_creator_level_cfgs()
  for _, cfg in ipairs(cfgs) do
    if cfg.unlockcustomhomepagebg == 1 then
      return cfg.level
    end
  end
  return 0
end

function little_corner_module:is_custom_homepage_bg_unlocked()
  local unlock_level = self:get_custom_homepage_bg_unlock_level()
  if unlock_level <= 0 then
    return false
  end
  return unlock_level <= CsLittleCornerModuleUtil.CreatorLevel
end

function little_corner_module:get_preset_homepage_bg_unlock_level(cfg)
  if cfg == nil then
    return 0
  end
  local level_cfgs = self:get_creator_level_cfgs()
  for _, level_cfg in ipairs(level_cfgs) do
    if level_cfg.unlockhomepagebg == cfg.id then
      return level_cfg.level
    end
  end
  return 0
end

function little_corner_module:is_preset_homepage_bg_unlocked(cfg)
  local unlock_level = self:get_preset_homepage_bg_unlock_level(cfg)
  if unlock_level <= 0 then
    return false
  end
  return unlock_level <= CsLittleCornerModuleUtil.CreatorLevel
end

local POST_MENU_ICON_ROOT = "UISprite/Load/LittleCorner/"
local post_menu_items = {
  {
    category = little_corner_module.little_corner_category.photo,
    text_id = "LittleCorner_UI_006",
    icon = POST_MENU_ICON_ROOT .. "Icon_LittleCorner_Menu_Post"
  },
  {
    category = little_corner_module.little_corner_category.ootd,
    text_id = "LittleCorner_UI_007",
    icon = POST_MENU_ICON_ROOT .. "Icon_LittleCorner_Menu_Clothing"
  },
  {
    category = little_corner_module.little_corner_category.blueprint,
    text_id = "LittleCorner_UI_008",
    icon = POST_MENU_ICON_ROOT .. "Icon_LittleCorner_Menu_Blueprint"
  }
}

function little_corner_module:get_post_menu_items()
  return post_menu_items
end

return little_corner_module
