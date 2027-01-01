local M = G.Class("CodexMainPageItem", G.UIBase)
local base = G.UIBase
local state = {locked = 0, unlocked = 1}

function M:init()
  base.init(self)
  self.type = nil
  self._type_ctrl = nil
  self._red_point_type = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_content, pack(self, M._on_btn_content))
end

function M:_on_btn_content()
  if codex_module:is_type_unlocked(self.type) then
    local strategy = codex_module:get_type_view_strategy(self.type)
    UIManagerInstance:open(strategy:get_type_page_class(), {
      type = self.type
    })
  else
    UIUtil.show_tips_by_text_id("Codex_Tips_TypeLocked")
  end
end

function M:refresh(data)
  if not self:_init_data(data) then
    return false
  end
  self:_refresh_item_count()
  self:_refresh_red_point()
  return true
end

function M:_init_data(data)
  if data == nil or data.type == nil then
    return false
  end
  self.type = data.type
  self._type_ctrl = codex_module:get_type_ctrl(data.type)
  return self._type_ctrl ~= nil
end

function M:_refresh_item_count()
  if codex_module:is_type_unlocked(self.type) then
    local item_count = self._type_ctrl:get_item_count()
    local unlocked_item_count = self._type_ctrl:get_unlocked_item_count()
    UIUtil.set_text(self._txt_num, TextMapFormatUtil.FormatInteger(unlocked_item_count))
    UIUtil.set_text(self._txt_num_max, "/" .. TextMapFormatUtil.FormatInteger(item_count))
    if not_null(self._txt_percent) then
      local ratio = 0 < item_count and unlocked_item_count / item_count or 0
      UIUtil.set_text(self._txt_percent, TextMapFormatUtil.FormatPercentFloor(ratio, 0))
    end
    if self._state_control.SetState then
      self._state_control:SetState(state.unlocked)
    else
      local state_control = UIUtil.find_cmpt(self._state_control, nil, typeof(CS.miHoYo.HYG.UI.UIStateChangeGroup))
      if state_control then
        state_control:SetState(state.unlocked)
      end
    end
  else
    if self._state_control.SetState then
      self._state_control:SetState(state.locked)
    else
      local state_control = UIUtil.find_cmpt(self._state_control, nil, typeof(CS.miHoYo.HYG.UI.UIStateChangeGroup))
      if state_control then
        state_control:SetState(state.locked)
      end
    end
    UIUtil.set_text(self._txt_num, "")
    UIUtil.set_text(self._txt_num_max, "")
    if not_null(self._txt_percent) then
      UIUtil.set_text(self._txt_percent, "")
    end
  end
end

function M:_refresh_red_point()
  self._red_point_type = RedPointType.None
  if self._type_ctrl:has_reward_items() then
    self._red_point_type = RedPointType.GiftRP
  elseif self._type_ctrl:has_new_items() then
    self._red_point_type = RedPointType.NewRp
  end
  self._red_point:ShowRedPoint(self._red_point_type)
end

return M
