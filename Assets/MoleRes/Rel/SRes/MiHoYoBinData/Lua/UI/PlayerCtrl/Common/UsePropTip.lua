local M = G.Class("UsePropTip", G.PlayerControlInputElementBase)
local base = G.PlayerControlInputElementBase
local refresh_amount_interval = 0.2
local default_combo_time = 2
local default_cd_time = 3
local default_use_prop_icon = "UISprite/Load/LayerIcon/Icon_HUD_Hand.png"

function M:init()
  base.init(self)
  self.refresh_count_timer = 0
  self:_init_combo_and_cd()
end

function M:on_create()
  base.on_create(self)
  self._item_max_use_times_cache = {}
  self:_add_ui_listener()
  self:_on_hide_combo_effect()
end

function M:on_enable()
  base.on_enable(self)
  if not is_null(self._trans_combo_effect) then
    UIUtil.set_active(self._trans_combo_effect, false)
  end
  if not is_null(self.game_obj) then
    self:inner_refresh()
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaCutPlayerEquipTool, function()
    self:refresh()
    self:_reset_combo_and_cd()
  end)
  self:add_evt_listener(EventID.LuaSetActionBtnState, function()
    self:refresh()
  end)
  self:add_evt_listener(EventID.OnHoldingHandModuleDataUpdate, function()
    self:refresh()
  end)
  self:add_evt_listener(EventID.OnVisitorInfoChange, function()
    self:refresh()
  end)
  self:add_evt_listener(EventID.LuaShowUsePropComboEffect, function(combo_context)
    self:_on_show_combo_effect(combo_context)
  end)
  self:add_evt_listener(EventID.LuaHideUsePropComboEffect, function()
    self:_on_hide_combo_effect()
  end)
  self:add_evt_listener(EventID.LuaShowUsePropComboSuccess, function()
    self:_on_combo_success()
  end)
  self:add_evt_listener(EventID.LuaShowUsePropCd, function(cd_time)
    self:_start_cd(cd_time)
  end)
  self:add_evt_listener(EventID.LuaHideUsePropCd, function()
    self:_stop_cd()
  end)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:update(deltaTime)
  if self.is_active then
    local now_ms = self:_now_ms()
    if self._is_combo_pending and now_ms >= self._combo_show_ms then
      self:_activate_combo_effect(now_ms)
    end
    if self._is_combo_effect_showing and not self._is_combo_success_playing then
      self:_ensure_combo_effect_active()
      self._combo_remain_time = math.max((self._combo_end_ms - now_ms) * 0.001, 0)
      if self._combo_remain_time <= 0 then
        self:_on_hide_combo_effect()
      else
        self:_refresh_combo_progress()
      end
    end
    if self._is_in_cd then
      self._cd_remain_time = math.max((self._cd_end_ms - now_ms) * 0.001, 0)
      if 0 >= self._cd_remain_time then
        self:_stop_cd()
      else
        self:_refresh_cd_text()
        self:_refresh_cd_progress()
      end
    end
    if self._is_show_time_process_mask then
      if is_null(self._progress) then
        self._is_show_time_process_mask = false
        return
      end
      if self._cur_process_mask_time < self._max_process_mask_time then
        self._cur_process_mask_time = self._cur_process_mask_time + deltaTime
        if 0 < self._cur_process_mask_time then
          self._progress.fillAmount = self._cur_process_mask_time / self._max_process_mask_time
        end
      end
    end
    if self.active_amount then
      self.refresh_count_timer = self.refresh_count_timer + deltaTime
      if self.refresh_count_timer > refresh_amount_interval then
        self.refresh_count_timer = 0
        if self._is_destructible_handheld then
          self:_refresh_destructible_count()
        else
          self:_refresh_count()
        end
      end
    end
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:add_lua_listener(lua_event_module.event_type.long_press_prop_show_or_hide_tip, function(data)
    if is_null(self._progress) then
      return
    end
    if data then
      self._is_show_time_process_mask = true
      self._progress.fillAmount = 0
      self._cur_process_mask_time = 0
      self._max_process_mask_time = data.time
    else
      self._is_show_time_process_mask = false
      self._progress.fillAmount = 0
      self._cur_process_mask_time = 0
    end
  end)
end

