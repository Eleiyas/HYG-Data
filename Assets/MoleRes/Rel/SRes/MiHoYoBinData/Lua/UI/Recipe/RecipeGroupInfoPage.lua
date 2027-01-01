local M = G.Class("RecipeGroupInfoPage", G.UIWindow)
local base = G.UIWindow
local diy_card_item_cls_name = "UI/Recipe/DIYCardItem"
local source_item_cls_name = "UI/Item/SourceItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Recipe/RecipeGroupInfoPage"
  self.config.type = EUIType.Page
  self.config.wait_previous_window_hide_until_show = true
  self._is_close = false
  self._is_card_click_locked = false
  self._group_ids = nil
  self._group_index = 0
  self._group_id = 0
  self._recipe_ids = nil
  self._card_items = nil
  self._card_parent = nil
  self._cur_card_cls = nil
  self._source_items = nil
  self._source_parent = nil
end

function M:on_create()
  base.on_create(self)
  self._card_items = {}
  self._card_parent = self._obj_card.transform.parent
  self._source_items = {}
  self._source_parent = self._obj_source.transform.parent
  UIUtil.set_active(self._obj_card, false)
  UIUtil.set_active(self._obj_source, false)
  self:_add_btn_listener()
  self:set_ui_culling(self.rect_trans, 2)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._is_card_click_locked = false
  local extra_data = self:get_extra_data()
  if type(extra_data) == "table" and extra_data.group_id ~= nil then
    self:_setup_groups(extra_data)
    self:set_extra_data(false)
  end
  self:_refresh()
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.recipe_data_change, function(recipe_id)
    self:_on_recipe_data_change(recipe_id)
  end)
end

function M:_on_recipe_data_change(recipe_id)
  if self._card_items == nil then
    return
  end
  if recipe_id == nil then
    self:_refresh()
    return
  end
  for i = 1, #self._card_items do
    local cls = self._card_items[i]
    if cls.recipe_id == recipe_id then
      cls:set_data(recipe_id, i)
      cls:set_select(cls == self._cur_card_cls)
      local set_cfg = recipe_module:get_group_item_cfg_by_id(self._group_id)
      if set_cfg ~= nil then
        self:_refresh_group_info(set_cfg)
      end
      return
    end
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_back)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_back, pack(self, M._on_btn_back_click))
  self:bind_callback(self._btn_left, function()
    self:_switch_group(-1)
  end)
  self:bind_callback(self._btn_right, function()
    self:_switch_group(1)
  end)
end

function M:_on_btn_back_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
end

function M:_switch_group(offset)
  local count = self._group_ids ~= nil and #self._group_ids or 0
  if count <= 1 then
    return
  end
  self._group_index = (self._group_index - 1 + offset) % count + 1
  self._group_id = self._group_ids[self._group_index]
  self._cur_card_cls = nil
  self:_refresh()
end

function M:_setup_groups(extra_data)
  self._group_ids = {}
  if extra_data.group_ids ~= nil and #extra_data.group_ids > 0 then
    for _, id in ipairs(extra_data.group_ids) do
      if recipe_module:get_group_item_cfg_by_id(id) ~= nil then
        table.insert(self._group_ids, id)
      end
    end
  else
    for _, id in ipairs(recipe_module:get_all_diy_group_ids()) do
      if recipe_module:get_group_item_cfg_by_id(id) ~= nil then
        table.insert(self._group_ids, id)
      end
    end
  end
  self._group_index = 1
  for i, id in ipairs(self._group_ids) do
    if id == extra_data.group_id then
      self._group_index = i
      break
    end
  end
  self._group_id = self._group_ids[self._group_index] or extra_data.group_id
  self._cur_card_cls = nil
end

function M:_refresh()
  local set_cfg = recipe_module:get_group_item_cfg_by_id(self._group_id)
  if set_cfg == nil then
    Logger.LogError("RecipeGroupInfoPage:_refresh set cfg nil, group_id=" .. tostring(self._group_id))
    return
  end
  self._recipe_ids = recipe_module:get_recipe_cfg_ids_by_group_id(self._group_id) or {}
  self:_refresh_group_info(set_cfg)
  self:_refresh_sources()
  self:_refresh_cards()
end

function M:_refresh_sources()
  local source_ids = recipe_module:get_card_source_ids_by_group_id(self._group_id)
  local count = #source_ids
  for i = 1, count do
    local cls = self._source_items[i]
    if cls == nil then
      local trans = self._source_parent:AddChildFromPrefab(self._obj_source.transform, tostring(i))
      UIUtil.set_active(trans, true)
      cls = self:add_panel(source_item_cls_name, trans.gameObject)
      self._source_items[i] = cls
    end
    cls:refresh(source_ids[i])
  end
  for i = count + 1, #self._source_items do
    self._source_items[i]:set_active(false)
  end
end

function M:_refresh_group_info(set_cfg)
  local cur_num = #(recipe_module:get_has_recipe_ids_by_group_id(self._group_id) or {})
  UIUtil.set_text(self._txt_sub_name, set_cfg.name)
  UIUtil.set_text(self._txt_group_name, set_cfg.name)
  UIUtil.set_text(self._txt_num, string.format("%s/%s", cur_num, #self._recipe_ids))
  UIUtil.set_image(self._img_group, set_cfg.icon, self:get_load_proxy())
  local can_switch = self._group_ids ~= nil and #self._group_ids > 1
  UIUtil.set_active(self._btn_left, can_switch)
  UIUtil.set_active(self._btn_right, can_switch)
end

function M:_refresh_cards()
  local count = #self._recipe_ids
  for i = 1, #self._card_items do
    self._card_items[i]:set_active(false, true)
  end
  for i = 1, count do
    local cls = self._card_items[i]
    if cls == nil then
      local trans = self._card_parent:AddChildFromPrefab(self._obj_card.transform, tostring(i))
      UIUtil.set_active(trans, true)
      cls = self:add_panel(diy_card_item_cls_name, trans.gameObject, {
        on_click = pack(self, M._on_card_click)
      })
      self._card_items[i] = cls
    end
    cls:set_active(true)
    cls:set_data(self._recipe_ids[i], i)
  end
end

function M:_on_card_click(cls)
  if self._is_card_click_locked then
    return
  end
  if not (cls and cls.recipe_id) or cls.recipe_id <= 0 then
    Logger.LogError("RecipeGroupInfoPage:_on_card_click cls invalid or recipe_id<=0")
    return
  end
  self._is_card_click_locked = true
  if self._cur_card_cls ~= nil and self._cur_card_cls ~= cls then
    self._cur_card_cls:set_select(false)
  end
  self._cur_card_cls = cls
  local show_ids = {}
  local click_index = 0
  for _, recipe_id in ipairs(self._recipe_ids) do
    if recipe_module:get_recipe_data_by_id(recipe_id) ~= nil then
      table.insert(show_ids, recipe_id)
      if recipe_id == cls.recipe_id then
        click_index = #show_ids
      end
    end
  end
  recipe_module:set_cur_recipe_index(click_index)
  recipe_module:open_diy_recipe_info_page(cls.recipe_id, show_ids)
end

function M:on_destroy()
  self._card_items = nil
  self._card_parent = nil
  self._cur_card_cls = nil
  self._source_items = nil
  self._source_parent = nil
  self._recipe_ids = nil
  self._group_ids = nil
  base.on_destroy(self)
end

return M
