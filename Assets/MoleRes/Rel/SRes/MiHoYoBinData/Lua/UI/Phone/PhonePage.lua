local M = G.Class("PhonePage", G.UIWindow)
local base = G.UIWindow
local PhonePageFixedFuncItem = require("UI/Phone/PhonePageFixedFuncItem")
local page_panel_cls = "UI/Phone/PhonePagePanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Phone/PhonePage"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self.config.ability_name = "GaUsePhone"
  self._is_close = false
  self._is_self_close = false
end

function M:_init_feedback_entry()
  if is_null(self._btn_feedback) then
    print("[Phone] 未找到 _btn_feedback，初始化终止")
    return
  end
  self._btn_feedback.enabled = true
  self._btn_feedback.interactable = true
  print("[Phone] FeedbackUrl=", tostring(GlobalVars and GlobalVars.FeedbackUrl or ""))
  local canvas_group = UIUtil.find_cmpt(self._btn_feedback, nil, typeof(CanvasGroup))
  if not is_null(canvas_group) then
    canvas_group.alpha = 1
  end
  local ui_transition = UIUtil.find_cmpt(self._btn_feedback, nil, typeof(UITransitionGroup))
  if not is_null(ui_transition) then
    ui_transition:DoStateTransition(1)
  end
end

function M:on_open()
  base.on_open(self)
  self._resume_from_cover = false
  self._hold_scroll_until_layout = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self:_init_feedback_entry()
  self:_refresh_fixed_function_btns()
  self._page_panel = nil
  self._hint_up_target = nil
  self._hint_down_target = nil
  self._scroll_anim = nil
  self._hint_check_frame = 0
end

function M:on_enable()
  base.on_enable(self)
  local resume = self._resume_from_cover == true
  self._resume_from_cover = false
  self._hold_scroll_until_layout = resume
  if resume then
  else
    self:enter_phone_page_state()
  end
  self._open_photograph = false
  curio_emporium_module:request_first_recharge_state_if_needed()
  little_corner_module:request_post_red_dot()
  self:_refresh_view()
  if not is_null(self.binder) then
    self.binder:SetEnterAnimSpeed(1)
  end
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
  self._is_close = false
  self._is_self_close = false
end

function M:set_active(active, ignore_anim)
  if active == false then
    if self._is_self_close then
      self._is_self_close = false
    else
      ignore_anim = true
    end
  elseif self._resume_from_cover then
  end
  base.set_active(self, active, ignore_anim)
  if active == false and self.config.input_lock_type ~= input_lock_type.none then
    CsCoroutineManagerUtil.Invoke(1, function()
      InputManagerIns:unlock_3C(self)
    end)
  end
end

function M:on_disable()
  base.on_disable(self)
  self:_save_scroll_position()
  self._resume_from_cover = true
  self:set_extra_data(nil)
  if self._page_panel then
    self._page_panel:set_extra_data(nil)
  end
  self._scroll_anim = nil
  self:_hide_menu()
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
  EventCenter.Broadcast(EventID.LuaClosePhonePage, true)
end

function M:clear_on_relogin()
  self:_exit_phone_page_state()
  self._resume_from_cover = false
  self._hold_scroll_until_layout = false
end

function M:enter_phone_page_state()
  InputManagerIns:lock_input_while(0.5)
  CsGameplayUtilitiesCameraUtil.PopState("Packet")
  CsGameplayUtilitiesCameraUtil.PushUIState("Phone")
  self._in_enter_state = true
  self._in_phone_page_state = true
  UIManagerInstance:open("UI/Phone/PhoneInputMaskDialog")
  Logger.Log("[PhonePage] EnterAnim")
end

function M:_exit_phone_page_state()
  if not self._in_phone_page_state then
    return
  end
  CsGameplayUtilitiesCameraUtil.PopState("Phone")
  InputManagerIns:lock_input_while(0.2)
  self._in_phone_page_state = false
  local input_mask_dialog = UIManagerInstance:is_show("UI/Phone/PhoneInputMaskDialog")
  if not is_null(input_mask_dialog) then
    input_mask_dialog:close_self()
  end
  Logger.Log("[PhonePage] ExitAnim")
end

