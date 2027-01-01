local M = G.Class("CookMenuPanel", G.UIPanel)
local base = G.UIPanel
local category_item_cls = "UI/PacketView/CookRecipeCategoryItem"
local get_item_dialog_cls = "UI/Item/GetItemCommonDialog"
local chef_level_up_dialog_cls = "UI/PacketView/CookRecipeCategoryUnlockDialog"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/CookMenuPanel"
  self._is_init = true
  self._lst_cook_menus = nil
  self._tbl_item_cls = nil
  self._tbl_item_instance_id = nil
  self._category_items = nil
  self._category_list = nil
  self._cur_category_id = 0
  self._cur_recipe_list = nil
  self.row_item_num = 0
  self.col_item_num = 0
  self._cook_recipe_detail_panel = nil
  self.ingredient_item_type = cooking_module.ingredient_item_type.cook
  self.cook_recipe_item_cls_name = cooking_module.cook_recipe_item_cls_name
  self.ingredient_item_cls_name = cooking_module.new_ingredient_item_cls_name
  self._is_close = false
  self._cookware_cls = nil
  self._recipe_category_map = nil
  self._cur_show_recipe_id_index_map = nil
  self._is_not_refresh_select_recipe = false
  self._pending_focus_recipe_id = nil
  self._category_scroll_pos = nil
  self._category_has_order = nil
end

function M:on_create()
  base.on_create(self)
  if not_null(self._grid_scroller) and not_null(self._rect_cook_recipe_item) then
    local height = self._grid_scroller.transform:GetHeight() or 0
    local width = self._grid_scroller.transform:GetWidth() or 0
    local item_height = self._rect_cook_recipe_item:GetHeight() or 0
    local item_width = self._rect_cook_recipe_item:GetWidth() or 0
    if 0 < item_width then
      self.col_item_num = math.floor(width / item_width)
    end
    if 0 < item_height then
      self.row_item_num = math.floor(height / item_height)
    end
  end
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self:refresh_data()
  self:refresh_ui()
end

function M:on_disable()
  self:save_category_scroll_pos()
  base.on_disable(self)
end

function M:reset_view_state()
  self._cur_category_id = 0
  self._pending_focus_recipe_id = nil
  self._tutorial_scroll_item_index = nil
  self._category_scroll_pos = nil
  self._cur_show_recipe_id_index_map = nil
end

function M:save_category_scroll_pos()
  if self._cur_category_id == nil or self._cur_category_id <= 0 then
    return
  end
  if self._category_scroll_pos == nil then
    self._category_scroll_pos = {}
  end
  self._category_scroll_pos[self._cur_category_id] = {
    pos_y = self:get_content_pos_y(),
    recipe_id = cooking_module:get_selected_recipe_id() or 0
  }
end

function M:_get_category_scroll_pos(category_id)
  category_id = category_id or self._cur_category_id
  if self._category_scroll_pos == nil or category_id == nil or category_id <= 0 then
    return 0
  end
  local info = self._category_scroll_pos[category_id]
  return info and info.pos_y or 0
end

function M:_get_category_recipe_id(category_id)
  category_id = category_id or self._cur_category_id
  if self._category_scroll_pos == nil or category_id == nil or category_id <= 0 then
    return 0
  end
  local info = self._category_scroll_pos[category_id]
  return info and info.recipe_id or 0
end

function M:_has_category_scroll_pos(category_id)
  category_id = category_id or self._cur_category_id
  if self._category_scroll_pos == nil or category_id == nil or category_id <= 0 then
    return false
  end
  return self._category_scroll_pos[category_id] ~= nil
end

function M:_set_scroll_pos_y(pos_y)
  pos_y = pos_y or 0
  if not_null(self._grid_scroller) and self._grid_scroller.SetContentAnchoredPosY then
    self._grid_scroller:SetContentAnchoredPosY(pos_y)
    return
  end
  self._content:SetAnchoredPosY(pos_y)
  if self._grid_scroller.RefreshCurrent then
    self._grid_scroller:RefreshCurrent()
  end
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.cook_menu_move_to_node, function(category_id)
    self:_select_category(category_id, true)
  end)
  self:add_lua_listener(lua_event_module.event_type.close_cook_menu_dialog, function(is_clear_data)
    if is_clear_data then
      cooking_module:set_selected_recipe_id(0)
      cooking_module:set_selected_recipe_index(0)
    end
    self:_on_btn_close_click()
  end)
  self:add_lua_listener(lua_event_module.event_type.refresh_cook_recipe_favorite, function()
    self:_on_cook_recipe_favorite_changed()
  end)
  self:add_lua_listener(lua_event_module.event_type.close_get_item_common_dialog, function()
    if self:is_in_show_state() then
      self:_try_show_chef_level_up_dialog()
    end
  end)
  self:add_evt_listener(EventID.Tutorial.OnTutorialStart, function()
    if self:is_in_show_state() then
      self:not_refresh_select_recipe()
      self:refresh_ui()
    end
  end)
