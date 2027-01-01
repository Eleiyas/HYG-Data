local M = G.Class("WinterSignInDayItem", G.UIPanel)
local base = G.UIPanel
local CARD_CLS = "UI/ActivityCenter/SubPanel/WinterSignIn/WinterSignInRewardCell"
local SIZE_STATE = {small = 0, big = 1}

function M:init()
  base.init(self)
  self._small_card = nil
  self._big_card = nil
  self._is_big = false
end

function M:on_create()
  base.on_create(self)
  self._small_card = self:add_panel(CARD_CLS, self._obj_small)
  self._big_card = self:add_panel(CARD_CLS, self._obj_big)
  self._small_card:set_make_up_bubble(self._obj_bubble_small)
  self._big_card:set_make_up_bubble(self._obj_bubble_big)
end

function M:set_click_callback(callback)
  self._small_card:set_click_callback(callback)
  self._big_card:set_click_callback(callback)
end

function M:refresh(slot_data, card_state)
  if slot_data == nil then
    return
  end
  self._is_big = slot_data.IsGreatMark
  self._state_size:SetState(self._is_big and SIZE_STATE.big or SIZE_STATE.small)
  self:_get_card():refresh(slot_data, card_state)
end

function M:is_big()
  return self._is_big
end

function M:on_enter_viewport()
  self:_get_card():on_enter_viewport()
end

function M:on_exit_viewport()
  self:_get_card():on_exit_viewport()
end

function M:_get_card()
  return self._is_big and self._big_card or self._small_card
end

return M
