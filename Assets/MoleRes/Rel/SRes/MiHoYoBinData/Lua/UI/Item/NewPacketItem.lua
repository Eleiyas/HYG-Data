local item_states = {
  lock = 0,
  unlock_and_empty = 1,
  unlock_and_not_empty = 2
}
local tag_states = {
  no_tag = 0,
  tag_hold = 1,
  tag_wear = 2,
  tag_protected = 3,
  tag_in_selected = 4,
  tag_perfect = 5
}
local npc_cloth_states = {normal = 0, npc_cloth = 1}
local M = G.Class("NewPacketItem", G.UIBase)
local base = G.UIBase
local color_util = gelian_market_module.color_util

function M:on_create()
  base.on_create(self)
  self._index = 0
  self._cur_num = 0
  self._is_show_crown = false
  self._is_show_star = false
  self._item_data = nil
  self._npc_id = nil
  self._cur_item_select_type = back_bag_module.packet_item_select_type.one_selected
  self._cls = item_module:init_item_cls(self._content, item_module.quality_ui_type.def)
  if not_null(self._obj_trend) then
    self._img_trend_arrow = UIUtil.find_cmpt(self._obj_trend.transform, "obj_icon_arrow", typeof(ImageEx))
  end
end

function M:refresh()
  self._index = -1
  self._item_data = self:get_extra_data()
  self._npc_id = self._item_data.npc_id or 0
  if is_null(self._item_data.server_data) then
    self:_refresh_empty()
    return
  end
  self._cur_item_select_type = self._item_data.item_select_type or back_bag_module.packet_item_select_type.one_selected
  self._is_lock = self._item_data.is_lock or self._item_data.dynamic_lock_state
  self:_refresh_npc_cloth_state()
  if is_null(self._item_data.server_data.cfg) then
    return
  end
  self._index = self._item_data.index
  self._is_show_crown = item_module:is_show_crown(0, self._item_data.server_data)
  self._is_show_star = item_module:is_show_star(0, self._item_data.server_data)
  local display_count = self._item_data.show_count or self._item_data.server_data.Count
  item_module:set_item_cls(self._cls, self._item_data.server_data.cfg.id, display_count, self:get_load_proxy(), self._item_data.server_data)
  if self._item_data.is_set_tutorial then
    self._tutorial_marker:ActiveDynamicTutorialKey(self._item_data.tutorial_ui_key or 0)
    self._item_data.is_set_tutorial = false
  end
  self._ui_state_group_lock:SetState(item_states.unlock_and_not_empty)
  if self._is_lock then
    self._canvas_group.alpha = 0.2
    self._canvas_group.interactable = false
  else
    self._canvas_group.alpha = 1
    self._canvas_group.interactable = true
  end
  self._is_insect_battle = self._item_data.is_insect_battle
  self:_refresh_dyeing()
  self:refresh_select()
  self:refresh_new_tag()
  self:refresh_trend()
  self:_refresh_foodmarket_up()
  self:_set_npc_icon(self._npc_id)
  self:_refresh_tag_ui()
end

function M:_refresh_tag_ui()
  local is_in_creature_tank = CsCreatureTankModuleUtil.IsItemInCreatureTank(self._item_data.server_data.GUID)
  local is_show_tag = false
  local bag_show_tag = back_bag_module.bag_show_type.none
  local farming_slot_index = 0
  if 0 < self._npc_id then
    is_show_tag = npc_module:clothe_is_equip_by_npc_id(self._npc_id, self._item_data.server_data)
  else
    if self.holder and self.holder.holder then
      bag_show_tag = self.holder.holder.bag_show_type
    end
    if bag_show_tag == back_bag_module.bag_show_type.farming then
      farming_slot_index = CsQuickFarmingModuleUtil.GetSlotIndexForStack(self._item_data.guid)
      is_show_tag = 0 < farming_slot_index
    else
      is_show_tag = back_bag_module:item_is_equip(self._item_data.server_data) or self._item_data.server_data.isShowProtectedTag
    end
  end
  local tag_state = tag_states.no_tag
  if is_show_tag or is_in_creature_tank or self._is_insect_battle then
    if is_in_creature_tank or self._is_insect_battle or 0 < farming_slot_index then
      tag_state = tag_states.tag_in_selected
    elseif item_module:is_clothing(self._item_data.server_data.ConFigID) then
      tag_state = tag_states.tag_wear
    elseif item_module:is_handheld_tool(self._item_data.server_data.ConFigID) then
      tag_state = tag_states.tag_hold
    else
      tag_state = tag_states.tag_protected
    end
  elseif item_module:is_food_perfect(self._item_data.server_data) then
    tag_state = tag_states.tag_perfect
  end
  self._ui_state_group_tag:SetState(tag_state)
end

function M:_refresh_empty()
  self._ui_state_group_lock:SetState(item_states.unlock_and_empty)
  self._canvas_group.interactable = true
  self._canvas_group.alpha = 1
  self:refresh_select()
  self:_refresh_npc_cloth_state()
  if not_null(self._trans_foodmarket_up) then
    UIUtil.set_active(self._trans_foodmarket_up, false)
  end
end

function M:_refresh_npc_cloth_state()
  if is_null(self._state_group_npc_cloth) then
    return
  end
  local item_id = self._item_data and self._item_data.server_data and self._item_data.server_data.ConFigID or 0
  local is_npc_cloth = item_module:is_npc_cloth(item_id)
  self._state_group_npc_cloth:SetState(is_npc_cloth and npc_cloth_states.npc_cloth or npc_cloth_states.normal)
