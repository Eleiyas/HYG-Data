local M = G.Class("ItemDetailPage", G.UIWindow)
local base = G.UIWindow
local detail_topic_panel_class = "UI/Codex/DetailPage/DetailTopicPanel"
local type_to_panel_maps = {
  [CodexDataType.Creature] = "UI/Codex/DetailPage/Creature/DetailCreaturePanel",
  [CodexDataType.Furniture] = "UI/Codex/DetailPage/Furniture/DetailFurniturePanel",
  [CodexDataType.Cloth] = "UI/Codex/DetailPage/Cloth/DetailClothPanel"
}
local sub_type_to_panel_maps = {
  [CodexDataSubType.FurniturePackage] = "UI/Codex/DetailPage/DetailPackagePanel",
  [CodexDataSubType.ClothPackage] = "UI/Codex/DetailPage/DetailPackagePanel"
}
local model_scale_speed = 0.02

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Codex/CodexInfoPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self.item_data = nil
  self.group_index = 0
  self.sequence = 0
  self._is_unlocked = false
  self._sub_type_controller = nil
  self._unlock_level = 0
  self._enter_type = nil
  self._curr_enter_type = nil
  self._info_panels = {}
  self._topic_panel = nil
  self._cur_info_panel = nil
  self._quality_star_objs = {}
  self.items = {}
  self.all_items = {}
end

function M:on_create()
  base.on_create(self)
  self._item_objs = {
    [codex_module.detail_item_type.title] = self._trans_tag_title,
    [codex_module.detail_item_type.normal_info] = self._trans_tag_normal,
    [codex_module.detail_item_type.material_info] = self._trans_tag_material,
    [codex_module.detail_item_type.group_info] = self._trans_tag_group,
    [codex_module.detail_item_type.obtain_info] = self._trans_tag_obtain,
    [codex_module.detail_item_type.reward_info] = self._trans_tag_reward,
    [codex_module.detail_item_type.museum_info] = self._trans_tag_museum,
    [codex_module.detail_item_type.chain_info] = self._trans_tag_chain,
    [codex_module.detail_item_type.space] = self._trans_tag_space,
    [codex_module.detail_item_type.topic_quest] = self._trans_tag_topic_quest,
    [codex_module.detail_item_type.topic_reward] = self._trans_tag_topic_reward
  }
  self._topic_panel = self:add_panel(detail_topic_panel_class, self._trans_creature_collection)
  self._topic_panel:hide()
  self:_add_ui_listener()
  self:_init_quality_star_objs()
  self:_init_scale_controller()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  BGSceneManagerIns:show()
  self:refresh()
end

function M:on_disable()
  base.on_disable(self)
  BGSceneManagerIns:hide()
  self._enter_type = nil
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.MouseScroll, M._on_mouse_scroll)
end

function M:close_self()
  local strategy = codex_module:get_type_view_strategy(self.item_data.Type)
  local window = UIManagerInstance:get_window_by_class(strategy:get_type_page_class())
  if window then
    window:set_extra_data({
      type = self.item_data.Type,
      sub_type = self.item_data.SubType
    })
  end
  self._tog_info.isOn = true
  UIManagerInstance:close(self.guid)
end

function M:_on_mouse_scroll(action)
  if is_null(self._scale_ctrl) then
    return
  end
  local var = InputManagerIns:get_axis(ActionType.Act.MouseScroll)
  if is_null(var) then
    return
  end
  local speed = 0 <= var and model_scale_speed or -model_scale_speed
  self._scale_ctrl:OnScrollInput(speed)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_left, pack(self, M._on_btn_left))
  self:bind_callback(self._btn_right, pack(self, M._on_btn_right))
  self:bind_callback(self._tog_info, pack(self, M._on_tog_info))
  self:bind_callback(self._tog_collection, pack(self, M._on_tog_collection))
  self.binder:BindViewCallback(self._trans_model, EventTriggerType.PointerDown, pack(self, M._on_pointer_down))
  self.binder:BindViewCallback(self._trans_model, EventTriggerType.PointerUp, pack(self, M._on_pointer_up))
  self.binder:BindViewCallback(self._trans_model, EventTriggerType.Drag, pack(self, M._on_drag))
end

