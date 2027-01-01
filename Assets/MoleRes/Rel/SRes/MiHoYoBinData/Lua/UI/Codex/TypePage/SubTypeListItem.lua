local M = G.Class("SubTypeListItem", G.UIBase)
local base = G.UIBase
local lock_state = {
  locked = 0,
  unlocked_not_owned = 1,
  unlocked_owned = 2
}
local star_state = {
  not_full = 0,
  full = 1,
  none = 2
}
local icon_type = {normal = 0, face_style = 1}

function M:init()
  self._group_index = 0
  self._sequence = 0
  self._data = nil
  self._item_obj_id = 0
  self._red_point_type = RedPointType.None
  self._enter_type = codex_module.codex_page_enter_type.codex_sub_type_list
  self._item_stars = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_get_codex_topic_reward, function(id)
    if self._data and self._data.IdCfg and self._data.IdCfg.id == id then
      self:refresh(self.item_data)
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.on_record_codex_item_red_point, function(id)
    if self._data and self._data.IdCfg and self._data.IdCfg.id == id then
      self:refresh(self.item_data)
    end
  end)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  if self.holder and self.holder.clear_item_icon then
    self.holder:clear_item_icon(self._img_icon_dynamic)
  end
  base.on_destroy(self)
end

function M:_add_ui_listener()
  if not_null(self._btn_content) then
    self:bind_callback(self._btn_content, pack(self, M._on_btn_content))
  elseif not_null(self._btn_item) then
    self:bind_callback(self._btn_item, pack(self, M._on_btn_content))
  elseif not_null(self._btn_click) then
    self:bind_callback(self._btn_click, pack(self, M._on_btn_content))
  end
end

function M:_on_btn_content()
  if self.holder and self.holder.record_curr_position then
    self.holder:record_curr_position(self._data and self._data.IdCfg and self._data.IdCfg.id or nil)
  end
  local data = {
    item_id = self._data.IdCfg.id,
    enter_type = self._enter_type or codex_module.codex_page_enter_type.codex_sub_type_list
  }
  local strategy = codex_module:get_type_view_strategy(self._data.Type)
  UIManagerInstance:open(strategy:get_detail_page_class(), data)
end

function M:refresh(item_data)
  self.item_data = item_data
  if not self:_refresh_data(item_data) then
    return false
  end
  self:set_active(true)
  if not_null(self._img_icon_dynamic) then
    if self.holder and self.holder.set_item_icon then
      self.holder:set_item_icon(self._img_icon_dynamic, self._data.IdCfg.id)
    else
      item_module:set_item_big_icon(self._img_icon_dynamic, 0, item_module:get_cfg_by_id(self._data.IdCfg.id), self:get_load_proxy())
    end
  end
  self:_refresh_icon_type()
  if not_null(self._txt_num) then
    local show_num = self._data.Type ~= CodexDataType.Cloth
    UIUtil.set_active(self._txt_num, show_num)
    if show_num then
      UIUtil.set_text(self._txt_num, string.format("%03d", self._sequence))
    end
  end
  if self._data.Type == CodexDataType.Food then
    self:_refresh_food_lock_state()
  elseif self._data.IsUnlocked then
    self:_unlocked_state()
  else
    self:_locked_state()
  end
  self:_refresh_food_tag()
  self:_refresh_npc_secret_icon()
  self:_refresh_red_point()
end

function M:_refresh_icon_type()
  if is_null(self._ui_state_group_type) then
    return
  end
  local id = self._data.IdCfg.id
  local face_style = item_module:is_hair(id) or item_module:is_eyebrow(id) or item_module:is_eyes(id)
  self._ui_state_group_type:SetState(face_style and icon_type.face_style or icon_type.normal)
end

function M:_refresh_data(item_data)
  if item_data == nil or item_data.sequence == nil or is_null(item_data.data) or item_data.item_obj_id == nil or item_data.group_index == nil then
    return false
  end
  self._group_index = item_data.group_index
  self._sequence = item_data.sequence
  self._item_obj_id = item_data.item_obj_id
  self._data = item_data.data
  self._enter_type = item_data.enter_type or codex_module.codex_page_enter_type.codex_sub_type_list
  self:_refresh_red_point()
  return true
