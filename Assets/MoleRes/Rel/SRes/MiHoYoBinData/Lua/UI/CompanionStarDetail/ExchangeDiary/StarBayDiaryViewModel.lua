local M = G.Class("StarBayDiaryViewModel")
local query_state_util = require("UI/CompanionStarDetail/ExchangeDiary/StarBayDiaryQueryState")
local RecorderTypeEnum = NpcDiaryRecorderType
local CardSizeEnum = NpcDiaryCardSize
local clone_query_state = query_state_util.clone
local has_confirmed_filter = query_state_util.has_confirmed_filter

local function dict_to_sorted_list(dic, sort_func)
  local result = {}
  for _, value in pairs(dic or {}) do
    table.insert(result, value)
  end
  if sort_func then
    table.sort(result, sort_func)
  end
  return result
end

function M:__ctor()
  self._npc_id = 0
  self._red_point_gameplay_ids = {tab = 0, entry = 0}
  self._applied_query_state = clone_query_state(nil)
  self._draft_filter_state = clone_query_state(nil)
  self._filter_selected_cache = {
    type = {},
    recorder = {},
    photo = {}
  }
  self._filter_query_state_cache = {
    searchText = "",
    selectedTypeIds = {},
    selectedRecorderTypes = {},
    requirePhoto = false
  }
  self._diary_cfg_table = nil
  self._type_cfg_table = nil
  self._style_cfg_cache = {}
  self._filter_groups_cache = nil
end

function M:_get_diary_cfg_table()
  if self._diary_cfg_table == nil then
    self._diary_cfg_table = LocalDataUtil.get_table(typeof(NpcDiaryCfg)) or {}
  end
  return self._diary_cfg_table
end

function M:_get_type_cfg_table()
  if self._type_cfg_table == nil then
    self._type_cfg_table = LocalDataUtil.get_table(typeof(NpcDiaryTypeCfg)) or {}
  end
  return self._type_cfg_table
end

function M:_get_style_cfg_by_npc_id(npc_id)
  if npc_id == nil then
    return nil
  end
  if self._style_cfg_cache[npc_id] ~= nil then
    return self._style_cfg_cache[npc_id] or nil
  end
  local style_cfg = CsCompanionStarModuleUtil.GetDiaryStyleCfgForLua(npc_id, RecorderTypeEnum.Npc) or false
  self._style_cfg_cache[npc_id] = style_cfg
  return style_cfg or nil
end

function M:get_style_cfg_by_npc_id(npc_id)
  return self:_get_style_cfg_by_npc_id(npc_id)
end

function M:_resolve_entry_style_cfg(type_cfg)
  local recorder_type = type_cfg and type_cfg.recorderType or RecorderTypeEnum.Npc
  if recorder_type == RecorderTypeEnum.Player then
    return self:_get_style_cfg_by_npc_id(0)
  end
  return self:_get_style_cfg_by_npc_id(self._npc_id)
end

function M:set_npc_id(npc_id)
  npc_id = npc_id or 0
  if self._npc_id == npc_id then
    return
  end
  self._npc_id = npc_id
  self:_invalidate_filter_groups_cache()
end

function M:set_red_point_gameplay_ids(tab_gameplay_id, entry_gameplay_id)
  local tab_changed = self._red_point_gameplay_ids.tab ~= (tab_gameplay_id or 0)
  local entry_changed = self._red_point_gameplay_ids.entry ~= (entry_gameplay_id or 0)
  self._red_point_gameplay_ids.tab = tab_gameplay_id or 0
  self._red_point_gameplay_ids.entry = entry_gameplay_id or 0
  if tab_changed or entry_changed then
    self:_invalidate_filter_groups_cache()
  end
end

function M:get_red_point_gameplay_ids()
  return self._red_point_gameplay_ids.tab, self._red_point_gameplay_ids.entry
end

function M:_invalidate_filter_groups_cache()
  self._filter_groups_cache = nil
end

