if G == nil then
  require("Common/Class")
end
if pack == nil then
  require("Common/LuaUtil")
end
local SLOT_COUNT = 9
local TOOL_CONFIGS = {
  {
    ConfigId = 20003,
    ItemGuid = 200,
    name = "钓竿",
    BareSlot = false
  },
  {
    ConfigId = 20005,
    ItemGuid = 216,
    name = "捕虫网",
    BareSlot = false
  },
  {
    ConfigId = 20004,
    ItemGuid = 496,
    name = "赶海钳",
    BareSlot = false
  },
  {
    ConfigId = 20006,
    ItemGuid = 504,
    name = "镐斧",
    BareSlot = false
  },
  {
    ConfigId = 20001,
    ItemGuid = 780,
    name = "铲子",
    BareSlot = false
  },
  {
    ConfigId = 0,
    ItemGuid = 0,
    name = nil,
    BareSlot = false
  },
  {
    ConfigId = 0,
    ItemGuid = 0,
    name = nil,
    BareSlot = false
  },
  {
    ConfigId = 0,
    ItemGuid = 0,
    name = nil,
    BareSlot = false
  },
  {
    ConfigId = 0,
    ItemGuid = 0,
    name = "空手",
    BareSlot = true
  }
}
local EQUIP_SLOT = 1

local function install_stubs()
  local record = {
    unequip_calls = {},
    equip_calls = {},
    next_frame_queue = {}
  }
  local ui_panel_cls = G.Class("UIPanel", nil)
  
  function ui_panel_cls:init()
    self.config = {}
  end
  
  function ui_panel_cls:change_state(state)
    self._state = state
  end
  
  function ui_panel_cls:on_create()
  end
  
  function ui_panel_cls:on_enable()
  end
  
  function ui_panel_cls:on_disable()
  end
  
  function ui_panel_cls:exit_anim_call_back()
  end
  
  G.UIPanel = ui_panel_cls
  EUIState = {Show = 4, Hide = 5}
  Config = {enable_ui_state_log = false}
  Logger = {
    Log = function()
    end,
    LogWarning = function()
    end,
    LogError = function(msg)
      error("LogError in test: " .. tostring(msg), 2)
    end
  }
  InputManagerIns = {
    _mouse_manager = {lockSetup = false},
    _mouse_active = false,
    lock_mouse_setup = function(self, lock)
      if lock then
        self._mouse_manager.lockSetup = true
        return
      end
      self._mouse_manager.lockSetup = false
    end,
    mouse_tool_wheel_mode = function()
    end,
    is_key_mouse = function()
      return true
    end,
    is_joystick = function()
      return false
    end,
    lock_3C = function()
    end,
    unlock_3C = function()
    end
  }
  player_module = {
    get_cur_equip_tool_index = function()
      return EQUIP_SLOT
    end,
    get_all_tool = function()
      return TOOL_CONFIGS
    end,
    get_player_guid = function()
      return 10001
    end
  }
  item_module = {
    get_cfg_by_id = function(_, config_id)
      for _, cfg in ipairs(TOOL_CONFIGS) do
        if cfg.ConfigId == config_id then
          return cfg
        end
      end
      return nil
    end
  }
  UIManagerInstance = {
    ui_camera = {
      WorldToViewportPoint = function()
        return {
          x = 0.5,
          y = 0.5,
          z = 0
        }
      end
    }
  }
  CsToolUtil = {
    PlayerManualUnequip = function(guid)
      table.insert(record.unequip_calls, guid)
    end,
    EquipToolByMakeGuid = function(guid, item_guid)
      table.insert(record.equip_calls, item_guid)
    end
  }
  CsQuickFarmingModuleUtil = {
    IsFarmTool = function()
      return false
    end
  }
  red_point_module = {
    red_point_type = {new_tool = 1},
    is_recorded_with_id = function()
      return true
    end,
    record_with_id = function()
    end
  }
  lua_event_module = {
    event_type = {
      before_tool_wheel_bar_put_on_equip = "before_tool_wheel_bar_put_on_equip"
    },
    send_event = function()
    end
  }
  EventCenter = {
    Broadcast = function()
    end
  }
  EventID = {ShowStrength = 1}
  UIUtil = {
    set_text = function()
    end,
    get_text_by_id = function(_, id)
      return tostring(id)
    end,
    set_active = function()
    end
  }
  player_controller = {ctrl_ui = nil}
  MainPanelType = {EntranceButton = 1}
  CsCoroutineManagerUtil = {
    InvokeNextFrame = function(fn)
      table.insert(record.next_frame_queue, fn)
    end
  }
  
  function record.flush_next_frame()
    local pending = record.next_frame_queue
    record.next_frame_queue = {}
    for _, fn in ipairs(pending) do
      fn()
    end
  end
  
  return record
