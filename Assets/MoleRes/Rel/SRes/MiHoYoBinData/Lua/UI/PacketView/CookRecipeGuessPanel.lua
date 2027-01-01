local M = G.Class("CookRecipeGuessPanel", "UI/PacketView/CookGuessPanelBase")
local base = G.CookGuessPanelBase

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/CookRecipeGuessPanel"
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:_refresh_ui()
  base._refresh_ui(self)
  self:_refresh_question_ui()
  if is_null(self._recipe_data) then
    UIUtil.set_active(self._toolbubble, false)
    return
  end
  self:_refresh_cookware_ui()
  self:_play_anim()
end

function M:_refresh_question_ui()
  if is_null(self._obj_question) then
    return
  end
  local extra_data = self:get_extra_data() or {}
  UIUtil.set_active(self._obj_question, extra_data.is_guess_fail == true)
end

function M:_refresh_cookware_ui()
  UIUtil.set_active(self._toolbubble, self._is_show_cookware and not_null(self._change_info))
  if not self._is_show_cookware or is_null(self._change_info) or is_null(self._recipe_data) then
    return
  end
  item_module:set_item_name(self._txt_name, self._change_info.cookwareId)
  item_module:set_item_icon(self._img_tool_icon, self._change_info.cookwareId, nil, nil, self:get_load_proxy())
  if self._change_info.isCookwareDiscoveredChange then
    self._state_group_toolbubble:SetState(1)
    CsCoroutineManagerUtil.Invoke(0.5, function()
      if is_null(self._recipe_data) then
        return
      end
      if self._recipe_data.IsCookwareDiscovered then
        self._state_group_toolbubble:SetState(0)
      else
        self._state_group_toolbubble:SetState(1)
      end
    end)
  elseif self._recipe_data.IsCookwareDiscovered then
    self._state_group_toolbubble:SetState(0)
  else
    self._state_group_toolbubble:SetState(1)
  end
end

function M:_play_anim()
  for _, cls in ipairs(self._all_items) do
    cls:play_anim("anim_cookrecipeguesspanel_wrong_in")
  end
  self._anim_tips:Play("anim_cookrecipeguesspanel_wrong_in")
end

return M
