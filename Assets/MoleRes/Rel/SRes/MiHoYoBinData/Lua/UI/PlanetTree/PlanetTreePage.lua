local M = G.Class("PlanetTreePage", G.UIWindow)
local base = G.UIWindow
local CampsiteTaskId = 5003
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local back_to_now_duration = 0
local back_to_now_state = {
  not_back = 1,
  count_down = 2,
  show_up = 3,
  show_down = 4
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PlanetTree/PlanetTreeNewPage"
  self.config.type = EUIType.Page
  self._node_panel_list = {}
  self._coin_panels = {}
  self._node_height_list = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  UIUtil.set_active(self._trans_normal_node, false)
  UIUtil.set_active(self._trans_lvup_node, false)
  planet_tree_module:init_node_data()
  self:_init_view()
end

function M:on_open()
  base.on_open(self)
  planet_tree_module:init_node_data()
  local target_entity = CsPlanetTreeUtil.GetCurPlanetTreeEntity()
  if task_module:task_is_finish(CampsiteTaskId) then
    self:_show_or_hide_house(false)
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity("UIPlanetTreeWithHouse", target_entity, target_entity)
  else
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity("UIPlanetTree", target_entity, target_entity)
  end
end

function M:on_enable()
  base.on_enable(self)
  if task_module:task_is_finish(CampsiteTaskId) then
    self:_show_or_hide_house(false)
  end
  self._cur_back_to_now_time = 0
  self._cur_back_to_now_state = back_to_now_state.not_back
  self:refresh_view()
  if self._extra_data ~= nil and self._extra_data.play_complete_animation then
    self:show_complete_animation(self._extra_data.complete_level)
    self._extra_data.play_complete_animation = false
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnTaskTerminate, function(task_id)
    self:refresh_view()
  end)
  self:add_evt_listener(EventID.OnPlanetTreeDataChanged, function()
    self:refresh_view()
  end)
end

function M:update(deltaTime)
  if self._cur_back_to_now_state == back_to_now_state.count_down then
    self._cur_back_to_now_time = self._cur_back_to_now_time + deltaTime
    if self._cur_back_to_now_time > back_to_now_duration then
      if self._cur_scroll_vertical_pos < self._node_scroll_vertical_pos then
        self._cur_back_to_now_state = back_to_now_state.show_up
        UIUtil.set_active(self._btn_back_now_up, true)
      else
        self._cur_back_to_now_state = back_to_now_state.show_down
        UIUtil.set_active(self._btn_back_now_down, true)
      end
      self._cur_back_to_now_time = 0
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  if self._node_detail_panel ~= nil then
    self._node_detail_panel:set_active(false)
  end
end

function M:on_close()
  base.on_close(self)
  if task_module:task_is_finish(CampsiteTaskId) then
    self:_show_or_hide_house(true)
    CsGameplayUtilitiesCameraUtil.PopState("UIPlanetTreeWithHouse")
  else
    CsGameplayUtilitiesCameraUtil.PopState("UIPlanetTree")
  end
end

function M:refresh_view()
  self._cur_level = CsPlanetTreeModuleUtil.GetPlanetTreeLevel()
  UIUtil.set_text_by_id(self._txt_level_num, "PlanetTreeNewPage_txt_lv_22", tostring(self._cur_level))
  self:_refresh_node_panel()
  self:_refresh_luca_reddot()
  for _, coin_view in pairs(self._coin_panels) do
    coin_view:refresh()
  end
  if self._cur_level == planet_tree_module:get_max_level() then
    UIUtil.set_active(self._obj_coin_item, false)
    UIUtil.set_text_by_id(self._txt_level_tip, "PlanetTree_TIPS")
  else
    UIUtil.set_active(self._obj_coin_item, true)
    UIUtil.set_text_by_id(self._txt_level_tip, "PlanetTreeActivity_Label")
  end
  self:_scroll_to_lvup_node(self._cur_level)
end

function M:show_complete_animation(level)
  local panel = self._node_panel_list[level]
  if panel ~= nil then
    panel:show_complete_animation_and_submit_task()
  end
end

function M:_refresh_node_panel()
  local max_level = planet_tree_module:get_max_level()
  for level = 1, max_level do
    local node_panel = self._node_panel_list[level]
    if node_panel ~= nil then
      local node_data = planet_tree_module:get_node_data(level)
      if node_data ~= nil then
        local state
        if level <= self._cur_level then
          state = planet_tree_module.node_state.complete
        elseif level == self._cur_level + 1 and planet_tree_module:can_unlock_with_task(level) then
          state = planet_tree_module.node_state.unlock
        else
          state = planet_tree_module.node_state.lock
        end
        planet_tree_module:set_node_state(level, state)
        node_panel:refresh_view()
        if level == self._cur_level and level == max_level then
          node_panel:set_max_lvup_node_animation()
        end
      end
    end
  end
end

function M:_refresh_luca_reddot()
  local show = luca_edit_module:has_new_luca()
  self._luca_reddot:ShowRedPoint(show and RedPointType.StrongRP or RedPointType.None)
end