function M:_build_entry_contexts(runtime_entries)
  local entry_contexts = {}
  local type_cfg_table = self:_get_type_cfg_table()
  local diary_cfg = self:_get_diary_cfg_table()[self._npc_id]
  local diary_entry_cfg_by_index = {}
  local runtime_entry_list = list_to_table(runtime_entries) or {}
  if diary_cfg and diary_cfg.entries then
    for _, entry_cfg in ipairs(list_to_table(diary_cfg.entries) or {}) do
      if entry_cfg then
        diary_entry_cfg_by_index[entry_cfg.unlockIndex] = entry_cfg
      end
    end
  end
  for _, view_data in ipairs(runtime_entry_list) do
    local entry_cfg = diary_entry_cfg_by_index[view_data.unlockIndex]
    local type_cfg = entry_cfg and type_cfg_table[entry_cfg.typeId] or nil
    local recorder_type = type_cfg and type_cfg.recorderType or RecorderTypeEnum.Npc
    local style_cfg = self:_resolve_entry_style_cfg(type_cfg)
    local photo_alias = entry_cfg and entry_cfg.photoAlias or ""
    table.insert(entry_contexts, {
      view_data = view_data,
      entry_cfg = entry_cfg,
      type_cfg = type_cfg,
      style_cfg = style_cfg,
      recorder_type = recorder_type,
      has_photo = string.is_valid(photo_alias) and string.is_valid(view_data.fileKey or ""),
      is_big = entry_cfg and entry_cfg.cardSize == CardSizeEnum.Big or false,
      file_key = view_data.fileKey or "",
      photo_alias = photo_alias,
      photo_review_status = view_data.photoReviewStatus or 0
    })
  end
  table.sort(entry_contexts, function(left, right)
    local left_ts = left and left.view_data and left.view_data.unlockTimestamp or 0
    local right_ts = right and right.view_data and right.view_data.unlockTimestamp or 0
    if left_ts ~= right_ts then
      return left_ts < right_ts
    end
    local left_index = left and left.view_data and left.view_data.unlockIndex or 0
    local right_index = right and right.view_data and right.view_data.unlockIndex or 0
    return left_index < right_index
  end)
  return entry_contexts
end

function M:_query_raw_view_data_list()
  return list_to_table(CsCompanionStarModuleUtil.GetDiaryEntryViewDataList(self._npc_id, self._red_point_gameplay_ids.entry)) or {}
end

function M:query_entry_contexts()
  local query_state = self._applied_query_state
  local query_result = CsCompanionStarModuleUtil.QueryDiaryEntryViewDataListForLua(self._npc_id, query_state.searchText or "", query_state.selectedTypeIds, query_state.selectedRecorderTypes, query_state.requirePhoto == true, self._red_point_gameplay_ids.tab, self._red_point_gameplay_ids.entry)
  local runtime_entries = query_result and list_to_table(query_result.entries) or {}
  return self:_build_entry_contexts(runtime_entries)
end

function M:get_all_entry_contexts()
  return self:_build_entry_contexts(self:_query_raw_view_data_list())
end

function M:paginate(entry_contexts)
  local page_descriptors = {}
  if #entry_contexts == 0 then
    return page_descriptors
  end
  local page_data = {
    left = {},
    right = {}
  }
  local current_side_key = "left"
  local current_side_used = 0
  
  local function flush_new_page()
    table.insert(page_descriptors, page_data)
    page_data = {
      left = {},
      right = {}
    }
    current_side_key = "left"
    current_side_used = 0
  end
  
  local function switch_side_or_page(entry_size)
    if current_side_key == "left" then
      current_side_key = "right"
      current_side_used = #page_data.right == 0 and 0 or 2
      if entry_size <= 2 and current_side_used + entry_size <= 2 then
        return
      end
    end
    flush_new_page()
  end
  
  for _, entry_context in ipairs(entry_contexts) do
    local entry_size = entry_context.is_big and 2 or 1
    if 2 < current_side_used + entry_size then
      switch_side_or_page(entry_size)
    end
    table.insert(page_data[current_side_key], entry_context)
    current_side_used = current_side_used + entry_size
    if 2 <= current_side_used and current_side_key == "left" then
      current_side_key = "right"
      current_side_used = 0
    elseif 2 <= current_side_used and current_side_key == "right" then
      flush_new_page()
    end
  end
  if #page_data.left > 0 or #page_data.right > 0 then
    table.insert(page_descriptors, page_data)
  end
  return page_descriptors
