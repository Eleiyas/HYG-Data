local M = G.Class("MiYouZhuOrderRequestPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._base_req_item_list = {}
  self._extra_req_item_list = {}
  self._is_optional = nil
  self._scroll_pos = 1
  self._scroll_option_pos = 1
end

function M:on_create()
  base.on_create(self)
  self._scroll_rect.enabled = false
  UIUtil.set_active(self._trans_item, false)
end

function M:on_enable()
  base.on_enable(self)
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    self._scroll_rect.enabled = true
  end)
end

function M:on_disable()
  self._is_optional = nil
  self._scroll_pos = 1
  self._scroll_option_pos = 1
  self._scroll_rect.verticalNormalizedPosition = 1
  self._scroll_rect.enabled = false
  base.on_disable(self)
end

function M:refresh(order_data, optional, reset_scroll)
  if not order_data then
    return
  end
  local req_list = npc_house_order_module:get_house_order_req_list(order_data.OrderCfgId)
  if not req_list or #req_list == 0 then
    return
  end
  local furniture_list = dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.sceneEntities)
  local _, condition_satisfaction = npc_house_order_module:check_order_condition_by_runtime_furniture_list(order_data, furniture_list)
  local base_index, extra_index = 0, 0, 0
  for i, req_cfg in ipairs(req_list) do
    local index = i
    local req_item
    local data = {
      order_data = order_data,
      req_cfg = req_cfg,
      satisfied_count = condition_satisfaction[index] and condition_satisfaction[index].satisfied_count or 0,
      color_idx = 1
    }
    if req_cfg.ordertype == 1 and not optional then
      base_index = base_index + 1
      req_item = self._base_req_item_list[base_index]
      if not req_item then
        local go = UIUtil.load_prefab_set_parent(self._trans_item, self._trans_req_parent)
        req_item = self:add_panel("UI/MiYouZhu/MiYouZhuOrderBaseRequestItem", go)
        self._base_req_item_list[base_index] = req_item
      end
    elseif req_cfg.ordertype == 3 and optional then
      extra_index = extra_index + 1
      req_item = self._extra_req_item_list[extra_index]
      if not req_item then
        local go = UIUtil.load_prefab_set_parent(self._trans_item, self._trans_req_parent)
        req_item = self:add_panel("UI/MiYouZhu/MiYouZhuOrderBaseRequestItem", go)
        self._extra_req_item_list[extra_index] = req_item
      end
    end
    if req_item then
      req_item:set_extra_data(data)
      req_item:refresh_view()
      if req_item.refresh_tutorial_key then
        req_item:refresh_tutorial_key(base_index + extra_index)
      end
    end
  end
  for i = 1, base_index do
    self._base_req_item_list[i]:set_last(i == base_index)
  end
  for i = 1, extra_index do
    self._extra_req_item_list[i]:set_last(i == extra_index)
  end
  for index = base_index + 1, #self._base_req_item_list do
    self._base_req_item_list[index]:set_extra_data(nil)
    self._base_req_item_list[index]:refresh_view()
  end
  for index = extra_index + 1, #self._extra_req_item_list do
    self._extra_req_item_list[index]:set_extra_data(nil)
    self._extra_req_item_list[index]:refresh_view()
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._scroll_rect.content)
  if reset_scroll then
    self._scroll_rect.verticalNormalizedPosition = 1
  elseif self._is_optional ~= nil then
    self._scroll_rect.verticalNormalizedPosition = optional and self._scroll_option_pos or self._scroll_pos
  end
  self._scroll_rect:BuildNaviListDeferred()
end

function M:save_scroll_pos(optional)
  if self._is_optional then
    self._scroll_option_pos = self._scroll_rect.verticalNormalizedPosition
  else
    self._scroll_pos = self._scroll_rect.verticalNormalizedPosition
  end
  self._is_optional = optional
end

function M:need_bind_filter()
  return self._extra_data and self._extra_data.need_filter
end

return M
