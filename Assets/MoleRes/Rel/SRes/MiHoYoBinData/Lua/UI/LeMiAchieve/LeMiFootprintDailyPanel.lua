local M = G.Class("LeMiFootprintDailyPanel", G.UIPanel)
local base = G.UIPanel
local SLOT_COUNT = 5
local RING_LERP_DURATION = 0.5

local function ring_lerp_ease(t)
  return 1 - (1 - t) * (1 - t) * (1 - t)
end

local MAX_LERP_ROUNDS = 3

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LeMiAchieve/LeMiFootprintDailyPanel"
  self._category_list = nil
end

function M:on_create()
  base.on_create(self)
  self._category_list = self:_build_category_list()
  self:_create_daily_items()
  self._slider1 = self:add_panel("UI/LeMiAchieve/LeMiFootprintDailySlider", self._obj_slider1.gameObject)
  self._slider2 = self:add_panel("UI/LeMiAchieve/LeMiFootprintDailySlider", self._obj_slider2.gameObject)
  UIUtil.set_active(self._obj_slider2, false)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:_try_request_health_step_count_authorization()
  self._cur_progress = 0
  self._ring_lerp = nil
  self._slider1_locked = false
  self._wait_slider_start_event = false
  self:_refresh_view(true)
  UIUtil.set_active(self._trans_node_tips, false)
  if self._has_bubble then
    self._hide_bubble_cd = 1
  end
  self._animator_reward:SetTrigger("normal")
  self:_play_animator_trigger("normal")
  self:_play_spine("idle", true)
end

function M:_try_request_health_step_count_authorization()
  if not ApplicationUtil.IsMobilePlatform() then
    return
  end
  if not CsLeMiAchievementModuleUtil.IsHealthStepCountPlayerCfgEnabled() then
    return
  end
  local red_point_type = red_point_module.red_point_type.lemi_footprint_health_step_authorization_requested
  if red_point_module:is_recorded(red_point_type) then
    return
  end
  red_point_module:record(red_point_type)
  le_mi_achievement_module:request_health_step_count_authorization()
end

function M:on_disable()
  base.on_disable(self)
  self._hide_bubble_cd = nil
  self._ring_lerp = nil
  self._slider1_locked = false
  self._wait_slider_start_event = false
  self._wait_reward_change_event = false
  self._wait_reward_enable_event = false
end

function M:update(dt)
  base.update(self, dt)
  if self._hide_bubble_cd then
    self._hide_bubble_cd = self._hide_bubble_cd - dt
    if self._hide_bubble_cd <= 0 then
      self._hide_bubble_cd = nil
      self._has_bubble = false
      self:_play_animator_trigger("get")
      self:_play_spine("get", false)
      self._wait_slider_start_event = true
      le_mi_achievement_module:send_read_foot_step_type_req()
    end
  end
  if self._ring_lerp then
    self._ring_lerp.elapsed = self._ring_lerp.elapsed + dt
    local t = math.min(self._ring_lerp.elapsed / self._ring_lerp.duration, 1)
    local total_progress = self._ring_lerp.from_total + (self._ring_lerp.to_total - self._ring_lerp.from_total) * ring_lerp_ease(t)
    local completed = math.floor(total_progress)
    local p = total_progress - completed
    if completed > self._ring_lerp.start_completed and not self._two_layer_mode then
      self:_apply_two_layer_state(true)
    end
    self._cur_progress = p
    self:_apply_ring(completed, p)
    if 1 <= t then
      self:_finish_ring_lerp()
    end
  end
end

