local M = G.Class("StarFriendOpePanel", G.UIPanel)
local base = G.UIPanel
local bestie_space_panel_cls = "UI/BestFriend/BestieMomentSpacePanel"
local SaleBoxSocialInfoView = require("UI/Social/SaleBoxSocialInfoView")
local BF_AD_DEFAULT_HEIGHT = 124

function M:init()
  base.init(self)
  self._is_close = false
  self._bubble_guid = nil
  self._prefetch_token = 0
  self._sale_bubble_popped_uids = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._friend_item_cls = "UI/Friend/StarFriendItem"
  self._friend_items = {}
  self._cur_friend_data = nil
  self._inited = false
  self._is_initial_load = true
  self._person_pool = {
    pool = {},
    active = {}
  }
  self._bf_ad_item = self:add_panel(friend_level_module.best_friend_banner_cls, self._trans_bf_ad)
  UIUtil.set_active(self._trans_mask, false)
  if not is_null(self._circularlist) then
    self._circularlist:SetHeaderElement(nil)
    self._circularlist:Close()
    UIUtil.set_active(self._circularlist, false)
  end
  UIUtil.set_active(self._friend_list_grid_scroller, true)
  self:_prepare_bf_ad_layout()
  UIUtil.set_active(self._trans_like_num, false)
end

function M:on_enable()
  base.on_enable(self)
  SaleBoxSocialInfoView.query_self_stall_unlocked()
  if self._cur_friend_data then
    local fresh = social_module:get_friend_info_by_uid(self._cur_friend_data.uid)
    if fresh then
      self._cur_friend_data = fresh
    end
  end
  self:_refresh_friend_lvl()
  self:_refresh_lucky_bag_up_icon()
  self._open_bestie_main = false
end

function M:on_disable()
  base.on_disable(self)
  self:_close_sale_update_bubble()
  self._prefetch_token = self._prefetch_token + 1
  self:_inner_set_active(false)
  self._is_initial_load = true
  if self._open_bestie_main then
    return
  end
  self._friend_list_grid_scroller:Close()
end

function M:on_close()
  base.on_close(self)
  table.clear(self._sale_bubble_popped_uids)
end

function M:on_destroy()
  base.on_destroy(self)
  self._friend_list_grid_scroller:Close()
  star_friend_social_module:clear_info_moonlets_orbit()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if not UIManagerInstance:is_top(self.holder.guid) then
    return
  end
  if not self._cur_friend_data or not social_module:is_friend(self._cur_friend_data.uid) then
    return
  end
  local hit, moonlet_index = star_friend_social_module:process_click_moonlet_ray()
  if hit and 0 <= moonlet_index then
    friend_level_module:open_friend_interact_record(self._cur_friend_data)
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.refresh_chat_red_state, pack(self, M.refresh_chat_red_point))
  self:add_lua_listener(lua_event_module.event_type.on_private_chat_update, pack(self, M._on_private_chat_update))
  self:add_lua_listener(lua_event_module.event_type.friend_relation_change_refresh, pack(self, M._on_friend_relation_change))
  self:add_lua_listener(lua_event_module.event_type.friend_ship_add, pack(self, M._on_friend_ship_add))
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_reset_items()
  for _, friend_item in pairs(self._friend_items) do
    UIUtil.set_active(friend_item.trans, false)
  end
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_more, pack(self, M._on_btn_more))
  self:bind_callback(self._btn_rotate, pack(self, M._on_btn_rotate))
  self:bind_callback(self._btn_chat, pack(self, M._on_btn_chat))
  self:bind_callback(self._btn_invite, pack(self, M._on_visit_btn))
  self:bind_callback(self._btn_refuse, pack(self, M._on_btn_refuse))
  self:bind_callback(self._btn_arggre, pack(self, M._on_btn_arggre))
  self:bind_callback(self._btn_search, pack(self, M._on_btn_search))
  self:bind_callback(self._btn_friend_lvl, pack(self, M._on_btn_friend_interact))
  self:bind_callback(self._btn_info, pack(self, M._on_btn_info))
  self:bind_callback(self._btn_bestfriend, pack(self, M._on_btn_best_friend_interact))
  self:bind_callback(self._tog_apply, function(is_on)
    if is_on then
      if self.cur_friend_type == 1 then
        return
      end
      self.cur_friend_type = 1
      if star_friend_social_module.cur_friend_uid > 0 then
        if star_friend_social_module._info_star_obj_tbl[star_friend_social_module.cur_friend_uid] then
          star_friend_social_module._info_star_obj_tbl[star_friend_social_module.cur_friend_uid]:SetActive(false)
        end
        star_friend_social_module:set_cur_friend_uid(-1)
      end
      if not is_null(star_friend_social_module._player_entity_guid) then
        EntityUtil.destroy_entity_by_guid(star_friend_social_module._player_entity_guid)
        star_friend_social_module._player_entity_guid = nil
      end
    else
      if self.cur_friend_type == 0 then
        return
      end
      self.cur_friend_type = 0
      if star_friend_social_module._info_star_obj_tbl[star_friend_social_module.cur_friend_uid] then
        star_friend_social_module._info_star_obj_tbl[star_friend_social_module.cur_friend_uid]:SetActive(false)
      end
      star_friend_social_module:set_cur_friend_uid(-1)
    end
    self:refresh_list_view()
  end)
