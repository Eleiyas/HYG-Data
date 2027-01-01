local M = G.Class("StrengthPanel", G.UIPanel)
local base = G.UIPanel
local MIN_SHOW_TIME = 3
local ZERO_SHOW_TIME = math.huge
local LOW_STRENGTH_VALUE = 5
local LONG_PRESS_TIME = 0.5
local FEAST_MULTIPLIER_CFG_ID = 158
local FEAST_MULTIPLIER_TEXT_ID = "StrengthBarPanel_txt_mult_3"
local QUICK_FOOD_SLOT_COUNT = 3
local max_show_buff_num = 4

local function _get_feast_multiplier_param()
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), FEAST_MULTIPLIER_CFG_ID)
  if is_null(cfg) or not string.is_valid(cfg.paramstr) then
    return nil
  end
  return cfg.paramstr
end

local function _can_open_packet_page()
  return Lua3CUtil.can_enter_function_entrance(FunctionEntranceType.Bag, true)
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/StrengthBarPanel"
  self._show_countdown = 0
  self._cur_value = 0
  self._max_value = 0
  self._is_refresh_strength = false
  self._is_value_inited = false
  self._cache_first_food_guid = 0
  self._quick_food_cache_valid = false
  self._long_press_triggered = false
  self._last_strength_value = nil
  self._last_strength_max_value = nil
  self._last_strength_ui_state = nil
  self._last_quick_food_state = nil
  self._last_quick_food_item_id = nil
  self._last_quick_food_num = nil
  self._tbl_buff_items = nil
  self._buff_add_action = nil
  self._buff_change_action = nil
  self._buff_remove_action = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self:_refresh_quick_food_cache()
  UIUtil.set_active(self._canvas_root, false)
  
  function self._buff_add_action(buff_id, source_guid, new_count)
    self:_buff_add_callback(buff_id, source_guid, new_count)
  end
  
  function self._buff_change_action(buff_id, new_count)
    self:_buff_change_callback(buff_id, new_count)
  end
  
  function self._buff_remove_action(buff_id, reason)
    self:_buff_remove_callback(buff_id, reason)
  end
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_quick_food_cache()
  if self._is_refresh_strength then
    self:show_strength_ui(MIN_SHOW_TIME, true)
    self._is_refresh_strength = false
  end
  if self._extra_data and self._extra_data.show_time then
    self:show_strength_ui(self._extra_data.show_time, true)
  end
  self:show_strength_ui(0, false)
  self:_refresh_buff_item()
  CsGameplayUtilitiesBuffUtil.RegisterOnPlayerBuffApplied(true, self._buff_add_action)
  CsGameplayUtilitiesBuffUtil.RegisterOnPlayerBuffStackCountChanged(true, self._buff_change_action)
  CsGameplayUtilitiesBuffUtil.RegisterOnPlayerBuffRemoved(true, self._buff_remove_action)
end

