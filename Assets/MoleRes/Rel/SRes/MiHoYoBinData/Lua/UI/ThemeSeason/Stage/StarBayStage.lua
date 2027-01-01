local base_cls = require("UI/ThemeSeason/Stage/NpcExchangeStageBase")
local M = G.Class("StarBayStage", base_cls)
local base = base_cls
local MODE = theme_season_module.EXCHANGE_STAGE_MODE

function M:__ctor(owner)
  self._owner = owner
end

function M:_get_page()
  return self._owner and self._owner.holder or nil
end

function M:_is_exchange_tab_active()
  local page = self:_get_page()
  return page ~= nil and page._cur_exclusive_panel_type == companion_star_module.panel_type.exchange_panel
end

function M:_apply_mode(mode)
  if not self:_is_exchange_tab_active() then
    return
  end
  base._apply_mode(self, mode)
end

function M:get_npc_id()
  local page = self:_get_page()
  local star_data = page and page.cur_star_data or nil
  return star_data and star_data.npcid or 0
end

function M:try_handle_npc_click()
  if not self:_is_exchange_tab_active() or self._mode ~= MODE.PREVIEW then
    return false
  end
  self:_notify_npc_click()
  return true
end

function M:show_npc_talk(performance_id, on_end)
  local page = self:_get_page()
  if page and page.prepare_external_performance and self:is_ready() and 0 < (performance_id or 0) then
    page:prepare_external_performance()
  end
  base.show_npc_talk(self, performance_id, on_end)
end

function M:hide_host_ui(on_end)
  if self._owner and self._owner.play_stage_hide then
    self._owner:play_stage_hide(on_end)
    return
  end
  base.hide_host_ui(self, on_end)
end

function M:show_host_ui(on_end)
  if self._owner and self._owner.play_stage_show then
    self._owner:play_stage_show(on_end)
    return
  end
  base.show_host_ui(self, on_end)
end

function M:dispose()
  self._owner = nil
  base.dispose(self)
end

return M