function M:_check_phone_page_state()
  if not self._in_phone_page_state then
    return
  end
  local phone_page = UIManagerInstance:is_show("UI/Phone/PhonePage")
  local b_in_stack = UIManagerInstance:is_in_stack("UI/Phone/PhonePage")
  if is_null(phone_page) and not b_in_stack then
    self:_exit_phone_page_state()
  end
end

function M:_on_enter_phone_state_call_back()
  self._in_enter_state = false
end

function M:_on_exit_phone_state_call_back()
end

function M:stop_ability()
  EntityUtil.stop_phone_ability()
end

function M:update(deltaTime)
  self:_check_phone_page_state()
  self:_update_scroll_anim(deltaTime)
  self._hint_check_frame = (self._hint_check_frame or 0) + 1
  if self._hint_check_frame >= 5 then
    self._hint_check_frame = 0
    self:_refresh_red_point_hint()
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.phone_func_open, pack(self, M.on_phone_func_open))
  self:add_lua_listener(lua_event_module.event_type.on_mails_update, pack(self, M._refresh_mail_red_point))
  self:add_lua_listener(lua_event_module.event_type.letter_update, pack(self, M._refresh_mail_red_point))
  self:add_lua_listener(lua_event_module.event_type.close_phone_page, pack(self, M._on_btn_close_click))
  self:add_evt_listener(EventID.OnWeatherChange, pack(self, M._refresh_weather_info))
  self:add_evt_listener(EventID.RefreshAnnoRedPoint, pack(self, M._refresh_anno_notice_red_point))
  self:add_evt_listener(EventID.RefreshSDKInfoRedPoint, pack(self, M._refresh_feedback_red_point))
  self:add_evt_listener(EventID.LuaOpenStateNotify, pack(self, M._refresh_avatar_info_red_point))
  self:add_evt_listener(EventID.OnEmergencySwitchStateChanged, pack(self, M._refresh_emergency_switch_entries))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._back_ground_btn)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._back_ground_btn, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._btn_quit, function()
    self:_on_quit_game()
  end)
  self:bind_callback(self._copy_guid_btn, pack(self, M._on_copy_guid))
  self:bind_callback(self._info_btn, pack(self, M._on_info_btn))
  self:bind_callback(self._notice_btn, pack(self, M._on_notice_btn))
  self:bind_callback(self._btn_feedback, pack(self, M._on_feedback_btn))
  self:bind_callback(self._btn_avatar_info, pack(self, M._on_avatar_info_click))
  self:bind_callback(self._btn_copyuid, pack(self, M._on_copy_guid))
  self:bind_callback(self._menu_close_btn, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_hint_red_point_up, function()
    self:_on_hint_red_point_click(true)
  end)
  self:bind_callback(self._btn_hint_red_point_down, function()
    self:_on_hint_red_point_click(false)
  end)
end

function M:_refresh_fixed_function_btns()
  local fixed_func_item_cls = "UI/Phone/PhonePageFixedFuncItem"
  self:add_panel(fixed_func_item_cls, self._setting_btn.transform, PhonePageFixedFuncItem.function_enum.settings)
  self:add_panel(fixed_func_item_cls, self._mail_btn.transform, PhonePageFixedFuncItem.function_enum.mails)
  if not is_null(self._btn_feedback) then
    self:_init_feedback_entry()
  end
end

function M:close()
  self:_on_btn_close_click(false)
end

function M:_on_btn_close_click(is_self_close)
  if not UIManagerInstance:is_top(self.guid) then
    return
  end
  if self:_in_menu_show() then
    self:_hide_menu()
    return
  end
  if is_self_close ~= false then
    self._is_self_close = true
  end
  self:close_self()
end

function M:_on_avatar_info_click()
  if not Lua3CUtil.can_enter_function_entrance(FunctionEntranceType.AvatarInfo, false) then
    return
  end
  if self:_in_menu_show() then
    self:_hide_menu()
  end
  avatar_info_editor_module.record_diy_unlock_seen()
  self:_refresh_avatar_info_red_point()
  UIManagerInstance:open("UI/Social/AvatarInfoPage")
end

function M:_on_back()
  if self._in_enter_state == true then
    return
  end
  self:_on_btn_close_click()
end

