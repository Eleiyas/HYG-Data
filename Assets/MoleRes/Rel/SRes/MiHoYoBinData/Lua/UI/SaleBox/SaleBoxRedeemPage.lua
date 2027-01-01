local M = G.Class("SaleBoxRedeemPage", G.UIWindow)
local base = G.UIWindow
local redeem_sale_box_item_cls = "UI/SaleBox/SaleBoxRedeemItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/SaleBox/SaleBoxRedeemScreen"
  self.config.type = EUIType.Page
  self._sale_box_num_list = nil
  self._sale_box_item = {}
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self:_add_ui_listener()
  UIUtil.set_active(self._trans_salebox_redeem_item, false)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  CsStallModuleUtil.StallRedeemedStatus(function(ok)
    self:refresh()
  end)
end

function M:on_disable()
  base.on_disable(self)
  EventCenter.Broadcast(EventID.Performance.OnStallExchangePageEnd, 0)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:on_before_close()
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
end

function M:_on_btn_info()
end

function M:refresh()
  local sale_box_unlock_cfg = ExcelDataUtil.get_table(typeof(BSaleBoxUnlockCfg))
  local points_list = {}
  local count = table.count(sale_box_unlock_cfg)
  for index, unlock_cfg in ipairs(sale_box_unlock_cfg) do
    table.insert(points_list, index, unlock_cfg.salenum)
    local item = self:get_item(index)
    item.trans:SetLocalPosition(self:get_local_position(index, count), 0, 0)
    local sale_box_cfg = ExcelDataUtil.get_value(typeof(BSaleBoxCfg), unlock_cfg.itemid)
    item:refresh(unlock_cfg, sale_box_cfg)
  end
  self._sale_box_num_list = points_list
  self:refresh_cur_progress()
end

function M:get_item(index)
  local item = self._sale_box_item[index]
  if item == nil then
    local obj = UIUtil.load_prefab_set_parent(self._trans_salebox_redeem_item, self._trans_root)
    item = self:add_panel(redeem_sale_box_item_cls, obj)
    self._sale_box_item[index] = item
  end
  return item
end

function M:get_progress(value, points)
  local count = #points
  if count < 2 then
    return 0
  end
  if value <= points[1] then
    return 0
  end
  if value >= points[count] then
    return 1
  end
  for i = 2, count do
    if value <= points[i] then
      local segmentProgress = (i - 2) / (count - 1)
      local segmentSize = 1 / (count - 1)
      local ratio = (value - points[i - 1]) / (points[i] - points[i - 1])
      return segmentProgress + ratio * segmentSize
    end
  end
  return 1
end

function M:get_sale_box_cfg(size)
  local all_sale_box = ExcelDataUtil.get_table(typeof(BSaleBoxCfg))
  for _, sale_box in pairs(all_sale_box) do
    if sale_box.size == size then
      return sale_box
    end
  end
end

function M:get_local_position(index, total)
  local sizeX = self._trans_slider_nub.transform.sizeDelta.x
  local percent = sizeX / (total - 1)
  return percent * (index - 1)
end

function M:refresh_cur_progress()
  local cur_sold_count = CsCounterModuleUtil.GetCounterValue(CounterID.StallSold)
  self._slider_nub.value = self:get_progress(cur_sold_count, self._sale_box_num_list)
  UIUtil.set_text(self._slider_nub, cur_sold_count)
end

function M:_on_btn_close()
  self:close_self()
end

return M
