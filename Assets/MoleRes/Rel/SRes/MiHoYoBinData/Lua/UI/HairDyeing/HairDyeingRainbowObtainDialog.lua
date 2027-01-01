local M = G.Class("HairDyeingRainbowObtainDialog", G.UIWindow)
local base = G.UIWindow
local enter_anim_name = "anim_hairdyeinggetdyeitempage_in"
local loop_underlay_lead_frames = 15
local part01_hold_frames = 1
local content_node_names = {
  "safearea",
  "TopBar",
  "BottomBar",
  "vx_particle_loop",
  "vx_particle_burst",
  "vx_loop_group",
  "vx_burst_group",
  "vx_ring"
}

function M:init()
  base.init(self)
  self.config.prefab_path = hair_dyeing_module.ui_prefab_path.rainbow_obtain
  self.config.type = EUIType.Dialog
  self._on_exchange = nil
  self._on_claim = nil
  self._handled = false
  self._part01_playing_id = 0
  self._loop_playing_id = 0
  self._video_flow_token = nil
  self._part01_frame_shown = false
  self._part01_finished = false
  self._loop_paused_on_first_frame = false
  self._loop_underlay_shown = false
  self._is_content_revealed = false
  self._content_nodes = nil
  self._go_bg_mask = nil
  self._root_anim = nil
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_exchange, pack(self, M._on_btn_exchange))
  self:bind_callback(self._btn_claim, pack(self, M._on_btn_claim))
  self._root_anim = UIUtil.find_cmpt(self.trans, nil, typeof(Animation))
  local bg_mask_trans = UIUtil.find_trans(self.trans, "Bg_FullScreenMask")
  self._go_bg_mask = not is_null(bg_mask_trans) and bg_mask_trans.gameObject or nil
  self._content_nodes = {}
  for _, name in ipairs(content_node_names) do
    local trans = UIUtil.find_trans(self.trans, name)
    if not is_null(trans) then
      table.insert(self._content_nodes, trans.gameObject)
    end
  end
end

function M:on_enable()
  base.on_enable(self)
  local data = self:get_extra_data() or {}
  self._on_exchange = data.on_exchange
  self._on_claim = data.on_claim
  self._handled = false
  self._is_content_revealed = false
  self:_refresh_view(data.item_id or hair_dyeing_module.currency.rainbow_inspiration)
  self:_start_rainbow_video_flow()
end

function M:on_disable()
  self:_stop_video()
  hair_dyeing_module:cancel_rainbow_video_preloads()
  self._on_exchange = nil
  self._on_claim = nil
  base.on_disable(self)
end

function M:_refresh_view(item_id)
end

function M:_set_content_visible(visible)
  for _, go in ipairs(self._content_nodes or {}) do
    if not is_null(go) then
      UIUtil.set_active(go, visible)
    end
  end
end

function M:_reveal_content()
  if self._is_content_revealed or is_null(self.game_obj) or not self.is_active then
    return
  end
  self._is_content_revealed = true
  self:_set_content_visible(true)
  if not is_null(self._root_anim) then
    self._root_anim:Stop()
    self._root_anim:Play(enter_anim_name)
    self._root_anim:Sample()
  end
end

function M:play_enter_anim()
  self:enter_anim_call_back()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if not self.is_active then
    return
  end
  if self._loop_playing_id ~= 0 and not self._loop_paused_on_first_frame and not self._loop_underlay_shown and not is_null(self._img_video_loop) and self._img_video_loop.enabled then
    self._loop_paused_on_first_frame = true
    CsVideoManagerUtil.Pause(self._loop_playing_id)
  end
  if self._part01_playing_id ~= 0 and not self._part01_finished and not is_null(self._img_video) then
    if self._img_video.enabled then
      self._part01_frame_shown = true
      if not self._loop_underlay_shown then
        local remain = CsVideoManagerUtil.GetRemainingFrames(self._part01_playing_id)
        if 0 <= remain and remain <= loop_underlay_lead_frames then
          self:_show_loop_underlay()
        end
      end
    elseif self._part01_frame_shown then
      self:_on_part01_finished()
    end
  end
end

