local M = G.Class("CookRecipeDetailPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Cooking/CookRecipeDetailPanel"
  self._selected_id = 0
  self._tag_group_item = nil
  self._cook_recipe_cfg = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_show_cook_item_detail, pack(self, M._on_btn_show_cook_item_detail_click))
  self:bind_callback(self._btn_lv_info, pack(self, M._on_btn_lv_info_click))
  if not is_null(self._tog_favorite) then
    self:bind_callback(self._tog_favorite, pack(self, M._on_tog_favorite))
  end
end

function M:_on_btn_show_cook_item_detail_click()
  if is_null(self._cook_recipe_cfg) then
    return
  end
  local is_learned = CsCookModuleUtil.CookRecipeIsLearned(self._cook_recipe_cfg.cookrecipeid)
  local data = {
    cfg_id = self._cook_recipe_cfg.itemid,
    num = back_bag_module:get_item_num(self._cook_recipe_cfg.itemid),
    is_learned = is_learned
  }
  UIManagerInstance:open("UI/Cooking/CookRecipeItemInfoDialog", data)
end

function M:_on_btn_lv_info_click()
  cooking_module:open_cook_proficiency_details_dialog(cooking_module:get_selected_recipe_id())
end

function M:_on_tog_favorite(is_on)
  if self._ignore_favorite_tog then
    return
  end
  local recipe_id = cooking_module:get_selected_recipe_id() or 0
  if recipe_id <= 0 then
    return
  end
  if not cooking_module:set_cook_recipe_favorite(recipe_id, is_on) then
    self:refresh_favorite_ui()
  end
end

function M:refresh()
  local recipe_id = cooking_module:get_selected_recipe_id()
  if recipe_id <= 0 then
    return
  end
  self._cook_recipe_cfg = ExcelDataUtil.get_value(typeof(BCookRecipeCfg), recipe_id)
  if is_null(self._cook_recipe_cfg) then
    return
  end
  local recipe_data = CsCookModuleUtil.GetCookRecipeDataById(self._cook_recipe_cfg.cookrecipeid)
  local lv = 1
  if not is_null(recipe_data) then
    lv = recipe_data.Lv or 1
  end
  self:_refresh_lv_ui(lv)
  self:refresh_favorite_ui()
  self._selected_id = recipe_id
  self:_refresh_cfg_ui()
end

function M:_refresh_lv_ui(lv)
  if is_null(self._state_group_lv) then
    return
  end
  lv = lv or 1
  if lv < 1 then
    lv = 1
  end
  self._state_group_lv:SetState(lv - 1)
end

function M:refresh_favorite_ui()
  local recipe_id = 0
  if not is_null(self._cook_recipe_cfg) then
    recipe_id = self._cook_recipe_cfg.cookrecipeid or 0
  end
  if recipe_id <= 0 then
    recipe_id = cooking_module:get_selected_recipe_id() or 0
  end
  local can_favorite = cooking_module:can_favorite_cook_recipe(recipe_id)
  local is_favorite = cooking_module:is_cook_recipe_favorite(recipe_id)
  if is_null(self._tog_favorite) then
    return
  end
  UIUtil.set_active(self._tog_favorite, can_favorite)
  self._ignore_favorite_tog = true
  if self._tog_favorite.SetIsOnWithoutNotify then
    self._tog_favorite:SetIsOnWithoutNotify(is_favorite)
  else
    self._tog_favorite.isOn = is_favorite
  end
  self._ignore_favorite_tog = false
end

function M:_refresh_cfg_ui()
  local item_cfg = item_module:get_cfg_by_id(self._cook_recipe_cfg.itemid)
  if is_null(item_cfg) then
    return
  end
  item_module:set_item_icon(self._img_recipe_icon, self._cook_recipe_cfg.itemid, item_cfg, nil, self:get_load_proxy())
  item_module:set_item_name(self._txt_recipe_name, self._cook_recipe_cfg.itemid)
  self:_refresh_tag_group()
  self:_refresh_native_range_tag_ui()
  self._ui_state_group_quality:SetState(item_cfg.rank)
  local effect_str = item_module:get_buff_str_by_cook_recipe_id(0, self._cook_recipe_cfg, UIUtil.get_text_by_id("Buff_Recipe_Chance_Desc"))
  UIUtil.set_text(self._txt_additional_effects, effect_str)
end

function M:_refresh_tag_group()
  local id_cfg = item_module:get_id_cfg_by_id(self._cook_recipe_cfg.itemid)
  if is_null(id_cfg) then
    return
  end
  local show_tags = list_to_table(id_cfg.GameplayShowTags)
  local is_show = 0 < #show_tags
  UIUtil.set_active(self._trans_tag_group_parent, is_show)
  if not is_show then
    return
  end
  local tag_info = {tags = show_tags}
  if self._tag_group_item == nil then
    self._tag_group_item = self:add_panel("UI/PacketView/TagGroupItem", self._trans_tag_group_parent)
  end
  self._tag_group_item:refresh(tag_info)
end

function M:_refresh_native_range_tag_ui()
  local id_cfg = item_module:get_id_cfg_by_id(self._cook_recipe_cfg.itemid)
  if is_null(id_cfg) then
    UIUtil.set_active(self._obj_native_range, false)
    return
  end
  local tag = id_cfg.NativeRangeTag
  UIUtil.set_active(self._obj_native_range, 0 < tag)
  if 0 < tag then
    UIUtil.set_text(self._txt_native_range, TagUtil.get_tag_name_in_game(tag))
    UIUtil.set_image(self._img_native_range_icon, TagUtil.get_tag_icon(tag), self:get_load_proxy())
  end
end

return M
