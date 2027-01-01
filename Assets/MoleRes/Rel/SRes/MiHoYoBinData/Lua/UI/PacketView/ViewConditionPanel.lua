local M = G.Class("ViewConditionPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  self.config.prefab_path = "UI/PacketView/ViewConditionPanel"
  base.init(self)
  self._nodes = nil
  self._tbl_node_items = nil
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:refresh(nodes)
  self._nodes = nodes
  if not is_null(self._nodes) and #self._nodes > 0 then
    self:change_state(EUIState.Show)
  else
    self:change_state(EUIState.Hide)
  end
  if is_null(self._nodes) or #self._nodes <= 0 then
    return
  end
  self:refresh_ui()
end

function M:refresh_ui()
  if self._tbl_node_items == nil then
    self._tbl_node_items = {}
  end
  local max_num = math.max(#self._tbl_node_items, #self._nodes)
  for i = 1, max_num do
    local cls = self._tbl_node_items[i]
    if cls == nil then
      cls = self:_init_option_item()
      self._tbl_node_items[i] = cls
    end
    self:_refresh_condition_item(cls, self._nodes[i])
  end
end

function M:_init_option_item()
  local trans = UIUtil.load_prefab_set_parent(self._obj_condition, self._rect_condition_parent).transform
  local cls = {
    trans = trans,
    txt_des = UIUtil.find_text(trans, "txt_des"),
    ui_state_group = UIUtil.find_cmpt(trans, "ui_state_group_condition", typeof(UIStateChangeGroup))
  }
  return cls
end

function M:_refresh_condition_item(cls, condition)
  UIUtil.set_active(cls.trans, condition ~= nil)
  if condition ~= nil then
    local cur_num = condition.triggerCount
    local max_num = condition.targetCount
    if cur_num < max_num then
      cls.ui_state_group:SetState(1)
    else
      cls.ui_state_group:SetState(0)
    end
    local txt_color_a = 1
    local des_str = " <color=#ffdb78ff>%s</color>/%s"
    if cur_num >= max_num then
      txt_color_a = 0.7058823529411765
      des_str = " %s/%s"
    end
    cls.txt_des:SetColorA(txt_color_a)
    local des = ""
    if not is_null(condition.node.conditionDes_l10n) then
      des = condition.node.conditionDes_l10n:ToString() or ""
    end
    UIUtil.set_text(cls.txt_des, des .. string.format(des_str, cur_num, max_num))
  end
end

return M
