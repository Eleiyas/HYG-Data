local M = G.Class("FocusMachine")
local RESERVED_BACK = "back"
local VALID_HISTORY = {
  descend = true,
  lateral = true,
  reset = true
}
local IS_DEBUG = true

local function eval(field, arg)
  if type(field) == "function" then
    return field(arg)
  end
  return field
end

local function append_path(path, value)
  local extended = {}
  for i, v in ipairs(path) do
    extended[i] = v
  end
  extended[#extended + 1] = value
  return extended
end

local function path_equal(a, b)
  if a == nil and b == nil then
    return true
  end
  if a == nil or b == nil then
    return false
  end
  if #a ~= #b then
    return false
  end
  for i = 1, #a do
    if a[i] ~= b[i] then
      return false
    end
  end
  return true
end

function M:__ctor()
  self._cfg = nil
  self._host = nil
  self._collect = nil
  self._owner = nil
  self._pointer = nil
  self._came_from = {}
  self._committed_path = nil
  self._edges = {}
  self._state_count = 0
end

function M:_assert_parents_acyclic()
  local color = {}
  
  local function visit(name)
    local st = self._cfg.states[name]
    local c = color[name] or 0
    if c == 1 then
      error("FocusMachine: 父图存在环，出现在状态 '" .. tostring(name) .. "'")
    end
    if c == 2 then
      return
    end
    color[name] = 1
    for _, p in ipairs(st.parents or {}) do
      assert(self._cfg.states[p] ~= nil, "FocusMachine: 状态 '" .. tostring(name) .. "' 的 parents 引用了未声明的状态 '" .. tostring(p) .. "'")
      visit(p)
    end
    color[name] = 2
  end
  
  for name, _ in pairs(self._cfg.states) do
    visit(name)
  end
end

function M:_assert_states_reach_floor()
  local has_floor = false
  for _, st in pairs(self._cfg.states) do
    if not st.parents or #st.parents == 0 then
      has_floor = true
    end
  end
  assert(has_floor, "FocusMachine: 配置里没有任何 floor 状态(parents 为空)")
  local memo = {}
  
  local function reaches(name)
    if memo[name] ~= nil then
      return memo[name]
    end
    local st = self._cfg.states[name]
    if not st.parents or #st.parents == 0 then
      memo[name] = true
      return true
    end
    memo[name] = false
    for _, p in ipairs(st.parents) do
      if reaches(p) then
        memo[name] = true
        break
      end
    end
    return memo[name]
  end
  
  for name, _ in pairs(self._cfg.states) do
    assert(reaches(name), "FocusMachine: 状态 '" .. tostring(name) .. "' 沿 parents 无法到达任何 floor")
  end
end

function M:_assert_states_shape()
  local count = 0
  for name, st in pairs(self._cfg.states) do
    count = count + 1
    local has_locate = st.locate ~= nil
    local has_sub = st.sub ~= nil
    assert(has_locate ~= has_sub, "FocusMachine: 状态 '" .. tostring(name) .. "' 必须且只能声明 locate 或 sub 之一")
    if has_sub then
      assert(st.segment ~= nil, "FocusMachine: 委派状态 '" .. tostring(name) .. "' 缺少 segment")
    end
  end
  self._state_count = count
end

function M:_build_edges()
  self._edges = {}
  for _, edge in ipairs(self._cfg.edges or {}) do
    assert(edge.action ~= nil, "FocusMachine: edge.action 必填")
    assert(edge.action ~= RESERVED_BACK, "FocusMachine: 不能声明 action = \"back\" 的边，back 走 fire(\"back\") 固有入口")
    assert(self._cfg.states[edge.from] ~= nil, "FocusMachine: 边的 from '" .. tostring(edge.from) .. "' 未声明")
    assert(self._cfg.states[edge.to] ~= nil, "FocusMachine: 边的 to '" .. tostring(edge.to) .. "' 未声明")
    local history = edge.history or "descend"
    assert(VALID_HISTORY[history], "FocusMachine: 边的 history 取值非法: " .. tostring(edge.history))
    self._edges[edge.from] = self._edges[edge.from] or {}
    assert(self._edges[edge.from][edge.action] == nil, "FocusMachine: 状态 '" .. tostring(edge.from) .. "' 重复声明 action '" .. tostring(edge.action) .. "'")
    self._edges[edge.from][edge.action] = {
      from = edge.from,
      to = edge.to,
      history = history
    }
  end
end

function M:init(cfg, host, collect_state, commit)
  assert(type(cfg) == "table", "FocusMachine: cfg 必填")
  assert(type(cfg.states) == "table" and next(cfg.states) ~= nil, "FocusMachine: cfg.states 必填且不能为空")
  assert(cfg.initial ~= nil and cfg.states[cfg.initial] ~= nil, "FocusMachine: cfg.initial 必须是 states 里声明过的状态")
  assert(commit ~= nil and commit.FocusGroup ~= nil, "FocusMachine: 请传入navigation router")
  self._cfg = cfg
  self._host = host
  self._collect = collect_state
  self._navi_router = commit
  self._owner = nil
  self._committed_path = nil
  self:_assert_states_shape()
  self:_assert_parents_acyclic()
  self:_assert_states_reach_floor()
  self:_build_edges()
  self._pointer = cfg.initial
  self._came_from = {}
end

function M:fire(action)
  if action == RESERVED_BACK then
    return self:_fire_back()
  end
  local edge = self:_find_edge(self._pointer, action)
  if not edge then
    return false
  end
  local S = self:_collect_state()
  if not self:_target_reachable(edge.to, S) then
    return false
  end
  self:_apply_history(edge)
  return self:_commit_from_root()
end

function M:refresh()
  if self._owner then
    return self._owner:refresh()
  end
  return self:_resolve_and_commit()
end

function M:reset()
  self._pointer = self._cfg.initial
  self._came_from = {}
end

function M:_collect_state()
  return self._collect(self._host)
end

function M:_can_hold(name, S)
  local st = self._cfg.states[name]
  if st.sub ~= nil then
    local child = self:_get_sub_machine(st)
    local ok = child ~= nil and child:_can_hold_any()
    ok = st.can_hold ~= nil and ok and (eval(st.can_hold, S) and true or false)
    return ok and true or false
  end
  if st.can_hold == nil then
    return true
  end
  return eval(st.can_hold, S) and true or false
end

function M:_can_show(name, S)
  local st = self._cfg.states[name]
  if st.can_show == nil then
    return true
  end
  return eval(st.can_show, S) and true or false
end

function M:_can_hold_any()
  local S = self:_collect_state()
  for name, _ in pairs(self._cfg.states) do
    if self:_can_hold(name, S) then
      return true
    end
  end
  return false
end

function M:_target_reachable(name, S)
  if not self:_can_hold(name, S) then
    return false
  end
  local st = self._cfg.states[name]
  if st.sub ~= nil then
    return true
  end
  if not self:_can_show(name, S) then
    return false
  end
  return eval(st.locate, S) ~= nil
end

function M:_fallback_up(name)
  local t = self._came_from[name]
  if t ~= nil then
    return t
  end
  local st = self._cfg.states[name]
  if st.parents and st.parents[1] ~= nil then
    return st.parents[1]
  end
  return nil
end

function M:_get_sub_machine(st)
  if st.sub == nil then
    return nil
  end
  local panel = type(st.sub) == "string" and self._host[st.sub] or st.sub(self._host)
  if is_null(panel) then
    return nil
  end
  if not panel.get_focus_machine then
    return nil
  end
  local child = panel:get_focus_machine()
  if child == nil then
    return nil
  end
  if child._owner == nil then
    local ancestor = self
    while ancestor ~= nil do
      assert(ancestor ~= child, "FocusMachine: 一台机不能是自己的祖先")
      ancestor = ancestor._owner
    end
    child._owner = self
  else
    assert(child._owner == self, "FocusMachine: 同一台子机不能同时属于多个父机")
  end
  return child
end

function M:_root()
  local m = self
  while m._owner do
    m = m._owner
  end
  return m
end

function M:_resolve(path)
  local S = self:_collect_state()
  local guard = self._state_count
  while self._pointer and not self:_can_hold(self._pointer, S) and 0 < guard do
    local up = self:_fallback_up(self._pointer)
    if up == nil then
      break
    end
    self._came_from[self._pointer] = nil
    self._pointer = up
    guard = guard - 1
  end
  local r, seen = self._pointer, {}
  while r and not seen[r] do
    seen[r] = true
    local seg = self:_try_land(r, S, path)
    if seg ~= nil then
      return seg
    end
    r = self:_fallback_up(r)
  end
  return nil
end

function M:_try_land(name, S, path)
  if not self:_can_hold(name, S) then
    return nil
  end
  local st = self._cfg.states[name]
  if st.sub ~= nil then
    local child = self:_get_sub_machine(st)
    if not child then
      return nil
    end
    local own_seg = eval(st.segment, S)
    local result = child:_resolve(append_path(path, own_seg))
    if result == nil then
      return nil
    end
    if st.prepare then
      st.prepare(self._host, S)
    end
    return result
  end
  if not self:_can_show(name, S) then
    return nil
  end
  local val = eval(st.locate, S)
  if val == nil then
    return nil
  end
  if st.prepare then
    st.prepare(self._host, S)
  end
  return append_path(path, val)
end

function M:_resolve_and_commit()
  local path = self:_resolve({})
  local guard = self._state_count
  while path ~= nil do
    if self:_commit(path) then
      self._committed_path = path
      return true
    end
    if guard <= 0 then
      break
    end
    guard = guard - 1
    if not self._pointer then
      break
    end
    local up = self:_fallback_up(self._pointer)
    if up == nil then
      break
    end
    self._came_from[self._pointer] = nil
    self._pointer = up
    path = self:_resolve({})
  end
  self:_commit(nil)
  self._committed_path = nil
  return false
end

function M:_commit_from_root()
  local root = self:_root()
  local before = root._committed_path
  root:_resolve_and_commit()
  return not path_equal(before, root._committed_path)
end

function M:_commit(path)
  if not InputManagerIns:is_joystick() then
    return true
  end
  if not self._navi_router then
    return true
  end
  if self.IS_DEBUG then
    local path_str = ""
    if path then
      for _, cur_index in ipairs(path) do
        path_str = path_str .. tostring(cur_index)
        if cur_index < #path then
          path_str = path_str .. "->"
        end
      end
    end
    Logger.Log("[Focus Machine] Current At " .. path_str)
  end
  local index = path and path[1]
  return self._navi_router:FocusGroup(index)
end

function M:_find_edge(name, action)
  local by_action = self._edges[name]
  return by_action and by_action[action] or nil
end

function M:_apply_history(edge)
  local from = self._pointer
  self._pointer = edge.to
  if edge.history == "descend" then
    local to_st = self._cfg.states[edge.to]
    local is_parent = false
    for _, p in ipairs(to_st.parents or {}) do
      if p == from then
        is_parent = true
        break
      end
    end
    assert(is_parent, "FocusMachine: descend 边把 came_from 写成了非父状态(" .. tostring(from) .. " 不是 " .. tostring(edge.to) .. " 的 parents)")
    self._came_from[edge.to] = from
  elseif edge.history == "reset" then
    self._came_from[edge.to] = nil
  end
end

function M:_fire_back()
  local st = self._cfg.states[self._pointer]
  if st and st.sub ~= nil then
    local child = self:_get_sub_machine(st)
    if child and child:fire(RESERVED_BACK) then
      return true
    end
  end
  local t = self._came_from[self._pointer]
  if t == nil then
    return false
  end
  self._came_from[self._pointer] = nil
  self._pointer = t
  return self:_commit_from_root()
end

return M