end

local function new_panel(record)
  local panel_cls = require("UI/MainPage/ToolWheelPanel")
  local panel = G.New(panel_cls)
  panel._is_open = true
  panel._is_list = false
  panel.config = panel.config or {input_penetrate = true}
  panel._rect_follow_mouse = {
    localEulerAngles = {
      x = 0,
      y = 0,
      z = 0
    }
  }
  panel._rect_tools_parent = {
    position = {
      x = 0,
      y = 0,
      z = 0
    }
  }
  panel._ui_follow_mouse = {
    SetIsCanUpdate = function()
    end,
    SetCamera = function()
    end
  }
  panel._trans_tool_bar = {}
  panel._trans_tool_list = {}
  panel._txt_equip_name = {}
  panel.holder = {
    get_panel = function()
      return nil
    end,
    set_player_ctrl_cfg = function()
    end,
    refresh_ability_availability = function()
    end
  }
  panel._all_tools_items = {}
  panel._all_tools_list_items = {}
  for i = 1, SLOT_COUNT do
    panel._all_tools_items[i] = {
      index = i,
      data = nil,
      is_lock = false,
      set_selected = function()
      end,
      reset_transition_state = function()
      end,
      cancel_drag = function()
      end
    }
  end
  panel:_refresh_data()
  for i = 1, SLOT_COUNT do
    panel._all_tools_items[i].data = panel._display_tools[i]
  end
  record.panel = panel
  return panel
end

local function unguarded_update_rotate(self)
  local all_count = #self._display_tools
  if all_count <= 0 then
    return
  end
  local rota_z = (-self._rect_follow_mouse.localEulerAngles.z + 360 / all_count / 2) % 360
  local index = math.abs(math.floor(rota_z / (360 / all_count))) + 1
  self:_set_tool_index(index)
end

local function unguarded_enable_mouse_mode(self)
  self._ui_follow_mouse:SetIsCanUpdate(false)
  InputManagerIns:mouse_tool_wheel_mode(self:_get_mouse_position())
  InputManagerIns:lock_mouse_setup(true)
end

local function angle_to_index(z, count)
  local rota_z = (-z + 360 / count / 2) % 360
  return math.abs(math.floor(rota_z / (360 / count))) + 1
end

local function angle_for_slot(index, count)
  return -((index - 1) * (360 / count))
end

local function run_open_sequence(record, panel, update_rotate, residual_index, action)
  panel._is_tab_down = true
  panel._is_show_tool_bar = true
  panel._is_pointer_enter = false
  panel._is_mouse_position_ready = false
  panel._cur_select_index = 0
  panel._rect_follow_mouse.localEulerAngles.z = angle_for_slot(residual_index, SLOT_COUNT)
  update_rotate(panel)
  local selected = panel._cur_select_index
  panel._state = nil
  panel:_handle_tab_up(action)
  if panel._state == EUIState.Hide then
    panel:exit_anim_call_back()
  end
  return selected, panel._is_show_tool_bar
end

local function install_panel_globals()
  OpenStateUtil = {
    GetStateIsOpen = function()
      return true
    end
  }
  OpenStateType = {OpenStateToolRing = 1}
  
  function UIUtil.show_tips_by_text_id()
  end
  
  GameplayUtilities_Avatar = {
    ShouldShowToolWheelUnavailabeTip = function()
      return false
    end
  }
  CsTutorialManagerUtil = {tutorialShowing = false}
  CsTutorialModuleUtil = {lockToolWheelHide = false, toolWheelHideLockTime = 0}
  CsBuriedPointReportManagerUtil = {
    ReportActionFromLuaTable = function()
    end
  }
  BuriedPointReportActionEnum = {error_report = 1, open_tool_wheel_panel = 2}
  input_lock_type = {lock_buttons = 1}
  CsToolSkinModuleUtil = {
    HasAnyNonDefaultSkinUnlocked = function()
      return false
    end
  }
