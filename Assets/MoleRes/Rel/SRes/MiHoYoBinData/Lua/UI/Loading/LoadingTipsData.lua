loading_tips_module = loading_tips_module or {}
loading_tips_module._cname = "loading_tips_module"
local COMMON_SCENE_KEY = 0
local MIN_INTERVAL_FLOOR = 1
local tips_cfg_type

local function get_tips_cfg_table()
  if tips_cfg_type == nil then
    local cfg_class = CS and CS.miHoYo and CS.miHoYo.HYG and CS.miHoYo.HYG.ExcelData and CS.miHoYo.HYG.ExcelData.BLoadingTipsCfg
    if cfg_class == nil then
      return {}
    end
    tips_cfg_type = typeof(cfg_class)
  end
  return ExcelDataUtil.get_table(tips_cfg_type) or {}
end

local function get_min_interval(cfg)
  return math.max(MIN_INTERVAL_FLOOR, cfg.mininterval or 0)
end

local function split_list(str)
  local list = {}
  if not string.is_valid(str) then
    return list
  end
  for item in string.gmatch(str, "[^|]+") do
    local trimmed = string.gsub(item, "^%s*(.-)%s*$", "%1")
    if trimmed ~= "" then
      table.insert(list, trimmed)
    end
  end
  return list
end

local function read_id_array(cfg, field_name)
  local ids = {}
  local accessor = cfg[field_name]
  if type(accessor) ~= "function" then
    return ids
  end
  for i = 0, (cfg[field_name .. "Length"] or 0) - 1 do
    local id = accessor(cfg, i)
    if id ~= nil and id ~= 0 then
      table.insert(ids, id)
    end
  end
  return ids
end

local function push_to_bucket(dict, key, value)
  local bucket = dict[key]
  if bucket == nil then
    bucket = {}
    dict[key] = bucket
  end
  table.insert(bucket, value)
end

local function list_contains(list, value)
  for i = 1, #list do
    if list[i] == value then
      return true
    end
  end
  return false
end

local _cached_tag_uint

local function tag_name_to_uint(tag_name)
  if _cached_tag_uint == nil then
    _cached_tag_uint = {}
  end
  local u = _cached_tag_uint[tag_name]
  if u == nil then
    u = TagUtil.tag_string_to_uint(tag_name) or 0
    _cached_tag_uint[tag_name] = u
    if u == 0 then
      Logger.LogError("[loading_tips] 非法场景 tag: " .. tostring(tag_name))
    end
  end
  return u ~= 0 and u or nil
end

local function add_used_tag(module, tag_uint)
  module._used_tags[tag_uint] = true
end

