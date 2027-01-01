local M = G.Class("DIYRecipeInfoPage", G.UIWindow)
local base = G.UIWindow
local material_scroll_item_class_name = "UI/ToolTableView/ToolTableMaterialScrollItem"
local recipe_track_type = tracking_module.track_type.feature
local recipe_source_type = tracking_module.data_source_type.recipe
local make_state = {not_made = 0, made = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Recipe/DIYRecipeInfoPageTest"
  self.config.type = EUIType.Page
  self.config.wait_previous_window_hide_until_show = true
  self.config.scene_prefab_path = "Scene/Map/4_UI/SceneMap_UI_Recipe"
  self._is_close = false
  self._is_change = false
  self._cur_recipe = nil
  self._cur_recipe_cfg = nil
  self._cur_show_ids = nil
  self._obj_bg = nil
  self._index = 0
  self._material_items = {}
  self._is_make = false
  self._remain_make_num = nil
  self._cur_model_item_id = nil
end

function M:on_create()
  base.on_create(self)
  local material_item = self:add_panel(material_scroll_item_class_name, self._materials_item_temp_obj)
  table.insert(self._material_items, material_item)
  self:_add_btn_listener()
end

function M:on_enable()
  self._init_like = false
  base.on_enable(self)
  if not self:get_extra_data() then
    return
  end
  self:set_extra_data(false)
  self._show_item_anim = true
  self._is_close = false
  self._make_num = 1
  if self._is_make then
    self._is_make = false
  end
  UIUtil.set_active(self._trans_make, recipe_module.is_tool_table)
  UIUtil.set_active(self._txt_make_tip, not recipe_module.is_tool_table)
  self:_refresh_data()
  self:_refresh_ui()
  self:_set_slider_max_num()
end

function M:on_disable()
  base.on_disable(self)
  if self._is_make then
    return
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.recipe_data_change, function(recipe_id)
    self:_refresh_data()
    self:_refresh_like_ui()
    if self._cur_recipe.IsLike then
      UIUtil.show_tips_by_text_id("DIYRecipeItem_Like")
    else
      UIUtil.show_tips_by_text_id("DIYRecipeItem_Dislike")
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.recipe_make_success, function(success)
    self._is_make = false
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_set_slider_max_num()
  self._max_make_num = 99
  self._can_make = true
  self._remain_make_num = nil
  if self._current_recipe_material_data ~= nil then
    for i = 1, #self._current_recipe_material_data do
      local need_num = self._current_recipe_material_data[i].need_num
      local has_num = self._current_recipe_material_data[i].has_num
      local can_make_num = math.floor(has_num / need_num)
      if can_make_num < self._max_make_num then
        self._max_make_num = can_make_num
      end
      if need_num > has_num then
        self._can_make = false
      end
    end
  end
  local remain = recipe_module:get_remain_make_count(recipe_module:get_cur_recipe_id())
  if remain ~= nil then
    self._remain_make_num = remain
    self._max_make_num = math.min(self._max_make_num, remain)
    if remain <= 0 then
      self._can_make = false
    end
  end
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    self._btn_make.interactable = self._can_make
  end)
  if self._max_make_num < 1 then
    self._max_make_num = 1
  end
  if self._max_make_num > 99 then
    self._max_make_num = 99
  end
  self._slider.minValue = 1
  self._slider.maxValue = self._max_make_num
  UIUtil.set_active(self._trans_make, recipe_module.is_tool_table)
  UIUtil.set_active(self._trans_slider, self._can_make)
  self._make_num = 1
  self._slider.value = 1
  self._slider:SetDirection(0, false)
  self:_change_make_num()
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._tog_like, function()
    self:_on_tog_like()
  end)
  self:bind_callback(self._btn_right, function()
    self:_on_btn_right_click()
    self:_set_slider_max_num()
  end)
  self:bind_callback(self._btn_left, function()
    self:_on_btn_left_click()
    self:_set_slider_max_num()
  end)
  self:bind_callback(self._btn_make, function()
    self:_on_btn_make_click()
  end)
  self:bind_callback(self._btn_show_info, function()
    item_module:open_item_info_dialog(self._cur_recipe_cfg.targetCfg.id, 0)
  end)
  self:bind_callback(self._btn_add, pack(self, M._on_btn_add_click))
  self:bind_callback(self._btn_sub, pack(self, M._on_btn_sub_click))
  self:bind_callback(self._slider, pack(self, M._on_slider_value_changed))
  if not_null(self._tog_target) then
    self:bind_callback(self._tog_target, pack(self, M._on_tog_target))
  end
  if not_null(self._btn_delete_target) then
    self:bind_callback(self._btn_delete_target, pack(self, M._on_btn_delete_target))
  end
  self.binder:BindViewCallback(self._raw_trans, EventTriggerType.PointerDown, pack(self, M._on_pointer_down))
  self.binder:BindViewCallback(self._raw_trans, EventTriggerType.PointerUp, pack(self, M._on_pointer_up))
  self.binder:BindViewCallback(self._raw_trans, EventTriggerType.Drag, pack(self, M._on_drag))