function M:inner_refresh()
  local show_long_press_item = player_controller_module:get_long_press_prop_data() ~= nil and not player_controller_module:need_exit_holding_hand()
  self.need_check_lock = true
  UIUtil.set_active(self._obj_lock, false)
  if self._progress_bg_obj then
    UIUtil.set_active(self._progress_bg_obj, show_long_press_item)
  end
  if show_long_press_item then
    if self._obj_amount then
      UIUtil.set_active(self._obj_amount, false)
    end
    if self._icon then
      UIUtil.set_active(self._icon, false)
    end
    self:show()
    if player_controller_module:is_long_press_lock() then
      UIUtil.set_active(self._obj_lock, true)
    end
    return
  end
  self.handed_item_id = 0
  self.handed_item_make_guid = 0
  if EntityUtil.is_valid(EntityUtil.get_player_entity_guid()) then
    self.handed_item_id = EntityUtil.get_avatar_hand_tool_id(EntityUtil.get_player_entity_guid())
    self.handed_item_make_guid = EntityUtil.get_avatar_hand_tool_make_guid(EntityUtil.get_player_entity_guid())
  end
  self.tool_icon_sprite = nil
  local player_guid = EntityUtil.get_player_entity_guid()
  if player_guid and CsGameplayUtilitiesReactionUtil.IsEntityInHandHoldingGame(player_guid) then
    self.tool_icon_sprite = player_controller_module:get_exit_holding_hand_icon()
    if string.is_valid(self.tool_icon_sprite) then
      self.need_check_lock = false
    end
  end
  if self.is_fishing then
    self.tool_icon_sprite = player_controller_module:get_float_in_water_icon()
  end
  if string.is_valid(self.tool_icon_sprite) == false then
    self.tool_icon_sprite = player_controller_module:get_coffee_cup_icon()
    if string.is_valid(self.tool_icon_sprite) then
      self.need_check_lock = false
    end
  end
  local primary_key_data = player_controller_module:get_primary_key_data()
  if string.is_valid(self.tool_icon_sprite) == false and primary_key_data ~= nil then
    self.tool_icon_sprite = player_controller_module:get_shake_icon()
    if string.is_valid(self.tool_icon_sprite) then
      self.need_check_lock = false
      if primary_key_data.is_locked then
        UIUtil.set_active(self._obj_lock, true)
      end
    end
  end
  local has_handed_item = self.handed_item_id and self.handed_item_id ~= 0
  if string.is_valid(self.tool_icon_sprite) == false and has_handed_item then
    self.tool_icon_sprite = PlayerControlConfig.GetHandHeldIcon(self.handed_item_id)
    if string.is_valid(self.tool_icon_sprite) and not item_module:is_seed_bag(self.handed_item_id) and string.find(self.tool_icon_sprite, "Icon_KeyInput_Seed_Test") then
      self.tool_icon_sprite = nil
    end
  end
  if string.is_valid(self.tool_icon_sprite) == false then
    self:set_icon(has_handed_item and default_use_prop_icon or player_controller_module:get_no_hand_hold_icon())
  else
    self:set_icon(self.tool_icon_sprite)
  end
  if self.need_check_lock and has_handed_item and CsGameplayUtilitiesPermissionUtil.ShouldShowLockOperationOfItem(PlayerOpType.EquipItem, self.handed_item_id) then
    UIUtil.set_active(self._obj_lock, true)
  end
  if string.is_valid(self.tool_icon_sprite) or has_handed_item or player_controller_module:get_long_press_prop_data() ~= nil then
    self:show()
  else
    self:hide()
  end
  self.active_amount = false
  self._is_destructible_handheld = false
  if self._obj_amount then
    local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), self.handed_item_id)
    if 0 < self:_get_destructible_count() then
      self.active_amount = true
      self._is_destructible_handheld = true
      self.last_count = 0
      self:_refresh_destructible_count()
    elseif item_cfg ~= nil and self:_get_handed_stack_count() > 1 then
      local count = self:_refresh_count()
      self.active_amount = 0 < count
      self.last_destructible_count = 0
      self.last_destructible_max_count = 0
    end
    UIUtil.set_active(self._obj_amount, self.active_amount)
  end
end

function M:_refresh_destructible_count()
  local remain = self:_get_destructible_count()
  local max_times = self:_get_max_use_times(self.handed_item_id)
  if remain <= 0 or max_times <= 0 then
    return
  end
  if self.last_destructible_count ~= remain or self.last_destructible_max_count ~= max_times then
    self.last_destructible_count = remain
    self.last_destructible_max_count = max_times
    UIUtil.set_text(self._txt_amount, tostring(remain) .. "/" .. tostring(max_times))
  end
