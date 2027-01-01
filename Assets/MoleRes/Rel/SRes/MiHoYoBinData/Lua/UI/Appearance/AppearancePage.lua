local M = G.Class("AppearancePage", G.UIWindow)
local base = G.UIWindow
local AppearanceQueryUtil = require("UI/Appearance/AppearanceQueryUtil")
local search_field_cls = "UI/Appearance/AppearanceSearchFieldPanel"
local preset_item_cls = "UI/Appearance/AppearancePresetItem"
local search_history_limit = 10
local LayoutVersion = CS.miHoYo.HYG.UI.LayoutVersion

local function load_search_history(limit)
  local result = {}
  local history_str = CsLocalSaveDataUtil.GetString(LocalSaveID.AppearanceSearchHistory, "")
  if not string.is_valid(history_str) then
    return result
  end
  for segment in string.gmatch(history_str, [[
[^
]+]]) do
    local normalized_segment = AppearanceQueryUtil.normalize_text(segment)
    if string.is_valid(normalized_segment) then
      table.insert(result, normalized_segment)
    end
    if limit <= #result then
      break
    end
  end
  return result
end

local function save_search_history(history_list)
  CsLocalSaveDataUtil.SetString(LocalSaveID.AppearanceSearchHistory, table.concat(history_list or {}, "\n"))
end

local all_cloth_pose = "ATLState_Avatar_BasicPerform_IdleAction"
local dress_up_holdable_pose = "ATLState_Avatar_ClothPose_ShowHandhelds"
local temp_player_owner = appearance_module.temp_player_owner and appearance_module.temp_player_owner.appearance or "appearance"
local pose_replay_delay = 0.15
local pose_replay_retry_max = 40
local btn_menu_state = {
  init_close = 0,
  open = 1,
  close = 2
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Appearance/AppearancePage"
  self.config.type = EUIType.Page
  self.config.scene_prefab_path = "Scene/Map/4_UI/SceneMap_UI_HuanZhuangXiTong"
  self.config.wait_previous_window_hide_until_show = true
  self._cur_tab_tog_type = appearance_module.tab_type.none
  self._cur_tab_id = -1
  self._tab_items = nil
  self._tbl_tab_data = nil
  self._sec_tab_items = nil
  self._cur_left_tog_id = -1
  self._clothing_panel = nil
  self._dressing_panel = nil
  self._suit_panel = nil
  self._cur_show_panel = nil
  self._color_panel = nil
  self._sort_items = nil
  self._cur_sort_type = appearance_module.sort_type.none
  self._last_sort_cls = nil
  self._cur_select_item_name = ""
  self._cur_attrib_id = -1
  self._follow_target = nil
  self._look_target = nil
  self._cur_cam_state = ""
  self._cur_idle_pose_tag = nil
  self._cur_display_pose_tag = nil
  self._animator_helper_style = nil
  self._state_group_style = nil
  self._coroutine_bg_cut = nil
  self._cur_bg_style = -1
  self._is_hide_cloth_by_part_ids = false
  self._is_bottom_menu_open = false
  self._bottom_menu_tween = nil
  self._preset_config_ids = nil
  self._preset_appearances = nil
  self._preset_attrib_type = nil
  self._cur_preset_idx = 0
  self._all_preset_data = nil
  self._preset_items = {}
  self._is_update_pose = false
  self._update_id = 0
  self._pose_delay_co = nil
  self._worn_suit_id = 0
  self._query_state = AppearanceQueryUtil.new_query_state()
  self._search_panel = nil
  self._is_search_expanded = false
  self._search_history = {}
  self._filter_groups_cache = nil
  self._filter_groups_cache_key = nil
  self._selected_item_id = 0
end

function M:on_create()
  base.on_create(self)
  self._clothing_panel = self:add_panel(appearance_module.clothing_panel_cls_name, self._trans_clothing_panel)
  self._dressing_panel = self:add_panel(appearance_module.dressing_panel_cls_name, self._trans_dressing_panel)
  self._suit_panel = self:add_panel(appearance_module.suit_panel_cls_name, self._trans_suit_panel)
  self._color_panel = self:add_panel(appearance_module.color_panel_cls_name, self._trans_color_panel)
  self:_add_ui_listener()
  self:_ensure_search_panel()
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_cam()
  self:_init_style_cmpt()
  self:_refresh_temp_player()
  if not self._show_by_stack then
    self:_init_data()
    self._is_bottom_menu_open = false
    self._ui_state_btn_menu:SetState(btn_menu_state.init_close)
  end
  self._cur_preset_idx = 0
  self._worn_suit_id = 0
  self:_init_preset_dropdown()
  self:_refresh_tab_list()
  CsPacketModuleUtil.RequestGetExpiredItemsByTags({
    EntityTagTags.Tags.clothing
  })
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._is_update_pose then
    self:_update_pose(self._update_id)
    self._is_update_pose = false
    self._update_id = 0
  end
end

function M:on_disable()
  self._dropdown_dark:Hide()
  base.on_disable(self)
  appearance_module:destroy_temp_player(temp_player_owner)
  CsGameplayUtilitiesCameraUtil.PopState(self._cur_cam_state)
  if not is_null(self._coroutine_bg_cut) then
    CsCoroutineManagerUtil.StopCoroutine(self._coroutine_bg_cut)
    self._coroutine_bg_cut = nil
  end
  self:_stop_pose_delay()
  self._cur_cam_state = ""
  if self._bottom_menu_tween then
    self._bottom_menu_tween:Kill(false)
    self._bottom_menu_tween = nil
  end
end

function M:on_destroy()
  self._dropdown_dark.onShowHide:RemoveListener(self._preset_dropdown_show_hide_callback)
  AppearanceQueryUtil.clear_item_cache()
  self._filter_groups_cache = nil
  self._filter_groups_cache_key = nil
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.onDailyRefresh, function()
    CsPacketModuleUtil.RequestGetExpiredItemsByTags({
      EntityTagTags.Tags.clothing
    })
  end)
  self:add_evt_listener(EventID.OutfitPresetListChanged, function()
    self:_init_preset_dropdown()
  end)
  self:add_evt_listener(EventID.Tutorial.OnTutorialStart, function(arg)
    if self._tab_items then
      for _, cls in ipairs(self._tab_items) do
        if cls:get_tab_ui() == appearance_module.tab_type.dress then
          if InputManagerIns:is_touch() then
            cls:active_tutorial_key(TutorialUIKey.ClothWindow_TogDressingBtnM)
          else
            cls:active_tutorial_key(TutorialUIKey.ClothWindow_TogDressingBtn)
          end
        elseif cls:get_id() == 3 then
          if InputManagerIns:is_touch() then
            cls:active_tutorial_key(TutorialUIKey.ClothWindow_TogTopBtnM)
          else
            cls:active_tutorial_key(TutorialUIKey.ClothWindow_TogTopBtn)
          end
        end
      end
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.expired_dialog_close_notify, function()
    self:refresh_on_expired()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:close_self()
  if appearance_module:attrib_is_need_save() or appearance_module:cloth_is_need_save() then
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("Appearance_Exit_Tips"), UIUtil.get_text_by_id("Appearance_Exit_button2"), UIUtil.get_text_by_id("Appearance_Exit_button1"))
    popup:set_callbacks(function()
      self:_apply_and_close()
    end, function()
      base.close_self(self)
    end)
    popup:set_style(ConfirmPopupStyle.NormalWithClose)
    popup:show()
    return
  end
  base.close_self(self)
  appearance_module:play_change_clothes_perform()
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_clear, pack(self, M._on_btn_clear_click))
  self:bind_callback(self._btn_refresh, pack(self, M._on_btn_refresh_click))
  self:bind_callback(self._btn_back, pack(self, M._on_btn_back_click))
  self:bind_callback(self._btn_next, pack(self, M._on_btn_next_click))
  self:bind_callback(self._btn_sort, pack(self, M._on_btn_sort_click))
  self:bind_callback(self._btn_save, pack(self, M._on_btn_save_click))
  if not_null(self._btn_apply) then
    self:bind_callback(self._btn_apply, pack(self, M._on_btn_apply_click))
  end
  self:bind_callback(self._tog_hide, pack(self, M._on_tog_hide_click))
  self:bind_callback(self._btn_bottom_menu, pack(self, M._on_btn_bottom_menu_click))
  self:bind_callback(self._btn_info, pack(self, M._on_btn_info_click))
  self:bind_callback(self._dropdown_dark, pack(self, M._on_preset_dropdown_changed))
  self._preset_dropdown_show_hide_callback = pack(self, M._on_preset_dropdown_show_hide)
  self._dropdown_dark.onShowHide:AddListener(self._preset_dropdown_show_hide_callback)
  self:bind_callback(self._btn_suit_effect, pack(self, M._on_btn_suit_effect_click))
  if not_null(self._btn_search) then
    self:bind_callback(self._btn_search, pack(self, M._on_btn_search_click))
  end
  if not_null(self._btn_filter) then
    self:bind_callback(self._btn_filter, pack(self, M._on_btn_filter_click))
  end
