local M = G.Class("CutscenePage", G.UIWindow)
local base = G.UIWindow
local dialog_type_normal = 0
local dialog_type_black_scree = 1
local subtitle_style_narration = 0
local subtitle_style_player = 1
local subtitle_style_npc = 2

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Dialogue/CutsceneDialoguePage"
  self.config.type = EUIType.Page
  self._dt_txt = nil
  self._dt_canvas_group = nil
  self._txt_show_time = 0
  self._video_playing_id = 0
  self._video_playing_path = nil
  self._video_play_token = nil
  self.config.player_ctrl_cfg = {
    ctrl_cfg = {
      move = false,
      camera = true,
      ability = false
    }
  }
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_skip, pack(self, M._handle_skip))
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaPlayCutsceneFullScreenUIVideo, function(info)
    if CsCutsceneManagerUtil.TryConsumePendingFullScreenUIVideo then
      CsCutsceneManagerUtil.TryConsumePendingFullScreenUIVideo()
    end
    self:_play_cutscene_video(info)
  end)
  self:add_evt_listener(EventID.LuaStopCutsceneFullScreenUIVideo, function()
    self:_stop_cutscene_video()
  end)
  self:add_evt_listener(EventID.CutScenePausePage, function()
    self:_show_pausenode()
  end)
  self:add_evt_listener(EventID.LuaExitPage, function()
    UIManagerInstance:close(self.guid)
  end)
  self:add_evt_listener(EventID.LuaUpdateSubtitle, function(info)
    self:_show_subtitle(info)
  end)
  self:add_evt_listener(EventID.LuaCloseSubtitle, function(isFade)
    if isFade then
      if is_null(self._dialog_canvas_group) then
        return
      end
      self:_do_canvas_group_fade_effect(self._dialog_canvas_group, 0, function()
        UIUtil.set_active(self._dialog_canvas_group.gameObject, false)
      end)
    else
      self:active_dialog_txt(false)
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.cutscene_confirm, function()
    self:_handle_confirm()
  end)
end

function M:on_enable()
  base.on_enable(self)
  self:active_dialog_txt(false)
  self._canSkip = CsCutsceneManagerUtil.CanSkip()
  UIUtil.set_active(self._btn_skip, self._canSkip)
  if self._extra_data ~= nil then
    local on_show = self._extra_data
    self:set_extra_data(nil)
    on_show()
  end
  if CsCutsceneManagerUtil.TryConsumePendingFullScreenUIVideo then
    local pending = CsCutsceneManagerUtil.TryConsumePendingFullScreenUIVideo()
    if pending ~= nil then
      self:_play_cutscene_video(pending)
      return
    end
  end
  if not self._video_playing_id or self._video_playing_id == 0 then
    UIUtil.set_active(self._root_video, false)
  end
end

function M:on_disable()
  if not is_null(self._dialog_txt) then
    self._dialog_txt.text = ""
  end
  self:_stop_cutscene_video()
  base.on_disable(self)
end

function M:_handle_skip()
  local closeBlack = true
  if CsCutsceneManagerUtil.GetCloseBlackOnUiSkip then
    closeBlack = CsCutsceneManagerUtil.GetCloseBlackOnUiSkip()
  end
  CsCutsceneManagerUtil.SkipCurTask(true, closeBlack)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_skip)
end

function M:_show_subtitle(info)
  self:_refresh_obj(info)
  if is_null(self._dialog_txt) then
    return
  end
  self._dialog_txt.text = info.content
  self._npc_name_text.text = info.speaker
  self._txt_show_time = info.duration
  if not is_null(self._dialog_canvas_group) then
    self._dialog_canvas_group.alpha = 1
  end
  self:active_dialog_txt(true)
  self:_do_fade_effect(self._dialog_txt, 1)
end

function M:_show_dialogtitle(text)
  self._dialog_txt.text = text
  self:active_dialog_txt(true)
end

function M:_show_pausenode()
  UIUtil.set_active(self._btn_skip, false)
  UIManagerInstance:open("UI/Dialogue/CutscenePauseDialog")
