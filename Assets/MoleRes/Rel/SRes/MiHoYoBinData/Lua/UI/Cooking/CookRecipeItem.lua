local M = G.Class("CookRecipeItem", "UI/Cooking/CookRecipeBaseItem")
local base = G.CookRecipeBaseItem
local item_state = {
  can_make = 0,
  not_can_make = 1,
  lock = 2,
  chef_level_lock = 3,
  cookware_lock = 4,
  null = 5
}
local tag_state = {
  order = 0,
  new = 1,
  unlearned = 2,
  null = 3
}

function M:init()
  base.init(self)
  self._is_order = false
  self._is_learned = false
  self._is_show_tag = false
  self._player_buff_item = nil
  self._is_show_red_point = false
  self._item_state = item_state.can_make
end

function M:on_create()
  base.on_create(self)
  self._player_buff_item = self:add_panel(player_module.player_buff_item_cls_name, self._trans_player_buff_item)
  if not is_null(self._btn_favorite) then
    self:bind_callback(self._btn_favorite, pack(self, M._on_btn_favorite_click))
  end
end

function M:_on_btn_favorite_click()
  local recipe_id = self._recipe_id or 0
  if recipe_id <= 0 then
    return
  end
  cooking_module:toggle_cook_recipe_favorite(recipe_id)
end

function M:refresh(cls_data, recipe_id, ingredient_volume_ui_type)
  base.refresh(self, cls_data, recipe_id, ingredient_volume_ui_type)
  self._is_show_tag = true
  self._is_order = cls_data and cls_data.is_order
  self._is_learned = cls_data and cls_data.is_learned
  self._is_show_red_point = cls_data and cls_data.is_new and self._is_learned
  self._item_state = item_state.can_make
  if is_null(cls_data) or is_null(cls_data.server_data) then
    self._is_show_tag = false
    self._item_state = item_state.null
  elseif not cls_data.chef_level_unlocked then
    self._is_show_tag = false
    self._item_state = item_state.chef_level_lock
  elseif cls_data.cookware_unlocked == false then
    self._is_show_tag = false
    self._item_state = item_state.cookware_lock
  elseif not cls_data.is_learned then
    self._item_state = item_state.lock
  elseif not cls_data.can_make then
    self._item_state = item_state.not_can_make
  end
  self._ui_state_group_display:SetState(self._item_state)
  self:_refresh_unlock_lv_ui()
  self:_refresh_tag()
  self:_refresh_buff_ui()
  self:_refresh_favorite_ui()
  self:_refresh_lv_ui()
end

function M:_refresh_unlock_lv_ui()
  if is_null(self._txt_unlock_lv) then
    return
  end
  local need_lv = 0
  if not is_null(self.cfg) then
    need_lv = self.cfg.cheflevel or 0
  end
  UIUtil.set_text(self._txt_unlock_lv, need_lv)
end

function M:_refresh_lv_ui()
  if is_null(self._state_group_lv) then
    return
  end
  local lv = 1
  local server_data = self._cls_data and self._cls_data.server_data
  if not is_null(server_data) then
    lv = server_data.Lv or 1
  end
  if lv < 1 then
    lv = 1
  end
  self._state_group_lv:SetState(lv - 1)
end

function M:_refresh_favorite_ui()
  local is_favorite = self._cls_data and self._cls_data.is_favorite or false
  if not is_null(self._obj_pinned) then
    UIUtil.set_active(self._obj_pinned, is_favorite)
  end
end

function M:add_btn_click(call_back)
  base.add_btn_click(self, function(recipe_id)
    if self._item_state == item_state.chef_level_lock then
      local need_lv = 0
      if not is_null(self.cfg) then
        need_lv = self.cfg.cheflevel or 0
      end
      UIUtil.show_tips_by_text_id("Cook_Recipe_Unlock_Level_Tips", need_lv)
      return
    end
    if self._item_state == item_state.cookware_lock then
      UIUtil.show_tips_by_text_id("Cook_Make_Unlock_Cookware_Tips")
      return
    end
    call_back(recipe_id)
    if self._is_show_red_point then
      cooking_module:set_cook_recipe_red_state_to_read(recipe_id)
      self._is_show_red_point = false
      self._cls_data.is_new = cooking_module:get_cook_recipe_red_state(recipe_id)
      self:_refresh_tag()
      lua_event_module:send_event(lua_event_module.event_type.refresh_cook_recipe_red_state)
    end
  end)
end

function M:refresh_cfg_ui()
  base.refresh_cfg_ui(self)
  if is_null(self.cfg) then
    return
  end
  UIUtil.set_text(self._txt_make_time, self.cfg.cooktime)
end

function M:_refresh_tag()
  local ui_state = tag_state.null
  if self._is_show_tag then
    if self._is_order then
      ui_state = tag_state.order
    elseif self._is_show_red_point then
      ui_state = tag_state.new
    elseif not self._is_learned then
      ui_state = tag_state.unlearned
    end
  end
  self._ui_state_group_tag:SetState(ui_state)
  if self._is_show_red_point then
    self._red_point:ShowRedPoint(RedPointType.NewRp)
  end
end

function M:_refresh_buff_ui()
  if self._player_buff_item then
    local buff_id = 0
    if not_null(self.cfg) and self._is_learned then
      buff_id = self.cfg.IconBuffId
    end
    self._player_buff_item:refresh(buff_id, nil)
  end
end

return M
