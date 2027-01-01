local M = G.Class("SettingPage", G.UIWindow)
local base = G.UIWindow
SettingPageUtils = require("UI/Setting/SettingPageUtils")
M.e_item_type = {
  text = 1,
  drop_down = 2,
  switch = 3,
  tree_switch = 4,
  button = 5,
  slider = 6,
  short_cut = 7,
  drop_down_language = 8,
  predownload = 9,
  drop_down_voice = 10
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Setting/SettingPage"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self._is_close = false
  self._gameplay_tab_index = 1
  self._graphics_tab_index = 2
  self._audio_tab_index = 3
  self._multi_lang_tab_index = 4
  self._account_tab_index = 5
  self._debug_tab_index = 6
  self._download_tab_index = 7
  self._predownload_item_type = M.e_item_type.predownload
  self._sub_title_text_id_by_tab_index = {
    [self._gameplay_tab_index] = "SETTING_PAGE_TAB_TITLE_GAMEPLAY",
    [self._graphics_tab_index] = "SETTING_PAGE_TAB_TITLE_GRAPHICS",
    [self._audio_tab_index] = "SETTING_PAGE_TAB_TITLE_AUDIO",
    [self._multi_lang_tab_index] = "SETTING_PAGE_TAB_TITLE_MULTI_LANG",
    [self._account_tab_index] = "SETTING_PAGE_TAB_TITLE_ACCOUNT",
    [self._debug_tab_index] = "SETTING_PAGE_TAB_TITLE_DEBUG"
  }
  self._select_tab_index = 1
  local gameplay_tbl = require("UI/Setting/SettingPageGameplay")
  local graphics_tbl = require("UI/Setting/SettingPageGraphics")
  local audio_tbl = require("UI/Setting/SettingPageAudio")
  local multi_lang_tbl = require("UI/Setting/SettingPageMultiLang")
  local account_tbl = require("UI/Setting/SettingPageAccount")
  local debug_tbl = require("UI/Setting/SettingPageDebug")
  local download_tbl = require("UI/Setting/SettingPageDownload")
  local voice_tbl = require("UI/Setting/SettingPageVoice")
  local detail_tbl = require("UI/Setting/SettingPageDetail")
  table.merge(self, gameplay_tbl)
  table.merge(self, graphics_tbl)
  table.merge(self, audio_tbl)
  table.merge(self, multi_lang_tbl)
  table.merge(self, account_tbl)
  table.merge(self, debug_tbl)
  table.merge(self, download_tbl)
  table.merge(self, voice_tbl)
  table.merge(self, detail_tbl)
end

function M:on_create()
  base.on_create(self)
  self._tab_toggle_tbl = {}
  table.insert(self._tab_toggle_tbl, self._toggle_gameplay)
  table.insert(self._tab_toggle_tbl, self._toggle_graphics)
  table.insert(self._tab_toggle_tbl, self._toggle_audio)
  table.insert(self._tab_toggle_tbl, self._toggle_multilang)
  table.insert(self._tab_toggle_tbl, self._toggle_account)
  table.insert(self._tab_toggle_tbl, self._toggle_debug)
  table.insert(self._tab_toggle_tbl, self._toggle_download)
  self:_add_btn_listener()
  CsSettingManagerUtil.GameplaySettingsModule:InitConfig()
  self._using_items = {}
  self._setting_entry_items = {}
  self:set_ui_culling(self.rect_trans, 2)
end

function M:on_enable()
  base.on_enable(self)
  self._quality_setting_dirty = false
  self.item_type_prefab = {}
  self.item_type_prefab[M.e_item_type.text] = self._text_item
  self.item_type_prefab[M.e_item_type.drop_down] = self._drop_down_item
  self.item_type_prefab[M.e_item_type.switch] = self._toggle_item
  self.item_type_prefab[M.e_item_type.tree_switch] = self._tree_switch_item
  self.item_type_prefab[M.e_item_type.button] = self._btn_item
  self.item_type_prefab[M.e_item_type.slider] = self._slider_item
  self.item_type_prefab[M.e_item_type.short_cut] = self._item_shortcut
  self.item_type_prefab[M.e_item_type.drop_down_language] = self._drop_down_item_language_options
  self.item_type_prefab[M.e_item_type.predownload] = self._item_predownload
  self.item_type_prefab[M.e_item_type.drop_down_voice] = self._drop_down_item_voice
  self._is_close = false
  self:_refresh_view()
end

function M:exit_anim_call_back()
  base.exit_anim_call_back(self)
  UINavigatorIns.visible_phone_page(true)
end

function M:on_disable()
  base.on_disable(self)
  CsSettingManagerUtil.UploadSaveData()
  if self._quality_setting_dirty then
    local graphics_module = CsSettingManagerUtil.graphics
    if not is_null(graphics_module) then
      graphics_module:ReportGraphicsAudioQualitySettings()
    end
    self._quality_setting_dirty = false
  end
end

function M:_mark_quality_setting_dirty(entry_type)
  local type = CS.miHoYo.HYG.ESettingEntryType
  if entry_type == type.GraphicsGrade or entry_type == type.GraphicsStyle or entry_type == type.TargetFrameRate or entry_type == type.RenderScale or entry_type == type.AntiAliasing or entry_type == type.ShadowQuality or entry_type == type.EffectQuality or entry_type == type.SceneDetailQuality or entry_type == type.TextureQuality or entry_type == type.StreetMarketCrowdDensity or entry_type == type.MainLandCrowdDensity or entry_type == type.ReflectionSwitch or entry_type == type.BloomSwitch or entry_type == type.DOF or entry_type == type.PostProcessQuality or entry_type == type.AnisotropicFiltering or entry_type == type.UIIndent or entry_type == type.AudioQuality then
    self._quality_setting_dirty = true
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.onUpdateDownloadingUI, pack(self, self._on_downloading_ui_update))
  self:add_evt_listener(EventID.OnChatPermissionChanged, pack(self, self._on_chat_permission_changed))
  self:add_evt_listener(EventID.Setting.OnSettingChangeToCustomForLua, pack(self, self._on_setting_change_to_custom))
  self:add_evt_listener(EventID.Setting.OnHealthStepCountEnabledChanged, pack(self, self._on_health_step_count_enabled_changed))
