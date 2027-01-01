jelly_collision_module = jelly_collision_module or {}
jelly_collision_module.jelly_magic_drink_tip_type = {NoCollision = 1, TargetCollisionLimit = 2}
jelly_collision_module.jelly_item_id = {jelly = 90043, tassel = 90089}
jelly_collision_module.default_item_id = jelly_collision_module.jelly_item_id.jelly
jelly_collision_module.prefab_path = "UI/MainPage/HUDInfo/HUDStarStreetTrickTip"
jelly_collision_module.jelly_item_ui_cfg = {
  [jelly_collision_module.jelly_item_id.jelly] = {
    state = 1,
    text_id = {
      start = "MagicDrink_Jelly_Start",
      end_ = "MagicDrink_Jelly_End",
      no_collision = "MagicDrink_Jelly_Warn",
      target_limit = "MagicDrink_Jelly_Warn2"
    }
  },
  [jelly_collision_module.jelly_item_id.tassel] = {
    state = 0,
    text_id = {
      start = "MagicDrink_Tassel_Start",
      end_ = "MagicDrink_Tassel_End",
      no_collision = "MagicDrink_Tassel_Warn",
      target_limit = "MagicDrink_Jelly_Warn2"
    }
  }
}

function jelly_collision_module:set_cur_item_id(item_id)
  if item_id == nil or self.jelly_item_ui_cfg[item_id] == nil then
    item_id = self.default_item_id
  end
  self._cur_item_id = item_id
end

function jelly_collision_module:get_cur_item_id()
  return self._cur_item_id or self.default_item_id
end

function jelly_collision_module:get_cur_item_ui_cfg()
  return self.jelly_item_ui_cfg[self:get_cur_item_id()] or self.jelly_item_ui_cfg[self.default_item_id]
end

function jelly_collision_module:get_cur_state()
  return self:get_cur_item_ui_cfg().state
end

function jelly_collision_module:get_cur_text_id(key)
  return self:get_cur_item_ui_cfg().text_id[key]
end

local tip_type_to_text_key = {
  [jelly_collision_module.jelly_magic_drink_tip_type.NoCollision] = "no_collision",
  [jelly_collision_module.jelly_magic_drink_tip_type.TargetCollisionLimit] = "target_limit"
}

function jelly_collision_module:add_event()
  jelly_collision_module:remove_event()
  self._events = {}
  self._events[EventID.LuaShowJellyMagicDrinkTip] = pack(self, jelly_collision_module.show_normal_tip)
  self._events[EventID.LuaHideJellyCollisionTips] = pack(self, jelly_collision_module.on_hide_jelly_collision_tips)
  self._events[EventID.LuaOnJellyCollision] = pack(self, jelly_collision_module.on_jelly_collision)
  self._events[EventID.OnJellyCollisionEnd] = pack(self, jelly_collision_module.on_jelly_collision_end)
  self._events[EventID.LuaShowJellyCollisionLimitConfirmPopup] = pack(self, jelly_collision_module.show_limit_confirm_popup)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function jelly_collision_module:get_hand_drink_reward_name()
  local hand_id = EntityUtil.get_avatar_hand_tool_id(EntityUtil.get_player_entity_guid())
  if hand_id ~= self.jelly_item_id.jelly and hand_id ~= self.jelly_item_id.tassel then
    hand_id = self.default_item_id
  end
  local drink_cfg = ExcelDataUtil.get_value(typeof(BMagicDrinkRewardCfg), hand_id)
  if drink_cfg then
    local cfg = dic_to_list_table(ExcelDataUtil.get_value(typeof(BRandomPoolCfg), drink_cfg.randompoolid))
    if cfg and cfg[1] then
      return item_module:get_item_name_by_id(cfg[1].configid)
    end
  end
  return ""
end

function jelly_collision_module:show_limit_confirm_popup(callback)
  local reward_name = self:get_hand_drink_reward_name()
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("MagicDrink_Jelly_Confirm", reward_name), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    if callback ~= nil then
      callback(true)
    end
  end, function()
    if callback ~= nil then
      callback(false)
    end
  end, function()
    if callback ~= nil then
      callback(false)
    end
  end)
  popup:show()
end

function jelly_collision_module:show_start_end_tip(is_start)
  local text_id = is_start and self:get_cur_text_id("start") or self:get_cur_text_id("end_")
  self:on_hide_jelly_collision_tips()
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.jelly_collision_tip, {
    text_id = text_id,
    on_enable_cb = function()
      self._can_show_countdown = false
    end,
    on_disable_cb = function()
      self._can_show_countdown = true
    end
  })
end

function jelly_collision_module:show_normal_tip(tip_type)
  if self:get_remain_time() <= 0 then
    return
  end
  local text_key = tip_type_to_text_key[tip_type]
  local text_id = text_key and self:get_cur_text_id(text_key) or nil
  if not text_id then
    Logger.LogError("[碰撞果冻] LuaShowJellyMagicDrinkTip 收到未知 tip_type = " .. tostring(tip_type))
    return
  end
  self.showing_no_collision = tip_type == self.jelly_magic_drink_tip_type.NoCollision
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.common_tip, {
    txt = UIUtil.get_text_by_id(text_id),
    duration = self.showing_no_collision and 99 or tips_info_data:get_delay_time()
  })
end

function jelly_collision_module:on_hide_jelly_collision_tips()
  self.showing_no_collision = false
  jelly_collision_module:set_end_time(0)
  hud_info_module:remove_hud_info_ui(hud_info_module.hud_ui_type.jelly_collision_tip)
  hud_info_module:remove_hud_info_ui(hud_info_module.hud_ui_type.common_tip)
end

function jelly_collision_module:on_hide_normal_tips()
  self.showing_no_collision = false
  hud_info_module:remove_hud_info_ui(hud_info_module.hud_ui_type.common_tip)
end

function jelly_collision_module:on_jelly_collision_end(config_id)
  if self:get_cur_item_id() ~= config_id then
    return
  end
  self:set_end_time(0)
  self:on_hide_normal_tips()
end

function jelly_collision_module:on_jelly_collision(success)
  if self.showing_no_collision then
    hud_info_module:remove_hud_info_ui(hud_info_module.hud_ui_type.common_tip)
    self.showing_no_collision = false
  end
end

function jelly_collision_module:set_end_time(end_time)
  self._jelly_collision_end_time = end_time
end

function jelly_collision_module:get_end_time()
  return self._jelly_collision_end_time or 0
end

function jelly_collision_module:get_remain_time()
  return math.ceil(self:get_end_time() - TimeUtil.ServerUtcTimeSeconds)
end

function jelly_collision_module:has_remain_time()
  return self:get_remain_time() > 0
end

function jelly_collision_module:can_show_countdown()
  return self._can_show_countdown or false
end

function jelly_collision_module:set_show_countdown(is_show)
  self._can_show_countdown = is_show
end

function jelly_collision_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

return jelly_collision_module
