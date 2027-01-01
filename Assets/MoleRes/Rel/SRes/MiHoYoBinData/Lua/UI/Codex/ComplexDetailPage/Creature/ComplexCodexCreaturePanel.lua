local M = G.Class("ComplexCodexCreaturePanel", G.ComplexCodexInfoPanelBase)
local base = G.ComplexCodexInfoPanelBase
local DetailTab = codex_module.CreatureDetailTab
local tab_state = {normal = 0, museum = 1}
local museum_state = {collected = 0, not_collected = 1}
local target_state = {not_set = 0, set = 1}

function M:init()
  base.init(self)
  self._current_tab = DetailTab.BasicInfo
  self._is_donated = false
  self._is_target_set = false
  self._is_refreshing_color_variant = false
  self._color_variant_change_callback = nil
end

function M:on_create()
  base.on_create(self)
  local tab_configs = {
    {
      tab_name = UIUtil.get_text_by_id("Codex_Tab_BasicInfo"),
      icon_path = "UISprite/Load/LayerIcon/Icon_Common_List_Dynamic"
    },
    {
      tab_name = UIUtil.get_text_by_id("Codex_Tab_PersonalRecord"),
      icon_path = "UISprite/Load/LayerIcon/Icon_Common_Personal_Dynamic"
    },
    {
      tab_name = UIUtil.get_text_by_id("Codex_Tab_Museum"),
      icon_path = "UISprite/Load/LayerIcon/Icon_Common_Popularization_Dynamic"
    }
  }
  self:_init_tabs(tab_configs, function(tab_index)
    self:_on_tab_selected(tab_index)
  end)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  self:_hide_icon_tips()
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, M._on_back_input)
end

function M:_on_back_input(action)
  if not_null(self._trans_icon_tips) and self._trans_icon_tips.gameObject.activeSelf then
    self:_hide_icon_tips()
    action.handled = true
    return
  end
  action.handled = false
end

function M:set_page_state_group_tab(state_group)
  self._page_state_group_tab = state_group
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_museum_info, pack(self, M._press_museum_info))
  if not_null(self._tog_target) then
    self:bind_callback(self._tog_target, pack(self, M._on_tog_target))
  end
  if not_null(self._tog_shiny) then
    self:bind_callback(self._tog_shiny, pack(self, M._on_tog_color_variant))
  end
end

function M:set_color_variant_change_callback(callback)
  self._color_variant_change_callback = callback
end

function M:_on_tog_color_variant(is_on)
  if self._is_refreshing_color_variant then
    return
  end
  if self._color_variant_change_callback then
    self._color_variant_change_callback(is_on)
  end
end

function M:_refresh_color_variant_toggle()
  local can_show = codex_module:can_preview_creature_color_variant(self.item_data)
  if not_null(self._trans_shiny_group) then
    UIUtil.set_active(self._trans_shiny_group, can_show)
  end
  if is_null(self._tog_shiny) then
    return
  end
  self._is_refreshing_color_variant = true
  local is_on = can_show and codex_module:is_creature_color_variant_enabled()
  if self._tog_shiny.SetIsOnWithoutNotify ~= nil then
    self._tog_shiny:SetIsOnWithoutNotify(is_on)
  else
    self._tog_shiny.isOn = is_on
  end
  self._is_refreshing_color_variant = false
end

function M:_press_museum_info()
  if self._is_donated then
    UIManagerInstance:open("UI/Codex/CodexInfoMuseumDialog", self.item_data)
  end
end

function M:_on_tog_target(is_on)
  if self._is_refreshing_target then
    return
  end
  if is_null(self.item_data) then
    return
  end
  local track_type = tracking_module.track_type.feature
  local source_type = tracking_module.data_source_type.none
  local tracking_id = self.item_data.IdCfg.id
  tracking_module:set_tracking_by_track_type(track_type, source_type, tracking_id, is_on, false)
  self._is_target_set = is_on
  self:_refresh_target_state()
end

function M:_refresh_target_state()
  if not_null(self._ui_state_target) then
    self._ui_state_target:SetState(self._is_target_set and target_state.set or target_state.not_set)
  end
end

