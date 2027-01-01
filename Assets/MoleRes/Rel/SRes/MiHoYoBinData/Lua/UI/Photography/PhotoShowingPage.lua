local M = G.Class("PhotoShowingPage", G.UIWindow)
local base = G.UIWindow
local start_vector = Vector2.left
local max_length = 300
local rotation_angle_x = 5
local rotation_angle_y = 3
local rotation_speed = 60
local rotation_angle_x_addition = 3

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Photography/CameraPicPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self._start_ratio = -0.7
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  local data = self:get_extra_data()
  if is_null(data.sprite) == false then
    UIUtil.set_image(self._img_photo, data.sprite, self:get_load_proxy())
  end
  local date_str = TextMapFormatUtil.FormatDateYMD(DateTime.Now)
  if date_str then
    UIUtil.set_text(self._date_text, date_str)
  end
  self._cur_angle = 0
  CsHYGGlobalPostProcessManagerUtil.EnableBlur(0, 0.4)
  self._start_ratio = -0.7
end

function M:on_disable()
  base.on_disable(self)
  CsHYGGlobalPostProcessManagerUtil.DisableBlur()
  local data = self:get_extra_data()
  if data and data.action then
    data.action()
    data.action = nil
  end
end

function M:on_destroy()
  base.on_destroy(self)
  if self.is_active then
    CsHYGGlobalPostProcessManagerUtil.DisableBlur()
  end
end

function M:update(deltaTime)
  if self._photo_view == nil or self.is_active == false or self._is_close then
    return
  end
  if self._start_ratio < 1 then
    self._start_ratio = self._start_ratio + deltaTime
    if self._start_ratio > 1 then
      self._start_ratio = 1
    end
  end
  local point = Vector2(InputUtil.mousePosition.x, InputUtil.mousePosition.y)
  if RectTransformUtility.RectangleContainsScreenPoint(self._photo_view, point, UIManagerInstance.ui_camera) then
    point.x = point.x - Screen.width / 2
    point.y = point.y - Screen.height / 2
    local length = point.magnitude
    point = point.normalized
    local angle = Vector2.Angle(point, start_vector)
    if point.y < 0 then
      angle = 180 + (180 - angle)
    end
    self._cur_angle = angle
    self._photo_view.rotation = self:_get_quaternion_by_angle(angle, length / max_length * self._start_ratio)
  else
    self._cur_angle = self._cur_angle - deltaTime * rotation_speed
    if 0 > self._cur_angle then
      self._cur_angle = 360 + self._cur_angle
    end
    self._photo_view.rotation = self:_get_quaternion_by_angle(self._cur_angle, self._start_ratio)
  end
end

function M:_get_quaternion_by_angle(angle, ratio)
  angle = angle % 360
  local radians = math.rad(angle)
  local sin_value = math.sin(radians)
  local cos_value = math.cos(radians)
  if ratio == nil then
    ratio = 1
  end
  if ratio < 0 then
    ratio = 0
  elseif 1 < ratio then
    ratio = 1
  end
  return Quaternion.Euler(sin_value * rotation_angle_x * ratio + rotation_angle_x_addition, cos_value * rotation_angle_y * ratio, 0)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._btn_save, function()
    if self._is_close then
      return
    end
    self._is_close = true
    self:_save_photo()
    self:_play_angle_exit_tween()
    self:play_exit_anim()
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:_play_angle_exit_tween()
  self.binder:PlayAnimation("Eff_Ani_UI_CameraPicPage_Close", function()
    UIManagerInstance:close(self.guid)
  end)
end

function M:_play_angle_exit_tween()
  self._photo_view:DOKill(true)
  self._photo_view:DORotateQuaternion(Quaternion.Euler(0, 0, 0), 0.2)
end

function M:set_active(active)
  if active then
    self:_inner_set_active(true)
    self:on_enable()
    self:play_enter_anim()
  else
    self:_inner_set_active(false)
    self:on_disable()
  end
end

function M:exit_anim_call_back()
  base.exit_anim_call_back(self)
  UIManagerInstance:close(self.guid)
end

function M:_save_photo()
  local data = self:get_extra_data()
  if data.guid then
    CsCameraManagerUtil.SavePhoto(data.guid)
  end
end

return M
