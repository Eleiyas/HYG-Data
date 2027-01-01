local M = G.Class("PhonePageFixedFuncItem", G.UIPanel)
local base = G.UIPanel
local open_anim_event_end_name = "OpenAnimEnd"
local hide_other_anim_event_name = "HideOther"
M.function_enum = {
  settings = 0,
  notify = 1,
  mails = 2
}

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn, pack(self, M.on_click))
end

function M:register_events()
  base.register_events(self)
end

function M:on_click()
  self:_open_function()
end

function M:on_animation_event(key_tag)
  base.on_animation_event(self, key_tag)
  if key_tag == open_anim_event_end_name then
    self:_open_function()
  end
  if key_tag == hide_other_anim_event_name then
    lua_event_module:send_event(lua_event_module.event_type.phone_func_anim_hide_other, nil)
  end
end

function M:_open_function()
  if is_null(self._extra_data) then
    return
  end
  if self._extra_data == self.function_enum.settings then
    if not Lua3CUtil.can_enter_function_entrance(FunctionEntranceType.Setting, false) then
      return
    end
    UINavigatorIns.visible_phone_page(false)
    UIManagerInstance:open("UI/Setting/SettingPage")
  end
  if self._extra_data == self.function_enum.mails then
    if not Lua3CUtil.can_enter_function_entrance(FunctionEntranceType.Mail, false) then
      return
    end
    UINavigatorIns.visible_phone_page(false)
    mails_module:open_mail_page()
  end
end

return M