function M:_init_target_state()
  if is_null(self.item_data) then
    return
  end
  local track_type = tracking_module.track_type.feature
  local source_type = tracking_module.data_source_type.none
  local tracking_id = self.item_data.IdCfg.id
  self._is_target_set = tracking_module:is_tracking_by_track_type(track_type, source_type, tracking_id)
  self:_refresh_target_state()
  if not_null(self._tog_target) then
    self._is_refreshing_target = true
    self._tog_target.isOn = self._is_target_set
    self._is_refreshing_target = false
  end
end

function M:add_layout_config()
  self._layout_config = {}
  self:_build_basic_info_layout()
end

function M:_on_tab_selected(tab_index)
  if not self._is_unlocked then
    return
  end
  self._current_tab = tab_index
  self:_select_tab(tab_index)
  local state_group_tab = self._state_group_tab or self._page_state_group_tab
  if not_null(state_group_tab) then
    local is_museum = tab_index == DetailTab.Museum
    state_group_tab:SetState(is_museum and tab_state.museum or tab_state.normal)
  end
  self:_hide_icon_tips()
  self:recycle_all()
  self._layout_config = {}
  self._components = {}
  local is_pr = tab_index == DetailTab.PersonalRecord
  UIUtil.set_active(self._txt_detail, not is_pr)
  if tab_index == DetailTab.BasicInfo then
    self:_set_description()
    self:_build_basic_info_layout()
  elseif tab_index == DetailTab.PersonalRecord then
    self:_build_personal_record_layout()
  elseif tab_index == DetailTab.Museum then
    self:_refresh_museum_tab()
    return
  end
  self:check_components()
  self:refresh_components()
  self:_bind_icon_click_callbacks()
end

function M:_is_basic_info_locked()
  return false
end

function M:_build_basic_info_layout()
  local is_info_locked = self:_is_basic_info_locked()
  local region_type = self:_resolve_info_display_type(self.item_data and self.item_data.RegionInfos, is_info_locked)
  table.insert(self._layout_config, {
    type = region_type,
    data_extractor = M._district_data_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.complex_text_info,
    data_extractor = M._area_data_extractor
  })
  local season_type = self:_resolve_info_display_type(self.item_data and self.item_data.SeasonInfos, is_info_locked)
  table.insert(self._layout_config, {
    type = season_type,
    data_extractor = M._season_data_extractor
  })
  local time_type = self:_resolve_info_display_type(self.item_data and self.item_data.TimeInfos, is_info_locked)
  table.insert(self._layout_config, {
    type = time_type,
    data_extractor = M._time_data_extractor
  })
  local weather_type = self:_resolve_info_display_type(self.item_data and self.item_data.WeatherInfos, is_info_locked)
  table.insert(self._layout_config, {
    type = weather_type,
    data_extractor = M._weather_data_extractor
  })
end

function M:_resolve_info_display_type(info_cfgs, is_locked)
  local count = info_cfgs and info_cfgs.Length or 0
  if count == 0 or is_locked then
    return codex_module.detail_item_type.complex_text_info
  end
  for i = 0, count - 1 do
    if info_cfgs[i].displayType == 1 then
      return codex_module.detail_item_type.complex_icon_info
    end
  end
  return codex_module.detail_item_type.complex_text_info
end

function M:_area_data_extractor(item_data)
  local is_locked = self:_is_basic_info_locked()
  local data = {
    title = UIUtil.get_text_by_id("Codex_Haunt"),
    detail = is_locked and codex_module.default_lock_info or codex_module:join_cs_strings(item_data.Areas),
    is_locked = is_locked
  }
  return true, data
end

function M:_district_data_extractor(item_data)
  local is_locked = self:_is_basic_info_locked()
  return self:_extract_creature_info(item_data.RegionInfos, "Codex_District", is_locked)
end

function M:_time_data_extractor(item_data)
  local is_locked = self:_is_basic_info_locked()
  return self:_extract_creature_info(item_data.TimeInfos, "Codex_Time", is_locked)
end

function M:_season_data_extractor(item_data)
  local is_locked = self:_is_basic_info_locked()
  return self:_extract_creature_info(item_data.SeasonInfos, "Codex_Season", is_locked)
end