end

function M:_on_chat_permission_changed()
  if self._select_tab_index == self._account_tab_index then
    self:_refresh_account()
  end
end

function M:_on_health_step_count_enabled_changed()
  if self._select_tab_index == self._account_tab_index then
    self:_refresh_account()
  end
end

function M:_on_setting_change_to_custom(_)
  local graph_grade_item = self._setting_entry_items[ESettingEntryType.GraphicsGrade]
  if is_null(graph_grade_item) or is_null(self._graphics_setting_data) then
    return
  end
  local graph_grade_entry = self._graphics_setting_data.PlayerSettings:GetEntry(ESettingEntryType.GraphicsGrade)
  if is_null(graph_grade_entry) then
    return
  end
  local drop_down = UIUtil.find_cmpt(graph_grade_item.transform, "Contral/Dropdown", typeof(Dropdown))
  if is_null(drop_down) then
    return
  end
  drop_down:ClearOptions()
  local options = SettingPageUtils.s_get_entry_options(graph_grade_entry)
  for _, option in ipairs(options) do
    self:_add_drop_item(drop_down, option)
  end
  local option_count = graph_grade_entry.displayData.availableOptions.Count
  if 0 < option_count then
    local cur_index = self._graphics_setting_data:GetEffectiveDisplayValueInt(ESettingEntryType.GraphicsGrade)
    cur_index = math.min(math.max(cur_index, 0), option_count - 1)
    drop_down:SetValueWithoutNotify(cur_index)
    drop_down:RefreshShownValue()
  end
end

function M:_on_downloading_ui_update(msg)
  self:_on_dl_progress_update(msg)
  self:_on_voice_dl_progress_update(msg)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Back, M._on_back)
end

function M:_on_back(action)
  local is_handled = self._navi_group:OnAction(action.type, action.event_type)
  if is_handled then
    return
  end
  self:_on_btn_close_click()
end

function M:_navi_right(action)
  self._navi_group:OnAction(action.type, action.event_type)
end

function M:_navi_left(action)
  self._navi_group:OnAction(action.type, action.event_type)
end

function M:_top_right()
  self._top_toggle_navi_group:TryMove(NaviDir.Right)
end

function M:_top_left()
  self._top_toggle_navi_group:TryMove(NaviDir.Left)
end

function M:_list_move(action)
  local dir = InputActionUtil.get_direction(action)
  self._navi_group:TryMove(dir)
end

