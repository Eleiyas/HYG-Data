local M = G.Class("OnlineAuthorityPage", G.UIWindow)
local base = G.UIWindow
local spring_notice_panel_cls = "UI/MainActivity_y1/SpringFestival/SpringFestivalNotice/SpringFestivalCommonNoticePanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/OnlineAuthorityPage"
  self.config.type = EUIType.Page
  self._person_item_list = {}
  self._spring_notice_panel = nil
  self._is_spring_notice_visible = false
  self._visit_code_countdown_tick = 0
end

function M:_get_spring_notice_anchor_trans()
  return self._btn_speicial and self._btn_speicial.transform or nil
end

function M:_can_show_spring_notice_entry()
  local in_main_island = spring_festival_gate_module ~= nil and spring_festival_gate_module.is_in_main_island ~= nil and spring_festival_gate_module:is_in_main_island() == true
  if not in_main_island then
    return false
  end
  local tracker_pass = spring_festival_gate_module.is_tracker_8010_pass ~= nil and spring_festival_gate_module:is_tracker_8010_pass() == true
  if not tracker_pass then
    return false
  end
  return spring_festival_gate_module ~= nil and spring_festival_gate_module.is_drop_rate_up_activity_opened ~= nil and spring_festival_gate_module:is_drop_rate_up_activity_opened() == true
end

function M:_refresh_special_btn_visible()
  local show = self:_can_show_spring_notice_entry()
  if not is_null(self._btn_speicial) then
    UIUtil.set_active(self._btn_speicial.gameObject, show == true)
  end
  UIUtil.set_active(self._img_empty_state, show ~= true)
  if show ~= true then
    if self._spring_notice_panel then
      self._spring_notice_panel:hide_notice()
    end
    self._is_spring_notice_visible = false
  end
end

function M:_ensure_spring_notice_panel()
  if self._spring_notice_panel then
    return self._spring_notice_panel
  end
  if spring_festival_gate_module == nil or spring_festival_gate_module.is_common_notice_gate_open == nil or not spring_festival_gate_module:is_common_notice_gate_open() then
    return nil
  end
  self._spring_notice_panel = self:add_panel_async(spring_notice_panel_cls, nil, self.trans, function(panel)
    panel:setup_notice_host(spring_festival_notice_module and spring_festival_notice_module.scene_type and spring_festival_notice_module.scene_type.online_authority or 2, function()
      return self:_get_spring_notice_anchor_trans()
    end)
    panel:hide_notice()
    if self.is_active then
      panel:on_notice_host_enable()
    end
  end)
  return self._spring_notice_panel
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_ensure_spring_notice_panel()
  self._head_item_pool = {
    pool = {},
    active = {}
  }
  self._person_item_pool = {
    pool = {},
    active = {}
  }
  self._head_item_cls = "UI/MainPage/OnlineHeadItem"
  self._person_item_cls = "UI/MainPage/OnlinePersonItem"
  self._owner_item = self:add_panel(self._person_item_cls, self._trans_owner)
end

function M:on_enable()
  base.on_enable(self)
  self._is_public_scene = level_module:is_cur_public_scene()
  self._is_current_scene_owner = player_module:is_local_player_scene_owner()
  self._is_owner = self._is_public_scene or self._is_current_scene_owner
  if self._is_owner then
    self._permission = nil
    CsPlayerVisitModuleUtil.SocialPlayerQueryMainlandPermissionReq(player_module:get_player_uid())
  end
  if not CsPlayerVisitModuleUtil.HasVisitCodeInfo() then
    CsPlayerVisitModuleUtil.VisitCodeGetInfoReq()
  end
  self:_refresh_panel()
  self:_refresh_gather_tip()
  self:_refresh_special_icon()
  self:_refresh_special_btn_visible()
  self:_refresh_visit_code()
  local panel = self:_ensure_spring_notice_panel()
  if panel then
    panel:on_notice_host_enable()
  end
end

function M:on_disable()
  base.on_disable(self)
  if self._spring_notice_panel then
    self._spring_notice_panel:on_notice_host_disable()
  end
  self._is_spring_notice_visible = false
  self._visit_code_countdown_tick = 0
  self._visit_code_need_countdown = false
end