function M:_weather_data_extractor(item_data)
  local is_locked = self:_is_basic_info_locked()
  return self:_extract_creature_info(item_data.WeatherInfos, "Codex_Weather", is_locked)
end

function M:_extract_creature_info(info_cfgs, title_text_id, is_locked)
  local count = info_cfgs and info_cfgs.Length or 0
  if count == 0 then
    return false, nil
  end
  local title = UIUtil.get_text_by_id(title_text_id)
  if is_locked then
    return true, {
      title = title,
      detail = codex_module.default_lock_info,
      is_locked = true
    }
  end
  local texts = {}
  local icons = {}
  local color_mods = {}
  local icon_details = {}
  local has_icon = false
  for i = 0, count - 1 do
    local cfg = info_cfgs[i]
    local display_text = cfg.DisplayText or ""
    if cfg.displayType == 1 and cfg.iconPath and cfg.iconPath ~= "" then
      has_icon = true
      table.insert(icons, cfg.iconPath)
      table.insert(color_mods, cfg.ColorMod)
      table.insert(icon_details, display_text)
    else
      table.insert(texts, display_text)
    end
  end
  if has_icon then
    local detail_parts = icon_details
    if 0 < #texts then
      detail_parts = {}
      for _, t in ipairs(icon_details) do
        table.insert(detail_parts, t)
      end
      for _, t in ipairs(texts) do
        table.insert(detail_parts, t)
      end
    end
    return true, {
      title = title,
      icons = icons,
      colorMods = color_mods,
      icon_details = icon_details,
      detail = codex_module:join_texts(detail_parts),
      is_locked = false
    }
  end
  return true, {
    title = title,
    detail = codex_module:join_texts(texts),
    is_locked = false
  }
end

function M:_build_personal_record_layout()
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.complex_text_info,
    data_extractor = M._first_obtain_time_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.complex_text_info,
    data_extractor = M._capture_count_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.complex_text_info,
    data_extractor = M._max_size_extractor
  })
  table.insert(self._layout_config, {
    type = codex_module.detail_item_type.complex_text_info,
    data_extractor = M._max_size_time_extractor
  })
end

function M:_first_obtain_time_extractor(item_data)
  local is_locked = not item_data.IsUnlocked
  local detail = codex_module.default_lock_info
  if not is_locked then
    local timestamp = item_data.ServerData.UnlockTime
    if timestamp and 0 < timestamp then
      local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(timestamp)
      detail = TextMapFormatUtil.FormatDateYMD(date_time)
    end
  end
  return true, {
    title = UIUtil.get_text_by_id("Codex_FirstObtainTime"),
    detail = detail,
    is_locked = is_locked
  }
end

function M:_capture_count_extractor(item_data)
  local is_locked = not item_data.IsUnlocked
  local detail = codex_module.default_lock_info
  if not is_locked then
    local count = item_data.ServerData.TotalObtainedCount or 0
    detail = TextMapFormatUtil.FormatInteger(count)
  end
  return true, {
    title = UIUtil.get_text_by_id("Codex_CaptureCount"),
    detail = detail,
    is_locked = is_locked
  }
end

function M:_max_size_extractor(item_data)
  local is_locked = not item_data.IsUnlocked
  local detail = codex_module.default_lock_info
  if not is_locked then
    local unit_text = UIUtil.get_text_by_id("Codex_SizeCM")
    detail = string.format("%s%s", TextMapFormatUtil.FormatDecimal(item_data.Size, 2), unit_text)
  end
  return true, {
    title = UIUtil.get_text_by_id("Codex_MaxSize"),
    detail = detail,
    is_locked = is_locked
  }
end

function M:_max_size_time_extractor(item_data)
  local is_locked = not item_data.IsUnlocked
  local detail = codex_module.default_lock_info
  if not is_locked then
    local timestamp = item_data.ServerData.Creature.CurrMaxSizeScaleTime
    if timestamp and 0 < timestamp then
      local date_time = TimeUtil.ChangeServerUtcTimeToServerLocalTime(timestamp)
      detail = TextMapFormatUtil.FormatDateYMD(date_time)
    end
  end
  return true, {
    title = UIUtil.get_text_by_id("Codex_MaxSizeTime"),
    detail = detail,
    is_locked = is_locked
  }
end