end

function M:_on_btn_info()
  tutorial_module:open_tutorial_handbook_page_with_tutorial_id(5, 14, 1)
end

function M:_on_btn_friend_interact()
  if not self._cur_friend_data or not social_module:is_friend(self._cur_friend_data.uid) then
    return
  end
  self.holder:show_friend_interact_panel(self._cur_friend_data)
end

function M:_on_btn_best_friend_interact()
  if not self._cur_friend_data or not social_module:is_friend(self._cur_friend_data.uid) then
    return
  end
  self._open_bestie_main = true
  self.holder:enter_bestie_main_panel(self._cur_friend_data.uid)
end

function M:_on_btn_more()
  local pos = CsUIUtil.CalculateCanvasLocalPosition(self._btn_more.transform, UIManagerInstance.canvas_rect, 0.5, 1)
  local is_best_friend = self._cur_friend_data:is_best_friend()
  local cancel_best_friend = {
    desc = UIUtil.get_text_by_id("BEST_FRIEND_REMOVE_BTN"),
    valid = true,
    call_back_action = pack(self, M._cancel_best_friend)
  }
  local normal_menus = {
    {
      desc = UIUtil.get_text_by_id("Menu_Delete_Friend"),
      valid = true,
      call_back_action = pack(self, M._delete_friend)
    },
    {
      desc = UIUtil.get_text_by_id("Menu_Tip_Off"),
      valid = true,
      call_back_action = function()
        report_module:open_report_page({
          target = report_module.report_target.friend_panel,
          player_name = self._cur_friend_data:get_nick_name_with_remark_name(),
          target_uid = self._cur_friend_data.uid
        })
      end
    }
  }
  if is_best_friend then
    table.insert(normal_menus, 1, cancel_best_friend)
  elseif friend_level_module:check_can_request_best(self._cur_friend_data) then
  end
  local menus_data = {
    show_position = pos,
    state = 1,
    menus = normal_menus,
    uid = self._cur_friend_data.uid
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_apply_best_friend()
  if not self._cur_friend_data.is_online then
    UIUtil.show_tips_by_text_id("BEST_FRIEND_QUEST_OFFLINE")
    return
  end
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  UIManagerInstance:open("UI/BestFriend/RequestConnectBFDialog", self._cur_friend_data)
end

function M:_cancel_best_friend()
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("BEST_FRIEND_RELEASE_2"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), UIUtil.get_text_by_id("BEST_FRIEND_RELEASE_1", self._cur_friend_data.nick_name))
  popup:set_callbacks(function()
    social_module:bestie_relation_change_req(self._cur_friend_data.uid, FriendRelationChangeType.FriendRelationBestRemove)
  end)
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  popup:show()
end

function M:refresh_view_by_bf_cancel(uid)
end

function M:_delete_friend()
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("delect_friend_comfirm"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    star_friend_social_module:clear_friend_info_scene()
    social_module:del_friend_req(self._cur_friend_data.uid)
    chat_module:remove_chat_cache(self._cur_friend_data.uid)
    star_friend_social_module:set_cur_friend_uid(-1)
    star_friend_social_module:re_enter()
  end)
  popup:show()
end

function M:_option_two()
end

function M:_on_btn_rotate()
  if star_friend_social_module.is_chat_panel_open or not self.is_active then
    return
  end
  star_friend_social_module:ste_info_star_distance(star_friend_social_module.is_far, true)
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    star_friend_social_module.is_far = not star_friend_social_module.is_far
    star_friend_social_module:ste_info_star_distance(star_friend_social_module.is_far, false)
  end)
end