function M:_finish_ring_lerp()
  local ring_lerp = self._ring_lerp
  self._ring_lerp = nil
  if ring_lerp then
    self._cur_progress = ring_lerp.target_progress
    local has_reward = le_mi_achievement_module:get_foot_step_red_point_state()
    local need_two_layer = has_reward and self._cur_progress > 0
    self:_apply_two_layer_state(need_two_layer)
    if has_reward and not need_two_layer then
      if self._slider1 then
        self._slider1:set_progress(1)
      end
      self._slider1_locked = true
      self:_set_ring_num(ring_lerp.target_completed)
    else
      self:_apply_ring(ring_lerp.target_completed, self._cur_progress)
    end
    self:_refresh_red_point()
    self:_refresh_reward()
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.claim_foot_step_reward_rsp, pack(self, M._on_refresh_reward))
  self:add_lua_listener(lua_event_module.event_type.foot_step_data_notify, pack(self, M._refresh_aqibao_state))
  self:add_lua_listener(lua_event_module.event_type.foot_step_archpor_node_notify, pack(self, M._refresh_aqibao_state))
  self:add_evt_listener(EventID.AnimationEventTrigger, pack(self, M._on_animation_event))
  self:add_evt_listener(EventID.Setting.OnHealthStepCountChanged, pack(self, M._refresh_health_step_count))
  self:add_evt_listener(EventID.Setting.OnHealthStepCountEnabledChanged, pack(self, M._refresh_health_step_count))
end

function M:_on_animation_event(event_name)
  if event_name == "footprint_slider_start" and self._wait_slider_start_event then
    self._wait_slider_start_event = false
    self:_start_ring_lerp()
    for i = 1, SLOT_COUNT do
      local item = self._daily_items[i]
      if item then
        item:set_bubble_active(false)
      end
    end
  elseif event_name == "achieveend_change" and self._wait_reward_change_event then
    self._wait_reward_change_event = false
    self:_refresh_red_point()
    self:_refresh_reward()
  elseif event_name == "achieveend_change2" and self._wait_reward_enable_event then
    self._wait_reward_enable_event = false
    self._btn_reward.interactable = le_mi_achievement_module:get_foot_step_red_point_state()
  end
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_reward, pack(self, M._on_btn_reward_click))
  self:bind_callback(self._btn_empty, pack(self, M._on_btn_empty_click))
  self:bind_callback(self._btn_aqibao_state, pack(self, M._on_btn_aqibao_state_click))
end

function M:_on_btn_aqibao_state_click()
  UIManagerInstance:open("UI/LeMiAchieve/LeMiFootprintCountDialog", {category = 6})
end

function M:_on_btn_reward_click()
  if self._ring_lerp or self._has_bubble or self._wait_slider_start_event or self._wait_reward_change_event or self._wait_reward_enable_event then
    return
  end
  if not le_mi_achievement_module:get_foot_step_red_point_state() then
    return
  end
  le_mi_achievement_module:send_claim_foot_step_reward_req()
end

function M:_on_btn_empty_click()
  if self._ring_lerp or self._has_bubble or self._wait_slider_start_event then
    return
  end
  self:_refresh_empty_tips()
  UIUtil.set_active(self._trans_node_tips, true)
  self:_play_animator_trigger("none")
  self:_play_spine("none", false)
end

function M:_pick_recommend_behavior()
  if not self._category_list then
    return nil
  end
  for i = 1, SLOT_COUNT do
    local behaviorid = self._category_list[i]
    if behaviorid then
      local type_data = le_mi_achievement_module:get_foot_step_type_distance(behaviorid)
      if not type_data or not type_data.IsSlow then
        return behaviorid
      end
    end
  end
  return self._category_list[1]
end

function M:_refresh_empty_tips()
  local behaviorid = self:_pick_recommend_behavior()
  if not behaviorid then
    return
  end
  local cfg = ExcelDataUtil.get_value(typeof(BBehaviorInfoCfg), behaviorid)
  if not cfg then
    return
  end
  UIUtil.set_image(self._img_empty_icon, cfg.icon, self:get_load_proxy())
  UIUtil.set_text_by_id(self._text_empty_desc, "LeMiFootprintDailyPanel_text_desc_8", UIUtil.get_text_by_id(cfg.titletext))
end

function M:on_daily_item_click(behaviorid)
  if behaviorid == nil then
    return
  end
  UIManagerInstance:open("UI/LeMiAchieve/LeMiFootprintCountDialog", {category = behaviorid})
end