function M:_refresh_museum_tab()
  self._is_donated = self:_is_museum_available() and CsGalleryModuleUtil.HasDonated(self.item_data.IdCfg.id)
  if not_null(self._state_group_museum) then
    self._state_group_museum:SetState(self._is_donated and museum_state.collected or museum_state.not_collected)
  end
  if self._is_donated then
    local location_text = UIUtil.get_text_by_id("Codex_Museum") .. " — " .. self.item_data.DonationType
    if not_null(self._txt_museum_location) then
      UIUtil.set_text(self._txt_museum_location, location_text)
    end
    self:_set_full_description()
    local scientific_name = self.item_data.CodexCfg.scientificname
    local has_science = scientific_name ~= nil and scientific_name ~= ""
    if not_null(self._txt_museum_science) then
      UIUtil.set_active(self._txt_museum_science, has_science)
      if has_science then
        UIUtil.set_text_by_id(self._txt_museum_science, "Codex_ScientificName", scientific_name)
      end
    end
    if codex_module:is_creature_museum_new(self.item_data.IdCfg.id) then
      codex_module:record_creature_museum_viewed(self.item_data.IdCfg.id)
      self:_refresh_museum_tab_red_point()
    end
  else
    if not_null(self._txt_museum_emptystate) then
      UIUtil.set_text_by_id(self._txt_museum_emptystate, "Codex_NotIncludedTips")
    end
    UIUtil.set_active(self._txt_detail, false)
  end
  self:_init_target_state()
end

function M:refresh(item_data, sequence)
  self:_hide_icon_tips()
  base.refresh(self, item_data, sequence)
  self:_refresh_color_variant_toggle()
  self:_update_tab_visibility()
  self:_refresh_season_indicator()
  if self._is_unlocked then
    self:_set_type()
    self:_set_size()
    self:_set_score()
    self:_set_description()
    self:_set_museum_info()
    self:_refresh_museum_tab_red_point()
    self:_on_tab_selected(self._current_tab or DetailTab.BasicInfo)
  else
    self._current_tab = DetailTab.BasicInfo
    self:_select_tab(DetailTab.BasicInfo)
    local state_group_tab = self._state_group_tab or self._page_state_group_tab
    if not_null(state_group_tab) then
      state_group_tab:SetState(tab_state.normal)
    end
    UIUtil.set_active(self._btn_museum_info, false)
    UIUtil.set_text(self._txt_location, "")
    self:recycle_all()
    self._layout_config = {}
    self._components = {}
    self:_build_basic_info_layout()
    self:check_components()
    self:refresh_components()
    self:_bind_icon_click_callbacks()
  end
end

function M:_is_museum_available()
  return OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateMuseum)
end

function M:_refresh_season_indicator()
  local display = codex_module:get_item_season_display(self.item_data)
  local has_season = display ~= nil
  if not_null(self._trans_season) then
    UIUtil.set_active(self._trans_season, has_season)
  end
  if not has_season then
    return
  end
  if not_null(self._img_icon_season) and display.icon_path ~= "" then
    UIUtil.set_image(self._img_icon_season, display.icon_path, self:get_load_proxy())
  end
  if not_null(self._txt_title_season) then
    UIUtil.set_text(self._txt_title_season, display.tips or "")
  end
end

function M:_update_tab_visibility()
  local tabs = self._tab_items
  if not tabs then
    return
  end
  local museum_available = self:_is_museum_available()
  for _, tab_item in ipairs(tabs) do
    if tab_item._tab_index == DetailTab.Museum then
      UIUtil.set_active(tab_item.trans, self._is_unlocked and museum_available)
    elseif tab_item._tab_index == DetailTab.PersonalRecord then
      UIUtil.set_active(tab_item.trans, self._is_unlocked)
    end
  end
end

function M:_refresh_museum_tab_red_point()
  local tab_item = self._tab_items and self._tab_items[DetailTab.Museum + 1]
  if not tab_item then
    return
  end
  if codex_module:is_creature_museum_new(self.item_data.IdCfg.id) then
    tab_item:show_red_point(RedPointType.NewRp)
  else
    tab_item:show_red_point(RedPointType.None)
  end
end

