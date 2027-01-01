local M = G.Class("GeLianMarketSoldGoldTipItem", G.UIBase)
local base = G.UIBase
local PROFIT_THRESHOLD_CFG_ID = 12

function M.get_profit_threshold()
  local cfg = ExcelDataUtil.get_value(typeof(BCropTradingNumCfg), PROFIT_THRESHOLD_CFG_ID)
  if is_null(cfg) then
    return 0
  end
  return cfg.value or 0
end

function M.get_current_sold_gold()
  return CsGeLianMarketModuleUtil.GetSelfSoldGold()
end

function M:render()
  local threshold = self.get_profit_threshold()
  local current_gold = self.get_current_sold_gold()
  local is_show = 0 < threshold
  if not is_show then
    self:set_active(false)
    return
  end
  UIUtil.set_text_by_id(self._txt_tip, "Market_ProfitThreshold_Tip", threshold)
  UIUtil.set_text_by_id(self._txt_count, "Market_ProfitThreshold_Count", current_gold, threshold)
end

return M