end

function M:_on_btn_make_click()
  if not self._can_make then
    return
  end
  if self._is_make then
    return
  end
  local remain = recipe_module:get_remain_make_count(recipe_module:get_cur_recipe_id())
  if remain ~= nil and (remain <= 0 or remain < self._make_num) then
    return
  end
  self:_make_callback(self._make_num)
end

function M:_on_btn_add_click()
  self._make_num = self._make_num + 1
  if self._make_num > self._max_make_num then
    self._make_num = self._max_make_num
  end
  self._slider.value = self._make_num
end

function M:_on_btn_sub_click()
  self._make_num = self._make_num - 1
  if self._make_num < 1 then
    self._make_num = 1
  end
  self._slider.value = self._make_num
end

function M:_on_slider_value_changed(value)
  self._make_num = math.max(1, math.floor(value))
  self:_change_make_num()
end

function M:_on_btn_target()
  local id = recipe_module:get_cur_recipe_id()
  tracking_module:set_tracking_by_track_type(recipe_track_type, recipe_source_type, id, true, true)
  tracking_module:set_cur_track_type(tracking_module.track_type.feature)
  UIUtil.show_tips_by_text_id("Memo_SettingTacking")
end

function M:_on_btn_delete_target()
  local id = recipe_module:get_cur_recipe_id()
  tracking_module:set_tracking_by_track_type(recipe_track_type, recipe_source_type, id, false, false)
  UIUtil.show_tips_by_text_id("Memo_NoSettingTacking")
end

function M:_on_tog_target(is_on)
  if is_on then
    self:_on_btn_target()
  else
    self:_on_btn_delete_target()
  end
end

function M:_change_make_num()
  if self._remain_make_num ~= nil then
    local shown_make = self._make_num
    if self._remain_make_num <= 0 then
      shown_make = 0
    end
    UIUtil.set_text(self._txt_select, string.format("%d/%d", shown_make, self._remain_make_num))
  else
    UIUtil.set_text(self._txt_select, tostring(self._make_num))
  end
  local material_items = self._material_items or {}
  for i = 1, #material_items do
  end
  self._btn_sub.interactable = self._make_num > 1
  self._btn_add.interactable = self._make_num < self._max_make_num
end