end

function M:_handle_confirm()
  lua_event_module:send_event(lua_event_module.event_type.cutscene_close)
  if CsCutsceneManagerUtil.IsLoopHolding then
    CsCutsceneManagerUtil.ResumeLoopHold()
  else
    CsCutsceneManagerUtil.ResumeTimeline()
  end
  UIUtil.set_active(self._btn_skip, self._canSkip)
end

function M:_do_fade_effect(txt, alpha, func)
  if self._dt_txt then
    self._dt_txt:Kill()
  end
  self._dt_txt = txt:DOFade(alpha, self._txt_show_time):SetEase(CS.DG.Tweening.Ease.Linear)
  self._dt_txt:OnComplete(function()
    self:_on_dt_finish()
    if func then
      func()
    end
  end)
end

function M:_do_canvas_group_fade_effect(canvas_group, alpha, func)
  if self._dt_canvas_group then
    self._dt_canvas_group:Kill()
  end
  self._dt_canvas_group = canvas_group:DOFade(alpha, self._txt_show_time):SetEase(CS.DG.Tweening.Ease.Linear)
  self._dt_canvas_group:OnComplete(function()
    self._dt_canvas_group:OnComplete(nil)
    self._dt_canvas_group:Complete()
    self._dt_canvas_group:Kill()
    self._dt_canvas_group = nil
    if func then
      func()
    end
  end)
end

function M:_on_dt_finish()
  self._dt_txt:OnComplete(nil)
  self._dt_txt:Complete()
  self._dt_txt:Kill()
  self._dt_txt = nil
end

function M:active_dialog_txt(value)
  if self._dt_txt then
    self._dt_txt:Kill()
  end
  UIUtil.set_active(self._obj_content, value)
end

function M:_refresh_obj(info)
  local subtitle_style
  subtitle_style = subtitle_style_npc
  self._dialog_txt = self._npc_text
  self._dialog_canvas_group = self._canvas_group_npc
  UIUtil.set_active(self._obj_narrotor_node, subtitle_style == subtitle_style_narration)
  UIUtil.set_active(self._obj_player_node, subtitle_style == subtitle_style_player)
  UIUtil.set_active(self._obj_npc_node, subtitle_style == subtitle_style_npc)
end

function M:_play_cutscene_video(info)
  if info == nil or info.videoPath == nil or info.videoPath == "" then
    return
  end
  if self._video_playing_id ~= 0 and self._video_playing_path == info.videoPath then
    UIUtil.set_active(self._root_video, true)
    return
  end
  self:_stop_cutscene_video()
  local task = VideoTask()
  if string.find(info.videoPath, "http") ~= nil or string.find(info.videoPath, "Http") ~= nil then
    task.displayType = DisplayType.NetworkFull
  else
    task.displayType = DisplayType.LocalFull
  end
  task.path = info.videoPath
  task.isLoop = info.isLoop
  task.canSkip = info.canSkip
  task.screenImage = self._img_video
  task.pageRoot = self._root_video
  task.fadeInTime = 0
  task.fadeOutTime = 0
  local token = {}
  self._video_play_token = token
  
  function task.onClose()
    self:_on_cutscene_video_close(token)
  end
  
  UIUtil.set_active(self._root_video, true)
  self._video_playing_path = info.videoPath
  self._video_playing_id = CsVideoManagerUtil.Play(task)
end

function M:_on_cutscene_video_close(token)
  if token ~= self._video_play_token then
    return
  end
  self._video_play_token = nil
  self._video_playing_id = 0
  self._video_playing_path = nil
  UIUtil.set_active(self._root_video, false)
end

function M:_stop_cutscene_video()
  self._video_play_token = nil
  self._video_playing_path = nil
  if self._video_playing_id ~= 0 then
    CsVideoManagerUtil.Stop(self._video_playing_id)
    self._video_playing_id = 0
  end
  UIUtil.set_active(self._root_video, false)
end

return M
