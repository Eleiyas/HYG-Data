local M = G.Class("MailItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._gift_item_panel = nil
end

function M:_add_btn_listener()
  self:bind_callback(self._toggle, pack(self, M._on_toggle))
end

function M:refresh_item(mail_vm, is_select, mail_select_call_back)
  self._mail_vm = mail_vm
  self._mail_select_call_back = mail_select_call_back
  self._toggle.isOn = is_select
  self:_refresh_view()
  if is_select then
    self:_on_toggle(true)
  end
end

function M:_on_toggle(is_on)
  if not is_on then
    return
  end
  if not is_null(self._mail_select_call_back) then
    self._mail_select_call_back(self._mail_vm)
  end
  self:_refresh_view()
end

function M:_refresh_view()
  if self._mail_vm == nil then
    return
  end
  UIUtil.set_text(self._txt_title, self._mail_vm.raw.text_data.title)
  UIUtil.set_text(self._text_from, self._mail_vm.raw.text_data.sender)
  if not self._toggle.isOn then
    local mail_has_reward_not_taken = mail_full_module:vm_has_reward_not_taken(self._mail_vm)
    UIUtil.set_active(self._trans_reward_taken, not mail_has_reward_not_taken)
    UIUtil.set_active(self._trans_reward_un_taken, not mail_has_reward_not_taken)
  end
  local now_second = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
  local expiry_time = self._mail_vm.expire_at
  local day = math.abs(now_second - expiry_time) / 86400
  local expirty_time = os.date("%Y-%m-%d %H:%M:%S", expiry_time)
  local now_time = os.date("%Y-%m-%d %H:%M:%S", now_second)
  if 1 <= day then
    UIUtil.set_text_by_id(self._txt_time, "SystemMailExpiryDay", math.ceil(day))
  elseif day < 1 then
    local hour = math.ceil(day * 24)
    UIUtil.set_text_by_id(self._txt_time, "SystemMailExpiryHour", hour)
  else
    UIUtil.set_text(self._txt_time, "")
  end
  self:_refresh_red_point()
  if #self._mail_vm.rewards > 0 then
    self:_refresh_attachment_state(true)
    local attachment_item_data = self._mail_vm.rewards[1]
    local item_id = tonumber(attachment_item_data.id) or 0
    if self:_refresh_gift_item(item_id, attachment_item_data.count) then
      return
    end
    return
  end
  self:_hide_gift_item_panel()
  self:_refresh_attachment_state(false)
end

function M:_refresh_red_point()
  local red_point_type = mail_full_module:get_red_point_state(self._mail_vm)
  self._red_point:ShowRedPoint(red_point_type)
end

function M:_refresh_gift_item(item_id, num)
  local item_panel = self:_get_or_create_gift_item_panel()
  if is_null(item_panel) or item_id <= 0 then
    return false
  end
  item_panel:set_item_data(item_id, num)
  UIUtil.set_active(item_panel.trans, true)
  return true
end

function M:_hide_gift_item_panel()
  if not is_null(self._gift_item_panel) then
    UIUtil.set_active(self._gift_item_panel.trans, false)
  end
end

function M:_refresh_attachment_state(has_item)
  if is_null(self._state_group) then
    return
  end
  self._state_group:SetState(has_item and 1 or 0)
end

function M:_get_or_create_gift_item_panel()
  if not is_null(self._gift_item_panel) then
    return self._gift_item_panel
  end
  local item_trans = UIUtil.find_trans(self.trans, "Gift/obj_item_v2_basic_mail_preview")
  if is_null(item_trans) then
    return nil
  end
  self._gift_item_panel = self:add_panel(item_module.item_v2_panel_cls_name, item_trans)
  self:_disable_item_panel_interaction(self._gift_item_panel)
  return self._gift_item_panel
end

function M:_disable_item_panel_interaction(item_panel)
  if is_null(item_panel) then
    return
  end
  local btn = item_panel:get_btn()
  if not is_null(btn) then
    btn.interactable = false
  end
  local graphic_cast = UIUtil.find_cmpt(item_panel.trans, nil, typeof(CS.miHoYo.HYG.UI.GraphicCast))
  if not is_null(graphic_cast) then
    graphic_cast.enabled = false
  end
end

function M:_setup_compact_item_panel(item_panel)
  if is_null(item_panel) then
    return
  end
  UIUtil.set_active(UIUtil.find_gameobject(item_panel.trans, "node/img_bg_quality"), false)
  UIUtil.set_active(UIUtil.find_gameobject(item_panel.trans, "node/txt_num"), false)
  UIUtil.set_active(UIUtil.find_gameobject(item_panel.trans, "node/star_list"), false)
  UIUtil.set_active(UIUtil.find_gameobject(item_panel.trans, "node/RedPoint"), false)
  UIUtil.set_active(UIUtil.find_gameobject(item_panel.trans, "node/img_select"), false)
end

return M
