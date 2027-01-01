local M = G.Class("InGameLetterItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
end

function M:bind_input_action()
  self:bind_callback(self._btn, pack(self, M._on_click))
end

function M:refresh(letter_vm, click_callback)
  if is_null(letter_vm) then
    return
  end
  self._letter_vm = letter_vm
  self._click_callback = click_callback
  local title = letter_vm.raw:get_letter_from_str()
  local is_readed = letter_vm.is_read
  local have_attachment = mail_full_module:vm_has_reward_not_taken(letter_vm)
  UIUtil.set_text(self._read_title_text, title)
  UIUtil.set_text(self._unread_title_text, title)
  UIUtil.set_active(self._read_trans, is_readed)
  UIUtil.set_active(self._unread_trans, not is_readed)
  UIUtil.set_active(self._attachment_icon, have_attachment)
end

function M:_on_click()
  self._click_callback(self._letter_vm)
end

return M