function M:on_disable()
  base.on_disable(self)
  if self._dt_anim ~= nil then
    self._dt_anim:Kill()
    self._dt_anim:OnComplete(nil)
    self._dt_anim = nil
    self._is_refresh_strength = true
  end
  self:hide_strength_ui()
  self._pointer_down_time = 0
  self._long_press_triggered = false
  UIUtil.set_active(self._trans_pressed, false)
  self._waiting_for_lc_stamina = false
  self._last_show_param = nil
  self._last_is_feast = nil
  CsGameplayUtilitiesBuffUtil.RegisterOnPlayerBuffApplied(false, self._buff_add_action)
  CsGameplayUtilitiesBuffUtil.RegisterOnPlayerBuffStackCountChanged(false, self._buff_change_action)
  CsGameplayUtilitiesBuffUtil.RegisterOnPlayerBuffRemoved(false, self._buff_remove_action)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._waiting_for_lc_stamina then
    local success, _ = CsCookUtil.TryGetStamina()
    if success then
      if self._last_show_param and #self._last_show_param >= 2 then
        self:show_strength_ui(self._last_show_param[1], self._last_show_param[2])
      end
      self._waiting_for_lc_stamina = false
    end
  end
  if self._show_countdown > 0 then
    self._show_countdown = self._show_countdown - deltaTime
    if self._show_countdown <= 0 then
      self.binder:PlayAnimation("StrengthBarPanelExitAnim", function()
        self:hide_strength_ui()
      end)
    end
  end
  if self._pointer_down_time and 0 < self._pointer_down_time then
    local delta = Time.realtimeSinceStartup - self._pointer_down_time
    UIUtil.set_active(self._trans_pressed, 0.01 < delta)
    self._img_fill_pressed.fillAmount = delta / LONG_PRESS_TIME
    if not self._long_press_triggered and delta > LONG_PRESS_TIME then
      self._long_press_triggered = true
      self._pointer_down_time = 0
      UIUtil.set_active(self._trans_pressed, false)
      self:_try_open_food_quick_bar()
    end
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnStrengthChange, pack(self, M._on_strength_change))
  self:add_evt_listener(EventID.ShowStrength, function(show_time)
    local is_feast = show_time == true
    if self._last_is_feast ~= is_feast then
      UIUtil.set_active(self._txt_mult, is_feast)
      self._last_is_feast = is_feast
    end
    if is_feast then
      local multiplier_param = _get_feast_multiplier_param()
      if string.is_valid(multiplier_param) then
        UIUtil.set_text_by_id(self._txt_mult, FEAST_MULTIPLIER_TEXT_ID, multiplier_param)
      end
    end
    local countdown = is_feast and MIN_SHOW_TIME or show_time or MIN_SHOW_TIME
    self:show_strength_ui(countdown, false, not is_feast)
  end)
  self:add_evt_listener(EventID.UpdateFoodQuickBarNotify, function()
    self:_refresh_quick_food_cache()
    self:_refresh_quick_food_icon()
  end)
  self:add_evt_listener(EventID.LuaChangePacket, pack(self, M._on_bag_change))
end

function M:_on_bag_change()
  self:_refresh_quick_food_icon()
end

function M:_on_strength_change(is_add)
  UIUtil.set_active(self._txt_mult, false)
  self:show_strength_ui(MIN_SHOW_TIME, true)
end

function M:_add_btn_listener()
  self.binder:BindViewCallback(self._trans_barview, EventTriggerType.PointerDown, pack(self, M._on_bar_view_pointer_down))
  self.binder:BindViewCallback(self._trans_barview, EventTriggerType.PointerUp, pack(self, M._on_bar_view_pointer_up))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Z, pack(self, M._on_bar_view_pointer_down), ActionType.EType.ButtonPressed)
  self:bind_input_and_fun(ActionType.Act.Z, pack(self, M._on_bar_view_pointer_up), ActionType.EType.ButtonReleased)
end

function M:_on_bar_view_pointer_down()
  if self.holder.__cname ~= "MainPage" and self.holder.__cname ~= "QuickPlantPage" then
    return
  end
  if not self._trans_barview.gameObject.activeInHierarchy then
    return
  end
  if not _can_open_packet_page() then
    return
  end
  self._long_press_triggered = false
  self._pointer_down_time = Time.realtimeSinceStartup
end

function M:_on_bar_view_pointer_up()
  if self.holder.__cname ~= "MainPage" and self.holder.__cname ~= "QuickPlantPage" then
    return
  end
  if not self._trans_barview.gameObject.activeInHierarchy then
    self._pointer_down_time = 0
    self._long_press_triggered = false
    UIUtil.set_active(self._trans_pressed, false)
    return
  end
  if self._pointer_down_time and self._pointer_down_time > 0 and not self._long_press_triggered then
    self:_try_quick_eat_food()
  end
  self._pointer_down_time = 0
  self._long_press_triggered = false
  UIUtil.set_active(self._trans_pressed, false)
end

function M:_try_open_food_quick_bar()
  if not _can_open_packet_page() then
    return false
  end
  if self.holder.__cname == "QuickPlantPage" then
    quick_plant_module:exit_tps_mode()
    quick_plant_module:close_quick_plant_page()
  end
  back_bag_module:open_packet_page({
    back_bag_module.bag_show_type.bag,
    back_bag_module.bag_main_type.normal,
    true
  })
