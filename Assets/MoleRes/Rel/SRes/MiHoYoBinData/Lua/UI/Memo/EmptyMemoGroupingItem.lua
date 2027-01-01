local M = G.Class("EmptyMemoGroupingItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._group_data = nil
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

function M:refresh(data, scroller, node_index)
  local is_hide = is_null(data)
  self:set_active(not is_hide)
  if is_hide then
    return
  end
  self._group_data = data
end

function M:refresh_select_ui(group_id)
  return false
end

function M:is_select(group_id)
  return false
end

function M:get_trans()
  return self.trans
end

return M