function M:_make_callback(make_num)
  local max_num = CsPacketModuleUtil.GetPacketMaxCount()
  local cur_num = CsPacketModuleUtil.GetPacketCurCount() + make_num
  if max_num < cur_num then
    UIUtil.show_tips_by_text_id("Packet_NumIsMax_CatchInsect")
    return
  end
  local recipe_id = recipe_module:get_cur_recipe_id()
  if not recipe_id or recipe_id <= 0 then
    Logger.LogError("DIYRecipeInfoPage:_make_callback cur_recipe_id invalid, abort make_by_recipe_req")
    return
  end
  local remain = recipe_module:get_remain_make_count(recipe_id)
  if remain ~= nil and (remain <= 0 or make_num > remain) then
    return
  end
  local recipe_cfg
  if ExcelDataUtil.get_table(typeof(BRecipeCfg)) then
    recipe_cfg = ExcelDataUtil.get_value(typeof(BRecipeCfg), recipe_id)
  end
  if is_null(recipe_cfg) then
    Logger.LogError("DIYRecipeInfoPage:_make_callback recipe cfg nil, abort make_by_recipe_req, recipe_id=" .. tostring(recipe_id))
    return
  end
  self._is_make = true
  item_module:make_by_recipe_req(recipe_id, make_num)
  item_module:set_cur_make_item_num(make_num)
  item_module:set_cur_make_item_id(recipe_cfg.itemid)
  local finish_done = false
  
  local function make_action()
    finish_done = true
    item_module:set_cur_make_item_id(recipe_cfg.itemid)
    item_module:set_cur_make_item_num(make_num)
    local finish_page = UIManagerInstance:get_window_by_class("UI/Item/MakeItemFinishInfo")
    if finish_page == nil then
      finish_page = UIManagerInstance:is_show("UI/Item/MakeItemFinishInfo")
    end
    if finish_page ~= nil and finish_page.try_reveal_after_cutscene then
      finish_page._pending_reveal_after_cutscene = true
      finish_page:try_reveal_after_cutscene()
    end
  end
  
  local function on_cs_play()
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if finish_done then
        return
      end
      CsBlackScreenManagerUtil.CloseBlackScreen()
    end)
  end
  
  InputManagerIns:lock_input(input_lock_from.Common)
  InputManagerIns:unlock_input(input_lock_from.Common)
  local cover_color = Color.black
  cover_color.a = 1
  CsBlackScreenManagerUtil.ShowBlackScreen(0, cover_color)
  CsBlackScreenManagerUtil.WhenViewReady(function()
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self._cur_model_item_id = nil
      ModelPreviewManagerIns:hide()
      recipe_module:close_recipe_info_page()
      UIManagerInstance:open("UI/Item/MakeItemFinishInfo")
      CsUIUtil.ShowToolTableCutscene(make_action, false, on_cs_play)
    end)
  end)
end

function M:_on_btn_close_click()
  self._is_close = true
  if recipe_module.is_tool_table then
    GameplayUtilities.Furniture.BroadcastToolTableFinished()
  end
  UIManagerInstance:close(self.guid)
  self._cur_model_item_id = nil
  ModelPreviewManagerIns:hide()
  lua_event_module:send_event(lua_event_module.event_type.diy_hand_book_recipe_red_point_refresh)
end

function M:_on_tog_like()
  CsRecipeManagerUtil.ChangeLikeRecipeReq(recipe_module:get_cur_recipe_id())
end

function M:_on_btn_right_click()
  if self._index >= #self._cur_show_ids then
    return
  end
  self._index = self._index + 1
  local recipe_id = self._cur_show_ids[self._index]
  recipe_module:set_cur_recipe_id(recipe_id)
  if red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_card_book, recipe_id) then
    red_point_module:delete_record_with_id(red_point_module.red_point_type.diy_card_book, recipe_id)
  end
  self:_refresh_data(true)
  self:_refresh_ui()
end

function M:_on_btn_left_click()
  if self._index <= 1 then
    return
  end
  self._index = self._index - 1
  local recipe_id = self._cur_show_ids[self._index]
  recipe_module:set_cur_recipe_id(recipe_id)
  if red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_card_book, recipe_id) then
    red_point_module:delete_record_with_id(red_point_module.red_point_type.diy_card_book, recipe_id)
  end
  self:_refresh_data(true)
  self:_refresh_ui()
end