end

function M:not_refresh_select_recipe()
  self._is_not_refresh_select_recipe = true
end

function M:refresh_data()
  local category_cfgs = dic_to_table(ExcelDataUtil.get_table(typeof(BCookRecipeCategoryCfg)))
  self._category_list = {}
  for _, cfg in pairs(category_cfgs) do
    local is_default_show = (cfg.isdefaultshow or 0) <= 0
    if is_default_show then
      table.insert(self._category_list, cfg)
    else
      local unlocked = CsCookModuleUtil.CategoryIsUnlockById(cfg.id)
      if unlocked then
        local learned_count = CsCookModuleUtil.GetCookRecipeCountByCategoryId(cfg.id)
        if 0 < learned_count then
          table.insert(self._category_list, cfg)
        end
      end
    end
  end
  table.sort(self._category_list, function(a, b)
    return a.id < b.id
  end)
  local last_select_id = self:_get_focus_recipe_id()
  self:_rebuild_recipe_lists()
  cooking_module:set_selected_recipe_id(0)
  local focus_category_id = self:_resolve_category_id_by_recipe(last_select_id)
  if 0 < focus_category_id then
    self._cur_category_id = focus_category_id
    self._pending_focus_recipe_id = last_select_id
  else
    self._cur_category_id = self:_resolve_default_category_id()
    self._pending_focus_recipe_id = nil
  end
  if 0 < last_select_id then
    self:refresh_select(last_select_id)
  end
end

function M:_rebuild_recipe_lists()
  self._lst_cook_menus = {}
  self._recipe_category_map = {}
  self._category_has_order = {}
  if self._category_list == nil then
    return
  end
  local chef_level_unlocked, can_make, is_learned, is_order, is_new, is_favorite, favorite_time, recipe_cfg
  local sort_id = 0
  local chef_level = CsCookModuleUtil.GetChefLevel() or 0
  local all_accepted_ids = list_to_table(CsStarExpressModuleUtil.GetAllAcceptedOrderTargetItemIds())
  for _, category_cfg in ipairs(self._category_list) do
    local recipes = list_to_table(CsCookModuleUtil.GetCookRecipesByCategoryId(category_cfg.id))
    local recipe_list = {}
    for _, server_data in ipairs(recipes) do
      self._recipe_category_map[server_data.Id] = category_cfg.id
      recipe_cfg = ExcelDataUtil.get_value(typeof(BCookRecipeCfg), server_data.Id)
      local need_chef_lv = not is_null(recipe_cfg) and (recipe_cfg.cheflevel or 0) or 0
      is_learned = server_data.IsLearned
      chef_level_unlocked = is_learned or need_chef_lv <= 0 or chef_level >= need_chef_lv
      local need_cookware_id = CsGameplayUtilitiesCookUtil.GetCookWareCfgIdByRecipeId(server_data.Id) or 0
      local cookware_unlocked = need_cookware_id <= 0 or cooking_module:cookware_is_unlock(need_cookware_id)
      can_make = chef_level_unlocked and cookware_unlocked and cooking_module:cook_recipe_is_can_make(server_data.Id) and is_learned
      is_order = table.contains(all_accepted_ids, recipe_cfg.itemid)
      if is_order then
        self._category_has_order[category_cfg.id] = true
      end
      is_new = cooking_module:get_cook_recipe_red_state(server_data.Id)
      is_favorite = cooking_module:is_cook_recipe_favorite(server_data.Id)
      favorite_time = is_favorite and cooking_module:get_cook_recipe_favorite_time(server_data.Id) or 0
      sort_id = 10
      if is_order then
        sort_id = sort_id + 100000000
      end
      if can_make then
        sort_id = sort_id + 10000000
      elseif not is_learned then
        sort_id = sort_id + 1000000
      end
      if is_new and is_learned then
        sort_id = sort_id + 1000
      end
      if not chef_level_unlocked then
        sort_id = 0
      elseif not cookware_unlocked then
        sort_id = 1
      end
      table.insert(recipe_list, {
        id = server_data.Id,
        server_data = server_data,
        chef_level_unlocked = chef_level_unlocked,
        cookware_unlocked = cookware_unlocked,
        cookware_id = need_cookware_id,
        can_make = can_make,
        is_learned = is_learned,
        is_order = is_order,
        is_new = is_new,
        is_favorite = is_favorite,
        favorite_time = favorite_time,
        sort_id = sort_id,
        batch_level = need_chef_lv
      })
    end
    table.sort(recipe_list, function(a, b)
      if a.is_favorite ~= b.is_favorite then
        return a.is_favorite
      end
      if a.is_favorite then
        if a.favorite_time ~= b.favorite_time then
          return a.favorite_time > b.favorite_time
        end
        return a.id < b.id
      end
      if a.sort_id ~= b.sort_id then
        return a.sort_id > b.sort_id
      end
      if not a.is_learned and not b.is_learned and a.batch_level ~= b.batch_level then
        return a.batch_level < b.batch_level
      end
      if a.server_data.Proficiency ~= b.server_data.Proficiency then
        return a.server_data.Proficiency > b.server_data.Proficiency
      end
      return a.id < b.id
    end)
    self._lst_cook_menus[category_cfg.id] = recipe_list
  end
