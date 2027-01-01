local M = G.Class("CommonIconConfirmDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CommonUI/Dialog/ConfirmPopup_Icon"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_yes, function()
    self:_close_with_callback(self._yes_callback)
  end)
  self:bind_callback(self._btn_no, function()
    self:_close_with_callback(self._no_callback)
  end)
  self:bind_callback(self._btn_close, function()
    self:_close_with_callback(nil)
  end)
end

function M:on_enable()
  base.on_enable(self)
  self._is_closed = false
  local data = self:get_extra_data() or {}
  self._yes_callback = data.yes_callback
  self._no_callback = data.no_callback
  UIUtil.set_active(self._trans_btn_close, data.show_close_btn == true)
  if data.icon then
    UIUtil.set_active(self._img_npc, true)
    UIUtil.set_image(self._img_npc, data.icon or "", self:get_load_proxy())
  else
    UIUtil.set_active(self._img_npc, false)
  end
  UIUtil.set_text(self._txt_title, string.is_valid(data.title) and data.title or UIUtil.get_text_by_id("Common_Information_Tip"))
  UIUtil.set_text(self._txt_content, data.content or "")
  UIUtil.set_text(self._txt_btn_yes, string.is_valid(data.yes_text) and data.yes_text or UIUtil.get_text_by_id("Common_Action_Confirm_OK"))
  UIUtil.set_text(self._txt_btn_no, string.is_valid(data.no_text) and data.no_text or UIUtil.get_text_by_id("Common_Action_Cancel"))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, function()
    self:_close_with_callback(self._no_callback)
  end)
end

function M:on_before_close()
  base.on_before_close(self)
  if self._is_closed then
    return
  end
  self._is_closed = true
  if self._no_callback then
    self._no_callback()
  end
end

function M:_close_with_callback(callback)
  if self._is_closed then
    return
  end
  self._is_closed = true
  self:close_self()
  if callback then
    callback()
  end
end

return M
