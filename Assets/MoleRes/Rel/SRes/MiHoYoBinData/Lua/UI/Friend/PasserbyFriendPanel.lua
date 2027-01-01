local M = G.Class("PasserbyFriendPanel", G.UIPanel)
local base = G.UIPanel
local SaleBoxSocialInfoView = require("UI/Social/SaleBoxSocialInfoView")
local effect_max_num = 5

function M:init()
  base.init(self)
  self._lst_item_infos = nil
  self._is_init = false
  self._child_angle_filter = nil
  self._tbl_items = nil
  self._cur_pos = Vector2.zero
  self._last_pos = Vector2.zero
  self._delta_pos = Vector2.zero
  self._cur_euler_angle_y = 0
  self._drag_dis = 0
  self._rotation_sensitivity = 0.2
  self._select_index = 0
  self._cur_info = nil
  self._select_cls = nil
  self._tbl_index_and_item_data = nil
  self._cur_signal_count = 0
  self._is_send_fire = false
  self._tbl_max_effects = nil
  self._red_time = 0
  self._tbl_cur_show_index = nil
  self._select_uid = 0
  self._bubble_guid = nil
  self._sale_query_token = 0
  self._sale_query_uid = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_drag_event()
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._red_time > 0 then
    self._red_time = self._red_time - deltaTime
    if self._red_time <= 0 then
      self:_refresh_red()
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  self._tbl_items = {}
  social_module:close_star_lv_info()
  self._child_angle_filter:HideAll()
  if self._tbl_max_effects then
    for _, v in pairs(self._tbl_max_effects) do
      CsUIParticleManagerUtil.Recycle(v)
    end
    self._tbl_max_effects = {}
  end
end

function M:on_destroy()
  base.on_destroy(self)
  self._child_angle_filter:Close()
  if self._tbl_max_effects then
    for _, v in pairs(self._tbl_max_effects) do
      CsUIParticleManagerUtil.Recycle(v)
    end
    self._tbl_max_effects = {}
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.refresh_passerby_recv_signal_record_red, function()
    self:_refresh_btn_record_red()
  end)
  self:add_evt_listener(EventID.OnPasserByPlayerInfoNotify, function()
    local new_count = CsSocialModuleUtil.GetSignalCountSendLeft()
    self._cur_signal_count = new_count
    self:_refresh_btn_fire_state()
  end)
  self:add_evt_listener(EventID.OnPasserByAddRecvSignalRecordNotify, function()
    self:_refresh_btn_record_red()
  end)
  self:add_evt_listener(EventID.OnPasserByDelRecvSignalRecordNotify, function()
    self:_refresh_btn_record_red()
  end)
  self:add_evt_listener(EventID.OnFriendRequestingUidsNotify, function()
    self:_refresh_btn_interact_state()
  end)
  self:add_evt_listener(EventID.OnPasserByToppingRsp, function()
    self:refresh_data()
    if not is_null(self._cur_info) then
      for i, v in ipairs(self._lst_item_infos) do
        if v.Uid == self._cur_info.Uid then
          self._select_index = i
        end
      end
    else
      self:_init_select_index()
    end
    self:_refresh_ui()
  end)
  self:add_evt_listener(EventID.OnPasserBySendSignalRsp, function()
    self._is_send_fire = false
  end)
  self:add_evt_listener(EventID.OnPasserByChangeNotify, function(notify)
    if notify.ChangeType == PasserByChangeType.PasserByExchangeTypeChange then
      if self._cur_info ~= nil and self._cur_info.Uid == notify.BriefInfo.Uid then
        self._cur_info = notify.BriefInfo
      end
      for i, info in ipairs(self._lst_item_infos) do
        if info.Uid == notify.BriefInfo.Uid then
          local last_strength = info.SignalStrength
          self._lst_item_infos[i] = notify.BriefInfo
          local new_data = self._tbl_index_and_item_data[i]
          if new_data == nil then
            break
          end
          local cls = self._tbl_items[new_data.ui]
          if cls ~= nil and self._tbl_cur_show_index[i] then
            if self._is_send_fire and last_strength < notify.BriefInfo.SignalStrength then
              self._is_send_fire = false
              self:_play_strength_anim(info, notify.BriefInfo.SignalStrength - last_strength, function()
                cls:lv_up(self._lst_item_infos[i])
                self:_show_max_effect(self._lst_item_infos[i], new_data)
              end)
              break
            end
            cls:refresh(i, new_data, self._lst_item_infos[i])
          end
          break
        end
      end
      self:_refresh_bottom_ui()
    else
      self:refresh_data()
      if notify.ChangeType == PasserByChangeType.PasserByExchangeTypeRemove then
        self:_refresh()
      else
        if self._lst_item_infos[self._select_index] == nil then
          self:_init_select_index()
        end
        self:_refresh_ui()
      end
    end
  end)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_interact, pack(self, M._on_btn_interact_click))
  self:bind_callback(self._btn_fire, pack(self, M._on_btn_fire_click))
  self:bind_callback(self._btn_record, pack(self, M._on_btn_record_click))
  self:bind_callback(self._btn_more, pack(self, M._on_btn_more_click))
  self:bind_callback(self._btn_introduction, pack(self, M._on_btn_introduction_click))
  self:bind_callback(self._btn_star_lv, pack(self, M._on_btn_star_lv_click))
