local M = G.Class("EntrancePage", G.UIWindow)
local base = G.UIWindow
local entrance_btn_item_cls = "UI/MainPage/EntrancePanelButtonItem"
local accompanying_btn_tips_cls = "UI/Accompanying/AccompanyingBtnTips"
local LEAVE_BOAT_TEXT_ID = "BEST_FRIEND_RITUAL_LEAVE"
local LEAVE_BOAT_CONFIRM_TITLE_TEXT_ID = "SOCIAL_DIRECT_ADD_FRIEND_COMFIRM_TITLE"
local LEAVE_BOAT_CONFIRM_CONTENT_TEXT_ID = "BEST_FRIEND_LEAVE_COMFIRM"
local LEFT_BTN_STATE_SHOW = 0
local LEFT_BTN_STATE_HIDE = 1
local btn_callback_map = {
  [FunctionEntranceType.Bag] = "_press_bag"
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Friend/EntrancePage"
  self.config.type = EUIType.Page
  self.config.player_ctrl_cfg = {
    ctrl_cfg = {
      move = true,
      camera = true,
      ability = true
    },
    ui_cfg = {
      player_ctrl = true,
      ability = true,
      tip = true,
      tool_wheel = false
    }
  }
  self._common_btn_items = {}
  self._common_btn_cfgs = nil
  self._top_line1_base_child_count = 0
  self._pending_guide_unlock_anim = nil
  self._accompanying_btn_tips = nil
  self._accompanying_btn_tips_loading = false
  self._option_click_frame = -1
  self._consume_primary_until_release = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  UIUtil.set_active(self._trans_common_btn, false)
  self._common_btn_cfgs = LocalDataUtil.get_table(typeof(EntranceHUDButtonCfg))
  self._top_line1_base_child_count = self._obj_top_line1.transform.childCount
  UIUtil.set_active(self._obj_new_action_tip, false)
  UIUtil.set_active(self._btn_open_ai_assistant, false)
end

function M:on_open()
  base.on_open(self)
end

function M:on_enable()
  base.on_enable(self)
  if UIManagerInstance:is_top(self.guid) then
    player_controller:apply_player_ctrl_cfg(self, self.config.player_ctrl_cfg)
  end
  self:refresh()
end

function M:on_disable()
  base.on_disable(self)
  self._pending_guide_unlock_anim = nil
  self._option_click_frame = -1
  self._consume_primary_until_release = false
  if self.config.player_ctrl_cfg and self.config.player_ctrl_cfg.ctrl_cfg then
    self.config.player_ctrl_cfg.ctrl_cfg.ability = true
  end
end

function M:on_close()
  base.on_close(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaTopButtonRefresh, pack(self, M.refresh))
  self:add_evt_listener(EventID.LuaOpenStateNotify, pack(self, M.refresh))
  self:add_evt_listener(EventID.LuaPlayEntranceHUDButtonAnim, pack(self, M.play_hud_button_unlock_anim))
  self:add_evt_listener(EventID.onAfterLanguageChange, pack(self, M._refresh_common_btn_text))
  self:add_evt_listener(EventID.OnGatherLoadUpdate, pack(self, M._refresh_social_bag_load))
  self:add_evt_listener(EventID.LuaMutualBenefitStateChanged, pack(self, M._ensure_accompanying_btn_tips))
  self:add_evt_listener(EventID.LuaRemoveOptionList, pack(self, M._on_option_list_removed))
  self:add_evt_listener(EventID.LuaSetLoadingState, function(state)
    if state then
      return
    end
    CsCoroutineManagerUtil.Invoke(0.5, function()
      if is_null(self.trans) or not self.is_active then
        return
      end
      self:check_all_unlock_anim()
    end)
  end)
  self:add_lua_listener(lua_event_module.event_type.set_left_right_show_state, function(state)
    self:_set_left_btn_state(state and LEFT_BTN_STATE_SHOW or LEFT_BTN_STATE_HIDE)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_new_get_reaction, pack(self, M._on_new_get_reaction))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Photograph, self._btn_camera)
  self:bind_input_and_btn(ActionType.Act.OpenChatAction, self._btn_action)
  self:bind_input_and_btn(ActionType.Act.OpenChat, self._btn_open_input)
  self:bind_input_and_fun(ActionType.Act.ToolWheel, M._on_press_tool_wheel)
end

function M:_on_press_tool_wheel()
  return true
end

function M:_on_option_list_removed()
  self._option_click_frame = Time.frameCount
end