end

function M:_on_cook_recipe_favorite_changed()
  if self._is_close or not self:is_in_show_state() then
    return
  end
  local select_id = cooking_module:get_selected_recipe_id() or 0
  self:_rebuild_recipe_lists()
  if 0 < select_id then
    self._pending_focus_recipe_id = select_id
  end
  self:_refresh_grid_scroller()
  if not is_null(self._cook_recipe_detail_panel) then
    self._cook_recipe_detail_panel:refresh_favorite_ui()
  end
end

function M:_get_focus_recipe_id()
  local id = cooking_module:get_selected_recipe_id() or 0
  if 0 < id then
    return id
  end
  return cooking_module:get_cur_need_make_cook_recipe_id() or 0
end

function M:_is_category_in_list(category_id)
  if category_id == nil or category_id <= 0 or self._category_list == nil then
    return false
  end
  for _, cfg in ipairs(self._category_list) do
    if cfg.id == category_id then
      return true
    end
  end
  return false
end

function M:_resolve_category_id_by_recipe(recipe_id)
  if recipe_id == nil or recipe_id <= 0 then
    return 0
  end
  local category_id = self._recipe_category_map and self._recipe_category_map[recipe_id]
  if category_id and self:_is_category_in_list(category_id) then
    return category_id
  end
  local cfg = ExcelDataUtil.get_value(typeof(BCookRecipeCfg), recipe_id)
  if not is_null(cfg) then
    category_id = cfg.category or 0
    if self:_is_category_in_list(category_id) then
      return category_id
    end
  end
  return 0
end

function M:_resolve_default_category_id()
  if self._cur_category_id and self._cur_category_id > 0 and self:_is_category_in_list(self._cur_category_id) then
    return self._cur_category_id
  end
  local first = self._category_list[1]
  return first and first.id or 0
end

function M:refresh_ui()
  local has_data = #self._category_list > 0
  UIUtil.set_active(self._grid_scroller, has_data)
  if has_data then
    self:_refresh_category_togs()
    self:_refresh_grid_scroller()
    self:_try_show_chef_level_up_dialog()
  end
  if not self._is_not_refresh_select_recipe then
    self:on_item_select_click()
  else
    self._is_not_refresh_select_recipe = false
    self:refresh_detail_ui()
  end
end

function M:_try_show_chef_level_up_dialog()
  if CsCookModuleUtil.GetPendingChefLevelUpInfo() == nil then
    return
  end
  if not_null(UIManagerInstance:is_show(get_item_dialog_cls)) or not_null(UIManagerInstance:is_show(chef_level_up_dialog_cls)) then
    return
  end
  cooking_module:show_chef_level_up_dialog()
end