function M:_submit()
  self._navi_group:Submit()
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  for k, v in pairs(self._tab_toggle_tbl) do
    local toggle = v
    print("================================== bind toggle:")
    self:bind_callback(toggle, function(is_on)
      if not is_on then
        return
      end
      self._select_tab_index = k
      self:_refresh_content()
    end)
  end
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:on_destroy()
  base.on_destroy(self)
  self._using_items = {}
  self._setting_entry_items = {}
end

function M:_refresh_view()
  self:_refresh_tab()
end

function M:_refresh_tab()
  local is_download_tab_available = self:_is_download_tab_available()
  if self._select_tab_index == self._download_tab_index and not is_download_tab_available then
    self._select_tab_index = self._gameplay_tab_index
  end
  local index = 1
  for k, v in pairs(self._tab_toggle_tbl) do
    local toggle = v
    if self._select_tab_index == index then
      toggle.isOn = false
      toggle.isOn = true
    end
    index = index + 1
  end
  UIUtil.set_active(self._tab_toggle_tbl[self._debug_tab_index].transform.gameObject, ApplicationUtil.IsDebugMode())
  if self._tab_toggle_tbl[self._download_tab_index] then
    UIUtil.set_active(self._tab_toggle_tbl[self._download_tab_index].transform.gameObject, is_download_tab_available)
  end
end

function M:_is_download_tab_available()
  if not CsDownloadManagerUtil.HasPreDownloadInfo() then
    return false
  end
  local extra_data = self:get_extra_data()
  if extra_data and extra_data.is_login_page then
    return true
  end
  return CsDownloadManagerUtil.IsInGamePreDownloadEnabled()
end

function M:_refresh_sub_title()
  local text_id = self._sub_title_text_id_by_tab_index[self._select_tab_index]
  if not string.is_valid(text_id) or is_null(self._sub_title) then
    return
  end
  UIUtil.set_text_by_id(self._sub_title, text_id)
end

function M:_refresh_content()
  self:_refresh_sub_title()
  if self._select_tab_index == self._gameplay_tab_index then
    self:_refresh_gameplay_settings()
  elseif self._select_tab_index == self._graphics_tab_index then
    self:_refresh_graphics_settings()
  elseif self._select_tab_index == self._audio_tab_index then
    self:_refresh_audio()
  elseif self._select_tab_index == self._multi_lang_tab_index then
    self:_refresh_localization()
  elseif self._select_tab_index == self._account_tab_index then
    self:_refresh_account()
  elseif self._select_tab_index == self._debug_tab_index then
    self:_refresh_debug()
  elseif self._select_tab_index == self._download_tab_index then
    self:_refresh_download()
  end
  self._scroll_list_navi:ResetToStart()
  self._scroll_list:SetScrollProgress(0)
end

function M:_add_drop_item(drop_down, item)
  local drop_item = Dropdown.OptionData()
  drop_item.text = item
  drop_down.options:Add(drop_item)
end

function M:_get_item_by_type(item_type, parent_trans, go_name)
  local target_prefab = self.item_type_prefab[item_type]
  if is_null(target_prefab) then
    return nil
  end
  local go_ins = UIUtil.load_prefab_set_parent(target_prefab, parent_trans, go_name)
  local special_type_using_items = self._using_items[item_type]
  if is_null(special_type_using_items) then
    self._using_items[item_type] = {}
    special_type_using_items = self._using_items[item_type]
  end
  table.insert(special_type_using_items, go_ins)
  return go_ins
end

function M:_set_setting_control_interactable(cmpt, enabled)
  if is_null(cmpt) then
    return
  end
  cmpt.interactable = enabled ~= false
end