function M:_refresh_view(exclude_unread)
  self:_refresh_ring(exclude_unread)
  self:_refresh_daily_items()
  self:_refresh_red_point()
  self:_refresh_reward()
  self:_refresh_health_step_count()
end

function M:_refresh_health_step_count()
  local enabled = le_mi_achievement_module:is_health_step_count_enabled()
  UIUtil.set_active(self._text_foot_num, enabled)
  if enabled then
    UIUtil.set_text(self._text_foot_num, UIUtil.get_text_by_id("LemiFootPrint_HealthStep") .. TextMapFormatUtil.FormatInteger(le_mi_achievement_module:get_current_step_count()))
  end
end

function M:_on_refresh_reward(ret_code)
  if ret_code ~= 0 then
    return
  end
  self:_refresh_ring(false, true)
  self._wait_reward_change_event = true
  self._btn_reward.interactable = false
  self._animator_reward:SetTrigger("change")
end

function M:_calc_ring_progress(exclude_unread)
  local total = le_mi_achievement_module:get_total_distance()
  if exclude_unread then
    local unread = le_mi_achievement_module:get_total_unread_distance()
    total = total > unread and total - unread or 0
  end
  local ring_dist = le_mi_achievement_module:get_foot_step_ring_dist()
  local completed = 0 < ring_dist and math.floor(total / ring_dist) or 0
  local progress = 0 < ring_dist and total % ring_dist / ring_dist or 0
  return completed, progress, ring_dist
end

function M:_refresh_ring(exclude_unread, force_reset)
  local completed, progress = self:_calc_ring_progress(exclude_unread)
  if force_reset then
    self._cur_progress = progress
  else
    self._cur_progress = math.max(self._cur_progress or 0, progress)
  end
  local claimed = le_mi_achievement_module:get_claimed_rounds()
  local has_reward = completed > claimed
  local need_two_layer = has_reward and 0 < (self._cur_progress or 0)
  self:_apply_two_layer_state(need_two_layer)
  if has_reward and not need_two_layer then
    if self._slider1 then
      self._slider1:set_progress(1)
    end
    self._slider1_locked = true
    self:_set_ring_num(completed)
  else
    self:_apply_ring(completed, self._cur_progress)
  end
  self._last_completed = completed
end

function M:_set_ring_num(completed)
  UIUtil.set_text_by_id(self._text_ring_num, "LemiFootprintDailyCircleTimes", TextMapFormatUtil.FormatInteger(completed))
end

function M:_apply_ring(ring_num, progress)
  self:_set_ring_num(ring_num)
  if self._two_layer_mode then
    if self._slider2 then
      self._slider2:set_progress(progress)
    end
  else
    if self._slider1 then
      self._slider1:set_progress(progress)
    end
    self._slider1_locked = 1 <= progress
  end
end

function M:_apply_two_layer_state(has_reward)
  self._two_layer_mode = has_reward
  if has_reward then
    if self._slider1 then
      self._slider1:set_progress(1)
      self._slider1:hide_all_text()
    end
    self._slider1_locked = true
    UIUtil.set_active(self._obj_slider2, true)
  else
    UIUtil.set_active(self._obj_slider2, false)
  end
end

function M:_refresh_daily_items()
  self._has_bubble = false
  for i = 1, SLOT_COUNT do
    local item = self._daily_items[i]
    if item then
      local behaviorid = self._category_list and self._category_list[i]
      local type_data = behaviorid and le_mi_achievement_module:get_foot_step_type_distance(behaviorid)
      local distance = behaviorid and le_mi_achievement_module:get_unread_distance(behaviorid) or 0
      item:refresh(behaviorid, i, type_data and type_data.IsSlow or false, distance)
      self._has_bubble = self._has_bubble or 0 < distance
    end
  end
  self:_refresh_aqibao_state()
end

function M:_refresh_aqibao_state()
  local foot_step_data = le_mi_achievement_module:get_foot_step_data()
  local archpor_data = foot_step_data and foot_step_data.ArchporNodeData
  local is_resting = archpor_data and archpor_data.DailyItemLimit > 0 and archpor_data.DailyItemCount >= archpor_data.DailyItemLimit
  self._state_aqibao:SetState(is_resting and 1 or 0)