end

function M:_unlocked_state()
  if not_null(self._ui_state_group_lock) then
    self._ui_state_group_lock:SetState(lock_state.unlocked_owned)
  end
  if not_null(self._txt_name) then
    UIUtil.set_text(self._txt_name, self._data.IdCfg.name)
  end
  local rank = not_null(self._data.ItemCfg) and self._data.ItemCfg.rank or 0
  if not_null(self._ui_state_group_quality) then
    self._ui_state_group_quality:SetState(rank)
  end
  self:_refresh_star_state()
  self:_show_collect_progress()
  self:_show_collect_medal()
end

function M:_locked_state()
  local t = self._data.Type
  local skip_grey = t == CodexDataType.Furniture or t == CodexDataType.Cloth
  if not_null(self._ui_state_group_lock) then
    self._ui_state_group_lock:SetState(skip_grey and lock_state.unlocked_not_owned or lock_state.locked)
  end
  if not_null(self._txt_name) then
    UIUtil.set_text(self._txt_name, skip_grey and self._data.IdCfg.name or codex_module.default_lock_info)
  end
  if skip_grey then
    local rank = not_null(self._data.ItemCfg) and self._data.ItemCfg.rank or 0
    if not_null(self._ui_state_group_quality) then
      self._ui_state_group_quality:SetState(rank)
    end
  elseif not_null(self._ui_state_group_quality) then
    self._ui_state_group_quality:SetState(0)
  end
  if not_null(self._ui_state_group_star) then
    self._ui_state_group_star:SetState(star_state.none)
  end
  self:_hide_collect_progress()
  self:_hide_collect_medal()
end

function M:_refresh_food_lock_state()
  local strategy = codex_module:get_type_view_strategy(self._data.Type)
  local unlock_state = strategy:get_food_unlock_state(self._data)
  local FUS = strategy.FoodUnlockState
  if not_null(self._ui_state_group_star) then
    self._ui_state_group_star:SetState(star_state.none)
  end
  if unlock_state >= FUS.Cooked then
    if not_null(self._ui_state_group_lock) then
      self._ui_state_group_lock:SetState(lock_state.unlocked_owned)
    end
    if not_null(self._txt_name) then
      UIUtil.set_text(self._txt_name, self._data.IdCfg.name)
    end
    local rank = not_null(self._data.ItemCfg) and self._data.ItemCfg.rank or 0
    if not_null(self._ui_state_group_quality) then
      self._ui_state_group_quality:SetState(rank)
    end
    self:_show_collect_progress()
    self:_show_collect_medal()
  elseif unlock_state >= FUS.PartialUnlocked then
    if not_null(self._ui_state_group_lock) then
      self._ui_state_group_lock:SetState(lock_state.unlocked_not_owned)
    end
    if not_null(self._txt_name) then
      UIUtil.set_text(self._txt_name, self._data.IdCfg.name)
    end
    local rank = not_null(self._data.ItemCfg) and self._data.ItemCfg.rank or 0
    if not_null(self._ui_state_group_quality) then
      self._ui_state_group_quality:SetState(rank)
    end
    self:_hide_collect_progress()
    self:_hide_collect_medal()
  else
    if not_null(self._ui_state_group_lock) then
      self._ui_state_group_lock:SetState(lock_state.locked)
    end
    if not_null(self._txt_name) then
      UIUtil.set_text(self._txt_name, codex_module.default_lock_info)
    end
    if not_null(self._ui_state_group_quality) then
      self._ui_state_group_quality:SetState(0)
    end
    self:_hide_collect_progress()
    self:_hide_collect_medal()
  end
end

