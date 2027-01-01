local BaseItem = require("UI/ThemeSeason/NpcImpressionHallBaseItem")
local M = G.Class("NpcImpressionHallPremiumItem", BaseItem)
local base = BaseItem
local exchange_item_cls = "UI/ThemeSeason/NpcImpressionHallExchangeItem"

function M:init()
  base.init(self)
  self._final_row = nil
  self._final_data = nil
  self._item_panel_basic = nil
  self._item_panel_premium = nil
  self._item_panel_final = nil
  self._trans_item_premium = nil
  self._trans_item_final = nil
end

function M:on_destroy()
  self._final_row = nil
  self._final_data = nil
  self._item_panel_basic = nil
  self._item_panel_premium = nil
  self._item_panel_final = nil
  base.on_destroy(self)
end

function M:_create_item_panels()
  if not_null(self._trans_item_basic) then
    self._item_panel_basic = self:add_panel(exchange_item_cls, self._trans_item_basic)
    if self._item_panel_basic then
      self._item_panel_basic:set_toggle_click(pack(self, M._on_click_basic))
    end
  end
  if not_null(self._trans_item_premium) then
    self._item_panel_premium = self:add_panel(exchange_item_cls, self._trans_item_premium)
    if self._item_panel_premium then
      self._item_panel_premium:set_toggle_click(pack(self, M._on_click_premium))
    end
  end
  if not_null(self._trans_item_final) then
    self._item_panel_final = self:add_panel(exchange_item_cls, self._trans_item_final)
    if self._item_panel_final then
      self._item_panel_final:set_toggle_click(pack(self, M._on_click_final))
    end
  end
end

function M:_on_click_basic()
  if self._on_item_click_callback and self._data and self._data.basic_item then
    self._on_item_click_callback(self._data.basic_item)
  end
end

function M:_on_click_premium()
  if self._on_item_click_callback and self._data and self._data.premium_item then
    self._on_item_click_callback(self._data.premium_item)
  end
end

function M:_on_click_final()
  if self._on_item_click_callback and self._final_data then
    self._on_item_click_callback(self._final_data)
  end
end

function M:set_first_exchange_item_tutorial_key(active)
  if self._item_panel_basic then
    self._item_panel_basic:set_first_exchange_item_tutorial_key(active == true)
  end
end

function M:refresh(data, index, on_click_callback)
  self._final_row = nil
  self._final_data = nil
  base.refresh(self, data, index, on_click_callback)
  if not_null(self._trans_item_final) then
    UIUtil.set_active(self._trans_item_final, false)
  end
end

function M:refresh_as_final(final_row, on_click_callback)
  self._data = nil
  self._final_row = final_row
  self._final_data = final_row and final_row.premium_item or nil
  self._index = final_row and final_row.level or 0
  self._on_item_click_callback = on_click_callback
  self:_refresh_index()
  self:_refresh_state()
  self:_refresh_progress_state()
  if not_null(self._trans_item_basic) then
    UIUtil.set_active(self._trans_item_basic, false)
  end
  if not_null(self._trans_item_premium) then
    UIUtil.set_active(self._trans_item_premium, false)
  end
  if not_null(self._trans_item_final) then
    UIUtil.set_active(self._trans_item_final, self._final_data ~= nil)
  end
  if self._item_panel_final and self._final_data then
    self._item_panel_final:set_item_data(self._final_data.item_id, self._final_data.count)
    self._item_panel_final:set_get_state(self._final_data.get_state or 0)
    self._item_panel_final:set_lock_state(self._final_data.lock_state_ui or 0)
    self._item_panel_final:set_red_point(self:_get_item_red_point(self._final_data))
  end
  self:refresh_condition_tips()
end

function M:_get_level_state_source()
  return self._data or self._final_row
end

function M:_get_basic_item()
  local row = self._data or self._final_row
  return row and row.basic_item or nil
end

function M:_refresh_item_icons()
  local has_basic = self._data ~= nil and self._data.basic_item ~= nil
  local has_premium = self._data ~= nil and self._data.premium_item ~= nil
  if not_null(self._trans_item_basic) then
    UIUtil.set_active(self._trans_item_basic, has_basic)
  end
  if not_null(self._trans_item_premium) then
    UIUtil.set_active(self._trans_item_premium, has_premium)
  end
  if self._item_panel_basic and has_basic then
    local basic = self._data.basic_item
    self._item_panel_basic:set_item_data(basic.item_id, basic.count)
    self._item_panel_basic:set_get_state(basic.get_state or 0)
    self._item_panel_basic:set_lock_state(basic.lock_state_ui or 0)
    self._item_panel_basic:set_red_point(self:_get_item_red_point(basic))
  end
  if self._item_panel_premium and has_premium then
    local premium = self._data.premium_item
    self._item_panel_premium:set_item_data(premium.item_id, premium.count)
    self._item_panel_premium:set_get_state(premium.get_state or 0)
    self._item_panel_premium:set_lock_state(premium.lock_state_ui or 0)
    self._item_panel_premium:set_red_point(self:_get_item_red_point(premium))
  end
end

function M:refresh_red_point()
  if self._final_data then
    if self._item_panel_final then
      self._item_panel_final:set_red_point(self:_get_item_red_point(self._final_data))
    end
    return
  end
  if self._item_panel_basic and self._data and self._data.basic_item then
    self._item_panel_basic:set_red_point(self:_get_item_red_point(self._data.basic_item))
  end
  if self._item_panel_premium and self._data and self._data.premium_item then
    self._item_panel_premium:set_red_point(self:_get_item_red_point(self._data.premium_item))
  end
end

function M:sync_selection(selected_config_id)
  if self._item_panel_basic then
    local b = self._data and self._data.basic_item
    self._item_panel_basic:set_selected(b ~= nil and b.config_id == selected_config_id)
  end
  if self._item_panel_premium then
    local p = self._data and self._data.premium_item
    self._item_panel_premium:set_selected(p ~= nil and p.config_id == selected_config_id)
  end
  if self._item_panel_final then
    self._item_panel_final:set_selected(self._final_data ~= nil and self._final_data.config_id == selected_config_id)
  end
end

return M
