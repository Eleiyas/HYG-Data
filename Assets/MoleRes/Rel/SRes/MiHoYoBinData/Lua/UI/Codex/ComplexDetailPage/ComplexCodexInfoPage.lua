local M = G.Class("ComplexCodexInfoPage", G.UIWindow)
local base = G.UIWindow
local default_scene_path = "Scene/Map/4_UI/SceneMap_UI_FishCodex"
local creature_info_panel_cls = "UI/Codex/ComplexDetailPage/Creature/ComplexCodexCreaturePanel"
local sub_type_to_scene_path = {
  [CodexDataSubType.CreatureFish] = "Scene/Map/4_UI/SceneMap_UI_FishCodex",
  [CodexDataSubType.CreatureInsect] = "Scene/Map/4_UI/SceneMap_UI_InsectCodex",
  [CodexDataSubType.CreatureSeaFood] = "Scene/Map/4_UI/SceneMap_UI_BioBeachCodex"
}
local topic_state = {unlocked = 0, locked = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Codex/ComplexCodexInfoPage"
  self.config.scene_prefab_path = "Scene/Map/4_UI/SceneMap_UI_BioBeachCodex"
  self.config.is_singleton = false
  self.config.type = EUIType.Page
  self.config.wait_previous_window_hide_until_show = true
  self._navigation_item_ids = nil
end

function M:on_prepare()
  self.config.scene_prefab_path = self:get_scene_path()
  base.on_prepare(self)
end

function M:get_scene_path()
  local extra_data = self:get_extra_data()
  if not extra_data then
    return default_scene_path
  end
  local item_data = codex_module:get_data_by_id(extra_data.item_id)
  if is_null(item_data) or string.is_valid(sub_type_to_scene_path[item_data.SubType]) == false then
    return default_scene_path
  end
  return sub_type_to_scene_path[item_data.SubType]
end

function M:on_create()
  base.on_create(self)
  self.creature_info_panel = self:add_panel(creature_info_panel_cls, self._obj_info_panel)
  self.creature_info_panel:set_page_state_group_tab(self._state_group_tab)
  self.creature_info_panel:set_color_variant_change_callback(function(enabled)
    self:set_creature_color_variant_enabled(enabled)
  end)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:refresh()
end

function M:on_disable()
  base.on_disable(self)
  if self._model_preview_token ~= nil then
    ModelPreviewManagerIns:hide(self._model_preview_token)
    self._model_preview_token = nil
  end
  self._enter_type = nil
  self._from_search_navigation = false
  self._navigation_item_ids = nil
end

function M:can_show_creature_color_variant()
  return not is_null(self.item_data) and codex_module:can_preview_creature_color_variant(self.item_data)
end

function M:is_creature_color_variant_enabled()
  return self:can_show_creature_color_variant() and codex_module:is_creature_color_variant_enabled()
end

function M:set_creature_color_variant_enabled(enabled)
  if not self:can_show_creature_color_variant() then
    return false
  end
  codex_module:set_creature_color_variant_enabled(enabled)
  local color_variant_id = codex_module:get_creature_preview_color_variant_id(self.item_data)
  ModelPreviewManagerIns:set_creature_color_variant(color_variant_id)
  return true
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.CodexDataUpdate, pack(self, M._on_codex_data_update))
  self:add_evt_listener(EventID.OnAllCodexDataUpdate, pack(self, M._on_all_codex_data_update))
  self:add_lua_listener(lua_event_module.event_type.on_get_codex_topic_reward, pack(self, M.refresh_topic_tog_red_point))
  self:add_lua_listener(lua_event_module.event_type.on_theme_season_data_changed, pack(self, M._on_theme_season_data_changed))
  self:add_lua_listener(lua_event_module.event_type.system_jump_by_source_item_click, function()
    if self:_is_search_mode() then
      self:_close_search_result_page()
      self:close_self()
    end
  end)
end

function M:_on_theme_season_data_changed()
  if is_null(self.creature_info_panel) or is_null(self.item_data) then
    return
  end
  self.creature_info_panel:refresh(self.item_data, self.sequence)
end

function M:_on_codex_data_update(data)
  if is_null(data) or is_null(self.item_data) then
    return
  end
  local item_id = self.item_data.IdCfg and self.item_data.IdCfg.id or 0
  if data.Id ~= item_id then
    return
  end
  self:_refresh_current_item_data(item_id)
end

function M:_on_all_codex_data_update()
  if is_null(self.item_data) then
    return
  end
  local item_id = self.item_data.IdCfg and self.item_data.IdCfg.id or 0
  self:_refresh_current_item_data(item_id)
end

