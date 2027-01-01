local M = G.Class("DIYRecipeItem", G.UIBase)
local base = G.UIBase

function M:on_create()
  base.on_create(self)
  self._temp_tracking_index = nil
  self._on_recipe_item_click = self:get_extra_data().on_recipe_item_click
  local parent = self.trans.parent
  local scale = parent:GetSizeDeltaX() / self.trans:GetSizeDeltaX()
  self.trans:SetLocalScale(scale, scale, scale)
  self._star_objs = {
    self._star
  }
  self:bind_callback(self._btn, pack(self, M.press_item))
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.Tutorial.OnTutorialStart, function()
    if self.game_obj.activeInHierarchy then
      self:set_tutorial_key()
    end
  end)
end

function M:on_disable()
  base.on_disable(self)
  self:clear_data()
end

function M:press_item()
  if self._raw_data then
    self._on_recipe_item_click(self)
    if red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_card_book, self.recipe_id) then
      red_point_module:delete_record_with_id(red_point_module.red_point_type.diy_card_book, self.recipe_id)
      self._red_point_container:ShowRedPoint(RedPointType.None)
    end
  end
end

function M:set_data(recipe_id, index, temp_tracking_index)
  self.recipe_id = recipe_id
  self._temp_tracking_index = temp_tracking_index
  self.index = index
  self:_refresh()
  self:refresh_diy_card_red_point()
  self:refresh_diy_card_is_maked()
  self:set_tutorial_key()
end

function M:clear_data()
  self.recipe_id = nil
  self._raw_data = nil
  self.index = 0
end

function M:_refresh()
  self._raw_data = recipe_module:get_recipe_data_by_id(self.recipe_id)
  local recipe_cfg = recipe_module:get_recipe_cfg_by_id(self.recipe_id)
  local group_cfg = recipe_module:get_group_cfg_by_recipe_cfg(recipe_cfg)
  if self._raw_data ~= nil then
    local item_id = recipe_cfg.itemid
    local item_cfg = item_module:get_cfg_by_id(item_id)
    item_module:set_item_big_icon(self._img_icon, recipe_cfg.itemid, nil, self.holder:get_load_proxy())
    item_module:set_tool_icon_mat_by_durable(self._img_icon, back_bag_module:get_make_id_by_cfg_id(item_id), self:get_load_proxy())
    UIUtil.set_text(self._txt_recipe_name, item_cfg.name)
    UIUtil.set_active(self._not_collected, false)
    UIUtil.set_active(self._img_like, self._raw_data.IsLike or false)
    if group_cfg then
      UIUtil.set_image(self._img_group_bg, group_cfg.cardpath, self.holder:get_load_proxy())
      UIUtil.set_image(self._img_group_back_bg, group_cfg.cardbackpath, self.holder:get_load_proxy())
    end
    self:_set_recipe_quality(item_id)
    UIUtil.set_active(self._img_packet, self:_artifact_is_has_in_packet(item_id))
  else
    UIUtil.set_active(self._not_collected, true)
    if group_cfg then
      UIUtil.set_image(self._img_group_back_bg, group_cfg.cardbackpath, self.holder:get_load_proxy())
    end
  end
  self:set_select(false)
  self:refresh_tracking_point_state()
end

function M:_set_recipe_quality(item_id)
  local cfg = item_module:get_cfg_by_id(item_id)
  if cfg == nil then
    return
  end
  self._ui_state_group_quality:SetState(cfg.rank)
end

function M:set_select(is_select)
  UIUtil.set_active(self._selected, is_select or false)
end

function M:_artifact_is_has_in_packet(item_id)
  local num = item_module:get_item_total_num_by_cfg_id(item_id)
  if 0 < num then
    return true
  end
  return false
end

function M:refresh_diy_card_red_point()
  local is_new = self._raw_data ~= nil and red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_card_book, self.recipe_id)
  self._red_point_container:ShowRedPoint(is_new and RedPointType.NewRp or RedPointType.None)
end

function M:refresh_diy_card_is_maked()
  UIUtil.set_active(self._img_maked, red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_card_book, self.recipe_id * 10))
  if recipe_module.is_tool_table then
    UIUtil.set_active(self._can_make, self.holder:check_can_make(self.recipe_id))
  else
    UIUtil.set_active(self._can_make, recipe_module.is_tool_table)
  end
end

function M:set_tutorial_key()
  local dynamic_tutorial_ui_key = tutorial_module:check_tutorial_dynamic_key(GraphDynamicUIKeyType.HandBookCard, self.index)
  if dynamic_tutorial_ui_key and dynamic_tutorial_ui_key ~= 0 and self._tutorial_marker then
    self._tutorial_marker:ActiveDynamicTutorialKey(dynamic_tutorial_ui_key)
  end
  dynamic_tutorial_ui_key = tutorial_module:check_tutorial_dynamic_key(GraphDynamicUIKeyType.HandBookCardById, self.recipe_id)
  if dynamic_tutorial_ui_key and dynamic_tutorial_ui_key ~= 0 and self._tutorial_marker then
    self._tutorial_marker:ActiveDynamicTutorialKey(dynamic_tutorial_ui_key)
  end
end

function M:refresh_tracking_point_state()
  local recipe_cfg = recipe_module:get_recipe_cfg_by_id(self.recipe_id)
  if is_null(recipe_cfg) then
    return
  end
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  local is_show_point = false
  if self._temp_tracking_index then
    is_show_point = tracking_module:is_show_tracking_point_by_item_id_and_node_index(recipe_cfg.itemid, tracking_data, self._temp_tracking_index)
  else
    is_show_point = tracking_module:is_show_tracking_point_by_item_id(recipe_cfg.itemid, tracking_data, false)
  end
  UIUtil.set_active(self._obj_tracking_point, is_show_point)
  if is_show_point then
    local state = tracking_module:get_tracking_point_style(tracking_data.track_type, tracking_data.source_type, tracking_data.source_id)
    self._ui_state_group_hint_type:SetState(state)
  end
end

return M