function M:_on_btn_chat()
  if is_null(self._cur_friend_data) then
    return
  end
  if not chat_module:is_personal_chat_message_enabled() then
    UIUtil.show_tips_by_text_id("HeGuiKaiGuan_LiaoTian_9")
    return
  end
  if not chat_module:is_friend_chat_message_enabled(self._cur_friend_data.uid) then
    UIUtil.show_tips_by_text_id("HeGuiKaiGuan_LiaoTian_3")
    return
  end
  UIUtil.set_active(self._trans_bubble, false)
  self.holder:_refresh_chat_view()
  star_friend_social_module:to_star_friend_chat_camera(star_friend_social_module.is_far)
end

function M:_on_visit_btn()
  if is_null(self._cur_friend_data) then
    return
  end
  local pos = CsUIUtil.CalculateCanvasLocalPosition(self._btn_invite.transform, UIManagerInstance.canvas_rect, 0.5, 1)
  
  local function once(callback)
    local claimed = false
    return function(...)
      if claimed then
        return
      end
      claimed = true
      callback(...)
    end
  end
  
  local menus = {}
  if self:_is_sale_info_entry_valid() then
    table.insert(menus, {
      desc = UIUtil.get_text_by_id("SaleInformation_ButtonName"),
      valid = true,
      close = true,
      call_back_action = pack(self, M._on_view_sale_info),
      icon = "UISprite/Load/Social/Icon_Social_Menu_Find"
    })
  end
  if little_corner_module:is_little_corner_unlocked() then
    table.insert(menus, {
      desc = UIUtil.get_text_by_id("LittleCorner_UI_009"),
      valid = true,
      call_back_action = pack(self, M._on_little_corner_account),
      icon = "UISprite/Load/Social/Icon_Social_Menu_Find"
    })
  end
  if friend_level_module:check_can_request_best(self._cur_friend_data) then
    table.insert(menus, {
      desc = UIUtil.get_text_by_id("BEST_FRIEND_QUEST_BTN"),
      valid = true,
      call_back_action = pack(self, M._apply_best_friend),
      icon = "UISprite/Load/Social/Icon_Social_Menu_Find"
    })
  end
  table.insert(menus, {
    desc = UIUtil.get_text_by_id("Menu_Apply_Visit"),
    valid = true,
    call_back_action = once(pack(self, M._visit_go)),
    icon = "UISprite/Load/Social/Icon_Social_Menu_Star"
  })
  table.insert(menus, {
    desc = UIUtil.get_text_by_id("Menu_Invite_Visit"),
    valid = true,
    call_back_action = pack(self, M._on_invite),
    icon = "UISprite/Load/Social/Icon_Social_Menu_Star"
  })
  table.insert(menus, {
    desc = UIUtil.get_text_by_id("Visit_friend"),
    valid = true,
    call_back_action = once(pack(self, M._request_island)),
    icon = "UISprite/Load/Social/Icon_Social_Menu_Star"
  })
  local menus_data = {
    show_position = pos,
    state = 1,
    menus = menus
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_on_little_corner_account()
  if is_null(self._cur_friend_data) then
    return
  end
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  little_corner_module:open_friend_little_corner_card(self._cur_friend_data.uid)
end

function M:_on_view_sale_info()
  if is_null(self._cur_friend_data) then
    return
  end
  UIManagerInstance:open("UI/Social/AvatarInfoSaleDialog", {
    uid = self._cur_friend_data.uid
  })
end

function M:_is_sale_info_entry_valid()
  return CsGeLianMarketModuleUtil.QueryPlayerData(CS.miHoYo.HYG.GeLianMarketScope.Self).State.IsUnlock == true and SaleBoxSocialInfoView.is_self_stall_unlocked()
end

function M:_prefetch_sale_info(friend_data)
  self._prefetch_token = self._prefetch_token + 1
  self:_close_sale_update_bubble()
  if is_null(friend_data) or friend_data.uid == nil then
    return
  end
  local token = self._prefetch_token
  local uid = friend_data.uid
  SaleBoxSocialInfoView.query(uid, true, function(view_data)
    if token ~= self._prefetch_token then
      return
    end
    if is_null(view_data) or view_data.uid ~= uid then
      return
    end
    if self._sale_bubble_popped_uids[uid] then
      return
    end
    self:_close_sale_update_bubble()
    if not self:_is_sale_info_entry_valid() then
      return
    end
    if view_data.stall == nil or not view_data.stall.has_goods then
      return
    end
    if social_module:is_stall_snapshot_viewed(uid, view_data.stall.snapshot_time) then
      return
    end
    local tips = UIUtil.get_text_by_id("SaleInformation_SaleBox_NewTips")
    if not string.is_valid(tips) then
      return
    end
    self._sale_bubble_popped_uids[uid] = true
    self._bubble_guid = common_ui_module:show_common_bubble_info(tips, self._btn_invite.transform, 3)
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

function M:_visit_go()
  if is_null(self._cur_friend_data) then
    return
  end
  local uid = self._cur_friend_data.uid
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  
  local function proceed()
    social_module:request_visit_player_mainland(social_module.social_transport_entry_source.star_friend_operate_panel, uid)
  end
  
  if CsAiQueueModuleUtil.IsNull() then
    proceed()
    return
  end
  CsAiQueueModuleUtil.ResolveMatchConflictsBeforeLeave(function(success)
    if success then
      proceed()
    end
  end)
end

function M:_on_invite()
  if not self._cur_friend_data.is_online then
    UIUtil.show_tips_by_text_id("social_friend_offline", self._cur_friend_data:get_nick_name_with_remark_name())
    return
  end
  if not self:_is_invite_valid(true) then
    return
  end
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  CsPlayerVisitModuleUtil.InviteFriendComeMainland(self._cur_friend_data.uid)
end

function M:_request_island()
  if is_null(self._cur_friend_data) then
    return
  end
  if not self._cur_friend_data.is_online then
    UIUtil.show_tips_by_text_id("social_friend_offline", self._cur_friend_data:get_nick_name_with_remark_name())
    return
  end
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  local redirect_owner_uid
  if self._cur_friend_data:in_other_world() then
    redirect_owner_uid = self._cur_friend_data.scene_info.player_scene.owner_uid
  end
  local scene_info = self._cur_friend_data.scene_info
  local scene_name = level_module:get_world_display_name(scene_info.scene_id)
  if scene_name.ToStringExplicit then
    scene_name = scene_name:ToStringExplicit()
  end
  if not_null(scene_info.player_scene) then
    scene_name = self._cur_friend_data:get_main_land_name() .. UIUtil.get_text_by_id("MainStarName_Road")
  end
  local uid = self._cur_friend_data.uid
  local scene_id = scene_info.scene_id
  
  local function proceed()
    social_module:request_visit_player_current_scene(social_module.social_transport_entry_source.star_friend_operate_panel, uid, scene_id, redirect_owner_uid)
  end
  
  if CsAiQueueModuleUtil.IsNull() then
    proceed()
    return
  end
  CsAiQueueModuleUtil.ResolveMatchConflictsBeforeLeave(function(success)
    if success then
      proceed()
    end
  end)
end

function M:_is_apply_valid(show_tips)
  if not self._cur_friend_data.is_online then
    if show_tips == true then
      Logger.Log(1)
      UIUtil.show_tips_by_text_id("social_friend_offline", self._cur_friend_data:get_nick_name_with_remark_name())
    end
    return false
  end
  if not CsGameplayUtilitiesPermissionUtil.GetGameScenePermission(PlayerOpType.AcceptInvitation) then
    if show_tips == true then
      UIUtil.show_tips_by_text_id("social_transfer_illegal_1")
    end
    return false
  end
  local friend_scene_id = self._cur_friend_data.scene_info.scene_id
  if not CsGameplayUtilitiesPermissionUtil.GetGameScenePermissionBySceneId(friend_scene_id, PlayerOpType.InviteFriend) then
    if show_tips == true then
      UIUtil.show_tips_by_text_id("social_transfer_illegal_2", self._cur_friend_data:get_nick_name_with_remark_name())
    end
    return false
  end
  return true
end

function M:_on_btn_refuse()
  if is_null(self._cur_friend_data) then
    return
  end
  social_module:friend_request_op_req(self._cur_friend_data.uid, FriendRequestOp.Refuse)
  social_module:remove_friend_request_tbl_by_uid(self._cur_friend_data.uid)
  star_friend_social_module:set_cur_friend_uid(-1)
end

function M:_on_btn_arggre()
  if is_null(self._cur_friend_data) then
    return
  end
  if #social_module:get_friend_info_tbl() >= 50 then
    UIUtil.show_tips_by_text_id("Friend_Full_Text")
    return
  end
  social_module:friend_request_op_req(self._cur_friend_data.uid, FriendRequestOp.Accept)
end

function M:_on_btn_search()
  social_module:open_friend_request_dialog()
end

function M:_is_invite_valid(show_tips)
  if not self._cur_friend_data.is_online then
    if show_tips == true then
      UIUtil.show_tips_by_text_id("friend_not_online_can_not_invite_visit")
    end
    return false
  end
  if not CsGameplayUtilitiesPermissionUtil.GetGameScenePermission(PlayerOpType.InviteFriend) then
    if show_tips == true then
      UIUtil.show_tips_by_text_id("social_transfer_illegal_1")
    end
    return false
  end
  local friend_scene_id = self._cur_friend_data.scene_info.scene_id
  if not CsGameplayUtilitiesPermissionUtil.GetGameScenePermissionBySceneId(friend_scene_id, PlayerOpType.AcceptInvitation) then
    if show_tips == true then
      UIUtil.show_tips_by_text_id("social_transfer_illegal_2", self._cur_friend_data:get_nick_name_with_remark_name())
    end
    return false
  end
  return true
end

function M:show(is_open_chat)
  self:stop_playing_anim()
  self:set_active(true)
  self._is_close = false
  self.cur_friend_type = 0
  self:refresh_chat_red_point()
  self._uid_to_tog = {}
  self._uid_to_data = {}
  self._is_initial_load = false
  self._tog_apply.isOn = false
  self:refresh_list_view(is_open_chat)
end

function M:hide()
  self:set_active(false)
end

function M:refresh_view(friend_info_tbl)
  friend_info_tbl = friend_info_tbl or {}
  if table.count(friend_info_tbl) < 1 then
    self:_hide_best_friend_memory_btn()
    self._cur_friend_data = nil
    self:_prefetch_sale_info(nil)
  end
  self._tog_group.allowSwitchOff = true
  for _, tog in pairs(self._uid_to_tog) do
    tog.isOn = false
  end
  UIUtil.set_active(self._txt_planet, self.cur_friend_type == 0)
  UIUtil.set_active(self._txt_galaxy, self.cur_friend_type == 0)
  UIUtil.set_active(self._img_planet, self.cur_friend_type == 0)
  UIUtil.set_active(self._trans_bubble, false)
  if self.holder.is_visit then
    UIUtil.set_active(self._btn_more, false)
    UIUtil.set_active(self._btn_chat, false)
  end
  self._friend_info_tbl = friend_info_tbl
  self:_refresh_friend_list()
  local total_friend_count = table.count(self._friend_info_tbl)
  local online_friend_count = 0
  local best_friend_count = 0
  for i = 1, total_friend_count do
    if friend_info_tbl[i].is_online then
      online_friend_count = online_friend_count + 1
    end
    if friend_info_tbl[i]:is_best_friend() then
      best_friend_count = best_friend_count + 1
    end
  end
  self._input_field_search_bar.text = ""
  local bf_limit = ExcelDataUtil.get_value(typeof(BPlayerCfg), 145).value
  UIUtil.set_active(self._no_friend_label_trans, total_friend_count <= 0)
  UIUtil.set_text(self._friend_list_info_text, string.format("%s/%s", total_friend_count, social_module.friend_num_upper_limmt))
  UIUtil.set_text(self._txt_number_bf, string.format("%s/%s", best_friend_count, bf_limit))
  UIUtil.set_text_by_id(self._txt_friends_num, "BEST_FRIEND_NUM_LIST", total_friend_count, social_module.friend_num_upper_limmt, best_friend_count, bf_limit)
  if 1 > table.count(self._friend_info_tbl) then
    star_friend_social_module:set_cur_friend_uid(-1)
    star_friend_social_module:request_friend_weather(0)
    self:_hide_best_friend_memory_btn()
    return
  end
  if star_friend_social_module.target_uid == -1 then
    if self._cur_friend_data and 0 < star_friend_social_module.cur_friend_uid then
      local friend_uid = star_friend_social_module.cur_friend_uid
      local friend_info = social_module:get_friend_info_by_uid(friend_uid)
      if friend_info == nil then
        self:_set_cur_friend_data(self._friend_info_tbl[1])
        star_friend_social_module.cur_friend_uid = self._friend_info_tbl[1].uid
      else
        self:_set_cur_friend_data(friend_info)
        star_friend_social_module.cur_friend_uid = friend_info.uid
      end
    else
      self:_set_cur_friend_data(self._friend_info_tbl[1])
      star_friend_social_module.cur_friend_uid = self._friend_info_tbl[1].uid
    end
  else
    local friend_info = social_module:get_friend_info_by_uid(star_friend_social_module.target_uid)
    self:_set_cur_friend_data(friend_info)
    star_friend_social_module.cur_friend_uid = star_friend_social_module.target_uid
  end
  star_friend_social_module.target_uid = -1
  self:refresh_chat_red_point()
  self:select_item()
end

function M:_resolve_bf_ad_height()
  if self._bf_ad_height then
    return self._bf_ad_height
  end
  local trans = self._trans_bf_ad
  local height
  if math.abs(trans.anchorMax.y - trans.anchorMin.y) < 0.001 then
    height = trans.sizeDelta.y
  else
    height = trans.rect.height
  end
  if height <= 0 then
    return BF_AD_DEFAULT_HEIGHT
  end
  self._bf_ad_height = math.floor(height)
  return self._bf_ad_height
end

function M:_prepare_bf_ad_layout()
  local ad_h = self:_resolve_bf_ad_height()
  if self._trans_bf_ad.parent ~= self._trans_content then
    self._trans_bf_ad:SetParent(self._trans_content, false)
  end
  self._trans_bf_ad:SetAsFirstSibling()
  self._trans_bf_ad.anchorMin = Vector2(0, 1)
  self._trans_bf_ad.anchorMax = Vector2(1, 1)
  self._trans_bf_ad.pivot = Vector2(0.5, 1)
  self._trans_bf_ad.sizeDelta = Vector2(0, ad_h)
  self._trans_bf_ad.anchoredPosition = Vector2(0, 0)
  local layout = self._trans_bf_ad:GetComponent(typeof(CS.UnityEngine.UI.LayoutElement))
  if not is_null(layout) then
    layout.ignoreLayout = true
    layout.flexibleHeight = 0
  end
end

function M:_refresh_best_friend_ad()
  self:_prepare_bf_ad_layout()
  local show = self.cur_friend_type == 0 and self._friend_info_tbl ~= nil and 0 < #self._friend_info_tbl and not friend_level_module:check_has_best_friend(self._friend_info_tbl)
  local padding = self._friend_list_grid_scroller.Padding
  if show then
    UIUtil.set_active(self._trans_bf_ad, true)
    self._trans_bf_ad:SetAsFirstSibling()
    padding.top = self:_resolve_bf_ad_height()
  else
    UIUtil.set_active(self._trans_bf_ad, false)
    padding.top = 0
  end
end

function M:_on_friend_list(trans, index)
  index = index + 1
  UIUtil.set_active(trans, true)
  local instance_id = trans:GetInstanceID()
  local friend_item = self._friend_items[instance_id]
  local friend_data = self._friend_info_tbl[index]
  if not friend_item then
    friend_item = self:add_panel(self._friend_item_cls, trans)
    self._friend_items[instance_id] = friend_item
  end
  friend_item:set_data(friend_data)
  local tog = friend_item:get_toggle()
  local is_selected = false
  if star_friend_social_module.cur_friend_uid == -1 then
    if self._cur_friend_data ~= nil then
      is_selected = self._cur_friend_data.uid == friend_data.uid
    else
      is_selected = index == 1
    end
  else
    is_selected = star_friend_social_module.cur_friend_uid == friend_data.uid
  end
  tog:SetIsOnWithoutNotify(is_selected)
  friend_item:set_selected(is_selected)
  tog.interactable = not is_selected
  self:bind_callback(tog, function(is_on)
    friend_item:set_selected(is_on)
    if is_on then
      self:_set_cur_friend_data(friend_data)
      self:refresh_chat_red_point()
      self._is_initial_load = false
      tog.interactable = false
    else
      tog.interactable = true
    end
  end)
end

function M:_set_cur_friend_data(friend_data)
  self._cur_friend_data = friend_data
  self:_prefetch_sale_info(friend_data)
  if friend_data:check_need_update_moment() then
    social_module:friend_bestie_all_moment_req(friend_data.uid)
  end
  local galaxy_cfg = ExcelDataUtil.get_value(typeof(BRegionIconCfg), self._cur_friend_data.galaxy_id)
  if galaxy_cfg then
    UIUtil.set_text_by_id(self._txt_planet, "Friend_Star_name", self._cur_friend_data.main_land_name)
    UIUtil.set_text(self._txt_galaxy, galaxy_cfg.regionname)
    UIUtil.set_image(self._img_planet, galaxy_cfg.bigicon, self:get_load_proxy())
  end
  self:_refresh_lucky_bag_up_icon()
  if not_null(self._cur_friend_data) and friend_data.uid == star_friend_social_module.cur_friend_uid then
    for _, friend_data in pairs(self._friend_info_tbl) do
      if friend_data.uid == star_friend_social_module.cur_friend_uid then
        self:_set_sign(friend_data, false)
        break
      end
    end
    self:_refresh_friend_lvl()
    star_friend_social_module:request_friend_weather(friend_data.uid)
    if self.cur_friend_type ~= 1 then
      star_friend_social_module:load_friend_star(friend_data.uid)
    end
    return
  end
  self:_set_sign(self._cur_friend_data, true)
  self:_refresh_friend_lvl()
  star_friend_social_module:set_cur_friend_uid(friend_data.uid)
  star_friend_social_module:request_friend_weather(friend_data.uid)
  if self.cur_friend_type == 1 then
    return
  end
  star_friend_social_module:load_friend_star(friend_data.uid)
end

function M:_refresh_lucky_bag_up_icon()
  if self.holder == nil or self.holder.refresh_lucky_bag_up_icon == nil then
    return
  end
  self.holder:refresh_lucky_bag_up_icon(self._cur_friend_data)
end

function M:_set_sign(friend_data, is_anmi)
  if is_null(friend_data.signature) or friend_data.signature == "" then
    UIUtil.set_active(self._trans_bubble, false)
    UIUtil.set_active(self._txt_sign_friend, false)
  else
    UIUtil.set_active(self._txt_sign_friend, true)
    if is_anmi then
      UIUtil.set_active(self._trans_bubble, false)
      CsCoroutineManagerUtil.Invoke(0.1, function()
        UIUtil.set_active(self._trans_bubble, false)
        UIUtil.set_text(self._txt_sign_friend, friend_data.signature)
      end)
    else
      UIUtil.set_active(self._trans_bubble, false)
      UIUtil.set_text(self._txt_sign_friend, friend_data.signature)
    end
  end
end

function M:_hide_best_friend_memory_btn()
  if not is_null(self._ui_state_group_lvl) then
    self._ui_state_group_lvl:SetState(3)
  end
  if not is_null(self._btn_bestfriend) then
    UIUtil.set_active(self._btn_bestfriend, false)
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if is_null(self._btn_bestfriend) then
        return
      end
      if self._cur_friend_data and social_module:is_friend(self._cur_friend_data.uid) then
        return
      end
      UIUtil.set_active(self._btn_bestfriend, false)
    end)
  end
end

function M:_refresh_friend_lvl()
  if self._cur_friend_data == nil or not social_module:is_friend(self._cur_friend_data.uid) then
    self:_hide_best_friend_memory_btn()
    return
  end
  local has_new_unlock_moment = red_point_module:has_record_by_second_id(red_point_module.red_point_type.bestie_new_moment_unlock, self._cur_friend_data.uid)
  local is_bf = self._cur_friend_data:is_best_friend()
  local moonlets = self._cur_friend_data:get_moonlets()
  local cur_star = self._cur_friend_data:get_current_starling()
  local state = 0
  if is_bf then
    state = 2
  elseif friend_level_module:check_can_request_best(self._cur_friend_data) then
    state = 1
  end
  self._ui_state_group_lvl:SetState(state)
  if is_null(moonlets) or is_null(cur_star) then
    return
  end
  local cur_level_count = cur_star.TotalPoint
  local bf_lvl_limit = ExcelDataUtil.get_value(typeof(BPlayerCfg), 146).value
  local cur_level = moonlets.Count
  local base_value = CsSocialModuleUtil.GetNeedFriendShipByLevel(cur_level)
  local target_value = CsSocialModuleUtil.GetNeedFriendShipByLevel(bf_lvl_limit)
  local progress = (base_value + cur_level_count) / target_value
  if not is_bf then
    self._img_icon_progress.fillAmount = progress
  end
  local hasUnread = CsSocialModuleUtil.HasBestieUnreadMoment(self._cur_friend_data.uid)
  local hasNewComment = CsSocialModuleUtil.HasBestieAnyNewComment(self._cur_friend_data.uid)
  if hasUnread or hasNewComment then
    self._reddot_best_moment:ShowRedPoint(RedPointType.NewRp)
  else
    self._reddot_best_moment:ShowRedPoint(RedPointType.None)
  end
end

function M:set_cur_friend_data(friend_data)
  self:_set_cur_friend_data(friend_data)
end

function M:get_cur_friend_data()
  return self._cur_friend_data
end

function M:set_alpha(value)
  self._canvas.alpha = value
end

function M:refresh_chat_red_point()
  local state = RedPointUtil.find_friend_request_red_point_state()
  self._apply_red_point:ShowRedPoint(state)
  if is_null(self._cur_friend_data) then
    return
  end
  local uid = self._cur_friend_data.uid
  if not uid or not (0 < uid) then
    return
  end
  local red_point_type, red_num = red_point_util:friend_chat_item_red_point_state(self._cur_friend_data)
  if red_point_type == RedPointType.NumRP then
    self._chat_red_point:ShowNumRedPoint(red_num)
  else
    self._chat_red_point:ShowRedPoint(red_point_type)
  end
end

function M:_on_private_chat_update(uid)
  if self.cur_friend_type ~= 0 then
    return
  end
  self._friend_info_tbl = social_module:update_friend_info_with_chat_order(self._friend_info_tbl, uid)
  self:_refresh_friend_list()
  self:_refresh_friend_lvl()
end

function M:_on_friend_relation_change()
  self._friend_info_tbl = social_module:update_friend_info_with_chat_order(self._friend_info_tbl)
  self:_refresh_friend_list()
  self:_refresh_friend_lvl()
end

function M:_on_friend_ship_add(data)
  if data == nil or self._cur_friend_data == nil then
    return
  end
  if self._cur_friend_data.uid == data.uid then
    self:_refresh_friend_lvl()
  end
end

function M:_refresh_friend_list()
  local total_friend_count = #self._friend_info_tbl
  UIUtil.set_active(self._trans_mask, false)
  self:_refresh_best_friend_ad()
  if 0 < total_friend_count then
    if not self._is_init then
      self._is_init = true
      self._friend_list_grid_scroller:Init(pack(self, M._on_friend_list), total_friend_count)
    else
      for _, item in pairs(self._friend_items) do
        local toggle = item:get_toggle()
        toggle:SetIsOnWithoutNotify(false)
        item:set_selected(false)
        toggle.interactable = true
      end
      self._friend_list_grid_scroller:ReLoad(pack(self, M._on_friend_list), total_friend_count)
    end
  elseif self._is_init then
    self._friend_list_grid_scroller:ReLoad(pack(self, M._on_friend_list), 0)
  end
end

function M:on_friend_request_infos_update()
  local state = RedPointUtil.find_friend_request_red_point_state()
  self._apply_red_point:ShowRedPoint(state)
  self:refresh_list_view()
end

function M:refresh_list_view(is_chat)
  chat_module:clear_private_chat()
  UIUtil.set_active(self._trans_search_bar, self.cur_friend_type == 1)
  self._ui_state:SetState(self.cur_friend_type)
  if self.cur_friend_type == 0 then
    if 1 > #social_module:get_friend_info_tbl() then
      self._ui_state:SetState(2)
    else
      self._ui_state:SetState(0)
    end
  end
  if self.cur_friend_type == 1 then
    if 1 > table.count(social_module:get_friend_request_tbl()) then
      self._ui_state:SetState(3)
    else
      self._ui_state:SetState(1)
    end
  end
  if not social_module:check_friend_in_list(star_friend_social_module.cur_friend_uid) then
    star_friend_social_module:clear_friend_info_scene()
    star_friend_social_module:set_cur_friend_uid(-1)
  end
  if is_chat then
    UIUtil.set_active(self._trans_bubble, false)
    self.holder:_refresh_chat_view()
    star_friend_social_module:to_star_friend_chat_camera(true)
  else
    if not star_friend_social_module.is_chat_panel_open then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        star_friend_social_module.is_far = true
        star_friend_social_module:ste_info_star_distance(star_friend_social_module.is_far, false)
      end)
    end
    self:_refresh_friend_view()
  end
end

function M:_refresh_friend_view()
  chat_module:set_cur_chat_uid(-1)
  local info_tbl
  if self.cur_friend_type == 0 then
    info_tbl = social_module:get_friend_info_with_chat_order()
  elseif self.cur_friend_type == 1 then
    info_tbl = social_module:get_friend_request_tbl()
    self:_sort_friend_info(info_tbl)
  end
  self:refresh_view(info_tbl)
end

function M:_sort_friend_info(info_tbl)
  table.sort(info_tbl, function(a, b)
    if a.is_online ~= b.is_online then
      return a.is_online
    end
    if a.last_chat_time ~= b.last_chat_time then
      return a.last_chat_time > b.last_chat_time
    end
    if a.become_friend_time ~= b.become_friend_time then
      return a.become_friend_time > b.become_friend_time
    end
    return a.uid < b.uid
  end)
end

function M:select_item()
  for _, item in pairs(self._friend_items) do
    local is_selected = item:check_is_select_friend(self._cur_friend_data)
    local toggle = item:get_toggle()
    toggle:SetIsOnWithoutNotify(is_selected)
    item:set_selected(is_selected)
    toggle.interactable = not is_selected
  end
end

return M
