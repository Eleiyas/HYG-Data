local M = G.Class("LittleCornerJoinEventPage", G.UIWindow)
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local ANIM_TRIGGERS = {
  "lift",
  "down",
  "downed",
  "lifted"
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LittleCorner/LittleCornerJoinEventPage"
  self.config.type = EUIType.Page
  self._daily_event_panel = nil
  self._open_source = 0
  self._tab_category = nil
  self._img_bg_dynamic = nil
  self._default_bg_sprite = nil
  self._cur_poster_path = nil
  self._img_solid_dynamic = nil
  self._cur_bg_color = nil
  self._animator = nil
  self._btn_trigger = nil
  self._is_list_shown = false
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self:_add_ui_listener()
  self._coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item, {
    coin_id = back_bag_module.coin_type.little_corner_jelly,
    auto_update = true
  })
  self._coin_view:set_active(false)
  if not_null(self._img_bg_dynamic) then
    self._default_bg_sprite = self._img_bg_dynamic.sprite
  end
end

function M:on_open()
  local extra_data = self:get_extra_data()
  if extra_data then
    self._open_source = extra_data.source or 0
    self._tab_category = extra_data.tab_category
  end
  base.on_open(self)
end

function M:on_enable()
  base.on_enable(self)
  self:_set_list_shown(self._is_list_shown, false)
  self:_show_daily_event_panel()
  self:_refresh_poster()
  self:_apply_tab_category()
  self:_report_page_reach()
  little_corner_module:try_show_creator_level_up_dialog()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  base.on_close(self)
  self._is_list_shown = false
end

function M:on_destroy()
  base.on_destroy(self)
  CsLittleCornerModuleUtil.UnloadPhotoTextures()
end

function M:register_events()
  base.register_events(self)
  
  local function refresh_poster()
    self:_refresh_poster()
  end
  
  self:add_evt_listener(EventID.OnActivityListChanged, refresh_poster)
  self:add_evt_listener(EventID.OnActivityDataAdded, refresh_poster)
  self:add_evt_listener(EventID.OnActivityRemoved, refresh_poster)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close_01, pack(self, M._close_page))
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close_01)
  self:bind_callback(self._btn_info_dark_lv2, pack(self, M._on_btn_info_dark_lv2_click))
  self:bind_callback(self._btn_play, pack(self, M._on_btn_play_click))
  if little_corner_module.is_list_lift_anim_enabled then
    self:bind_callback(self._btn_trigger, pack(self, M._on_btn_trigger_click))
  end
end

function M:_close_page()
  self:close_self()
end

function M:_on_btn_info_dark_lv2_click()
  common_ui_module:show_introduction_dialog(common_ui_module.introduction_dialog_type.little_corner)
end

function M:_on_btn_play_click()
  UIManagerInstance:open("UI/CommonUI/VideoPreviewDialog", {
    video_cfg_id = little_corner_module.video_play_id,
    is_loop = true,
    auto_play = true,
    title = UIUtil.get_text_by_id("LittleCorner_UI_Video_Title"),
    desc = UIUtil.get_text_by_id("LittleCorner_UI_Video_Desc")
  })
end

function M:_on_btn_trigger_click()
  if self._is_list_shown then
    return
  end
  self:_set_list_shown(true, true)
end

function M:take_tab_category()
  local category = self._tab_category
  self._tab_category = nil
  return category
end

function M:on_post_list_reach_top()
  if not little_corner_module.is_list_lift_anim_enabled or not self._is_list_shown then
    return
  end
  self:_set_list_shown(false, true)
end

function M:_set_list_shown(is_shown, play_anim)
  if not little_corner_module.is_list_lift_anim_enabled then
    is_shown = true
    play_anim = false
  end
  self._is_list_shown = is_shown
  if is_null(self._animator) or not self._animator.gameObject.activeInHierarchy then
    return
  end
  for _, trigger in ipairs(ANIM_TRIGGERS) do
    self._animator:ResetTrigger(trigger)
  end
  local trigger
  if is_shown then
    trigger = play_anim and "lift" or "lifted"
  else
    trigger = play_anim and "down" or "downed"
  end
  self._animator:SetTrigger(trigger)
end

function M:_apply_tab_category()
  if self._tab_category == nil or self._daily_event_panel == nil then
    return
  end
  self._daily_event_panel:select_tab_by_category(self:take_tab_category())
end

function M:_refresh_poster()
  local poster, bg_color = little_corner_module:get_poster()
  self:_set_poster_image(poster)
  self:_set_poster_bg_color(bg_color)
end

function M:_set_poster_image(poster)
  if is_null(self._img_bg_dynamic) or poster == self._cur_poster_path then
    return
  end
  self._cur_poster_path = poster
  if poster then
    UIUtil.set_image(self._img_bg_dynamic, poster, self:get_load_proxy())
  elseif self._default_bg_sprite then
    UIUtil.set_image(self._img_bg_dynamic, self._default_bg_sprite)
  end
end

function M:_set_poster_bg_color(bg_color)
  if is_null(self._img_solid_dynamic) or bg_color == nil or bg_color == self._cur_bg_color then
    return
  end
  self._cur_bg_color = bg_color
  UIUtil.set_image_color(self._img_solid_dynamic, bg_color)
end

function M:_show_daily_event_panel()
  UIUtil.set_active(self._trans_daily_content, true)
  if self._daily_event_panel == nil then
    local panel_class = "UI/LittleCorner/LittleCornerDailyEvenSubPanel"
    self._daily_event_panel = self:add_panel(panel_class, self._trans_daily_content)
  end
end

function M:_report_page_reach()
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.little_corner_page_reach, "little_corner_page_reach", {
    page_id = 1,
    source = self._open_source
  })
end

return M
