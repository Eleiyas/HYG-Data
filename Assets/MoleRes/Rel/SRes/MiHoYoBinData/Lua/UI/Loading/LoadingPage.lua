local M = G.Class("LoadingPage", G.UIWindow)
local base = G.UIWindow
local normal_cls = "UI/Loading/NormalLoadingPanel"
local star_explore_cls = "UI/Loading/StarExploreLoadingPanel"
local mode = {
  scene = common_ui_module.loading_mode.scene,
  simple = common_ui_module.loading_mode.simple,
  star_explore = common_ui_module.loading_mode.star_explore,
  none = common_ui_module.loading_mode.none
}
local progress_mode = {
  external = common_ui_module.loading_progress_mode.external,
  auto = common_ui_module.loading_progress_mode.auto
}
local close_policy = {
  external = common_ui_module.loading_close_policy.external,
  auto = common_ui_module.loading_close_policy.auto,
  fast_forward_then_close = common_ui_module.loading_close_policy.fast_forward_then_close
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Loading/LoadingNewPage"
  self.config.type = EUIType.Tip
  self.config.destroy_when_clear_ui = false
  self.config.handle_input = true
  self.config.input_stack_level = EUIInputStackLevel.middle
  self.config.input_lock_type = input_lock_type.lock_all
  self._cur_percent = 0
  self._target_percent = 0
  self._is_has_close = false
  self._wait_panel_exit = false
  self._cur_loading_panel = nil
  self._is_black_screen_mode = false
  self._mode = mode.scene
  self._progress_mode = progress_mode.external
  self._close_policy = close_policy.external
  self._auto_duration = 0
  self._auto_elapsed_time = 0
  self._is_force_closing = false
  self._force_close_duration = 0.1
  self._force_close_elapsed = 0
  self._force_close_start_progress = 0
  self._open_callback = nil
  self._close_callback = nil
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_active(self._layer_black, false)
  self.normal_loading_panel = self:add_panel(normal_cls, self._normal_loading)
  self.star_explore_loading_panel = self:add_panel(star_explore_cls, self._star_explore_loading_panel)
  self.star_explore_loading_panel:set_active(false)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.onLoadingProgressUpdate, function(msg)
    self:_set_percent(msg.percent, msg.desc)
  end)
end

function M:on_enable()
  base.on_enable(self)
  EventCenter.Broadcast(EventID.OnLoadingSceneEnabled, nil)
  EventCenter.Broadcast(EventID.LuaSetLoadingState, true)
  self:_init_data()
  self._cur_loading_panel = self:_get_loading_panel()
  if is_null(self._cur_loading_panel) then
    self:_set_loading_tip_state(false)
    return
  end
  UIUtil.set_active(self._layer_black, self._is_black_screen_mode and self._mode ~= mode.none)
  self:_refresh_panel_visible_state()
  self:_refresh()
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
  UIManagerInstance:set_init_bg_mask(false)
end

function M:on_panel_exit(panel)
  if not self._wait_panel_exit then
    return
  end
  if self._cur_loading_panel == panel then
    self._wait_panel_exit = false
    CS.miHoYo.HYG.ReObserveProfiler.Mark("LoadingPage_ExitAnimDone")
    self:_close_loading()
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._is_force_closing then
    self:_update_force_close(deltaTime)
  elseif self._progress_mode == progress_mode.auto then
    self:_update_auto_progress(deltaTime)
  elseif self._cur_percent < self._target_percent then
    self:_update_percent()
  end
end

function M:_get_loading_panel()
  if self._mode == mode.star_explore then
    return self.star_explore_loading_panel
  end
  return self.normal_loading_panel
end

function M:_set_panel_visible(panel, active)
  if panel == nil or is_null(panel) then
    return
  end
  if panel.is_active == active then
    return
  end
  panel:set_active(active)
end

function M:_refresh_panel_visible_state()
  self:_set_panel_visible(self.normal_loading_panel, self.normal_loading_panel == self._cur_loading_panel and not self._is_black_screen_mode)
  self:_set_panel_visible(self.star_explore_loading_panel, self.star_explore_loading_panel == self._cur_loading_panel and not self._is_black_screen_mode)
end

