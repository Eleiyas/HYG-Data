local M = G.Class("MiYouZhuOrderTotalList", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self._base_trans_root = self._list_binder:AddItem(0)
  self._base_request = self:add_panel("UI/MiYouZhu/MiYouZhuOrderRequestList", self._base_trans_root)
  self._extra_trans_root = self._list_binder:AddItem(0)
  self._extra_request = self:add_panel("UI/MiYouZhu/MiYouZhuOrderRequestList", self._extra_trans_root)
  self._scroll_rect = UIUtil.find_scroll_rect(self.trans)
end

function M:refresh(order_data, color_idx)
  if not order_data then
    return
  end
  local req_list = npc_house_order_module:get_house_order_req_list(order_data.OrderCfgId)
  if not req_list or #req_list == 0 then
    return
  end
  local _, condition_satisfaction = npc_house_order_module:check_order_condition_by_runtime_furniture_list(order_data)
  local base_list, extra_list = {}, {}
  for i, req_cfg in ipairs(req_list) do
    local data = {
      order_data = order_data,
      req_cfg = req_cfg,
      satisfied_count = condition_satisfaction[i] and condition_satisfaction[i].satisfied_count or 0,
      color_idx = color_idx
    }
    if req_cfg.ordertype == 1 then
      table.insert(base_list, data)
    elseif req_cfg.ordertype == 3 then
      table.insert(extra_list, data)
    end
  end
  self._base_request:refresh(base_list, 0)
  self._extra_request:refresh(extra_list, 1)
  self._scroll_rect.verticalNormalizedPosition = 1
end

return M