function M:_refresh_entity(setting_entry)
  if not setting_entry:CanVisible() then
    return
  end
  local show_name = setting_entry.descTextMapContent
  local go_name = show_name
  local has_value, cur_value = CsSettingManagerUtil.GetEntryDataIncludeDefault(setting_entry.entryType)
  if setting_entry.entryType == CS.miHoYo.HYG.ESettingEntryType.VoiceLanguage then
    self:_refresh_voice_drop_down_entry(setting_entry, show_name, cur_value)
    self._scroll_list:BuildNaviListDeferred()
    return
  end
  local display_type = setting_entry.displayData:GetDisplayType()
  if EEntryDisplay.Text == display_type then
    self:_refresh_text_item(self._content_trans, go_name, setting_entry.displayData.TextMapContent)
  elseif EEntryDisplay.DropDown == display_type then
    local is_chat_range = setting_entry.entryType == CS.miHoYo.HYG.ESettingEntryType.PrivacyChatMessageRange
    local force_include
    if is_chat_range then
      cur_value = tonumber(cur_value) or ChatMessageRangeType.Everyone
      cur_value = setting_entry:ClampDisplayValue(cur_value)
      force_include = cur_value
    end
    local drop_down_options, option_values = SettingPageUtils.s_get_entry_options(setting_entry, force_include)
    local drop_down_item_type = M.e_item_type.drop_down
    if setting_entry.entryType == CS.miHoYo.HYG.ESettingEntryType.Language then
      drop_down_item_type = M.e_item_type.drop_down_language
    end
    local cur_index = cur_value
    local can_select_option
    if is_chat_range then
      cur_index = 0
      local matched = false
      if option_values ~= nil then
        for i, v in ipairs(option_values) do
          if v == cur_value then
            cur_index = i - 1
            matched = true
            break
          end
        end
      end
      if not matched then
        Logger.LogWarning("SettingPage: chat range value not in options, value = " .. tostring(cur_value))
      end
      
      function can_select_option(in_index)
        local in_value = in_index
        if option_values ~= nil then
          in_value = option_values[in_index + 1]
        end
        return setting_entry:CanSelectOption(in_value)
      end
    end
    local drop_down_go = self:_refresh_drop_down_item(self._content_trans, drop_down_item_type, go_name, show_name, drop_down_options, cur_index, function(in_index)
      local in_value = in_index
      if is_chat_range and option_values ~= nil then
        in_value = option_values[in_index + 1]
      end
      self:_apply_setting_entry(setting_entry, in_value)
      if setting_entry.entryType == CS.miHoYo.HYG.ESettingEntryType.RenderResolution then
        UIManagerInstance:set_ui_culling(self._trans_ui_culling, self._fix_scale_ui_culling, self.guid)
      end
      if setting_entry.entryType == CS.miHoYo.HYG.ESettingEntryType.Language then
        self:_refresh_localization()
      end
    end, can_select_option, setting_entry:CanEnable())
    if drop_down_item_type == M.e_item_type.drop_down then
      self:_bind_setting_detail_button(drop_down_go, setting_entry)
    end
  elseif EEntryDisplay.Switch == display_type then
    local switch_on = setting_entry:ClampDisplaySwitch(cur_value and true or false)
    local switch_go = self:_refresh_switch_item(self._content_trans, go_name, show_name, switch_on, function(in_value)
      self:_apply_setting_entry(setting_entry, in_value)
    end, function(in_value)
      return setting_entry:CanSwitchTo(in_value)
    end, setting_entry:CanEnable())
    self:_bind_setting_detail_button(switch_go, setting_entry)
  elseif EEntryDisplay.TreeView == display_type then
  elseif EEntryDisplay.Button == display_type then
    local btn_name = UIUtil.get_text_by_id(setting_entry.displayData.buttonDescTextId.value)
    self:_refresh_button_item(self._content_trans, go_name, show_name, btn_name, function(in_value)
      self:_apply_setting_entry(setting_entry, in_value)
    end, setting_entry:CanEnable())
  elseif EEntryDisplay.Slider == display_type then
    local slider_go = self:_refresh_slider_item(self._content_trans, go_name, show_name, cur_value, setting_entry.displayData.min.value, setting_entry.displayData.max.value, setting_entry.displayData.interval.value, function(in_value)
      self:_apply_setting_entry(setting_entry, in_value)
    end, setting_entry.displayData.showFormat.value, setting_entry:CanEnable())
    self:_bind_setting_detail_button(slider_go, setting_entry)
  elseif EEntryDisplay.ShortCut == display_type then
    self:_refresh_short_cut_item(self._content_trans, go_name, show_name, setting_entry.displayData.KeyMouseTip.value, setting_entry.displayData.JoyPadKeyTip.value, function()
      self:_apply_setting_entry(setting_entry)
      if setting_entry.entryType == CS.miHoYo.HYG.ESettingEntryType.KeyRemapping then
        UIUtil.show_tips_by_text_id("KeyRemappingNotSupportYet")
      end
    end, setting_entry:CanEnable())
  end
  self._scroll_list:BuildNaviListDeferred()
end