end

function M:_get_handed_stack_count()
  if self.handed_item_make_guid == 0 then
    return 0
  end
  local stack = back_bag_module:get_stack_by_item_guid(self.handed_item_make_guid)
  if is_null(stack) then
    return 0
  end
  return stack.Count
end

function M:_refresh_count()
  local count = self:_get_handed_stack_count()
  if self.last_count ~= count then
    self.last_count = count
    if 99 < count then
      UIUtil.set_text(self._txt_amount, "99+")
    else
      UIUtil.set_text(self._txt_amount, tostring(count))
    end
  end
  return count
end

function M:_get_destructible_count()
  local player_guid = EntityUtil.get_player_entity_guid()
  if not player_guid or player_guid == 0 then
    return -1
  end
  local make_guid = EntityUtil.get_avatar_hand_tool_make_guid(player_guid)
  if make_guid <= 0 then
    return -1
  end
  return CsUIUtil.GetItemRemainUseTimesByMakeGuid(make_guid)
end

function M:_get_max_use_times(item_id)
  if item_id == nil or item_id == 0 then
    return 0
  end
  if self._item_max_use_times_cache[item_id] then
    return self._item_max_use_times_cache[item_id]
  end
  local id_cfg = ExcelDataUtil.get_value(typeof(BIdCfg), item_id)
  if is_null(id_cfg) or not string.is_valid(id_cfg.holdstyle) then
    self._item_max_use_times_cache[item_id] = 0
    return 0
  end
  local holdable_tag_cfgs = ExcelDataUtil.get_table(typeof(BHoldableTagLookUpCfg))
  local holdstyle = id_cfg.holdstyle
  for _, cfg in pairs(holdable_tag_cfgs) do
    if cfg.holdstyle == holdstyle then
      self._item_max_use_times_cache[item_id] = cfg.usetimes
      return cfg.usetimes
    end
  end
  self._item_max_use_times_cache[item_id] = 0
  return 0
end

function M:show()
  if is_null(self.game_obj) then
    return
  end
  UIUtil.set_active(self.game_obj, true)
end

function M:hide()
  if is_null(self.game_obj) then
    return
  end
  UIUtil.set_active(self.game_obj, false)
end

function M:disable()
  if is_null(self.game_obj) then
    return
  end
  UIUtil.set_active(self.game_obj, false)
end

function M:_init_combo_and_cd()
  self._is_combo_effect_showing = false
  self._is_combo_pending = false
  self._is_combo_success_playing = false
  self._combo_remain_time = 0
  self._combo_total_time = 0
  self._combo_show_ms = 0
  self._combo_end_ms = 0
  self._is_in_cd = false
  self._cd_remain_time = 0
  self._total_cd_time = 0
  self._cd_start_ms = 0
  self._cd_end_ms = 0
end

function M:_reset_combo_and_cd()
  if self._is_combo_effect_showing then
    self:_on_hide_combo_effect()
  end
  if self._is_in_cd then
    self:_stop_cd()
  end
end

function M:_on_show_combo_effect(combo_context)
  local duration = combo_context and combo_context.duration >= 0 and combo_context.duration or default_combo_time
  local delay = combo_context and 0 <= combo_context.delay and combo_context.delay or 0
  local now_ms = self:_now_ms()
  self._combo_show_ms = now_ms + math.floor(delay * 1000)
  self._combo_end_ms = self._combo_show_ms + math.floor(duration * 1000)
  self._combo_remain_time = duration
  self._combo_total_time = duration
  self._is_combo_effect_showing = false
  self._is_combo_pending = false
  self._is_combo_success_playing = false
  if not is_null(self._trans_combo_effect) then
    UIUtil.set_active(self._trans_combo_effect, false)
  end
  self:_hide_combo_progress()
  if 0 < delay then
    self._is_combo_pending = true
    return
  end
  self:_activate_combo_effect()
end

function M:_activate_combo_effect()
  self._is_combo_pending = false
  if self._is_in_cd then
    self._is_combo_effect_showing = false
    return
  end
  self._is_combo_effect_showing = true
  self._is_combo_success_playing = false
  if not is_null(self._trans_combo_effect) then
    UIUtil.set_active(self._trans_combo_effect, true)
  end
  self:_play_combo_anim("loop")
  if not is_null(self._progress_long_press) then
    self._progress_long_press.clockwise = false
    UIUtil.set_active(self._progress_long_press, true)
  end
  self:_refresh_combo_progress()