end

local function snapshot_G()
  local copy = {}
  for k, v in pairs(G) do
    copy[k] = v
  end
  return G, copy
end

local function restore_G(original, copy)
  if original == nil then
    _G.G = nil
    return
  end
  for k in pairs(original) do
    if copy[k] == nil then
      original[k] = nil
    end
  end
  for k, v in pairs(copy) do
    original[k] = v
  end
  _G.G = original
end

local SWAPPED_GLOBALS = {
  "EUIState",
  "Config",
  "Logger",
  "InputManagerIns",
  "player_module",
  "item_module",
  "UIManagerInstance",
  "CsToolUtil",
  "CsQuickFarmingModuleUtil",
  "red_point_module",
  "lua_event_module",
  "EventCenter",
  "EventID",
  "UIUtil",
  "player_controller",
  "MainPanelType",
  "CsCoroutineManagerUtil",
  "OpenStateUtil",
  "OpenStateType",
  "GameplayUtilities_Avatar",
  "CsTutorialManagerUtil",
  "CsTutorialModuleUtil",
  "CsBuriedPointReportManagerUtil",
  "BuriedPointReportActionEnum",
  "input_lock_type",
  "CsToolSkinModuleUtil"
}

local function run()
  local results = {}
  local failed = 0
  
  local function ok(name, cond)
    if not cond then
      failed = failed + 1
    end
    results[#results + 1] = (cond and "PASS  " or "FAIL  ") .. name
  end
  
  local saved = {}
  for _, key in ipairs(SWAPPED_GLOBALS) do
    saved[key] = rawget(_G, key)
  end
  local saved_g, saved_g_copy = snapshot_G()
  local test_ok, test_err = pcall(function()
    local record = install_stubs()
    install_panel_globals()
    local panel = new_panel(record)
    local bare_index = SLOT_COUNT
    local sector = 360 / SLOT_COUNT
    local action = {handled = false}
    ok("01 工具环槽位数与数据一致", #panel._display_tools == SLOT_COUNT)
    ok("01 第9槽是空手槽", panel._display_tools[bare_index].BareSlot == true)
    ok("01 每个扇区 40 度", math.abs(sector - 40) < 0.001)
    ok("01 空手槽扇区中心角度反算命中自身", angle_to_index(angle_for_slot(bare_index, SLOT_COUNT), SLOT_COUNT) == bare_index)
    local hit = 0
    for deg = 0, 359 do
      if angle_to_index(deg, SLOT_COUNT) == bare_index then
        hit = hit + 1
      end
    end
    ok("01 残留角度落入空手槽的概率约 11%（偶现）", hit == 40)
    record.unequip_calls = {}
    record.equip_calls = {}
    local old_sel, old_shown = run_open_sequence(record, panel, unguarded_update_rotate, bare_index, action)
    ok("02 修复前：等待期残留角度被误判为空手槽", old_sel == bare_index)
    ok("02 修复前：误选后触发卸装 PlayerManualUnequip", #record.unequip_calls == 1 and #record.equip_calls == 0)
    ok("02 修复前：卸装后工具环关闭", old_shown == false)
    record = install_stubs()
    panel = new_panel(record)
    local new_sel, new_shown = run_open_sequence(record, panel, panel._update_rotate, bare_index, action)
    ok("03 修复后：等待期不选中任何槽位", new_sel == 0)
    ok("03 修复后：不会误卸装", #record.unequip_calls == 0)
    ok("03 修复后：键鼠无选中项时保持工具环", new_shown == true)
    record = install_stubs()
    panel = new_panel(record)
    panel._is_show_tool_bar = true
    panel._is_mouse_position_ready = true
    for index = 1, SLOT_COUNT do
      panel._cur_select_index = 0
      panel._rect_follow_mouse.localEulerAngles.z = angle_for_slot(index, SLOT_COUNT)
      panel:_update_rotate()
      ok(string.format("04 开放选择后第%d槽可正常选中", index), panel._cur_select_index == index)
    end
    record = install_stubs()
    panel = new_panel(record)
    panel._is_tab_down = true
    panel._is_show_tool_bar = true
    panel._is_mouse_position_ready = false
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      panel:_enable_mouse_tool_wheel_mode()
    end)
    panel:exit_anim_call_back()
    ok("05 真实退出回调已把 _is_show_tool_bar 清掉", panel._is_show_tool_bar == false)
    ok("05 真实退出回调已解锁", InputManagerIns._mouse_manager.lockSetup == false)
    record.flush_next_frame()
    ok("05 修复后：延迟回调不重新上锁", InputManagerIns._mouse_manager.lockSetup == false)
    record = install_stubs()
    panel = new_panel(record)
    panel._is_tab_down = true
    panel._is_show_tool_bar = true
    
    function panel._ui_follow_mouse.SetIsCanUpdate()
    end
    
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      unguarded_enable_mouse_mode(panel)
    end)
    panel:exit_anim_call_back()
    record.flush_next_frame()
    ok("05 修复前：延迟回调把鼠标重新锁死（BUG 现象）", InputManagerIns._mouse_manager.lockSetup == true)
    record = install_stubs()
    panel = new_panel(record)
    local can_update = false
    
    function panel._ui_follow_mouse.SetIsCanUpdate(_, v)
      can_update = v
    end
    
    panel._is_tab_down = true
    panel._is_show_tool_bar = true
    panel._is_mouse_position_ready = false
    panel:_enable_mouse_tool_wheel_mode()
    ok("06 开环进入等待期时冻结跟随、上锁", can_update == false and InputManagerIns._mouse_manager.lockSetup == true)
    record.flush_next_frame()
    ok("06 等待期结束后开放选择并恢复跟随", panel._is_mouse_position_ready == true and can_update == true)
    record = install_stubs()
    panel = new_panel(record)
    panel._is_tab_down = true
    panel._is_show_tool_bar = true
    local bare_cls = panel._all_tools_items[bare_index]
    panel:_on_tool_item_click(bare_cls)
    panel:_on_tool_item_click(bare_cls)
    ok("07 同一次点击双回调只卸装一次", #record.unequip_calls == 1)
    record = install_stubs()
    panel = new_panel(record)
    panel._is_tab_down = true
    panel._is_show_tool_bar = true
    panel:_on_tool_item_click(panel._all_tools_items[bare_index])
    ok("07 单回调点击空手槽正常卸装", #record.unequip_calls == 1)
    record = install_stubs()
    panel = new_panel(record)
    panel._is_tab_down = true
    panel._is_show_tool_bar = true
    panel:_on_tool_item_click(panel._all_tools_items[2])
    ok("07 点击工具槽正常装备", #record.equip_calls == 1 and record.equip_calls[1] == TOOL_CONFIGS[2].ItemGuid)
    record = install_stubs()
    panel = new_panel(record)
    panel._is_tab_down = true
    panel._is_show_tool_bar = true
    panel._is_mouse_position_ready = true
    panel:_set_tool_index(bare_index)
    panel:_on_btn_close_click()
    panel:_handle_tab_up(action)
    ok("08 按下关环后松开不再重复卸装", #record.unequip_calls == 1)
    record = install_stubs()
    panel = new_panel(record)
    panel._is_tab_down = true
    panel._is_show_tool_bar = true
    panel._is_mouse_position_ready = true
    panel:_set_tool_index(bare_index)
    panel:_on_tool_item_click(panel._all_tools_items[bare_index])
    panel:_handle_tab_up(action)
    ok("08 点击提交后松开 Tab 不再重复卸装", #record.unequip_calls == 1)
    record = install_stubs()
    panel = new_panel(record)
    panel._is_tab_down = true
    panel._is_show_tool_bar = true
    panel._is_mouse_position_ready = true
    panel:_set_tool_index(bare_index)
    panel:_handle_tab_up(action)
    ok("08 悬浮选中后松开正常卸装", #record.unequip_calls == 1)
  end)
  for _, key in ipairs(SWAPPED_GLOBALS) do
    rawset(_G, key, saved[key])
  end
  restore_G(saved_g, saved_g_copy)
  if not test_ok then
    failed = failed + 1
    results[#results + 1] = "FAIL  用例异常中断: " .. tostring(test_err)
  end
  local summary = string.format("[ToolWheelPanelTest] %d 项，失败 %d 项", #results, failed)
  print(summary .. "\n" .. table.concat(results, "\n"))
  return failed
end

local failed = run()
if CS == nil and 0 < failed then
  os.exit(1)
end
return failed
