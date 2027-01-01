local M = G.Class("MemoTopNodeItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._height = 0
  self._node_data = nil
  self._group_type = memo_module.grouping_type.none
  self._is_select = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._height = self.rect_trans.rect.height
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_select, pack(self, M.on_btn_select_click))
end

function M:on_btn_select_click()
  if self._is_select then
    return
  end
  if self._node_data.source_type == tracking_module.data_source_type.task and task_module:get_task_red_point_state(self._node_data.source_id) then
    task_module:set_task_red_point_state(self._node_data.source_id)
  end
  memo_module:set_tab_select_info(self._node_data.tab_type, self._node_data.category_id, self._node_data.group_id, self._node_data.index)
  self:_refresh_new()
  lua_event_module:send_event(lua_event_module.event_type.memo_page_node_item_click, self, self._node_data)
end

function M:refresh(node_data)
  self._is_select = false
  self._node_data = node_data
  local is_hide = is_null(node_data)
  self:set_active(not is_hide)
  if is_hide then
    return
  end
  self._group_type = node_data.group_type
  self:_refresh_ui()
  self:refresh_select()
end

function M:refresh_select()
  self._is_select = memo_module:check_node_is_select(self._node_data.tab_type, self._node_data.category_id, self._node_data.group_id, self._node_data.index)
  self._btn_select:SetSelect(self._is_select)
end

function M:_refresh_ui()
  UIUtil.set_text(self._txt_title, self._node_data.title)
  UIUtil.set_text(self._txt_condition_des, "")
  self:_refresh_new()
  if is_null(self._node_data.tracking_tree) then
    return
  end
  if #self._node_data.tracking_tree.node_infos <= 0 then
    return
  end
  local info = self._node_data.tracking_tree.node_infos[1]
  if is_null(info.node) then
    return
  end
  local plan_str = ""
  local des = ""
  if not is_null(info.node.conditionDes_l10n) then
    des = info.node.conditionDes_l10n:ToString()
  end
  if info.node.isShowPlan then
    plan_str = info.node.planStr_l10n:ToString()
    if not string.is_valid(plan_str) then
      plan_str = "(%s/%s)"
    end
    plan_str = string.format(plan_str, info.triggerCount, info.targetCount)
  end
  if not string.is_valid(des) then
    des = ""
  end
  UIUtil.set_text(self._txt_condition_des, des .. plan_str)
end

function M:_refresh_new()
  local is_new = false
  if self._node_data.source_type == tracking_module.data_source_type.task then
    is_new = task_module:get_task_red_point_state(self._node_data.source_id)
  end
  if is_new then
    self._red_point_new:ShowRedPoint(RedPointType.NewRp)
  else
    self._red_point_new:ShowRedPoint(RedPointType.None)
  end
end

function M:get_pos()
  return self.trans:GetPosition()
end

function M:get_height()
  return self._height
end

return M
