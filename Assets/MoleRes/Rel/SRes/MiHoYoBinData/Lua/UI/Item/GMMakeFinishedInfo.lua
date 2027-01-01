local M = G.Class("GMMakeFinishedInfo", G.UIWindow)
local base = G.UIWindow
local time_lime_play_def_speed = 1
local time_lime_play_add_speed = 1.6
local add_speed_cd = 0.5

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Item/MakeItemFinishInfo"
  self.config.type = EUIType.Page
  self._is_close = false
  self._rota_speed = 0
  self._cur_speed_cd = 0
  self._cur_speed = time_lime_play_def_speed
  self._is_btn_close_click = false
  self._is_change_time = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  UIUtil.set_active(self._trans_word, false)
  UIUtil.set_active(self._trans_icon, false)
  UIUtil.set_active(self._btn_load, true)
  UIUtil.set_active(self._input_item_id, true)
  UIUtil.set_active(self._input_width, true)
  UIUtil.set_active(self._input_height, true)
  UIUtil.set_active(self._btn_modify, true)
  self._is_close = false
  BGSceneManagerIns:show(function()
    Logger.Log("MakeItemFinishInfo-->> 显示UI")
    self._img_mask.raycastTarget = false
    self:_set_time_change_state(false)
    self._canvas_group.alpha = 1
    self.binder:PlayAnimation("MakeItemFinishInfoShowAnim")
  end)
  self._img_mask.raycastTarget = true
  self._canvas_group.alpha = 0
end

function M:on_disable()
  base.on_disable(self)
  ModelPreviewManagerIns:hide()
  InputManagerIns:unlock_input()
end

function M:update(deltaTime)
  if self._cur_speed_cd > 0 then
    self._cur_speed_cd = self._cur_speed_cd - deltaTime
    if self._cur_speed_cd <= 0 then
      self._cur_speed = time_lime_play_def_speed
      CsCutsceneManagerUtil.SetSpeed(self._cur_speed)
    end
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.CloseMakeItemFinishInfo, function()
    self:_close()
  end)
  self:add_evt_listener(EventID.LuaSetTimeLineTimeChangeState, function()
    self:_set_time_change_state(not self._is_change_time)
  end)
end

function M:_set_time_change_state(state)
  if self._is_change_time == state then
    return
  end
  self._is_change_time = state
  if not self._is_change_time then
    self._cur_speed_cd = 0
    self._cur_speed = time_lime_play_def_speed
    CsCutsceneManagerUtil.SetSpeed(self._cur_speed)
  end
end

function M:_close()
  if self._is_close then
    return
  end
  self._is_close = true
  BGSceneManagerIns:hide()
  UIManagerInstance:close(self.guid)
end

function M:on_animation_event(key_tag)
  base.on_animation_event(self, key_tag)
  if key_tag == "exit" and self._is_btn_close_click then
    self._is_btn_close_click = false
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_mask, function()
    self:_on_btn_mask_click()
  end)
  self:bind_callback(self._btn_close, function()
    self._input_item_id.text = ""
    self:_close()
  end)
  self:bind_callback(self._btn_load, function()
    self:_load_model_by_id()
  end)
  self:bind_callback(self._btn_modify, function()
    if self._input_width.text ~= nil and self._input_width.text ~= "" then
      self._rect_raw:SetSizeDeltaX(tonumber(self._input_width.text))
    end
    if self._input_height.text ~= nil and self._input_height.text ~= "" then
      self._rect_raw:SetSizeDeltaY(tonumber(self._input_height.text))
    end
  end)
end

function M:_on_btn_mask_click()
  if not self._is_change_time then
    return
  end
  self._cur_speed_cd = add_speed_cd
  if self._cur_speed ~= time_lime_play_add_speed then
    self._cur_speed = time_lime_play_add_speed
    CsCutsceneManagerUtil.SetSpeed(self._cur_speed)
  end
end

function M:_load_model_by_id()
  if self._input_item_id.text ~= nil or self._input_item_id.text ~= "" then
    self._item_id = tonumber(self._input_item_id.text)
    ModelPreviewManagerIns:hide()
    self:_refresh_ui()
  end
end

function M:_refresh_ui()
  if self._item_id <= 0 then
    return
  end
  Logger.Log("MakeItemFinishInfo-->> TimeLine播放完毕")
  BGSceneManagerIns:show_item(self._item_id, self._rect_raw, nil, self.__cname)
  BGSceneManagerIns:show(function()
    Logger.Log("MakeItemFinishInfo-->> 显示UI")
    self._img_mask.raycastTarget = false
    self:_set_time_change_state(false)
    self._canvas_group.alpha = 1
    self.binder:PlayAnimation("MakeItemFinishInfoShowAnim")
  end)
  UIUtil.set_active(self._txt_num, false)
  UIUtil.set_text(self._txt_name, item_module:get_item_name_by_id(self._item_id))
end

return M
