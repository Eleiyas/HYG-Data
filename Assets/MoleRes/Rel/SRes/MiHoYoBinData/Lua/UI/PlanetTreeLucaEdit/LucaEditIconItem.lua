local M = G.Class("LucaEditIconItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._luca_id = 0
  self._is_unlock = false
end

function M:on_create()
  base.on_create(self)
end

function M:refresh(data)
  if data == nil then
    self:set_active(false)
    return
  end
  self:set_active(true)
  self._luca_id = data.id
  self._is_unlock = data.is_unlock
  UIUtil.set_text(self._txt_luca_name, data.cfg.lucaname)
  UIUtil.set_image(self._img_icon_luca, data.cfg.lucaicon, self:get_load_proxy())
  self:refresh_state()
  self:refresh_red_dot()
end

function M:refresh_state()
  local state = luca_edit_module.item_state
  if not self._is_unlock then
    self._state_luca:SetState(state.locked)
  elseif luca_edit_module:is_editing_equipped(self._luca_id) then
    self._state_luca:SetState(state.equipped)
  else
    self._state_luca:SetState(state.unlocked)
  end
end

function M:refresh_red_dot()
  local show = self._is_unlock and luca_edit_module:is_luca_new(self._luca_id)
  self._reddot:ShowRedPoint(show and RedPointType.NewRp or RedPointType.None)
end

function M:mark_read()
  if not self._is_unlock or not luca_edit_module:is_luca_new(self._luca_id) then
    return
  end
  luca_edit_module:mark_luca_read(self._luca_id)
  self:refresh_red_dot()
end

function M:get_tog()
  return self._tog
end

function M:get_luca_id()
  return self._luca_id
end

function M:is_luca_unlock()
  return self._is_unlock
end

function M:set_selected(selected, notify)
  if notify then
    self._tog.isOn = selected
  else
    self._tog.isOnValue = selected
  end
end

function M:is_selected()
  return self._tog.isOn
end

return M
