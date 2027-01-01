local M = G.Class("AvatarInfoEditDialog", G.UIWindow)
local base = G.UIWindow
local show_mode = {edit_name = 0, edit_signature = 1}
local TEXT_ID_RENAME_CONFIRM = "ChangeNameComfirm"
local max_name_length = 14

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Social/AvatarInfoEditDialog"
  self.config.type = EUIType.Dialog
  self._show_mode = show_mode.edit_name
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data()
  if extra_data and extra_data.show_mode then
    self._show_mode = extra_data.show_mode
  else
    Logger.LogError("编辑类型不能为nil")
  end
  self._rename_cd_refresh_timer = 0
  if self._show_mode == show_mode.edit_name then
    self:_refresh_rename_cd_tips()
  else
    self:_refresh_tips(extra_data and extra_data.text_tips)
  end
  self:_refresh_view()
  self._edit_input:ResetTipState()
  self:_refresh_confirm_interactable()
end

function M:on_disable()
  base.on_disable(self)
  self._rename_cd_refresh_timer = 0
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._show_mode ~= show_mode.edit_name then
    return
  end
  self._rename_cd_refresh_timer = (self._rename_cd_refresh_timer or 0) + deltaTime
  if self._rename_cd_refresh_timer >= 1 then
    self._rename_cd_refresh_timer = 0
    self:_refresh_rename_cd_tips()
    self:_refresh_confirm_interactable()
  end
end

function M:on_destroy()
  UIUtil.unbind_pure_digit_limit(self._edit_input, self._pure_digit_listener)
  self._pure_digit_listener = nil
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.change_name_succ, pack(self, M._on_change_name_suc))
  self:add_lua_listener(lua_event_module.event_type.change_signature_succ, pack(self, M._on_change_suc))
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_close_btn(self._btn_bg, true)
  self:bind_callback(self._btn_confirm, pack(self, M._on_btn_confirm_click))
  self._pure_digit_listener = pack(self, M._on_edit_input_changed)
  self._edit_input.onValueChanged:AddListener(self._pure_digit_listener)
end

function M:_on_edit_input_changed()
  if self._show_mode ~= show_mode.edit_name then
    return
  end
  UIUtil.limit_pure_digit_input(self._edit_input)
end

function M:_on_btn_confirm_click()
  local text = self._edit_input.text
  if self._show_mode == show_mode.edit_name then
    if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseRename) then
      CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
      return
    end
    if player_module:is_rename_in_cooldown() then
      local tips = player_module:format_rename_cd_tips()
      if tips then
        UIUtil.show_tips(tips)
      end
      self:_refresh_rename_cd_tips()
      return
    end
    if self:_check_name(text) then
      self:_show_rename_confirm_popup(text)
    end
  elseif self._show_mode == show_mode.edit_signature then
    if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseSignature) then
      CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
      return
    end
    phone_module:rename_signature(text)
  end
end

function M:_check_name(name)
  if name == player_module:get_player_name() then
    UIUtil.show_tips_by_text_id("SelfNameNotChange")
    return false
  end
  return UIUtil.check_name_rule(name, max_name_length)
end

function M:_show_rename_confirm_popup(name)
  local display_name = string.wrap_noparse(name)
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id(TEXT_ID_RENAME_CONFIRM, display_name), UIUtil.get_text_by_id("Common_Confirm"), UIUtil.get_text_by_id("Common_Cancel"), nil)
  popup:set_callbacks(function()
    phone_module:rename_nick_name(name)
  end)
  popup:show()
end

function M:_refresh_tips(tips)
  if tips and tips ~= "" then
    UIUtil.set_active(self._txt_tips, true)
    UIUtil.set_text(self._txt_tips, tips)
  else
    UIUtil.set_active(self._txt_tips, false)
  end
end

function M:_refresh_rename_cd_tips()
  self:_refresh_tips(player_module:format_rename_cd_tips())
end

function M:_refresh_confirm_interactable()
  if self._show_mode == show_mode.edit_name then
    self._btn_confirm.interactable = not player_module:is_rename_in_cooldown()
  else
    self._btn_confirm.interactable = true
  end
end

function M:_refresh_view()
  self._state_group:SetState(self._show_mode)
  if self._show_mode == show_mode.edit_name then
    self:_refresh_edit_name()
  elseif self._show_mode == show_mode.edit_signature then
    self:_refresh_edit_signature()
  end
end

function M:_refresh_edit_name()
  self._edit_input.maxCharacters = max_name_length
  local player_name = player_module:get_player_name()
  self._edit_input.text = player_name
end

function M:_refresh_edit_signature()
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 29)
  self._edit_input.maxCharacters = tonumber(cfg.paramstr)
  local signature = player_module:get_player_data().Signature
  self._edit_input.text = signature
end

function M:_on_change_name_suc()
  self:_refresh_edit_name()
  self._rename_cd_refresh_timer = 0
  self:_refresh_rename_cd_tips()
  self:_refresh_confirm_interactable()
end

function M:_on_change_suc()
  self:close_self()
end

return M
