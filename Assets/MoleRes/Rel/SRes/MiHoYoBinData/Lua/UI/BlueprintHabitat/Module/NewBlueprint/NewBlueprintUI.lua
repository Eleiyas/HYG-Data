new_blueprint_module = new_blueprint_module or {}
local MIN_FILL_ROWS = 4

function new_blueprint_module:set_list_item_empty_state(obj_none, obj_get)
  if not_null(obj_get) then
    UIUtil.set_active(obj_get, false)
  end
  if not_null(obj_none) then
    UIUtil.set_active(obj_none, true)
  end
end

function new_blueprint_module:set_list_item_default_state(obj_none, obj_get)
  if not_null(obj_none) then
    UIUtil.set_active(obj_none, false)
  end
  if not_null(obj_get) then
    UIUtil.set_active(obj_get, true)
  end
end

function new_blueprint_module:reload_list_with_empty_fill(scroller, on_change, data_count, current_total)
  if current_total ~= nil then
    local total = math.max(data_count, MIN_FILL_ROWS * math.max(1, scroller.Col))
    if total == current_total then
      scroller:RefreshCurrent()
      return total
    end
    scroller:ReLoad(on_change, total)
    return total
  end
  scroller:Init(on_change, data_count)
  local fill_count = MIN_FILL_ROWS * math.max(1, scroller.Col)
  if data_count >= fill_count then
    return data_count
  end
  scroller:Init(on_change, fill_count)
  return fill_count
end

function new_blueprint_module:open_select_post_page()
  UIManagerInstance:open("UI/BlueprintHabitat/BlueprintSelectPostPage")
end

function new_blueprint_module:open_custom_info_page_from_post(bp_guid)
  if bp_guid == nil or bp_guid == 0 or self:get_custom_data(bp_guid) == nil then
    Logger.LogWarning("[Blueprint] open custom info from post: blueprint not found, guid=" .. tostring(bp_guid))
    return
  end
  UIManagerInstance:open("UI/BlueprintHabitat/BlueprintCustomInfoPage", {
    bp_guid = bp_guid,
    page_source = self.INFO_PAGE_SOURCE.little_corner_post
  })
end

function new_blueprint_module:open_info_page_by_guid(bp_guid)
  if bp_guid == nil or bp_guid == 0 then
    return
  end
  if self:get_custom_data(bp_guid) ~= nil then
    UIManagerInstance:open("UI/BlueprintHabitat/BlueprintCustomInfoPage", {bp_guid = bp_guid})
    return
  end
  if self:get_copied_data(bp_guid) ~= nil then
    UIManagerInstance:open("UI/BlueprintHabitat/BlueprintCopiedInfoPage", {bp_guid = bp_guid})
    return
  end
  Logger.LogWarning("[Blueprint] open info page by guid: blueprint not found, guid=" .. tostring(bp_guid))
end

function new_blueprint_module:intercept_if_custom_slot_full()
  if not self:is_custom_slot_full() then
    return false
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Blueprint_CustomSlotFull"), UIUtil.get_text_by_id("Blueprint_GotoDelete"), UIUtil.get_text_by_id("Common_Cancel"), nil)
  popup:set_callbacks(function()
    UIManagerInstance:open("UI/BlueprintHabitat/BlueprintSelectDeletePage")
  end)
  popup:show()
  return true
end

function new_blueprint_module:open_import_code_dialog()
  if self:try_block_blueprint_import_with_tip() then
    return
  end
  local guid = UIManagerInstance:open("UI/CommonUI/CommomCodeInputDialog", {
    title = UIUtil.get_text_by_id("Blueprint_ImportCodeTitle"),
    placeholder = UIUtil.get_text_by_id("Blueprint_ImportCodePlaceholder"),
    confirm_callback = function(code)
      return self:_on_import_code_confirmed(code)
    end
  })
  self._import_dialog_guid = guid
end

function new_blueprint_module:_close_import_code_dialog()
  local guid = self._import_dialog_guid
  self._import_dialog_guid = nil
  if guid == nil then
    return
  end
  local dialog = UIManagerInstance:is_show_by_guid(guid)
  if dialog then
    dialog:close_self()
  end
end

function new_blueprint_module:_on_import_code_confirmed(code)
  self:try_import_blueprint_by_code(code)
  return false
end