function M:_on_btn_left()
  if self._sub_type_controller == nil then
    return
  end
  local group_index, prev_seq = self._sub_type_controller:get_prev_group_sequence(self.group_index, self.sequence)
  local prev_data = self._sub_type_controller:get_data_by_group_sequence(group_index, prev_seq)
  if is_null(prev_data) then
    return
  end
  local data = {
    item_id = prev_data.IdCfg.id,
    enter_type = codex_module.codex_page_enter_type.codex_page_switch
  }
  if self:_init_data(data) then
    self:_refresh_page()
  end
end

function M:_on_btn_right()
  if self._sub_type_controller == nil then
    return
  end
  local group_index, next_seq = self._sub_type_controller:get_next_group_sequence(self.group_index, self.sequence)
  local next_data = self._sub_type_controller:get_data_by_group_sequence(group_index, next_seq)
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

function M:_on_tog_info(is_on)
  if is_on then
    self._cur_info_panel:show()
    self._cur_info_panel:refresh(self.item_data)
  else
    self._cur_info_panel:hide()
  end
end

function M:_on_tog_collection(is_on)
  if is_on then
    self._topic_panel:show()
    self._topic_panel:refresh(self.item_data)
  else
    self._topic_panel:hide()
  end
end

function M:_on_pointer_down(evt)
  ModelPreviewManagerIns:on_pointer_down_on_model(evt)
end

function M:_on_drag(evt)
  ModelPreviewManagerIns:on_drag_model(evt)
end

function M:_on_pointer_up(evt)
  ModelPreviewManagerIns:on_pointer_up_on_model(evt)
end

function M:_init_quality_star_objs()
  local children_count = self._trans_star_parent.childCount
  for i = 0, children_count - 1 do
    local child_obj = self._trans_star_parent:GetChild(i)
    table.insert(self._quality_star_objs, child_obj.transform)
  end
end

function M:_init_scale_controller()
  if is_null(self._scale_ctrl) then
    return
  end
  self._scale_ctrl:Initialize(pack(M, self._on_scale))
end

function M:_on_scale(delta)
  local ratio = codex_module:get_model_scale_cfg()
  ModelPreviewManagerIns:scale_model_parent(delta, ratio[2], ratio[1])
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
  self._enter_type = self._enter_type or extra_data.enter_type
  self._curr_enter_type = extra_data.enter_type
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

function M:_refresh_page()
  self:_refresh_model_and_background()
  self:_refresh_basic_info()
  self:_refresh_info_panel()
  self:_show_right_panel()
  if codex_module:is_new_item(self.item_data.IdCfg.id) then
    red_point_module:record_with_id(codex_module.red_point_type_data, self.item_data.IdCfg.id)
  end
end

function M:_show_right_panel()
  if self:_no_topic() then
    UIUtil.set_active(self._trans_tog_collection, false)
    UIUtil.set_active(self._tog_info, false)
    self._collection_state_control_lock:SetState(1)
    self:_show_info_panel()
  else
    self:_refresh_topic_panel()
    UIUtil.set_active(self._trans_tog_collection, true)
    UIUtil.set_active(self._tog_info, true)
    self._collection_state_control_lock:SetState(0)
    if self._tog_info.isOn or self._curr_enter_type ~= codex_module.codex_page_enter_type.codex_page_switch then
      self:_show_info_panel()
    else
      self:_show_topic_panel()
    end
  end
end

function M:_no_topic()
  return self.item_data.Type == CodexDataType.Furniture or self._unlock_level < 2
end

function M:_show_info_panel()
  self._cur_info_panel:show()
  self._cur_info_panel:refresh(self.item_data)
  if self._topic_panel ~= nil then
    self._topic_panel:hide()
  end
  self._tog_info.isOn = true
  self._tog_collection.isOn = false
end

function M:_show_topic_panel()
  self._cur_info_panel:hide()
  if self._topic_panel ~= nil then
    self._topic_panel:show()
    self._topic_panel:refresh(self.item_data)
  end
  self._tog_info.isOn = false
  self._tog_collection.isOn = true
end

