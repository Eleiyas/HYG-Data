local step_group_id = 1
local M = G.Class("MiTaiResultPage", G.UIWindow)
local base = G.UIWindow
local npc_id = 1004

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MiTaiScore/MiTaiResultPage"
  self.config.type = EUIType.Page
  self.initialized = false
  self.timer = 0
  self.cur_step = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self.evaluate_data = mi_tai_score_module.evaluate_data
  self._is_close = false
  self:_refresh_result()
  CsHYGGlobalPostProcessManagerUtil.EnableBlur(0, 0.4)
end

function M:on_disable()
  base.on_disable(self)
  NpcPreviewManagerIns:hide()
  mi_tai_score_module:exit_score_result_camera()
  if is_null(self.sign_obj) == false then
    GameObject.Destroy(self.sign_obj)
  end
  EventCenter.Broadcast(EventID.Performance.OnMiTaiEvaluateResultPageEnd, 0)
  CsHYGGlobalPostProcessManagerUtil.DisableBlur()
end

function M:update(deltaTime)
  if not self.is_active then
    return
  end
  base.update(self, deltaTime)
  if self.initialized then
    self.timer = self.timer - deltaTime
    if self.timer < 0 then
      self.cur_step = self.cur_step + 1
      self:refresh_step()
    end
  end
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, function()
    self:close_self()
  end)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_save, pack(self, M._press_save))
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:_press_save()
end

function M:_refresh_result()
  local date_str = TextMapFormatUtil.FormatDateYMD(DateTime.Now)
  if date_str then
    UIUtil.set_text(self._txt_date, date_str)
  end
  if self.evaluate_data.new_level > self.evaluate_data.last_level then
    UIUtil.set_active(self._pass_obj, true)
    UIUtil.set_active(self._new_record_obj, false)
  elseif self.evaluate_data.new_max_score > self.evaluate_data.last_max_score then
    UIUtil.set_active(self._pass_obj, false)
    UIUtil.set_active(self._new_record_obj, true)
  end
  local level_cfg = mi_tai_score_module:get_score_level_cfg(self.evaluate_data.new_max_score)
  if level_cfg then
    UIUtil.set_text(self._txt_title, level_cfg.des)
  else
    UIUtil.set_text(self._txt_title, "")
  end
  UIUtil.set_text(self._txt_score, tostring(self.evaluate_data.new_max_score))
  UIUtil.set_active(self._result_obj, false)
  mi_tai_score_module:remove_layer_from_camera("Character")
  CsCameraManagerUtil.CaptureIndoorScreenShot(1920, 1080, function(screenShotUI)
    mi_tai_score_module:add_layer_to_camera("Character")
    if screenShotUI ~= nil then
      local file_path = string.format("MiTai/level_%s.png", tostring(self.evaluate_data.new_level))
      CsCameraManagerUtil.SaveIndoorScreenShot(screenShotUI, file_path)
      if self.evaluate_data.new_level > self.evaluate_data.last_level then
        for i = self.evaluate_data.last_level + 1, self.evaluate_data.new_level do
          CsMiTaiModuleUtil.SaveEvaluateResult(i, self.evaluate_data.new_max_score, file_path)
        end
      end
      local sprite = CS.UnityEngine.Sprite.Create(screenShotUI, CS.UnityEngine.Rect(0, 0, screenShotUI.width, screenShotUI.height), Vector2(0.5, 0.5))
      UIUtil.set_image(self._img, sprite, self:get_load_proxy())
      UIUtil.set_active(self._result_obj, true)
    else
      Logger.LogWarning("Failed to capture screenshot.")
      UIUtil.set_active(self._result_obj, true)
    end
  end)
end

return M
