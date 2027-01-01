local M = G.Class("StarFriendInfoPage", G.UIWindow)
local base = G.UIWindow
local planet_rotate_speed = 0.2
local rotate_btn_interval = 1
local star_friend_info_transition_path = "UI/Friend/StarFriendSocialTransitionPage"
local SaleBoxSocialInfoView = require("UI/Social/SaleBoxSocialInfoView")

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/StarFriend/StarFriendInfoPage"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self._is_hide_close_listener = false
  self._curr_player_index = 0
  self._curr_player_uid = 0
  self._all_player_info_tbl = nil
  self._all_player_info_lst = {}
  self._player_entity_guid = nil
  self._switch_sequence = 0
  self._rotate_interval = 0
  self._is_closing = false
  self._bubble_guid = nil
  self._bubble_query_token = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_closing = false
  self:_init_data()
  self:_refresh()
  SaleBoxSocialInfoView.query_self_stall_unlocked()
  self:_query_sale_info()
  if star_friend_module.is_far then
    CsCoroutineManagerUtil.Invoke(0.1, function()
      star_friend_module:play_planet_enter_atl()
    end)
  end
  CsCoroutineManagerUtil.Invoke(0.15, function()
    if self._is_closing then
      return
    end
    local tp = UIManagerInstance:is_show(star_friend_info_transition_path)
    tp = tp or UIManagerInstance:get_window_by_class(star_friend_info_transition_path)
    if tp then
      tp:play("out")
    end
  end)
  EventCenter.Broadcast(EventID.Tutorial.LuaStarFriendInfoPageOpened)
end

function M:update(deltaTime)
  if self._rotate_interval > 0 then
    self._rotate_interval = self._rotate_interval - deltaTime
  end
end

function M:on_disable()
  base.on_disable(self)
  self:_close_sale_update_bubble()
  self._bubble_query_token = self._bubble_query_token + 1
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnStarFriendInfoChanged, pack(self, M._on_friend_info_changed))
end

function M:_on_friend_info_changed()
  star_friend_module:on_friend_info_changed()
  self._all_player_info_tbl = star_friend_module:get_all_friend_info()
  self:_rebuild_player_info_lst()
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_back)
  self:bind_callback(self._btn_bottom_left, pack(self, M._on_btn_bottom_left))
  self:bind_callback(self._btn_bottom_right, pack(self, M._on_btn_bottom_right))
  self:bind_callback(self._btn_add_friend, pack(self, M._on_btn_add_friend))
  self:bind_callback(self._btn_visit, pack(self, M._on_btn_visit))
  self:bind_callback(self._btn_rotate, pack(self, M._on_btn_rotate))
  self:bind_callback(self._btn_background, pack(self, M._on_btn_background))
  self:bind_callback(self._btn_report, pack(self, M._on_btn_report))
  self._scroll_drag:SetDragCallback(pack(self, M._on_drag), nil, nil)
end

function M:_on_btn_report()
  local player_info = self._all_player_info_tbl[self._curr_player_uid]
  report_module:open_report_page({
    target = report_module.report_target.star_friend_info,
    player_name = player_info.Nickname,
    target_uid = self._curr_player_uid
  })
end

function M:close_self()
  if self._is_closing then
    return
  end
  self._is_closing = true
  local tp_already_show = UIManagerInstance:is_show(star_friend_info_transition_path) ~= nil
  
  local function on_transition_in()
    base.close_self(self)
    local tp = UIManagerInstance:is_show(star_friend_info_transition_path)
    if tp then
      tp:play("out")
    end
  end
  
  UIManagerInstance:open(star_friend_info_transition_path, {trigger = "in", on_complete = on_transition_in})
  if tp_already_show then
    local tp = UIManagerInstance:is_show(star_friend_info_transition_path)
    if tp then
      tp:play("in", on_transition_in)
    end
  end
end

function M:force_finish_pending_close()
  if not self._is_closing then
    return
  end
  base.close_self(self)
end

function M:on_before_close()
  base.on_before_close(self)
  self:_clear()
  self:_hide_bubble()
  star_friend_module:exit_star_friend_info_page(true)
end

function M:clear_on_relogin()
  star_friend_module:exit_star_friend_info_page(true)
end

function M:_on_btn_bottom_left()
  self:_switch_friend_info(-1)
end

function M:_on_btn_bottom_right()
  self:_switch_friend_info(1)
end

