family_comment_module = family_comment_module or {}

function family_comment_module:open_main_page()
  UIManagerInstance:open("UI/FamilyComment/FamilyCommentMainPage")
end

function family_comment_module:open_edit_dialog()
  UIManagerInstance:open("UI/FamilyComment/FamilyCommentEditDialog")
end

function family_comment_module:open_level_dialog()
  UIManagerInstance:open("UI/FamilyComment/FamilyCommentLevelDialog")
end

function family_comment_module:open_read_dialog(data)
  UIManagerInstance:open("UI/FamilyComment/FamilyCommentReadDialog", data)
end

function family_comment_module:open_setting_dialog()
  UIManagerInstance:open("UI/FamilyComment/LightTowerSettingDialog")
end

function family_comment_module:open_confirm_dialog(data)
  UIManagerInstance:open("UI/FamilyComment/FamilyCommentConfirmDialog", data)
end

function family_comment_module:open_delete_confirm_dialog(data)
  data = data or {}
  local guid_list = data.guid_list or {}
  local tag_list = data.tag_list or {}
  local on_confirm = data.on_confirm
  local on_cancel = data.on_cancel
  return common_ui_module:show_confirm_popup(UIUtil.get_text_by_id("Liuyanban_Delete_Summary", TextMapFormatUtil.FormatInteger(#guid_list), TextMapFormatUtil.FormatInteger(#tag_list)), UIUtil.get_text_by_id("Common_Action_Confirm_OK"), UIUtil.get_text_by_id("Common_Action_Cancel"), UIUtil.get_text_by_id("FamilyCommentDeleteConfirmDialog_txt_title_1"), function()
    if on_confirm then
      on_confirm(guid_list, tag_list)
    end
  end, on_cancel, on_cancel, ConfirmPopupStyle.Normal)
end

return family_comment_module