end

function M:_on_btn_suit_effect_click()
  local video_cfg = appearance_module:get_suit_magic_data(self._worn_suit_id)
  if is_null(video_cfg) or not string.is_valid(video_cfg.video) then
    return
  end
  local ctx = {
    title = video_cfg.videottitle or nil,
    desc = video_cfg.videodesc or nil,
    video_path = video_cfg.video,
    auto_play = true,
    is_loop = true,
    can_skip = true
  }
  UIManagerInstance:open("UI/CommonUI/VideoPreviewDialog", ctx)
end

function M:_on_btn_close_click()
  if self._pop_up_sort:IsShow() then
    self._pop_up_sort:Hide()
    return
  end
  self:close_self()
end

function M:_on_btn_clear_click()
  if self._cur_show_panel:take_off_all() then
    self._color_panel:refresh_select()
    self:_sync_selected_item_state()
    self:refresh_undo_and_redo_btn()
    self._is_update_pose = true
  end
end

function M:_on_btn_refresh_click()
  if self._cur_show_panel:reset() then
    self._color_panel:refresh_select()
    self:_sync_selected_item_state()
    self:refresh_undo_and_redo_btn()
    self._is_update_pose = true
  end
end

function M:_on_btn_back_click()
  local cfg_id = self._cur_show_panel:undo()
  if cfg_id then
    self._color_panel:refresh_select()
    if 0 < cfg_id then
      self:notify_item_operated(cfg_id, true, true)
    else
      self:_sync_selected_item_state()
      self._is_update_pose = true
    end
    self:refresh_undo_and_redo_btn()
  end
end

function M:_on_btn_next_click()
  local cfg_id = self._cur_show_panel:redo()
  if cfg_id then
    self._color_panel:refresh_select()
    if 0 < cfg_id then
      self:notify_item_operated(cfg_id, true, true)
    else
      self:_sync_selected_item_state()
      self._is_update_pose = true
    end
    self:refresh_undo_and_redo_btn()
  end
end

function M:_on_btn_sort_click()
end

function M:_on_btn_save_click()
  if appearance_module:try_block_dress_up_with_tip() then
    return
  end
  local data = self:_get_cur_preset_data()
  if is_null(data) then
    return
  end
  if data.IsFromServer then
    if appearance_module:is_preset_same_as_current_cache(data.PresetId) then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("ChangeClothes_UI_text8"))
      return
    end
    local popup = UIUtil.get_confirm_popup()
    popup:set_texts(UIUtil.get_text_by_id("ChangeClothes_UI_text5"), UIUtil.get_text_by_id("ChangeClothes_UI_text6"), UIUtil.get_text_by_id("ChangeClothes_UI_text7"))
    popup:set_callbacks(function()
      if appearance_module:try_block_dress_up_with_tip() then
        return
      end
      self:_save_to_current_preset()
    end)
    popup:show()
    return
  end
  self:_save_to_current_preset()
end

function M:_on_btn_apply_click(is_close)
  if appearance_module:try_block_dress_up_with_tip() then
    return false
  end
  local from_hair_dyeing = self._extra_data and self._extra_data.from_hair_dyeing
  local has_saved = is_close and appearance_module:save_all() or appearance_module:save_all_not_init()
  if from_hair_dyeing and hair_dyeing_module ~= nil then
    hair_dyeing_module:mark_need_refresh_from_appearance()
  end
  if has_saved then
    self:refresh_undo_and_redo_btn()
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.appearance_save, "AppearanceSave", {})
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("ChangeClothes_UI_Tips2"))
  end
  return true
end

function M:_apply_and_close()
  if self:_on_btn_apply_click(true) == false then
    return
  end
  local from_little_corner = self._extra_data and self._extra_data.from_little_corner
  self:close_self()
  if from_little_corner then
    little_corner_module:close_all_related_windows()
  end