function M:_set_type()
  self._ui_state_group_type:SetState(self.item_data.ItemCfg.rank)
  if self._is_unlocked then
    UIUtil.set_text(self._txt_type, codex_module:get_item_type_tag_name(nil, self.item_data.IdCfg))
  else
    UIUtil.set_text(self._txt_type, codex_module.default_lock_info)
  end
end

function M:_set_size()
  local unit_text = UIUtil.get_text_by_id("Codex_SizeCM")
  UIUtil.set_text(self._txt_num_size, string.format("%s - %s%s", TextMapFormatUtil.FormatDecimal(self.item_data.MinSize, 2), TextMapFormatUtil.FormatDecimal(self.item_data.MaxSize, 2), unit_text))
  if codex_module:has_creature_new_size(self.item_data.IdCfg.id) then
    self._red_point_size:ShowRedPoint(RedPointType.NewRp)
    codex_module:remove_creature_new_size(self.item_data.IdCfg.id)
  else
    self._red_point_size:ShowRedPoint(RedPointType.None)
  end
end

function M:_set_score()
  if is_null(self._txt_score) then
    return
  end
  local sub_type_ctrl = codex_module:get_sub_type_controller(self.item_data.Type, self.item_data.SubType)
  local sub_type_cfg = sub_type_ctrl and sub_type_ctrl:get_sub_type_cfg() or nil
  local tag = sub_type_cfg and sub_type_cfg.contenttag or nil
  local rank = self.item_data.ItemCfg.rank
  local creature = self.item_data.ServerData and self.item_data.ServerData.Creature or nil
  local max_stars = creature and creature.MaxStars or 0
  local score = codex_module:get_creature_star_score(tag, rank, max_stars)
  UIUtil.set_text_by_id(self._txt_score, "Codex_Detail_AddScore", score)
end

function M:_set_description()
  local desc = self.item_data.ItemCfg.itemdescribe
  UIUtil.set_text(self._txt_detail, desc)
end

function M:_set_full_description()
  local id = self.item_data.ItemCfg.id
  local codex_cfg = ExcelDataUtil.get_value(typeof(BCodexCfg), id)
  UIUtil.set_text(self._txt_detail, codex_cfg.codexdes)
end

function M:_set_museum_info()
  local museum_des = ""
  self._is_donated = self:_is_museum_available() and CsGalleryModuleUtil.HasDonated(self.item_data.IdCfg.id)
  if self._is_donated then
    museum_des = UIUtil.get_text_by_id("Codex_Museum") .. "——" .. self.item_data.DonationType
  else
  end
  UIUtil.set_active(self._btn_museum_info, self._is_donated)
  UIUtil.set_text(self._txt_location, museum_des)
end

function M:_bind_icon_click_callbacks()
  local icon_type = codex_module.detail_item_type.complex_icon_info
  for i, cfg in ipairs(self._layout_config) do
    if cfg.type == icon_type then
      local comp = self._components[i]
      if comp and comp.set_on_icon_click then
        comp:set_on_icon_click(function(anchor_trans, detail_text)
          self:_show_icon_tips(anchor_trans, detail_text)
        end)
      end
    end
  end
end

function M:_show_icon_tips(anchor_trans, text)
  if is_null(self._trans_icon_tips) or is_null(self._txt_tips) then
    return
  end
  if self._icon_tips_anchor == anchor_trans and self._trans_icon_tips.gameObject.activeSelf then
    self:_hide_icon_tips()
    return
  end
  self._icon_tips_anchor = anchor_trans
  UIUtil.set_text(self._txt_tips, text)
  UIUtil.set_active(self._trans_icon_tips, true)
  local screen_point = RectTransformUtility.WorldToScreenPoint(UIManagerInstance.ui_camera, anchor_trans.position)
  local success, local_pos = RectTransformUtility.ScreenPointToLocalPointInRectangle(self._trans_icon_tips.parent, Vector2(screen_point.x, screen_point.y), UIManagerInstance.ui_camera)
  if success then
    self._trans_icon_tips.anchoredPosition = local_pos
  end
end

function M:_hide_icon_tips()
  self._icon_tips_anchor = nil
  if not_null(self._trans_icon_tips) then
    UIUtil.set_active(self._trans_icon_tips, false)
  end
end

return M
