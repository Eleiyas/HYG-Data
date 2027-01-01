local M = G.Class("GeLianMarketLiteBagPanel", "UI/LitePacketView/LiteCommonColumnsBagPanel")
local season_up_util = gelian_market_module.season_up_util
local sell_util = gelian_market_module.sell_util
local time_util = require("UI/GeLianMarket/GeLianMarketTimeUtil")

function M:_build_display_groups()
  local up_indices = {}
  local ordinary_indices = {}
  for i = 1, #self._lst_cur_show_data do
    local item_data = self._lst_cur_show_data[i]
    if not is_null(item_data) and (is_null(item_data.server_data) or is_null(item_data.index)) then
      self:_init_item_extra_data(item_data, i)
    end
    if not is_null(item_data) and 0 < (item_data.guid or 0) then
      if season_up_util.is_seasonal_up(item_data.server_data) then
        up_indices[#up_indices + 1] = i
      else
        ordinary_indices[#ordinary_indices + 1] = i
      end
    end
  end
  local groups = {}
  if 0 < #up_indices then
    groups[#groups + 1] = {
      key = season_up_util.GroupKey.SeasonalUp,
      title = UIUtil.get_text_by_id("Market_Sell_Group_Up"),
      desc = self:_build_group_desc(true),
      flat_indices = up_indices
    }
  end
  if 0 < #ordinary_indices then
    groups[#groups + 1] = {
      key = season_up_util.GroupKey.Ordinary,
      title = UIUtil.get_text_by_id("Market_Sell_Group_Normal"),
      desc = self:_build_group_desc(false),
      flat_indices = ordinary_indices
    }
  end
  return groups
end

function M:_build_group_desc(is_up)
  local start_text, end_text = time_util.get_market_period_texts()
  if is_up then
    return UIUtil.get_text_by_id("Market_Group_Desc_Up", start_text, end_text)
  end
  local discount = sell_util.get_ordinary_discount_basis_points() / 100
  return UIUtil.get_text_by_id("Market_Group_Desc_Normal", start_text, discount)
end

return M