function M:_refresh_current_item_data(item_id)
  if item_id == nil or item_id == 0 then
    return
  end
  local refreshed_item_data = codex_module:get_data_by_id(item_id)
  if is_null(refreshed_item_data) then
    return
  end
  local sub_type_controller = codex_module:get_sub_type_controller(refreshed_item_data.Type, refreshed_item_data.SubType)
  if is_null(sub_type_controller) then
    return
  end
  local group_index, sequence = sub_type_controller:get_group_sequence_by_id(item_id)
  if group_index == 0 or sequence == 0 then
    return
  end
  self.item_data = refreshed_item_data
  self._sub_type_controller = sub_type_controller
  self.group_index = group_index
  self.sequence = sequence
  self._is_unlocked = refreshed_item_data.IsUnlocked
  self._unlock_level = sub_type_controller:get_sub_type_level()
  self:_refresh_page()
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_right, pack(self, M._on_btn_right))
  self:bind_callback(self._btn_left, pack(self, M._on_btn_left))
  self:bind_callback(self._btn_collection, pack(self, M._on_btn_collection))
end

function M:_on_btn_collection()
  UIManagerInstance:open("UI/Codex/CodexTopic/CodexTopicDialog", self.item_data)
end

function M:_get_navigation_data(offset)
  local scoped_ids = self._navigation_item_ids
  if scoped_ids ~= nil then
    if #scoped_ids == 0 or is_null(self.item_data) or is_null(self.item_data.IdCfg) then
      return nil
    end
    local current_id = self.item_data.IdCfg.id
    local current_index
    for index, item_id in ipairs(scoped_ids) do
      if item_id == current_id then
        current_index = index
        break
      end
    end
    if current_index == nil then
      return nil
    end
    for step = 1, #scoped_ids do
      local index = (current_index - 1 + offset * step) % #scoped_ids + 1
      local item_data = codex_module:get_data_by_id(scoped_ids[index])
      if not_null(item_data) then
        return item_data
      end
    end
    return nil
  end
  if self._sub_type_controller == nil then
    return nil
  end
  local group_index, sequence
  if offset < 0 then
    group_index, sequence = self._sub_type_controller:get_prev_group_sequence(self.group_index, self.sequence)
  else
    group_index, sequence = self._sub_type_controller:get_next_group_sequence(self.group_index, self.sequence)
  end
  return self._sub_type_controller:get_data_by_group_sequence(group_index, sequence)
end

function M:_navigate(offset)
  local next_data = self:_get_navigation_data(offset)
  if is_null(next_data) then
    return
  end
  local data = {
    item_id = next_data.IdCfg.id,
    enter_type = codex_module.codex_page_enter_type.codex_page_switch
  }
  if self:_init_data(data) then
    self:_refresh_page()
  end
end

function M:_on_btn_left()
  self:_navigate(-1)
end

function M:_on_btn_right()
  self:_navigate(1)
end

function M:refresh()
  local extra_data = self:get_extra_data()
  if not self:_init_data(extra_data) then
    return
  end
  self:_refresh_page()
end

function M:_init_data(extra_data)
  if extra_data == nil or extra_data.item_id == nil then
    return false
  end
  local item_data = codex_module:get_data_by_id(extra_data.item_id)
  if is_null(item_data) then
    return
  end
  local new_enter_type = extra_data.enter_type
  if extra_data.navigation_item_ids ~= nil then
    self._navigation_item_ids = {}
    for _, item_id in ipairs(extra_data.navigation_item_ids) do
      if item_id ~= nil then
        table.insert(self._navigation_item_ids, item_id)
      end
    end
  elseif new_enter_type ~= codex_module.codex_page_enter_type.codex_page_switch then
    self._navigation_item_ids = nil
  end
  if self._enter_type == codex_module.codex_page_enter_type.codex_search and new_enter_type == codex_module.codex_page_enter_type.item_detail_dialog then
    self:_close_search_result_page()
    self._enter_type = new_enter_type
    self._from_search_navigation = true
  else
    self._enter_type = self._enter_type or new_enter_type
  end
  self._curr_enter_type = new_enter_type
  self.item_data = item_data
  self._sub_type_controller = codex_module:get_sub_type_controller(self.item_data.Type, self.item_data.SubType)
  self.group_index, self.sequence = self._sub_type_controller:get_group_sequence_by_id(extra_data.item_id)
  if self.group_index == 0 or self.sequence == 0 then
    return
  end
  self._is_unlocked = self.item_data.IsUnlocked
  self._unlock_level = self._sub_type_controller:get_sub_type_level()
  return true
end

function M:_close_search_result_page()
  local result_page = UIManagerInstance:get_window_by_class("UI/Codex/Search/CodexSearchResultPage")
  if result_page then
    result_page:close_self()
  end
end

function M:_is_search_mode()
  return self._enter_type == codex_module.codex_page_enter_type.codex_search
end

function M:_refresh_nav_buttons()
  local hide = self:_is_search_mode() or self._navigation_item_ids ~= nil and #self._navigation_item_ids <= 1
  if not_null(self._btn_left) then
    UIUtil.set_active(self._btn_left, not hide)
  end
  if not_null(self._btn_right) then
    UIUtil.set_active(self._btn_right, not hide)
  end
  if not_null(self._btn_open_search) then
    UIUtil.set_active(self._btn_open_search, not hide)
  end
  if not_null(self._btn_search) then
    UIUtil.set_active(self._btn_search, not hide)
  end