function M:_refresh_view()
  self:_refresh_base_info()
  self:_refresh_weather_info()
  self:_refresh_mail_red_point()
  self:_refresh_anno_notice_red_point()
  self:_refresh_feedback_red_point()
  self:_refresh_avatar_info_red_point()
  self:_refresh_emergency_switch_entries()
  self._mask_viewport.enabled = true
end

function M:_refresh_emergency_switch_entries(_)
  if not is_null(self._mail_btn) then
    UIUtil.set_active(self._mail_btn, not mails_module:is_mail_entry_hidden())
  end
  if not is_null(self._notice_btn) then
    UIUtil.set_active(self._notice_btn, not CsMiHoYoSDKManagerUtil.IsAnnouncementEntryHidden())
  end
  if not is_null(self._btn_feedback) then
    UIUtil.set_active(self._btn_feedback, not FeedbackUrlUtil.is_hide_mode())
  end
  self:_refresh_open_functions()
end

function M:_refresh_base_info()
  local now_time = os.date("%H:%M", TimeUtil.ServerUtcTimeSeconds)
  local am_pm = os.date("%p", TimeUtil.ServerUtcTimeSeconds)
  local now_date = TextMapFormatUtil.FormatDateMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(TimeUtil.ServerUtcTimeSeconds):ToLocalTime())
  local player_name = player_module:get_player_name()
  local signature = player_module:get_player_data().Signature
  local uid = tostring(player_module:get_player_uid())
  UIUtil.set_text(self._time_text, now_time)
  UIUtil.set_text(self._am_pm_text, am_pm)
  UIUtil.set_text(self._date_text, now_date)
  UIUtil.set_text(self._name_text, player_name)
  UIUtil.set_text(self._txt_sign, signature)
  UIUtil.set_text(self._uid_text, uid)
end

local TEMP_APP_HIDE_CHECK = {
  [OpenStateType.OpenStateCurioShop] = 76,
  [OpenStateType.OpenStateCurioGacha] = 79
}

function M:_is_app_temporary_hidden(open_state_type, pre_checked_set)
  local check_id = TEMP_APP_HIDE_CHECK[open_state_type]
  if not check_id then
    return false
  end
  if pre_checked_set then
    return pre_checked_set[check_id] == true
  end
  local cfg = ExcelDataUtil.get_value(typeof(BMobilePhoneCfg), check_id)
  return is_null(cfg)
end

function M:_is_app_blocked_by_emergency_switch(open_state_type)
  if open_state_type == OpenStateType.OpenStateCurioShop then
    return curio_emporium_module:is_store_blocked()
  end
  if open_state_type == OpenStateType.OpenStateActivityCenter then
    return activity_center_module:is_activity_center_entry_hidden()
  end
  if open_state_type == OpenStateType.OpenStateThemeSeason then
    return theme_season_module:is_theme_season_entry_hidden()
  end
  if open_state_type == OpenStateType.OpenStateCurioGacha then
    return gacha_module:is_gacha_entry_hidden()
  end
  return false
end

function M:_refresh_open_functions()
  self._func_on_cfg_tbl = {}
  local mobile_phone_cfg_dict = LocalDataUtil.get_table(typeof(PhoneAppButtonCfg)) or {}
  local sort_cfg = {}
  for index, mobile_phone_cfg in pairs(mobile_phone_cfg_dict) do
    table.insert(sort_cfg, mobile_phone_cfg)
  end
  table.sort(sort_cfg, function(a, b)
    return a.priority < b.priority
  end)
  local temp_hidden_set = {}
  if next(TEMP_APP_HIDE_CHECK) then
    local b_phone_cfg_tbl = ExcelDataUtil.get_table(typeof(BMobilePhoneCfg)) or {}
    for _, check_id in pairs(TEMP_APP_HIDE_CHECK) do
      if is_null(b_phone_cfg_tbl[check_id]) then
        temp_hidden_set[check_id] = true
      end
    end
  end
  for _, mobile_phone_cfg in ipairs(sort_cfg) do
    if OpenStateUtil.GetStateIsOpen(mobile_phone_cfg.openStateType) and not self:_is_app_temporary_hidden(mobile_phone_cfg.openStateType, temp_hidden_set) and not self:_is_app_blocked_by_emergency_switch(mobile_phone_cfg.openStateType) then
      table.insert(self._func_on_cfg_tbl, mobile_phone_cfg)
    end
  end
  self:_refresh_app_list()
