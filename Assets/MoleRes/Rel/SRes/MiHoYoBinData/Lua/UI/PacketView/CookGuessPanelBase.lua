local M = G.Class("CookGuessPanelBase", G.UIPanel)
local base = G.UIPanel
local ingredient_state = {
  lock = 0,
  unlock = 1,
  error = 2
}

function M:init()
  base.init(self)
  self._recipe_data = nil
  self._recipe_cfg = nil
  self._all_items = nil
  self._recipe_id = 0
  self._change_info = nil
  self._is_show_cookware = false
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh()
  self:_refresh_ui()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:set_recipe_id(recipe_id)
  self._recipe_id = recipe_id
end

function M:_refresh()
  local extra_data = self:get_extra_data() or {}
  self._change_info = extra_data.change_info
  self._is_show_cookware = extra_data.is_show_cookware
  self._recipe_data = CsCookModuleUtil.GetCookRecipeDataById(self._recipe_id)
end

function M:_refresh_ui()
  if is_null(self._recipe_data) then
    return
  end
  self._recipe_cfg = self._recipe_data.Cfg
  local item_id = self._recipe_cfg.itemid
  item_module:set_item_icon(self._img_recipe_icon, item_id, nil, nil, self:get_load_proxy())
  item_module:set_item_name(self._txt_recipe_name, item_id)
  self:_refresh_rank(item_id)
  self:_refresh_type_ui(self._recipe_cfg.category)
  self:_refresh_items()
end

function M:_refresh_rank(item_id)
  local item_cfg = item_module:get_cfg_by_id(item_id)
  local ui_state = 0
  if item_cfg then
    ui_state = item_cfg.rank
  end
  self._ui_state_group_rank:SetState(ui_state)
end

function M:_refresh_type_ui(category_id)
  if is_null(self._txt_type) then
    return
  end
  local cfg = ExcelDataUtil.get_value(typeof(BCookRecipeCategoryCfg), category_id)
  UIUtil.set_active(self._txt_type, cfg.desc)
end

function M:_refresh_items()
  if self._all_items == nil then
    self._all_items = {}
  end
  local infos = cooking_module:get_all_ingredient_info(self._recipe_cfg.cookrecipeid)
  local max_num = math.max(#self._all_items, #infos)
  for i = 1, max_num do
    local cls = self._all_items[i]
    local info = infos[i]
    if cls == nil then
      local trans = self._trans_item_parent:AddChildFromPrefab(self._trans_lock_item)
      cls = self:add_panel(common_ui_module.common_item_cls_name, trans)
      cls.tag_item = cls:add_panel("UI/PacketView/IngredientTagItem", cls._ingredienttagitem)
      self._all_items[i] = cls
    end
    self:_refresh_lock_item(cls, info, i)
  end
end

function M:_refresh_lock_item(cls, info, index)
  local is_nil = is_null(info)
  cls:set_active(not is_nil)
  if is_nil then
    return
  end
  local state = ingredient_state.lock
  local is_play_anim = false
  if self._recipe_data:IngredientCellIsUnlockByIndex(index - 1) then
    state = ingredient_state.unlock
  end
  if not is_null(self._change_info) and state ~= ingredient_state.unlock then
    state = ingredient_state.error
  end
  self:set_tag_ui(cls, info, state)
  LayoutRebuilder.ForceRebuildLayoutImmediate(cls.trans)
end

function M:set_tag_ui(cls, info, state)
  cls.tag_item:refresh(info, state == ingredient_state.unlock)
  cls._state_group_type:SetState(state)
end

return M
