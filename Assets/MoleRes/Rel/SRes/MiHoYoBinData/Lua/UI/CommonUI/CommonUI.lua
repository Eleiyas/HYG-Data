common_ui_module = common_ui_module or {}
common_ui_module._cname = "common_ui_module"
common_ui_module.sort_item_cls_name = "UI/CommonUI/SortItem"
common_ui_module.common_item_cls_name = "UI/CommonUI/CommonItem"
common_ui_module.common_coin_item_view_cls = "UI/CommonUI/CommonCoinItemView"
local REWARD_DIALOG_PATH = "UI/Item/GetItemCommonDialog"
local REWARD_PREVIEW_DIALOG_PATH = "UI/CommonUI/CommonRewardPreviewDialog"
common_ui_module.bg_type = {
  none = 0,
  packet = 1,
  shop = 2,
  tool_table = 3
}
common_ui_module.introduction_dialog_type = {
  cooking = 1,
  bp_card = 2,
  megic_chat_table = 3,
  seed_box = 4,
  special_scarecrow = 5,
  npc_blueprint = 6,
  passerby_friend = 7,
  sale_box = 8,
  npc_dispatch = 9,
  friend_intro = 10,
  friendship_source = 11,
  island_energy = 12,
  fertilizer_blend = 13,
  mitai_score = 14,
  appraisal = 15,
  little_corner = 16,
  shop = 18,
  little_corner_level = 30,
  family_comment = 35,
  bp_gift = 36,
  architect_reward = 41,
  habitat_blueprint = 42,
  blueprint_compliance = 50
}
common_ui_module.loading_mode = {
  scene = 1,
  simple = 2,
  star_explore = 3,
  none = 4
}
common_ui_module.loading_progress_mode = {external = 1, auto = 2}
common_ui_module.loading_close_policy = {
  external = 1,
  auto = 2,
  fast_forward_then_close = 3
}

function common_ui_module:init()
  self._events = nil
  self._cmd_handles = {}
  self._bg_background_board = nil
  self._bg_background_board_guid = 0
end

function common_ui_module:register_cmd_handler(cmd, handle)
  if self._cmd_handles[cmd] then
    Logger.LogError("This Cmd is already register: " .. cmd.name)
    return
  end
  self._cmd_handles[cmd] = handle
  NetHandlerIns:register_cmd_handler(cmd, handle)
end

function common_ui_module:unregister_cmd_handler(cmd_id)
  if not self._cmd_handles[cmd_id] then
    return
  end
  NetHandlerIns:unregister_cmd_handler(cmd_id)
  self._cmd_handles[cmd_id] = nil
end

function common_ui_module:close()
  for key, _ in pairs(self._cmd_handles) do
    NetHandlerIns:unregister_cmd_handler(key)
  end
  self._cmd_handles = {}
  self._bg_background_board = nil
  self._bg_background_board_guid = 0
end

function common_ui_module:show_icon_confirm_dialog(icon, title, content, yes_text, yes_callback, no_text, no_callback)
  UIManagerInstance:open("UI/CommonUI/CommonIconConfirmDialog", {
    icon = icon,
    title = title,
    content = content,
    yes_text = yes_text,
    yes_callback = yes_callback,
    no_text = no_text,
    no_callback = no_callback
  })
end

function common_ui_module:load_bg_background_board()
  if self._bg_background_board_guid == nil then
    local guid, bg_scene = UIManagerInstance:open("UI/CommonUI/BGBackgroundBoard")
    self._bg_background_board = bg_scene
    self._bg_background_board_guid = guid
    self._bg_background_board:is_cache_ui()
  end
end

function common_ui_module:show_bg_background_board(bg_type)
  local guid, bg_scene = UIManagerInstance:open("UI/CommonUI/BGBackgroundBoard")
  self._bg_background_board = bg_scene
  self._bg_background_board_guid = guid
  self._bg_background_board:refresh(bg_type)
end

function common_ui_module:hide_bg_background_board()
  if self._bg_background_board == nil or UIManagerInstance:get_windows_by_guid(self._bg_background_board_guid) == nil then
    self._bg_background_board = nil
    self._bg_background_board_guid = nil
    return
  end
  self._bg_background_board:hide()
end

