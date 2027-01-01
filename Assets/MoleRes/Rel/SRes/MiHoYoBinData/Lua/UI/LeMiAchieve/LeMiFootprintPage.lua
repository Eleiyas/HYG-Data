local M = G.Class("LeMiFootprintPage", G.UIWindow)
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LeMiAchieve/LeMiFootprintPage"
  self.config.type = EUIType.Page
  self._is_close = false
end

function M:on_create()
  if self._is_created then
    return
  end
  self._is_created = true
  self._show_daily_panel = false
  base.on_create(self)
  local extra_data = self:get_extra_data()
  local is_daily = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFootStep) and extra_data ~= nil and extra_data.is_daily_tab == true
  self:_load_tab_panel(is_daily)
  self:_add_ui_listener()
  self._lemi_mask_panel = self:add_panel("UI/LeMiAchieve/LeMiMaskInfo", self._lemi_mask_panel_trans)
  self._coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item, {
    coin_id = back_bag_module.coin_type.lishu,
    auto_update = false
  })
  self._luca_coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item_luka, {
    coin_id = planet_tree_module:get_upgrade_cost_item_id(),
    auto_update = false
  })
  self:set_ui_culling(self.rect_trans, 2)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  local is_foot_step_open = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFootStep)
  UIUtil.set_active(self._tog_daily, is_foot_step_open)
  UIUtil.set_active(self._trans_tog_parent, is_foot_step_open)
  UIUtil.set_active(self._trans_title, not is_foot_step_open)
  local extra_data = self:get_extra_data()
  local is_daily = is_foot_step_open and extra_data ~= nil and extra_data.is_daily_tab == true
  if extra_data then
    extra_data.is_daily_tab = nil
    if extra_data.achieve_id then
      self._pending_achieve_id = extra_data.achieve_id
      extra_data.achieve_id = nil
    end
  end
  self:_select_tab(is_daily)
  self:_refresh_red_point()
  self:_refresh_luca_coin()
  lua_event_module:send_event(lua_event_module.event_type.lemi_footprint_page_show)
end

function M:_load_tab_panel(is_daily)
  local function on_loaded()
    self._is_tab_loading = false
    
    self._tog_achievement.interactable = true
    self._tog_daily.interactable = true
  end
  
  if is_daily and not self._daily_panel then
    self._is_tab_loading = true
    self._daily_panel = self:add_panel_async("UI/LeMiAchieve/LeMiFootprintDailyPanel", nil, self._trans_sub_panel, on_loaded)
  elseif not is_daily and not self._achieve_panel then
    self._is_tab_loading = true
    self._achieve_panel = self:add_panel_async("UI/LeMiAchieve/LeMiFootprintAchievePanel", nil, self._trans_sub_panel, on_loaded)
  end
end

function M:_select_tab(is_daily)
  self._tog_daily:SetIsOnWithoutNotify(is_daily)
  self._tog_achievement:SetIsOnWithoutNotify(not is_daily)
  self._show_daily_panel = is_daily
  self:_load_tab_panel(is_daily)
  if self._achieve_panel and self._pending_achieve_id then
    self._achieve_panel:set_init_achieve(self._pending_achieve_id)
    self._pending_achieve_id = nil
  end
  self._tog_achievement.interactable = not self._is_tab_loading
  self._tog_daily.interactable = not self._is_tab_loading
  if self._achieve_panel then
    self._achieve_panel:change_state(is_daily and EUIState.Hide or EUIState.Show)
  end
  if self._daily_panel then
    self._daily_panel:change_state(is_daily and EUIState.Show or EUIState.Hide)
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  self:_record_luca_tips()
  base.on_close(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnPlanetTreeDataChanged, function()
    self:_refresh_luca_tips()
  end)
  self:add_lua_listener(lua_event_module.event_type.finish_achieve_rsp, function(ret_code)
    if ret_code == 0 then
      self:_refresh_red_point()
      self:change_coin_num(0.5)
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.claim_foot_step_reward_rsp, function(ret_code)
    if ret_code == 0 then
      self:_refresh_red_point()
      self:change_coin_num(0.5)
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  self:bind_input_and_btn(ActionType.Act.OpenFootprint, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._tog_achievement, pack(self, M._on_tog_achievement_click))
  self:bind_callback(self._tog_daily, pack(self, M._on_tog_daily_click))
end

function M:_on_btn_close_click()
  if self:is_play_anim() then
    return
  end
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
  EventCenter.Broadcast(EventID.Performance.OnLuoMiClose, 0)
end

function M:_on_tog_achievement_click(is_on)
  if not is_on or self._is_tab_loading or not self._show_daily_panel then
    return
  end
  self:_select_tab(false)
  self:_refresh_luca_coin()
end

function M:_on_tog_daily_click(is_on)
  if not is_on or self._is_tab_loading or self._show_daily_panel then
    return
  end
  self:_select_tab(true)
  self:_refresh_luca_coin()
end

function M:_refresh_red_point()
  self._achieve_red_point:ShowRedPoint(le_mi_achievement_module:get_achievement_red_point_state() and RedPointType.GiftRP or RedPointType.None)
  self._daily_red_point:ShowRedPoint(le_mi_achievement_module:get_foot_step_red_point_state() and RedPointType.GiftRP or RedPointType.None)
end

function M:start_throw_star(is_task)
  UIUtil.set_active(self._sequence_anim, true)
  self._sequence_anim:Play(function()
    self:change_coin_num(0.5)
    self:end_throw_star()
    AudioManagerIns:post_event(WType.event.Play_ui_fb_lemiachieve_reward_luomi_add, nil, nil, nil, nil)
  end)
end

function M:end_throw_star()
  self._sequence_anim:Stop()
  UIUtil.set_active(self._sequence_anim, false)
end

function M:change_coin_num(anim_time)
  self._coin_view:animated_refresh(anim_time)
  self:_refresh_luca_coin(anim_time)
end

function M:_refresh_luca_coin(anim_time)
  local show_luca = not self._show_daily_panel and le_mi_achievement_module:is_show_luca_reward(1)
  self._luca_coin_view:set_active(show_luca)
  self:_refresh_luca_tips()
  if show_luca then
    self._luca_coin_view:animated_refresh(anim_time)
  end
end

function M:_refresh_luca_tips()
  if planet_tree_module:get_all_node_data() == nil then
    planet_tree_module:init_node_data()
  end
  local level = CsPlanetTreeModuleUtil.GetPlanetTreeLevel()
  local next_level = level + 1
  local node_data = planet_tree_module:get_node_data(next_level)
  local can_upgrade = node_data ~= nil and planet_tree_module:can_unlock_with_task(next_level) and planet_tree_module:check_task_item(node_data)
  local is_recorded = red_point_module:is_recorded_with_id(red_point_module.red_point_type.lemi_footprint_planet_tree_upgrade_tip_shown, level)
  local show_tips = self._luca_coin_view.is_active and can_upgrade and not is_recorded
  UIUtil.set_active(self._trans_luca_tips, show_tips)
  if show_tips then
    self._luca_tip_level = level
  end
end

function M:_record_luca_tips()
  if not self._luca_tip_level then
    return
  end
  red_point_module:record_with_id(red_point_module.red_point_type.lemi_footprint_planet_tree_upgrade_tip_shown, self._luca_tip_level)
  self._luca_tip_level = nil
end

return M
