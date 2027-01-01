local Lua3CUtil = {}
Lua3CUtil._cname = "Lua3CUtil"
Lua3CUtil.debug_trace = false
local _ui_state_holders = {}
local _ui_state_enter_traces = {}
local _ui_state_enter_seqs = {}
local _ui_state_seq_counter = 0
local _state_tag_names

local function _get_ui_state_tag_name(tag_id)
  if _state_tag_names == nil then
    _state_tag_names = {}
    if StateTags and StateTags.Tags then
      for name, id in pairs(StateTags.Tags) do
        _state_tag_names[id] = name
      end
    end
  end
  local name = _state_tag_names[tag_id]
  if name then
    return string.format("%s(%s)", name, tostring(tag_id))
  end
  return tostring(tag_id)
end

local _window_entrance_cfgs

local function _build_window_entrance_index()
  local cfg_table = LocalDataUtil.get_table(typeof(FunctionEntranceStateCfg))
  if cfg_table == nil then
    return false
  end
  _window_entrance_cfgs = {}
  for _, cfg in pairs(cfg_table) do
    local names = cfg.windowNames
    if names ~= nil then
      for i = 0, names.Count - 1 do
        local window_name = names[i]
        if string.is_valid(window_name) then
          local exist = _window_entrance_cfgs[window_name]
          if exist ~= nil and exist ~= cfg then
            Logger.LogError(string.format("[UIState] 界面 %s 同时关联了入口 %s 和 %s，只会用前者的 uiStateTag", window_name, tostring(exist.entranceId), tostring(cfg.entranceId)))
          else
            _window_entrance_cfgs[window_name] = cfg
          end
        end
      end
    end
  end
  return true
end

function Lua3CUtil.get_entrance_cfg_by_window(window_name)
  if _window_entrance_cfgs == nil and not _build_window_entrance_index() then
    return nil
  end
  return _window_entrance_cfgs[window_name]
end

function Lua3CUtil.get_ui_state_tag_by_window(window_name)
  local cfg = Lua3CUtil.get_entrance_cfg_by_window(window_name)
  if cfg == nil then
    return nil
  end
  local tag_id = cfg.uiStateTag and cfg.uiStateTag.TagId or 0
  if tag_id == 0 then
    return nil
  end
  return tag_id
end

function Lua3CUtil.get_ui_state_tag_by_entrance(entrance_id)
  local cfg_table = entrance_id and LocalDataUtil.get_table(typeof(FunctionEntranceStateCfg))
  local cfg = cfg_table and cfg_table[entrance_id]
  local tag_id = cfg and cfg.uiStateTag and cfg.uiStateTag.TagId or 0
  if tag_id == 0 then
    return nil
  end
  return tag_id
end

function Lua3CUtil.can_enter_function_entrance(entrance_id, fallback_to_default_3c)
  local tag_id = Lua3CUtil.get_ui_state_tag_by_entrance(entrance_id)
  if tag_id == nil then
    return not fallback_to_default_3c or GameplayUtilities_Avatar.UIDefaultValidatePlayerStates()
  end
  if GameplayUtilities_Avatar.UIValidateState(tag_id) then
    return true
  end
  UIUtil.show_tips_by_text_id("Common_Page_Lock_Tip")
  return false
end

function Lua3CUtil.reset_window_entrance_index()
  _window_entrance_cfgs = nil
end

local function _resolve_ui_state_tag(window_name, ui_state_tag)
  if ui_state_tag ~= nil then
    return ui_state_tag
  end
  local cfg_tag = Lua3CUtil.get_ui_state_tag_by_window(window_name)
  if cfg_tag ~= nil then
    return cfg_tag
  end
  return StateTags.Tags.state_trait_additional_type_system_ui_default
end

local function _check_ui_state_args(window_name, ui_state_tag, func_name)
  if type(window_name) ~= "string" or window_name == "" then
    Logger.LogError(string.format("[UIState] %s: window_name 必须是非空字符串, 实际=%s tag=%s\n%s", func_name, tostring(window_name), _get_ui_state_tag_name(ui_state_tag), debug.traceback()))
    return false
  end
  if type(ui_state_tag) ~= "number" or ui_state_tag == 0 then
    Logger.LogError(string.format("[UIState] %s: ui_state_tag 非法, window=%s tag=%s\n%s", func_name, window_name, tostring(ui_state_tag), debug.traceback()))
    return false
  end
  return true
end