function M:_show_collect_medal()
  if not self._data.HasTopic then
    self:_hide_collect_medal()
    return
  end
  local sub_type_controller = codex_module:get_sub_type_controller(self._data.Type, self._data.SubType)
  if sub_type_controller and sub_type_controller:get_sub_type_level() < 2 then
    self:_hide_collect_medal()
    return
  end
  if self._red_point_type ~= RedPointType.None then
    self:_hide_collect_medal()
    return
  end
  local highest_level = 0
  local medal_statics = codex_module:get_medal_statics_by_data(self._data.ServerData)
  for i = #medal_statics, 1, -1 do
    if highest_level == 0 and medal_statics[i] == 1 then
      highest_level = i
    end
  end
  if highest_level == 0 then
    self:_hide_collect_medal()
    return
  end
  local level_cfg = codex_module:get_task_rank_cfg_by_medal_level(highest_level, highest_level == #medal_statics)
  if not_null(self._trans_complete) then
    UIUtil.set_active(self._trans_complete, true)
  end
  if not_null(self._img_complete_icon) then
    UIUtil.set_image(self._img_complete_icon, level_cfg.icon, self:get_load_proxy())
  end
end

function M:_hide_collect_medal()
  if not_null(self._trans_complete) then
    UIUtil.set_active(self._trans_complete, false)
  end
end

function M:_show_collect_progress()
  if is_null(self._obj_progress) then
    return
  end
  if not codex_module:is_package_sub_type(self._data.SubType) then
    self:_hide_collect_progress()
    return
  end
  UIUtil.set_active(self._obj_progress, true)
  if not_null(self._txt_progress) then
    UIUtil.set_text(self._txt_progress, string.format("%s/%s", self._data.unlockCount, self._data.allCount))
  end
end

function M:_hide_collect_progress()
  if not_null(self._obj_progress) then
    UIUtil.set_active(self._obj_progress, false)
  end
end

function M:_refresh_star_state()
  if is_null(self._ui_state_group_star) then
    return
  end
  if not self:_need_show_star() then
    self._ui_state_group_star:SetState(star_state.none)
    return
  end
  if self._data.IsMaxSizeScale then
    self._ui_state_group_star:SetState(star_state.full)
  else
    self._ui_state_group_star:SetState(star_state.not_full)
    self:_fill_stars()
  end
end

function M:_fill_stars()
  if is_null(self._trans_star_root) or is_null(self._trans_item_star) then
    return
  end
  UIUtil.set_active(self._trans_item_star, false)
  local all_count = self._data.ServerData.Creature.MaxStars
  for i = 1, all_count do
    if i > #self._item_stars then
      local go = UIUtil.load_prefab_set_parent(self._trans_item_star, self._trans_star_root)
      table.insert(self._item_stars, go)
    end
    UIUtil.set_active(self._item_stars[i], true)
  end
  for i = all_count + 1, #self._item_stars do
    UIUtil.set_active(self._item_stars[i], false)
  end
end

function M:_get_red_point_type()
  local red_point_type = RedPointType.None
  if not self._data.IsUnlocked then
    return red_point_type
  end
  if codex_module:is_new_item(self._data.IdCfg.id) then
    red_point_type = RedPointType.NewRp
  end
  if codex_module:is_reward_item(self._data.IdCfg.id) then
    red_point_type = RedPointType.GiftRP
  end
  return red_point_type
end

function M:_refresh_red_point()
  self._red_point_type = self:_get_red_point_type()
  if is_null(self._red_point) then
    return
  end
  self._red_point:ShowRedPoint(self._red_point_type)
end

function M:_refresh_food_tag()
  if is_null(self._txt_tag) then
    return
  end
  local show = false
  if self._data.Type == CodexDataType.Food then
    local strategy = codex_module:get_type_view_strategy(self._data.Type)
    if strategy:should_show_recipe_info(self._data) then
      local cat_name = strategy:get_food_category_name(self._data)
      if cat_name then
        show = true
        UIUtil.set_text(self._txt_tag, cat_name)
      end
    end
  end
  UIUtil.set_active(self._txt_tag, show)
end

function M:_refresh_npc_secret_icon()
  if is_null(self._img_npc_head) then
    return
  end
  local show = false
  if self._data.Type == CodexDataType.Food then
    local strategy = codex_module:get_type_view_strategy(self._data.Type)
    if strategy:should_show_recipe_info(self._data) then
      local npc_id = strategy:get_secret_recipe_npc_id(self._data)
      show = 0 < npc_id
      if show then
        npc_module:set_npc_icon_by_id(self._img_npc_head, npc_id, self:get_load_proxy())
      end
    end
  end
  UIUtil.set_active(self._img_npc_head, show)
end

function M:_need_show_star()
  return self._data.Type == CodexDataType.Creature
end

return M