function M:_apply_setting_entry(in_setting_entry, in_value)
  if is_null(in_setting_entry) then
    return
  end
  if not in_setting_entry:CanEnable() then
    return
  end
  if in_setting_entry.entryType == CS.miHoYo.HYG.ESettingEntryType.GetHealthStepCount then
    red_point_module:record(red_point_module.red_point_type.lemi_footprint_health_step_authorization_requested)
  end
  in_setting_entry:Apply(in_value)
  local save_after_apply = in_setting_entry:SaveAfterApply()
  if save_after_apply then
    CsSettingManagerUtil.SetEntryData(in_setting_entry.entryType, in_value)
    CsSettingManagerUtil.Save()
  end
  if in_setting_entry.entryType == CS.miHoYo.HYG.ESettingEntryType.AudioQuality then
    self:_mark_quality_setting_dirty(in_setting_entry.entryType)
  end
  if not is_null(in_setting_entry.displayData) then
    local parent_display_type = in_setting_entry.displayData:GetDisplayType()
    if save_after_apply and (parent_display_type == EEntryDisplay.Switch or parent_display_type == EEntryDisplay.DropDown) then
      self:_refresh_content()
    end
  end
end

function M:_refresh_text_item(parent_trans, go_name, show_text)
  if is_null(parent_trans) then
    return
  end
  local text_item_go = self:_get_item_by_type(M.e_item_type.text, parent_trans, go_name)
  if text_item_go == nil then
    return
  end
  local name_trans = text_item_go.transform
  local has_loc = not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(TextEx))) or not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(MonoLocalizedText)))
  if not is_null(show_text) and show_text.textId ~= nil and string.is_valid(show_text.textId) and has_loc then
    UIUtil.set_text_by_id(name_trans, show_text.textId)
  elseif not is_null(show_text) and show_text.ToStringExplicit ~= nil then
    UIUtil.set_text(name_trans, show_text:ToStringExplicit())
  elseif string.is_valid(show_text) then
    UIUtil.set_text(name_trans, show_text)
  else
    UIUtil.set_text(name_trans, go_name)
  end
end

function M:_refresh_drop_down_item(parent_trans, item_type, go_name, show_name, drop_down_options, cur_index, call_back_pack, can_select_option, enabled)
  if is_null(parent_trans) then
    return
  end
  local drop_down_go = self:_get_item_by_type(item_type, parent_trans, show_name)
  if drop_down_go == nil then
    return
  end
  local drop_down_trans = drop_down_go.transform
  local name_trans = UIUtil.find_trans(drop_down_trans, "Name")
  local has_loc = not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(TextEx))) or not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(MonoLocalizedText)))
  if not is_null(show_name) and show_name.textId ~= nil and string.is_valid(show_name.textId) and has_loc then
    UIUtil.set_text_by_id(name_trans, show_name.textId)
  elseif not is_null(show_name) and show_name.ToStringExplicit ~= nil then
    UIUtil.set_text(name_trans, show_name:ToStringExplicit())
  else
    UIUtil.set_text(name_trans, show_name)
  end
  local drop_down_cmpt = UIUtil.find_cmpt(drop_down_trans, "Contral/Dropdown", typeof(Dropdown))
  if is_null(drop_down_cmpt) then
    return
  end
  drop_down_cmpt:ClearOptions()
  if drop_down_options ~= nil then
    for _, v in ipairs(drop_down_options) do
      self:_add_drop_item(drop_down_cmpt, v)
    end
  end
  drop_down_cmpt.value = cur_index
  drop_down_cmpt:RefreshShownValue()
  self:_set_setting_control_interactable(drop_down_cmpt, enabled)
  if can_select_option == nil then
    self:bind_callback(drop_down_cmpt, call_back_pack)
    return drop_down_go
  end
  local is_reverting = false
  self:bind_callback(drop_down_cmpt, function(value)
    if is_reverting then
      return
    end
    local can_select, blocked_tip = can_select_option(value)
    if can_select then
      cur_index = value
      call_back_pack(value)
      return
    end
    if string.is_valid(blocked_tip) then
      UIUtil.show_tips_by_text_id(blocked_tip)
    end
    is_reverting = true
    drop_down_cmpt.value = cur_index
    drop_down_cmpt:RefreshShownValue()
    is_reverting = false
  end)
  return drop_down_go
end