function new_blueprint_module:_on_shared_blueprint_imported(arg)
  local retcode = tonumber(arg) or 0
  if retcode ~= 0 then
    return
  end
  self:_close_import_code_dialog()
  UIManagerInstance:open("UI/BlueprintHabitat/BlueprintSharedInfoPage")
end

function new_blueprint_module:try_copy_shared_blueprint()
  if blueprint_habitat_module:try_block_habitat_with_tip() then
    return
  end
  if self:try_block_blueprint_import_with_tip() then
    return
  end
  if not self:is_copied_blueprint_unlocked() then
    UIUtil.show_tips_by_text_id("Blueprint_UI_001", self:get_copied_unlock_architect_level())
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Blueprint_CopyConfirm"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    self:_do_copy_shared_blueprint()
  end)
  popup:show()
end

function new_blueprint_module:_do_copy_shared_blueprint()
  if blueprint_habitat_module:try_block_habitat_with_tip() then
    return
  end
  if self:get_copied_used_count() >= self:get_copied_slot_limit() then
    UIUtil.show_tips_by_text_id("Blueprint_CopiedSlotFull")
    UIManagerInstance:open("UI/BlueprintHabitat/BlueprintSelectReplacePage")
    return
  end
  self:copy_shared_blueprint(0)
end

function new_blueprint_module:_on_copy_blueprint_result(arg)
  local retcode = tonumber(arg) or 0
  if retcode ~= 0 then
    return
  end
  UIUtil.show_tips_by_text_id("Blueprint_CopySuccess")
end

function new_blueprint_module:_restore_ui_on_place_failed(origin)
  local place_page = UIManagerInstance:get_window_by_class("UI/BlueprintHabitat/BlueprintPlacePage")
  if place_page ~= nil then
    place_page:close_self()
  end
  if origin ~= self.place_origin.handbook then
    return
  end
  if is_null(RuntimeWorldEditor.Current) or not RuntimeWorldEditor.Current.IsInEditMode then
    return
  end
  UIManagerInstance:open("UI/WorldEditor/WorldEditorPage")
end

function new_blueprint_module:_show_discover_hud(blueprint_id)
  local cfg = self:get_official_cfg(blueprint_id)
  local icon = cfg and cfg.icon or nil
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.blueprint_habitat_discover, {
    is_habitat = false,
    id = blueprint_id,
    icon = icon
  })
end

function new_blueprint_module:open_compliance_notice()
  local cfg_id = common_ui_module.introduction_dialog_type.blueprint_compliance
  if is_null(LocalDataUtil.get_value(typeof(CS.IntroductionDialogCfg), cfg_id)) then
    Logger.LogError("[Blueprint] compliance notice cfg missing, id = " .. cfg_id)
    return false
  end
  local guid = common_ui_module:show_introduction_dialog(cfg_id)
  if guid == nil or guid == 0 then
    Logger.LogError("[Blueprint] compliance notice open failed, id = " .. cfg_id)
    return false
  end
  red_point_module:record(red_point_module.red_point_type.blueprint_compliance_notice_shown)
  return true
end

function new_blueprint_module:try_popup_compliance_notice()
  if red_point_module:is_recorded(red_point_module.red_point_type.blueprint_compliance_notice_shown) then
    return false
  end
  return self:open_compliance_notice()
end

local BLUEPRINT_NAME_MAX_CHAR_LIMIT = 20
local BLUEPRINT_NAME_RULE_TIPS = {
  empty = "Blueprint_UI_018",
  too_long = "Common_Character_Limit",
  pure_digit = "Name_Illegal_Character"
}

function new_blueprint_module:trim_blueprint_name(name)
  return string.match(name or "", "^%s*(.-)%s*$")
end

function new_blueprint_module:check_blueprint_name(name)
  return UIUtil.check_name_rule(name, BLUEPRINT_NAME_MAX_CHAR_LIMIT, BLUEPRINT_NAME_RULE_TIPS)
end

function new_blueprint_module:open_blueprint_name_edit_dialog(title, init_name, on_confirmed)
  common_ui_module:show_name_edit_dialog({
    title = title,
    confirm_btn_text = UIUtil.get_text_by_id("Common_Yes"),
    init_input_txt = init_name or "",
    max_char_limit = BLUEPRINT_NAME_MAX_CHAR_LIMIT,
    validate_callback = function(final_str)
      return self:check_blueprint_name(final_str)
    end,
    confirm_callback = function(final_str)
      if on_confirmed then
        on_confirmed(self:trim_blueprint_name(final_str))
      end
    end
  })
end

return new_blueprint_module