function M:update(delta_time)
  base.update(self, delta_time)
  if not self._visit_code_need_countdown then
    return
  end
  self._visit_code_countdown_tick = self._visit_code_countdown_tick + delta_time
  if self._visit_code_countdown_tick < 1 then
    return
  end
  self._visit_code_countdown_tick = 0
  self:_refresh_visit_code()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnVisitorInfoChange, pack(self, M._refresh_panel))
  self:add_evt_listener(EventID.LuaGuestGatherTipChange, pack(self, M._refresh_gather_tip))
  self:add_evt_listener(EventID.OnPlayerVisitMainIslandPermission, function(permission)
    self._permission = permission
    self:_refresh_panel()
  end)
  self:add_evt_listener(EventID.OnVisitCodeInfoChanged, pack(self, M._refresh_visit_code))
  self:add_evt_listener(EventID.LuaChangePacket, pack(self, M._refresh_special_btn_visible))
  
  local function _spring_gate_refresh()
    self:_ensure_spring_notice_panel()
    self:_refresh_special_btn_visible()
  end
  
  self:add_evt_listener(EventID.SpringFestivalDailyRefreshNotify, _spring_gate_refresh)
  self:add_evt_listener(EventID.OnActivityListChanged, _spring_gate_refresh)
  self:add_evt_listener(EventID.OnActivityDataAdded, function(activity_id)
    if spring_festival_gate_module == nil or spring_festival_gate_module.get_drop_rate_up_activity_id == nil then
      return
    end
    local target_id = spring_festival_gate_module:get_drop_rate_up_activity_id()
    if target_id <= 0 or tonumber(activity_id) ~= target_id then
      return
    end
    _spring_gate_refresh()
  end)
  self:add_evt_listener(EventID.TrackerUpdateNotify, function(tracker_id)
    if tonumber(tracker_id) ~= 8010 then
      return
    end
    _spring_gate_refresh()
  end)
  self:add_evt_listener(EventID.SpringFestivalSyncDataNotify, function()
    _spring_gate_refresh()
  end)
  if spring_festival_notice_module and spring_festival_notice_module.try_consume_initial_sync_data then
    spring_festival_notice_module:try_consume_initial_sync_data()
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_bg_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close_online, pack(self, M._on_btn_close_online_click))
  self:bind_callback(self._btn_bg_close, pack(self, M._on_btn_bg_close_click))
  self:bind_callback(self._btn_close, pack(self, M.close_self))
  self:bind_callback(self._btn_to_permission, function()
    UIManagerInstance:open("UI/PlayerVisit/PlayerVisitPage", "visit_go")
  end)
  self:bind_callback(self._tog_display, function(is_on)
    self:_on_btn_display_click(is_on)
  end)
  self:bind_callback(self._btn_speicial, pack(self, M._show_spring_notice_from_special_btn))
  self:bind_callback(self._btn_qr_code, function()
    UIManagerInstance:open("UI/MainPage/OnlineQRCodeDialog")
  end)
end

function M:_on_btn_bg_close_click()
  if self._spring_notice_panel and not is_null(self._spring_notice_panel.game_obj) and self._spring_notice_panel.is_in_show_state ~= nil and self._spring_notice_panel:is_in_show_state() then
    self._spring_notice_panel:hide_notice()
    self._is_spring_notice_visible = false
    return
  end
  self:close_self()
end

function M:_on_btn_close_online_click()
  local popup = UIUtil.get_confirm_popup()
  local tips_text
  if self._is_owner then
    tips_text = UIUtil.get_text_by_id("Confirm_Quit_Online")
  elseif CsPacketModuleUtil.GetItemCountByBackPackType(back_bag_module.bag_main_type.momentary) > 0 then
    tips_text = UIUtil.get_text_by_id("Visit_ResourceTransfer_Confirm1")
  else
    tips_text = UIUtil.get_text_by_id("Visit_GoHome_Confirm1")
  end
  popup:set_texts(tips_text, UIUtil.get_text_by_id("Visit_ResourceTransfer_Confirm1_Yes"), UIUtil.get_text_by_id("Visit_ResourceTransfer_Confirm1_No"), nil)
  popup:set_callbacks(function()
    if self._is_public_scene then
      CsMultiplayerUtilityUtil.PlayerFinishVisitRequest(player_module:get_player_uid())
    else
      CsMultiplayerUtilityUtil.PlayerFinishVisitRequest()
    end
  end)
  popup:show()
end

function M:_on_btn_display_click(is_on)
  if is_on ~= not CsSocialModuleUtil.BlockGuestGatherTip then
    CsSocialModuleUtil.ChangeSetGuestGatherTip()
  end
end

function M:_get_arrow_outline_progress()
  local anim = self._img_arrow_outline
  if is_null(anim) then
    return nil
  end
  local clip = anim.clip
  if is_null(clip) then
    return nil
  end
  local state
  if anim.get_Item ~= nil then
    state = anim:get_Item(clip.name)
  end
  if state == nil then
    state = anim[clip.name]
  end
  if state == nil then
    return nil
  end
  return state.normalizedTime
end

function M:_show_spring_notice_from_special_btn()
  if not self:_can_show_spring_notice_entry() then
    self:_refresh_special_btn_visible()
    return
  end
  Logger.Log("[SpringFestivalNotice] Btn_Speicial clicked")
  self:_refresh_special_icon()
  local panel = self:_ensure_spring_notice_panel()
  if panel == nil or is_null(panel.game_obj) then
    Logger.Log("[SpringFestivalNotice][Error] panel create failed in OnlineAuthorityPage")
    return
  end
  if spring_festival_notice_module == nil or spring_festival_notice_module.trigger_type == nil then
    Logger.Log("[SpringFestivalNotice][Error] module not ready when click Btn_Speicial")
    return
  end
  if self._is_spring_notice_visible then
    panel:hide_notice()
    self._is_spring_notice_visible = false
    return
  end
  local source_arrow_progress = self:_get_arrow_outline_progress()
  local show = panel:show_notice_by_trigger(spring_festival_notice_module.trigger_type.special_btn, nil)
  if not show then
    panel:hide_notice()
    self._is_spring_notice_visible = false
    return
  end
  panel:sync_arrow_outline_progress(source_arrow_progress)
  self._is_spring_notice_visible = true