function M:_on_btn_add_friend()
  if self._curr_player_uid == player_module:get_player_uid() then
    UIUtil.show_tips_by_text_id("SOCIAL_CAN_NOT_ADD_SELF")
    return
  end
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.add_friend_request, "AddFriendRequest", {
    friend_uid = self._curr_player_uid,
    method = "StarFriendInfoPage"
  })
  social_module:add_friend_req(self._curr_player_uid, AddFriendSourceType.None, FriendAddType.Normal, "")
  UIUtil.show_tips_by_text_id("Add_Friends_Notice")
end

function M:_on_btn_visit()
  if self._curr_player_uid == 0 then
    return
  end
  local pos = CsUIUtil.CalculateCanvasLocalPosition(self._btn_visit.transform, UIManagerInstance.canvas_rect, 0.5, 1)
  local menus = {
    {
      desc = UIUtil.get_text_by_id("Menu_Apply_Visit"),
      valid = true,
      close = true,
      call_back_action = pack(self, M._visit_player_mainland)
    }
  }
  if self:_is_sale_info_entry_valid() then
    menus[#menus + 1] = {
      desc = UIUtil.get_text_by_id("SaleInformation_ButtonName"),
      valid = true,
      close = true,
      call_back_action = pack(self, M._on_view_sale_info)
    }
  end
  local menus_data = {
    show_position = pos,
    state = 1,
    menus = menus
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_visit_player_mainland()
  social_module:request_visit_player_mainland(social_module.social_transport_entry_source.star_friend_info_page, self._curr_player_uid)
end

function M:_on_view_sale_info()
  UIManagerInstance:open("UI/Social/AvatarInfoSaleDialog", {
    uid = self._curr_player_uid
  })
end

function M:_is_sale_info_entry_valid()
  return CsGeLianMarketModuleUtil.QueryPlayerData(CS.miHoYo.HYG.GeLianMarketScope.Self).State.IsUnlock == true and SaleBoxSocialInfoView.is_self_stall_unlocked()
end

function M:_query_sale_info()
  self:_close_sale_update_bubble()
  if self._curr_player_uid == 0 then
    return
  end
  self._bubble_query_token = self._bubble_query_token + 1
  local token = self._bubble_query_token
  local queried_uid = self._curr_player_uid
  SaleBoxSocialInfoView.query(queried_uid, false, function(view_data)
    if token ~= self._bubble_query_token or self._curr_player_uid ~= queried_uid then
      return
    end
    if is_null(view_data) or view_data.uid ~= queried_uid then
      return
    end
    self:_close_sale_update_bubble()
    if not self:_is_sale_info_entry_valid() then
      return
    end
    if view_data.stall == nil or not view_data.stall.has_goods then
      return
    end
    if social_module:is_stall_snapshot_viewed(queried_uid, view_data.stall.snapshot_time) then
      return
    end
    local tips = UIUtil.get_text_by_id("SaleInformation_SaleBox_NewTips")
    if not string.is_valid(tips) then
      return
    end
    self._bubble_guid = common_ui_module:show_common_bubble_info(tips, self._btn_visit.transform, 3)
  end)
end

function M:_close_sale_update_bubble()
  if self._bubble_guid == nil then
    return
  end
  local bubble = UIManagerInstance:is_show("UI/CommonUI/CommonBubbleInfoDialog")
  if not is_null(bubble) and bubble.guid == self._bubble_guid then
    UIManagerInstance:close(self._bubble_guid)
  end
  self._bubble_guid = nil
end

function M:_on_btn_rotate()
  if self._rotate_interval > 0 then
    return
  end
  self._rotate_interval = rotate_btn_interval
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    star_friend_module.is_far = not star_friend_module.is_far
    star_friend_module:ste_info_star_distance(star_friend_module.is_far, false)
  end)
end

function M:_on_btn_background()
  if self._rotate_interval > 0 then
    return
  end
  self._rotate_interval = rotate_btn_interval
  local select_entity = CsUIUtil.GetCurPointerNewEntity()
  if is_null(select_entity) then
    if not star_friend_module.is_far then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        star_friend_module.is_far = true
        star_friend_module:ste_info_star_distance(star_friend_module.is_far, false)
      end)
    end
    return
  end
  if select_entity:IsAvatar() and star_friend_module.is_far then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      star_friend_module.is_far = false
      star_friend_module:ste_info_star_distance(star_friend_module.is_far, false)
    end)
  elseif not select_entity:IsAvatar() and not star_friend_module.is_far then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      star_friend_module.is_far = true
      star_friend_module:ste_info_star_distance(star_friend_module.is_far, false)
    end)
  end
end

function M:_on_drag(delta)
  if star_friend_module.is_far then
    star_friend_module:rotate_planet(-(delta * planet_rotate_speed))
  end
end