end

function M:_refresh_app_list()
  if is_null(self._page_prefab) or is_null(self._scroll_app) then
    Logger.LogError("[PhonePage] _page_prefab / _scroll_app 未绑定，App 列表无法创建")
    return
  end
  if self._page_panel == nil then
    local page_trans = UIUtil.load_prefab_set_parent(self._page_prefab, self._scroll_app.content, "PageOne")
    if is_null(page_trans) then
      return
    end
    self._page_panel = self:add_panel(page_panel_cls, page_trans)
    self._page_panel:set_active(true)
  end
  self._page_panel:set_extra_data(self:get_extra_data())
  self._page_panel:set_data(self._func_on_cfg_tbl, 0)
  self._page_panel:check_download_animation()
  if self._hold_scroll_until_layout then
    CsCoroutineManagerUtil.InvokeNextFrame(pack(self, M._restore_scroll_position))
  else
    CsCoroutineManagerUtil.InvokeNextFrame(pack(self, M._reset_scroll_position))
  end
end

function M:_save_scroll_position()
  self._saved_scroll_y = nil
  if is_null(self._scroll_app) or is_null(self._scroll_app.content) then
    return
  end
  self._saved_scroll_y = self._scroll_app.content.anchoredPosition.y
end

function M:_restore_scroll_position()
  self._hold_scroll_until_layout = false
  if is_null(self._scroll_app) or is_null(self._scroll_app.content) or self._saved_scroll_y == nil then
    return
  end
  self._scroll_anim = nil
  self._scroll_app:StopMovement()
  local pos = self._scroll_app.content.anchoredPosition
  self._scroll_app.content.anchoredPosition = Vector2(pos.x, self._saved_scroll_y)
  self:_refresh_red_point_hint()
end

function M:_sample_enter_anim_end()
  if is_null(self.binder) or is_null(self.binder._uiAnimationHelper) then
    return
  end
  local animas = self.binder._uiAnimationHelper.allAnimas
  if is_null(animas) then
    return
  end
  for i = 0, animas.Count - 1 do
    local variant = animas[i]
    local is_enter = variant ~= nil and (variant.uiAnimationType == 1 or variant.clipName == "BGPhoneEnterAnimTest")
    if is_enter and not is_null(variant.animation) and string.is_valid(variant.clipName) then
      local clip = variant.animation:GetClip(variant.clipName)
      if not is_null(clip) then
        local sample_time = clip.length
        if 0 < sample_time then
          sample_time = sample_time - 1.0E-4
        end
        clip:SampleAnimation(variant.animation.gameObject, sample_time)
      end
    end
  end
end

function M:_reset_scroll_position()
  if is_null(self._scroll_app) then
    return
  end
  local content = self._scroll_app.content
  if is_null(content) then
    return
  end
  self._scroll_anim = nil
  self._scroll_app:StopMovement()
  local pos = content.anchoredPosition
  content.anchoredPosition = Vector2(pos.x, self:_calc_app_scroll_offset())
  self:_refresh_red_point_hint()
end

function M:_calc_app_scroll_offset()
  local app_trans = self:find_app_trans()
  if is_null(app_trans) then
    return 0
  end
  return self:_calc_offset_for_trans(app_trans)
end

function M:_calc_offset_for_trans(target_trans)
  local content = self._scroll_app.content
  CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(content)
  local view_height = self._scroll_app.viewport.rect.height
  local local_y = content:InverseTransformPoint(target_trans.position).y
  local max_offset = math.max(0, content.rect.height - view_height)
  return Mathf.Clamp(-local_y - view_height * 0.5, 0, max_offset)
end

function M:_get_app_view_side(app_trans)
  local viewport = self._scroll_app.viewport
  local local_y = viewport:InverseTransformPoint(app_trans.position).y
  local half_view = viewport.rect.height * 0.5
  local half_item = app_trans.rect.height * 0.5
  local top_over = local_y - half_item - half_view
  if 0 < top_over then
    return -1, top_over
  end
  local bottom_over = -half_view - (local_y + half_item)
  if 0 < bottom_over then
    return 1, bottom_over
  end
  return 0, 0
