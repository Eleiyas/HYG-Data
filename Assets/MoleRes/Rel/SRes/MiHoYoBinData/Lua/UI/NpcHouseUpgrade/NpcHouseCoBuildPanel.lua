local M = G.Class("NpcHouseCoBuildPanel", G.UIPanel)
local base = G.UIPanel

function M:set_data(npc_house_upgrade_data, build_data, cost_item)
  self._npc_house_upgrade_data = npc_house_upgrade_data
  self._co_build_data = build_data
  self._cost_item = cost_item
  self:_refresh_view()
end

function M:_refresh_view()
  local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), self._cost_item.ConfigId)
  if not is_null(item_cfg) then
    UIUtil.set_image(self._img_icon, item_cfg.icon, self:get_load_proxy())
  end
  local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), self._cost_item.ConfigId)
  local id_cfg = item_cfg.idCfg
  local npc_name = self._npc_house_upgrade_data.NpcCfg.name
  local num = self._cost_item.Count
  local name = id_cfg.name
  local co_build_text_cfg = ExcelDataUtil.get_value(typeof(BNpcHouseCoBuildTextCfg), self._co_build_data.TextId)
  if not is_null(co_build_text_cfg) then
    local str = UIUtil.handle_text(co_build_text_cfg.text, tostring(npc_name), tostring(num), name)
    UIUtil.set_text(self._txt_info, str)
  end
  UIUtil.set_text(self._txt_num, tostring(num))
  local donate_time = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(self._co_build_data.DonateTime):ToLocalTime())
  UIUtil.set_text(self._txt_date, donate_time)
  UIUtil.set_active(self._trans_costed, self._co_build_data.IsCosted)
end

return M