function M:_refresh()
  local player_info = self._all_player_info_tbl[self._curr_player_uid]
  self:change_state(EUIState.Show)
  UIUtil.set_text(self._txt_username, player_info.Nickname)
  UIUtil.set_text_by_id(self._txt_plane_name, "Friend_Star_name", player_info.MainlandName)
  UIUtil.set_active(self._btn_add_friend, not self:_is_friend())
  local galaxy_cfg = ExcelDataUtil.get_value(typeof(BRegionIconCfg), player_info.GalaxyType)
  if galaxy_cfg then
    UIUtil.set_image(self._img_plane_pic, galaxy_cfg.bigicon, self:get_load_proxy())
  end
  local title = self:_get_star_friend_title(player_info)
  if title and title ~= "" then
    UIUtil.set_active(self._trans_tag, true)
    UIUtil.set_text(self._txt_tag, title)
  else
    UIUtil.set_active(self._trans_tag, false)
  end
  local sequence = self._switch_sequence
  UIUtil.set_active(self._obj_chat_bubble, false)
  CsCoroutineManagerUtil.Invoke(1.5, function()
    local info = self._all_player_info_tbl[self._curr_player_uid]
    if self._switch_sequence ~= sequence or not info then
      return
    end
    local singature = string.is_valid(info.Signature) and info.Signature or UIUtil.get_text_by_id("Signature_Empty")
    UIUtil.set_active(self._obj_chat_bubble, true)
    UIUtil.set_text(self._txt_chat_word, singature)
  end)
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), player_info.AvatarId)
  if head_cfg then
    UIUtil.set_image(self._img_user_icon, head_cfg.respath, self:get_load_proxy())
  end
end

function M:_hide_bubble()
  EventCenter.Broadcast(EventID.LuaRemoveBubblePage, self._player_entity_guid)
end

function M:_clear()
  UIUtil.set_text(self._txt_username, "")
  UIUtil.set_text(self._txt_info, "")
end

function M:_is_friend()
  return social_module:is_friend(self._curr_player_uid)
end

function M:_init_data()
  local extra_data = self:get_extra_data()
  self._curr_player_uid = extra_data.target_uid
  self._all_player_info_tbl = extra_data.info
  self._all_player_info_lst = {}
  for uid, info in pairs(self._all_player_info_tbl) do
    table.insert(self._all_player_info_lst, uid)
    if uid == self._curr_player_uid then
      self._curr_player_index = #self._all_player_info_lst
    end
  end
end

function M:_refresh_player_info_lst()
  self._all_player_info_tbl = star_friend_module:update_available_friend_info()
  self:_rebuild_player_info_lst()
end

function M:_rebuild_player_info_lst()
  self._all_player_info_lst = {}
  for uid, info in pairs(self._all_player_info_tbl) do
    table.insert(self._all_player_info_lst, uid)
  end
end

function M:_switch_friend_info(direction)
  self:_refresh_player_info_lst()
  local curr_index_in_new_list = 0
  for i, uid in ipairs(self._all_player_info_lst) do
    if uid == self._curr_player_uid then
      curr_index_in_new_list = i
      break
    end
  end
  local new_index
  if 0 < curr_index_in_new_list then
    new_index = curr_index_in_new_list + direction
    if new_index < 1 then
      new_index = #self._all_player_info_lst
    elseif new_index > #self._all_player_info_lst then
      new_index = 1
    end
  else
    new_index = 1
  end
  if #self._all_player_info_lst == 0 or new_index == curr_index_in_new_list then
    return
  end
  self:_hide_bubble()
  self._switch_sequence = self._switch_sequence + 1
  self._curr_player_index = new_index
  self._curr_player_uid = self._all_player_info_lst[new_index]
  star_friend_module:create_player_model_and_star(self._curr_player_uid, function(ok)
    if not ok then
      return
    end
    if star_friend_module.is_far then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        star_friend_module:play_planet_switch_atl()
      end)
    else
      star_friend_module:play_planet_idle_atl()
    end
  end)
  self:_refresh()
  self:_query_sale_info()
end

function M:_get_star_friend_title(info)
  local title_list = list_to_table(info.CurrTitleList)
  if table.count(title_list) <= 1 or title_list[1] == 0 then
    return ""
  end
  local player_pref = social_module:proto_gp_to_gender_tag(info.GenderPreference)
  local title = social_module:get_display_title_by_title_list(title_list, player_pref)
  Logger.Log("[GenderPreference] StarFriendInfoPage._get_star_friend_title: uid=" .. tostring(info.Uid) .. " pref=" .. tostring(player_pref) .. " => " .. tostring(title))
  return title
end

return M
