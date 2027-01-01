local M = G.Class("ThemeSeasonMainPageBtnStory", G.UIBase)
local base = G.UIBase
local STORY_BTN_STATE = theme_season_module.STORY_BTN_STATE

function M:init()
  base.init(self)
  self._state = STORY_BTN_STATE.OPEN
  self._last_tick_sec = -1
  self._red_point = nil
  self._img_new = nil
  self._btn = nil
  self._ui_state_btn = nil
  self._txt_time = nil
end

function M:on_create()
  base.on_create(self)
end

function M:get_btn()
  return self._btn
end

function M:refresh()
  self._last_tick_sec = TimeUtil.ServerUtcTimeSeconds
  local state, remain = theme_season_module:get_story_btn_state()
  self._state = state
  if not_null(self._ui_state_btn) then
    self._ui_state_btn:SetState(state)
  end
  self:_refresh_countdown(remain)
  self:_refresh_red_point()
end

function M:update_countdown()
  if TimeUtil.ServerUtcTimeSeconds == self._last_tick_sec then
    return
  end
  self._last_tick_sec = TimeUtil.ServerUtcTimeSeconds
  local state, remain = theme_season_module:get_story_btn_state()
  if state ~= self._state then
    self:refresh()
    return
  end
  self:_refresh_countdown(remain)
end

function M:_refresh_countdown(remain)
  if is_null(self._txt_time) or self._state ~= STORY_BTN_STATE.COUNTDOWN then
    return
  end
  UIUtil.set_text_by_id(self._txt_time, "ThemeSeason_UI_095", UIUtil.format_left_time(remain))
end

function M:_refresh_red_point()
  local is_open = self._state == STORY_BTN_STATE.OPEN
  if not_null(self._red_point) then
    local red_point_type = RedPointType.None
    if is_open then
      red_point_type = theme_season_module:get_story_red_point_type()
      if red_point_type == RedPointType.NewRp then
        red_point_type = RedPointType.None
      end
    end
    self._red_point:ShowRedPoint(red_point_type)
  end
  if not_null(self._img_new) then
    local show_new = is_open and theme_season_module:is_season_active() and theme_season_module:has_story_new_content()
    UIUtil.set_active(self._img_new, show_new)
  end
end

function M:_on_click()
  local state = theme_season_module:get_story_btn_state()
  if state == STORY_BTN_STATE.LOCKED then
    common_ui_module:show_mission_jump_dialog({
      theme_season_module.STORY_UNLOCK_TASK_ID
    })
  elseif state == STORY_BTN_STATE.COUNTDOWN then
    UIUtil.show_tips_by_text_id("ThemeSeason_UI_090")
  else
    theme_season_module:open_plot_page()
  end
end

return M
