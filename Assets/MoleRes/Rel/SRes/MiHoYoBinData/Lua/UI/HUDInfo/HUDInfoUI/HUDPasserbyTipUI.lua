local M = G.Class("HUDPasserbyTipUI", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI
local SHOW_TIME = 3
local STARRING_TIPS_TEXT_ID = "LeadingStarFestival_guoke_UPtips"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Social/HUDPasserbyTipUI"
end

function M:on_prepare()
  if self._extra_data and self._extra_data.use_starring_tips then
    self.config.prefab_path = social_module.STARRING_TIPS_PREFAB
  end
  base.on_prepare(self)
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  if not self._extra_data then
    self:close_self()
    return
  end
  if self._extra_data.use_starring_tips then
    UIUtil.set_text(self._txt_tips, UIUtil.get_text_by_id(STARRING_TIPS_TEXT_ID))
    self:_refresh_heads()
  else
    local tips = ""
    if self._extra_data.change_type == PasserByChangeType.PasserByExchangeTypeAdd then
      tips = UIUtil.get_text_by_id("PASSER_BY_BECOME_PASSERBY", self._extra_data.name)
    elseif self._extra_data.change_type == PasserByChangeType.PasserByExchangeTypeChange then
      tips = UIUtil.get_text_by_id("PASSER_BY_CONNECTION_STRENGTHENED", self._extra_data.name)
    end
    UIUtil.set_text(self._txt_tips, tips)
  end
  self:start_close_timer(SHOW_TIME, function(ui)
    ui.binder:PlayExitAnim(pack(ui, M.close_self))
  end)
end

function M:_refresh_heads()
  player_module:set_player_icon(self._img_player_head, self:get_load_proxy())
  local res_path = social_module.DEFAULT_AVATAR_IMAGE
  local avatar_id = self._extra_data.avatar_id or 0
  if 0 < avatar_id then
    local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
    if head_cfg then
      res_path = head_cfg.respath
    end
  end
  UIUtil.set_image(self._img_friend_head, res_path, self:get_load_proxy())
end

return M
