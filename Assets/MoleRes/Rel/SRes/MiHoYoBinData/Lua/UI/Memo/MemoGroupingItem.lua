local M = G.Class("MemoGroupingItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._group_data = nil
  self._scroller = nil
  self._node_index = -1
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
  self:bind_callback(self._btn_select, pack(self, M._on_btn_select_click))
end

function M:_on_btn_select_click()
  if self._group_data.group_type == memo_module.grouping_type.npc_favor then
    return
  end
  self._group_data.is_open = not self._group_data.is_open
  self:_refresh_arrow_state()
  if is_null(self._scroller) or self._node_index < 0 then
    return
  end
  if self._group_data.is_open then
    self._scroller:ExpandNode(self._node_index)
  else
    self._scroller:CollapseNode(self._node_index)
  end
end

function M:refresh(data, scroller, node_index)
  local is_hide = is_null(data)
  self:set_active(not is_hide)
  if is_hide then
    return
  end
  self._group_data = data
  self._scroller = scroller
  self._node_index = node_index or -1
  UIUtil.set_image(self._img_icon, data.icon, self:get_load_proxy())
  UIUtil.set_text(self._txt_title, data.group_title)
  self:_refresh_arrow_state()
end

function M:refresh_select_ui(group_id)
  if is_null(self._group_data) then
    return false
  end
  self._btn_select:SetSelect(self._group_data.group_id == group_id)
  return self._group_data.group_id == group_id
end

function M:is_select(group_id)
  if is_null(self._group_data) then
    return false
  end
  return self._group_data.group_id == group_id
end

function M:get_pos()
  return self.trans:GetPosition()
end

function M:_refresh_arrow_state()
  local arrow_state = 0
  if self._group_data.group_type == memo_module.grouping_type.npc_favor then
    arrow_state = 2
  elseif not self._group_data.is_open then
    arrow_state = 1
  end
  self._ui_state_group_arrow:SetState(arrow_state)
end

return M
