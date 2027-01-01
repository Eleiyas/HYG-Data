if G == nil then
  require("Common/Class")
end
local REWARD = "UI/Item/GetItemCommonDialog"
local OTHER_DIALOG = "UI/ConfirmDialog"
local LEVEL_UP_TIP = "UI/NpcFavour/NpcFavourLevelUpTip/NpcFavourLevelUpTip"
local LOADING_PAGE = "UI/Loading/LoadingPage"

local function new_fake_ui_manager()
  local ui = {
    is_clearing = false,
    fail_open = false,
    windows = {},
    guid_by_class = {},
    opened = {},
    guid_seed = 0,
    on_window_opened = nil
  }
  
  function ui:open(class_name, extra_data)
    if self.fail_open then
      return nil, nil
    end
    if self._deferred_open_queue:try_intercept(class_name, extra_data) then
      return nil, nil
    end
    if self.open_error ~= nil then
      error(self.open_error)
    end
    local guid = self.guid_by_class[class_name]
    if guid == nil then
      self.guid_seed = self.guid_seed + 1
      guid = "guid_" .. self.guid_seed
      self.guid_by_class[class_name] = guid
    end
    self.windows[guid] = {
      class_name = class_name,
      extra_data = extra_data,
      session = true,
      shown = true
    }
    table.insert(self.opened, extra_data and extra_data.tag or class_name)
    local on_window_opened = self.on_window_opened
    if on_window_opened ~= nil then
      self.on_window_opened = nil
      on_window_opened(class_name, extra_data)
    end
    return guid
  end
  
  function ui:hide(guid)
    self.windows[guid].shown = false
  end
  
  function ui:resume(guid)
    self.windows[guid].shown = true
  end
  
  function ui:close(guid)
    local window = self.windows[guid]
    if window == nil then
      return
    end
    window.session = false
    window.shown = false
    if window.extra_data and window.extra_data.after_close_callback then
      window.extra_data.after_close_callback()
    end
  end
  
  function ui:close_class(class_name)
    self:close(self.guid_by_class[class_name])
  end
  
  function ui:get_is_clearing()
    return self.is_clearing
  end
  
  function ui:is_window_busy_by_guid(guid)
    local window = self.windows[guid]
    return window ~= nil and window.session
  end
  
  function ui:is_singleton_window_busy(class_name)
    return self:is_window_busy_by_guid(self.guid_by_class[class_name])
  end
  
  function ui:is_show(class_name)
    local window = self.windows[self.guid_by_class[class_name]]
    if window ~= nil and window.shown then
      return window
    end
    return nil
  end
  
  function ui:showing_tag(class_name)
    local window = self.windows[self.guid_by_class[class_name or REWARD]]
    if window == nil or not window.session then
      return nil
    end
    return window.extra_data and window.extra_data.tag
  end
  
  function ui:last_opened()
    return self.opened[#self.opened]
  end
  
  return ui
end

local function new_fake_idle_manager()
  local idle = {
    presentation_count = 0,
    main_active = true,
    main_idle = true
  }
  
  function idle:has_favour_presentation()
    return self.presentation_count > 0
  end
  
  function idle:get_favour_presentation_count()
    return self.presentation_count
  end
  
  return idle
end

local function reward(tag, extra)
  local data = {
    tag = tag,
    items = {
      {id = 200010, num = 1}
    }
  }
  for k, v in pairs(extra or {}) do
    data[k] = v
  end
  return data
end

local SWAPPED_GLOBALS = {
  "UIManagerInstance",
  "UIIdleDetectManagerIns",
  "Config",
  "Logger",
  "CsPerformanceManagerUtil"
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
  local warnings = {}
  local errors = {}
  local performance_showing = false
  Logger = {
    Log = function()
    end,
    LogWarning = function(msg)
      table.insert(warnings, msg)
    end,
    LogError = function(msg)
      table.insert(errors, msg)
      error("LogError in test: " .. tostring(msg), 2)
    end
  }
  Config = {enable_favour_dialog_defer = true}
  CsPerformanceManagerUtil = {
    IsPerformanceShowing = function()
      return performance_showing
    end
  }
  local queue_cls, processor_cls, ui, idle, processor, queue
  
  local function setup()
    ui = new_fake_ui_manager()
    idle = new_fake_idle_manager()
    UIManagerInstance = ui
    UIIdleDetectManagerIns = idle
    Config.enable_favour_dialog_defer = true
    performance_showing = false
    warnings = {}
    errors = {}
    queue = G.New(queue_cls, ui)
    ui._deferred_open_queue = queue
    
    function ui.get_deferred_open_count()
      return queue:get_count()
    end
    
    processor = setmetatable({
      _favour_dialog_defer_stall_time = 0,
      _favour_dialog_defer_released = false,
      _is_showing_move_out_confirm = false,
      npc_favour_level_up_data = {},
      npc_favour_task_data = {},
      npc_move_out_confirm_data = {}
    }, {__index = processor_cls})
    queue:set_gate(processor:_create_favour_dialog_gate())
  end
  
  local function frame(delta_time)
    queue:update()
    processor:_update_favour_dialog_defer_timeout(delta_time or 0.033)
  end
  
  local function frames(n, delta_time)
    for _ = 1, n do
      frame(delta_time)
    end
  end
  
  local test_ok, test_err = pcall(function()
    queue_cls = require("UIFramework/UIDeferredOpenQueue")
    processor_cls = require("UIIdleDetect/UIIdleTransactionProcessor")
    setup()
    idle.presentation_count = 1
    local g1 = ui:open(REWARD, reward("R1"))
    local g2 = ui:open(REWARD, reward("R2"))
    ok("01 presentation 期间奖励入队", g1 == nil and g2 == nil and queue:get_count() == 2)
    frames(3)
    ok("01 表现未结束不放行", queue:get_count() == 2 and #ui.opened == 0)
    setup()
    idle.presentation_count = 1
    ok("02 白名单外直开", ui:open(OTHER_DIALOG) ~= nil and queue:get_count() == 0)
    ui:close_class(OTHER_DIALOG)
    local awaited_closed = false
    local g_after = ui:open(REWARD, reward("A1", {
      after_close_callback = function()
        awaited_closed = true
      end
    }))
    ok("02 带 after_close_callback 直开", g_after ~= nil and queue:get_count() == 0)
    ui:close(g_after)
    ok("02 直开后关闭回调正常触发", awaited_closed)
    ok("02 带 callback 直开", ui:open(REWARD, reward("A2", {
      callback = function()
      end
    })) ~= nil)
    ui:close_class(REWARD)
    ok("02 extra_data 非 table 不拦", ui:open(REWARD, nil) ~= nil)
    setup()
    idle.presentation_count = 1
    ui:open(REWARD, reward("R1"))
    ui:open(REWARD, reward("R2"))
    ui:open(REWARD, reward("R3"))
    idle.presentation_count = 0
    frame()
    ok("03 结束后放行队首", ui:showing_tag() == "R1" and queue:get_count() == 2)
    frames(5)
    ok("03 上一条未关不放下一条", ui:showing_tag() == "R1" and #ui.opened == 1)
    ui:close_class(REWARD)
    frame()
    ok("03 关闭后下一帧放下一条", ui:showing_tag() == "R2" and queue:get_count() == 1)
    ui:close_class(REWARD)
    frame()
    ok("03 FIFO 顺序", ui:showing_tag() == "R3" and queue:get_count() == 0)
    setup()
    idle.presentation_count = 1
    ui:open(REWARD, reward("R1"))
    idle.presentation_count = 0
    frame()
    local g_new = ui:open(REWARD, reward("R2"))
    ok("04 放行条目展示中新奖励排队", g_new == nil and queue:get_count() == 1 and ui:showing_tag() == "R1")
    setup()
    idle.presentation_count = 1
    ui:open(REWARD, reward("R1"))
    ui:open(REWARD, reward("R2"))
    idle.presentation_count = 0
    frame()
    local r1_guid = ui.guid_by_class[REWARD]
    ui:hide(r1_guid)
    frames(5)
    ok("05 压栈隐藏时不放下一条", ui:showing_tag() == "R1" and queue:get_count() == 1)
    ui:resume(r1_guid)
    ok("05 恢复后内容未被覆盖", ui.windows[r1_guid].extra_data.tag == "R1")
    ui:close(r1_guid)
    frame()
    ok("05 真正关闭后放下一条", ui:showing_tag() == "R2")
    setup()
    idle.presentation_count = 1
    idle.main_active = false
    idle.main_idle = false
    ok("06 全屏界面内奖励入队", ui:open(REWARD, reward("R1")) == nil and queue:get_count() == 1)
    ui:open(LEVEL_UP_TIP)
    ok("06 亲密度弹窗展示中仍拦", ui:open(REWARD, reward("R2")) == nil)
    ui:close_class(LEVEL_UP_TIP)
    queue:clear()
    processor._is_showing_move_out_confirm = true
    ok("06 搬家确认展示中仍拦", ui:open(REWARD, reward("R3")) == nil and queue:get_count() == 1)
    setup()
    Config.enable_favour_dialog_defer = false
    idle.presentation_count = 1
    ok("07 开关关闭直开", ui:open(REWARD, reward("R1")) ~= nil and queue:get_count() == 0)
    setup()
    idle.presentation_count = 1
    ui:open(REWARD, reward("R1"))
    idle.presentation_count = 0
    ui:open(LOADING_PAGE)
    frames(3)
    ok("08 Loading 中不放行", queue:get_count() == 1 and ui:showing_tag() == nil)
    ui:close_class(LOADING_PAGE)
    frame()
    ok("08 Loading 结束后放行", ui:showing_tag() == "R1")
    setup()
    idle.presentation_count = 1
    ui:open(REWARD, reward("R1"))
    ui.is_clearing = true
    ok("09 清 UI 期间不拦截", ui:open(REWARD, reward("R2")) ~= nil)
    queue:clear()
    ok("09 clear 清空队列", queue:get_count() == 0)
    ui.is_clearing = false
    setup()
    idle.presentation_count = 1
    processor.npc_favour_level_up_data = {"lv"}
    processor.npc_favour_task_data = {"task"}
    ui:open(REWARD, reward("R1"))
    frames(19, 1)
    ok("10 未到 20s 不放行", queue:get_count() == 1 and not processor._favour_dialog_defer_released)
    frame(1)
    ok("10 到 20s 后标记放行", processor._favour_dialog_defer_released and #warnings == 1)
    ok("10 超时日志带 presentation 与暂缓数量", warnings[1] ~= nil and warnings[1]:find("presentation=1 deferred=1", 1, true) ~= nil)
    frame()
    ok("10 下一帧放出暂缓弹窗", ui:showing_tag() == "R1" and queue:get_count() == 0)
    ok("10 亲密度数据与计数保留", #processor.npc_favour_level_up_data == 1 and #processor.npc_favour_task_data == 1 and idle.presentation_count == 1)
    ui:close_class(REWARD)
    ok("10 放行期间新奖励直开", ui:open(REWARD, reward("R2")) ~= nil)
    ui:close_class(REWARD)
    idle.presentation_count = 0
    frame()
    ok("10 表现结束后复位放行标记", not processor._favour_dialog_defer_released)
    idle.presentation_count = 1
    ok("10 新一轮表现重新拦截", ui:open(REWARD, reward("R3")) == nil)
    
    local function stall_after(prepare)
      setup()
      idle.presentation_count = 1
      ui:open(REWARD, reward("R1"))
      prepare()
      frames(30, 1)
      return processor._favour_dialog_defer_stall_time
    end
    
    ok("11 亲密度弹窗展示中不计时", stall_after(function()
      ui:open(LEVEL_UP_TIP)
    end) == 0)
    ok("11 搬家确认中不计时", stall_after(function()
      processor._is_showing_move_out_confirm = true
    end) == 0)
    ok("11 主界面非空闲不计时", stall_after(function()
      idle.main_idle = false
    end) == 0)
    ok("11 Loading 中不计时", stall_after(function()
      ui:open(LOADING_PAGE)
    end) == 0)
    ok("11 演出中不计时", stall_after(function()
      performance_showing = true
    end) == 0)
    ok("11 队列为空不计时", stall_after(function()
      queue:clear()
    end) == 0)
    setup()
    idle.presentation_count = 1
    ui:open(REWARD, reward("R1"))
    ui:open(REWARD, reward("R2"))
    idle.presentation_count = 0
    ui.fail_open = true
    frame()
    ok("12 open 失败丢弃队首", queue:get_count() == 1 and #warnings == 1)
    ui.fail_open = false
    frame()
    ok("12 下一帧继续放下一条", ui:showing_tag() == "R2")
    setup()
    idle.presentation_count = 1
    ui:open(REWARD, reward("R1"))
    ui:open(REWARD, reward("R2"))
    idle.presentation_count = 0
    ui.open_error = "boom"
    local frame_ok = pcall(frame)
    ui.open_error = nil
    ok("13 异常不穿透帧更新", frame_ok)
    ok("13 异常条目丢弃并上报", queue:get_count() == 1 and #errors == 1)
    idle.presentation_count = 1
    ok("13 同帧拦截即恢复", ui:open(REWARD, reward("R3")) == nil and queue:get_count() == 2)
    idle.presentation_count = 0
    frame()
    ok("13 后续条目照常放行", ui:showing_tag() == "R2")
    setup()
    idle.presentation_count = 1
    ui:open(REWARD, reward("R1"))
    queue:set_gate(nil)
    frame()
    ok("14 移除 gate 后放行", ui:showing_tag() == "R1" and queue:get_count() == 0)
    ui:close_class(REWARD)
    ok("14 移除 gate 后不再拦截", ui:open(REWARD, reward("R2")) ~= nil)
    setup()
    local blocking = true
    
    local function accept()
      return true
    end
    
    queue:set_gate({
      filters = {
        [REWARD] = accept,
        [OTHER_DIALOG] = accept
      },
      is_blocking = function()
        return blocking
      end
    })
    ui:open(REWARD, reward("R1"))
    ui:open(OTHER_DIALOG, reward("D1"))
    blocking = false
    frame()
    ok("15 先放行第一类", ui:showing_tag(REWARD) == "R1" and queue:get_count() == 1)
    ui:hide(ui.guid_by_class[REWARD])
    frames(3)
    ok("15 跨类：隐藏时不放下一条", ui:showing_tag(OTHER_DIALOG) == nil and queue:get_count() == 1)
    ui:close_class(REWARD)
    frame()
    ok("15 跨类：关闭后放下一条", ui:showing_tag(OTHER_DIALOG) == "D1")
    setup()
    idle.presentation_count = 1
    ui:open(REWARD, reward("R1"))
    idle.presentation_count = 0
    local nested_guid = "unset"
    
    function ui.on_window_opened()
      nested_guid = ui:open(REWARD, reward("NESTED"))
    end
    
    frame()
    ok("16 嵌套 open 入队", nested_guid == nil and queue:get_count() == 1)
    ok("16 放行窗口未被覆盖", ui:showing_tag() == "R1")
    ui:close_class(REWARD)
    frame()
    ok("16 嵌套条目按序放出", ui:showing_tag() == "NESTED" and queue:get_count() == 0)
    setup()
    idle.presentation_count = 1
    local same_data = reward("R1")
    ui:open(REWARD, same_data)
    idle.presentation_count = 0
    local reopen_guid = "unset"
    
    function ui.on_window_opened()
      reopen_guid = ui:open(REWARD, same_data)
    end
    
    frame()
    ok("17 豁免只生效一次", reopen_guid == nil and queue:get_count() == 1)
    setup()
    idle.presentation_count = 1
    local stale_data = reward("R1")
    ui:open(REWARD, stale_data)
    idle.presentation_count = 0
    ui.fail_open = true
    frame()
    ui.fail_open = false
    idle.presentation_count = 1
    ok("18 豁免不残留到后续 open", ui:open(REWARD, stale_data) == nil and queue:get_count() == 1)
  end)
  for _, key in ipairs(SWAPPED_GLOBALS) do
    rawset(_G, key, saved[key])
  end
  if not test_ok then
    failed = failed + 1
    results[#results + 1] = "FAIL  用例异常中断: " .. tostring(test_err)
  end
  local summary = string.format("[UIDeferredOpenQueueTest] %d 项，失败 %d 项", #results, failed)
  print(summary .. "\n" .. table.concat(results, "\n"))
  return failed
end

local failed = run()
if CS == nil and 0 < failed then
  os.exit(1)
end
return failed
