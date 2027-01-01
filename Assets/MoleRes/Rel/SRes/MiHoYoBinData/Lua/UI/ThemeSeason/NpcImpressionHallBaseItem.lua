local M = G.Class("NpcImpressionHallBaseItem", G.UIPanel)
local base = G.UIPanel
local LEVEL_STATE = theme_season_module.LEVEL_STATE
local FRAME_STATE = {
  CURRENT = 0,
  OBTAINED = 1,
  LOCKED = 2
}
local LEVEL_STATE_TO_FRAME = {
  [LEVEL_STATE.CURRENT] = FRAME_STATE.CURRENT,
  [LEVEL_STATE.OBTAINED] = FRAME_STATE.OBTAINED,
  [LEVEL_STATE.LOCKED] = FRAME_STATE.LOCKED
}
local PROGRESS_STATE = {
  CURRENT = 0,
  OBTAINED = 1,
  NOT_OBTAINED = 2
}
local CONDITION_TIPS_STATE = {UNLOCKABLE = 0, LOCKED = 1}
local ROW_POSITION = {
  FIRST = 0,
  MIDDLE = 1,
  LAST = 2
}

function M:init()
  base.init(self)
  self._data = nil
  self._index = 0
  self._on_item_click_callback = nil
  self._red_point_ignore_track = false
  self._condition_icon_cost_id = nil
  self._ui_state_group = nil
  self._txt_index = nil
  self._trans_item_basic = nil
  self._btn = nil
  self._animation = nil
  self._ui_state_progress = nil
  self._ui_state_end = nil
  self._trans_condition_tips = nil
  self._ui_state_tips = nil
  self._img_condition_coin = nil
  self._txt_condition_num = nil
end

function M:on_create()
  base.on_create(self)
  self:_create_item_panels()
end

function M:on_destroy()
  self._data = nil
  self._on_item_click_callback = nil
  base.on_destroy(self)
end

function M:_create_item_panels()
end

function M:_refresh_item_icons()
end

function M:_get_basic_item()
  return nil
end

function M:sync_selection(selected_config_id)
end

function M:set_red_point_ignore_track(ignore)
  self._red_point_ignore_track = ignore and true or false
end

function M:_get_item_red_point(item)
  return theme_season_module:get_exchange_item_red_point(item, self._red_point_ignore_track)
end

function M:play_row_enter_anim()
  if is_null(self._animation) or not self._animation.gameObject.activeInHierarchy then
    return
  end
  self._animation:Stop()
  self._animation:Play()
  self._animation:Sample()
end

function M:refresh(data, index, on_click_callback)
  self._data = data
  self._index = index
  self._on_item_click_callback = on_click_callback
  self:_refresh_index()
  self:_refresh_state()
  self:_refresh_progress_state()
  self:_refresh_item_icons()
  self:refresh_condition_tips()
end

function M:set_row_position(is_first, is_last)
  if is_null(self._ui_state_end) then
    return
  end
  local state = ROW_POSITION.MIDDLE
  if is_first then
    state = ROW_POSITION.FIRST
  elseif is_last then
    state = ROW_POSITION.LAST
  end
  self._ui_state_end:SetState(state)
end

function M:_refresh_index()
  if not_null(self._txt_index) then
    UIUtil.set_text(self._txt_index, tostring(self._index))
  end
end

function M:_get_level_state_source()
  return self._data
end

function M:_refresh_state()
  if is_null(self._ui_state_group) then
    return
  end
  local source = self:_get_level_state_source()
  local level_state = source and source.level_state or LEVEL_STATE.LOCKED
  self._ui_state_group:SetState(LEVEL_STATE_TO_FRAME[level_state] or FRAME_STATE.LOCKED)
end

function M:_refresh_progress_state()
  if is_null(self._ui_state_progress) then
    return
  end
  local basic = self:_get_basic_item()
  local state
  if basic and (basic.get_state or 0) == 2 then
    state = PROGRESS_STATE.OBTAINED
  else
    local source = self:_get_level_state_source()
    local level_state = source and source.level_state or LEVEL_STATE.LOCKED
    state = level_state == LEVEL_STATE.CURRENT and PROGRESS_STATE.CURRENT or PROGRESS_STATE.NOT_OBTAINED
  end
  self._ui_state_progress:SetState(state)
end

function M:refresh_condition_tips()
  if is_null(self._trans_condition_tips) then
    return
  end
  local source = self:_get_level_state_source()
  local is_current = source ~= nil and source.level_state == LEVEL_STATE.CURRENT
  local basic = self:_get_basic_item()
  local cost_id = basic and basic.cost_item_id or 0
  local cost_count = basic and basic.cost_item_count or 0
  local show = is_current and 0 < cost_id and 0 < cost_count
  UIUtil.set_active(self._trans_condition_tips, show)
  if not show then
    return
  end
  if not_null(self._ui_state_tips) then
    local affordable = theme_season_module:is_item_cost_affordable(basic)
    self._ui_state_tips:SetState(affordable and CONDITION_TIPS_STATE.UNLOCKABLE or CONDITION_TIPS_STATE.LOCKED)
  end
  if not_null(self._img_condition_coin) and self._condition_icon_cost_id ~= cost_id then
    item_module:set_item_icon(self._img_condition_coin, cost_id, nil, nil, self:get_load_proxy())
    self._condition_icon_cost_id = cost_id
  end
  if not_null(self._txt_condition_num) then
    UIUtil.set_text(self._txt_condition_num, TextMapFormatUtil.FormatInteger(cost_count))
  end
end

return M