end

function M:set_as_last_sibling()
  self.trans:SetAsLastSibling()
end

function M:get_btn()
  return self._cls.btn
end

function M:get_trans()
  return self.trans
end

function M:get_btn_subtract()
  return self._btn_subtract
end

function M:_refresh_dyeing()
  if self._trans_dyeing_icon == nil then
    return
  end
  if not item_module:is_furniture(self._item_data.server_data.ConFigID) or not furniture_dyeing_module:can_item_dyeing_by_guid(self._item_data.guid) then
    UIUtil.set_active(self._trans_dyeing_icon, false)
    return
  end
  UIUtil.set_active(self._trans_dyeing_icon, true)
  local already_dyeing = furniture_dyeing_module:has_already_dyeing_by_guid(self._item_data.guid)
  UIUtil.set_active(self._trans_not_dyeing_icon, not already_dyeing)
  UIUtil.set_active(self._trans_already_dyeing_icon, already_dyeing)
end

function M:refresh_select()
  self:_refresh_select_ui()
  self:get_btn():SetSelect(self:_is_selected())
end

function M:get_index()
  return self._index or -1
end

function M:set_cur_num_txt(num, is_refresh_txt)
  self._cur_num = num or 0
  if is_refresh_txt then
    self._cur_num = math.modf(self._cur_num)
    local max_num = 0
    if self._item_data.server_data then
      max_num = self._item_data.show_count or self._item_data.server_data.Count
    end
    UIUtil.set_text(self._txt_cur_num, string.format("%s/%s", self._cur_num, max_num))
  end
end

function M:set_lock()
  self._ui_state_group_lock:SetState(item_states.lock)
end

function M:_set_npc_icon(npc_id)
  if is_null(self._img_npc_head) then
    return
  end
  UIUtil.set_active(self._img_npc_head, 0 < npc_id and not CsNPCDressUpModuleUtil.IsFromUserByNpcIdAndItemGuid(npc_id, self._item_data.server_data.MakeGUID))
  if 0 < npc_id then
    npc_module:set_npc_icon_by_id(self._img_npc_head, npc_id, self:get_load_proxy())
  end
end

function M:_is_selected()
  if is_null(self._item_data.server_data) then
    return false
  end
  return self.holder:get_item_select_state_by_guid(self._item_data.server_data.GUID)
end

function M:_refresh_select_ui()
  UIUtil.set_active(self._obj_select, self:_is_selected())
  self._ui_state_group_item_select:SetState(self._cur_item_select_type - 1)
  if self._cur_item_select_type ~= back_bag_module.packet_item_select_type.num_multi_selected then
    return
  end
  self:set_cur_num_txt(self._cur_num, true)
end

function M:is_new()
  if self._item_data.is_show_new_tag and not is_null(self._item_data.server_data) then
    return self._item_data.is_new_tag_visible == true
  end
  return false
end

function M:refresh_new_tag()
  UIUtil.set_active(self._obj_new, self:is_new())
end

function M:_refresh_foodmarket_up()
  if is_null(self._trans_foodmarket_up) then
    return
  end
  local is_up = gelian_market_module.season_up_util.get_up_info(self._item_data.server_data)
  UIUtil.set_active(self._trans_foodmarket_up, is_up == true)
end

function M:refresh_trend()
  local bag_show_tag = back_bag_module.bag_show_type.none
  if self.holder and self.holder.holder then
    bag_show_tag = self.holder.holder.bag_show_type
  end
  if bag_show_tag ~= back_bag_module.bag_show_type.gelian_market then
    UIUtil.set_active(self._ui_state_trend, false)
    return
  end
  local trend_value = gelian_market_module.sell_util.get_display_trend_value(self._item_data.trend_value, self._item_data.server_data)
  local is_show = trend_value and trend_value ~= 0 and trend_value ~= 100
  UIUtil.set_active(self._ui_state_trend, is_show)
  if is_show then
    local is_rise = 100 < trend_value
    self._ui_state_trend:SetState(is_rise and 0 or 1)
    if not_null(self._obj_trend) and not_null(self._img_trend_arrow) then
      UIUtil.set_image_color(self._img_trend_arrow, color_util.get_direction_color_key(is_rise, true))
    end
  end
end

function M:deactive_tutorial()
  if self._tutorial_marker then
    self._tutorial_marker:DeactiveDynamicTutorialKey()
  end
end

function M:refresh_tracking_point_state(bag_show_type)
  if is_null(self._item_data) or is_null(self._item_data.server_data) or not self:_should_show_tracking(bag_show_type) then
    return
  end
  local tracking_data = tracking_module:get_track_data_by_track_type(tracking_module:get_manager_cur_track_type())
  local is_show_point = tracking_module:is_show_tracking_point_by_item_id(self._item_data.server_data.ConFigID, tracking_data, true)
  UIUtil.set_active(self._obj_tracking_point, is_show_point)
  if is_show_point then
    local state = tracking_module:get_tracking_point_style(tracking_data.track_type, tracking_data.source_type, tracking_data.source_id)
    self._ui_state_group_tracking_type:SetState(state)
  end
end

function M:_should_show_tracking(bag_show_type)
  if bag_show_type == back_bag_module.bag_show_type.bag then
    return true
  end
  if bag_show_type == back_bag_module.bag_show_type.farming then
    return true
  end
  return false
end

return M
