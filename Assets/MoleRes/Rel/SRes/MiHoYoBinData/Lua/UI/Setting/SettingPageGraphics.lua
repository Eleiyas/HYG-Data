local M = {}

function M:_refresh_graphics_settings()
  self:_reset_content()
  local graphics_module = CsSettingManagerUtil.graphics
  if is_null(graphics_module) then
    return
  end
  self._graphics_setting_data = graphics_module.Data
  local runtime_platform = ApplicationUtil.GetTargetPlatform()
  if runtime_platform == CS.Proto.PlatformType.Pc or runtime_platform == CS.Proto.PlatformType.Editor then
    self:_refresh_display_mode()
  end
  if GlobalVars.IsCloudGame then
    return
  end
  self:_refresh_graphics_config_entries()
end

function M:_refresh_display_mode()
  local entry_data = self._graphics_setting_data.PlayerSettings:GetEntry(ESettingEntryType.FullScreen)
  if not is_null(entry_data) then
    self:_refresh_graphics_config_entry(entry_data)
  end
  entry_data = self._graphics_setting_data.PlayerSettings:GetEntry(ESettingEntryType.RenderResolution)
  if not is_null(entry_data) then
    self:_refresh_graphics_config_entry(entry_data)
  end
end

function M:_refresh_graphics_config_entries()
  if is_null(CsSettingManagerUtil.GameplaySettingsModule) then
    return
  end
  for _, setting_entry in pairs(list_to_table(self._graphics_setting_data.PlayerSettings.Entries)) do
    if ESettingEntryType.RenderResolution ~= setting_entry.entryType and ESettingEntryType.FullScreen ~= setting_entry.entryType then
      self:_refresh_graphics_config_entry(setting_entry)
    end
  end
end

function M:_refresh_graphics_config_entry(setting_entry)
  if is_null(setting_entry) then
    return
  end
  if is_null(setting_entry.displayData) or not setting_entry:CanVisible() then
    return
  end
  local show_name = setting_entry.descTextMapContent
  local go_name = show_name
  local display_type = setting_entry.displayData:GetDisplayType()
  if EEntryDisplay.Slider == display_type then
    local cur_value = self._graphics_setting_data:GetEffectiveDisplayValue(setting_entry.entryType)
    local slider_go = self:_refresh_slider_item(self._content_trans, go_name, show_name, cur_value, setting_entry.displayData.min.value, setting_entry.displayData.max.value, setting_entry.displayData.interval.value, function(in_value)
      self:_on_graphics_slider_changed(in_value, setting_entry)
    end, setting_entry.displayData.showFormat.value, setting_entry:CanEnable())
    if not is_null(slider_go) then
      self._setting_entry_items[setting_entry.entryType] = slider_go
    end
    self:_bind_setting_detail_button(slider_go, setting_entry)
  elseif EEntryDisplay.DropDown == display_type then
    self:_refresh_drop_down_entry(self._content_trans, go_name, show_name, setting_entry)
  elseif EEntryDisplay.Switch == display_type then
    self:_refresh_switch_entry(self._content_trans, go_name, show_name, setting_entry)
  else
    self:_refresh_entity(setting_entry)
  end
end

function M:_refresh_drop_down_entry(parent_trans, go_name, show_name, entry_data)
  local drop_down_options = SettingPageUtils.s_get_entry_options(entry_data)
  local availableOptions = entry_data.displayData.availableOptions
  local available_options_length = availableOptions.Count
  local cur_index = 0
  local curGrade = self._graphics_setting_data:GetEffectiveDisplayValueInt(entry_data.entryType)
  if available_options_length < curGrade + 1 then
    cur_index = available_options_length - 1
  else
    for i = 0, available_options_length - 1 do
      if curGrade == i then
        cur_index = i
        break
      end
    end
  end
  
  local function call_back_pack(index)
    self:_on_graphics_entry_changed(index, entry_data)
  end
  
  local item_type = self.e_item_type.drop_down
  local drop_down_go = self:_refresh_drop_down_item(parent_trans, item_type, go_name, show_name, drop_down_options, cur_index, call_back_pack, nil, entry_data:CanEnable())
  if not is_null(drop_down_go) then
    self._setting_entry_items[entry_data.entryType] = drop_down_go
  end
  self:_bind_setting_detail_button(drop_down_go, entry_data)
end

function M:_refresh_slider_entry(parent_trans, entry_data)
end

function M:_refresh_switch_entry(parent_trans, go_name, show_name, entry_data)
  local function call_back_pack(is_on)
    if is_on then
      self:_on_graphics_entry_changed(1, entry_data)
    else
      self:_on_graphics_entry_changed(0, entry_data)
    end
  end
  
  local is_on = self._graphics_setting_data:GetEffectiveDisplayValueInt(entry_data.entryType) > 0
  local switch_go = self:_refresh_switch_item(parent_trans, go_name, show_name, is_on, call_back_pack, nil, entry_data:CanEnable())
  if not is_null(switch_go) then
    self._setting_entry_items[entry_data.entryType] = switch_go
  end
  self:_bind_setting_detail_button(switch_go, entry_data)
end

function M:_on_graphics_entry_changed(index, entry_data)
  if is_null(entry_data) or not entry_data:CanEnable() then
    return
  end
  local graphics_module = CsSettingManagerUtil.graphics
  if is_null(graphics_module) then
    return
  end
  graphics_module:ChangeEntryGrade(entry_data.entryType, index)
  if entry_data.entryType == ESettingEntryType.RenderResolution or entry_data.entryType == ESettingEntryType.FullScreen then
    entry_data:Apply(index)
  else
    graphics_module:ApplySettings()
  end
  self:_mark_quality_setting_dirty(entry_data.entryType)
  self:_refresh_graphics_settings()
end

function M:_on_graphics_slider_changed(value, entry_data)
  if is_null(entry_data) or not entry_data:CanEnable() then
    return
  end
  local graphics_module = CsSettingManagerUtil.graphics
  if is_null(graphics_module) then
    return
  end
  graphics_module:ChangeEntryGrade(entry_data.entryType, value)
  entry_data:Apply(value)
  self:_mark_quality_setting_dirty(entry_data.entryType)
end

return M