function M:get_all_input_actions()
  local same_frame = self._option_click_frame == Time.frameCount
  if same_frame then
    self._consume_primary_until_release = true
  elseif self._consume_primary_until_release and not InputManagerIns:check_input_event_by_type(ActionType.Act.PrimaryKey, ActionType.EType.ButtonPressing) then
    self._consume_primary_until_release = false
  end
  local should_block = same_frame or self._consume_primary_until_release
  self.config.player_ctrl_cfg.ctrl_cfg.ability = not should_block
  return base.get_all_input_actions(self)
end

function M:refresh()
  self:_set_left_btn_state(LEFT_BTN_STATE_SHOW)
  self:_refresh_chat_btn_state()
  self:_refresh_camera_btn()
  self:_refresh_leave_boat_btn()
  self:_refresh_bag_btn_ui()
  self:_ensure_accompanying_btn_tips()
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_action, pack_with_entrance_3c(self, M._on_btn_action_click, FunctionEntranceType.ChatAction, false))
  self:bind_callback(self._btn_open_input, pack_with_entrance_3c(self, M._on_btn_open_input_click, FunctionEntranceType.MainChat, false))
  self:bind_callback(self._btn_camera, pack(self, M._on_btn_camera_click))
  self:bind_callback(self._btn_close_online, pack(self, M._on_btn_close_online_click))
end

function M:_on_btn_action_click()
  UIUtil.set_active(self._obj_new_action_tip, false)
  UIManagerInstance:open("UI/ChatAction/ChatActionDialog")
end

function M:_on_btn_open_input_click()
  UIUtil.set_active(self._obj_new_action_tip, false)
  UIManagerInstance:open("UI/MainChat/MainChatDialog")
  lua_event_module:send_event(lua_event_module.event_type.set_main_chat_action_state, false)
end

function M:_on_btn_camera_click()
  UINavigatorIns.enter_photograph()
end

function M:_on_btn_close_online_click()
  if not CsSocialModuleUtil.IsInBestFriendBecome() then
    self:_refresh_leave_boat_btn()
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id(LEAVE_BOAT_CONFIRM_CONTENT_TEXT_ID), UIUtil.get_text_by_id("Common_Confirm"), UIUtil.get_text_by_id("Common_Cancel"), UIUtil.get_text_by_id(LEAVE_BOAT_CONFIRM_TITLE_TEXT_ID))
  popup:set_callbacks(function()
    if not CsSocialModuleUtil.IsInBestFriendBecome() then
      return
    end
    GameplayUtilities_Friendship.LeaveBoating()
  end)
  popup:show()
end

function M:_refresh_chat_btn_state()
  UIUtil.set_active(self._btn_open_input, OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateChat))
  UIUtil.set_active(self._btn_action, OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateReactionInteraction))
end

function M:_refresh_camera_btn()
  UIUtil.set_active(self._btn_camera, OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateCamera))
end

function M:_refresh_leave_boat_btn()
  local in_boating = CsSocialModuleUtil.IsInBestFriendBecome()
  UIUtil.set_active(self._btn_close_online, in_boating)
  if in_boating then
    UIUtil.set_text_by_id(self._txt_close_online, LEAVE_BOAT_TEXT_ID)
  end
end

function M:_set_left_btn_state(state)
  self._left_show_hide_state:SetState(state)
  if InputManagerIns:is_touch() and state == LEFT_BTN_STATE_SHOW then
    self._left_layout_applier:RefreshLayout()
  end
end

function M:_on_new_get_reaction(ids)
  ids = list_to_table(ids)
  local is_have_new = false
  for _, id in ipairs(ids) do
    local is_new = not red_point_module:is_recorded_with_id(red_point_module.red_point_type.new_action, id)
    if is_new then
      is_have_new = true
      local cfg = ExcelDataUtil.get_value(typeof(BReactionCfg), id)
      if cfg then
        UIUtil.set_image(self._img_action_icon, cfg.iconpath, self:get_load_proxy())
      end
    end
  end
  UIUtil.set_active(self._obj_new_action_tip, false)
  UIUtil.set_active(self._obj_new_action_tip, is_have_new)
end

function M:hide_top_right_btns()
  UIUtil.set_active(self._obj_top_line1, false)
end

function M:show_top_right_btns()
  UIUtil.set_active(self._obj_top_line1, true)
  for _, item in pairs(self._common_btn_items) do
    item:active_tutorial_key()
  end
end

function M:_bind_button_callback(button_id, item)
  local btn = item:get_btn()
  if is_null(btn) then
    return
  end
  local name = btn_callback_map[button_id]
  if name then
    self:bind_callback(btn, pack_with_entrance_3c(self, M[name], button_id))
  end
end

function M:_bind_button_input(item)
  local action = item:get_input_action()
  if action then
    self:bind_input_and_btn(action, item:get_btn())
  end