end

function M:_try_quick_eat_food()
  local guid = self._cache_first_food_guid
  local item_data = back_bag_module:get_item_by_guid(guid)
  if 0 < guid and not_null(item_data) then
    item_module:quick_eat_food(item_data)
  else
    UIUtil.show_tips_by_text_id("Cook_Quick_Eat_Empty_Tips")
  end
end

function M:show_strength_ui(countdown, is_play_anim, skip_static_refresh)
  local success, new_cur_plan = CsCookUtil.TryGetStamina()
  if not success then
    self._last_show_param = {countdown, is_play_anim}
    self._waiting_for_lc_stamina = true
    return
  end
  if not self._is_value_inited then
    is_play_anim = false
  end
  if new_cur_plan <= LOW_STRENGTH_VALUE then
    countdown = math.max(countdown, ZERO_SHOW_TIME)
  end
  local is_new = self._show_countdown <= 0
  self._show_countdown = countdown or 0
  local is_show = 0 < countdown
  if is_show then
    local _, cur_max_plan = CsCookUtil.TryGetMaxStamina()
    if cur_max_plan ~= self._max_value or 0 >= self._max_value then
      self._max_value = cur_max_plan
    end
    if not skip_static_refresh or self._last_quick_food_state == nil then
      self:_refresh_quick_food_icon()
    end
    if is_play_anim and new_cur_plan > self._cur_value then
      AudioManagerIns:post_event(WType.event.Play_ui_fb_cook_energy_up, nil, nil, nil, nil)
    end
    if new_cur_plan <= 0 then
      AudioManagerIns:post_event(WType.event.Play_ui_fb_cook_energy_none, nil, nil, nil, nil)
    end
    if is_play_anim then
      local anim_time = new_cur_plan > self._cur_value and 0.9 or 0.3
      if self._dt_anim then
        self._dt_anim:Kill()
        self._dt_anim:OnComplete(nil)
        self._dt_anim = nil
      end
      self._dt_anim = UIUtil.dt_to_anim(self._cur_value, new_cur_plan, anim_time, function(value)
        self:_set_cur_value(value)
      end, function()
        self._dt_anim = nil
      end)
    else
      self:_set_cur_value(new_cur_plan)
    end
    UIUtil.set_active(self._canvas_root, true)
    
    local function show_zero_anim()
      if new_cur_plan <= LOW_STRENGTH_VALUE then
        self.binder:PlayAnimation("StrengthBarPanelZeroAnim")
      else
        self.binder:StopAnimation(true)
      end
    end
    
    if is_new then
      self.binder:PlayAnimation("StrengthBarPanelEnterAnim", show_zero_anim)
    else
      show_zero_anim()
    end
  else
    self.binder:PlayAnimation("StrengthBarPanelExitAnim", function()
      self:hide_strength_ui()
    end)
  end
end

function M:hide_strength_ui()
  self._rect_root:SetLocalScale(1, 1, 1)
  self._canvas_root.alpha = 1
  UIUtil.set_active(self._canvas_root, false)
end

local UI_STATE = {
  COMMON = 0,
  LOW = 1,
  EMPTY = 2
}

function M:_set_cur_value(cur_plan)
  self._is_value_inited = true
  local ceil_value = math.ceil(cur_plan)
  local ui_state
  if cur_plan > LOW_STRENGTH_VALUE then
    ui_state = UI_STATE.COMMON
  elseif 0 < cur_plan then
    ui_state = UI_STATE.LOW
  else
    ui_state = UI_STATE.EMPTY
  end
  if self._last_strength_value == cur_plan and self._last_strength_max_value == self._max_value and self._last_strength_ui_state == ui_state then
    self._cur_value = cur_plan
    return
  end
  self._cur_value = cur_plan
  local coefficient = 0
  if 0 < self._max_value then
    coefficient = self._cur_value / self._max_value
  end
  self._img_fill.fillAmount = 0.3 * coefficient + 0.1
  UIUtil.set_text(self._txt_num, ceil_value)
  self._ui_state_group:SetState(ui_state)
  self._last_strength_value = cur_plan
  self._last_strength_max_value = self._max_value
  self._last_strength_ui_state = ui_state