end

function M:_refresh_red_point_hint()
  if is_null(self._btn_hint_red_point_up) or is_null(self._btn_hint_red_point_down) then
    return
  end
  if is_null(self._scroll_app) or self._page_panel == nil then
    UIUtil.set_active(self._btn_hint_red_point_up, false)
    UIUtil.set_active(self._btn_hint_red_point_down, false)
    return
  end
  local up_type, down_type = RedPointType.None, RedPointType.None
  local up_priority, down_priority = math.huge, math.huge
  local up_dist, down_dist = math.huge, math.huge
  self._hint_up_target = nil
  self._hint_down_target = nil
  for _, func_item in pairs(self._page_panel:get_func_items()) do
    if func_item ~= nil and func_item.is_active and not_null(func_item.trans) then
      local red_point_type = func_item:get_red_point_type()
      if red_point_type ~= RedPointType.None then
        local side, distance = self:_get_app_view_side(func_item.trans)
        local priority = red_point_util:get_mobile_red_point_priority(red_point_type)
        if side < 0 then
          if up_priority > priority then
            up_priority = priority
            up_type = red_point_type
          end
          if up_dist > distance then
            up_dist = distance
            self._hint_up_target = func_item.trans
          end
        elseif 0 < side then
          if down_priority > priority then
            down_priority = priority
            down_type = red_point_type
          end
          if down_dist > distance then
            down_dist = distance
            self._hint_down_target = func_item.trans
          end
        end
      end
    end
  end
  self:_apply_red_point_hint(self._btn_hint_red_point_up, self._hint_red_point_up, up_type)
  self:_apply_red_point_hint(self._btn_hint_red_point_down, self._hint_red_point_down, down_type)
end

function M:_apply_red_point_hint(btn, container, red_point_type)
  local show = red_point_type ~= RedPointType.None
  UIUtil.set_active(btn, show)
  if show and not_null(container) then
    container:ShowRedPoint(red_point_type)
  end
end

function M:_on_hint_red_point_click(is_up)
  local target = is_up and self._hint_up_target or self._hint_down_target
  if is_null(target) then
    return
  end
  self:_scroll_to_trans(target, true)
end

function M:scroll_to_app(app_entrance_id, animated)
  if not (self._page_panel ~= nil and app_entrance_id) or app_entrance_id == FunctionEntranceType.None then
    return false
  end
  local target = self._page_panel:get_app_trans(app_entrance_id)
  if is_null(target) then
    return false
  end
  self:_scroll_to_trans(target, animated)
  return true
end

function M:_scroll_to_trans(target_trans, animated)
  if is_null(self._scroll_app) or is_null(target_trans) then
    return
  end
  local content = self._scroll_app.content
  if is_null(content) then
    return
  end
  local to_y = self:_calc_offset_for_trans(target_trans)
  self._scroll_app:StopMovement()
  local pos = content.anchoredPosition
  if not animated then
    self._scroll_anim = nil
    content.anchoredPosition = Vector2(pos.x, to_y)
    self:_refresh_red_point_hint()
    return
  end
  self._scroll_anim = {
    from = pos.y,
    to = to_y,
    time = 0,
    duration = 0.25,
    last_y = pos.y
  }
end

function M:_update_scroll_anim(delta_time)
  local anim = self._scroll_anim
  if anim == nil then
    return
  end
  if is_null(self._scroll_app) or is_null(self._scroll_app.content) then
    self._scroll_anim = nil
    return
  end
  local content = self._scroll_app.content
  if math.abs(content.anchoredPosition.y - anim.last_y) > 1 then
    self._scroll_anim = nil
    return
  end
  anim.time = anim.time + delta_time
  local t = anim.duration > 0 and math.min(anim.time / anim.duration, 1) or 1
  local k = 1 - (1 - t) * (1 - t)
  local y = anim.from + (anim.to - anim.from) * k
  content.anchoredPosition = Vector2(content.anchoredPosition.x, y)
  anim.last_y = y
  if 1 <= t then
    self._scroll_anim = nil
    self:_refresh_red_point_hint()
  end
end