function M:_init_view()
  self._node_panel_list = {}
  self._node_height_list = {}
  local node_data_list = planet_tree_module:get_all_node_data()
  local current_height = 0
  for level, node_data in ipairs(node_data_list) do
    if node_data ~= nil then
      local new_node_panel = self:_get_new_node(node_data)
      current_height = current_height + new_node_panel:get_height()
      self._node_height_list[level] = current_height
      self._node_panel_list[level] = new_node_panel
    end
  end
  self._viewport_height = self._trans_scroll_viewport:GetHeight()
  self._content_height = current_height
  self._back_to_now_percent = self._viewport_height / 2 / self._content_height
  local luca_ids = planet_tree_module:get_all_luca_id()
  local coin_index = 1
  for luca_id, _ in pairs(luca_ids) do
    local go = coin_index == 1 and self._obj_coin_item or UIUtil.load_prefab_set_parent(self._obj_coin_item, self._trans_coin_root)
    local coin_view = self:add_panel(coin_item_view_cls, go, {
      coin_id = luca_id,
      auto_update = false,
      show_detail = true
    })
    self._coin_panels[luca_id] = coin_view
    coin_index = coin_index + 1
  end
end

function M:_get_new_node(node_data)
  local go
  if node_data.node_type == planet_tree_module.node_type.big then
    go = UIUtil.load_prefab_set_parent(self._trans_lvup_node, self._trans_node_root)
  else
    go = UIUtil.load_prefab_set_parent(self._trans_normal_node, self._trans_node_root)
  end
  local panel = self:add_panel("UI/PlanetTree/PlanetTreeProgressItem", go, {
    level = node_data.level,
    node_type = node_data.node_type
  })
  return panel
end

function M:_scroll_to_lvup_node(level)
  self._cur_back_to_now_time = 0
  self._cur_back_to_now_state = back_to_now_state.not_back
  UIUtil.set_active(self._btn_back_now_down, false)
  UIUtil.set_active(self._btn_back_now_up, false)
  if level == nil then
    return
  end
  local node_height = self._node_height_list[level]
  if node_height == nil then
    return
  end
  if self._content_height <= self._viewport_height then
    self._scroll_rect_node.verticalNormalizedPosition = 0
    return
  end
  local scrollable_distance = self._content_height - self._viewport_height
  if scrollable_distance <= 0 then
    return
  end
  local target_distance = node_height - self._viewport_height / 2
  target_distance = 0 < target_distance and target_distance or 0
  if scrollable_distance < target_distance then
    target_distance = scrollable_distance
  end
  self._scroll_rect_node.verticalNormalizedPosition = target_distance / scrollable_distance
  self._node_scroll_vertical_pos = self._scroll_rect_node.verticalNormalizedPosition
  self._cur_scroll_vertical_pos = self._scroll_rect_node.verticalNormalizedPosition
end

function M:show_node_detail(level)
  if self._node_detail_panel == nil then
    self._node_detail_panel = self:add_panel("UI/PlanetTree/PlanetTreeDetailPanel", self._trans_detail)
  end
  self._node_detail_panel:set_extra_data({level = level})
  self._node_detail_panel:refresh_view()
end

function M:_on_btn_show_luca_edit()
  if task_module:task_is_finish(CampsiteTaskId) then
    self:_show_or_hide_house(true)
  end
  luca_edit_module:open_edit_page()
end

function M:_on_btn_back_now()
  self:_scroll_to_lvup_node(self._cur_level)
end

function M:_on_scroll_view_value_change(value)
  self._cur_scroll_vertical_pos = value.y
  if self._node_scroll_vertical_pos == nil then
    self._node_scroll_vertical_pos = self._scroll_rect_node.verticalNormalizedPosition
  end
  if math.abs(self._cur_scroll_vertical_pos - self._node_scroll_vertical_pos) < self._back_to_now_percent then
    UIUtil.set_active(self._btn_back_now_up, false)
    UIUtil.set_active(self._btn_back_now_down, false)
    self._cur_back_to_now_state = back_to_now_state.not_back
    return
  end
  if self._cur_back_to_now_state == back_to_now_state.not_back then
    self._cur_back_to_now_state = back_to_now_state.count_down
    self._cur_back_to_now_time = 0
  end
  if self._cur_scroll_vertical_pos < self._node_scroll_vertical_pos and self._cur_back_to_now_state == back_to_now_state.show_down then
    self._cur_back_to_now_state = back_to_now_state.up
    UIUtil.set_active(self._btn_back_now_up, true)
    UIUtil.set_active(self._btn_back_now_down, false)
  elseif self._cur_scroll_vertical_pos > self._node_scroll_vertical_pos and self._cur_back_to_now_state == back_to_now_state.show_up then
    self._cur_back_to_now_state = back_to_now_state.down
    UIUtil.set_active(self._btn_back_now_up, false)
    UIUtil.set_active(self._btn_back_now_down, true)
  end
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close))
  self:bind_callback(self._btn_open_luca_edit, pack(self, M._on_btn_show_luca_edit))
  self:bind_callback(self._btn_back_now_up, pack(self, M._on_btn_back_now))
  self:bind_callback(self._btn_back_now_down, pack(self, M._on_btn_back_now))
  self:bind_callback(self._scroll_rect_node, pack(self, M._on_scroll_view_value_change))
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:close_self()
  self:stop_playing_anim(true)
  base.close_self(self)
end

function M:_on_btn_close()
  self:close_self()
  EventCenter.Broadcast(EventID.OnPlanetTreeInteractionEnd, nil)
end

function M:_show_or_hide_house(is_show)
  for _, config_id in ipairs(planet_tree_module.house_config_ids) do
    local guids = list_to_table(EntityUtil.get_entities_by_config_id(config_id))
    if guids[1] ~= nil then
      EntityUtil.set_main_object_active(guids[1], is_show, false)
    end
  end
end

return M
