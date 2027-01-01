local StarPanelBase = require("UI/CompanionStarDetail/Base/StarPanelBase")
local M = G.Class("StarBayNpcExchangePanel", StarPanelBase)
local base = StarPanelBase
local npc_panel_cls = "UI/ThemeSeason/NpcImpressionHallPanel"
local star_bay_stage_cls = "UI/ThemeSeason/Stage/StarBayStage"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/BattlePass/StarBayNpcImpressionHallPanel"
  self._npc_panel = nil
  self._cur_npc_id = 0
  self._stage = nil
  self._trans_npc_exchange = nil
end

function M:on_create()
  base.on_create(self)
  if not_null(self._trans_npc_exchange) then
    self._npc_panel = self:add_panel(npc_panel_cls, self._trans_npc_exchange)
    if self._npc_panel then
      self._npc_panel:set_star_bay_mode(true)
    end
  end
  self._stage = G.New(star_bay_stage_cls, self)
  if self._npc_panel then
    self._npc_panel:set_stage(self._stage)
  end
end

function M:on_destroy()
  if self.holder and self.holder._exchange_stage == self._stage then
    self.holder._exchange_stage = nil
  end
  if self._stage then
    theme_season_module:abort_npc_bonus_perform()
    theme_season_module:clear_active_exchange_stage(self._stage)
    self._stage:dispose()
    self._stage = nil
  end
  self._npc_panel = nil
  base.on_destroy(self)
end

function M:show()
  if theme_season_module:is_npc_bonus_performing() then
    if self._stage then
      self.holder._exchange_stage = self._stage
      theme_season_module:set_active_exchange_stage(self._stage)
    end
    return
  end
  base.show(self)
  if self._stage then
    self._stage:invalidate_npc_pose()
    self.holder._exchange_stage = self._stage
    theme_season_module:set_active_exchange_stage(self._stage)
    self._stage:refresh_content_visible()
  end
  if self.holder and self.holder.cur_star_data then
    self:refresh_by_npc_id(self.holder.cur_star_data.npcid)
  end
end

function M:on_npc_switch_begin()
  if self._npc_panel and self._npc_panel.hide_model_preview then
    self._npc_panel:hide_model_preview(true)
  end
end

function M:on_disable()
  if theme_season_module:is_npc_bonus_performing() then
    base.on_disable(self)
    return
  end
  if self._npc_panel and self._npc_panel.hide_model_preview then
    self._npc_panel:hide_model_preview()
  end
  if self._stage then
    theme_season_module:abort_npc_bonus_perform()
    theme_season_module:clear_active_exchange_stage(self._stage)
    self._stage:release_content_visible()
    if self.holder and self.holder._exchange_stage == self._stage then
      self.holder._exchange_stage = nil
    end
  end
  base.on_disable(self)
end

function M:play_stage_hide(on_end)
  local page = self.holder
  local panel = self._npc_panel
  if panel and panel.is_active then
    panel:play_exit_anims()
  end
  
  local function finish()
    if panel and panel.is_active then
      panel:set_perform_hidden(true)
    end
    if on_end then
      on_end()
    end
  end
  
  if page and page.hide_ui then
    page:hide_ui(finish)
  else
    finish()
  end
end

function M:play_stage_show(on_end)
  local page = self.holder
  if page and page.show_ui then
    page:show_ui()
  end
  local panel = self._npc_panel
  if panel and panel.is_active then
    panel:set_perform_hidden(false)
    panel:replay_enter_anims()
  end
  if on_end then
    on_end()
  end
end

function M:get_topbar_config()
  return {type = "exchange"}
end

function M:refresh_by_npc_id(npc_id)
  if not npc_id or npc_id <= 0 then
    return
  end
  self._cur_npc_id = npc_id
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_id)
  local npc_data = {
    config_id = npc_id,
    is_season = theme_season_module:is_season_npc(npc_id),
    name = npc_cfg and npc_cfg.name or "",
    icon = npc_cfg and npc_cfg.iconnamesmall or ""
  }
  if self._npc_panel then
    self._npc_panel:refresh(npc_data)
  end
end

return M
