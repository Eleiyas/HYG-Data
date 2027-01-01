local M = G.Class("PhotoShareHintItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.AnimationEventTrigger, pack(self, self._on_animation_event))
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_hint_remove()
  self._preview_params = nil
  self._is_receive = nil
  self._is_closing = false
end

local ENTER_STATE = "anui_photosharescene_in"

function M:on_distance_hide()
  if self._animator == nil or is_null(self._animator) then
    return
  end
  if self.game_obj == nil or is_null(self.game_obj) or not self.game_obj.activeInHierarchy then
    return
  end
  self._animator:ResetTrigger("transmitting")
  self._animator:ResetTrigger("stare")
  self._animator:ResetTrigger("done")
  self._animator:Play(ENTER_STATE, 0, 0)
  self._animator:Update(0)
  self:_apply_visual()
end

function M:_apply_visual()
  if self._animator == nil or is_null(self._animator) then
    return
  end
  if self._is_receive == nil and self._preview_params == nil then
    return
  end
  self._animator:ResetTrigger("transmitting")
  self._animator:ResetTrigger("stare")
  self._animator:ResetTrigger("done")
  if self._preview_params ~= nil then
    self._animator:SetTrigger("done")
  elseif self._is_receive then
    self._animator:SetTrigger("transmitting")
  else
    self._animator:SetTrigger("stare")
  end
end

function M:refresh_ui(params)
  self._preview_params = nil
  self._is_closing = false
  self._is_receive = params.isReceive == true
  self:_apply_visual()
end

function M:show_share_photo_preview(params)
  self._preview_params = params
  self._is_closing = true
  self:_apply_visual()
end

function M:_on_animation_event(key_tag)
  if key_tag ~= "PhotoShowHint_RecieveFinish_End" or self._preview_params == nil then
    return
  end
  local guid = self._preview_params.guid
  self._preview_params = nil
  if self.holder ~= nil then
    self.holder:remove_hint_item(guid)
  end
end

return M