end

function M:_sort_created_buttons()
  local sorted = {}
  for id, item in pairs(self._common_btn_items) do
    local cfg = self._common_btn_cfgs and self._common_btn_cfgs[id]
    table.insert(sorted, {
      item = item,
      priority = cfg and cfg.priority or 999
    })
  end
  table.sort(sorted, function(a, b)
    return a.priority < b.priority
  end)
  local base_idx = self._top_line1_base_child_count
  for i, v in ipairs(sorted) do
    v.item.trans:SetSiblingIndex(base_idx + i - 1)
  end
end

function M:show_button(button_id)
  local cfg = self._common_btn_cfgs and self._common_btn_cfgs[button_id]
  if cfg == nil then
    return
  end
  if not cfg.IsShow then
    self:hide_button(button_id)
    return
  end
  local item = self._common_btn_items[button_id]
  if item then
    item:set_active(true)
  else
    local obj = UIUtil.load_prefab_set_parent(self._trans_common_btn.gameObject, self._obj_top_line1.transform)
    item = self:add_panel(entrance_btn_item_cls, obj)
    item:refresh(cfg)
    self:_bind_button_callback(button_id, item)
    self:_bind_button_input(item)
    self._common_btn_items[button_id] = item
    self:_sort_created_buttons()
  end
  self:_check_button_unlock_anim(button_id, item)
end

function M:hide_button(button_id)
  local item = self._common_btn_items[button_id]
  if item then
    item:set_active(false)
  end
end

function M:_check_button_unlock_anim(button_id, item)
  local pending_map = self._pending_guide_unlock_anim
  if pending_map and pending_map[button_id] then
    pending_map[button_id] = nil
    item:set_extra_data({force_play_unlock_anim = true})
  end
  if UIManagerInstance:is_show("UI/Loading/LoadingPage") then
    return
  end
  item:check_unlock_anim()
end

function M:check_all_unlock_anim()
  for _, item in pairs(self._common_btn_items) do
    if item.is_active then
      item:check_unlock_anim()
    end
  end
end

function M:play_hud_button_unlock_anim(button_id)
  local cfg = self._common_btn_cfgs and self._common_btn_cfgs[button_id]
  if cfg == nil then
    return
  end
  local item = self._common_btn_items[button_id]
  if item and item.is_active then
    item:set_extra_data({force_play_unlock_anim = true})
    if UIManagerInstance:is_show("UI/Loading/LoadingPage") then
      return
    end
    item:check_unlock_anim()
    return
  end
  self._pending_guide_unlock_anim = self._pending_guide_unlock_anim or {}
  self._pending_guide_unlock_anim[button_id] = true
end

function M:_refresh_common_btn_text()
  for _, item in pairs(self._common_btn_items) do
    item:refresh_text()
  end
end

function M:_refresh_bag_btn_ui()
  if OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateBag) then
    self:show_button(FunctionEntranceType.Bag)
    self:_refresh_social_bag_load()
  else
    self:hide_button(FunctionEntranceType.Bag)
  end
end

function M:_refresh_social_bag_load()
  local bag_item = self._common_btn_items[FunctionEntranceType.Bag]
  if bag_item then
    bag_item:refresh_social_bag_load(social_module:should_show_gather_load_info())
  end
end

function M:_press_bag()
  back_bag_module:try_open_bag_entrance()
end

function M:_ensure_accompanying_btn_tips()
  if not CsGameplayUtilitiesReactionUtil.IsInMutualBenefitTrain() then
    self:_set_accompanying_btn_tips_state(EUIState.Hide)
    return
  end
  if self._accompanying_btn_tips_loading then
    return
  end
  if self._accompanying_btn_tips then
    self:_set_accompanying_btn_tips_state(EUIState.Show)
    return
  end
  self._accompanying_btn_tips_loading = true
  self._accompanying_btn_tips = self:add_panel_async(accompanying_btn_tips_cls, nil, self._trans_top_line_1_left, function(loaded_panel)
    self._accompanying_btn_tips_loading = false
    if is_null(loaded_panel) then
      return
    end
    if not self.is_active or not CsGameplayUtilitiesReactionUtil.IsInMutualBenefitTrain() then
      self:_set_accompanying_btn_tips_state(EUIState.Hide)
      return
    end
    self:_set_accompanying_btn_tips_state(EUIState.Show)
  end)
end

function M:_set_accompanying_btn_tips_state(state)
  local tips = self._accompanying_btn_tips
  if tips == nil then
    return
  end
  tips:change_state(state)
  if state == EUIState.Show then
    tips:refresh_view()
  end
end

return M
