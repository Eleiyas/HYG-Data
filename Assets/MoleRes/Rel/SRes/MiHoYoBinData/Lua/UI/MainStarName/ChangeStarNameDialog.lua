local M = G.Class("ChangeStarNameDialog", G.UIWindow)
local base = G.UIWindow
local max_planet_name_length = 12
local planet_name_rule_tips = {
  empty = "Road_Name_Confirm6",
  illegal = "Road_Name_Confirm7",
  too_long = "Road_Name_Confirm5"
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainStarName/ChangeStarNameDialog"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self:bind_close_btn(self._btn_bg)
  self:bind_close_btn(self._btn_close)
  self:bind_close_btn(self._btn_cancel)
  self:bind_callback(self._btn_confirm, pack(self, M._on_btn_confirm_click))
  self._pure_digit_listener = UIUtil.bind_pure_digit_limit(self._edit_input)
end

function M:on_enable()
  base.on_enable(self)
  self._rename_pending = false
  self._cd_refresh_timer = 0
  self._edit_input.maxCharacters = max_planet_name_length
  self._edit_input.text = player_module:get_player_data().playerServerData.MainLandName
  self._edit_input:ResetTipState()
  self:_refresh_cd_state()
end

function M:update(delta_time)
  base.update(self, delta_time)
  self._cd_refresh_timer = self._cd_refresh_timer + delta_time
  if self._cd_refresh_timer >= 1 then
    self._cd_refresh_timer = 0
    self:_refresh_cd_state()
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaMainStarRenameReturn, pack(self, M._on_rename_rsp))
end

function M:close_self()
  if self._rename_pending then
    return
  end
  base.close_self(self)
end

function M:_on_btn_confirm_click()
  if self._rename_pending then
    return
  end
  local cd_tips = player_module:format_mainland_rename_cd_tips()
  if cd_tips then
    UIUtil.show_tips(cd_tips)
    return
  end
  local name = self._edit_input.text
  if not self:_check_name(name) then
    return
  end
  local display_name = name .. UIUtil.get_text_by_id("MainStarName_Road")
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Road_Name_Confirm10", display_name), UIUtil.get_text_by_id("Road_Name_Confirm_Yes"), UIUtil.get_text_by_id("Road_Name_Confirm_No"), UIUtil.get_text_by_id("Common_Information_Tip"))
  popup:set_callbacks(function()
    if self._rename_pending then
      return
    end
    self._rename_pending = true
    self:_refresh_confirm_interactable()
    NetHandlerIns.net_handler:Request_RenameMainLandReq(name)
  end, nil, nil)
  popup:set_style(ConfirmPopupStyle.Normal)
  popup:show()
end

function M:_check_name(name)
  if not UIUtil.check_name_rule(name, max_planet_name_length, planet_name_rule_tips) then
    return false
  end
  if name == player_module:get_player_data().playerServerData.MainLandName then
    UIUtil.show_tips_by_text_id("Road_Name_Confirm9")
    self:close_self()
    return false
  end
  return true
end

function M:_on_rename_rsp(rsp)
  if not self._rename_pending then
    return
  end
  self._rename_pending = false
  self:_refresh_confirm_interactable()
  if is_null(rsp) or rsp.Retcode ~= 0 then
    self:_refresh_cd_state()
    return
  end
  UIUtil.show_tips_by_text_id("Road_Name_Confirm11")
  lua_event_module:send_event(lua_event_module.event_type.main_star_name_changed)
  self:close_self()
end

function M:_refresh_cd_state()
  local tips = player_module:format_mainland_rename_cd_tips()
  UIUtil.set_active(self._txt_cd_tips, tips ~= nil)
  if tips then
    UIUtil.set_text(self._txt_cd_tips, tips)
  end
  self:_refresh_confirm_interactable()
end

function M:_refresh_confirm_interactable()
  self._btn_confirm.interactable = player_module:get_mainland_rename_cd_remain_sec() <= 0 and not self._rename_pending
end

function M:on_destroy()
  UIUtil.unbind_pure_digit_limit(self._edit_input, self._pure_digit_listener)
  self._pure_digit_listener = nil
  base.on_destroy(self)
end

return M
