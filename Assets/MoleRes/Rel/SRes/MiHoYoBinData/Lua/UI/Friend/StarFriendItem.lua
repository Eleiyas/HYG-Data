local M = G.Class("StarFriendItem", G.UIPanel)
local base = G.UIPanel
local title_container_cls = "UI/Social/PlayerTitleContainer"
local independent_title_display_order = 2
local title_state = {hidden = 0, visible = 1}
local friend_title_color = {
  normal = {unselected = "#FFFAD9CC", selected = "#5C4933CC"},
  best_friend = {unselected = "#FFFAD9CC", selected = "#272B39CC"}
}

function M:init()
  base.init(self)
  self._title_item_normal = nil
  self._title_item_bf = nil
  self._is_selected = false
  self._has_independent_title = false
end

function M:on_create()
  base.on_create(self)
  if not_null(self._trans_star_friend_title_parent_normal) then
    self._title_item_normal = self:add_panel(title_container_cls, self._trans_star_friend_title_parent_normal)
  end
  if not_null(self._trans_star_friend_title_parent_bf) then
    self._title_item_bf = self:add_panel(title_container_cls, self._trans_star_friend_title_parent_bf)
  end
end

function M:on_enable()
  base.on_enable(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:set_data(friend_data)
  if is_null(friend_data) then
    self:set_active(false)
    return
  end
  self._friend_data = friend_data
  self:set_active(true)
  self._online_state:SetState(friend_data.is_online and 0 or 1)
  self._online_state_bf:SetState(friend_data.is_online and 0 or 1)
  if not friend_data.is_online then
    local offline_info = social_module:get_offline_text(friend_data.last_online_time)
    UIUtil.set_text(self._text_offline, offline_info)
    UIUtil.set_text(self._txt_offline_bf, offline_info)
  end
  self:_refresh_view()
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_private_chat_update, pack(self, M._refresh_red_point))
  self:add_lua_listener(lua_event_module.event_type.refresh_chat_red_state, pack(self, M._refresh_red_point))
end

function M:_refresh_view()
  UIUtil.set_text(self._txt_name, self._friend_data.nick_name)
  UIUtil.set_text(self._txt_name_bf, self._friend_data.nick_name)
  self:_set_title()
  self:_set_head_icon()
  self:_set_scene_name()
  self:_set_planet_icon()
  self:_refresh_red_point()
  if self._friend_data:is_best_friend() then
    self._ui_state_group_bf:SetState(1)
  else
    self._ui_state_group_bf:SetState(0)
  end
end

function M:_set_planet_icon()
  local galaxy_cfg = ExcelDataUtil.get_value(typeof(BRegionIconCfg), self._friend_data.galaxy_id)
  if galaxy_cfg then
    UIUtil.set_image(self._img_planet, galaxy_cfg.smallicon, self:get_load_proxy())
    UIUtil.set_image(self._img_planet_bf, galaxy_cfg.smallicon, self:get_load_proxy())
  end
end

function M:_set_head_icon()
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self._friend_data.avatar_id)
  if head_cfg then
    UIUtil.set_image(self._img_head, head_cfg.respath, self:get_load_proxy())
  end
end

function M:_set_scene_name()
  local scene_info = self._friend_data.scene_info
  local scene_name = level_module:get_world_display_name(scene_info.scene_id)
  if scene_name.ToStringExplicit then
    scene_name = scene_name:ToStringExplicit()
  end
  if not_null(scene_info.player_scene) then
    scene_name = UIUtil.handle_text(scene_name, self._friend_data:in_self_world() and UIUtil.get_text_by_id("SOCIAL_FRIEND_LOCATION_DISPLAY1") or UIUtil.get_text_by_id("SOCIAL_FRIEND_LOCATION_DISPLAY2"))
  end
  if scene_name == "" then
    scene_name = UIUtil.get_text_by_id("FRIEND_ONLINE")
  end
  UIUtil.set_text(self._txt_scene, scene_name)
  UIUtil.set_text(self._txt_scene_bf, scene_name)
end

function M:_set_title()
  local title = ""
  local title_list = {}
  if self._friend_data.current_title_list then
    title_list = list_to_table(self._friend_data.current_title_list)
    title = social_module:get_display_title_by_title_list(title_list, self._friend_data.gender_preference)
  end
  self._has_independent_title = self:_is_independent_title(title_list)
  if self._title_item_normal then
    self._title_item_normal:refresh(title_list, title)
  end
  if self._title_item_bf then
    self._title_item_bf:refresh(title_list, title)
  end
  self:_refresh_title_color()
  star_friend_social_module.player_titles[self._friend_data.uid] = title
  if not_null(self._ui_state_group_title) then
    self._ui_state_group_title:SetState(title ~= "" and title_state.visible or title_state.hidden)
  end
end

function M:_is_independent_title(title_list)
  for _, title_id in ipairs(title_list or {}) do
    if title_id and title_id ~= 0 then
      local title_cfg = ExcelDataUtil.get_value(typeof(BPlayerTitleCfg), title_id)
      if not_null(title_cfg) and title_cfg.displayorder == independent_title_display_order then
        return true
      end
    end
  end
  return false
end

function M:_set_red_mark_state()
  local red_point_type
  if red_point_module:is_recorded_with_id(red_point_module.red_point_type.player_title, self._cur_cfg.id) then
    red_point_type = RedPointType.StrongRP
  else
    red_point_type = RedPointType.None
  end
  self._red_dot:ShowRedPoint(red_point_type)
end

function M:get_toggle()
  return self._toggle
end

function M:set_selected(is_selected)
  self._is_selected = is_selected == true
  self:_refresh_title_color()
end

function M:_refresh_title_color()
  local normal_color = not self._has_independent_title and (self._is_selected and friend_title_color.normal.selected or friend_title_color.normal.unselected) or nil
  local best_friend_color = not self._has_independent_title and (self._is_selected and friend_title_color.best_friend.selected or friend_title_color.best_friend.unselected) or nil
  if self._title_item_normal then
    self._title_item_normal:set_text_color(normal_color)
  end
  if self._title_item_bf then
    self._title_item_bf:set_text_color(best_friend_color)
  end
end

function M:_refresh_red_point()
  if not not_null(self._red_point) then
    return
  end
  local red_point_type, red_num = red_point_util:friend_chat_item_red_point_state(self._friend_data)
  if red_point_type == RedPointType.NumRP then
    self._red_point:ShowNumRedPoint(red_num)
  elseif red_point_type ~= RedPointType.None then
    self._red_point:ShowRedPoint(red_point_type)
  elseif self._friend_data:is_best_friend() and CsSocialModuleUtil.HasBestieUnreadMoment(self._friend_data.uid) then
    self._red_point:ShowRedPoint(RedPointType.NewRp)
  else
    self._red_point:ShowRedPoint(RedPointType.None)
  end
end

function M:check_is_select_friend(cur_friend_data)
  if cur_friend_data == nil or self._friend_data == nil then
    return false
  end
  return cur_friend_data.uid == self._friend_data.uid
end

return M
