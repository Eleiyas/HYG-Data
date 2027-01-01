local M = G.Class("RecipeGroupNewPage", G.UIWindow)
local base = G.UIWindow
local recipe_group_new_item_cls_name = "UI/Recipe/RecipeGroupNewItem"
local sort_state = {ascending = 0, descending = 1}
local sort_dialog_pos_state = 1
local sort_type_list = {
  recipe_module.diy_handbook_sort_type.theme
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Recipe/RecipeGroupPage"
  self.config.type = EUIType.Page
  self.config.wait_previous_window_hide_until_show = true
  self._is_close = false
  self._is_item_click_locked = false
  self._sort_type = recipe_module.diy_handbook_sort_type.theme
  self._is_descending = false
  self._group_ids = nil
  self._all_recipe_group = nil
  self._group_items = nil
  self._item_parent = nil
end

function M:on_create()
  base.on_create(self)
  self._group_items = {}
  self._item_parent = self._obj_item.transform.parent
  UIUtil.set_active(self._obj_item, false)
  self:_add_btn_listener()
  self:set_ui_culling(self.rect_trans, 2)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._is_item_click_locked = false
  recipe_module:_init_all_recipe_data()
  self:_refresh()
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.diy_group_recipe, function()
    self:_refresh()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_back)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_back, pack(self, M._on_btn_back_click))
  self:bind_callback(self._tog_sort, function(is_on)
    if is_on then
      self:_open_sort_dialog()
    end
  end)
end

function M:_open_sort_dialog()
  local options = {}
  local selected_index = 1
  for i, sort_type in ipairs(sort_type_list) do
    table.insert(options, {
      title = UIUtil.get_text_by_id(recipe_module.diy_handbook_sort_type_txt[sort_type]),
      value = sort_type
    })
    if sort_type == self._sort_type then
      selected_index = i
    end
  end
  common_ui_module:open_sort_dialog({
    options = options,
    selected_index = selected_index,
    show_order = true,
    is_descending = self._is_descending,
    on_selected = function(sort_type, _, is_descending)
      self:_on_sort_selected(sort_type, is_descending)
    end,
    on_close = function()
      if not_null(self._tog_sort) then
        self._tog_sort:SetIsOnWithoutNotify(false)
      end
    end,
    align_target = self._trans_tog_sort,
    pos_state = sort_dialog_pos_state
  })
end

function M:_on_sort_selected(sort_type, is_descending)
  self._sort_type = sort_type or self._sort_type
  self._is_descending = is_descending == true
  self:_refresh()
end

function M:_on_btn_back_click()
  if self._is_close then
    return
  end
  self._is_close = true
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.furnish_recipe_show, "SwitchRecipe", {type = "handbook"})
  self:close_self()
end

function M:_refresh()
  self:_refresh_sort_ui()
  self:_refresh_data()
  self:_refresh_items()
end

function M:_refresh_sort_ui()
  UIUtil.set_text(self._txt_tog_info, self:_get_cur_sort_type_name())
  if not_null(self._state_group) then
    self._state_group:SetState(self._is_descending and sort_state.descending or sort_state.ascending)
  end
end

function M:_get_cur_sort_type_name()
  local text_id = recipe_module.diy_handbook_sort_type_txt[self._sort_type]
  return string.is_valid(text_id) and UIUtil.get_text_by_id(text_id) or ""
end

function M:_refresh_data()
  self._all_recipe_group = recipe_module:get_all_has_recipe_group()
  self._group_ids = {}
  for _, id in ipairs(recipe_module:get_all_diy_group_ids()) do
    if recipe_module:get_group_item_cfg_by_id(id) ~= nil then
      table.insert(self._group_ids, id)
    end
  end
  local is_descending = self._is_descending
  local sort_ids = {}
  for _, id in ipairs(self._group_ids) do
    sort_ids[id] = self:_get_group_sort_id(id)
  end
  table.sort(self._group_ids, function(a, b)
    if sort_ids[a] ~= sort_ids[b] then
      if is_descending then
        return sort_ids[a] > sort_ids[b]
      end
      return sort_ids[a] < sort_ids[b]
    end
    return a < b
  end)
end

function M:_get_group_sort_id(group_id)
  return group_id
end

function M:_refresh_items()
  if self._group_ids == nil then
    return
  end
  local count = #self._group_ids
  for i = 1, count do
    local cls = self._group_items[i]
    if cls == nil then
      local trans = self._item_parent:AddChildFromPrefab(self._obj_item.transform, tostring(i))
      UIUtil.set_active(trans, true)
      cls = self:add_panel(recipe_group_new_item_cls_name, trans.gameObject, {
        on_click = pack(self, M._on_group_item_click)
      })
      self._group_items[i] = cls
    end
    cls:set_active(true)
    cls:set_data(self._group_ids[i], self._all_recipe_group)
  end
  for i = count + 1, #self._group_items do
    self._group_items[i]:set_active(false)
  end
end

function M:_on_group_item_click(cls)
  if self._is_item_click_locked or self._is_close then
    return
  end
  if not (cls and cls.id) or cls.id <= 0 then
    Logger.LogError("RecipeGroupNewPage:_on_group_item_click cls invalid or group id<=0")
    return
  end
  self._is_item_click_locked = true
  cls:delete_red_point_record()
  recipe_module:open_recipe_group_info_page(cls.id, self._group_ids)
end

function M:on_destroy()
  self._group_items = nil
  self._item_parent = nil
  self._group_ids = nil
  self._all_recipe_group = nil
  base.on_destroy(self)
end

return M