end

function M:_ensure_combo_effect_active()
  if is_null(self._trans_combo_effect) then
    return
  end
  UIUtil.set_active(self._trans_combo_effect, true)
end

function M:_on_combo_success()
  if not self._is_combo_effect_showing or self._is_combo_success_playing then
    return
  end
  self._is_combo_success_playing = true
  self:_hide_combo_progress()
  self:_play_combo_anim("click", function()
    self:_on_hide_combo_effect()
  end)
end

function M:_play_combo_anim(trigger, on_complete)
  if is_null(self._animator_combo_effect) then
    if on_complete then
      on_complete()
    end
    return
  end
  self._animator_combo_effect:SetTriggerWithCallback(trigger, on_complete)
end

function M:_on_hide_combo_effect()
  self._is_combo_effect_showing = false
  self._is_combo_pending = false
  self._is_combo_success_playing = false
  self._combo_remain_time = 0
  self._combo_total_time = 0
  self._combo_show_ms = 0
  self._combo_end_ms = 0
  if not is_null(self._trans_combo_effect) then
    UIUtil.set_active(self._trans_combo_effect, false)
  end
  self:_hide_combo_progress()
end

function M:_refresh_combo_progress()
  if is_null(self._progress_long_press) then
    return
  end
  local ratio = 0
  if 0 < self._combo_total_time then
    ratio = self._combo_remain_time / self._combo_total_time
    if ratio < 0 then
      ratio = 0
    end
    if 1 < ratio then
      ratio = 1
    end
  end
  self._progress_long_press:SetProgress(ratio)
end

function M:_hide_combo_progress()
  if is_null(self._progress_long_press) then
    return
  end
  self._progress_long_press.clockwise = true
  self._progress_long_press:SetProgress(0)
  UIUtil.set_active(self._progress_long_press, false)
end

function M:_start_cd(cd_time)
  self._is_in_cd = true
  self._total_cd_time = cd_time and 0 < cd_time and cd_time or default_cd_time
  self._cd_remain_time = self._total_cd_time
  self._cd_start_ms = self:_now_ms()
  self._cd_end_ms = self._cd_start_ms + math.floor(self._total_cd_time * 1000)
  if self._is_combo_effect_showing then
    self._is_combo_effect_showing = false
    if not is_null(self._trans_combo_effect) then
      UIUtil.set_active(self._trans_combo_effect, false)
    end
    self:_hide_combo_progress()
  end
  if not is_null(self._trans_cd) then
    UIUtil.set_active(self._trans_cd, true)
  end
  if not InputManagerIns:is_touch() and not is_null(self._icon_cd) and string.is_valid(self.tool_icon_sprite) then
    UIUtil.set_image(self._icon_cd, self.tool_icon_sprite, self:get_load_proxy())
  end
  self:_refresh_cd_text()
  self:_refresh_cd_progress()
end

function M:_stop_cd()
  self._is_in_cd = false
  self._cd_remain_time = 0
  self._total_cd_time = 0
  self._cd_start_ms = 0
  self._cd_end_ms = 0
  if not is_null(self._trans_cd) then
    UIUtil.set_active(self._trans_cd, false)
  end
  local now_ms = self:_now_ms()
  if now_ms >= self._combo_end_ms then
    self._combo_remain_time = 0
    self._combo_show_ms = 0
    self._combo_end_ms = 0
    self._is_combo_pending = false
  elseif now_ms < self._combo_show_ms then
    self._is_combo_pending = true
  else
    self._combo_remain_time = (self._combo_end_ms - now_ms) * 0.001
    self:_activate_combo_effect(now_ms)
  end
end

function M:_refresh_cd_text()
  if self._txt_cd == nil then
    return
  end
  local display_sec = math.ceil(math.max(self._cd_remain_time, 0))
  UIUtil.set_text(self._txt_cd, tostring(display_sec))
end

function M:_refresh_cd_progress()
  if self._icon_cd == nil then
    return
  end
  if self._total_cd_time <= 0 then
    self._icon_cd.fillAmount = 0
    return
  end
  local ratio = self._cd_remain_time / self._total_cd_time
  if ratio < 0 then
    ratio = 0
  end
  if 1 < ratio then
    ratio = 1
  end
  self._icon_cd.fillAmount = ratio
end

function M:_now_ms()
  return TimeUtil.ServerUtcTimeMilliseconds
end

return M
