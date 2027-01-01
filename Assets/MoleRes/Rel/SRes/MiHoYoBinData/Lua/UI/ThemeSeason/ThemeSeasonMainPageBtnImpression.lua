local M = G.Class("ThemeSeasonMainPageBtnImpression", G.UIBase)
local base = G.UIBase

function M:init()
  base.init(self)
  self._ui_state_group = nil
  self._red_point = nil
  self._btn = nil
  self._trans_progress = nil
  self._txt_progress = nil
end

function M:on_create()
  base.on_create(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.UpdateCoinData, pack(self, M.refresh))
  self:add_evt_listener(EventID.RemoteSaveDataChanged, pack(self, M.refresh))
end

function M:get_btn()
  return self._btn
end

function M:refresh()
  if not_null(self._red_point) then
    self._red_point:ShowRedPoint(self:_get_red_point_type())
  end
  self:_refresh_progress()
end

function M:_get_red_point_type()
  return theme_season_module:get_exchange_track_red_point_type()
end

function M:_refresh_progress()
  local obtained, total = theme_season_module:get_season_exchange_progress()
  UIUtil.set_active(self._trans_progress, 0 < total)
  if 0 < total then
    UIUtil.set_text(self._txt_progress, string.format("%d/%d", obtained, total))
  end
  if not_null(self._ui_state_group) then
    self._ui_state_group:SetState(theme_season_module:is_season_all_goods_obtained() and 1 or 0)
  end
end

function M:_on_click()
  theme_season_module:open_npc_impression_hall_page()
end

return M