function M:_init_data()
  self._cur_percent = 0
  self._target_percent = 0
  self._auto_elapsed_time = 0
  self._is_force_closing = false
  self._force_close_elapsed = 0
  self._force_close_start_progress = 0
  self._is_has_close = false
  self._wait_panel_exit = false
  self:_apply_extra_data(self._extra_data)
end

function M:_refresh()
  if is_null(self._cur_loading_panel) then
    self:_set_loading_tip_state(false)
    return
  end
  self._cur_loading_panel:set_extra_data(self._extra_data)
  self._cur_loading_panel:init_data()
  self._cur_loading_panel:refresh()
  if self._cur_loading_panel.set_progressbar_active then
    self._cur_loading_panel:set_progressbar_active(not self._is_black_screen_mode)
  end
  if self._mode == mode.simple then
    self:_set_black_background()
  end
  self:_refresh_tips()
  self:_invoke_open_callback()
end

function M:_set_percent(percent, desc)
  if self._progress_mode ~= progress_mode.external then
    return
  end
  self._target_percent = percent
end

function M:_update_percent()
  if self._cur_loading_panel == nil then
    return
  end
  if self._target_percent > self._cur_percent then
    if self._cur_loading_panel.should_snap_progress and self._cur_loading_panel:should_snap_progress({
      extra_data = self._extra_data,
      target_percent = self._target_percent,
      cur_percent = self._cur_percent
    }) then
      self._cur_percent = self._target_percent
    elseif self._mode == mode.scene and CS.miHoYo.GameManager.EnableSeamlessMainLandLoading then
      self._cur_percent = self._target_percent
    else
      local interval = self._target_percent - self._cur_percent
      local targetFrameInterval = math.ceil(interval / 0.05)
      self._cur_percent = self._cur_percent + math.min(interval, math.max(0.01, interval / targetFrameInterval))
    end
  end
  self._cur_loading_panel:update_percent(self._cur_percent)
end

function M:_update_auto_progress(deltaTime)
  if self._cur_loading_panel == nil then
    return
  end
  if self._auto_duration == nil or self._auto_duration <= 0 then
    return
  end
  self._auto_elapsed_time = self._auto_elapsed_time + deltaTime
  self._cur_percent = math.min(self._auto_elapsed_time / self._auto_duration, 1.0)
  self._target_percent = self._cur_percent
  self._cur_loading_panel:update_percent(self._cur_percent)
  if self._cur_percent >= 1.0 and self._close_policy == close_policy.auto then
    self:_quit_loading()
  end
end

function M:_update_force_close(deltaTime)
  if self._cur_loading_panel == nil then
    self._is_force_closing = false
    return
  end
  self._force_close_elapsed = self._force_close_elapsed + deltaTime
  local t = math.min(self._force_close_elapsed / self._force_close_duration, 1.0)
  self._cur_percent = self._force_close_start_progress + (1.0 - self._force_close_start_progress) * t
  self._target_percent = self._cur_percent
  self._cur_loading_panel:update_percent(self._cur_percent)
  if 1.0 <= t then
    self._is_force_closing = false
    self:_quit_loading()
  end
end

function M:_quit_loading()
  if not self._is_has_close then
    if self._close_policy == close_policy.fast_forward_then_close and self._cur_percent < 1 then
      if not self._is_force_closing then
        self._is_force_closing = true
        self._force_close_elapsed = 0
        self._force_close_start_progress = self._cur_percent
      end
      return
    end
    self._is_has_close = true
    if self._mode == mode.scene and self._cur_loading_panel and self._cur_loading_panel.play_exit_anim and not self._is_black_screen_mode then
      self._wait_panel_exit = true
      self._cur_loading_panel:play_exit_anim()
    else
      self:_close_loading()
    end
  end
end

function M:_close_loading()
  if self._cur_loading_panel and self._cur_loading_panel.set_progressbar_active then
    self._cur_loading_panel:set_progressbar_active(false)
  end
  if self._close_callback ~= nil then
    self._close_callback()
    self._close_callback = nil
  end
  UIManagerInstance:close(self.guid)
  EventCenter.Broadcast(EventID.LuaSetLoadingState, false)
  if self._mode ~= mode.star_explore or self._close_policy ~= close_policy.auto then
    lua_event_module:send_event(lua_event_module.event_type.on_loading_finish)
  end
  CS.miHoYo.HYG.ReObserveProfiler.Mark("LoadingPage_Closed")
