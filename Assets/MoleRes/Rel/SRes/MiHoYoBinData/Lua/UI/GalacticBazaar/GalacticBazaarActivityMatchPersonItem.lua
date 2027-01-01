local M = G.Class("GalacticBazaarActivityMatchPersonItem", G.UIPanel)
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

function M:_refresh_view(player_data, activity_id, match_leader_uid)
  if is_null(player_data) then
    return
  end
  if activity_id == 1 then
    self._activity_type_state:SetState(0)
  elseif activity_id == 2 then
    self._activity_type_state:SetState(1)
  end
  if player_data == "fake" then
    self._ui_state:SetState(2)
    self:_set_role_state(false)
    self._player_data = nil
    return
  end
  self._player_data = player_data
  UIUtil.set_text(self._txt_name, player_data.PlayerName)
  self:_set_role_state(match_leader_uid ~= 0 and match_leader_uid == player_data.PlayerUid)
  self._ui_state:SetState(player_module:get_player_data().playerServerData.UID == self._player_data.PlayerUid and 0 or 1)
  self:_set_head_icon()
end

function M:_set_role_state(is_leader)
  if is_null(self._role_state) then
    return
  end
  self._role_state:SetState(is_leader and 1 or 0)
end

function M:_set_head_icon()
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self._player_data.AvatarId)
  if head_cfg then
    UIUtil.set_image(self._img_head, head_cfg.respath, self:get_load_proxy())
  end
end

return M