end

function M:_on_tog_hide_click(is_on)
  self._is_hide_cloth_by_part_ids = not is_on
  self:_set_cloth_show_state(is_on)
end

function M:_set_cloth_show_state(is_show)
  appearance_module:set_cloth_show_state_by_part_ids({
    15,
    16,
    17,
    18
  }, is_show)
end

function M:_on_btn_bottom_menu_click()
  self._is_bottom_menu_open = not self._is_bottom_menu_open
  if self._bottom_menu_tween then
    self._bottom_menu_tween:Kill(false)
  end
  if self._is_bottom_menu_open then
    self._ui_state_btn_menu:SetState(btn_menu_state.open)
  else
    self._ui_state_btn_menu:SetState(btn_menu_state.close)
  end
end

function M:_on_btn_info_click()
  if is_null(self._cur_show_panel) or self._selected_item_id <= 0 then
    return
  end
  item_module:open_item_info_dialog(self._selected_item_id)
end

function M:_on_btn_rename_click(data)
  if appearance_module:try_block_outfit_rename_with_tip() then
    return
  end
  if is_null(data) then
    return
  end
  local preset_id = data.PresetId
  local cur_name = data.Name
  if not string.is_valid(cur_name) then
    cur_name = ""
  end
  local edit_data = {
    title = UIUtil.get_text_by_id("ChangeClothes_UI_text2"),
    confirm_callback = function(new_name)
      self:_confirm_rename(preset_id, new_name)
    end,
    confirm_btn_text = UIUtil.get_text_by_id("Photo_Delete_Check4"),
    init_input_txt = cur_name,
    max_char_limit = 12
  }
  self._dropdown_dark:Hide()
  UIManagerInstance:open("UI/CommonUI/CommonNameEditDialog", edit_data)
end

function M:_confirm_rename(preset_id, new_name)
  appearance_module:rename_outfit_preset(preset_id, new_name)
end

function M:_init_data()
  self._cur_idle_pose_tag = nil
  self._cur_display_pose_tag = nil
  self._cur_left_tog_id = -1
  self._cur_bg_style = -1
  self._cur_tab_id = -1
  if self._extra_data ~= nil then
    self._cur_tab_tog_type = self._extra_data.type
    self._preset_config_ids = self._extra_data.preset_config_ids
    self._preset_appearances = self._extra_data.preset_appearances
    self._preset_attrib_type = self._extra_data.preset_attrib_type
  else
    self._cur_tab_tog_type = appearance_module.tab_type.none
    self._preset_config_ids = nil
    self._preset_appearances = nil
    self._preset_attrib_type = nil
  end
  self._tbl_tab_data = {}
end

function M:_apply_preset()
  local has_cloth = self._preset_config_ids and #self._preset_config_ids > 0
  local has_appearance = self._preset_appearances and 0 < #self._preset_appearances
  if not has_cloth and not has_appearance then
    return
  end
  if has_cloth then
    appearance_module:take_off_all_cloth()
    for _, config_id in ipairs(self._preset_config_ids) do
      local item = back_bag_module:get_item_from_manager_by_cfg_id(config_id, PlayerBagManagerType.Normal)
      if not is_null(item) then
        appearance_module:put_on_cloth_by_guid(item.GUID)
      end
    end
    self._preset_config_ids = nil
  end
  if has_appearance then
    for _, app in ipairs(self._preset_appearances) do
      if app.style_id then
        appearance_module:active_attrib_by_id(app.style_id)
        if app.color_ids then
          for region_idx, color_id in ipairs(app.color_ids) do
            appearance_module:active_color_by_block_id(app.style_id, region_idx, color_id)
          end
        end
      elseif app.source_style_id and app.color_ids then
        appearance_module:active_attrib_by_id(app.source_style_id)
        for region_idx, color_id in ipairs(app.color_ids) do
          appearance_module:active_color_by_block_id(app.source_style_id, region_idx, color_id)
        end
      end
    end
    self._preset_appearances = nil
  end
end

function M:_on_preset_dropdown_show_hide(is_show)
  self._state_dropdown:SetState(is_show and 1 or 0)
  if not is_show then
    for _, panel in ipairs(self._preset_items) do
      self:remove_panel(panel)
    end
    self._preset_items = {}
    return
  end
  local scroll_rect = self._dropdown_dark:GetComponentInChildren(typeof(ScrollRect))
  if is_null(scroll_rect) or is_null(scroll_rect.content) then
    return
  end
  local option_index = 0
  local content = scroll_rect.content
  for i = 0, content.childCount - 1 do
    local item = content:GetChild(i)
    if item.gameObject.activeSelf then
      local data = self._all_preset_data and self._all_preset_data[option_index]
      local panel = self:add_panel(preset_item_cls, item)
      panel:set_data(i, data, pack(self, M._on_btn_rename_click), self._dropdown_dark.options[option_index].text)
      table.insert(self._preset_items, panel)
      option_index = option_index + 1
    end
  end
end

function M:_get_cur_preset_data()
  if not self._all_preset_data or self._cur_preset_idx <= 0 then
    return nil
  end
  return self._all_preset_data[self._cur_preset_idx]
end

function M:_init_preset_dropdown()
  self._dropdown_dark:ClearOptions()
  self._all_preset_data = list_to_table(CsAppearanceModuleUtil.GetAllOutfitPresetData())
  local scene_option = Dropdown.OptionData()
  scene_option.text = UIUtil.get_text_by_id("ChangeClothes_UI_text3")
  self._dropdown_dark.options:Add(scene_option)
  self._state_dropdown:SetState(0)
  local total = #self._all_preset_data
  local active_idx = self._cur_preset_idx
  for i = 1, total do
    local data = self._all_preset_data[i]
    local name = data.Name
    if not string.is_valid(name) then
      name = UIUtil.get_text_by_id("ChangeClothes_UI_text1") .. tostring(i)
    end
    local option = Dropdown.OptionData()
    option.text = name
    self._dropdown_dark.options:Add(option)
  end
  self._cur_preset_idx = active_idx
  self._dropdown_dark:SetValueWithoutNotify(active_idx)
  self._dropdown_dark:RefreshShownValue()
  for i, panel in ipairs(self._preset_items) do
    local option_index = i - 1
    panel:set_data(i, self._all_preset_data[option_index], pack(self, M._on_btn_rename_click), self._dropdown_dark.options[option_index].text)
  end
  self:_refresh_save_btn_state()