function M:_start_rainbow_video_flow()
  local perform_cfg = hair_dyeing_module.dye_perform or {}
  local part01_path = perform_cfg.rainbow_video_part01
  local part02_path = perform_cfg.rainbow_video_part02
  if is_null(self._img_video) or not string.is_valid(part01_path) then
    UIUtil.set_active(self._root_video, false)
    UIUtil.set_active(self._go_bg_mask, true)
    self:_reveal_content()
    return
  end
  self:_stop_video(true)
  if not is_null(self._root_anim) then
    self._root_anim:Stop()
  end
  UIUtil.set_active(self._go_bg_mask, false)
  self:_set_content_visible(false)
  UIUtil.set_active(self._root_video, true)
  local token = {}
  self._video_flow_token = token
  self._part01_frame_shown = false
  self._part01_finished = false
  self._loop_paused_on_first_frame = false
  self._loop_underlay_shown = false
  if not is_null(self._img_video_loop) and string.is_valid(part02_path) then
    self._img_video_loop.transform:SetLocalScale(0, 0, 0)
    self._loop_playing_id = self:_play_on_image(self._img_video_loop, part02_path, {
      is_loop = true,
      on_close = function()
        if token ~= self._video_flow_token then
          return
        end
        self._loop_playing_id = 0
        if self._part01_finished then
          UIUtil.set_active(self._go_bg_mask, true)
        end
      end
    })
  end
  self._img_video.transform:SetLocalScale(1, 1, 1)
  self._part01_playing_id = self:_play_on_image(self._img_video, part01_path, {
    is_loop = false,
    hold_last_frame_on_end = true,
    on_finish = function()
      if token ~= self._video_flow_token then
        return
      end
      self:_on_part01_finished()
    end,
    on_close = function()
      if token ~= self._video_flow_token then
        return
      end
      self._part01_playing_id = 0
      self:_on_part01_finished()
    end
  })
  if self._part01_playing_id == 0 then
    self:_on_part01_finished()
  end
end

function M:_show_loop_underlay()
  if self._loop_underlay_shown then
    return
  end
  self._loop_underlay_shown = true
  if not is_null(self._img_video_loop) then
    self._img_video_loop.transform:SetLocalScale(1, 1, 1)
  end
  if self._loop_playing_id ~= 0 and self._loop_paused_on_first_frame then
    self._loop_paused_on_first_frame = false
    CsVideoManagerUtil.Resume(self._loop_playing_id)
  end
end

function M:_on_part01_finished()
  if self._part01_finished or is_null(self.game_obj) or not self.is_active then
    return
  end
  self._part01_finished = true
  self:_show_loop_underlay()
  if self._loop_playing_id == 0 then
    UIUtil.set_active(self._go_bg_mask, true)
  end
  self:_reveal_content()
  local part01_id = self._part01_playing_id
  local token = self._video_flow_token
  if part01_id ~= 0 then
    CsCoroutineManagerUtil.InvokeAfterFrames(part01_hold_frames, function()
      if token ~= self._video_flow_token or self._part01_playing_id ~= part01_id then
        return
      end
      self._part01_playing_id = 0
      CsVideoManagerUtil.Stop(part01_id, true)
    end)
  end
end

function M:_play_on_image(img_target, video_path, opts)
  if is_null(img_target) or not string.is_valid(video_path) then
    return 0
  end
  opts = opts or {}
  img_target.enabled = false
  local task = VideoTask()
  task.displayType = DisplayType.LocalPartial
  task.path = video_path
  task.isLoop = opts.is_loop == true
  task.canSkip = false
  task.screenImage = img_target
  task.fadeInTime = 0
  task.fadeOutTime = 0
  task.holdLastFrameOnEnd = opts.hold_last_frame_on_end == true
  task.onFinishPlay = opts.on_finish
  task.onClose = opts.on_close
  return CsVideoManagerUtil.Play(task) or 0
end

function M:_stop_video(keep_root_active)
  self._video_flow_token = nil
  self._part01_finished = false
  self._part01_frame_shown = false
  self._loop_paused_on_first_frame = false
  self._loop_underlay_shown = false
  if self._part01_playing_id ~= 0 then
    CsVideoManagerUtil.Stop(self._part01_playing_id, true)
    self._part01_playing_id = 0
  end
  if self._loop_playing_id ~= 0 then
    CsVideoManagerUtil.Stop(self._loop_playing_id, true)
    self._loop_playing_id = 0
  end
  if not keep_root_active and not is_null(self._root_video) then
    UIUtil.set_active(self._root_video, false)
  end
end

function M:_close_with(callback)
  if not self._is_content_revealed or self._handled then
    return
  end
  self._handled = true
  self:close_self()
  if type(callback) == "function" then
    callback()
  end
end

function M:_on_btn_exchange()
  self:_close_with(self._on_exchange)
end

function M:_on_btn_claim()
  self:_close_with(self._on_claim)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, M._on_btn_claim)
end

return M
