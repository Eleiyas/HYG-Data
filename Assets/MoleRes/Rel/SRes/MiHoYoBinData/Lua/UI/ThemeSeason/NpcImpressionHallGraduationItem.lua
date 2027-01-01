local exchange_item_cls = "UI/ThemeSeason/NpcImpressionHallExchangeItem"
local M = G.Class("NpcImpressionHallGraduationItem", G.UIPanel)
local base = G.UIPanel
local EXCHANGE_STATE = theme_season_module.GRADUATE_EXCHANGE_STATE
local UNLOCK_STATE = {
  NOT_REACHED = 0,
  REACHED = 1,
  EXCHANGED = 2
}
local ITEM_GET_STATE_OBTAINED = 2
local ITEM_GET_STATE_NONE = 0
local COST_COLOR_LACK = "CommonPriceRed_Dark"
local CONDITION_TEXT_ID = "ThemeSeason_UI_GraduateStoryProgress"

function M:init()
  base.init(self)
  self._data = nil
  self._index = 0
  self._item_panel = nil
  self._on_select_callback = nil
  self._on_exchange_callback = nil
  self._coin_state_color = nil
  self._ui_state_unlock = nil
  self._txt_title = nil
  self._trans_item = nil
  self._txt_item_name = nil
  self._btn_exchange = nil
  self._img_coin_icon = nil
  self._txt_coin_num = nil
  self._btn = nil
end

function M:on_create()
  base.on_create(self)
  if not_null(self._trans_item) then
    self._item_panel = self:add_panel(exchange_item_cls, self._trans_item)
    if self._item_panel then
      self._item_panel:set_toggle_click(pack(self, M._on_select))
    end
  end
  if not_null(self._btn) then
    self:bind_callback(self._btn, pack(self, M._on_select))
  end
  if not_null(self._btn_exchange) then
    self:bind_callback(self._btn_exchange, pack(self, M._on_exchange_click))
  end
end

function M:on_destroy()
  self._data = nil
  self._item_panel = nil
  self._on_select_callback = nil
  self._on_exchange_callback = nil
  self._coin_state_color = nil
  base.on_destroy(self)
end

function M:refresh(data, index, on_select, on_exchange)
  self._data = data
  self._index = index
  self._on_select_callback = on_select
  self._on_exchange_callback = on_exchange
  self:_refresh_state()
  self:_refresh_item()
  self:_refresh_condition()
  self:refresh_cost()
end

function M:set_selected(is_selected)
  if self._item_panel then
    self._item_panel:set_selected(is_selected)
  end
end

function M:get_data()
  return self._data
end

function M:_on_select()
  if self._on_select_callback and self._data then
    self._on_select_callback(self._data)
  end
end

function M:_on_exchange_click()
  if self._on_exchange_callback and self._data then
    self._on_exchange_callback(self._data)
  end
end

function M:_refresh_state()
  if is_null(self._ui_state_unlock) then
    return
  end
  local state = self._data and self._data.exchange_state or EXCHANGE_STATE.LOCKED
  local visual = UNLOCK_STATE.REACHED
  if state == EXCHANGE_STATE.LOCKED then
    visual = UNLOCK_STATE.NOT_REACHED
  elseif state == EXCHANGE_STATE.EXCHANGED then
    visual = UNLOCK_STATE.EXCHANGED
  end
  self._ui_state_unlock:SetState(visual)
  if not_null(self._txt_coin_num) then
    self._coin_state_color = self._txt_coin_num.color
  end
end

function M:_refresh_item()
  local data = self._data
  if not data then
    return
  end
  local state = data.exchange_state or EXCHANGE_STATE.LOCKED
  if self._item_panel then
    self._item_panel:set_item_data(data.item_id, data.count)
    self._item_panel:set_get_state(state == EXCHANGE_STATE.EXCHANGED and ITEM_GET_STATE_OBTAINED or ITEM_GET_STATE_NONE)
    self._item_panel:set_lock_state(state == EXCHANGE_STATE.LOCKED and 0 or 1)
    self._item_panel:set_red_point(RedPointType.None)
  end
  if not_null(self._txt_item_name) then
    local cfg = item_module:get_cfg_by_id(data.item_id or 0)
    UIUtil.set_text(self._txt_item_name, cfg and cfg.name or "")
  end
end

function M:_refresh_condition()
  if is_null(self._txt_title) then
    return
  end
  local data = self._data
  local required = data and data.required_story_count or 0
  local finished = data and data.finished_story_count or 0
  if required <= 0 then
    UIUtil.set_active(self._txt_title, false)
    return
  end
  UIUtil.set_active(self._txt_title, true)
  UIUtil.set_text_by_id(self._txt_title, CONDITION_TEXT_ID, math.min(finished, required), required)
end

function M:refresh_cost()
  local data = self._data
  if not data then
    return
  end
  local cost_id = data.cost_item_id or 0
  local cost_count = data.cost_item_count or 0
  if not_null(self._img_coin_icon) and 0 < cost_id then
    item_module:set_item_icon(self._img_coin_icon, cost_id, nil, nil, self:get_load_proxy())
  end
  if not_null(self._txt_coin_num) then
    local owned = 0 < cost_id and back_bag_module:get_coin_or_item_num(cost_id) or 0
    UIUtil.set_text(self._txt_coin_num, TextMapFormatUtil.FormatInteger(cost_count))
    if cost_count > owned then
      UIUtil.set_text_color(self._txt_coin_num, COST_COLOR_LACK)
    elseif self._coin_state_color then
      self._txt_coin_num.color = self._coin_state_color
    end
  end
end

return M
