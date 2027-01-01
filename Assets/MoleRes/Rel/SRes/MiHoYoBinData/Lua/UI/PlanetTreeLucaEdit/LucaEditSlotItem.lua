local M = G.Class("LucaEditSlotItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._slot_index = 0
  self._luca_id = 0
  self._is_unlock = false
  self._last_state = nil
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
end

function M:on_enable()
  base.on_enable(self)
  self._animator:SetTrigger("none")
end

function M:on_disable()
  self._last_state = nil
  base.on_disable(self)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_slot, pack(self, M._on_btn_slot_click))
  self:bind_callback(self._btn_lock, pack(self, M._on_btn_slot_click))
end

function M:refresh(slot_index, cur_luca_id)
  self:set_active(true)
  self._slot_index = slot_index
  self._is_unlock = luca_edit_module:is_slot_unlocked(slot_index)
  self._luca_id = self._is_unlock and luca_edit_module:get_editing_slot(slot_index) or 0
  local state = luca_edit_module.slot_state
  local new_state
  if not self._is_unlock then
    new_state = state.locked
  elseif self._luca_id == 0 then
    new_state = state.empty
  elseif self._luca_id ~= cur_luca_id and slot_index == luca_edit_module:get_editing_conflict_slot(cur_luca_id) then
    new_state = state.conflict
  else
    new_state = state.equipped
  end
  local is_conflict = new_state == state.conflict
  self._state_group:SetState(new_state)
  self:_play_state_anim(new_state)
  local is_selected = self._luca_id ~= 0 and self._luca_id == cur_luca_id or is_conflict
  self._state_select:SetState(is_selected and 0 or 1)
  if self._luca_id ~= 0 then
    local cfg = luca_edit_module:get_luca_cfg(self._luca_id)
    if cfg ~= nil then
      UIUtil.set_text(self._txt_luca_name, cfg.lucaname)
      UIUtil.set_image(self._img_icon_luca, cfg.lucaicon, self:get_load_proxy())
    end
  end
end

function M:_play_state_anim(new_state)
  local state = luca_edit_module.slot_state
  local last_state = self._last_state
  self._last_state = new_state
  if last_state == nil then
    return
  end
  local trigger
  if new_state == state.conflict then
    trigger = "conflict"
  elseif new_state == state.empty then
    if last_state ~= state.empty then
      trigger = "none"
    end
  elseif new_state == state.equipped and last_state == state.empty then
    trigger = "plugin"
  end
  if trigger ~= nil then
    self._animator:SetTrigger(trigger)
  end
end

function M:get_slot_index()
  return self._slot_index
end

function M:get_luca_id()
  return self._luca_id
end

function M:_on_btn_slot_click()
  if not self._is_unlock then
    UIUtil.show_tips_by_text_id(luca_edit_module.text_id.click_locked, planet_tree_module:get_luca_slot_unlock_level(self._slot_index))
    return
  end
  if self._luca_id == 0 then
    return
  end
  self.holder:on_luca_slot_clicked(self._slot_index, self._luca_id)
end

return M