local function parse_block_rule(module, cfg)
  if string.is_valid(cfg.blockscenetag) then
    local tags = {}
    for _, name in ipairs(split_list(cfg.blockscenetag)) do
      local u = tag_name_to_uint(name)
      if u ~= nil then
        add_used_tag(module, u)
        tags[#tags + 1] = u
      end
    end
    return 0 < #tags and {tags = tags} or nil
  end
  local ids = read_id_array(cfg, "blocksceneid")
  if #ids == 0 then
    return nil
  end
  local set = {}
  for _, sid in ipairs(ids) do
    set[sid] = true
  end
  return {ids = set}
end

local function index_tip(module, cfg, tip_id)
  local block = parse_block_rule(module, cfg)
  if block ~= nil then
    module._tip_block[tip_id] = block
  end
  if string.is_valid(cfg.goscenelimittag) then
    for _, name in ipairs(split_list(cfg.goscenelimittag)) do
      local u = tag_name_to_uint(name)
      if u ~= nil then
        add_used_tag(module, u)
        push_to_bucket(module._show_by_tag, u, tip_id)
      end
    end
    return
  end
  local ids = read_id_array(cfg, "goscenelimitid")
  if 0 < #ids then
    for _, sid in ipairs(ids) do
      push_to_bucket(module._show_by_scene, sid, tip_id)
    end
    return
  end
  if block ~= nil then
    module._blockonly_tips[#module._blockonly_tips + 1] = tip_id
  else
    module._common_tips[#module._common_tips + 1] = tip_id
  end
end

function loading_tips_module:reset_scene_cache()
  _cached_tag_uint = nil
  self._scene_tag_cache = nil
end

function loading_tips_module:_scene_matched_tags(scene_id)
  local cache = self._scene_tag_cache
  if cache == nil then
    cache = {}
    self._scene_tag_cache = cache
  end
  local matched = cache[scene_id]
  if matched == nil then
    matched = {}
    for t in pairs(self._used_tags) do
      if TagUtil.scene_config_has_tag(scene_id, t) then
        matched[t] = true
      end
    end
    cache[scene_id] = matched
  end
  return matched
end

function loading_tips_module:_is_blocked(tip_id, scene_id, matched_set)
  local block = self._tip_block[tip_id]
  if block == nil then
    return false
  end
  if block.ids ~= nil and block.ids[scene_id] then
    return true
  end
  if block.tags ~= nil then
    for i = 1, #block.tags do
      if matched_set[block.tags[i]] then
        return true
      end
    end
  end
  return false
end

function loading_tips_module:_collect_scene_candidates(scene_id)
  local matched = self:_scene_matched_tags(scene_id)
  local seen = {}
  local candidates = {}
  
  local function add_bucket(bucket)
    if bucket == nil then
      return
    end
    for i = 1, #bucket do
      local tip_id = bucket[i]
      if not seen[tip_id] and not self:_is_blocked(tip_id, scene_id, matched) then
        seen[tip_id] = true
        candidates[#candidates + 1] = tip_id
      end
    end
  end
  
  add_bucket(self._show_by_scene[scene_id])
  for tag_uint in pairs(matched) do
    add_bucket(self._show_by_tag[tag_uint])
  end
  add_bucket(self._blockonly_tips)
  return candidates
end

function loading_tips_module:_can_persist()
  return self._persist_enabled == true and CsLocalSaveDataUtil ~= nil and not CsLocalSaveDataUtil.IsNull()
end

function loading_tips_module:_load_intervals()
  local intervals = {}
  if not self:_can_persist() then
    return intervals
  end
  local saved = CsLocalSaveDataUtil.GetString(LocalSaveID.LoadingTipsIntervals, "")
  for entry in string.gmatch(saved, "[^|]+") do
    local id_str, left_str = string.match(entry, "^(%d+):(%d+)$")
    local tip_id = tonumber(id_str)
    local left = tonumber(left_str)
    if tip_id ~= nil and left ~= nil and 0 < left then
      intervals[tip_id] = left
    end
  end
  return intervals
end

function loading_tips_module:_save_intervals()
  if not self:_can_persist() then
    return
  end
  local entries = {}
  for tip_id, left in pairs(self._intervals) do
    table.insert(entries, string.format("%d:%d", tip_id, left))
  end
  table.sort(entries)
  CsLocalSaveDataUtil.SetString(LocalSaveID.LoadingTipsIntervals, table.concat(entries, "|"))
end

function loading_tips_module:init_tips_data(finished_task_ids)
  local init_time = os.clock() * 1000
  self._show_by_scene = {}
  self._show_by_tag = {}
  self._blockonly_tips = {}
  self._common_tips = {}
  self._tip_block = {}
  self._used_tags = {}
  self._locked_tasks = {}
  self._scene_tag_cache = nil
  self._persist_enabled = finished_task_ids ~= nil
  self._intervals = self:_load_intervals()
  self._gm_tip_queue = {}
  local finished_set = {}
  for _, task_id in ipairs(list_to_table(finished_task_ids)) do
    finished_set[task_id] = true
  end
  local tips_cfg_table = get_tips_cfg_table()
  for _, cfg in pairs(tips_cfg_table) do
    index_tip(self, cfg, cfg.id)
    self:_index_tip_lock(cfg, finished_set)
  end
  Logger.Log("[loading_tips] init_time: " .. tostring(os.clock() * 1000 - init_time))
end

function loading_tips_module:_index_tip_lock(cfg, finished_set)
  local unlock_task_id = cfg.unlocktaskid or 0
  if unlock_task_id == 0 then
    return
  end
  local is_finished
  if finished_set ~= nil then
    is_finished = finished_set[unlock_task_id] == true
  else
    is_finished = task_module:task_is_finish(unlock_task_id)
  end
  if not is_finished then
    self._locked_tasks[unlock_task_id] = true
  end
end

function loading_tips_module:_ensure_inited()
  if self._show_by_scene == nil then
    self:init_tips_data(nil)
  end
end

function loading_tips_module:on_tasks_finished(task_ids)
  if self._locked_tasks == nil or task_ids == nil then
    return
  end
  for _, task_id in ipairs(list_to_table(task_ids)) do
    self._locked_tasks[task_id] = nil
  end
end

function loading_tips_module:_can_pick_in_scene(tip_id, scene_id)
  if scene_id ~= nil and scene_id ~= COMMON_SCENE_KEY and list_contains(self:_collect_scene_candidates(scene_id), tip_id) then
    return true
  end
  return list_contains(self._common_tips, tip_id)
end

function loading_tips_module:gm_enqueue_tip(tip_id)
  self:_ensure_inited()
  tip_id = tonumber(tip_id)
  if tip_id == nil then
    return false, "非法 tip id"
  end
  local cfg = get_tips_cfg_table()[tip_id]
  if cfg == nil then
    return false, "tip 配置不存在: " .. tostring(tip_id)
  end
  local cur_scene_id = level_module:get_cur_scene_id()
  if not self:_can_pick_in_scene(tip_id, cur_scene_id) then
    return false, "当前场景不可显示该 tip: " .. tostring(tip_id)
  end
  local unlock_task_id = cfg.unlocktaskid or 0
  if unlock_task_id ~= 0 and self._locked_tasks[unlock_task_id] then
    return false, "tip 未解锁 (task " .. tostring(unlock_task_id) .. ")"
  end
  self._gm_tip_queue = self._gm_tip_queue or {}
  table.insert(self._gm_tip_queue, tip_id)
  return true, "已加入 GM Loading Tip 队列: " .. tostring(tip_id)
end

function loading_tips_module:_dequeue_gm_tip()
  local queue = self._gm_tip_queue
  if queue == nil then
    return nil
  end
  local cfg_table = get_tips_cfg_table()
  while 0 < #queue do
    local tip_id = table.remove(queue, 1)
    local cfg = cfg_table[tip_id]
    if cfg ~= nil then
      return cfg
    end
  end
  return nil
end

function loading_tips_module:_is_available(cfg)
  local unlock_task_id = cfg.unlocktaskid or 0
  if unlock_task_id ~= 0 and self._locked_tasks[unlock_task_id] then
    return false
  end
  return self._intervals[cfg.id] == nil
end

function loading_tips_module:_select_best(bucket, cfg_table)
  if bucket == nil then
    return nil
  end
  local best, best_rank, best_weight = nil, 0, 0
  local tie_count = 0
  for i = 1, #bucket do
    local cfg = cfg_table[bucket[i]]
    if cfg ~= nil and self:_is_available(cfg) then
      local rank = cfg.rank or 0
      local weight = cfg.weight or 0
      if best == nil or best_rank < rank or rank == best_rank and best_weight < weight then
        best, best_rank, best_weight = cfg, rank, weight
        tie_count = 1
      elseif rank == best_rank and weight == best_weight then
        tie_count = tie_count + 1
        if 1 > math.random() * tie_count then
          best = cfg
        end
      end
    end
  end
  return best
end

function loading_tips_module:_refresh_intervals(picked, cfg_table)
  local picked_id = picked.id
  for tip_id, left in pairs(self._intervals) do
    if tip_id ~= picked_id then
      local rest = cfg_table[tip_id] ~= nil and left - 1 or 0
      self._intervals[tip_id] = 0 < rest and rest or nil
    end
  end
  self._intervals[picked_id] = get_min_interval(picked)
  self:_save_intervals()
end

function loading_tips_module:pick_tip(from_scene_id, to_scene_id)
  self:_ensure_inited()
  local gm_tip = self:_dequeue_gm_tip()
  if gm_tip ~= nil then
    return gm_tip
  end
  local scene_key = to_scene_id ~= nil and to_scene_id ~= 0 and to_scene_id or from_scene_id
  if scene_key == nil then
    return nil
  end
  local pick_time = os.clock() * 1000
  local cfg_table = get_tips_cfg_table()
  local best
  if scene_key ~= COMMON_SCENE_KEY then
    best = self:_select_best(self:_collect_scene_candidates(scene_key), cfg_table)
  end
  if best == nil then
    best = self:_select_best(self._common_tips, cfg_table)
  end
  if best == nil then
    return nil
  end
  self:_refresh_intervals(best, cfg_table)
  Logger.Log("[loading_tips] pick_time: " .. tostring(os.clock() * 1000 - pick_time))
  return best
end

return loading_tips_module