function M:_refresh_model_and_background()
  if self._is_unlocked then
    if codex_module:is_package_sub_type(self.item_data.SubType) then
      ModelPreviewManagerIns:hide()
      UIUtil.set_active(self._trans_icon_lock, false)
      UIUtil.set_active(self._raw_trans, true)
      UIUtil.set_image(self._img_item_icon, self.item_data.ItemCfg.setpic, self:get_load_proxy())
      UIUtil.set_image_color(self._img_item_icon, Color(1, 1, 1, 1))
    else
      UIUtil.set_active(self._raw_trans, false)
      UIUtil.set_active(self._trans_icon_lock, false)
      ModelPreviewManagerIns:show_item_by_id(self._trans_model, self.item_data.IdCfg.id, nil, {
        view_name = self.__cname
      })
    end
  else
    if codex_module:is_package_sub_type(self.item_data.SubType) then
      UIUtil.set_image(self._img_item_icon, self.item_data.ItemCfg.setpic, self:get_load_proxy())
      UIUtil.set_image_color(self._img_item_icon, codex_module:get_sub_type_lock_icon_color(self.item_data.SubType))
      UIUtil.set_active(self._raw_trans, true)
      UIUtil.set_active(self._trans_icon_lock, false)
    else
      UIUtil.set_image(self._img_icon_lock, self.item_data.ItemCfg.tooltableicon, self:get_load_proxy())
      UIUtil.set_image_color(self._img_icon_lock, codex_module:get_sub_type_lock_icon_color(self.item_data.SubType))
      UIUtil.set_active(self._trans_icon_lock, true)
      UIUtil.set_active(self._raw_trans, false)
    end
    ModelPreviewManagerIns:hide()
  end
  UIUtil.set_active(self._obj_outline, codex_module:is_package_sub_type(self.item_data.SubType))
end

function M:_need_play_atl()
  return self.item_data.Type == CodexDataType.Creature
end

function M:_refresh_basic_info()
  if self._is_unlocked then
    self._ui_state_group:SetState(0)
    self:_set_collection_time()
    self:_set_quality()
    self:_set_unlock_sequence()
    self:_set_name()
    self:_set_grid_size()
    self:_set_not_found()
    self:_set_size()
    self:_set_description()
    self:_set_red_point()
  else
    self._ui_state_group:SetState(1)
    self:_set_lock_sequence()
    self:_set_lock_name()
  end
end

function M:_refresh_info_panel()
  local panel_path = self:_get_panel_path()
  local cls = self._info_panels[panel_path]
  if cls == nil then
    local obj = UIUtil.load_prefab_set_parent(self._obj_content, self._trans_viewport)
    cls = self:add_panel(panel_path, obj)
    self._info_panels[panel_path] = cls
  end
  if self._cur_info_panel ~= nil then
    self._cur_info_panel:hide()
  end
  cls:refresh(self.item_data)
  self._cur_info_panel = cls
  if self._detail_scroll_view.content ~= cls.rect_trans then
    self._detail_scroll_view.content = cls.rect_trans
  end
end

function M:_refresh_topic_panel()
  if self._topic_panel == nil then
    self._topic_panel = self:add_panel(detail_topic_panel_class, self._trans_creature_collection)
  end
  if self._topic_panel ~= nil and self._topic_panel.is_active then
    self._topic_panel:refresh(self.item_data)
  end
  self._topic_panel:hide()
end

function M:_get_panel_path()
  local panel_path = sub_type_to_panel_maps[self.item_data.SubType]
  if panel_path == nil then
    panel_path = type_to_panel_maps[self.item_data.Type]
  end
  return panel_path
end

function M:_set_collection_time()
  local timestamp = self.item_data.ServerData.UnlockTime
  if codex_module:is_package_sub_type(self.item_data.SubType) then
    timestamp = self.item_data.ServerData.Suite.CompleteTime
  end
  if timestamp == 0 then
    UIUtil.set_active(self._trans_collection_date, false)
    return
  end
  local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(timestamp)
  UIUtil.set_text(self._txt_collection_date, TextMapFormatUtil.FormatDateYMD(date_time))
  UIUtil.set_active(self._trans_collection_date, true)
end

function M:_set_quality()
  self._rank_ui_state_group:SetState(self.item_data.ItemCfg.rank)
  if self:_need_hide_stars() then
    UIUtil.set_active(self._trans_star_parent, false)
  else
    local max_stars = self.item_data.ServerData.Creature.MaxStars
    for i = 1, #self._quality_star_objs do
      UIUtil.set_active(self._quality_star_objs[i], i <= max_stars)
    end
    UIUtil.set_active(self._trans_star_parent, true)
  end
end

function M:_need_hide_stars()
  return self.item_data.Type == CodexDataType.Furniture or self.item_data.Type == CodexDataType.Cloth