function M:_refresh_category_togs()
  if is_null(self._list_item_binder_tog) then
    return
  end
  if self._category_items == nil then
    self._category_items = {}
  end
  local count = #self._category_list
  local total = math.max(count, #self._category_items)
  for i = 1, total do
    local item = self._category_items[i]
    if i <= count then
      if item == nil then
        local obj = self._list_item_binder_tog:AddItem(0)
        item = self:add_panel(category_item_cls, obj)
        item:set_select_callback(function(category_id)
          self._pending_focus_recipe_id = nil
          self:_select_category(category_id, false)
        end)
        self._category_items[i] = item
      end
      item:set_active(true)
      local cfg = self._category_list[i]
      local unlocked = CsCookModuleUtil.CategoryIsUnlockById(cfg.id)
      item:refresh(cfg, cfg.id == self._cur_category_id, unlocked, self._category_has_order[cfg.id] == true)
      if cfg.id == self._cur_category_id then
        item:set_selected(true)
      end
      if not is_null(item._tutorial_marker) then
        if cfg.id == 4 then
          item._tutorial_marker:ActiveDynamicTutorialKey(TutorialUIKey.Cooking_FeatureFoodTog)
        else
          item._tutorial_marker:DeactiveDynamicTutorialKey()
        end
      end
    elseif item then
      item:set_active(false)
    end
  end
  self:_rebuild_category_tog_layout()
end

function M:_rebuild_category_tog_layout()
  if is_null(self._list_item_binder_tog) then
    return
  end
  local rt = self._list_item_binder_tog.transform
  if not_null(rt) then
    LayoutRebuilder.ForceRebuildLayoutImmediate(rt)
  end
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if self._is_close or is_null(self._list_item_binder_tog) then
      return
    end
    local next_rt = self._list_item_binder_tog.transform
    if not_null(next_rt) then
      LayoutRebuilder.ForceRebuildLayoutImmediate(next_rt)
    end
  end)
end

function M:_select_category(category_id, scroll_to_recipe)
  if category_id == nil or category_id <= 0 then
    return
  end
  if self._cur_category_id == category_id then
    self:_refresh_lock_ui()
    if scroll_to_recipe then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        self:_scroll_to_selected_or_tutorial()
      end)
    end
    return
  end
  self:save_category_scroll_pos()
  self._cur_category_id = category_id
  if self._category_items then
    for _, item in ipairs(self._category_items) do
      item:set_selected(item:get_category_id() == category_id)
    end
  end
  self:_rebuild_category_tog_layout()
  if scroll_to_recipe then
    local focus_id = cooking_module:get_selected_recipe_id() or 0
    if focus_id <= 0 then
      focus_id = self:_get_focus_recipe_id()
    end
    if 0 < focus_id then
      self._pending_focus_recipe_id = focus_id
    end
  end
  self:_refresh_grid_scroller()
  self:_sync_select_for_current_category()
end

function M:_sync_select_for_current_category()
  local select_id = cooking_module:get_selected_recipe_id() or 0
  if select_id <= 0 then
    select_id = self._pending_focus_recipe_id or 0
  end
  if select_id <= 0 or self._cur_show_recipe_id_index_map == nil or self._cur_show_recipe_id_index_map[select_id] == nil then
    select_id = self:_get_category_recipe_id(self._cur_category_id)
  end
  if 0 < select_id and self._cur_show_recipe_id_index_map and self._cur_show_recipe_id_index_map[select_id] ~= nil then
    if cooking_module:get_selected_recipe_id() ~= select_id then
      self:refresh_select(select_id)
    end
    self:on_item_select_click()
    return
  end
  if cooking_module:get_selected_recipe_id() ~= 0 then
    self:refresh_select(0)
  else
    cooking_module:set_selected_recipe_id(0)
  end
  self._pending_focus_recipe_id = nil
  self:on_item_select_click()
end

function M:_refresh_lock_ui()
  local unlocked = self._cur_category_id > 0 and CsCookModuleUtil.CategoryIsUnlockById(self._cur_category_id)
  if not_null(self._obj_lock_ui) then
    UIUtil.set_active(self._obj_lock_ui, not unlocked)
  end
  if not_null(self._grid_scroller) then
    UIUtil.set_active(self._grid_scroller, unlocked)
  end
  if unlocked or is_null(self._txt_unlock_tips) then
    return
  end
  UIUtil.set_text(self._txt_unlock_tips, self:_get_unlock_tips_text(self._cur_category_id))