end

function M:_on_btn_interact_click()
  local valid = true
  local can_bond = self._cur_info.SignalStrength >= social_module:get_passerby_cfg().friendsignalthreshold and not CsSocialModuleUtil.IsFriendRequestingByUid(self._cur_info.Uid)
  local menus = {
    {
      desc = UIUtil.get_text_by_id("PASSER_ADD_FRIEND"),
      valid = valid,
      is_highlight = can_bond,
      close = true,
      call_back_action = pack(self, M._add_friend)
    },
    {
      desc = UIUtil.get_text_by_id("Menu_Apply_Visit"),
      valid = true,
      close = true,
      call_back_action = pack(self, M._visit_go)
    }
  }
  local sale_menu_item = self:_build_sale_info_menu_item()
  if sale_menu_item ~= nil then
    menus[#menus + 1] = sale_menu_item
  end
  menus[#menus + 1] = {
    desc = UIUtil.get_text_by_id("Menu_Invite_Visit"),
    valid = true,
    close = true,
    call_back_action = pack(self, M._on_invite)
  }
  menus[#menus + 1] = {
    desc = UIUtil.get_text_by_id("Visit_friend"),
    valid = true,
    close = true,
    call_back_action = pack(self, M._request_island)
  }
  local menus_data = {
    show_position = CsUIUtil.CalculateCanvasLocalPosition(self._trans_interact, UIManagerInstance.canvas_rect, 0.5, 1),
    state = 1,
    menus = menus
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_on_btn_fire_click()
  if self._cur_info == nil then
    return
  end
  if social_module:try_block_friend_request_with_tip() then
    return
  end
  if self._cur_info.SignalStrength >= social_module:get_passerby_cfg().friendsignalthreshold then
    UIUtil.show_tips_by_text_id("PASSER_SIG_MAX")
    return
  end
  if CsSocialModuleUtil.IsInDailySignal(self._cur_info.Uid) then
    UIUtil.show_tips_by_text_id("PASSER_SEND_AREADY")
    return
  end
  if self._cur_signal_count <= 0 then
    UIUtil.show_tips_by_text_id("PASSER_BY_INSUFFICIENT_STARLIGHT_TRY_TOMORROW")
    return
  end
  self._is_send_fire = CsSocialModuleUtil.PasserBySendSignalReq(self._cur_info.Uid)
end

function M:_on_btn_record_click()
  if social_module:try_block_friend_system_with_tip() then
    return
  end
  social_module:open_passerby_recv_signal_record_info()
end

function M:_on_btn_more_click()
  local top_str = UIUtil.get_text_by_id("PASSER_PIN")
  if self._cur_info.ToppingTime > 0 then
    top_str = UIUtil.get_text_by_id("PASSER_PIN_CANCLE")
  end
  local menus_data = {
    show_position = CsUIUtil.CalculateCanvasLocalPosition(self._trans_more, UIManagerInstance.canvas_rect, 0.5, 1),
    state = 1,
    uid = self._cur_info.Uid,
    menus = {
      {
        desc = top_str,
        valid = true,
        close = true,
        call_back_action = pack(self, M._set_top)
      },
      {
        desc = UIUtil.get_text_by_id("Liuyanban_Delete_Comment"),
        valid = true,
        close = true,
        call_back_action = pack(self, M._delete)
      }
    }
  }
  UIManagerInstance:open("UI/Social/CommonMenuDialog", menus_data)
end

function M:_on_btn_introduction_click()
  tutorial_module:open_tutorial_handbook_page_with_tutorial_id(5, 13, 1)
end

function M:_on_btn_star_lv_click()
  social_module:open_star_lv_info()
end

function M:show()
  self:stop_playing_anim()
  self:set_active(true)
  SaleBoxSocialInfoView.query_self_stall_unlocked(function()
    if not self.is_active then
      return
    end
    if is_null(self._cur_info) or self._cur_info.Uid ~= self._sale_query_uid then
      return
    end
    self:_query_sale_info()
  end)
  self:refresh_data()
  self:_refresh()
end

function M:hide()
  self:set_active(false)
  self:_close_sale_update_bubble()
  self._sale_query_token = self._sale_query_token + 1
  self._sale_query_uid = 0
  self:_hide_all_max_effect()
end

function M:init_scene_cmp(scene_obj)
  self._child_angle_filter = UIUtil.find_cmpt(scene_obj, "SceneMap_Ui_Passer_By/Art/Passerby_ui", typeof(ChildAngleFilter))
end

function M:refresh_data()
  self._is_init = true
  self._select_uid = social_module:get_select_uid()
  social_module:set_select_uid(0)
  self._cur_signal_count = CsSocialModuleUtil.GetSignalCountSendLeft()
  self._lst_item_infos = dic_to_list_table(CsSocialModuleUtil.GetAllPasserByBriefInfos())
  table.sort(self._lst_item_infos, function(a, b)
    if a.ToppingTime ~= b.ToppingTime then
      return a.ToppingTime > b.ToppingTime
    end
    if a.SignalStrength ~= b.SignalStrength then
      return a.SignalStrength > b.SignalStrength
    end
    if a.RelationTime ~= b.RelationTime then
      return a.RelationTime < b.RelationTime
    end
    return a.Uid > b.Uid
  end)
end

function M:_init_select_index()
  if #self._lst_item_infos > 0 then
    if 0 < self._select_uid then
      for i, info in ipairs(self._lst_item_infos) do
        if info.Uid == self._select_uid then
          self._select_index = i
        end
      end
    else
      self._select_index = 1
    end
  else
    self._select_index = 0
  end
  self._cur_info = self._lst_item_infos[self._select_index]
end

function M:_refresh()
  self:_init_select_index()
  self:_refresh_ui()
  if not is_null(self._cur_info) then
    star_friend_social_module:request_friend_weather(self._cur_info.Uid)
  else
    star_friend_social_module:request_friend_weather(0)
  end
end

function M:_refresh_ui()
  self:_refresh_friend_count()
  self:_refresh_child_angle_filter()
  if #self._lst_item_infos <= 0 then
    self._ui_state_group_empty:SetState(0)
    self:_query_sale_info()
    return
  end
  self._ui_state_group_empty:SetState(1)
  self:_refresh_bottom_ui()
end

function M:_refresh_friend_count()
  UIUtil.set_text(self._txt_passerby_friend_count, string.format("%s/%s", #self._lst_item_infos, social_module.passerby_friend_num_upper_limmt))
end

function M:_refresh_bottom_ui()
  if self._select_index > 0 then
    self:_refresh_btn_fire_state()
    self:_refresh_btn_record_red()
    self:_refresh_btn_interact_state()
    self:_query_sale_info()
  end
  UIUtil.set_active(self._trans_bottom, self._select_index > 0)
end

function M:_is_sale_info_entry_valid()
  return CsGeLianMarketModuleUtil.QueryPlayerData(CS.miHoYo.HYG.GeLianMarketScope.Self).State.IsUnlock == true and SaleBoxSocialInfoView.is_self_stall_unlocked()
end

function M:_build_sale_info_menu_item()
  if not self:_is_sale_info_entry_valid() then
    return nil
  end
  return {
    desc = UIUtil.get_text_by_id("SaleInformation_ButtonName"),
    valid = true,
    close = true,
    call_back_action = pack(self, M._on_view_sale_info)
  }
end

function M:_on_view_sale_info()
  if is_null(self._cur_info) then
    return
  end
  UIManagerInstance:open("UI/Social/AvatarInfoSaleDialog", {
    uid = self._cur_info.Uid
  })
end

function M:_query_sale_info()
  if is_null(self._cur_info) then
    self._sale_query_token = self._sale_query_token + 1
    self:_close_sale_update_bubble()
    return
  end
  self._sale_query_token = self._sale_query_token + 1
  local token = self._sale_query_token
  local queried_uid = self._cur_info.Uid
  self._sale_query_uid = queried_uid
  self:_close_sale_update_bubble()
  SaleBoxSocialInfoView.query(queried_uid, false, function(view_data)
    if token ~= self._sale_query_token or is_null(self._cur_info) or self._cur_info.Uid ~= queried_uid then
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
    self._bubble_guid = common_ui_module:show_common_bubble_info(tips, self._btn_interact.transform, 3)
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

function M:_refresh_btn_fire_state()
  if is_null(self._cur_info) then
    return
  end
  local is_send = CsSocialModuleUtil.IsInDailySignal(self._cur_info.Uid)
  UIUtil.set_text(self._txt_number, string.format("%s/%s", self._cur_signal_count, social_module:get_passerby_cfg().dailyfreestarlightamount))
  if is_send then
    self._ui_state_group_fire:SetState(1)
    return
  end
  if self._cur_info.SignalStrength >= social_module:get_passerby_cfg().friendsignalthreshold then
    self._ui_state_group_fire:SetState(3)
  elseif self._cur_signal_count <= 0 then
    self._ui_state_group_fire:SetState(2)
  else
    self._ui_state_group_fire:SetState(0)
  end
end

function M:_play_strength_anim(info, add_num, callback)
  if UIManagerInstance:is_show("UI/Friend/FriendRequestDialog") then
    self._cur_signal_count = CsSocialModuleUtil.GetSignalCountSendLeft()
    self:_refresh_btn_fire_state()
  else
    if self._select_cls == nil then
      return
    end
    social_module:open_signal_strength_add_info(self._btn_fire.transform, self._select_cls:get_trans(), function()
      self._cur_signal_count = CsSocialModuleUtil.GetSignalCountSendLeft()
      self:_refresh_btn_fire_state()
      callback()
    end)
  end
end

function M:get_select_index()
  return self._select_index
end

function M:_add_friend()
  if CsSocialModuleUtil.IsFriendRequestingByUid(self._cur_info.Uid) then
    UIUtil.show_tips_by_text_id("PASSER_BY_FRIEND_WAIT")
    return
  end
  if self._cur_info.SignalStrength >= social_module:get_passerby_cfg().friendsignalthreshold then
    social_module:open_passerby_friends_yoo_hoo_info(true, {
      nick_name = self._cur_info.Nickname
    }, self._cur_info.Uid)
    return
  end
  social_module:open_add_friend_confirm_info(self._cur_info.Uid, false, self._cur_info.Nickname)
end

function M:_visit_go()
  if is_null(self._cur_info) then
    return
  end
  social_module:request_visit_player_mainland(social_module.social_transport_entry_source.passerby_friend_panel, self._cur_info.Uid)
end

function M:_on_invite()
  if not self._cur_info.IsOnline then
    UIUtil.show_tips_by_text_id("social_friend_offline", self._cur_info.Nickname)
    return
  end
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  local scene_name = level_module:get_world_display_name(level_module:get_cur_scene_id())
  if scene_name.ToStringExplicit then
    scene_name = scene_name:ToStringExplicit()
  end
  if not level_module:is_cur_public_scene() then
    scene_name = player_module:get_player_data().playerServerData.MainLandName .. UIUtil.get_text_by_id("MainStarName_Road")
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("MultiInviteVisit", scene_name), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    local uid = self._cur_info.Uid
    CsPlayerVisitModuleUtil.InviteFriendComeMainland(uid)
  end)
  popup:show()
end

function M:_request_island()
  if not self._cur_info.IsOnline then
    UIUtil.show_tips_by_text_id("social_friend_offline", self._cur_info.Nickname)
    return
  end
  local dialog = UIManagerInstance:is_show("UI/Social/CommonMenuDialog")
  if not is_null(dialog) then
    dialog:close_self()
  end
  local scene_info = self._cur_info.SceneInfo
  if is_null(scene_info) then
    return
  end
  local redirect_owner_uid
  if not scene_info:InWorldByUid(self._cur_info.Uid) and not scene_info:InPublicWorld() then
    redirect_owner_uid = scene_info.PlayerScene.OwnerUid
  end
  social_module:request_visit_player_current_scene(social_module.social_transport_entry_source.passerby_friend_panel, self._cur_info.Uid, scene_info.SceneId, redirect_owner_uid)
end

function M:_is_invite_valid(show_tips)
  if not self._cur_info.IsOnline then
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
  return true
end

function M:_refresh_btn_interact_state()
  if is_null(self._cur_info) then
    return
  end
  if CsSocialModuleUtil.IsFriendRequestingByUid(self._cur_info.Uid) then
    self._ui_state_group_interact:SetState(2)
  elseif self._cur_info.SignalStrength >= social_module:get_passerby_cfg().friendsignalthreshold then
    self._ui_state_group_interact:SetState(1)
  else
    self._ui_state_group_interact:SetState(0)
  end
end

function M:_refresh_btn_record_red()
  local red_state = RedPointUtil:passerby_recv_signal_record_red_point_state()
  self._red_point_record:ShowRedPoint(red_state)
end

function M:_set_top()
  if social_module:try_block_friend_system_with_tip() then
    return
  end
  self:_hide_all_max_effect()
  if self._cur_info.ToppingTime > 0 then
    CsSocialModuleUtil.PasserByToppingReq(self._cur_info.Uid, false)
  else
    CsSocialModuleUtil.PasserByToppingReq(self._cur_info.Uid, true)
  end
end

function M:_delete()
  if social_module:try_block_friend_system_with_tip() then
    return
  end
  CsSocialModuleUtil.PasserByDelReq(self._cur_info.Uid)
end

function M:_refresh_child_angle_filter()
  if self._tbl_items == nil then
    self._tbl_items = {}
    self._tbl_max_effects = {}
    self._tbl_index_and_item_data = {}
  end
  self._tbl_cur_show_index = {}
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    self._child_angle_filter:Init(#self._lst_item_infos, self._passerbyfrienditem, self._trans_item_parent, pack(self, M._on_item_show), pack(self, M._on_item_hide))
    if self._select_index > 0 then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        self._child_angle_filter:FocusItemIndexAtScreenCenter(self._select_index - 1)
      end)
    end
  end)
end

function M:_on_item_show(index, item_data)
  index = index + 1
  self._tbl_index_and_item_data[index] = item_data
  local cls = self._tbl_items[item_data.ui]
  local info = self._lst_item_infos[index]
  if cls == nil then
    cls = self:add_panel("UI/Friend/PasserbyFriendItem", item_data.ui)
    cls:add_click(function(index)
      local new_data = self._tbl_index_and_item_data[self._select_index]
      local last_cls
      if new_data ~= nil then
        last_cls = self._tbl_items[new_data.ui]
      end
      self._select_index = index
      cls:refresh_select()
      if last_cls ~= nil then
        last_cls:refresh_select()
      end
      self._select_cls = cls
      Logger.Log("选中的擦肩好友状态--显示")
      self._cur_info = self._lst_item_infos[self._select_index]
      self:_refresh_bottom_ui()
      if not is_null(self._cur_info) then
        star_friend_social_module:request_friend_weather(self._cur_info.Uid)
      end
    end)
    self._tbl_items[item_data.ui] = cls
  end
  cls:refresh(index, item_data, info)
  if self._select_index == index then
    self._select_cls = cls
    Logger.Log("选中的擦肩好友状态--显示")
  end
  self:_show_max_effect(info, item_data)
  self._tbl_cur_show_index[index] = true
  if self._red_time <= 0 then
    self._red_time = 0.05
  end
end

function M:_show_max_effect(info, item_data)
  if not is_null(info) and table.count(self._tbl_max_effects) < effect_max_num and info.SignalStrength >= social_module:get_passerby_cfg().friendsignalthreshold then
    local go = CsUIParticleManagerUtil.SpawnParticle("Effects/UI/Eff_UI_TestFriendStar_Trail")
    local trans = go.transform
    trans:SetParent(item_data.trans3D)
    trans:SetLocalPosition(0, 0, 0)
    trans:SetLocalEulerAngles(0, 0, 0)
    UIUtil.set_active(go, false)
    self._tbl_max_effects[info.Uid] = go
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      UIUtil.set_active(go, true)
    end)
  end
end

function M:_on_item_hide(index, item_data)
  index = index + 1
  if item_data and self._select_index == index then
    self._select_cls = nil
    Logger.Log("选中的擦肩好友状态--隐藏")
  end
  local info = self._lst_item_infos[index]
  if not_null(info) and not is_null(self._tbl_max_effects[info.Uid]) then
    CsUIParticleManagerUtil.Recycle(self._tbl_max_effects[info.Uid])
    self._tbl_max_effects[info.Uid] = nil
  end
  self._tbl_cur_show_index[index] = nil
  if self._red_time <= 0 then
    self._red_time = 0.05
  end
end

function M:_hide_all_max_effect()
  for _, go in pairs(self._tbl_max_effects) do
    CsUIParticleManagerUtil.Recycle(go)
  end
  self._tbl_max_effects = {}
end

function M:_refresh_red()
  local info
  local left_index = list_to_table(self._child_angle_filter:GetLeftSideIndices())
  local right_index = list_to_table(self._child_angle_filter:GetRightSideIndices())
  local is_show_left_red, is_show_right_red = false, false
  for _, index in ipairs(left_index) do
    info = self._lst_item_infos[index + 1]
    if not_null(info) and CsSocialModuleUtil.IsShowPasserbyFriendRed(info.Uid) then
      is_show_left_red = true
      break
    end
  end
  for _, index in ipairs(right_index) do
    info = self._lst_item_infos[index + 1]
    if not_null(info) and CsSocialModuleUtil.IsShowPasserbyFriendRed(info.Uid) then
      is_show_right_red = true
      break
    end
  end
  if is_show_left_red then
    self._red_point_left:ShowRedPoint(RedPointType.NewRp)
  else
    self._red_point_left:ShowRedPoint(RedPointType.None)
  end
  if is_show_right_red then
    self._red_point_right:ShowRedPoint(RedPointType.NewRp)
  else
    self._red_point_right:ShowRedPoint(RedPointType.None)
  end
end

function M:_add_drag_event()
  self.binder:BindViewCallback(self._trans_item_parent, EventTriggerType.BeginDrag, pack(self, M._on_begin_drag))
  self.binder:BindViewCallback(self._trans_item_parent, EventTriggerType.Drag, pack(self, M._on_drag))
  self.binder:BindViewCallback(self._trans_item_parent, EventTriggerType.EndDrag, pack(self, M._on_end_drag))
end

function M:_on_begin_drag(evt)
  self._cur_pos = evt.position
  self._last_pos = evt.position
end

function M:_on_drag(evt)
  self._cur_pos = evt.position
  self._delta_pos = self._cur_pos - self._last_pos
  local angle_with_x_axis = Vector2.Angle(self._delta_pos, Vector2.right)
  if 90 < angle_with_x_axis then
    angle_with_x_axis = 180 - angle_with_x_axis
  end
  if angle_with_x_axis <= 60 then
    self._drag_dis = Vector2.Distance(self._cur_pos, self._last_pos)
    if self._cur_pos.x >= self._last_pos.x then
      self._drag_dis = -self._drag_dis
    end
    self._cur_euler_angle_y = self._cur_euler_angle_y + self._drag_dis * self._rotation_sensitivity
    self:_set_angle()
  end
  self._last_pos = self._cur_pos
end

function M:_on_end_drag(evt)
  self._cur_pos = Vector2.zero
  self._last_pos = Vector2.zero
  self._delta_pos = Vector2.zero
  self._drag_dis = 0
end

function M:_set_angle()
  self._child_angle_filter:SetAngle(self._cur_euler_angle_y)
end

return M