function Lua3CUtil.get_ui_state_holder_list(ui_state_tag)
  local list = {}
  
  local function collect(tag_id, holders)
    local traces = _ui_state_enter_traces[tag_id]
    local seqs = _ui_state_enter_seqs[tag_id]
    for window_name, count in pairs(holders) do
      table.insert(list, {
        seq = seqs and seqs[window_name] or 0,
        tag_id = tag_id,
        tag_name = _get_ui_state_tag_name(tag_id),
        window_name = window_name,
        count = count,
        trace = traces and traces[window_name] or nil
      })
    end
  end
  
  if ui_state_tag ~= nil then
    local holders = _ui_state_holders[ui_state_tag]
    if holders then
      collect(ui_state_tag, holders)
    end
  else
    for tag_id, holders in pairs(_ui_state_holders) do
      collect(tag_id, holders)
    end
  end
  table.sort(list, function(a, b)
    if a.seq ~= b.seq then
      return a.seq < b.seq
    end
    return a.window_name < b.window_name
  end)
  return list
end

function Lua3CUtil.dump_ui_state_holders(ui_state_tag)
  local list = Lua3CUtil.get_ui_state_holder_list(ui_state_tag)
  if #list == 0 then
    return "[UIState] 当前没有任何界面持有 UI 状态"
  end
  local lines = {}
  for i, holder in ipairs(list) do
    table.insert(lines, string.format("  %d. %s <- %s x%d", i, holder.tag_name, holder.window_name, holder.count))
    if holder.trace then
      table.insert(lines, "    enter at: " .. holder.trace)
    end
  end
  return "[UIState] 当前持有者(按 enter 先后):\n" .. table.concat(lines, "\n")
end

function Lua3CUtil.enter_ui_state(window_name, ui_state_tag)
  ui_state_tag = _resolve_ui_state_tag(window_name, ui_state_tag)
  if not _check_ui_state_args(window_name, ui_state_tag, "enter_ui_state") then
    return nil
  end
  local holders = _ui_state_holders[ui_state_tag]
  if holders == nil then
    holders = {}
    _ui_state_holders[ui_state_tag] = holders
  end
  local count = (holders[window_name] or 0) + 1
  holders[window_name] = count
  if count == 1 then
    _ui_state_seq_counter = _ui_state_seq_counter + 1
    _ui_state_enter_seqs[ui_state_tag] = _ui_state_enter_seqs[ui_state_tag] or {}
    _ui_state_enter_seqs[ui_state_tag][window_name] = _ui_state_seq_counter
  else
    Logger.LogWarning(string.format("[UIState] %s 对 %s 重复 enter, 当前计数=%d, 请检查是否漏了 exit_ui_state", window_name, _get_ui_state_tag_name(ui_state_tag), count))
  end
  if Lua3CUtil.debug_trace then
    _ui_state_enter_traces[ui_state_tag] = _ui_state_enter_traces[ui_state_tag] or {}
    _ui_state_enter_traces[ui_state_tag][window_name] = debug.traceback()
    Logger.Log(string.format("[UIState] enter %s -> %s (count=%d)", window_name, _get_ui_state_tag_name(ui_state_tag), count))
  end
  GameplayUtilities_Avatar.UIAddState(ui_state_tag)
  return ui_state_tag
end

function Lua3CUtil.exit_ui_state(window_name, ui_state_tag)
  ui_state_tag = _resolve_ui_state_tag(window_name, ui_state_tag)
  if not _check_ui_state_args(window_name, ui_state_tag, "exit_ui_state") then
    return false
  end
  local holders = _ui_state_holders[ui_state_tag]
  local count = holders and holders[window_name] or 0
  if count <= 0 then
    Logger.LogError(string.format("[UIState] %s 对 %s 调了 exit 但没有对应的 enter 记录, 已跳过. 当前持有者: %s\n%s", window_name, _get_ui_state_tag_name(ui_state_tag), Lua3CUtil.dump_ui_state_holders(ui_state_tag), debug.traceback()))
    return false
  end
  count = count - 1
  if count == 0 then
    holders[window_name] = nil
    if next(holders) == nil then
      _ui_state_holders[ui_state_tag] = nil
    end
    if _ui_state_enter_traces[ui_state_tag] then
      _ui_state_enter_traces[ui_state_tag][window_name] = nil
    end
    if _ui_state_enter_seqs[ui_state_tag] then
      _ui_state_enter_seqs[ui_state_tag][window_name] = nil
    end
  else
    holders[window_name] = count
  end
  if Lua3CUtil.debug_trace then
    Logger.Log(string.format("[UIState] exit  %s -> %s (count=%d)", window_name, _get_ui_state_tag_name(ui_state_tag), count))
  end
  GameplayUtilities_Avatar.UIRemoveState(ui_state_tag)
  return true
end

function Lua3CUtil.get_ui_state_hold_count(window_name, ui_state_tag)
  ui_state_tag = _resolve_ui_state_tag(window_name, ui_state_tag)
  local holders = _ui_state_holders[ui_state_tag]
  return holders and holders[window_name] or 0
end

function Lua3CUtil.clear_ui_state_holders()
  _ui_state_holders = {}
  _ui_state_enter_traces = {}
  _ui_state_enter_seqs = {}
end

return Lua3CUtil