function common_ui_module:show_dialog_page(name, content, is_hide_page, yes_txt, yes_callback, no_txt, no_callback, complete_callback)
  local dialog_data = DialogData()
  local pageType = DialogPageType.Normal
  if name == "Narration" then
    pageType = DialogPageType.Narration
  elseif name == "Player" then
    pageType = DialogPageType.Player
  end
  dialog_data.name = name
  dialog_data.content = content
  dialog_data.pageType = pageType
  local option_list = {}
  if yes_txt ~= nil then
    local yes_option = {
      iconPath = "",
      content = yes_txt,
      callback = function()
        EventCenter.Broadcast(EventID.LuaCloseDialogPage, nil)
        if is_hide_page then
          EventCenter.Broadcast(EventID.LuaCloseBlank, nil)
        end
        if yes_callback then
          yes_callback()
        end
      end
    }
    table.insert(option_list, yes_option)
  end
  if no_txt ~= nil then
    local no_option = {
      iconPath = "",
      content = no_txt,
      callback = function()
        EventCenter.Broadcast(EventID.LuaCloseDialogPage, nil)
        if is_hide_page then
          EventCenter.Broadcast(EventID.LuaCloseBlank, nil)
        end
        if no_callback then
          no_callback()
        end
      end
    }
    table.insert(option_list, no_option)
  end
  dialog_data.autoNext = 0 < #option_list
  if #option_list <= 0 then
    option_list = nil
  end
  local context = {
    dialogList = {dialog_data},
    optionList = option_list,
    onComplete = complete_callback
  }
  if is_hide_page then
    EventCenter.Broadcast(EventID.LuaShowBlank, nil)
  end
  EventCenter.Broadcast(EventID.LuaOpenDialogPage, context)
end

function common_ui_module:show_introduction_dialog(introduction_dialog_type)
  return UIManagerInstance:open("UI/CommonUI/IntroductionDialog", introduction_dialog_type)
end

function common_ui_module:show_item_confirm_dialog(title_txt, items, left_txt, left_callback, right_txt, right_callback, is_show_close_btn, close_callback)
  local data = {
    title_txt = title_txt,
    items = items or {},
    left_txt = left_txt,
    left_callback = left_callback,
    right_txt = right_txt,
    right_callback = right_callback,
    is_show_close_btn = is_show_close_btn or true,
    close_callback = close_callback
  }
  UIManagerInstance:open("UI/ConfirmView/ItemConfirmDialog", data)
end

function common_ui_module:show_item_common_confirm_dialog(title_txt, content_txt, items, left_txt, left_callback, right_txt, right_callback, is_show_close_btn, close_callback, enable_dynamic_sprite)
  local data = {
    title_txt = title_txt,
    content_txt = content_txt,
    items = items or {},
    left_txt = left_txt,
    left_callback = left_callback,
    right_txt = right_txt,
    right_callback = right_callback,
    is_show_close_btn = is_show_close_btn ~= false,
    close_callback = close_callback,
    enable_dynamic_sprite = enable_dynamic_sprite
  }
  UIManagerInstance:open("UI/ConfirmView/ItemConfirmCommonDialog", data)
end

function common_ui_module:build_confirm_popup(info_txt, yes_txt, no_txt, title_txt, yes_callback, no_callback, close_callback, style)
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(info_txt, yes_txt, no_txt, title_txt)
  popup:set_callbacks(yes_callback, no_callback, close_callback)
  popup:set_style(style)
  return popup
end

function common_ui_module:show_confirm_popup(info_txt, yes_txt, no_txt, title_txt, yes_callback, no_callback, close_callback, style)
  local popup = common_ui_module:build_confirm_popup(info_txt, yes_txt, no_txt, title_txt, yes_callback, no_callback, close_callback, style)
  popup:show()
  return popup
end

function common_ui_module:show_confirm_popup_with_item(info_txt, yes_txt, no_txt, title_txt, yes_callback, no_callback, close_callback, style, icon_path, item_current_number, item_max_number, icon_info)
  local popup = common_ui_module:build_confirm_popup(info_txt, yes_txt, no_txt, title_txt, yes_callback, no_callback, close_callback, style)
  popup:set_item(icon_path, item_current_number, item_max_number, icon_info)
  popup:show()
  return popup
end

function common_ui_module:show_get_grid_style_tips(id, show_time)
  UIManagerInstance:open("UI/Tips/GetGridStyleTips", {
    show_time = show_time or 1,
    id = id
  })
end

