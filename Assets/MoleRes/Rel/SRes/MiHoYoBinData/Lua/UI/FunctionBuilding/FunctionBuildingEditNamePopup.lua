local M = G.Class("FunctionBuildingEditNamePopup", G.UIWindow)
local base = G.UIWindow
local max_name_length = 12

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/FunctionBuilding/FunctionBuilding_Manage/EditName_Popup"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self._inputfield_name.maxCharacters = max_name_length
  self._pure_digit_listener = UIUtil.bind_pure_digit_limit(self._inputfield_name)
  UIUtil.set_active(self._txt_wordcount, false)
  self:bind_callbacks()
end

function M:bind_callbacks()
  self:bind_callback(self._btn_cancel, pack(self, M.close_self))
  self:bind_callback(self._btn_confirm, pack(self, M.on_confirm_clicked))
end

function M:on_confirm_clicked()
  local name = self._inputfield_name.text
  if not UIUtil.check_name_rule(name, max_name_length) then
    return
  end
  self:apply_name_change(name)
  self:close_self()
end

function M:apply_name_change(name)
  CsConstructionSiteManagerUtil.SendRenameFunctionAreaReq(self:get_extra_data().site_id, name)
end

function M:on_destroy()
  UIUtil.unbind_pure_digit_limit(self._inputfield_name, self._pure_digit_listener)
  self._pure_digit_listener = nil
  base.on_destroy(self)
end

return M
