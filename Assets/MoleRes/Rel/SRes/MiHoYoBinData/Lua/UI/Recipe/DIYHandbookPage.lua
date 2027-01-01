local M = G.Class("DIYHandbookPage", G.UIWindow)
local base = G.UIWindow
local diy_recipe_item_cls_name = "UI/Recipe/DIYRecipeItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Recipe/DIYHandbookPageTest"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self._is_close = false
  self._all_type_tog = nil
  self._all_recipe_id = nil
  self._all_recipe_items = nil
  self._cur_diy_ui_id = nil
  self._cur_recipe_cls = nil
  self._cur_show_ids = nil
  self._sort_panel = nil
  self._cur_sort_type = nil
  self._cur_sequence_type = nil
  self._temp_tracking_index = nil
  self._is_recipe_item_click_locked = false
end

function M:on_create()
  base.on_create(self)
  self._all_recipe_id = {}
  self:_init_sort_panel()
  self:_add_btn_listener()
  self:_init_type_tog_item()
  self._recipe_raw_data = nil
  self._ori_ids = {}
  self:set_ui_culling(self.rect_trans, 2)
end

function M:on_enable()
  base.on_enable(self)
  self._is_recipe_item_click_locked = false
  local extra_data = self:get_extra_data() or {}
  self._temp_tracking_index = extra_data.temp_tracking_index
  CsDIYToolTableModuleUtil.RefreshCurTaskFilterList()
  self:_refresh_handbook_table_ui()
  self._sort_panel:reset()
  if self._first_tog_cls ~= nil then
    self._first_tog_cls.tog.isOn = false
    self._first_tog_cls.tog.isOn = true
  end
  if not recipe_module.is_tool_table then
    self._toggle_can_make.isOn = false
    self._toggle_task.isOn = false
  end
  self._is_close = false
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.enter_diy_handbook, "EnterDiyHandbook", {})
  self:_refresh_red_point()
end

