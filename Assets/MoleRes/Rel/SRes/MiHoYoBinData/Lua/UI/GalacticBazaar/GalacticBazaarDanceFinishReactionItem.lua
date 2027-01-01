local M = G.Class("GalacticBazaarDanceFinishReactionItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:set_data(cfg)
  if is_null(cfg) then
    return
  end
  self._cfg = cfg
  UIUtil.set_image(self._img, cfg.iconpath, self:get_load_proxy())
  UIUtil.set_text(self._txt_name, cfg.name)
  self:bind_callback(self._btn, function()
    if ReactionClickThrottle:blocked() then
      return
    end
    ReactionClickThrottle:mark()
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.furnish_reaction, "Reaction", {
      id = cfg.id
    })
    CsGameplayUtilitiesReactionUtil.EnterReactionState(player_module:get_player_guid(), cfg.id)
  end)
end

return M