end

function M:_refresh_quick_food_icon()
  local food_item_id, food_num = self:_get_display_food_item_id_and_num()
  local state = 0 < food_item_id and 1 or 0
  if self._last_quick_food_state ~= state then
    self._state_group:SetState(state)
    self._last_quick_food_state = state
  end
  if 0 < food_item_id then
    if self._last_quick_food_item_id ~= food_item_id then
      item_module:set_item_icon(self._img_icon, food_item_id, nil, nil, self:get_load_proxy())
      self._last_quick_food_item_id = food_item_id
    end
    if self._last_quick_food_num ~= food_num then
      UIUtil.set_text(self._txt_quick_food_num, tostring(food_num))
      self._last_quick_food_num = food_num
    end
  end
end

function M:_get_display_food_item_id_and_num()
  if not self._quick_food_cache_valid then
    self:_refresh_quick_food_cache()
  end
  local food_guid = self._cache_first_food_guid
  if food_guid <= 0 then
    return 0, 0
  end
  local stack = back_bag_module:get_stack_by_item_guid(food_guid)
  if not_null(stack) then
    return stack.ConfigId, stack.Count
  end
  return 0, 0
end

function M:_refresh_quick_food_cache()
  local food_guid = 0
  for slot_index = 0, QUICK_FOOD_SLOT_COUNT - 1 do
    local success, slot_guid = CsCookModuleUtil.TryGetFoodQuickBarSlotGuid(slot_index)
    if success and slot_guid and 0 < slot_guid then
      food_guid = slot_guid
      break
    end
  end
  self._cache_first_food_guid = food_guid
  self._quick_food_cache_valid = true
  self._last_quick_food_state = nil
  self._last_quick_food_item_id = nil
  self._last_quick_food_num = nil
end

function M:_refresh_buff_item()
  if self._list_binder_buff == nil then
    return
  end
  if self._tbl_buff_items == nil then
    self._tbl_buff_items = {}
  end
  if self._tbl_got_buff_ids == nil then
    self._tbl_got_buff_ids = {}
  end
  local lst_buff_id = list_to_table(CsGameplayUtilitiesBuffUtil.GetPlayerShowActiveBuffs())
  for _, id in ipairs(lst_buff_id) do
    self._tbl_got_buff_ids[id] = true
  end
  for i = 1, max_show_buff_num do
    local cls = self._tbl_buff_items[i]
    if cls == nil then
      local go = self._list_binder_buff:AddItem(0)
      cls = self:add_panel(player_module.player_buff_item_cls_name, go)
      self._tbl_buff_items[i] = cls
      cls:add_btn_click(function(buff_id)
        player_module:open_player_buff_dialog(buff_id, cls.trans)
      end)
    end
    cls:refresh(lst_buff_id[i], true)
  end
end

function M:_buff_add_callback(buff_id, source_guid, new_count)
  local add_cls
  local add_index = 0
  for i = 1, max_show_buff_num do
    local cls = self._tbl_buff_items[i]
    if 0 >= cls:get_buff_id() then
      add_cls = cls
      add_index = i
      cls:buff_add(buff_id, not self._tbl_got_buff_ids[buff_id])
      self._tbl_got_buff_ids[buff_id] = true
      break
    end
  end
  if 0 < add_index then
    table.remove(self._tbl_buff_items, add_index)
    table.insert(self._tbl_buff_items, 1, add_cls)
  end
end

function M:_buff_change_callback(buff_id, new_count)
  if new_count <= 0 then
    return
  end
  for i = 1, max_show_buff_num do
    local cls = self._tbl_buff_items[i]
    if cls:get_buff_id() == buff_id then
      cls:buff_change(buff_id)
      break
    end
  end
end

function M:_buff_remove_callback(buff_id, reason)
  for i = 1, max_show_buff_num do
    local cls = self._tbl_buff_items[i]
    if cls:get_buff_id() == buff_id then
      cls:buff_remove()
      self._tbl_got_buff_ids[buff_id] = false
      break
    end
  end
end

return M