end

function M:_get_unlock_tips_text(category_id)
  local list = list_to_table(CsCookModuleUtil.GetUnlockConditionDescByCategoryId(category_id or 0)) or {}
  local parts = {}
  for _, info in ipairs(list) do
    if not is_null(info) and not is_null(info.desc) then
      local desc = info.desc:ToStringExplicit()
      if string.is_valid(desc) then
        table.insert(parts, desc)
      end
    end
  end
  return table.concat(parts, "\n")
end

function M:_refresh_grid_scroller()
  if is_null(self._grid_scroller) then
    self:_refresh_lock_ui()
    return
  end
  self.has_set_tutorial_key = false
  self._tutorial_scroll_item_index = nil
  if self._tbl_item_cls == nil then
    self._tbl_item_cls = {}
    self._tbl_item_instance_id = {}
  end
  self._cur_recipe_list = {}
  local unlocked = self._cur_category_id > 0 and CsCookModuleUtil.CategoryIsUnlockById(self._cur_category_id)
  if unlocked then
    self._cur_recipe_list = self._lst_cook_menus[self._cur_category_id] or {}
  end
  self:_rebuild_cur_show_recipe_id_index_map()
  self:_refresh_lock_ui()
  if not unlocked then
    return
  end
  self:_find_tutorial_scroll_target()
  local item_num = #self._cur_recipe_list
  if self._is_init then
    self._grid_scroller:Init(pack(self, M.refresh_cook_item), item_num)
    self._is_init = false
  else
    self._grid_scroller:ReLoad(pack(self, M.refresh_cook_item), item_num)
  end
  self:_scroll_to_selected_or_tutorial()
end

function M:_scroll_to_selected_or_tutorial()
  if is_null(self._grid_scroller) then
    return
  end
  if self._tutorial_scroll_item_index ~= nil then
    self._grid_scroller:MoveTo(self._tutorial_scroll_item_index)
    self._pending_focus_recipe_id = nil
    return
  end
  if self:_has_category_scroll_pos(self._cur_category_id) then
    self._pending_focus_recipe_id = nil
    self:_set_scroll_pos_y(self:_get_category_scroll_pos(self._cur_category_id))
    return
  end
  local select_id = cooking_module:get_selected_recipe_id() or 0
  if select_id <= 0 then
    select_id = self._pending_focus_recipe_id or 0
  end
  if select_id <= 0 or self._cur_show_recipe_id_index_map == nil or self._cur_show_recipe_id_index_map[select_id] == nil then
    select_id = self:_get_category_recipe_id(self._cur_category_id)
  end
  if 0 < select_id and self._cur_show_recipe_id_index_map then
    local item_index = self._cur_show_recipe_id_index_map[select_id]
    if item_index ~= nil then
      self._grid_scroller:MoveTo(item_index)
      self._pending_focus_recipe_id = nil
      return
    end
  end
  self._pending_focus_recipe_id = nil
  self:_set_scroll_pos_y(0)
end

function M:_rebuild_cur_show_recipe_id_index_map()
  self._cur_show_recipe_id_index_map = {}
  local recipes = self._cur_recipe_list or {}
  for i, data in ipairs(recipes) do
    if data and data.id then
      self._cur_show_recipe_id_index_map[data.id] = i - 1
    end
  end
end

function M:_find_tutorial_scroll_target()
  self._tutorial_scroll_item_index = nil
  if self._cur_category_id <= 0 or not CsCookModuleUtil.CategoryIsUnlockById(self._cur_category_id) then
    return
  end
  local recipes = self._cur_recipe_list or {}
  for j, data in ipairs(recipes) do
    local item_index = j - 1
    local recipe_id = data and data.server_data.Id or 0
    local dynamic_key = tutorial_module:check_tutorial_dynamic_key(GraphDynamicUIKeyType.CookRecipeIndex, item_index)
    if dynamic_key and dynamic_key ~= 0 then
      self._tutorial_scroll_item_index = item_index
      return
    end
    if data then
      dynamic_key = tutorial_module:check_tutorial_dynamic_key(GraphDynamicUIKeyType.CookRecipe, recipe_id)
      if dynamic_key and dynamic_key ~= 0 then
        self._tutorial_scroll_item_index = item_index
        return
      end
    end
  end