end

function M:_restart_loading(data)
  if is_null(data) then
    self:_set_loading_tip_state(false)
    return
  end
  self:set_extra_data(data)
  self:_init_data()
  self._cur_loading_panel = self:_get_loading_panel()
  if is_null(self._cur_loading_panel) then
    self:_set_loading_tip_state(false)
    return
  end
  UIUtil.set_active(self._layer_black, self._is_black_screen_mode and self._mode ~= mode.none)
  self:_refresh_panel_visible_state()
  self._cur_loading_panel:restart_loading(data)
  if self._cur_loading_panel.set_progressbar_active then
    self._cur_loading_panel:set_progressbar_active(not self._is_black_screen_mode)
  end
  if self._mode == mode.simple then
    self:_set_black_background()
  end
  self:_refresh_tips()
  self:_invoke_open_callback()
  EventCenter.Broadcast(EventID.OnLoadingSceneEnabled, nil)
  EventCenter.Broadcast(EventID.LuaSetLoadingState, true)
end

function M:on_clear_ui_on_relogin()
  if self._mode ~= mode.none then
    return
  end
  UIUtil.set_active(self._layer_black, true)
end

function M:_apply_extra_data(data)
  data = data or {}
  self._mode = data.mode and data.mode > 0 and data.mode or self:_infer_mode(data)
  self._progress_mode = data.progressMode and 0 < data.progressMode and data.progressMode or self:_infer_progress_mode(data)
  self._close_policy = data.closePolicy and 0 < data.closePolicy and data.closePolicy or self:_infer_close_policy(data)
  self._auto_duration = data.duration or 0
  self._is_black_screen_mode = data.useBlackScreen == true
  self._open_callback = data.open_callback or data.onEnterPage
  self._close_callback = data.close_callback or data.onClose
end

function M:_infer_mode(data)
  if data.isStarExploreLoading or data.style == "star_explore" then
    return mode.star_explore
  end
  if data.open_callback ~= nil then
    return mode.simple
  end
  return mode.scene
end

function M:_infer_progress_mode(data)
  if self._mode == mode.simple then
    return progress_mode.auto
  end
  if self._mode == mode.star_explore and data.duration and data.duration > 0 then
    return progress_mode.auto
  end
  return progress_mode.external
end

function M:_infer_close_policy(data)
  if self._mode == mode.simple then
    return close_policy.fast_forward_then_close
  end
  if self._mode == mode.star_explore and data.duration and data.duration > 0 then
    return close_policy.auto
  end
  return close_policy.external
end

function M:_invoke_open_callback()
  if self._open_callback ~= nil then
    self._open_callback()
    self._open_callback = nil
  end
end

function M:_set_black_background()
  if self._cur_loading_panel and self._cur_loading_panel._bg then
    UIUtil.set_image_color(self._cur_loading_panel._bg, "#11121EFF")
  end
end

function M:_refresh_tips()
  if is_null(self._text_tip_title) and is_null(self._text_tip_desc) then
    self:_set_loading_tip_state(false)
    return
  end
  if self._mode ~= mode.scene or self._is_black_screen_mode then
    self:_set_loading_tip_state(false)
    return
  end
  local data = self._extra_data or {}
  local tip = loading_tips_module:pick_tip(data.prevWorldID, data.worldID)
  if tip == nil then
    self:_set_loading_tip_state(false)
    return
  end
  self:_set_loading_tip_state(true)
  local has_title = string.is_valid(tip.title)
  UIUtil.set_active(self._text_tip_title, has_title)
  if has_title and not is_null(self._text_tip_title) then
    UIUtil.set_text(self._text_tip_title, tip.title)
  end
  if not is_null(self._text_tip_desc) then
    UIUtil.set_text_with_dynamic_sprite(self._text_tip_desc, tip.content)
  end
end

function M:_set_loading_tip_state(active)
  UIUtil.set_active(self._loading_tip, active)
end

return M
