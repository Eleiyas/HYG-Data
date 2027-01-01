local M = G.Class("GraphicalTutorialPanel", G.TutorialPanelBase)
local base = G.TutorialPanelBase
local teaching_tutorial_round_class_name = "UI/Tutorial/TutorialDetailRound"
local img_data_type = typeof(ImageData)
local video_data_type = typeof(VideoData)

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Tutorial/GraphicalTutorialPanel"
  self._is_close = false
  self._cur_index = 0
  self._weak_graphic_panel = false
  self._is_multi_step = false
end

function M:on_create()
  base.on_create(self)
  UIUtil.set_active(self._trans_round, false)
  self._rounds = {}
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  self:release_video_task()
end

function M:set_active(active)
  if self.is_active == active then
    return
  end
  if active then
    self:_inner_set_active(true)
    self:on_enable()
    self:play_enter_anim()
  else
    self:play_exit_anim()
  end
end

function M:play_exit_anim()
  if self._has_binder and self._cur_data then
    self._is_play_anim = true
    if self.show_complete_ani then
      self.binder:PlayAnimation("TutorialArrowExitAnim", function()
        self._canvas_group.alpha = 0
        self.holder:set_complete_tip_active(true)
        self.holder.binder:PlayAnimation("CompleteEnter", function()
          self.holder.binder:PlayAnimation("CompleteExit", function()
            self.holder:set_complete_tip_active(false)
            self._is_play_anim = false
            self:exit_anim_call_back()
          end)
        end)
      end)
    else
      self.binder:PlayAnimation("TutorialArrowExitAnim", function()
        self._is_play_anim = false
        self:exit_anim_call_back()
      end)
    end
  else
    self:exit_anim_call_back()
  end
end

function M:exit_anim_call_back()
  if not_null(self.game_obj) then
    self:_inner_set_active(false)
  end
  self:on_disable()
  if self._state_machine then
    self._state_machine:on_state_ready(EUIState.Hide)
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self.is_active and self._is_show_close and self._count_down > 0 and self._is_multi_step == false then
    self._count_down = self._count_down - deltaTime
    if self._count_down > 0 then
      local time_str = "(" .. tostring(math.ceil(self._count_down)) .. "s)"
      local str = UIUtil.get_text_by_id("TutorialPage_txt_donate_title_2", time_str)
      UIUtil.set_text(self._txt_count_down, str)
      if self._btn_confirm.interactable then
        self._btn_confirm.interactable = false
      end
    else
      local str = UIUtil.get_text_by_id("TutorialPage_txt_donate_title_2", "")
      UIUtil.set_text(self._txt_count_down, str)
      self._btn_confirm.interactable = true
    end
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._btn_confirm, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._btn_pre, pack(self, M._on_pre_btn))
  self:bind_callback(self._btn_next, pack(self, M._on_next_btn))
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_panel()
end

function M:refresh(data)
  if is_null(data) then
    self._cur_data = nil
    return
  end
  self._cur_data = data
  if not self._weak_graphic_panel then
    self._canvas_group.alpha = 1
    self.show_complete_ani = data.showCompeteAni
    self.holder:set_complete_alpha(0)
    self.holder:set_complete_tip_active(false)
  end
  if CsGameManagerUtil.noGraphicTutorialTime then
    self._count_down = 0
  else
    self._count_down = data.completeCountdown
  end
  self._btn_confirm.interactable = 0 >= (self._count_down or 0)
  self._is_close = false
  self._cur_index = 1
  self._all_graphical_data = list_to_table(data.steps)
  self._is_multi_step = self._all_graphical_data and 1 < #self._all_graphical_data or false
  self._is_show_close = false
  self:_refresh_view()
  self:_init_round()
  UIUtil.set_active(self._btn_confirm, self._is_show_close)
  local str = UIUtil.get_text_by_id("TutorialPage_txt_donate_title_2", "")
  UIUtil.set_text(self._txt_count_down, str)
  if not_null(self._scroll_view) then
    self._scroll_view.verticalNormalizedPosition = 1
  end
end

