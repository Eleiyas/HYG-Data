local base = require("UI/Gacha/GachaDrawShowPage")
local M = G.Class("GachaDrawShowT0Page", base)
local item_in_interval = 0.06

function M:init()
  base.init(self)
  self.config.prefab_path = GachaConst.panel_path.draw_show_t0
  self.config.type = EUIType.Page
  self._show_items = nil
  self._show_tween = nil
  self._is_enabled = false
end

function M:on_create()
  base.on_create(self)
  if not_null(self._btn_draw) then
    self:bind_callback(self._btn_draw, pack(self, M._on_click_draw))
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.CoinExchangeResult, pack(self, M.on_coin_exchange_result))
  self:add_lua_listener(lua_event_module.event_type.on_coin_exchange_not_enough_confirm, pack(self, M.on_coin_exchange_not_enough_confirm))
end

function M:on_enable()
  base.on_enable(self)
  self._is_enabled = true
  self:_start_item_show()
end

function M:on_disable()
  self._is_enabled = false
  self:_stop_item_show()
  base.on_disable(self)
end

function M:on_destroy()
  self:_stop_item_show()
  self._show_items = nil
  base.on_destroy(self)
end

function M:_refresh_extend()
  base._refresh_extend(self)
  self:_refresh_draw_ticket_price()
end

function M:_refresh_draw_ticket_price()
  if self._activity_cfg == nil then
    return
  end
  gacha_module:refresh_draw_ticket_price(self._activity_cfg, self._is_ten and GachaConst.draw_count.ten or GachaConst.draw_count.once, self._txt_draw_num, self._icon_draw_coin, self:get_load_proxy())
  UIUtil.set_text_by_id(self._txt_draw, self._is_ten and "GachaDetails_txt_draw_ten" or "GachaDetails_txt_draw_once")
end

function M:_on_click_draw()
  if self._activity_cfg == nil then
    return
  end
  gacha_module:do_draw(self._activity_cfg, self._is_ten, true)
end

function M:on_coin_exchange_result(rsp)
  if rsp == nil then
    return
  end
  self:_refresh_extend()
end

function M:on_coin_exchange_not_enough_confirm()
  self:_close_handler()
end

function M:refresh_item_active(cls)
  cls:set_active(false)
end

function M:on_items_refreshed(items)
  self:_stop_item_show()
  self._show_items = nil
  local count = items ~= nil and #items or 0
  if count <= 0 then
    return
  end
  local show_items = {}
  for i = 1, count do
    show_items[i] = items[i]
  end
  self._show_items = show_items
  self:_start_item_show()
end

function M:_start_item_show()
  if not (self._show_items ~= nil and self._show_tween == nil and self.is_active) or not self._is_enabled then
    return
  end
  local count = #self._show_items
  self:_play_item_in(1, count == 1)
  if count <= 1 then
    return
  end
  local tween = DOTween.Sequence()
  for i = 2, count do
    tween:AppendInterval(item_in_interval)
    tween:AppendCallback(function()
      self:_play_item_in(i, i == count)
    end)
  end
  self._show_tween = tween
end

function M:_stop_item_show()
  if self._show_tween == nil then
    return
  end
  self._show_tween:Kill()
  self._show_tween = nil
end

function M:_play_item_in(index, is_last)
  local items = self._show_items
  local item = items and items[index]
  local is_started = false
  if item ~= nil and not_null(item.game_obj) then
    item:set_active(true)
    local on_complete
    if is_last then
      function on_complete()
        self:_on_items_in_finished()
      end
    end
    is_started = item:play_in_anim(on_complete)
  end
  if is_last and not is_started then
    self:_on_items_in_finished()
  end
end

function M:_on_items_in_finished()
  local items = self._show_items
  self._show_items = nil
  self:_stop_item_show()
  if items == nil then
    return
  end
  for _, item in ipairs(items) do
    if not_null(item.game_obj) then
      item:play_repeat_anim()
    end
  end
end

function M:_close_handler()
  if self.holder ~= nil then
    self.holder:close_self()
  else
    base._close_handler(self)
  end
end

return M