function M:_refresh_switch_item(parent_trans, go_name, show_name, is_on, call_back_pack, can_switch_to, enabled)
  if is_null(parent_trans) then
    return
  end
  local toggle_item_go = self:_get_item_by_type(M.e_item_type.switch, parent_trans, show_name)
  if toggle_item_go == nil then
    return
  end
  local toggle_item_trans = toggle_item_go.transform
  local name_trans = UIUtil.find_trans(toggle_item_trans, "Name")
  local has_loc = not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(TextEx))) or not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(MonoLocalizedText)))
  if not is_null(show_name) and show_name.textId ~= nil and string.is_valid(show_name.textId) and has_loc then
    UIUtil.set_text_by_id(name_trans, show_name.textId)
  elseif not is_null(show_name) and show_name.ToStringExplicit ~= nil then
    UIUtil.set_text(name_trans, show_name:ToStringExplicit())
  else
    UIUtil.set_text(name_trans, show_name)
  end
  local toggle = UIUtil.find_toggle_ex(toggle_item_trans, "Contral/Toggle")
  if is_null(toggle) then
    return
  end
  if is_on then
    toggle.isOn = true
  else
    toggle.isOn = false
  end
  self:_set_setting_control_interactable(toggle, enabled)
  if can_switch_to == nil then
    self:bind_callback(toggle, function(is_on)
      call_back_pack(is_on)
    end)
    return toggle_item_go
  end
  local cur_on = is_on and true or false
  self:bind_callback(toggle, function(new_on)
    local can_switch, blocked_tip = can_switch_to(new_on)
    if can_switch then
      cur_on = new_on and true or false
      call_back_pack(new_on)
      return
    end
    if string.is_valid(blocked_tip) then
      UIUtil.show_tips_by_text_id(blocked_tip)
    end
    toggle:SetIsOnWithoutNotify(cur_on)
  end)
  return toggle_item_go
end

function M:_refresh_tree_switch_item(parent_trans, go_name, show_name, is_on, call_back_pack)
  if is_null(parent_trans) then
    return
  end
  local tree_switch_item_go = self:_get_item_by_type(M.e_item_type.tree_switch, parent_trans, show_name)
  if tree_switch_item_go == nil then
    return
  end
  local tree_switch_item_trans = tree_switch_item_go.transform
  local name_trans = UIUtil.find_trans(tree_switch_item_trans, "Name")
  local has_loc = not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(TextEx))) or not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(MonoLocalizedText)))
  if not is_null(show_name) and show_name.textId ~= nil and string.is_valid(show_name.textId) and has_loc then
    UIUtil.set_text_by_id(name_trans, show_name.textId)
  elseif not is_null(show_name) and show_name.ToStringExplicit ~= nil then
    UIUtil.set_text(name_trans, show_name:ToStringExplicit())
  else
    UIUtil.set_text(name_trans, show_name)
  end
  local toggle = UIUtil.find_toggle_ex(tree_switch_item_trans, "Toggle")
  toggle.isOn = is_on
  self:bind_callback(toggle, call_back_pack)
end

function M:_refresh_button_item(parent_trans, go_name, show_name, btn_name, call_back_pack, enabled)
  if is_null(parent_trans) then
    return
  end
  local btn_item_go = self:_get_item_by_type(M.e_item_type.button, parent_trans, show_name)
  if btn_item_go == nil then
    return
  end
  local btn_item_trans = btn_item_go.transform
  local name_trans = UIUtil.find_trans(btn_item_trans, "Name")
  local has_loc = not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(TextEx))) or not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(MonoLocalizedText)))
  if not is_null(show_name) and show_name.textId ~= nil and string.is_valid(show_name.textId) and has_loc then
    UIUtil.set_text_by_id(name_trans, show_name.textId)
  elseif not is_null(show_name) and show_name.ToStringExplicit ~= nil then
    UIUtil.set_text(name_trans, show_name:ToStringExplicit())
  else
    UIUtil.set_text(name_trans, show_name)
  end
  UIUtil.set_text(UIUtil.find_trans(btn_item_trans, "Contral/Button/Text"), btn_name)
  local btn = UIUtil.find_button_ex(btn_item_trans, "Contral/Button")
  self:_set_setting_control_interactable(btn, enabled)
  self:bind_callback(btn, call_back_pack)
end