end

function M:resolve_page_index(current_page_index, page_count, page_mode)
  if page_count <= 0 then
    return 0
  end
  if page_mode == "default_last" then
    return page_count
  end
  if page_mode == "first" then
    return 1
  end
  if current_page_index <= 0 then
    return page_count
  end
  return math.clamp(current_page_index, 1, page_count)
end

function M:resolve_filter_groups()
  if self._filter_groups_cache ~= nil then
    return self._filter_groups_cache
  end
  local type_groups = {}
  local recorder_groups = {}
  local photo_count = 0
  local filter_entry_contexts = self:get_all_entry_contexts()
  for _, entry_context in ipairs(filter_entry_contexts) do
    if entry_context.entry_cfg then
      local type_id = entry_context.entry_cfg.typeId or 0
      type_groups[type_id] = type_groups[type_id] or {
        key = type_id,
        label = entry_context.type_cfg and entry_context.type_cfg.displayName:ToStringExplicit() or "",
        count = 0,
        icon_path = "",
        style_state_id = entry_context.type_cfg and entry_context.type_cfg.styleStateId or 0
      }
      type_groups[type_id].count = type_groups[type_id].count + 1
    end
    recorder_groups[entry_context.recorder_type] = recorder_groups[entry_context.recorder_type] or {
      key = entry_context.recorder_type,
      label = UIUtil.get_text_by_id(entry_context.recorder_type == RecorderTypeEnum.Player and "NpcStar_Diary_Recorder_Player" or "NpcStar_Diary_Recorder_Npc"),
      label_text_id = entry_context.recorder_type == RecorderTypeEnum.Player and "NpcStar_Diary_Recorder_Player" or "NpcStar_Diary_Recorder_Npc",
      count = 0,
      icon_path = ""
    }
    recorder_groups[entry_context.recorder_type].count = recorder_groups[entry_context.recorder_type].count + 1
    if entry_context.has_photo then
      photo_count = photo_count + 1
    end
  end
  self._filter_groups_cache = {
    {
      group_key = "type",
      selection_mode = "multi",
      title_text_id = "NpcStar_Diary_Select_Type",
      use_color_state = true,
      items = dict_to_sorted_list(type_groups, function(a, b)
        return (a.key or 0) < (b.key or 0)
      end)
    },
    {
      group_key = "recorder",
      selection_mode = "multi",
      title_text_id = "NpcStar_Diary_Select_Recorder",
      items = dict_to_sorted_list(recorder_groups, function(a, b)
        return tostring(a.label or "") < tostring(b.label or "")
      end)
    },
    {
      group_key = "photo",
      selection_mode = "single",
      title_text_id = "NpcStar_Diary_Select_Image",
      items = {
        {
          key = true,
          label_text_id = "NpcStar_Diary_Image_Only",
          count = photo_count,
          icon_path = ""
        }
      }
    }
  }
  return self._filter_groups_cache
end

function M:get_filter_conversion_states()
  return self._draft_filter_state, self._filter_selected_cache, self._filter_query_state_cache
end

function M:apply_confirmed_filter_state(query_state)
  self._draft_filter_state = clone_query_state(query_state)
  local old_search_text = self._applied_query_state.searchText
  self._applied_query_state = clone_query_state(query_state)
  self._applied_query_state.searchText = old_search_text
end

function M:apply_search_text(normalized_text)
  if self._applied_query_state.searchText == normalized_text then
    return false
  end
  self._applied_query_state.searchText = normalized_text
  return true
end

function M:clear_search_text()
  if self._applied_query_state.searchText == "" then
    return false
  end
  self._applied_query_state.searchText = ""
  return true
end

function M:reset()
  self._applied_query_state = clone_query_state(nil)
  self._draft_filter_state = clone_query_state(nil)
  self:_invalidate_filter_groups_cache()
end

function M:get_applied_query_state()
  return clone_query_state(self._applied_query_state)
end

function M:has_applied_filter()
  return has_confirmed_filter(self._applied_query_state)
end

return M