function M:_refresh_btn()
  if self._is_multi_step then
    local all_count = #self._all_graphical_data
    UIUtil.set_active(self._trans_pre, true)
    self._btn_pre.interactable = self._cur_index > 1
    UIUtil.set_active(self._trans_next, true)
    self._is_show_close = false
    UIUtil.set_active(self._btn_close, self._weak_graphic_panel)
    UIUtil.set_active(self._btn_confirm, false)
    UIUtil.set_active(self._txt_progress, true)
    UIUtil.set_text(self._txt_progress, tostring(self._cur_index) .. "/" .. tostring(all_count))
    if all_count > self._cur_index then
      UIUtil.set_text_by_id(self._txt_btn_next, "Tutorial_NextStep")
    else
      UIUtil.set_text_by_id(self._txt_btn_next, "TutorialPage_txt_donate_title_3")
    end
  else
    UIUtil.set_active(self._txt_progress, false)
    UIUtil.set_active(self._trans_pre, false)
    UIUtil.set_active(self._trans_next, false)
    UIUtil.set_active(self._btn_close, false)
    self._is_show_close = true
    UIUtil.set_active(self._btn_confirm, true)
  end
end

function M:_hide_btn()
  UIUtil.set_active(self._trans_pre, false)
  UIUtil.set_active(self._trans_next, false)
  UIUtil.set_active(self._btn_close, false)
  UIUtil.set_active(self._txt_progress, false)
end

function M:_refresh_view()
  if not self._all_graphical_data then
    return
  end
  local data = self._all_graphical_data[self._cur_index]
  if is_null(data) then
    return
  end
  local desc = data.content and data.content:ToStringExplicit() or nil
  if desc then
    desc = string.gsub(desc, "#be6106", "#ff9630")
    desc = UIUtil.layout_text_filter(desc)
  end
  UIUtil.set_text_with_dynamic_sprite(self._txt_guide, desc or "")
  local title_string = data.title and data.title:ToStringExplicit() or nil
  if string.is_valid(title_string) then
    UIUtil.set_active(self._obj_line_group, true)
    UIUtil.set_active(self._obj_title_item, true)
    UIUtil.set_text(self._txt_title, title_string)
  else
    UIUtil.set_active(self._obj_line_group, false)
    UIUtil.set_active(self._obj_title_item, false)
  end
  local graphic_data = data.graphicData
  self:release_video_task()
  if not_null(graphic_data) then
    local type = graphic_data:GetType()
    if type == img_data_type then
      local img_path = graphic_data.path
      UIUtil.set_active(self._video_root_obj, false)
      UIUtil.set_active(self._picture_root_obj, true)
      if not is_null(img_path) and img_path ~= "" then
        UIUtil.set_image(self._img_guide, img_path, self:get_load_proxy())
      end
      self:_refresh_btn()
    elseif type == video_data_type then
      local video_path = self:_get_video_path(graphic_data.path)
      self:_hide_btn()
      UIUtil.set_active(self._video_root_obj, true)
      UIUtil.set_active(self._picture_root_obj, false)
      self._cur_task = VideoTask()
      self._cur_task.displayType = DisplayType.LocalPartial
      self._cur_task.screenImage = self._video_img
      self._cur_task.path = video_path
      self._cur_task.isLoop = true
      
      function self._cur_task.onStartPlay()
        self:_refresh_btn()
      end
      
      function self._cur_task.onPlayError()
        self:_refresh_btn()
      end
      
      UIUtil.set_active(self._video_img, true)
      self.playing_id = CsVideoManagerUtil.Play(self._cur_task)
    end
  end
end

function M:_get_video_path(path)
  if string.is_valid(path) then
    local first_slash_index = string.find(path, "/")
    if first_slash_index then
      return string.sub(path, first_slash_index + 1)
    else
      return path
    end
  end
  return ""
end

function M:release_video_task()
  if self._cur_task then
    self._cur_task.onStartPlay = nil
    self._cur_task.onPlayError = nil
  end
  self._cur_task = nil
  if self.playing_id and self.playing_id ~= 0 then
    Logger.Log("release video")
    CsVideoManagerUtil.Stop(self.playing_id)
  end
end

function M:_init_round()
  UIUtil.set_active(self._trans_page_num, false)
end

function M:_refresh_round_state()
  for index, round in ipairs(self._rounds) do
    if index == self._cur_index then
      round:set_color(0)
    else
      round:set_color(1)
    end
  end
end

function M:_on_pre_btn()
  self._cur_index = self._cur_index - 1
  self._cur_index = math.max(1, self._cur_index)
  self:_refresh_view()
end

function M:_on_next_btn()
  if self._cur_index == #self._all_graphical_data then
    self:_on_btn_close_click()
    return
  end
  self._cur_index = self._cur_index + 1
  self._cur_index = math.min(self._cur_index, #self._all_graphical_data)
  self:_refresh_view()
end

return M