end

function M:_set_unlock_sequence()
  local sequence = self.sequence
  if sequence == nil then
    return
  end
  local seq_str = string.format("%03d", sequence)
  UIUtil.set_text(self._txt_num, seq_str)
end

function M:_set_lock_sequence()
  local sequence = self.sequence
  if sequence == nil then
    return
  end
  local seq_str = string.format("%03d", sequence)
  UIUtil.set_text(self._txt_lock_num, seq_str)
end

function M:_set_name()
  UIUtil.set_text(self._txt_item_name, self.item_data.IdCfg.name)
end

function M:_set_lock_name()
  if self:_need_show_name_when_lock() then
    UIUtil.set_text(self._txt_lock_name, self.item_data.IdCfg.name)
  else
    UIUtil.set_text(self._txt_lock_name, "???")
  end
end

function M:_need_show_name_when_lock()
  return self.item_data.Type == CodexDataType.Furniture or self.item_data.Type == CodexDataType.Cloth
end

function M:_set_grid_size()
  if self:_need_show_grid_size() then
    UIUtil.set_active(self._trans_info_grid, true)
    local size_str = string.format("%s%s%s", TextMapFormatUtil.FormatDecimal(self.item_data.EntityCfg.sizex / 2, 1), TextMapFormatUtil.GetMultiplySign(), TextMapFormatUtil.FormatDecimal(self.item_data.EntityCfg.sizez / 2, 1))
    UIUtil.set_text(self._txt_num_grid, size_str)
  else
    UIUtil.set_active(self._trans_info_grid, false)
  end
end

function M:_need_show_grid_size()
  return self.item_data.Type == CodexDataType.Furniture and self.item_data.SubType ~= CodexDataSubType.FurniturePackage
end

function M:_set_not_found()
  if self._is_unlocked then
    UIUtil.set_active(self._trans_info_notfound, false)
  else
    UIUtil.set_active(self._trans_info_notfound, true)
  end
end

function M:_set_size()
  if not self:_need_show_size() then
    UIUtil.set_active(self._trans_info_size, false)
    return
  end
  UIUtil.set_active(self._trans_info_size, true)
  local unit_text = UIUtil.get_text_by_id("Codex_SizeCM")
  UIUtil.set_text(self._txt_num_size, string.format("%s %s", TextMapFormatUtil.FormatDecimal(self.item_data.Size, 2), unit_text))
  if codex_module:has_creature_new_size(self.item_data.IdCfg.id) then
    self._red_point_size:ShowRedPoint(RedPointType.NewRp)
    codex_module:remove_creature_new_size(self.item_data.IdCfg.id)
  else
    self._red_point_size:ShowRedPoint(RedPointType.None)
  end
end

function M:_need_show_size()
  return self.item_data.Type == CodexDataType.Creature
end

function M:_set_description()
  local desc = self.item_data.ItemCfg.itemdescribe
  UIUtil.set_text(self._txt_detail, desc)
end

function M:_set_red_point()
end

function M:refresh_topic_tog_red_point()
  if codex_module:is_reward_item(self.item_data.IdCfg.id) then
    self._red_point_collection:ShowRedPoint(RedPointType.WeakRP)
  else
    self._red_point_collection:ShowRedPoint(RedPointType.None)
  end
end

function M:get_item(type)
  if self.items[type] == nil then
    self.items[type] = {}
  end
  local item
  if #self.items[type] > 0 then
    item = self.items[type][1]
    table.remove(self.items[type], 1)
  end
  if item == nil then
    local obj = UIUtil.load_prefab_set_parent(self._item_objs[type], self._trans_content_root)
    item = self:add_panel(codex_module.detail_item_cls[type], obj)
    if item then
      item:set_type(type)
      table.insert(self.all_items, item)
    else
      Logger.Log("图鉴item 初始化失败 type:" .. tostring(type))
    end
  end
  return item
end

function M:recycle_all()
  for _, item in ipairs(self.all_items) do
    if item then
      if not self.items[item.type] then
        self.items[item.type] = {}
      end
      table.insert(self.items[item.type], item)
    end
  end
end

function M:hide_useless_item()
  for _, item_list in pairs(self.items) do
    if item_list then
      for _, item in ipairs(item_list) do
        if item then
          item:hide()
        end
      end
    end
  end
end

return M
