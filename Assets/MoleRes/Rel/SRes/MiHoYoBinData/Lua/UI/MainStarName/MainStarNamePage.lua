local M = G.Class("MainStarNamePage", G.UIWindow)
local base = G.UIWindow
local RetCode = CS.Proto.Retcode
local planet_rotate_speed = 0.2
local max_planet_name_length = 12
local planet_name_rule_tips = {
  empty = "Road_Name_Confirm6",
  illegal = "Road_Name_Confirm7",
  too_long = "Road_Name_Confirm5"
}
local left_camera_delay = 2
local enter_animation_name = "MainStarNamePageEnterAnim"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainStarName/MainStarNamePage"
  self.config.scene_prefab_path = "Scene/Map/4_UI/SceneMap_405_HaoYouZhanShi"
  self.config.type = EUIType.Page
  self._is_close = false
end

function M:on_create()
  base.on_create(self)
  self._pure_digit_listener = UIUtil.bind_pure_digit_limit(self._input_name)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._ready_sequence = (self._ready_sequence or 0) + 1
  local ready_sequence = self._ready_sequence
  self:_sample_enter_animation_begin()
  self:_init_scene_data()
  star_friend_social_module:load_player_star()
  CsCoroutineManagerUtil.InvokeAfterFrames(3, function()
    if ready_sequence ~= self._ready_sequence then
      return
    end
    local extra_data = self._extra_data
    lua_event_module:send_event(lua_event_module.event_type.main_star_name_transition_out, extra_data and extra_data.main_star_name_transition_token or nil)
  end)
  self._is_close = false
  self._pressed = false
  self._set_name_successful = false
end

function M:play_enter_anim()
  self._is_play_anim = true
  self._enter_anim_token = (self._enter_anim_token or 0) + 1
  local enter_anim_token = self._enter_anim_token
  CsCoroutineManagerUtil.Invoke(left_camera_delay, function()
    if enter_anim_token ~= self._enter_anim_token or self._is_close then
      return
    end
    star_friend_social_module:to_star_player_left_camera()
    self.binder:PlayEnterAnim(function()
      if enter_anim_token ~= self._enter_anim_token or self._is_close then
        return
      end
      self._is_play_anim = false
      self:enter_anim_call_back()
    end)
  end)
end

function M:_sample_enter_animation_begin()
  if is_null(self._animation) then
    return
  end
  self._animation:Play(enter_animation_name)
  self._animation:Sample()
  self._animation:Stop()
end

function M:on_disable()
  base.on_disable(self)
  self._ready_sequence = (self._ready_sequence or 0) + 1
  self._enter_anim_token = (self._enter_anim_token or 0) + 1
  star_friend_social_module:exit_star_friend_info_page(true)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaMainStarRenameReturn, function(rsp)
    self:_lua_rename_rsp(rsp)
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:handle_back(action)
  action:handle()
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_confirm, pack(self, M._press_confirm))
  self._scroll_drag:SetDragCallback(pack(self, M._on_drag), nil, nil)
end

function M:_on_drag(delta)
  if self._is_play_anim then
    return
  end
  star_friend_social_module:rotate_planet(-(delta * planet_rotate_speed))
end

function M:_press_confirm()
  if self._pressed then
    return
  end
  if self._is_play_anim then
    return
  end
  if self:_check_name() then
    self._pressed = true
    local name = self._input_name.text
    local display_name = name .. UIUtil.get_text_by_id("MainStarName_Road")
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("Road_Name_Confirm_Tip", display_name), UIUtil.get_text_by_id("Road_Name_Confirm_Yes"), UIUtil.get_text_by_id("Road_Name_Confirm_No"), UIUtil.get_text_by_id("Common_Information_Tip"))
    popup:set_callbacks(pack(self, M._confirm_back), pack(self, M._cancel_back), pack(self, M._cancel_back))
    popup:set_style(ConfirmPopupStyle.Normal)
    popup:show()
  end
end

function M:_confirm_back()
  self._set_name_successful = false
  NetHandlerIns.net_handler:Request_RenameMainLandReq(self._input_name.text)
end

function M:_cancel_back()
  self._pressed = false
end

function M:_check_name()
  local cd_tips = player_module:format_mainland_rename_cd_tips()
  if cd_tips then
    UIUtil.show_tips(cd_tips)
    return false
  end
  local name = self._input_name.text
  return UIUtil.check_name_rule(name, max_planet_name_length, planet_name_rule_tips)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  if self._set_name_successful then
    EventCenter.Broadcast(EventID.Performance.OnMainStarNameEnd, 1)
  else
    EventCenter.Broadcast(EventID.Performance.OnMainStarNameEnd, 0)
  end
  star_friend_social_module:close_main_star_name_page(self.guid)
end

function M:_lua_rename_rsp(rsp)
  if is_null(rsp) then
    self._pressed = false
    return
  end
  if rsp.Retcode == 0 then
    self._set_name_successful = true
    self:_on_btn_close_click()
  elseif rsp.Retcode == 149 then
    self._set_name_successful = true
    self:_on_btn_close_click()
    Logger.Log("RetCode : " .. tostring(rsp.Retcode))
  else
    self._pressed = false
    local ret_str = CsUIUtil.GetEnumStr(typeof(RetCode), rsp.Retcode)
    Logger.Log("RetCode : " .. tostring(rsp.Retcode) .. "RetCode Str: " .. ret_str .. " Tip : " .. UIUtil.get_text_by_id(ret_str))
  end
end

function M:_init_scene_data()
  local ctrl_comp = UIUtil.find_cmpt(self.ui_scene_obj, nil, typeof(CS.GameModules.CompanionStar.CompanionStarCtrl))
  if is_null(ctrl_comp) then
    return
  end
  star_friend_social_module:_init_friend_attributes(ctrl_comp)
end

function M:on_destroy()
  UIUtil.unbind_pure_digit_limit(self._input_name, self._pure_digit_listener)
  self._pure_digit_listener = nil
  base.on_destroy(self)
end

return M