function M:_refresh_data(is_btn_cut)
  local id = recipe_module:get_cur_recipe_id()
  if not id or id <= 0 then
    local fallback_ids = recipe_module:get_cur_show_recipe_ids()
    local index = recipe_module:get_cur_recipe_index()
    if fallback_ids and 0 < #fallback_ids and index and 0 < index and index <= #fallback_ids then
      id = fallback_ids[index]
    end
    if not id or id <= 0 then
      Logger.LogError(string.format("DIYRecipeInfoPage:_refresh_data cur_recipe_id invalid, abort. show_ids_count=%s, index=%s", tostring(fallback_ids and #fallback_ids or 0), tostring(index)))
      return
    end
    recipe_module:set_cur_recipe_id(id)
    Logger.LogWarning(string.format("DIYRecipeInfoPage:_refresh_data cur_recipe_id invalid, fallback to id=%s by index=%s", tostring(id), tostring(index)))
  end
  self._cur_recipe = recipe_module:get_recipe_data_by_id(id)
  local recipe_cfg = recipe_module:get_recipe_cfg_by_id(id)
  if is_null(recipe_cfg) then
    Logger.LogError("DIYRecipeInfoPage:_refresh_data recipe_cfg nil, id=" .. tostring(id))
    return
  end
  local item_cfg = item_module:get_cfg_by_id(recipe_cfg.itemid)
  if is_null(item_cfg) then
    Logger.LogError("DIYRecipeInfoPage:_refresh_data item_cfg nil, itemid=" .. tostring(recipe_cfg.itemid))
    return
  end
  self._rank_ui_state_group:SetState(item_cfg.rank)
  self._is_change = self._cur_recipe_cfg == nil or recipe_module:get_group_id_by_recipe_cfg(self._cur_recipe_cfg) ~= recipe_module:get_group_id_by_recipe_cfg(recipe_cfg)
  self._cur_recipe_cfg = recipe_cfg
  self:_build_material_data(self._cur_recipe_cfg)
  if not is_btn_cut then
    self._cur_show_ids = recipe_module:get_cur_show_recipe_ids()
    local recipe_id, index = table.find(self._cur_show_ids, function(index)
      return index == id
    end)
    self._index = index or 0
  end
end

function M:_build_material_data(recipe_cfg)
  self._current_recipe_material_data = nil
  local is_tag = false
  if recipe_cfg then
    local data = recipe_cfg
    is_tag = data.recipetype == 1
    for i = 1, 5 do
      if data["itemid" .. i] and data["itemnum" .. i] or data["itemtag" .. i] and data["tagnum" .. i] then
        if self._current_recipe_material_data == nil then
          self._current_recipe_material_data = {}
        end
        local id = data["itemid" .. i]
        local num = 0
        if is_tag then
          num = data["tagnum" .. i]
        else
          num = data["itemnum" .. i]
        end
        local tag = data["itemtag" .. i]
        if (id ~= 0 or not_null(tag)) and num ~= 0 then
          local material = {}
          local has_num = 0
          if is_tag then
            has_num = back_bag_module:get_item_num_by_tag(tag)
          else
            has_num = back_bag_module:get_item_num(tonumber(id))
          end
          material.item_id = id
          material.tag = tag
          material.need_num = num
          material.has_num = has_num
          material.is_tag = is_tag
          table.insert(self._current_recipe_material_data, material)
        end
      end
    end
  end
end

function M:_refresh_ui()
  if self._cur_recipe == nil then
    return
  end
  if recipe_module:get_recipe_is_new(recipe_module:get_cur_recipe_id()) then
    CsRecipeManagerUtil.SetRecipeNewState(recipe_module:get_cur_recipe_id())
  end
  self:_set_ui()
end

function M:_set_ui()
  local show_item_call_back
  if self._show_item_anim then
    function show_item_call_back(guid)
      if guid == nil or guid == 0 then
        return
      end
      ModelPreviewManagerIns:play_pop_in(0.15)
    end
    
    self._show_item_anim = false
  end
  local item_id = self._cur_recipe_cfg.itemid
  if self._cur_model_item_id ~= item_id or show_item_call_back ~= nil then
    self._cur_model_item_id = item_id
    ModelPreviewManagerIns:show_item_by_id(self._raw_trans, item_id, show_item_call_back, {
      view_name = self.__cname
    })
  end
  UIUtil.set_text(self._txt_item_name, self._cur_recipe_cfg.targetCfg.name)
  UIUtil.set_text(self._txt_has_num, item_module:get_item_total_num_by_cfg_id(self._cur_recipe_cfg.itemid))
  local set_cfg = recipe_module:get_group_item_cfg_by_id(recipe_module:get_group_id_by_recipe_cfg(self._cur_recipe_cfg))
  UIUtil.set_active(self._trans_type, set_cfg ~= nil)
  if set_cfg ~= nil then
    UIUtil.set_text(self._txt_suit_name, set_cfg.name)
  end
  self:_refresh_item_size_ui(self._cur_recipe_cfg.itemid)
  self:_refresh_mat_item()
  self:_refresh_right_and_left_btn_show_state()
  self:_refresh_target_btn_state()
  self:_refresh_like_ui()
  self:_refresh_make_state()
end

function M:_refresh_make_state()
  local state_group = self:_get_state_group_make()
  if state_group == nil then
    return
  end
  local recipe_id = recipe_module:get_cur_recipe_id()
  local is_made = recipe_id ~= nil and 0 < recipe_id and red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_card_book, recipe_id * 10) or false
  state_group:SetState(is_made and make_state.made or make_state.not_made)
end

function M:_get_state_group_make()
  if self._state_group_make_cmpt ~= nil then
    return self._state_group_make_cmpt
  end
  if is_null(self._state_group_make) then
    return nil
  end
  if self._state_group_make.SetState ~= nil then
    self._state_group_make_cmpt = self._state_group_make
  else
    local cmpt = self._state_group_make:GetComponent(typeof(UIStateChangeGroup))
    if is_null(cmpt) then
      Logger.LogError("DIYRecipeInfoPage:_get_state_group_make UIStateChangeGroup not found")
      return nil
    end
    self._state_group_make_cmpt = cmpt
  end
  return self._state_group_make_cmpt
end

function M:_refresh_like_ui()
  if is_null(self._tog_like) then
    return
  end
  self._tog_like:SetIsOnWithoutNotify(self._cur_recipe ~= nil and self._cur_recipe.IsLike or false)
end

function M:_refresh_item_size_ui(item_id)
  local size_x, size_z = 0, 0
  local entity_cfg = item_id and 0 < item_id and BEntityCfg.GetConfig(item_id) or nil
  if not is_null(entity_cfg) then
    size_x = math.max(entity_cfg.sizex, 2.0)
    size_z = math.max(entity_cfg.sizez, 2.0)
  end
  local grid_x, grid_z = size_x / 2, size_z / 2
  UIUtil.set_text(self._txt_size, string.format("%0.1fx%0.1f", grid_x, grid_z))
  if not is_null(self._trans_size_icon) then
    self._trans_size_icon.localScale = Vector3(math.min(grid_x, 3), math.min(grid_z, 3), 1)
  end
end

function M:_refresh_mat_item()
  local material_items = self._material_items
  for i = 1, #material_items do
    material_items[i]:set_active(false)
  end
  if self._current_recipe_material_data then
    for i = 1, #self._current_recipe_material_data do
      local item
      if i > #material_items then
        local obj = UIUtil.load_prefab_set_parent(self._materials_item_temp_obj, self._materials_scroll_content_tr)
        item = self:add_panel(material_scroll_item_class_name, obj)
        table.insert(material_items, item)
      else
        item = self._material_items[i]
      end
      item:set_load_proxy(self:get_load_proxy())
      item:set_extra_data(self._current_recipe_material_data[i])
      item:refresh(1)
    end
  end
end

function M:_refresh_right_and_left_btn_show_state()
  UIUtil.set_active(self._btn_left, self._index and self._index > 1)
  UIUtil.set_active(self._btn_right, self._index and self._index < #self._cur_show_ids)
end

function M:_refresh_target_btn_state()
  local is_tracking = self:_is_tracking_curr_recipe()
  if not_null(self._tog_target) then
    self._tog_target:SetIsOnWithoutNotify(is_tracking)
  end
  if not_null(self._btn_delete_target) then
    UIUtil.set_active(self._btn_delete_target, is_tracking)
  end
  if not_null(self._btn_target) then
    UIUtil.set_active(self._btn_target, not is_tracking)
  end
end

function M:_is_tracking_curr_recipe()
  local recipe_id = recipe_module:get_cur_recipe_id()
  return tracking_module:is_tracking_by_track_type(recipe_track_type, recipe_source_type, recipe_id)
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

return M