function M:on_disable()
  base.on_disable(self)
  if self._is_close then
    EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
  end
  CsGameplayUtilitiesCameraUtil.PopState("ToolTable")
  EventCenter.Broadcast(EventID.LuaSetHandBookOpenBy, 0)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.recipe_data_change, function(recipe_id)
    if self._cur_recipe_cls == nil then
      return
    end
    self._cur_recipe_cls:set_data(recipe_id)
  end)
  self:add_lua_listener(lua_event_module.event_type.diy_group_recipe, function()
    self:_refresh_red_point()
  end)
  self:add_lua_listener(lua_event_module.event_type.diy_hand_book_recipe_red_point_refresh, function()
    self:_check_recipe_red_point_state()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  self:bind_callback(self._toggle_can_make, function(is_on)
    if is_on then
      self:_sort_can_make_item(self._cur_show_ids)
      self:_refresh_ui()
    else
      self._cur_show_ids = recipe_module:sort_recipe_id(self._all_recipe_id[self._cur_diy_ui_id], self._cur_sort_type, self._cur_sequence_type, self._temp_tracking_index)
      if self._toggle_task.isOn then
        self._cur_show_ids = self:_filter_task_item(self._cur_show_ids)
      end
      self:_refresh_ui()
    end
  end)
  self:bind_callback(self._toggle_task, function(is_on)
    if is_on then
      self._cur_show_ids = self:_filter_task_item(self._cur_show_ids)
      self:_refresh_ui()
    else
      self._cur_show_ids = recipe_module:sort_recipe_id(self._all_recipe_id[self._cur_diy_ui_id], self._cur_sort_type, self._cur_sequence_type, self._temp_tracking_index)
      if self._toggle_can_make.isOn then
        self._ori_ids = table.shallow_copy(self._cur_show_ids)
        self:_sort_can_make_item(self._cur_show_ids)
      end
      self:_refresh_ui()
    end
  end)
end

function M:_gene_recipe_raw_data()
  local recipe_count_list = {}
  for _, v in pairs(self._all_recipe_id[self._cur_diy_ui_id] or {}) do
    if v ~= 0 then
      table.insert(recipe_count_list, v)
    end
  end
  self._current_recipe_raw_list = {}
  if self._recipe_raw_data == nil then
    self._recipe_raw_data = recipe_module:get_all_recipe_cfg()
  end
  local recipe_raw_list = {}
  local data_dic = dic_to_table(self._recipe_raw_data)
  local sort_id = 0
  for i = 1, #recipe_count_list do
    local recipe_data = data_dic[recipe_count_list[i]]
    if not is_null(recipe_data) then
      sort_id = recipe_data.itemid
      if item_module:is_tool(recipe_data.itemid) and 0 < back_bag_module:get_item_num(recipe_data.itemid) then
        sort_id = 1000000 + sort_id
      end
      table.insert(recipe_raw_list, {data = recipe_data, sort_id = sort_id})
      if recipe_count_list[i] == self._current_recipe_id then
        self._current_recipe_raw_data = recipe_data
      end
    end
  end
  table.sort(recipe_raw_list, function(a, b)
    return a.sort_id > b.sort_id
  end)
  for _, v in ipairs(recipe_raw_list) do
    self._current_recipe_raw_list[v.data.id] = v
  end
end

function M:_sort_can_make_item(list)
  local true_ids = {}
  local false_ids = {}
  for _, v in ipairs(list) do
    if self:check_can_make(v.id) then
      table.insert(true_ids, {
        id = v.id,
        sort_id = v.sort_id
      })
    else
      table.insert(false_ids, {
        id = v.id,
        sort_id = v.sort_id
      })
    end
  end
  for i = #list, 1, -1 do
    table.remove(list, i)
  end
  for _, item in ipairs(true_ids) do
    table.insert(list, item)
  end
end

function M:_filter_task_item(ids)
  local filterIds = {}
  for _, v in pairs(ids) do
    if CsDIYToolTableModuleUtil.IsInTask(recipe_module:get_item_id_by_recipe_id(v.id)) then
      table.insert(filterIds, v)
    end
  end
  return filterIds
end

function M:_refresh_red_point(type)
  if type ~= nil then
    self._group_red_point:ShowRedPoint(type)
    return
  end
  local red_point_type = red_point_util:diy_group_recipe_state()
  self._group_red_point:ShowRedPoint(red_point_type)
end

function M:_refresh_handbook_table_ui()
  UIUtil.set_active(self._btn_group, not recipe_module.is_tool_table)
  UIUtil.set_active(self._trans_make, recipe_module.is_tool_table)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_group, function()
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.furnish_recipe_show, "SwitchRecipe", {type = "Group"})
    self._sort_panel:on_btn_close_sort_type_click()
    recipe_module:open_recipe_group_new_page()
  end)
  self:bind_callback(self._btn_sort_hide, function()
    self._sort_panel:on_btn_close_sort_type_click()
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self._all_recipe_id = {}
  self._cur_recipe_cls = nil
  self._cur_diy_ui_id = nil
  UIManagerInstance:close(self.guid)
  self._sort_panel:on_btn_close_sort_type_click()
  EventCenter.Broadcast(EventID.Performance.OnDIYHandBookClose, 0)
  if recipe_module.is_tool_table then
    GameplayUtilities.Furniture.BroadcastToolTableFinished()
  end
end

function M:_on_sort_type_item_click(sort_type, sequence_type)
  self._cur_sort_type = sort_type
  self._cur_sequence_type = sequence_type
  self._cur_show_ids = recipe_module:sort_recipe_id(self._all_recipe_id[self._cur_diy_ui_id], sort_type, sequence_type, self._temp_tracking_index)
  self._ori_ids = table.shallow_copy(self._cur_show_ids)
  if self._toggle_can_make.isOn then
    self:_sort_can_make_item(self._cur_show_ids)
  end
  if self._toggle_task.isOn then
    self._cur_show_ids = self:_filter_task_item(self._cur_show_ids)
  end
  self:_refresh_ui()
end

function M:_init_type_tog_item()
  if self._all_type_tog ~= nil then
    return
  end
  self._all_type_tog = {}
  local trans, cls
  self._first_tog_cls = nil
  for i, cfg in ipairs(recipe_module:get_all_diy_ui_cfg()) do
    cls = self._all_type_tog[cfg.id]
    if cls == nil then
      if i == 1 then
        trans = self._obj_type_tog_item.transform
      else
        trans = self._trans_tog_parent:AddChildFromPrefab(self._obj_type_tog_item.transform)
      end
      cls = recipe_module:init_type_tog_item(trans)
      self:bind_callback(cls.tog, function(is_on)
        if is_on then
          self:_on_type_tog_click(cfg)
          UIUtil.set_text(self._txt_tab_title, cfg.name)
        end
      end)
      self._all_type_tog[cfg.id] = cls
    end
    if cfg.id == 9 then
      local _tutorial_element = trans:GetComponent(typeof(CS.miHoYo.HYG.Tutorial.MonoTutorialUIElementMarker))
      if _tutorial_element then
        _tutorial_element:ActiveDynamicTutorialKey(TutorialUIKey.ToolTable_RecipeTabN)
      else
        _tutorial_element:DeactiveDynamicTutorialKey()
      end
    end
    recipe_module:set_type_tog_item(cls, cfg, self:get_load_proxy())
    if self._first_tog_cls == nil then
      self._first_tog_cls = cls
    end
  end
  if self._first_tog_cls ~= nil then
    self._first_tog_cls.tog.isOn = true
  end
end

function M:_on_type_tog_click(diy_ui_cfg)
  self._cur_diy_ui_id = diy_ui_cfg.id
  if self._all_recipe_id == nil then
    self._all_recipe_id = {}
  end
  self._all_recipe_id[self._cur_diy_ui_id] = recipe_module:get_recipe_id_by_diy_ui_id(self._cur_diy_ui_id)
  self._sort_panel:run_sort_click()
  self:_refresh_ui()
end

function M:check_can_make(id)
  self:_gene_recipe_raw_data()
  if not self._current_recipe_raw_list[id] then
    return false
  end
  local remain = recipe_module:get_remain_make_count(id)
  if remain ~= nil and remain <= 0 then
    return false
  end
  local item_data = self._current_recipe_raw_list[id].data
  if item_data == nil then
    return false
  end
  local data = item_data
  local is_can_make = true
  if data and data.id and is_can_make then
    for i = 1, 5 do
      if data["itemid" .. i] and data["itemnum" .. i] then
        local id = data["itemid" .. i]
        local num = data["itemnum" .. i]
        if id ~= 0 and num ~= 0 then
          local has_num = back_bag_module:get_item_num(id)
          if num > has_num then
            is_can_make = false
          end
        end
      end
    end
  else
    is_can_make = false
  end
  return is_can_make
end

function M:_init_sort_panel()
  local sort_data = {}
  for _, v in ipairs(recipe_module.diy_handbook_sort_type_list) do
    table.insert(sort_data, {
      sort_type = v,
      name = recipe_module.diy_handbook_sort_type_txt[v]
    })
  end
  self._sort_panel = self:add_panel(item_module.sort_panel, self._item_sort_panel.transform)
  self._sort_panel:refresh(sort_data, function(sort_type, seqence_type)
    self:_on_sort_type_item_click(sort_type, seqence_type)
  end)
end

function M:_refresh_ui()
  self:_gene_recipe_raw_data()
  if self._cur_diy_ui_id == nil or self._cur_diy_ui_id <= 0 then
    return
  end
  UIUtil.set_active(self._trans_is_empty, 0 >= #self._cur_show_ids)
  self:_refresh_grid_scroller()
end

function M:_refresh_grid_scroller()
  if self._all_recipe_items == nil then
    self._all_recipe_items = {}
  end
  self._grid_scroller:Init(pack(self, M._refresh_recipe_item), #self._cur_show_ids)
end

function M:_refresh_recipe_item(trans, index)
  index = index + 1
  local trans_id = trans:GetInstanceID()
  local recipe_id = self._cur_show_ids[index].id
  local cls = self._all_recipe_items[trans_id]
  if cls == nil then
    self._all_recipe_items[trans_id] = {
      is_loading = true,
      recipe_id = recipe_id,
      index = index
    }
    self:load_prefab_async(item_module.item_prefab_path.path_recipe, function(obj)
      local extra_data = {}
      extra_data.on_recipe_item_click = pack(self, M._on_recipe_item_click)
      cls = self:add_panel(diy_recipe_item_cls_name, obj, extra_data)
      cls:set_data(self._all_recipe_items[trans_id].recipe_id, self._all_recipe_items[trans_id].index, self._temp_tracking_index)
      self._all_recipe_items[trans_id] = cls
    end, trans, true)
  elseif cls.is_loading then
    cls.recipe_id = recipe_id
    cls.index = index
  else
    cls:set_data(recipe_id, index, self._temp_tracking_index)
  end
end

function M:_on_recipe_item_click(cls)
  if self._is_recipe_item_click_locked then
    return
  end
  if not (cls and cls.recipe_id) or cls.recipe_id <= 0 then
    Logger.LogError("DIYHandbookPage:_on_recipe_item_click cls invalid or recipe_id<=0")
    return
  end
  self._is_recipe_item_click_locked = true
  local click_recipe_id = cls.recipe_id
  local show_ids = {}
  for i, v in ipairs(self._cur_show_ids) do
    table.insert(show_ids, v.id)
  end
  recipe_module:set_cur_recipe_index(cls.index)
  self._sort_panel:on_btn_close_sort_type_click()
  self._cur_recipe_cls = cls
  recipe_module:open_diy_recipe_info_page(click_recipe_id, show_ids, self)
end

function M:_set_other_ui_active(active)
  UIUtil.set_active(self._top, active)
  UIUtil.set_active(self._obj_mask, not active)
end

function M:_check_recipe_red_point_state()
  if self._all_recipe_items == nil then
    return
  end
  for _, recipe in pairs(self._all_recipe_items) do
    if recipe and not recipe.is_loading and recipe.refresh_diy_card_red_point then
      local red_point_type = recipe.recipe_id
      red_point_type = nil
      if red_point_type ~= nil then
        local state = red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_card_book, red_point_type)
        if state then
          recipe:refresh_diy_card_red_point(RedPointType.NewRp)
        else
          recipe:refresh_diy_card_red_point(RedPointType.None)
        end
      end
    end
  end
end

return M
