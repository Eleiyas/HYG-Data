local M = G.Class("SellBagPanel", "UI/PacketView/CommonBagPanel")
local base = G.CommonBagPanel
local BP_ERROR_TYPE = "gelian_sell_blank"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/CommonBagPanel"
  self._bp_need_report = false
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self._bp_need_report = true
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:_refresh_item(trans, index, i)
  local new_index = index * self._row_item_num + i
  local item_data = {}
  if self._lst_cur_show_data ~= nil then
    item_data = self._lst_cur_show_data[new_index] or {}
  end
  if is_null(item_data.server_data) or is_null(item_data.index) then
    self:_init_item_extra_data(item_data, new_index)
  end
  local server_data = item_data and item_data.server_data
  if not_null(server_data) then
    local is_important = server_data.isProtectedItem or CsPacketModuleUtil.IsImportantSellItem(server_data.ConfigId)
    server_data.isProtectedItem = is_important
    server_data.isShowProtectedTag = is_important
  end
  base._refresh_item(self, trans, index, i)
end

function M:refresh_bag()
  base.refresh_bag(self)
  local is_empty = #(self._lst_cur_show_data or {}) <= 0
  if self._bp_need_report or is_empty then
    self._bp_need_report = false
    self:_report_blank_probe(is_empty and "refresh_empty" or "refresh")
  end
end

function M:_report_blank_probe(stage)
  pcall(function()
    local show_data = self._lst_cur_show_data or {}
    local guids = {}
    for i, data in ipairs(show_data) do
      if 100 < i then
        guids[#guids + 1] = "..."
        break
      end
      guids[#guids + 1] = tostring(data and data.guid or 0)
    end
    local cell_num = 0
    for _ in pairs(self._tbl_items or {}) do
      cell_num = cell_num + 1
    end
    local slot_num = 0
    for _ in pairs(self._tbl_item_id or {}) do
      slot_num = slot_num + 1
    end
    local tab_num = 0
    for _ in pairs(self._tbl_all_show_data or {}) do
      tab_num = tab_num + 1
    end
    local cur_height = 0
    if not_null(self._grid_scroller) then
      cur_height = self._grid_scroller.transform:GetHeight() or 0
    end
    local info = table.concat({
      "stage=" .. tostring(stage),
      "show=" .. #show_data,
      "cells=" .. cell_num,
      "slots=" .. slot_num,
      "tabs=" .. tab_num,
      "tog=" .. tostring(self.cur_tog_type),
      "col=" .. tostring(self._col_item_num),
      "row=" .. tostring(self._row_item_num),
      "h_init=" .. tostring(self._bag_scroll_view_height),
      "h_now=" .. tostring(cur_height),
      "max=" .. tostring(self._packet_max_num),
      "data=" .. table.concat(guids, ",")
    }, "|")
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {error_type = BP_ERROR_TYPE, error_info = info})
  end)
end

return M
