local M = G.Class("FamilyCommentConfirmDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/FamilyComment/FamilyCommentConfirmDialog"
  self.config.type = EUIType.Dialog
end

function M:on_enable()
  base.on_enable(self)
  local data = self:get_extra_data() or {}
  self._on_confirm = data.on_confirm
  self._on_cancel = data.on_cancel
  self._confirmed = false
  local has_content_text = string.is_valid(data.content_text_id)
  if has_content_text then
    UIUtil.set_text_by_id(self._text_confirm, data.content_text_id)
  end
  UIUtil.set_active(self._text_tomorrow, data.show_tomorrow)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, pack(self, M._on_cancel_click))
  self:bind_callback(self._btn_cancel, pack(self, M._on_cancel_click))
  self:bind_callback(self._btn_confirm, pack(self, M._on_confirm_click))
end

function M:_on_cancel_click()
  local callback = self._on_cancel
  self:close_self()
  if callback then
    callback()
  end
end

function M:_on_confirm_click()
  if self._confirmed then
    return
  end
  self._confirmed = true
  local callback = self._on_confirm
  if callback then
    callback()
  end
  self:close_self()
end

return M
