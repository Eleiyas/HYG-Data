local M = G.Class("PlanetTreeCheckLucaDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PlanetTree/PlanetTreeCheckLucaDialog"
  self.config.type = EUIType.Dialog
  self._video_playing_id = 0
end

function M:on_create()
  base.on_create(self)
  self:bind_close_btn(self._btn_close)
end

function M:on_enable()
  base.on_enable(self)
  self:_play_video()
end

function M:on_disable()
  self:_stop_video()
  base.on_disable(self)
end

function M:_play_video()
  self:_stop_video()
  local data = self:get_extra_data()
  if data == nil then
    return
  end
  local luca_id = tonumber(data.luca_id)
  if luca_id == nil or luca_id == 0 then
    return
  end
  local cfg = luca_edit_module:get_luca_cfg(luca_id)
  if cfg == nil or cfg.lucapreviewvideo == nil or cfg.lucapreviewvideo == 0 then
    return
  end
  local video_task = VideoTask()
  if video_task:InitByCfgId(cfg.lucapreviewvideo) then
    video_task.screenImage = self._img_video
    video_task.isLoop = true
    self._video_playing_id = CsVideoManagerUtil.Play(video_task)
  end
end

function M:_stop_video()
  if self._video_playing_id == 0 then
    return
  end
  CsVideoManagerUtil.Stop(self._video_playing_id)
  self._video_playing_id = 0
end

return M