end

function M:_do_apply_outfit_preset(preset_id)
  local invalid_ids = appearance_module:apply_outfit_preset(preset_id)
  if invalid_ids and invalid_ids.Count > 0 then
    UIUtil.show_tips(UIUtil.get_text_by_id("ChangeClothes_Time_Tips2"))
    appearance_module:save_current_outfit_preset(preset_id)
  end
  self:_refresh_ui_after_dressup()
end

function M:_restore_scene_appearance()
  appearance_module:restore_scene_appearance()
  self:_refresh_ui_after_dressup()
end

function M:_refresh_ui_after_dressup()
  if not is_null(self._cur_show_panel) then
    self._cur_show_panel:refresh_cur()
  end
  self._color_panel:refresh_select()
  self:refresh_undo_and_redo_btn()
  self:_sync_selected_item_state()
  self:_refresh_color_panel_show_state()
end

function M:_on_preset_dropdown_changed(val)
  if val == self._cur_preset_idx then
    return
  end
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.appearance_switch_preset, "AppearanceSwitchPreset", {})
  self._cur_preset_idx = val
  self:_refresh_save_btn_state()
  if val <= 0 then
    self:_restore_scene_appearance()
    return
  end
  local data = self._all_preset_data[val]
  if is_null(data) then
    return
  end
  self:_do_apply_outfit_preset(data.PresetId)
end

function M:_save_to_current_preset()
  local data = self:_get_cur_preset_data()
  if is_null(data) then
    return
  end
  appearance_module:save_current_outfit_preset(data.PresetId)
end

function M:_refresh_save_btn_state()
  local is_scene_option = self._cur_preset_idx <= 0
  UIUtil.set_active(self._btn_save, not is_scene_option)
  UIUtil.set_active(self._btn_rename, false)
end

