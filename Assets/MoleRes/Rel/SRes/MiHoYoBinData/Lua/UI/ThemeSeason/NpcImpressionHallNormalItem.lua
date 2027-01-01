local BaseItem = require("UI/ThemeSeason/NpcImpressionHallBaseItem")
local M = G.Class("NpcImpressionHallNormalItem", BaseItem)
local base = BaseItem
local exchange_item_cls = "UI/ThemeSeason/NpcImpressionHallExchangeItem"

function M:init()
  base.init(self)
  self._item_panel = nil
end

function M:on_destroy()
  self._item_panel = nil
  base.on_destroy(self)
end

function M:_create_item_panels()
  if is_null(self._trans_item_basic) then
    return
  end
  self._item_panel = self:add_panel(exchange_item_cls, self._trans_item_basic)
  if self._item_panel then
    self._item_panel:set_toggle_click(pack(self, M._on_click))
  end
end

function M:_on_click()
  if self._on_item_click_callback and self._data then
    self._on_item_click_callback(self._data)
  end
end

function M:_refresh_item_icons()
  if self._item_panel and self._data then
    self._item_panel:set_item_data(self._data.item_id, self._data.count)
    self._item_panel:set_get_state(self._data.get_state or 0)
    self._item_panel:set_lock_state(self._data.lock_state_ui or 0)
    self._item_panel:set_red_point(self:_get_item_red_point(self._data))
  end
end

function M:refresh_red_point()
  if self._item_panel and self._data then
    self._item_panel:set_red_point(self:_get_item_red_point(self._data))
  end
end

function M:_get_basic_item()
  return self._data
end

function M:set_first_exchange_item_tutorial_key(active)
  if self._item_panel then
    self._item_panel:set_first_exchange_item_tutorial_key(active == true)
  end
end

function M:sync_selection(selected_config_id)
  if self._item_panel then
    local on = self._data ~= nil and self._data.config_id == selected_config_id
    self._item_panel:set_selected(on)
  end
end

return M
