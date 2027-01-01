local M = G.Class("MailContent", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._is_close = false
  self._is_url_input_locked = false
  self._mail_reward_cls = "UI/Mail/MailReward"
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._mail_rewards = {}
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._mail_rewards = {}
end

function M:on_disable()
  base.on_disable(self)
  self:_unlock_url_input()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnWebViewPageClose, pack(self, M._on_web_view_page_close))
  self:add_evt_listener(EventID.OnApplicationFocus, pack(self, M._on_application_focus))
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._button_delete, pack(self, M._on_delete))
  self:bind_callback(self._txt_content, pack(self, M._on_click_content))
  self:bind_callback(self._button_take, pack(self, M._on_btn_take_reward))
end

function M:refresh_view(mail_vm)
  self._mail_vm = mail_vm
  self:_read_mail()
  UIUtil.set_text(self._txt_title, self._mail_vm.raw.text_data.title)
  self._txt_content.text = mails_module:format_mail_content(self._mail_vm.raw.text_data)
  local send_dt = TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(self._mail_vm.recv_time):ToLocalTime()
  UIUtil.set_text(self._txt_time, TextMapFormatUtil.FormatDateYMD(send_dt) .. " " .. string.format("%02d:%02d:%02d", send_dt.Hour, send_dt.Minute, send_dt.Second))
  local mail_has_reward_not_taken = mail_full_module:vm_has_reward_not_taken(self._mail_vm)
  UIUtil.set_active(self._button_delete, not mail_has_reward_not_taken)
  UIUtil.set_text(self._txt_from, self._mail_vm.raw.text_data.sender)
  UIUtil.set_active(self._button_take, not self._mail_vm.is_taken and mail_full_module:vm_has_rewards(self._mail_vm))
  self:_refresh_attachment()
end

function M:_on_click_content(url)
  if mails_module:try_block_mail_with_tip() then
    return
  end
  self:_lock_url_input()
  if string.find(url, "^external:") then
    local real_url = string.sub(url, #"external:" + 1)
    CsOpenURLUtil.OpenUrlExternal(real_url)
  else
    CsOpenURLUtil.OpenUrl(url)
  end
end

function M:_on_web_view_page_close()
  self:_unlock_url_input()
end

function M:_on_application_focus(has_focus)
  if not has_focus then
    return
  end
  self:_unlock_url_input()
end

function M:_lock_url_input()
  self._is_url_input_locked = true
  InputManagerIns:lock_input(input_lock_from.Common)
end

function M:_unlock_url_input()
  if not self._is_url_input_locked then
    return
  end
  self._is_url_input_locked = false
  InputManagerIns:unlock_input(input_lock_from.Common)
end

function M:_refresh_attachment()
  local has_attachment = mail_full_module:vm_has_rewards(self._mail_vm)
  UIUtil.set_active(self._trans_gift_list, has_attachment)
  if has_attachment == false then
    return
  end
  local count = #self._mail_vm.rewards
  Logger.Log("[MailContent] RewardCount:" .. tostring(count))
  self._scroll_view_gift:Init(pack(self, M._refresh_attachment_item), count)
end

function M:_refresh_attachment_item(trans, index)
  UIUtil.set_active(trans, true)
  local has_attachment = mail_full_module:vm_has_rewards(self._mail_vm)
  if has_attachment == false then
    return
  end
  index = index + 1
  local attachment_item_data = self._mail_vm.rewards[index]
  if attachment_item_data == nil then
    return
  end
  local instance_id = trans:GetInstanceID()
  local mail_reward = self._mail_rewards[instance_id]
  if is_null(mail_reward) then
    mail_reward = self:add_panel(self._mail_reward_cls, trans)
    self._mail_rewards[instance_id] = mail_reward
  end
  mail_reward:refresh_view(attachment_item_data, self._mail_vm.is_taken)
end

function M:_on_delete()
  if mails_module:try_block_mail_with_tip() then
    return
  end
  if self._mail_vm == nil then
    return
  end
  local mail_has_reward_not_taken = mail_full_module:vm_has_reward_not_taken(self._mail_vm)
  if mail_has_reward_not_taken then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("CONFIRM_DELETE_MAIL"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    mail_full_module:delete({
      self._mail_vm
    })
  end)
  popup:show()
end

function M:_read_mail()
  if mails_module == nil or self._mail_vm == nil then
    return
  end
  if not self._mail_vm.is_read then
    mail_full_module:mark_read({
      self._mail_vm
    })
  end
end

function M:_on_btn_take_reward()
  if mails_module:try_block_mail_with_tip() then
    return
  end
  if is_null(self._mail_vm) then
    return
  end
  if not self._mail_vm.is_read then
    mail_full_module:mark_read({
      self._mail_vm
    })
  end
  mail_full_module:take_reward({
    self._mail_vm
  })
end

return M
