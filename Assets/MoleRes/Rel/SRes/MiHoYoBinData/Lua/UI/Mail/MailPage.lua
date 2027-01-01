local M = G.Class("SystemMailPage", G.UIWindow)
local base = G.UIWindow
local mail_item_cls_name = "UI/Mail/MailItem"
local mail_detail_cls_name = "UI/Mail/MailContent"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Mail/SystemMailPage"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self._mail_items = nil
  self._expire_mail_ids = nil
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaExitPage, pack(self, M._close_ui))
  self:add_lua_listener(lua_event_module.event_type.on_mails_update, pack(self, M._refresh_view))
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._mail_items = {}
  self._mail_detail = nil
  self._select_mail = nil
  self:set_ui_culling(self._rect_culling, 0.95)
  self._scroll_view_mail_list:SetFrameLoadingSettings(true, 5)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_back)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_back, pack(self, M._on_btn_close_call_back))
  self:bind_callback(self._btn_rule, pack(self, M._on_btn_rule))
  self:bind_callback(self._button_delete_read, pack(self, M._on_btn_delete_read))
  self:bind_callback(self._button_get_reward, pack(self, M._on_btn_batch_get_reward))
end

function M:on_enable()
  base.on_enable(self)
  self._have_init_mail_lst = false
  self._select_mail = nil
  UIUtil.set_active(self._trans_detail, false)
  UIUtil.set_active(self._trans_none, false)
  self:_refresh_data()
end

function M:exit_anim_call_back()
  base.exit_anim_call_back(self)
  UINavigatorIns.visible_phone_page(true)
  UINavigatorIns.set_phone_enter_anim_speed(100)
end

function M:_on_btn_rule()
  if mails_module:try_block_mail_with_tip() then
    return
  end
  UIManagerInstance:open("UI/Mail/MailIntroductionDialog")
end

function M:_on_btn_delete_read()
  if mails_module:try_block_mail_with_tip() then
    return
  end
  local vms = {}
  for _, vm in ipairs(mail_full_module:get_mail_vms()) do
    local mail_has_reward_not_taken = mail_full_module:vm_has_reward_not_taken(vm)
    if vm.is_read and not mail_has_reward_not_taken then
      table.insert(vms, vm)
    end
  end
  if #vms <= 0 then
    UIUtil.show_tips_by_text_id("NoMailCanDelete")
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("CONFIRM_DELETE_READ_MAIL"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"))
  popup:set_callbacks(function()
    if 0 < #vms then
      mail_full_module:delete(vms)
    end
  end)
  popup:show()
end

function M:_on_btn_batch_get_reward()
  if mails_module:try_block_mail_with_tip() then
    return
  end
  local reward_vms = {}
  local unread_vms = {}
  for _, vm in ipairs(mail_full_module:get_mail_vms()) do
    local mail_has_reward_not_taken = mail_full_module:vm_has_reward_not_taken(vm)
    if mail_has_reward_not_taken then
      table.insert(reward_vms, vm)
    end
    if not vm.is_read then
      table.insert(unread_vms, vm)
    end
  end
  if 0 < #unread_vms then
    mail_full_module:mark_read(unread_vms)
  end
  if 0 < #reward_vms then
    mail_full_module:take_reward(reward_vms)
  else
    UIUtil.show_tips_by_text_id("Mail_Taken_Reward_No_Reward")
  end
end

function M:_on_btn_close_call_back()
  self:_close_ui()
end

function M:_refresh_data()
  self._expire_mail_ids = {}
  if mails_module == nil then
    return
  end
  mails_module:fetch_all_mails_req()
end

function M:_refresh_view()
  if mails_module == nil then
    return
  end
  self._show_mails = mail_full_module:get_mail_vms()
  local select_mail_exit = false
  for _, vm in ipairs(self._show_mails) do
    if self._select_mail ~= nil and self._select_mail.key == vm.key then
      select_mail_exit = true
    end
  end
  if not select_mail_exit then
    self._select_mail = nil
  end
  table.sort(self._show_mails, function(a, b)
    if a.recv_time == b.recv_time then
      return a.key > b.key
    end
    return a.recv_time > b.recv_time
  end)
  if not self._have_init_mail_lst then
    self._scroll_view_mail_list:Init(pack(self, M._refresh_mail_item), #self._show_mails)
    self._have_init_mail_lst = true
  else
    self._scroll_view_mail_list:ReLoad(pack(self, M._refresh_mail_item), #self._show_mails)
  end
  local has_mail = #self._show_mails > 0
  UIUtil.set_active(self._trans_list, has_mail)
  UIUtil.set_active(self._trans_detail, self._select_mail ~= nil)
  UIUtil.set_active(self._trans_none, not has_mail)
  self:_refresh_select_mail_detail()
end

function M:_refresh_mail_item(trans, index)
  local instance_id = trans:GetInstanceID()
  local mail_item = self._mail_items[instance_id]
  index = index + 1
  local mail_vm = self._show_mails[index]
  if mail_vm == nil then
    return
  end
  UIUtil.set_active(trans, true)
  if is_null(mail_item) then
    mail_item = self:add_panel(mail_item_cls_name, trans)
    self._mail_items[instance_id] = mail_item
  end
  local is_select = not is_null(self._select_mail) and self._select_mail.key == mail_vm.key
  mail_item:refresh_item(mail_vm, is_select, pack(self, M._on_mail_item_select))
end

function M:_refresh_select_mail_detail()
  if is_null(self._select_mail) then
    return
  end
  if self._mail_detail == nil then
    self._mail_detail = self:add_panel(mail_detail_cls_name, self._trans_detail)
  end
  UIUtil.set_active(self._trans_detail, self._select_mail ~= nil)
  self._mail_detail:refresh_view(self._select_mail)
end

function M:_on_mail_item_select(mail_vm)
  self._select_mail = mail_vm
  self:_refresh_select_mail_detail()
end

function M:_close_ui(guid)
  if self.guid == guid then
    return
  end
  self:close_self()
end

return M