end

function M:_refresh_page()
  self:_refresh_model_and_background()
  self:_refresh_nav_buttons()
  self:_refresh_topic()
  self:refresh_topic_tog_red_point()
  self.creature_info_panel:refresh(self.item_data, self.sequence)
  if codex_module:is_new_item(self.item_data.IdCfg.id) then
    red_point_module:record_with_id(codex_module.red_point_type_data, self.item_data.IdCfg.id)
    lua_event_module:send_event(lua_event_module.event_type.on_record_codex_item_red_point, self.item_data.IdCfg.id)
  end
end

function M:refresh_topic_tog_red_point()
  if codex_module:is_reward_item(self.item_data.IdCfg.id) then
    self._red_point_collection:ShowRedPoint(RedPointType.WeakRP)
  else
    self._red_point_collection:ShowRedPoint(RedPointType.None)
  end
end

function M:_refresh_topic()
  if self:_no_topic() then
    UIUtil.set_active(self._btn_collection, false)
  else
    local has_medal, icon = self:get_topic_reward_icon()
    if has_medal then
      self._collection_state_control_lock:SetState(topic_state.unlocked)
      UIUtil.set_image(self._img_icon_collection, icon, self:get_load_proxy())
    else
      self._collection_state_control_lock:SetState(topic_state.locked)
    end
  end
end

function M:get_topic_reward_icon()
  if is_null(self.item_data) or not self.item_data.IsUnlocked then
    return false, nil
  end
  if codex_module:is_package_sub_type(self.item_data.SubType) then
    return false, nil
  end
  if not self.item_data.HasTopic then
    return false, nil
  end
  local sub_type_ctrl = codex_module:get_sub_type_controller(self.item_data.Type, self.item_data.SubType)
  if not sub_type_ctrl or sub_type_ctrl:get_sub_type_level() < 2 then
    return false, nil
  end
  local medal_statics = codex_module:get_medal_statics_by_data(self.item_data.ServerData)
  local medal_list = self.item_data.ServerData.Topic.MedalList
  local all_count = medal_list.Count
  for i = medal_list.Count - 1, 0, -1 do
    local medal_data = medal_list[i]
    if medal_statics[medal_data.Level] == 1 then
      local is_highest = i + 1 == all_count
      local task_rank_cfg = codex_module:get_task_rank_cfg_by_medal_level(i + 1, is_highest)
      return true, task_rank_cfg.icon
    end
  end
  return false, nil
end

function M:_no_topic()
  return self.item_data.Type == CodexDataType.Furniture or self._unlock_level < 2
end

function M:_refresh_model_and_background()
  if self._is_unlocked then
    if codex_module:is_package_sub_type(self.item_data.SubType) then
      ModelPreviewManagerIns:hide()
      self._model_preview_token = nil
      UIUtil.set_active(self._trans_icon_lock, false)
    else
      UIUtil.set_active(self._trans_icon_lock, false)
      local color_variant_id = codex_module:get_creature_preview_color_variant_id(self.item_data)
      self._model_preview_token = ModelPreviewManagerIns:show_item_by_id(self._trans_model, self.item_data.IdCfg.id, nil, {
        color_variant_id = color_variant_id,
        view_name = self.__cname
      })
    end
  else
    if codex_module:is_package_sub_type(self.item_data.SubType) then
      UIUtil.set_active(self._trans_icon_lock, false)
    else
      UIUtil.set_image(self._img_icon_lock, self.item_data.ItemCfg.tooltableicon, self:get_load_proxy())
      local codex_cfg = ExcelDataUtil.get_value(typeof(BCodexCfg), self.item_data.IdCfg.id)
      local scale = 1
      if is_null(codex_cfg) or codex_cfg.unlockiconscale == nil then
        scale = 1
      else
        scale = codex_cfg.unlockiconscale > 0 and codex_cfg.unlockiconscale or 1
      end
      self._img_icon_lock.transform.localScale = Vector3(scale, scale, scale)
      UIUtil.set_active(self._trans_icon_lock, true)
    end
    ModelPreviewManagerIns:hide()
    self._model_preview_token = nil
  end
end

function M:close_self()
  if not self.item_data then
    UIManagerInstance:close(self.guid)
    return
  end
  local strategy = codex_module:get_type_view_strategy(self.item_data.Type)
  local type_page_class = strategy:get_type_page_class()
  local window = UIManagerInstance:get_window_by_class(type_page_class)
  local focus_item_id = self.item_data.IdCfg and self.item_data.IdCfg.id or nil
  if window then
    window:set_extra_data({
      type = self.item_data.Type,
      sub_type = self.item_data.SubType,
      focus_item_id = focus_item_id
    })
  elseif self._from_search_navigation then
    UIManagerInstance:close(self.guid)
    UIManagerInstance:open(type_page_class, {
      type = self.item_data.Type,
      sub_type = self.item_data.SubType,
      focus_item_id = focus_item_id
    })
    return
  end
  UIManagerInstance:close(self.guid)
end

return M
