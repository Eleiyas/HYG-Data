local M = G.Class("UIIdleDetectManager")
local processor_cls = "UIIdleDetect/UIIdleTransactionProcessor"
local wait_main_page_idle_frame = 5
local wait_main_page_stable_open_time = 0.4

function M:__ctor()
  self._events = nil
  self:_add_event()
  self._processor = require(processor_cls)
  self._processor:init()
  self.main_idle = false
  self._cur_wait_main_page_idle_frame = 0
  self.main_active = false
  self._cur_wait_main_page_active_frame = 0
  self.main_exist = false
  self._cur_wait_main_page_exist_frame = 0
  self._main_exist_duration = 0
  self.main_stable_open = false
  self.bubble_scene_active = false
  self.public_chat_active = false
  self._favour_presentations = {}
  self._favour_presentation_count = 0
  self._favour_idle_retry_scheduled = false
  self._destroyed = false
end

function M:destroy()
  self._destroyed = true
  self:_remove_event()
  self._processor:destroy()
  self._favour_presentations = {}
  self._favour_presentation_count = 0
  self._favour_idle_retry_scheduled = false
end

function M:_add_event()
  self:_remove_event()
  self._events = {}
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function M:_remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function M:update(deltaTime)
  self._processor:tick(deltaTime)
  local current_is_exist, current_is_idle, current_is_active, current_is_quick_plant_page_show = UIManagerInstance:get_main_page_state()
  if current_is_idle and not self.main_idle and CsPerformanceManagerUtil ~= nil and CsPerformanceManagerUtil.IsPerformanceShowing() then
    current_is_idle = false
  end
  if current_is_exist then
    self._main_exist_duration = self._main_exist_duration + deltaTime
  else
    self._main_exist_duration = 0
  end
  local current_is_stable_open = current_is_exist and self._main_exist_duration >= wait_main_page_stable_open_time
  if self.main_stable_open ~= current_is_stable_open then
    self:_set_main_stable_open(current_is_stable_open)
  end
  if current_is_exist then
    if not self.main_exist then
      self._cur_wait_main_page_exist_frame = self._cur_wait_main_page_exist_frame + 1
      if self._cur_wait_main_page_exist_frame >= wait_main_page_idle_frame then
        self:_set_main_exist(true, current_is_quick_plant_page_show)
      end
    end
  else
    if self.main_exist then
      self:_set_main_exist(false, current_is_quick_plant_page_show)
    end
    self._cur_wait_main_page_exist_frame = 0
  end
  if current_is_idle then
    if not self.main_idle then
      self._cur_wait_main_page_idle_frame = self._cur_wait_main_page_idle_frame + 1
      if self._cur_wait_main_page_idle_frame >= wait_main_page_idle_frame then
        self:_set_main_idle(true)
        self._processor:on_main_page_become_idle()
      end
    end
  else
    if self.main_idle then
      self:_set_main_idle(false)
      self._processor:on_main_page_become_non_idle()
    end
    self._cur_wait_main_page_idle_frame = 0
  end
  if current_is_active then
    if not self.main_active then
      self._cur_wait_main_page_active_frame = self._cur_wait_main_page_active_frame + 1
      if self._cur_wait_main_page_active_frame >= wait_main_page_idle_frame then
        self:_set_main_active(true)
        self._processor:on_main_page_become_active()
      end
    end
  else
    if self.main_active then
      self:_set_main_active(false)
      self._processor:on_main_page_become_non_active()
    end
    self._cur_wait_main_page_active_frame = 0
  end
  if scene_ui_manager and scene_ui_manager:is_scene_active(scene_ui_manager.SceneType.BubbleHint) then
    self.bubble_scene_active = true
    self._processor:on_bubble_scene_become_active()
  else
    self.bubble_scene_active = false
  end
  if scene_ui_manager and scene_ui_manager:is_scene_active(scene_ui_manager.SceneType.PublicChat) then
    self.public_chat_active = true
    self._processor:on_overhead_hint_show_state_change()
  else
    self.public_chat_active = false
  end
end

function M:clear_on_back_home()
end

function M:_set_main_idle(is_idle)
  self.main_idle = is_idle
end

function M:_set_main_active(is_active)
  self.main_active = is_active
end

function M:_set_main_exist(is_exist, current_is_quick_plant_page_show)
  self.main_exist = is_exist
  EventCenter.Broadcast(EventID.UpdateMainPageState, is_exist)
  if not current_is_quick_plant_page_show and is_exist then
    CsTutorialManagerUtil.TriggerTutorialTrackingPoint(TutorialTrackingPoint.CommonSystem_RealMainPage)
  end
end

function M:_set_main_stable_open(is_stable_open)
  self.main_stable_open = is_stable_open
  lua_event_module:send_event(lua_event_module.event_type.main_page_stable_open_change, is_stable_open)
end

function M:force_show_favour_level_up_tip()
  if self._processor then
    self._processor:force_show_favour_level_up_tip()
  end
end

function M:try_show_app_unlock_tip()
  if self._processor then
    return self._processor:try_show_app_unlock_tip()
  end
  return false
end

function M:has_app_unlock_data()
  if self._processor then
    return self._processor:has_app_unlock_data()
  end
  return false
end

function M:is_main_active()
  return self.main_idle
end

function M:has_moonlet_data()
  if self._processor then
    return self._processor:has_moonlet_data()
  end
  return false
end

function M:try_show_moonlet()
  if self._processor then
    return self._processor:try_show_moonlet()
  end
  return false
end

function M:begin_favour_presentation(data)
  if data == nil or self._favour_presentations[data] then
    return false
  end
  self._favour_presentations[data] = true
  self._favour_presentation_count = self._favour_presentation_count + 1
  return true
end

function M:finish_favour_presentation(data)
  if data == nil or not self._favour_presentations[data] then
    return false
  end
  self._favour_presentations[data] = nil
  self._favour_presentation_count = math.max(0, self._favour_presentation_count - 1)
  if not self._favour_idle_retry_scheduled then
    self._favour_idle_retry_scheduled = true
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if self._destroyed then
        return
      end
      self._favour_idle_retry_scheduled = false
      self:try_process_idle_transactions()
    end)
  end
  return true
end

function M:has_favour_presentation()
  return self._favour_presentation_count > 0
end

function M:get_favour_presentation_count()
  return self._favour_presentation_count
end

function M:enqueue_after_loading_transaction(key, execute)
  if self._processor then
    self._processor:enqueue_after_loading_transaction(key, execute)
  end
end

function M:enqueue_after_daily_process_transaction(key, callback)
  if self._processor then
    self._processor:enqueue_after_daily_process_transaction(key, callback)
  end
end

function M:try_process_idle_transactions()
  if self._processor then
    self._processor:try_process_transaction_on_idle()
  end
end

return M