end

function M:_refresh_red_point()
  if self._has_bubble or self._wait_slider_start_event or self._ring_lerp then
    self._red_point:ShowRedPoint(RedPointType.None)
    return
  end
  local has_reward = le_mi_achievement_module:get_foot_step_red_point_state()
  self._red_point:ShowRedPoint(has_reward and RedPointType.GiftRP or RedPointType.None)
end

function M:_refresh_reward()
  local rewards = le_mi_achievement_module:get_foot_step_ring_reward_list()
  local reward = rewards[1]
  if reward then
    UIUtil.set_text(self._text_reward_num, reward.num)
    item_module:set_item_big_icon(self._img_reward, reward.configid, nil, self:get_load_proxy())
  end
  local reward_2 = rewards[2]
  UIUtil.set_active(self._img_reward_2, reward_2 ~= nil)
  if reward_2 then
    UIUtil.set_text(self._text_reward_num_2, reward_2.num)
    item_module:set_item_big_icon(self._img_reward_2, reward_2.configid, nil, self:get_load_proxy())
  end
  local has_reward = le_mi_achievement_module:get_foot_step_red_point_state()
  if self._btn_reward then
    local is_animating = self._has_bubble or self._wait_slider_start_event or self._ring_lerp
    local can_interact = has_reward and not is_animating
    if can_interact and not self._btn_reward.interactable and not self._wait_reward_enable_event then
      self._wait_reward_enable_event = true
      self._animator_reward:SetTrigger("change2")
    end
    self._btn_reward.interactable = can_interact and not self._wait_reward_enable_event
  end
end

function M:_start_ring_lerp()
  local new_completed, new_progress = self:_calc_ring_progress(false)
  local old_completed = self._last_completed or 0
  local old_progress = self._cur_progress or 0
  local old_total_f = old_completed + old_progress
  local new_total_f = new_completed + new_progress
  if old_total_f >= new_total_f then
    self._cur_progress = old_progress
    self:_apply_ring(old_completed, old_progress)
    return
  end
  if not self._two_layer_mode and self._slider1_locked then
    self:_apply_two_layer_state(true)
  end
  local full_rounds = math.floor(new_total_f) - math.floor(old_total_f)
  local has_tail = 0 < new_progress
  local total_segs = full_rounds + (has_tail and 1 or 0)
  if total_segs > MAX_LERP_ROUNDS then
    total_segs = MAX_LERP_ROUNDS
  end
  local first_seg_completed = new_completed - (has_tail and total_segs - 1 or total_segs)
  self._ring_lerp = {
    from_total = first_seg_completed + old_progress,
    to_total = new_total_f,
    start_completed = first_seg_completed,
    target_completed = new_completed,
    target_progress = new_progress,
    duration = RING_LERP_DURATION * total_segs,
    elapsed = 0
  }
  self._last_completed = new_completed
end

function M:_build_category_list()
  return le_mi_achievement_module:get_behavior_category_list()
end

function M:_create_daily_items()
  local trans_list = {
    self._trans_state_01,
    self._trans_state_02,
    self._trans_state_03,
    self._trans_state_04,
    self._trans_state_05
  }
  self._daily_items = {}
  for i = 1, SLOT_COUNT do
    self._daily_items[i] = self:add_panel("UI/LeMiAchieve/LeMiFootprintDailyItem", trans_list[i])
  end
end

function M:_play_animator_trigger(trigger_name)
  if is_null(self._animator) or not trigger_name then
    return
  end
  self._animator:SetTrigger(trigger_name)
end

function M:_play_spine(anim_name, loop)
  if is_null(self._spine) or not anim_name then
    return
  end
  if loop == true then
    CsUIUtil.PlaySkeletonGraphicAnimation(self._spine, anim_name, true)
  else
    CsUIUtil.PlaySkeletonGraphicAnimationOnceThenLoop(self._spine, anim_name, "idle")
  end
end

return M
