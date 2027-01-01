gelian_market_module = gelian_market_module or {}
gelian_market_module._cname = "gelian_market_module"
gelian_market_module.view_model = require("UI/GeLianMarket/GeLianMarketViewModel")
gelian_market_module.season_up_util = require("UI/GeLianMarket/GeLianMarketSeasonUpUtil")
gelian_market_module.sell_util = require("UI/GeLianMarket/GeLianMarketSellUtil")
gelian_market_module.color_util = require("UI/GeLianMarket/GeLianMarketColorUtil")

function gelian_market_module:init()
  self._growth_days_cache = {}
end

function gelian_market_module:close()
  table.clear(self._growth_days_cache)
end

function gelian_market_module:is_crop_market_blocked()
  return CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseCropMarket)
end

function gelian_market_module:try_block_crop_market_with_tip()
  if not self:is_crop_market_blocked() then
    return false
  end
  CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
  return true
end

function gelian_market_module:try_block_crop_market_sell_with_tip()
  if shop_module:try_block_glenn_shop_with_tip() then
    return true
  end
  return self:try_block_crop_market_with_tip()
end

function gelian_market_module:open_main_page(extra_data)
  if self:try_block_crop_market_with_tip() then
    return false
  end
  UIManagerInstance:open("UI/GeLianMarket/GeLianFoodMarketMainPage", extra_data)
  return true
end

local function calc_growth_days_by_tag(crop_tag)
  local trading_cfg
  local trading_table = ExcelDataUtil.get_table(typeof(BCropTradingCfg)) or {}
  for _, cfg in pairs(trading_table) do
    if not is_null(cfg) and cfg.croptag == crop_tag then
      trading_cfg = cfg
      break
    end
  end
  if is_null(trading_cfg) then
    return 0
  end
  local trading_count = trading_cfg.fruitidlistLength or 0
  local fruit_set = {}
  for i = 0, trading_count - 1 do
    fruit_set[trading_cfg:fruitidlist(i)] = true
  end
  local plant_table = ExcelDataUtil.get_table(typeof(BCropPlantCfg)) or {}
  for _, plant_cfg in pairs(plant_table) do
    if not is_null(plant_cfg) then
      local plant_count = plant_cfg.fruitidlistLength or 0
      for i = 0, plant_count - 1 do
        if fruit_set[plant_cfg:fruitidlist(i)] then
          return plant_cfg.stageseedlingidlistLength or 0
        end
      end
    end
  end
  return 0
end

function gelian_market_module:get_growth_days_by_tag(crop_tag)
  if not string.is_valid(crop_tag) then
    return 0
  end
  if self._growth_days_cache[crop_tag] == nil then
    self._growth_days_cache[crop_tag] = calc_growth_days_by_tag(crop_tag)
  end
  return self._growth_days_cache[crop_tag]
end

return gelian_market_module
