local M = G.Class("GalacticBazaarDancingPlayerItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self._player_uid = 0
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:register_events()
  base.register_events(self)
end

function M:set_data(info)
  if is_null(info) then
    self._have_state:SetState(1)
    return
  end
  self._have_state:SetState(0)
  self._player_uid = info.PlayerUid
  self._self_state:SetState(self._player_uid == player_module:get_player_uid() and 1 or 0)
  local avatar_id = CsSceneActivityModuleUtil.GetPlayerAvatarId(self._player_uid)
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if head_cfg then
    UIUtil.set_image(self._img_head, head_cfg.respath, self:get_load_proxy())
  end
  self._point_state:SetState(0)
  UIUtil.set_text(self._txt_point, TextMapFormatUtil.FormatInteger(0))
  UIUtil.set_text(self._txt_num, TextMapFormatUtil.FormatInteger(0))
end

function M:refresh_score(context)
  UIUtil.set_text(self._txt_point, TextMapFormatUtil.FormatInteger(context.score or 0))
end

function M:refresh_combos(context)
  self._point_state:SetState(context.isShowCombo and 1 or 0)
  UIUtil.set_text(self._txt_num, TextMapFormatUtil.GetMultiplySign() .. TextMapFormatUtil.FormatInteger(context.combos or 0))
end

return M