function M:_refresh_weather_info()
  local weather_locked = CsGameplayUtilitiesWeatherUtil.GetIsWeatherLocked()
  UIUtil.set_active(self._weather_icon, not weather_locked)
  if weather_locked then
    return
  end
  local cur_weather = CsGameplayUtilitiesWeatherUtil.GetCurWeather()
  local weather_state_cfg = CsGameplayUtilitiesWeatherUtil.GetWeatherStateCfg(cur_weather)
  if weather_state_cfg then
    local icon_path
    if weather_clock_module:is_now_night() and string.is_valid(weather_state_cfg.iconnight) then
      icon_path = weather_state_cfg.iconnight
    else
      icon_path = weather_state_cfg.icon or ""
    end
    UIUtil.set_image(self._weather_icon, icon_path, self:get_load_proxy())
  end
end

function M:find_app_trans()
  local extra = self:get_extra_data()
  if not extra then
    return nil
  end
  local app_entrance_id = extra.app_entrance_id
  if not app_entrance_id or app_entrance_id == FunctionEntranceType.None then
    return nil
  end
  if self._page_panel == nil then
    return nil
  end
  return self._page_panel:get_app_trans(app_entrance_id)
end

function M:on_before_close()
  base.on_before_close(self)
  self:_exit_phone_page_state()
end

function M:on_destroy()
  base.on_destroy(self)
  self._page_panel = nil
  self._scroll_anim = nil
  self._hint_up_target = nil
  self._hint_down_target = nil
  self._in_enter_state = false
end

function M:_on_copy_guid()
  local uid = tostring(player_module:get_player_uid())
  CS.UnityEngine.GUIUtility.systemCopyBuffer = uid
  UIUtil.show_tips_by_text_id("Message_Copy_Done")
  self:_hide_menu()
end

function M:_on_info_btn()
  self:_show_menu()
end

function M:_on_notice_btn()
  CsMiHoYoSDKManagerUtil.ShowAnnouncement(true)
end

function M:_on_friend_btn()
  social_module:open_star_friend_social_page()
end

function M:_on_feedback_btn()
  FeedbackUrlUtil.open()
end

function M:_show_menu()
  UIUtil.set_active(self._obj_menu, true)
  self:_refresh_avatar_info_red_point()
end

function M:_hide_menu()
  UIUtil.set_active(self._obj_menu, false)
end

function M:_in_menu_show()
  return self._obj_menu.activeSelf
end

function M:_on_quit_game()
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Confirm_Bake_To_Login"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    CsGameManagerUtil:GoBackHome()
  end)
  popup:show()
end

function M:on_phone_func_open(open_state_type)
  if open_state_type == OpenStateType.OpenStateCamera then
    UINavigatorIns.enter_photograph(nil, function()
      if self.config.input_lock_type ~= input_lock_type.none then
        InputManagerIns:unlock_3C(self)
      end
      self:close_self()
    end)
  end
end

function M:_refresh_mail_red_point()
  local red_point_type, red_point_num = RedPointUtil:system_mail_red_point_state()
  self._red_point_mail:ShowRedPoint(red_point_type)
end

function M:_refresh_anno_notice_red_point()
  local red_point_type, red_point_num = RedPointUtil:anno_notice_red_point_state()
  self._red_point_notice:ShowRedPoint(red_point_type)
end

function M:_refresh_feedback_red_point()
  local red_point_type, red_point_num = RedPointUtil:get_custom_service_red_point_state()
  self._red_point_feedback:ShowRedPoint(red_point_type)
end

function M:_refresh_avatar_info_red_point()
  if is_null(self._red_point_avatar_info) then
    return
  end
  local red_point_type = avatar_info_editor_module.should_show_diy_unlock_red_point() and RedPointType.NewRp or RedPointType.None
  self._red_point_avatar_info:ShowRedPoint(red_point_type)
end

function M:set_alpha_visible(visible)
  local canvas_group = self.trans:GetComponent(typeof(CanvasGroup))
  if is_null(canvas_group) then
    canvas_group = self.game_obj:AddComponent(typeof(CanvasGroup))
  end
  if is_null(canvas_group) then
    return
  end
  if visible then
    canvas_group.alpha = 1
  else
    canvas_group.alpha = 0
  end
end

return M
