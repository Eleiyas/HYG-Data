local M = G.Class("NicknameChangeDialog", G.UIWindow)
local base = G.UIWindow
local max_name_length = 14

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Social/NicknameChangeDialog"
  self.config.type = EUIType.Dialog
  self._is_close = false
end

function M:on_create()
  base.on_create(self)
  self._input_field_name.maxCharacters = max_name_length
  self._pure_digit_listener = UIUtil.bind_pure_digit_limit(self._input_field_name)
  self:_add_btn_listener()
  self._uid = nil
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._friend_data = self._extra_data
  self:_refresh_view()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._yes_button, pack(self, M._on_yes))
  self:bind_callback(self._no_button, pack(self, M._on_no))
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:_refresh_view()
  local remark_name = self._friend_data:get_remark_name()
  if remark_name ~= "" then
    self._input_field_name.text = remark_name
  end
end

function M:_on_no()
  self:close_self()
end

function M:_on_yes()
  local new_nick_name = self._input_field_name.text
  local is_clear = CsUIUtil.GetStringCount(new_nick_name) == 0
  if is_clear then
    new_nick_name = ""
  elseif not UIUtil.check_name_rule(new_nick_name, max_name_length) then
    return
  end
  social_module:friend_remark_name_change_req(self._friend_data.uid, new_nick_name)
  self:close_self()
end

function M:on_destroy()
  UIUtil.unbind_pure_digit_limit(self._input_field_name, self._pure_digit_listener)
  self._pure_digit_listener = nil
  base.on_destroy(self)
end

return M
