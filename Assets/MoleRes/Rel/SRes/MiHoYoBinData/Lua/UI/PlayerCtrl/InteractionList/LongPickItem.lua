local M = G.Class("LongPickItem", G.UIPanel)
local base = G.UIPanel
local long_pick_state = {
  mobile = 0,
  pc_ps_default = 1,
  pc_ps_long_pick = 2
}

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  self:_reset_touch_hold()
end

function M:on_destroy()
  if not is_null(self._btn) and self._btn_click_callback then
    self._btn.onClick:RemoveListener(self._btn_click_callback)
    self._btn_click_callback = nil
  end
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:update(deltaTime)
  if self.is_active then
    self:_update_time_process_mask_ui(deltaTime)
    self:_tick_touch_hold(deltaTime)
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self._btn_click_callback = pack(self, M._on_btn_click)
  self._btn.onClick:AddListener(self._btn_click_callback)
  self.binder:AddPointerChangeCallback(self._btn, pack(self, M._on_pointer_change))
  self:add_lua_listener(lua_event_module.event_type.pick_show_or_hide_tip, function(data)
    if InputManagerIns:is_touch() then
      return
    end
    if is_null(self.game_obj) or is_null(self._progress) or is_null(self._ui_state) then
      return
    end
    if data then
      self._is_show_time_process_mask = true
      self._cur_process_mask_time = -data.delay_time
      self._max_process_mask_time = data.time
      self:_refresh_progress_ui(self._cur_process_mask_time, self._max_process_mask_time)
    else
      self._is_show_time_process_mask = false
      self:default()
    end
  end)
end

function M:refresh(data)
  if InputManagerIns:is_touch() then
    self:mobile()
  else
    self:default()
  end
  self._is_show_time_process_mask = false
  if self._touch_hold_data == nil then
    self:_refresh_progress_ui(0, 0)
  end
end

function M:mobile()
  if is_null(self._ui_state) then
    return
  end
  self._ui_state:SetState(long_pick_state.mobile)
end

function M:default()
  if is_null(self._ui_state) then
    return
  end
  self._ui_state:SetState(long_pick_state.pc_ps_default)
end

function M:progress()
  if is_null(self._ui_state) then
    return
  end
  self._ui_state:SetState(long_pick_state.pc_ps_long_pick)
end

function M:set_last_index()
  self.trans:SetAsLastSibling()
end

function M:_update_time_process_mask_ui(deltaTime)
  if self._is_show_time_process_mask then
    if is_null(self._progress) then
      return
    end
    if self._cur_process_mask_time < self._max_process_mask_time then
      local less_than_0 = self._cur_process_mask_time < 0
      self._cur_process_mask_time = self._cur_process_mask_time + deltaTime
      if less_than_0 and self._cur_process_mask_time >= 0 then
        self:progress()
      end
      self:_refresh_progress_ui(self._cur_process_mask_time, self._max_process_mask_time)
    end
  end
end

function M:_refresh_progress_ui(cur_time, max_time)
  if is_null(self._progress) then
    return
  end
  if cur_time <= 0 or max_time <= 0 then
    self._progress.fillAmount = 0
  else
    self._progress.fillAmount = math.min(cur_time / max_time, 1)
  end
end

function M:_tick_touch_hold(delta_time)
  if self._touch_hold_data == nil then
    return
  end
  if not self._btn.IsPointerPressed or player_controller_module:get_long_pick_data() ~= self._touch_hold_data then
    self:_reset_touch_hold()
    return
  end
  self._touch_hold_time = self._touch_hold_time + delta_time
  local max_time = self._touch_hold_data.press_time
  self:_refresh_progress_ui(self._touch_hold_time, max_time)
  if max_time <= self._touch_hold_time then
    self:_reset_touch_hold()
    self:press()
  end
end

function M:_reset_touch_hold()
  if self._touch_hold_data == nil then
    return
  end
  self._touch_hold_data = nil
  self._touch_hold_time = 0
  self:_refresh_progress_ui(0, 0)
end

function M:_on_pointer_change(is_down)
  if not is_down or not InputManagerIns:is_touch() then
    return
  end
  local data = player_controller_module:get_long_pick_data()
  if data == nil or data.press_time <= 0 then
    return
  end
  self._touch_hold_data = data
  self._touch_hold_time = 0
  self:_refresh_progress_ui(0, data.press_time)
end

function M:_on_btn_click()
  if InputManagerIns:is_touch() then
    return
  end
  self:press()
end

function M:press()
  player_controller_module:press_long_pick()
  AudioManagerIns:play_btn_sfx()
end

return M
