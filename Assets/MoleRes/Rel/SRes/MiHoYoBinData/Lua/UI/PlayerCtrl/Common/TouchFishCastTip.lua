UsePropTip = require("UI/PlayerCtrl/Common/UsePropTip")
local M = G.Class("TouchFishCastTip", G.UsePropTip)
local base = G.UsePropTip
local max_indicator_distance = 200
local float_state = {valid = 0, not_valid = 1}
local FishingState = {
  HideAll = 0,
  Twinkle = 1,
  Enlarge = 2,
  Normal = 4,
  Struggle = 8
}

function M:init()
  base.init(self)
  self._fishing_state = FishingState.HideAll
  self._has_input = false
  self._rotate_duration = 0.8
  self._rotate_mode = CS.DG.Tweening.RotateMode.FastBeyond360
  self._input_delay_duration = 0.2
  self._input_delay = self._input_delay_duration
  self._rotation_speed = 360
end

function M:on_create()
  base.on_create(self)
  if not is_null(self._fake_jay) then
    self._fake_jay.uiCam = UIManagerInstance.ui_camera
  end
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaSetFishingState, pack(self, M._set_fishing_state))
  self:add_evt_listener(EventID.LuaFishingThrowResult, pack(self, M._set_indicator_state))
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:update(deltaTime)
  if self:_is_struggle_state() then
    self:_tick_input_delay(deltaTime)
    self:_struggle_state_update(deltaTime)
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
end

function M:_set_indicator_state(is_valid)
  if is_valid then
    self._ui_state_group_fish_frame:SetState(float_state.valid)
  else
    self._ui_state_group_fish_frame:SetState(float_state.not_valid)
  end
end

function M:_set_fish_active(active)
  if not active then
    self:_set_fishing_state(FishingState.HideAll)
  end
end

function M:_set_fishing_state(state)
  if type(state) ~= "number" then
    return
  end
  if state & FishingState.Struggle == FishingState.Struggle then
    self:_struggle_state()
  else
    self:_other_state(state)
  end
  self._fishing_state = state
end

function M:_other_state(state)
  if is_null(self._icon) or is_null(self._icon_wire) or is_null(self._fish_twinkle) then
    return
  end
  UIUtil.set_active(self._icon, true)
  UIUtil.set_active(self._icon_wire, false)
  UIUtil.set_active(self._fish_twinkle, state & FishingState.Twinkle == FishingState.Twinkle)
end

function M:_struggle_state()
  if is_null(self._icon_rotate) then
    return
  end
  UIUtil.set_active(self._icon, false)
  UIUtil.set_active(self._icon_wire, true)
  self._has_input = false
  self._input_delay = 0.0
  self._rotate_angle = self._icon_rotate.localEulerAngles
  if not is_null(self._fish_twinkle) then
    UIUtil.set_active(self._fish_twinkle, false)
  end
end

function M:_struggle_state_update(delta_time)
  if is_null(self._icon_rotate) or is_null(self._fish_twinkle) then
    return
  end
  local has_fishing_input = player_controller.values.fish_tap_ing or player_controller.values.fish_hold_ing
  local angle_delta = (has_fishing_input and -1 or 1) * self._rotation_speed * delta_time
  self._rotate_angle = self._rotate_angle + Vector3(0, 0, angle_delta)
  local target_quat = Quaternion.Euler(self._rotate_angle.x, self._rotate_angle.y, self._rotate_angle.z)
  self._icon_rotate.localRotation = target_quat
  UIUtil.set_active(self._fish_twinkle, has_fishing_input)
end

function M:_is_struggle_state()
  return self._fishing_state & FishingState.Struggle == FishingState.Struggle
end

function M:_tick_input_delay(delta_time)
  if self._input_delay > 0.0 then
    self._input_delay = self._input_delay - delta_time
  end
end

return M
