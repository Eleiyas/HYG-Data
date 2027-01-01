local M = G.Class("MailFullItem", G.UIPanel)
local base = G.UIPanel
local ICON_STATE_NPC_OR_SYSTEM = 0
local ICON_STATE_PLAYER_OR_ITEM = 1
local ICON_STATE_NONE = 2
local READ_STATE_UNREAD = 0
local READ_STATE_READ = 1

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:_add_btn_listener()
  self:bind_callback(self._toggle, pack(self, M._on_toggle))
end

function M:refresh_item(vm, index, is_select, select_callback)
  self._vm = vm
  self._index = index
  self._select_callback = select_callback
  self._toggle.isOnValue = is_select
  self:_refresh_view()
end

function M:_on_toggle(is_on)
  if not is_on then
    local group = self._toggle.group
    if not_null(group) and not group:AnyTogglesOn() then
      self._toggle.isOnValue = true
    end
    return
  end
  if not_null(self._select_callback) then
    self._select_callback(self._index)
  end
end

function M:_refresh_view()
  if self._vm == nil then
    return
  end
  UIUtil.set_text(self._txt_title, mail_full_module:get_display_name(self._vm))
  self._state_group_read:SetState(self._vm.is_read and READ_STATE_READ or READ_STATE_UNREAD)
  self:_refresh_icon()
  self:_refresh_time()
  self:_refresh_red_point()
end

function M:_refresh_icon()
  local vm = self._vm
  local bg_path = mail_full_module:get_item_icon_background(vm)
  if string.is_valid(bg_path) then
    UIUtil.set_active(self._img_mail_cell_icon, true)
    UIUtil.set_image(self._img_mail_cell_icon, bg_path, self:get_load_proxy())
  else
    UIUtil.set_active(self._img_mail_cell_icon, false)
  end
  local icon_path, icon_slot = mail_full_module:get_item_icon(vm)
  if icon_slot == mail_full_module.IconSlot.Profile then
    self._state_group_mail_small_icon:SetState(ICON_STATE_NPC_OR_SYSTEM)
    UIUtil.set_image(self._img_npc_icon, icon_path, self:get_load_proxy())
  elseif icon_slot == mail_full_module.IconSlot.Item then
    self._state_group_mail_small_icon:SetState(ICON_STATE_PLAYER_OR_ITEM)
    UIUtil.set_image(self._img_player_head, icon_path, self:get_load_proxy())
  else
    self._state_group_mail_small_icon:SetState(ICON_STATE_NONE)
  end
end

function M:_refresh_time()
  local vm = self._vm
  if vm.source == mail_full_module.Source.Letter then
    local raw = vm.raw
    local cfg = raw ~= nil and raw.get_expire_time_seconds ~= nil and raw:get_expire_time_seconds() or 0
    if cfg <= 0 then
      UIUtil.set_text(self._txt_time, UIUtil.get_text_by_id("InGameLetter_Title21"))
      return
    end
  end
  local expire_at = vm.expire_at
  if expire_at == 0 then
    UIUtil.set_text(self._txt_time, "")
    return
  end
  local now_second = CsServerTimeModuleUtil.ServerUtcNowTimeStamp()
  local remain = expire_at - now_second
  if remain <= 0 then
    UIUtil.set_text(self._txt_time, UIUtil.get_text_by_id("TimeLimitItem_Time_ExpiredSign"))
  elseif 86400 <= remain then
    UIUtil.set_text_by_id(self._txt_time, "SystemMailExpiryDay", math.ceil(remain / 86400))
  elseif remain < 60 then
    UIUtil.set_text(self._txt_time, UIUtil.get_text_by_id("InGameLetter_Title24"))
  elseif remain < 3600 then
    UIUtil.set_text_by_id(self._txt_time, "InGameLetter_Title23", math.floor(remain / 60))
  else
    UIUtil.set_text_by_id(self._txt_time, "SystemMailExpiryHour", math.ceil(remain / 3600))
  end
end

function M:_refresh_red_point()
  self._red_point:ShowRedPoint(mail_full_module:get_red_point_state(self._vm))
end

return M