function M:_refresh_tab_list()
  local tab_list = appearance_module:get_clothes_tab_list()
  if self._tab_items == nil then
    self._tab_items = {}
  end
  local max_num = math.max(#self._tab_items, #tab_list)
  local last_select_cls, select_cls
  for i = 1, max_num do
    local tab_cfg = tab_list[i]
    local cls = self._tab_items[i]
    if cls == nil and tab_cfg then
      local go = self._tab_list_binder:AddItem(0)
      cls = self:add_panel(appearance_module.type_tog_item_cls_name, go)
      self:bind_callback(cls:get_tog(), function(is_on)
        self:_on_tab_click(is_on, cls)
      end)
      self._tab_items[i] = cls
    end
    if cls:get_tog().isOn then
      last_select_cls = cls
    end
    cls:refresh(tab_cfg)
    if tab_cfg.ui == appearance_module.tab_type.dress then
      if InputManagerIns:is_touch() then
        cls:active_tutorial_key(TutorialUIKey.ClothWindow_TogDressingBtnM)
      else
        cls:active_tutorial_key(TutorialUIKey.ClothWindow_TogDressingBtn)
      end
    elseif tab_cfg.id == 3 then
      if InputManagerIns:is_touch() then
        cls:active_tutorial_key(TutorialUIKey.ClothWindow_TogTopBtnM)
      else
        cls:active_tutorial_key(TutorialUIKey.ClothWindow_TogTopBtn)
      end
    end
    if self._cur_tab_tog_type == appearance_module.tab_type.none then
      if i == 1 then
        select_cls = cls
      end
    elseif tab_cfg.ui == self._cur_tab_tog_type then
      select_cls = cls
    end
  end
  if select_cls == nil and #self._tab_items > 0 then
    select_cls = self._tab_items[1]
  end
  if select_cls then
    if select_cls:get_tog().isOn then
      self._cur_tab_tog_type = select_cls:get_tab_ui()
      self._cur_tab_id = select_cls:get_id()
      self:_change_tab(self._cur_tab_tog_type)
    else
      select_cls:get_tog().isOn = true
    end
  end
  if last_select_cls ~= nil and last_select_cls ~= select_cls then
    last_select_cls:get_tog().isOn = false
  end
end

function M:_on_tab_click(is_on, cls)
  if is_on then
    local tab_ui = cls:get_tab_ui()
    if self._cur_tab_tog_type == tab_ui and self._cur_tab_id == cls:get_id() then
      return
    end
    self._cur_tab_tog_type = tab_ui
    self._cur_tab_id = cls:get_id()
    self:_change_tab(tab_ui)
    UIUtil.set_active(self._btn_sort, tab_ui ~= appearance_module.tab_type.suit)
  end
end

function M:_get_preset_sec_tab_id(tab_id)
  if self._preset_attrib_type == nil or self._preset_attrib_type <= 0 then
    return nil
  end
  local ids = appearance_module:get_change_outfit_ids_by_tab_id(tab_id) or {}
  for _, id in ipairs(ids) do
    local cfg = ExcelDataUtil.get_value(typeof(BChangeOutfitCfg), id)
    if cfg ~= nil and (cfg.unlocktype_item == self._preset_attrib_type or cfg.unlocktypeitem == self._preset_attrib_type) then
      return id
    end
  end
  return nil
end

function M:_change_tab(cur_type)
  appearance_module:update_player_euler_angles_y(0)
  if string.is_valid(self._cur_cam_state) then
    CsGameplayUtilitiesCameraUtil.PopState(self._cur_cam_state)
  end
  local is_mobile = UIAdaptiveUtils.layoutVersion == LayoutVersion.Mobile
  self._cur_cam_state = is_mobile and "AppearancePage1Mobile" or "AppearancePage1"
  local all_panels = {
    self._clothing_panel,
    self._dressing_panel,
    self._suit_panel
  }
  if cur_type == appearance_module.tab_type.dress then
    self._cur_show_panel = self._dressing_panel
    self._cur_cam_state = is_mobile and "AppearancePage2Mobile" or "AppearancePage2"
  elseif cur_type == appearance_module.tab_type.suit then
    self._cur_show_panel = self._suit_panel
  else
    self._cur_show_panel = self._clothing_panel
  end
  for _, panel in ipairs(all_panels) do
    panel:set_active(panel == self._cur_show_panel)
  end
  if self._tbl_tab_data[self._cur_tab_id] == nil then
    self._tbl_tab_data[self._cur_tab_id] = {
      select_id = self:_get_preset_sec_tab_id(self._cur_tab_id) or -1
    }
  end
  self:_play_tab_switch_anim()
  self:refresh_undo_and_redo_btn()
  UIUtil.set_active(self._btn_clear, cur_type ~= appearance_module.tab_type.dress)
  UIUtil.set_active(self._tog_hide, cur_type == appearance_module.tab_type.dress)
  if cur_type == appearance_module.tab_type.dress then
    self._tog_hide.isOn = not self._is_hide_cloth_by_part_ids
  end
  if self._is_hide_cloth_by_part_ids then
    self:_set_cloth_show_state(cur_type ~= appearance_module.tab_type.dress)
  end
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform(self._cur_cam_state, self._follow_target, self._look_target)
  self:_refresh_sec_tab_ui()
end

function M:_refresh_sec_tab_ui()
  local ids = appearance_module:get_change_outfit_ids_by_tab_id(self._cur_tab_id) or {}
  local hide_sec = #ids <= 1
  self._is_hide_sec = hide_sec
  UIUtil.set_active(self._sec_tab_list_binder.gameObject, not hide_sec)
  if self._sec_tab_items == nil then
    self._sec_tab_items = {}
  end
  local max_num = math.max(#self._sec_tab_items, #ids)
  local select_index = 1
  local select_cls, last_select_cls
  local preset_select_id = self:_get_preset_sec_tab_id(self._cur_tab_id)
  local cur_select_id = preset_select_id or self._tbl_tab_data[self._cur_tab_id].select_id
  if preset_select_id ~= nil then
    self._tbl_tab_data[self._cur_tab_id].select_id = preset_select_id
    self._cur_left_tog_id = -1
    self._preset_attrib_type = nil
  end
  for i = 1, max_num do
    local id = ids[i]
    local cls = self._sec_tab_items[i]
    if cls == nil and id then
      local go = self._sec_tab_list_binder:AddItem(0)
      cls = self:add_panel(appearance_module.sec_type_tog_item_cls_name, go)
      self:bind_callback(cls:get_tog(), function(is_on)
        self:_on_sec_tab_click(is_on, cls)
      end)
      self._sec_tab_items[i] = cls
    end
    if cls then
      if id then
        cls:refresh(id)
        if cur_select_id == id then
          select_cls = cls
          select_index = i
        end
      else
        cls:refresh(nil)
      end
      if cls:get_tog().isOn then
        last_select_cls = cls
      end
    end
  end
  if select_cls == nil and 0 < #ids then
    select_cls = self._sec_tab_items[1]
    select_index = 1
  end
  if select_cls then
    if select_cls:get_tog().isOn or hide_sec then
      self:_on_sec_tab_click(true, select_cls)
    else
      select_cls:get_tog().isOn = true
    end
  end
  if last_select_cls and last_select_cls ~= select_cls then
    last_select_cls:get_tog().isOn = false
  end
  if not hide_sec then
    LayoutRebuilder.ForceRebuildLayoutImmediate(self._scroll_leftlistl2.content)
    self._scroll_leftlistl2:SetLayoutHorizontal()
    max_num = 0 < max_num and max_num or 1
    local scroll_value = select_index <= 1 and 0 or select_index / max_num
    self._scroll_leftlistl2.horizontalNormalizedPosition = scroll_value
  end
end

function M:_on_sec_tab_click(is_on, cls)
  if is_on then
    local id = cls:get_id()
    if self._cur_left_tog_id == id then
      return
    end
    if not self._is_auto_switching_tab then
      self:_reset_query()
    end
    self._cur_left_tog_id = id
    self:_refresh_bg_style(id)
    self._tbl_tab_data[self._cur_tab_id].select_id = id
    self._cur_sort_type = appearance_module.sort_type.default
    self._cur_select_item_name = ""
    self:_refresh_cur_show_panel()
    self:_refresh_sort_ui()
    self:_sync_selected_item_state()
    self:_refresh_color_panel_show_state()
    self._color_panel:play_tab_switch_anim()
    local cfg = ExcelDataUtil.get_value(typeof(BChangeOutfitCfg), id)
    if cfg then
      local sub_title = cfg.sectypename
      if not self._is_hide_sec then
        local tab_cfg = ExcelDataUtil.get_value(typeof(BChangeClothesTabCfg), self._cur_tab_id)
        if tab_cfg and string.is_valid(tab_cfg.name) then
          sub_title = tab_cfg.name .. "/" .. sub_title
        end
      end
      UIUtil.set_text(self._txt_sub_title, sub_title)
    end
  end
end

function M:set_select_item_name(name_str, cfg_id)
  self._selected_item_id = cfg_id or 0
  self._cur_select_item_name = name_str or ""
  self:_refresh_select_tog_name()
end

function M:notify_item_operated(cfg_id, is_worn, need_validate)
  self._is_update_pose = true
  self._update_id = cfg_id or 0
  if not is_worn then
    self:_sync_selected_item_state()
    return
  end
  if need_validate then
    local cur_type = self._cur_tab_tog_type
    local belongs = false
    if cur_type == appearance_module.tab_type.suit then
      belongs = true
    else
      belongs = CsAppearanceManagerUtil.IsCfgIdInCurrentTab(cfg_id)
    end
    if not belongs then
      self:_sync_selected_item_state()
      return
    end
  end
  if cfg_id and 0 < cfg_id then
    self:set_select_item_name(item_module:get_item_name_by_id(cfg_id), cfg_id)
  end
end

function M:_refresh_select_tog_name()
  UIUtil.set_text(self._txt_select_tog_name, self._cur_select_item_name)
  UIUtil.set_active(self._btn_info, self._cur_select_item_name ~= "" and self._cur_tab_tog_type ~= appearance_module.tab_type.dress)
end

function M:_sync_selected_item_state()
  if is_null(self._cur_show_panel) then
    self:set_select_item_name("", 0)
    self._update_id = 0
    return
  end
  local cfg_id = 0
  local cur_type = self._cur_tab_tog_type
  local change_outfit_cfg_id = self._tbl_tab_data[self._cur_tab_id].select_id
  if cur_type == appearance_module.tab_type.suit then
    cfg_id = CsAppearanceManagerUtil.GetFirstWornSuitId()
    self._worn_suit_id = cfg_id
  elseif cur_type == appearance_module.tab_type.cloth then
    cfg_id = CsAppearanceManagerUtil.GetFirstWornClothCfgId(change_outfit_cfg_id, self._cur_sort_type)
  elseif cur_type == appearance_module.tab_type.dress then
    cfg_id = CsAppearanceManagerUtil.GetFirstActiveAttribId(change_outfit_cfg_id, self._cur_sort_type)
    self._cur_attrib_id = cfg_id
  end
  self._update_id = cfg_id
  self._is_update_pose = true
  if cfg_id <= 0 then
    self:set_select_item_name("", 0)
    return
  end
  self:set_select_item_name(item_module:get_item_name_by_id(cfg_id), cfg_id)
end

function M:_refresh_cur_show_panel()
  if not is_null(self._cur_show_panel) then
    self._cur_attrib_id = 0
    local id = self._tbl_tab_data[self._cur_tab_id].select_id
    local tags = list_to_table(CsAppearanceManagerUtil.GetTagsByChangeOutfitCfgId(id) or {})
    self._cur_show_panel:refresh(tags, self._cur_sort_type, id)
    self:_refresh_select_tog_name()
  end
end

function M:_refresh_color_panel_show_state()
  local outfit_id = self._tbl_tab_data[self._cur_tab_id].select_id
  local is_show_color = CsDyeingModuleUtil.IsHasHairAssetData(self._cur_attrib_id) and not self._cur_show_panel:is_empty()
  self._color_panel:set_active(is_show_color)
  if is_show_color then
    self._color_panel:refresh(outfit_id, self._cur_attrib_id)
  end
end

function M:refresh_undo_and_redo_btn()
  self._btn_next.interactable = self._cur_show_panel:is_can_redo()
  self._btn_back.interactable = self._cur_show_panel:is_can_undo()
end

function M:set_attrib_id(attrib_id)
  self._cur_attrib_id = attrib_id
  self:_refresh_color_panel_show_state()
end

function M:refresh_color_items()
  self._color_panel:refresh_items()
end

function M:refresh_on_expired()
  appearance_module:refresh_temp_player_from_cache()
  self:_refresh_cur_show_panel()
  self:_sync_selected_item_state()
  self:_refresh_color_panel_show_state()
  self:refresh_undo_and_redo_btn()
end

function M:_update_pose(id)
  local val = id or 0
  local outfit_id = self._cur_left_tog_id or 0
  local display_tag, idle_tag
  local cur_type = self._cur_tab_tog_type
  if 0 < val then
    if cur_type == appearance_module.tab_type.suit then
      display_tag = CsAppearanceManagerUtil.GetSuitPoseDisplayTag(val)
      idle_tag = CsAppearanceManagerUtil.GetSuitPoseIdleTag(val)
      self._worn_suit_id = val
    elseif cur_type == appearance_module.tab_type.cloth then
      local infos = CsAppearanceManagerUtil.GetClothPoseTagsByCfgId(val)
      display_tag = infos[0]
      idle_tag = infos[1]
      self._worn_suit_id = tonumber(infos[2]) or 0
    end
  elseif 0 < self._worn_suit_id and cur_type ~= appearance_module.tab_type.dress then
    display_tag = CsAppearanceManagerUtil.GetSuitPoseDisplayTag(self._worn_suit_id)
    idle_tag = CsAppearanceManagerUtil.GetSuitPoseIdleTag(self._worn_suit_id)
  end
  if not string.is_valid(display_tag) or display_tag == "null" then
    display_tag = CsAppearanceManagerUtil.GetTabPoseDisplayTag(outfit_id)
  end
  if not string.is_valid(idle_tag) or idle_tag == "null" then
    idle_tag = CsAppearanceManagerUtil.GetTabPoseIdleTag(outfit_id)
  end
  if not string.is_valid(idle_tag) then
    idle_tag = all_cloth_pose
  end
  local worn_suit = CsAppearanceManagerUtil.GetFirstWornSuitId()
  if cur_type == appearance_module.tab_type.dress and 0 < worn_suit and 0 < appearance_module:get_suit_magic_id(worn_suit) then
    display_tag = CsAppearanceManagerUtil.GetSuitPoseDisplayTag(worn_suit)
    idle_tag = CsAppearanceManagerUtil.GetSuitPoseIdleTag(worn_suit)
  end
  self:_play_pose(display_tag, idle_tag)
  self:_refresh_suit_effect_btn(cur_type, val)
end

function M:_refresh_suit_effect_btn(cur_type, cloth_id)
  local is_judge = false
  if cur_type ~= appearance_module.tab_type.suit then
    local suit_magic_id = appearance_module:get_suit_magic_id_by_cloth_id(cloth_id)
    if suit_magic_id ~= 0 and (suit_magic_id == self._worn_suit_id or appearance_module:is_complete_suit_by_suit_id(suit_magic_id)) then
      self._worn_suit_id = suit_magic_id
      is_judge = true
    end
  else
    is_judge = true
  end
  local is_show_suit_effect = is_judge and 0 < self._worn_suit_id and 0 < appearance_module:get_suit_magic_id(self._worn_suit_id)
  UIUtil.set_active(self._btn_suit_effect, is_show_suit_effect)
end

function M:_play_pose(display_tag, idle_tag)
  if not string.is_valid(display_tag) or display_tag == "null" then
    display_tag = ""
  end
  if not string.is_valid(idle_tag) then
    idle_tag = all_cloth_pose
  end
  if not CsAppearanceManagerUtil.IsTempPlayerDressUpReady() then
    self:_schedule_pose_replay()
    return false
  end
  if self._cur_display_pose_tag == display_tag and self._cur_idle_pose_tag == idle_tag then
    return true
  end
  self._cur_display_pose_tag = display_tag
  self._cur_idle_pose_tag = idle_tag
  appearance_module:play_dress_up_pose(display_tag, idle_tag)
  return true
end

function M:_stop_pose_delay()
  if self._pose_delay_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._pose_delay_co)
    self._pose_delay_co = nil
  end
end

function M:_schedule_pose_replay(retry_left)
  self:_stop_pose_delay()
  retry_left = retry_left or pose_replay_retry_max
  if retry_left <= 0 then
    return
  end
  self._pose_delay_co = CsCoroutineManagerUtil.Invoke(pose_replay_delay, function()
    self._pose_delay_co = nil
    if is_null(self.game_obj) or not self.is_active then
      return
    end
    if not CsAppearanceManagerUtil.IsTempPlayerDressUpReady() then
      self:_schedule_pose_replay(retry_left - 1)
      return
    end
    self._cur_display_pose_tag = nil
    self._cur_idle_pose_tag = nil
    self:_sync_selected_item_state()
    self:_update_pose(self._update_id)
    self._is_update_pose = false
    self._update_id = 0
  end)
end

function M:_check_holdable_pose()
  if self._cur_tab_tog_type ~= appearance_module.tab_type.cloth and self._cur_tab_tog_type ~= appearance_module.tab_type.suit then
    return false
  end
  if not appearance_module:is_holding_dress_up_holdable() then
    return false
  end
  if self._cur_idle_pose_tag == dress_up_holdable_pose then
    return true
  end
  self._cur_idle_pose_tag = dress_up_holdable_pose
  return true
end

function M:_refresh_sort_ui()
  if self._sort_items == nil then
    self._sort_items = {}
  end
  local sort_types
  if self._cur_tab_tog_type == appearance_module.tab_type.dress then
    sort_types = appearance_module.dressing_sort
  else
    sort_types = appearance_module.clothing_sort
  end
  local max_num = math.max(#sort_types, #self._sort_items)
  for i = 1, max_num do
    local sort_type = sort_types[i]
    local cls = self._sort_items[i]
    if cls == nil then
      cls = self:add_panel(common_ui_module.sort_item_cls_name, self._trans_sort_item_parent:AddChildFromPrefab(self._trans_sort_item))
      self:bind_callback(cls:get_btn(), function()
        if self._cur_sort_type == cls:get_sort_type() then
          self._pop_up_sort:Hide()
          return
        end
        self._cur_sort_type = cls:get_sort_type()
        if self._last_sort_cls ~= nil then
          self._last_sort_cls:refresh_select(false)
        end
        cls:refresh_select(true)
        self._last_sort_cls = cls
        self._pop_up_sort:Hide()
        self:_refresh_cur_show_panel()
      end)
      self._sort_items[i] = cls
    end
    if sort_type == self._cur_sort_type then
      self._last_sort_cls = cls
    end
    cls:refresh(sort_type, self._cur_sort_type)
  end
end

function M:_init_style_cmpt()
  self._animator_helper_style = UIUtil.find_cmpt(self.ui_scene_obj, "Art/Mesh/style_group", typeof(UIAnimatorHelper))
  self._state_group_style = UIUtil.find_cmpt(self.ui_scene_obj, "Art/Mesh/style_group/anim_style", typeof(UIStateChangeGroup))
end

function M:_play_tab_switch_anim()
  if self._cur_tab_tog_type == appearance_module.tab_type.dress then
    self:_set_animator_trigger("pos_1_to_2")
  else
    self:_set_animator_trigger("pos_2_to_1")
  end
end

function M:_refresh_bg_style(id)
  local style_type = 0
  if 0 < id then
    local cfg = ExcelDataUtil.get_value(typeof(BChangeOutfitCfg), id)
    if not_null(cfg) then
      style_type = cfg.styletype - 1
    end
  end
  if self._cur_bg_style == style_type then
    return
  end
  self._cur_bg_style = style_type
  self:_set_animator_trigger("switch")
  if not is_null(self._coroutine_bg_cut) then
    CsCoroutineManagerUtil.StopCoroutine(self._coroutine_bg_cut)
    self._coroutine_bg_cut = nil
  end
  self._coroutine_bg_cut = CsCoroutineManagerUtil.InvokeAfterFrames(0.3, function()
    self._state_group_style:SetState(style_type)
  end)
end

function M:_set_animator_trigger(trigger_name, call_back)
  if not_null(self._animator_helper_style) and string.is_valid(trigger_name) then
    self._animator_helper_style:SetTriggerWithCallback(trigger_name, function()
      if call_back then
        call_back()
      end
    end, false)
  end
end

function M:_refresh_cam()
  self._follow_target = UIUtil.find_trans(self.ui_scene_obj, "Art/FollowTarget")
  self._look_target = UIUtil.find_trans(self.ui_scene_obj, "Art/LookTarget")
end

function M:_refresh_temp_player()
  local player_root = UIUtil.find_trans(self.ui_scene_obj, "Art/PlayerRoot")
  appearance_module:create_temp_player(player_root, temp_player_owner)
  CsAppearanceManagerUtil.SetOnTempPlayerReadyCallback(function()
    if self._extra_data and self._extra_data.from_hair_dyeing then
      self:_refresh_ui_after_dressup()
      self:_schedule_pose_replay()
      return
    end
    local has_preset = self._preset_config_ids and #self._preset_config_ids > 0 or self._preset_appearances and 0 < #self._preset_appearances
    if has_preset then
      self:_apply_preset()
      self:_refresh_ui_after_dressup()
      return
    end
    local data = self:_get_cur_preset_data()
    if is_null(data) then
      self:_refresh_ui_after_dressup()
      return
    end
    self:_do_apply_outfit_preset(data.PresetId)
  end)
end

function M:get_query_state()
  return self._query_state
end

function M:_ensure_search_panel(on_ready)
  if is_null(self._search_field_root) then
    return
  end
  if self._search_panel ~= nil then
    if on_ready and not is_null(self._search_panel.game_obj) then
      on_ready(self._search_panel)
    end
    return
  end
  self._search_history = load_search_history(search_history_limit)
  self._search_panel = self:add_panel_async(search_field_cls, {
    history_list = self._search_history,
    history_limit = search_history_limit,
    normalizer = AppearanceQueryUtil.normalize_text,
    on_record_history = function(text)
      self._search_history = AppearanceQueryUtil.record_history(text, self._search_history, search_history_limit)
      save_search_history(self._search_history)
      return self._search_history, search_history_limit
    end
  }, self._search_field_root, function(panel)
    self._search_panel = panel
    panel:set_callbacks({
      on_submit = function(text)
        self:_apply_search_text(text)
      end,
      on_clear = function()
        self:_apply_search_text("")
      end,
      on_request_close = function()
        self:_close_search_shell()
      end
    })
    self:_refresh_search_shell_state()
    if on_ready then
      on_ready(panel)
    end
  end)
end

function M:_on_btn_search_click()
  if self._is_search_expanded then
    self:_ensure_search_panel(function(panel)
      panel:request_submit("button", nil, true)
    end)
  else
    self:_open_search_shell()
  end
end

function M:_open_search_shell()
  self._is_search_expanded = true
  self:_refresh_search_shell_state()
  self:_ensure_search_panel(function(panel)
    panel:open()
  end)
end

function M:_close_search_shell()
  self._is_search_expanded = false
  self:_refresh_search_shell_state()
end

function M:_apply_search_text(text)
  local normalized = AppearanceQueryUtil.normalize_text(text)
  if self._search_panel and not is_null(self._search_panel.game_obj) then
    self._search_panel:sync_applied_text(normalized)
  end
  if string.is_valid(normalized) then
    self._is_search_expanded = true
  end
  if self._query_state.search_text == normalized then
    self:_refresh_search_shell_state()
    return
  end
  self._query_state.search_text = normalized
  self:_refresh_search_shell_state()
  self:_apply_query_refresh()
end

function M:_on_btn_filter_click()
  local groups = self:_build_filter_groups()
  appearance_module:open_appearance_filter_dialog({
    title_text_id = "Appearance_Filter_Title",
    groups = groups,
    selected = AppearanceQueryUtil.clone_selected(self._query_state.selected),
    on_confirm = function(selected)
      self:_apply_filter_selected(selected)
    end
  })
end

function M:_is_rarity_only_sec_tab()
  if self._cur_tab_tog_type ~= appearance_module.tab_type.dress then
    return false
  end
  local id = self._cur_left_tog_id
  if id == nil or id <= 0 then
    return false
  end
  local cfg = ExcelDataUtil.get_value(typeof(BChangeOutfitCfg), id)
  if cfg == nil then
    return false
  end
  return cfg.unlocktype_item == appearance_module.appearance_attrib_type.hair_style
end

function M:_collect_tab_count_source()
  local cur_type = self._cur_tab_tog_type
  local default_sort = appearance_module.sort_type.default
  if cur_type == appearance_module.tab_type.suit then
    return {
      suit_list = appearance_module:get_suit_data_list()
    }
  end
  local id = self._cur_left_tog_id
  if id == nil or id <= 0 then
    return {}
  end
  if cur_type == appearance_module.tab_type.dress then
    return {
      cfg_ids = appearance_module:get_attrib_ids(id, default_sort, false)
    }
  end
  local tags = list_to_table(CsAppearanceManagerUtil.GetTagsByChangeOutfitCfgId(id) or {})
  return {
    guids = appearance_module:get_clothing_guids(tags, default_sort)
  }
end

function M:_build_filter_groups()
  if self._filter_groups_cache == nil or self._filter_groups_cache_key ~= self._cur_left_tog_id then
    self._filter_groups_cache = AppearanceQueryUtil.build_filter_groups({
      include_tag_categories = true,
      count_source = self:_collect_tab_count_source()
    })
    self._filter_groups_cache_key = self._cur_left_tog_id
  end
  if self:_is_rarity_only_sec_tab() then
    return AppearanceQueryUtil.select_groups(self._filter_groups_cache, {
      [AppearanceQueryUtil.rank_group_key] = true
    })
  end
  return self._filter_groups_cache
end

function M:_apply_filter_selected(selected)
  self._query_state.selected = selected or {}
  self:_refresh_search_shell_state()
  self:_apply_query_refresh()
end

function M:_sec_tab_has_content(id)
  local cur_type = self._cur_tab_tog_type
  local default_sort = appearance_module.sort_type.default
  local compiled = AppearanceQueryUtil.compile_query(self._query_state)
  if cur_type == appearance_module.tab_type.dress then
    local styles = appearance_module:get_attrib_ids(id, default_sort, false)
    for _, sid in ipairs(styles or {}) do
      if AppearanceQueryUtil.match_compiled(sid, compiled) then
        return true
      end
    end
    return false
  end
  local tags = list_to_table(CsAppearanceManagerUtil.GetTagsByChangeOutfitCfgId(id) or {})
  local guids = appearance_module:get_clothing_guids(tags, default_sort)
  for _, guid in ipairs(guids or {}) do
    if guid and 0 < guid then
      local item = back_bag_module:get_item_from_manager_by_guid(guid, PlayerBagManagerType.Normal)
      if not is_null(item) and AppearanceQueryUtil.match_compiled(item.ConFigID, compiled) then
        return true
      end
    end
  end
  return false
end

function M:_refresh_sec_tab_filter_state()
  local cur_type = self._cur_tab_tog_type
  if self._sec_tab_items == nil or cur_type == appearance_module.tab_type.suit then
    return false
  end
  local ids = appearance_module:get_change_outfit_ids_by_tab_id(self._cur_tab_id) or {}
  if #ids <= 1 then
    return false
  end
  local active = AppearanceQueryUtil.has_active_query(self._query_state)
  local first_valid_cls, first_valid_id
  local cur_has = true
  for i, cls in ipairs(self._sec_tab_items) do
    local id = ids[i]
    if cls and id then
      local has = true
      if active then
        has = self:_sec_tab_has_content(id)
      end
      if cls.set_grey then
        cls:set_grey(active and not has)
      end
      if has and first_valid_cls == nil then
        first_valid_cls = cls
        first_valid_id = id
      end
      if id == self._cur_left_tog_id then
        cur_has = has
      end
    end
  end
  if active and not cur_has and first_valid_cls ~= nil and first_valid_id ~= self._cur_left_tog_id then
    self._is_auto_switching_tab = true
    first_valid_cls:get_tog().isOn = true
    self._is_auto_switching_tab = false
    return true
  end
  return false
end

function M:_refresh_search_shell_state()
  if self._search_panel and not is_null(self._search_panel.game_obj) then
    if self._is_search_expanded then
      self._search_panel:change_state(EUIState.Show)
    elseif self._search_panel.is_active then
      self._search_panel:change_state(EUIState.Hide)
    end
    self._search_panel:sync_visibility(self._is_search_expanded)
  end
  local has_filter = AppearanceQueryUtil.has_active_filter(self._query_state)
  if not_null(self._img_filter_bg) then
    UIUtil.set_active(self._img_filter_bg, has_filter)
  end
end

function M:_apply_query_refresh()
  if is_null(self._cur_show_panel) then
    return
  end
  local switched = self:_refresh_sec_tab_filter_state()
  if not switched then
    self:_refresh_cur_show_panel()
  end
  self:_sync_selected_item_state()
  self:_refresh_color_panel_show_state()
end

function M:_reset_query()
  self._filter_groups_cache = nil
  self._filter_groups_cache_key = nil
  self._query_state = AppearanceQueryUtil.new_query_state()
  self._is_search_expanded = false
  if self._search_panel and not is_null(self._search_panel.game_obj) then
    self._search_panel:sync_reset()
  end
  self:_refresh_search_shell_state()
end

return M