function common_ui_module:show_common_info_two_line_tips(image, title, info)
  UIManagerInstance:open("UI/Tips/CommonInfoTwoLineTips", {
    image = image,
    title = title,
    info = info
  })
end

function common_ui_module:show_reward_dialog(title, icon, items)
  local data = {
    title = title,
    icon = icon,
    items = items
  }
  UIManagerInstance:open(REWARD_DIALOG_PATH, data)
end

function common_ui_module:show_reward_dialog_with_text_id(title_text_id, tip_text_id, icon, items, after_close_callback)
  local data = {
    title_text_id = title_text_id,
    tip_text_id = tip_text_id,
    icon = icon,
    items = items,
    after_close_callback = after_close_callback
  }
  UIManagerInstance:open(REWARD_DIALOG_PATH, data)
end

function common_ui_module:show_reward_dialog_with_callback(title, icon, items, callback)
  local data = {
    title = title,
    icon = icon,
    items = items,
    callback = callback
  }
  UIManagerInstance:open(REWARD_DIALOG_PATH, data)
end

function common_ui_module:show_reward_preview_dialog(reward_list, activity_id, activity_title_text_id)
  if reward_list == nil or #reward_list == 0 then
    return nil
  end
  local guid = UIManagerInstance:open(REWARD_PREVIEW_DIALOG_PATH, {
    reward_list = reward_list,
    activity_id = activity_id,
    activity_title_text_id = activity_title_text_id
  })
  return guid
end

function common_ui_module:show_photo_view(data)
  UIManagerInstance:open("UI/CommonUI/CommonPhotoViewDialog", data)
end

function common_ui_module:show_common_bubble_info(tips, target_trans, duration, state)
  local guid = UIManagerInstance:open("UI/CommonUI/CommonBubbleInfoDialog", {
    tips = tips,
    target_trans = target_trans,
    duration = duration,
    state = state
  })
  return guid
end

function common_ui_module:show_coin_lack_dialog(coin_id, title_key, on_jump)
  UIManagerInstance:open("UI/CommonUI/CommonCoinLackDialog", {
    coin_id = coin_id,
    title_key = title_key,
    on_jump = on_jump
  })
end

function common_ui_module:show_redemption_dialog(extra_data)
  UIManagerInstance:open("UI/CommonUI/CommonRedemptionDialog", extra_data)
end

function common_ui_module:open_gift_friend_select_dialog(ctx)
  UIManagerInstance:open("UI/CommonUI/CommonGiftFriendSelectDialog", ctx)
end

function common_ui_module:show_coin_exchange_dialog(coin_id, const_coin_id, content_prefix_key, not_enough_text_id)
  UIManagerInstance:open("UI/CommonUI/CommonConfirmExchangeDialog", {
    coin_id = coin_id,
    const_coin_id = const_coin_id,
    content_prefix_key = content_prefix_key,
    not_enough_text_id = not_enough_text_id
  })
end

function common_ui_module:get_coin_exchange_cfg(coin_id, const_coin_id)
  return ExcelDataUtil.get_value(typeof(BCoinExchangeCfg), coin_id, const_coin_id)
end

function common_ui_module:show_name_edit_dialog(data)
  UIManagerInstance:open("UI/CommonUI/CommonNameEditDialog", data)
end

function common_ui_module:show_mission_jump_dialog(task_ids, is_or)
  UIManagerInstance:open("UI/CommonUI/CommonMissionJumpDialog", {
    task_ids = task_ids or {},
    is_or = is_or == true
  })
end

function common_ui_module:show_txt_info_confirm_dialog(title, info, info_list)
  UIManagerInstance:open("UI/CommonUI/CommonTxtInfoConfirmDialog", {
    title = title,
    info = info,
    info_list = info_list
  })
end

function common_ui_module:show_sort_dialog(options, selected_index, on_selected, align_target, offset, pos_state)
  self:open_sort_dialog({
    options = options,
    selected_index = selected_index,
    on_selected = on_selected,
    align_target = align_target,
    offset = offset,
    pos_state = pos_state
  })
end

function common_ui_module:open_sort_dialog(ctx)
  ctx = ctx or {}
  ctx.options = ctx.options or {}
  ctx.selected_index = ctx.selected_index or 1
  UIManagerInstance:open("UI/CommonUI/CommonSortDialog", ctx)
end

return common_ui_module