end

function M:_refresh_special_icon()
  if is_null(self._img_speicial_icon) then
    return
  end
  if CsSpringFestivalModuleUtil == nil or CsSpringFestivalModuleUtil.IsNull() then
    return
  end
  local icon_path = CsSpringFestivalModuleUtil.DailyUpLuckyBagIcon
  if string.is_valid(icon_path) then
    UIUtil.set_image(self._img_speicial_icon, icon_path, self:get_load_proxy())
  end
end

function M:_refresh_visit_code()
  self._visit_code_need_countdown = false
  local show = CsPlayerVisitModuleUtil.HasVisitCodeInfo()
  UIUtil.set_active(self._btn_qr_code, show)
  if not show then
    return
  end
  local info = CsPlayerVisitModuleUtil.GetVisitCodeInfo()
  if info == nil then
    self._state_group_open:SetState(0)
    return
  end
  if not info.DoorOpen then
    self._state_group_open:SetState(0)
    return
  end
  local close_time = info.DoorCloseTime
  if close_time <= 0 then
    self._state_group_open:SetState(1)
    return
  end
  local now = TimeUtil.ServerUtcTimeSeconds
  local remain = math.max(0, close_time - now)
  if remain <= 0 then
    self._state_group_open:SetState(0)
    return
  end
  self._state_group_open:SetState(2)
  UIUtil.set_text(self._txt_cd_dynamic, UIUtil.format_left_time(remain))
  self._visit_code_need_countdown = true
end

function M:_refresh_panel()
  UIUtil.set_active(self._obj_invite_num, self._is_owner)
  UIUtil.set_text(self._txt_invite_num, string.format("<size=30px>%d</size>/%d", CsSocialModuleUtil.CurInviteGatherCount, CsSocialModuleUtil.MaxInviteGatherCount))
  local text = self._is_owner and "Visit_CloseVisit" or "Visit_GoHome"
  UIUtil.set_text_by_id(self._text_close, text)
  self._visitor_info_list = dic_to_list_table(CsSocialModuleUtil.GetAllVisitorInfos())
  if not self._is_public_scene then
    for i, visitor_info in ipairs(self._visitor_info_list) do
      if visitor_info.VisitorUid == player_module:get_scene_owner_uid() then
        table.remove(self._visitor_info_list, i)
        break
      end
    end
  end
  if self._is_public_scene then
    local player_data = player_module:get_player_data()
    local player_server_data = player_data and player_data.playerServerData or nil
    self._owner_info = {
      Name = player_module:get_player_name(),
      CurAvatarId = player_server_data and player_server_data.AvatarID or 0,
      Status = 1
    }
  else
    self._owner_info = CsPlayerVisitModuleUtil.GetOwnerInfo()
  end
  local count = table.count(self._visitor_info_list)
  UIUtil.set_text(self._txt_num, "<size=30px>" .. count .. "</size>/" .. social_module:get_visitor_limit())
  table.sort(self._visitor_info_list, function(a, b)
    return a.VisitorUid < b.VisitorUid
  end)
  self._owner_item:refresh(self._owner_info, true)
  galactic_bazaar_module:generate_and_refreshitems(self, self._person_item_pool, self._visitor_info_list, self._trans_item, self._trans_content, self._person_item_cls, function(item, data)
    item:refresh(data)
  end)
  if self._is_owner then
    if count == 0 then
      if self._permission and self._permission.PermissionType == 2 then
        self._empty_state:SetState(0)
      else
        self._empty_state:SetState(2)
      end
    else
      self._empty_state:SetState(3)
    end
    self._bot_btn_state:SetState(0)
  else
    self._empty_state:SetState(1)
    self._bot_btn_state:SetState(1)
  end
end

function M:refresh_gather_count()
  UIUtil.set_text(self._txt_invite_num, string.format("<size=30px>%d</size>/%d", CsSocialModuleUtil.CurInviteGatherCount, CsSocialModuleUtil.MaxInviteGatherCount))
end

function M:can_manage_visitors()
  return self._is_owner
end

function M:is_managing_mainland_remotely()
  return self._is_public_scene
end

function M:_refresh_gather_tip()
  if self._is_owner then
    self._gather_tip_state:SetState(0)
    self._tog_display.isOn = not CsSocialModuleUtil.BlockGuestGatherTip
  else
    self._gather_tip_state:SetState(1)
  end
end

function M:_refresh_person_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local person_item = self._person_item_list[instance_id]
  if not person_item then
    person_item = self:add_panel("UI/MainPage/OnlinePersonItem", trans)
    self._person_item_list[instance_id] = person_item
  end
  person_item:set_extra_data(self._visitor_info_list[index])
  person_item:refresh()
end

return M