function M:_refresh_slider_item(parent_trans, go_name, show_name, cur_value, min_value, max_value, interval, call_back_pack, show_format, enabled)
  if is_null(show_format) then
    show_format = "%d"
  end
  if is_null(parent_trans) then
    return
  end
  local slider_item_go = self:_get_item_by_type(M.e_item_type.slider, parent_trans, show_name)
  if slider_item_go == nil then
    return
  end
  local slider_item_trans = slider_item_go.transform
  local name_trans = UIUtil.find_trans(slider_item_trans, "Name")
  local has_loc = not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(TextEx))) or not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(MonoLocalizedText)))
  if not is_null(show_name) and show_name.textId ~= nil and string.is_valid(show_name.textId) and has_loc then
    UIUtil.set_text_by_id(name_trans, show_name.textId)
  elseif not is_null(show_name) and show_name.ToStringExplicit ~= nil then
    UIUtil.set_text(name_trans, show_name:ToStringExplicit())
  else
    UIUtil.set_text(name_trans, show_name)
  end
  local slider = UIUtil.find_slider(slider_item_trans, "Contral/Slider")
  slider.minValue = min_value
  slider.maxValue = max_value
  slider.value = cur_value
  self:_set_setting_control_interactable(slider, enabled)
  if 0 < interval then
    slider.naviStep = interval
  end
  local num_text = UIUtil.find_text(slider_item_trans, "Contral/Slider/Num/Text")
  if show_format == "%d" then
    num_text.text = string.format(show_format, math.floor(slider.value))
  else
    num_text.text = string.format(show_format, slider.value)
  end
  self:bind_callback(slider, function()
    if 0 < interval then
      slider.value = math.floor(slider.value / interval) * interval
    end
    if not is_null(call_back_pack) then
      call_back_pack(slider.value)
    end
    if show_format == "%d" then
      num_text.text = string.format(show_format, math.floor(slider.value))
    else
      num_text.text = string.format(show_format, slider.value)
    end
  end)
  return slider_item_go
end

function M:_refresh_short_cut_item(parent_trans, go_name, show_name, key_mouse_tip, joy_pad_key_tip, call_back_pack, enabled)
  if is_null(parent_trans) then
    return
  end
  local short_cut_item_go = self:_get_item_by_type(M.e_item_type.short_cut, parent_trans, show_name)
  if short_cut_item_go == nil then
    return
  end
  local short_cut_item_trans = short_cut_item_go.transform
  local name_trans = UIUtil.find_trans(short_cut_item_trans, "Name")
  local has_loc = not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(TextEx))) or not is_null(UIUtil.find_cmpt(name_trans, nil, typeof(MonoLocalizedText)))
  if not is_null(show_name) and show_name.textId ~= nil and string.is_valid(show_name.textId) and has_loc then
    UIUtil.set_text_by_id(name_trans, show_name.textId)
  elseif not is_null(show_name) and show_name.ToStringExplicit ~= nil then
    UIUtil.set_text(name_trans, show_name:ToStringExplicit())
  else
    UIUtil.set_text(name_trans, show_name)
  end
  local btn = UIUtil.find_button_ex(short_cut_item_trans, "Contral/Button")
  self:_set_setting_control_interactable(btn, enabled)
  self:bind_callback(btn, call_back_pack)
  local mono_short_cut = UIUtil.find_cmpt(short_cut_item_trans, "Contral/ShortCutInfo", typeof(MonoShortCut))
  if mono_short_cut ~= nil then
    mono_short_cut.keyMouseTip = key_mouse_tip
    mono_short_cut.joyPadKeyTip = joy_pad_key_tip
    mono_short_cut:RefreshShortCut()
  end
end

function M:_reset_content()
  self._setting_entry_items = {}
  for item_type, special_type_using_items in pairs(self._using_items) do
    if not is_null(special_type_using_items) then
      for _, item_go in pairs(special_type_using_items) do
        local item_trans = item_go.transform
        if item_type == M.e_item_type.button then
          local btn = UIUtil.find_trans(item_trans, "Contral/Button")
          btn:DOKill(true)
        end
        if item_type == M.e_item_type.switch then
          local toggle = UIUtil.find_toggle_ex(item_trans, "Contral/Toggle")
          if not is_null(toggle) then
            toggle.transform:DOKill(true)
          end
        end
        if item_type == M.e_item_type.tree_switch then
          local toggle = UIUtil.find_trans(item_trans, "Toggle")
          toggle:DOKill(true)
        end
      end
    end
    self._using_items[item_type] = {}
  end
  UIUtil.remove_all_child(self._content_trans)
end

return M
