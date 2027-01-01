local M = G.Class("DIYCardItem", G.UIPanel)
local base = G.UIPanel
local empty_state = {normal = 0, empty = 1}
local make_state = {can_make = 0, cannot_make = 1}

function M:on_create()
  base.on_create(self)
  local extra_data = self:get_extra_data() or {}
  self._on_click = extra_data.on_click
  self:bind_callback(self._tog_select, pack(self, M._on_toggle))
  if not_null(self._btn_collection) then
    self:bind_callback(self._btn_collection, pack(self, M._on_btn_collection_click))
  end
end

function M:set_data(recipe_id, index)
  self.recipe_id = recipe_id
  self.index = index
  self._raw_data = recipe_module:get_recipe_data_by_id(recipe_id)
  local recipe_cfg = recipe_module:get_recipe_cfg_by_id(recipe_id)
  local item_cfg
  if not is_null(recipe_cfg) then
    item_cfg = item_module:get_cfg_by_id(recipe_cfg.itemid)
    local group_cfg = recipe_module:get_group_cfg_by_recipe_cfg(recipe_cfg)
    if not is_null(group_cfg) then
      UIUtil.set_image(self._img_bg, group_cfg.cardpath, self:get_load_proxy())
    end
  end
  local is_obtained = self._raw_data ~= nil and item_cfg ~= nil
  self._ui_state_group_state_quilty:SetState(is_obtained and (item_cfg.rank or 0) or 0)
  if not_null(self._ui_state_group_state_make) then
    local can_make = is_obtained and recipe_module:check_can_make(recipe_id, recipe_cfg) or false
    self._ui_state_group_state_make:SetState(can_make and make_state.can_make or make_state.cannot_make)
  end
  if item_cfg ~= nil then
    item_module:set_item_big_icon(self._img_icon, recipe_cfg.itemid, nil, self:get_load_proxy())
    item_module:set_tool_icon_mat_by_durable(self._img_icon, back_bag_module:get_make_id_by_cfg_id(recipe_cfg.itemid), self:get_load_proxy())
    UIUtil.set_text(self._txt_label, item_cfg.name)
  else
    UIUtil.set_text(self._txt_label, "")
  end
  self._ui_state_group_state_empty:SetState(is_obtained and empty_state.normal or empty_state.empty)
  self:_refresh_collection()
  self:_refresh_made_and_packet(is_obtained and recipe_cfg.itemid or nil)
  self:refresh_red_point()
  self:refresh_tracking_point_state()
  self:set_select(false)
end

function M:_refresh_made_and_packet(item_id)
  if not_null(self._trans_img_maked) then
    local is_maked = item_id ~= nil and red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_card_book, self.recipe_id * 10) or false
    UIUtil.set_active(self._trans_img_maked, is_maked)
  end
  if not_null(self._trans_img_packet) then
    local has_in_packet = item_id ~= nil and item_module:get_item_total_num_by_cfg_id(item_id) > 0 or false
    UIUtil.set_active(self._trans_img_packet, has_in_packet)
  end
end

function M:set_select(is_select)
  if not_null(self._tog_select) then
    self._tog_select:SetIsOnWithoutNotify(is_select or false)
  end
end

function M:refresh_red_point()
  local is_new = self._raw_data ~= nil and red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_card_book, self.recipe_id)
  self._red_point:ShowRedPoint(is_new and RedPointType.NewRp or RedPointType.None)
end

function M:refresh_tracking_point_state()
  if is_null(self._trans_tracking_item) then
    return
  end
  local recipe_cfg = recipe_module:get_recipe_cfg_by_id(self.recipe_id)
  if self._raw_data == nil or is_null(recipe_cfg) then
    UIUtil.set_active(self._trans_tracking_item, false)
    return
  end
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  local is_show_point = tracking_module:is_show_tracking_point_by_item_id(recipe_cfg.itemid, tracking_data, false)
  UIUtil.set_active(self._trans_tracking_item, is_show_point)
  if is_show_point and not_null(self._ui_state_group_style) then
    local state = tracking_module:get_tracking_point_style(tracking_data.track_type, tracking_data.source_type, tracking_data.source_id)
    self._ui_state_group_style:SetState(state)
  end
end

function M:_refresh_collection()
  if is_null(self._btn_collection) then
    return
  end
  local is_like = self._raw_data ~= nil and self._raw_data.IsLike or false
  UIUtil.set_active(self._btn_collection, is_like)
  self._btn_collection:SetSelect(is_like)
end

function M:_on_toggle(is_on)
  if not is_on then
    self:set_select(true)
    return
  end
  if self._raw_data == nil then
    return
  end
  if red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_card_book, self.recipe_id) then
    red_point_module:delete_record_with_id(red_point_module.red_point_type.diy_card_book, self.recipe_id)
    self._red_point:ShowRedPoint(RedPointType.None)
  end
  if self._on_click then
    self._on_click(self)
  end
end

function M:_on_btn_collection_click()
  if self._raw_data == nil then
    return
  end
  CsRecipeManagerUtil.ChangeLikeRecipeReq(self.recipe_id)
end

return M