end

function M:refresh_cook_item(trans, index)
  local recipes = self._cur_recipe_list or {}
  local data = recipes[index + 1]
  local recipe_id = data and data.server_data.Id or 0
  local instance_id = trans:GetInstanceID()
  local cls = self._tbl_item_cls[instance_id]
  self._tbl_item_instance_id[recipe_id] = instance_id
  if cls == nil then
    cls = self:add_panel(self.cook_recipe_item_cls_name, trans)
    cls:add_btn_click(function(click_recipe_id)
      if self:refresh_select(click_recipe_id) then
        self:on_item_select_click()
      end
    end)
    self._tbl_item_cls[instance_id] = cls
  end
  cls:refresh(data, recipe_id)
  cls:refresh_select_state(cooking_module:get_selected_recipe_id())
  if not self.has_set_tutorial_key then
    local dynamic_tutorial_ui_key = tutorial_module:check_tutorial_dynamic_key(GraphDynamicUIKeyType.CookRecipeIndex, index)
    if dynamic_tutorial_ui_key and dynamic_tutorial_ui_key ~= 0 then
      self.has_set_tutorial_key = true
      cls._tutorial_marker:ActiveDynamicTutorialKey(dynamic_tutorial_ui_key)
    else
      cls._tutorial_marker:DeactiveDynamicTutorialKey()
    end
  end
  if not self.has_set_tutorial_key and data then
    local dynamic_tutorial_ui_key = tutorial_module:check_tutorial_dynamic_key(GraphDynamicUIKeyType.CookRecipe, recipe_id)
    if dynamic_tutorial_ui_key and dynamic_tutorial_ui_key ~= 0 then
      self.has_set_tutorial_key = true
      cls._tutorial_marker:ActiveDynamicTutorialKey(dynamic_tutorial_ui_key)
    else
      cls._tutorial_marker:DeactiveDynamicTutorialKey()
    end
  end
end

function M:get_cls_by_recipe_id(recipe_id)
  if self._tbl_item_instance_id == nil then
    return nil
  end
  local instance_id = self._tbl_item_instance_id[recipe_id]
  if is_null(instance_id) then
    return nil
  end
  return self._tbl_item_cls[instance_id]
end

function M:refresh_select(recipe_id)
  if cooking_module:get_selected_recipe_id() == recipe_id then
    return false
  end
  local last_cls = self:get_cls_by_recipe_id(cooking_module:get_selected_recipe_id())
  local cls = self:get_cls_by_recipe_id(recipe_id)
  if last_cls then
    last_cls:refresh_select_state(recipe_id)
  end
  if cls then
    cls:refresh_select_state(recipe_id)
  end
  cooking_module:set_selected_recipe_id(recipe_id)
  return true
end

function M:on_item_select_click()
  self:save_category_scroll_pos()
  cooking_module:set_cur_need_make_cook_recipe_id(cooking_module:get_selected_recipe_id())
  self:refresh_detail_ui()
  local data = CsCookModuleUtil.GetCookRecipeDataById(cooking_module:get_selected_recipe_id())
  lua_event_module:send_event(lua_event_module.event_type.change_select_cook_recipe, data)
  if not_null(data) then
    lua_event_module:send_event(lua_event_module.event_type.one_click_ingredient_addition)
  end
end

function M:get_content_pos_y()
  if is_null(self._content) then
    return 0
  end
  return self._content:GetAnchoredPosY()
end

function M:refresh_detail_ui()
  local recipe_id = cooking_module:get_selected_recipe_id()
  if recipe_id <= 0 then
    if not is_null(self._cook_recipe_detail_panel) then
      self._cook_recipe_detail_panel:change_state(EUIState.Hide)
    end
    return
  end
  if is_null(self._cook_recipe_detail_panel) then
    self:add_panel_async("UI/Cooking/CookRecipeDetailPanel", nil, self.trans, function(panel)
      self._cook_recipe_detail_panel = panel
      self._cook_recipe_detail_panel:change_state(EUIState.Show)
      self._cook_recipe_detail_panel:refresh()
    end)
  else
    self._cook_recipe_detail_panel:change_state(EUIState.Show)
    self._cook_recipe_detail_panel:refresh()
  end
end

function M:on_change_ingredient_item(item)
  base.on_change_ingredient_item(self, item)
end

return M
