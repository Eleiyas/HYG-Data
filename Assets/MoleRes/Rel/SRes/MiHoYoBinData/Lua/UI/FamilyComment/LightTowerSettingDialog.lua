local M = G.Class("LightTowerSettingDialog", G.UIWindow)
local base = G.UIWindow
local VISIBILITIES = {
  MessageBoardLighthouseVisibility.Public,
  MessageBoardLighthouseVisibility.Private
}

local function get_visibility_index(visibility)
  for index, value in ipairs(VISIBILITIES) do
    if value == visibility then
      return index - 1
    end
  end
  return 0
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/FamilyComment/LightTowerSettingDialog"
  self.config.type = EUIType.Dialog
  self._is_requesting = false
end

function M:on_enable()
  base.on_enable(self)
  self._is_requesting = false
  self:_init_permission_options()
  self:_refresh_permission()
end

function M:_init_permission_options()
  self._dropdown_permission:ClearOptions()
  for _, visibility in ipairs(VISIBILITIES) do
    local option = Dropdown.OptionData()
    option.text = UIUtil.get_text_by_id(family_comment_module:get_lighthouse_visibility_text_id(visibility))
    self._dropdown_permission.options:Add(option)
  end
  self._dropdown_permission:RefreshShownValue()
end

function M:_refresh_permission()
  local visibility = family_comment_module:get_lighthouse_visibility()
  self._dropdown_permission:SetValueWithoutNotify(get_visibility_index(visibility))
  self._dropdown_permission:RefreshShownValue()
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, pack(self, M._on_back_action))
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._dropdown_permission, pack(self, M._on_permission_changed))
end

function M:_on_back_action()
  self:close_self()
end

function M:_on_btn_close_click()
  self:close_self()
end

function M:_on_permission_changed(index)
  local visibility = VISIBILITIES[index + 1]
  if self._is_requesting or visibility == family_comment_module:get_lighthouse_visibility() then
    if self._is_requesting then
      self:_refresh_permission()
    end
    return
  end
  self._pending_visibility = visibility
  family_comment_module:open_confirm_dialog({
    content_text_id = family_comment_module:get_lighthouse_visibility_confirm_text_id(visibility),
    show_tomorrow = family_comment_module:is_lighthouse_visibility_switch(visibility),
    on_confirm = pack(self, M._on_permission_confirm),
    on_cancel = pack(self, M._on_permission_cancel)
  })
end

function M:_on_permission_confirm()
  if self._is_requesting then
    return
  end
  self._is_requesting = true
  family_comment_module:set_lighthouse_visibility(self._pending_visibility, function(success)
    if is_null(self) then
      return
    end
    self._is_requesting = false
    if success then
      self:close_self()
    else
      self:_refresh_permission()
    end
  end)
end

function M:_on_permission_cancel()
  self:_refresh_permission()
end

return M
