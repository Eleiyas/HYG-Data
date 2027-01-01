local M = G.Class("FullScreenVideoPage", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Video/FullScreenVideoPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self._on_close_action = nil
  self._on_start_action = nil
  self._cur_task = nil
  self._playing_id = 0
  self._pack_close = nil
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self:_add_btn_listener()
  self._pack_close = pack(self, M._close_page)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._delay_close = false
  self._player_image.enabled = false
  UIUtil.set_active(self._subtitles, false)
  self._cur_task = self:get_extra_data()
  if self._cur_task then
    self.start_frame = Time.frameCount
    UIUtil.set_active(self._skip_btn, false)
    UIUtil.set_image_color(self._bg_black, self._cur_task.maskColor)
    self._cur_task.screenImage = self._player_image
    self._cur_task.pageRoot = self._content
    self._cur_task.subtitlesText = self._subtitles
    self._on_close_action = self._cur_task.onClose
    if self._cur_task.onClose == self._pack_close then
      self._on_close_action = nil
    end
    self._cur_task.onClose = self._pack_close
    self._on_start_action = self._cur_task.onStartPlay
    self._cur_task.onStartPlay = pack(self, M._on_start)
    self._playing_id = CsVideoManagerUtil.Play(self._cur_task)
  end
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
  if is_null(self._cur_task) then
    self:_close_page()
  end
end

function M:_on_start()
  if self._cur_task then
    UIUtil.set_image_color(self._bg_black, self._cur_task.bgColor)
  end
  if self._on_start_action then
    self._on_start_action()
  end
  self._on_start_action = nil
  UIUtil.set_active(self._skip_btn, self._cur_task.canSkip)
end

function M:_on_close()
  if self._on_close_action then
    self._on_close_action()
  end
  self._on_close_action = nil
  self:_close_page()
end

function M:on_disable()
  base.on_disable(self)
  self._delay_close = false
end

function M:update(deltaTime)
  if self.is_active and self._delay_close then
    self._close_frame_count = self._close_frame_count - 1
    if self._close_frame_count < 0 then
      self:_inter_close()
    end
  end
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._skip_btn)
end

function M:_add_btn_listener()
  self:bind_callback(self._skip_btn, pack(self, M._press_skip))
end

function M:_press_skip()
  if is_null(self._cur_task) == false and self._cur_task.canSkip and self._playing_id ~= 0 then
    CsVideoManagerUtil.Skip(self._playing_id)
  end
end

function M:_close_page()
  if self.start_frame ~= Time.frameCount then
    self:_inter_close()
  else
    self._delay_close = true
    self._close_frame_count = 1
  end
end

function M:_inter_close()
  self._delay_close = false
  if self._is_close then
    return
  end
  self._is_close = true
  self._cur_task = nil
  self:set_extra_data(nil)
  self._playing_id = 0
  UIManagerInstance:close(self.guid)
end

return M
