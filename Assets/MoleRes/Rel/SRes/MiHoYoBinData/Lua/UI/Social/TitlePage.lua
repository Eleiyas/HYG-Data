local M = G.Class("TitlePage", G.UIWindow)
local base = G.UIWindow
local title_item_class = "UI/Social/TitleItem"
local independent_title_item_class = "UI/Social/IndependentTitleItem"
local title_display_order = {
  pre = 0,
  after = 1,
  independent = 2
}
local UNEQUIP_TITLE_ID = 0
local UNEQUIP_TEXT_ID = "PLAYER_TITLE_CANCLE"

local function make_unequip_title_cfg(display_order)
  return {
    titleid = UNEQUIP_TITLE_ID,
    displayorder = display_order,
    displaygroup = 0,
    playertitlename = UIUtil.get_text_by_id(UNEQUIP_TEXT_ID) or "",
    playertitledes = "",
    is_unequip = true
  }
end

local function to_title_id(id)
  return tonumber(id) or 0
end

local function set_toggle_is_on(tog, is_on, notify)
  if not tog then
    return
  end
  if notify then
    tog.isOn = is_on
    return
  end
  tog.isOnValue = is_on
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Social/TitlePage"
  self.config.type = EUIType.Dialog
end

function M:on_create()
  base.on_create(self)
  self:bind_input_action()
  self._item_list = {}
  self._group_item_list = {}
  self._independent_item_list = {}
  self._independent_title_id = 0
  self._pre_title_id = 0
  self._after_title_id = 0
  self._equipped_independent_title_id = 0
  self._equipped_pre_title_id = 0
  self._equipped_after_title_id = 0
  self._pre_title = ""
  self._after_title = ""
  self._raw_pre_title = ""
  self._raw_after_title = ""
  self._display_group = nil
  self._group_selected_title_ids = {}
  self._gender_dropdown_syncing = false
  self._syncing_toggles = false
  self._is_independent_tab = false
  if self._txt_pre then
    UIUtil.set_text(self._txt_pre, "")
  end
  if self._txt_after then
    UIUtil.set_text(self._txt_after, "")
  end
  self:set_ui_culling(self._rect_culling, 0.95)
end

function M:_init_gender_dropdown()
  social_module.GenderDropdown.init(self, M._on_gender_dropdown_changed)
end

function M:_refresh_gender_dropdown()
  social_module.GenderDropdown.refresh(self)
end

function M:_on_gender_dropdown_changed(index)
  if self._gender_dropdown_syncing then
    return
  end
  social_module.GenderDropdown.apply(index)
end

function M:_on_gender_preference_changed(gender)
  social_module.GenderDropdown.on_preference_changed(self, gender, M._refresh_gender_preview)
end

function M:_refresh_gender_preview()
  self:_apply_title_preview_texts()
  for _, item in pairs(self._item_list) do
    if not_null(item) and item._cur_cfg and item.trans and item.trans.gameObject.activeSelf then
      item:refresh(item._cur_cfg)
    end
  end
  for _, item in pairs(self._group_item_list) do
    if not_null(item) and item._cur_cfg and item.trans and item.trans.gameObject.activeSelf then
      item:refresh(item._cur_cfg)
    end
  end
  for _, item in pairs(self._independent_item_list) do
    item:refresh_title()
  end
end

function M:on_enable()
  base.on_enable(self)
  local language_type_value = LocManagerIns:get_cur_lan_type()
  self._language_type_cfg = ExcelDataUtil.get_value(typeof(BPlayerTitleLanguageCfg), language_type_value)
  social_module:get_player_title_data()
  self._group_selected_title_ids = {}
  self:_refresh_tile_id()
  self:_reset_combine_sub_tab_to_prefix()
  self:_refresh_gender_dropdown()
  if self._independent_title_id > 0 then
    self:_select_independent_tab()
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if is_null(self) or is_null(self.trans) then
        return
      end
      if self._independent_title_id > 0 then
        self:_select_independent_tab()
      end
    end)
  elseif table.count(social_module.player_titles) > 1 then
    set_toggle_is_on(self._tog_independent_title, false, false)
    set_toggle_is_on(self._tog_combine_title, true, true)
    local index = self._language_type_cfg and self._language_type_cfg.isreverse ~= 0 and 1 or 0
    self:_refresh(index)
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.onGenderPreferenceChange, pack(self, M._on_gender_preference_changed))
  self:add_evt_listener(EventID.LuaOnPlayerTitleChange, pack(self, M._sync_equipped_visuals))
end

function M:close_self()
  lua_event_module:send_event(lua_event_module.event_type.on_player_title_change)
  base.close_self(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_close_btn(self._btn_close)
  self:bind_close_btn(self._btn_bg, true)
  if self._tog_pre then
    self:bind_callback(self._tog_pre, function(is_on)
      if is_on then
        local index = self._language_type_cfg and self._language_type_cfg.isreverse ~= 0 and 1 or 0
        self:_refresh(index)
      end
    end)
  end
  if self._tog_after then
    self:bind_callback(self._tog_after, function(is_on)
      if is_on then
        local index = self._language_type_cfg and self._language_type_cfg.isreverse ~= 0 and 0 or 1
        self:_refresh(index)
      end
    end)
  end
  if self._tog_combine_title then
    self:bind_callback(self._tog_combine_title, function(is_on)
      if is_on then
        self._is_independent_tab = false
        self:_reset_combine_sub_tab_to_prefix()
        local index = self._language_type_cfg and self._language_type_cfg.isreverse ~= 0 and 1 or 0
        self:_refresh(index)
      end
    end)
  end
  if self._tog_independent_title then
    self:bind_callback(self._tog_independent_title, function(is_on)
      if is_on then
        self._is_independent_tab = true
        self:_refresh_independent()
      end
    end)
  end
  if self._btn_close_group then
    self:bind_callback(self._btn_close_group, function()
      UIUtil.set_active(self._trans_group, false)
      self:_sync_combine_item_toggles()
    end)
  end
  if self._btn_confirm then
    self:bind_callback(self._btn_confirm, function()
      if self._is_independent_tab then
        self:_commit_independent_visual_selection()
      end
      local use_independent_title = self._is_independent_tab and self._independent_title_id > 0
      if use_independent_title and social_module.unlock_title_ids and not social_module.unlock_title_ids[self._independent_title_id] then
        return
      end
      local has_pre_title = 0 < self._pre_title_id
      local has_after_title = 0 < self._after_title_id
      if not self._is_independent_tab and has_pre_title ~= has_after_title then
        local tip_id = has_pre_title and "PLAYER_TITLE_SELECT_SUFFIX" or "PLAYER_TITLE_SELECT_PREFIX"
        UIUtil.show_tips_by_text_id(tip_id)
        return
      end
      local send_pre = self._is_independent_tab and self._independent_title_id or self._pre_title_id
      local send_after = self._is_independent_tab and 0 or self._after_title_id
      local cur_title_id_list = list_to_table(CsSocialModuleUtil.CurTitleIdList)
      local cur_pre_title_id = tonumber(cur_title_id_list[1]) or 0
      local cur_after_title_id = tonumber(cur_title_id_list[2]) or 0
      if cur_pre_title_id == send_pre and cur_after_title_id == send_after then
        UIUtil.show_tips_by_text_id("PLAYER_TITLE_NOT_CHANGE")
        return
      end
      local send_group = (self._is_independent_tab or send_after <= 0) and 0 or tonumber(self._display_group) or 0
      CsSocialModuleUtil.PlayerUpdateCurrentTitleReq(send_pre, send_after, send_group)
      self:close_self()
    end)
  end
  self:_init_gender_dropdown()
end

function M:_refresh_item()
  for _, item in pairs(self._item_list) do
    item:get_toggle():SetIsOnWithoutNotify(false)
    UIUtil.set_active(item.trans, false)
  end
end

function M:_refresh_group_item()
  for _, item in pairs(self._group_item_list) do
    UIUtil.set_active(item.trans, false)
    item:get_toggle().isOn = false
  end
end

function M:_get_title_cfg(title_id)
  title_id = tonumber(title_id) or 0
  if title_id <= 0 then
    return nil
  end
  local title_cfg = ExcelDataUtil.get_value(typeof(BPlayerTitleCfg), title_id)
  if not_null(title_cfg) then
    return title_cfg
  end
  local title_cfgs = ExcelDataUtil.get_table(typeof(BPlayerTitleCfg))
  for _, cfg in pairs(title_cfgs or {}) do
    if cfg.itemid == title_id then
      return cfg
    end
  end
  return nil
end

function M:_get_group_selected_title_id(group_id)
  group_id = to_title_id(group_id)
  local selected_title_id = self._group_selected_title_ids[group_id]
  if selected_title_id ~= nil then
    return selected_title_id
  end
  selected_title_id = to_title_id(CsSocialModuleUtil.GetGroupSelectTitleId(group_id))
  self._group_selected_title_ids[group_id] = selected_title_id
  return selected_title_id
end

function M:_set_group_selected_title_id(group_id, title_id)
  self._group_selected_title_ids[to_title_id(group_id)] = to_title_id(title_id)
end

function M:_refresh_tile_id()
  local cur_title_id_list = list_to_table(CsSocialModuleUtil.CurTitleIdList)
  self._independent_title_id = 0
  self._pre_title_id = 0
  self._after_title_id = 0
  self._raw_pre_title = ""
  self._raw_after_title = ""
  local independent_cfg
  for _, title_id in ipairs(cur_title_id_list) do
    local title_cfg = self:_get_title_cfg(title_id)
    if title_cfg and tonumber(title_cfg.displayorder) == title_display_order.independent then
      independent_cfg = title_cfg
      break
    end
  end
  local worn_independent_title_id = 0
  if independent_cfg then
    worn_independent_title_id = to_title_id(independent_cfg.titleid)
  elseif table.count(cur_title_id_list) > 1 then
    self._pre_title_id = tonumber(cur_title_id_list[1]) or 0
    self._after_title_id = tonumber(cur_title_id_list[2]) or 0
    self._raw_pre_title, self._raw_after_title = social_module:get_server_title()
    local pre_cfg = self:_get_title_cfg(self._pre_title_id)
    if pre_cfg and tonumber(pre_cfg.displayorder) == title_display_order.independent then
      worn_independent_title_id = to_title_id(pre_cfg.titleid)
      self._pre_title_id = 0
      self._after_title_id = 0
      self._raw_pre_title = ""
      self._raw_after_title = ""
    end
  end
  local unlock_ids = social_module.unlock_title_ids or {}
  local worn_unlocked = 0 < worn_independent_title_id and unlock_ids[worn_independent_title_id] == true
  self._equipped_independent_title_id = worn_unlocked and worn_independent_title_id or 0
  if worn_unlocked then
    self._independent_title_id = worn_independent_title_id
  elseif 0 < worn_independent_title_id then
    for _, title in ipairs(social_module.player_titles[title_display_order.independent] or {}) do
      local title_id = to_title_id(title.titleid)
      if unlock_ids[title_id] then
        self._independent_title_id = title_id
        break
      end
    end
  end
  self._is_independent_tab = self._independent_title_id > 0
  self._equipped_pre_title_id = self._pre_title_id
  self._equipped_after_title_id = self._after_title_id
  self:_apply_title_preview_texts()
  if self._independent_title_id <= 0 and self._txt_title_info then
    UIUtil.set_text(self._txt_title_info, "")
  end
end

function M:_reset_combine_sub_tab_to_prefix()
  set_toggle_is_on(self._tog_after, false, false)
  set_toggle_is_on(self._tog_pre, true, false)
end

function M:_select_independent_tab()
  self._is_independent_tab = true
  set_toggle_is_on(self._tog_combine_title, false, false)
  set_toggle_is_on(self._tog_independent_title, true, true)
  self:_refresh_independent()
  self:_sync_independent_item_toggles()
end

function M:_refresh(index)
  self:_refresh_item()
  self:_set_item(make_unequip_title_cfg(index))
  self._cur_titles = social_module.player_titles[index] or {}
  for _, title in pairs(self._cur_titles) do
    self:_set_item(title)
  end
  self:_sync_combine_item_toggles()
  self:_sync_equipped_visuals()
  self:_apply_title_preview_texts()
  if self._txt_title_info then
    local title_id = index == title_display_order.pre and self._pre_title_id or self._after_title_id
    local title = social_module.in_group_title_cfgs[title_id] or self:_get_title_cfg(title_id)
    UIUtil.set_text(self._txt_title_info, title and title.playertitledes or "")
  end
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if is_null(self) or is_null(self.trans) then
      return
    end
    self:_sync_combine_item_toggles()
    self:_sync_equipped_visuals()
    self:_apply_title_preview_texts()
  end)
end

function M:_set_item(title)
  local item = self._item_list[title.titleid]
  if not item then
    local title_trans = UIUtil.load_prefab_set_parent(self._trans_item, self._trans_content)
    item = self:add_panel(title_item_class, title_trans)
    self._item_list[title.titleid] = item
  end
  UIUtil.set_active(item.trans, true)
  local tog = item:get_toggle()
  self:bind_callback(tog, function(is_on)
    if self._syncing_toggles then
      return
    end
    if is_on then
      if title.is_unequip then
        self._independent_title_id = 0
        self._pre_title_id = 0
        self._after_title_id = 0
        self._display_group = 0
        self:_clear_title_preview()
        self:_sync_combine_item_toggles()
        return
      end
      if 0 < title.displaygroup then
        local group_id = to_title_id(title.displaygroup)
        local selected_title_id = self:_get_group_selected_title_id(group_id)
        local selected_title_cfg = social_module.in_group_title_cfgs[selected_title_id]
        if 0 < selected_title_id and not is_null(selected_title_cfg) then
          self._after_title_id = selected_title_id
          self:_set_desc_and_top(selected_title_cfg.playertitledes, selected_title_cfg.playertitlename, false)
          self._display_group = group_id
        else
          self:refresh_group_view(group_id, title.playertitlename)
        end
        self:_sync_combine_item_toggles()
        return
      end
      if title.displayorder == 0 then
        self._pre_title_id = title.titleid
      else
        self._after_title_id = title.titleid
      end
      self:_set_desc_and_top(title.playertitledes, title.playertitlename, title.displayorder == 0)
      self._display_group = title.displaygroup
      if red_point_module:is_recorded_with_id(red_point_module.red_point_type.player_title, title.titleid) then
        red_point_module:delete_record_with_id(red_point_module.red_point_type.player_title, title.titleid)
        item:clear_red_point()
      end
      self:_sync_combine_item_toggles()
    elseif item.trans.gameObject.activeSelf and not tog.group:AnyTogglesOn() and self:_is_combine_item_selected(title) then
      self:_sync_combine_item_toggles()
    end
  end)
  item:refresh(title)
  if title.displaygroup > 0 then
    local selected_title_id = self:_get_group_selected_title_id(title.displaygroup)
    local selected_title_cfg = social_module.in_group_title_cfgs[selected_title_id]
    if not is_null(selected_title_cfg) then
      item:set_txt(social_module:resolve_title_text(selected_title_cfg.playertitlename, selected_title_id))
    end
  end
end

function M:_refresh_independent()
  for _, item in pairs(self._independent_item_list) do
    item:set_active(false)
  end
  self:_set_independent_item(make_unequip_title_cfg(title_display_order.independent))
  local independent_titles = social_module.player_titles[title_display_order.independent] or {}
  for _, title in ipairs(independent_titles) do
    self:_set_independent_item(title)
  end
  self:_sync_independent_item_toggles()
  self:_commit_independent_visual_selection()
  self:_sync_equipped_visuals()
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if is_null(self) or is_null(self.trans) then
      return
    end
    self:_sync_independent_item_toggles()
    self:_commit_independent_visual_selection()
    self:_sync_equipped_visuals()
  end)
end

function M:_set_independent_item(title)
  local title_id = to_title_id(title.titleid)
  local item = self._independent_item_list[title_id]
  if not item then
    local item_trans = self._listbinder_ind:AddItem(0)
    item = self:add_panel(independent_title_item_class, item_trans)
    self._independent_item_list[title_id] = item
  end
  item:set_active(true)
  item:refresh(title, pack(self, M._on_independent_title_toggle))
end

function M:_sync_independent_item_toggles()
  local equipped_id = to_title_id(self._independent_title_id)
  self._syncing_toggles = true
  for _, item in pairs(self._independent_item_list) do
    if not_null(item) and item.get_title_cfg then
      local title = item:get_title_cfg()
      local title_id = title and to_title_id(title.titleid) or -1
      local should_select = title ~= nil and title_id == equipped_id
      item:set_selected(should_select, false)
    end
  end
  self._syncing_toggles = false
  self:_commit_independent_visual_selection()
end

function M:_apply_independent_title(title)
  self._is_independent_tab = true
  self._independent_title_id = to_title_id(title.titleid)
  if title.is_unequip then
    self._pre_title_id = 0
    self._after_title_id = 0
    self._display_group = 0
    self:_clear_title_preview()
    return
  end
  if self._txt_title_info then
    UIUtil.set_text(self._txt_title_info, title.playertitledes or "")
  end
  self:_apply_title_preview_texts()
end

function M:_commit_independent_visual_selection()
  if self._independent_title_id <= 0 then
    if self._txt_title_info then
      UIUtil.set_text(self._txt_title_info, "")
    end
    self:_apply_title_preview_texts()
    return
  end
  local title = self:_get_title_cfg(self._independent_title_id)
  if title then
    if self._txt_title_info then
      UIUtil.set_text(self._txt_title_info, title.playertitledes)
    end
    self:_apply_title_preview_texts()
  end
end

function M:_on_independent_title_toggle(item, is_on)
  if self._syncing_toggles then
    return
  end
  local title = item:get_title_cfg()
  if not title then
    return
  end
  local title_id = to_title_id(title.titleid)
  if is_on then
    self:_apply_independent_title(title)
    if not title.is_unequip and red_point_module:is_recorded_with_id(red_point_module.red_point_type.player_title, title.titleid) then
      red_point_module:delete_record_with_id(red_point_module.red_point_type.player_title, title.titleid)
      item:clear_red_point()
    end
  elseif to_title_id(self._independent_title_id) == title_id then
    local tog = item._toggle
    if tog and tog.group and tog.group:AnyTogglesOn() then
      return
    end
    self:_sync_independent_item_toggles()
    return
  end
  self:_sync_independent_item_toggles()
end

function M:_clear_combine_selection()
  for _, item in pairs(self._item_list) do
    item:get_toggle().isOn = false
  end
  for _, item in pairs(self._group_item_list) do
    item:get_toggle().isOn = false
  end
  self._pre_title_id = 0
  self._after_title_id = 0
  self:_clear_title_preview()
end

function M:_clear_independent_selection()
  if self._independent_title_id <= 0 then
    return
  end
  self._independent_title_id = 0
  for _, item in pairs(self._independent_item_list) do
    item:set_selected(false, false)
  end
  self._pre_title_id = 0
  self._after_title_id = 0
  self:_clear_title_preview()
end

function M:_clear_title_preview()
  self._raw_pre_title = ""
  self._raw_after_title = ""
  self._pre_title = ""
  self._after_title = ""
  UIUtil.set_text(self._txt_pre, "")
  UIUtil.set_text(self._txt_after, "")
  if self._txt_title_info then
    UIUtil.set_text(self._txt_title_info, "")
  end
end

function M:_clear_combine_title_position(display_order)
  if display_order == title_display_order.pre then
    self._pre_title_id = 0
    self._raw_pre_title = ""
  else
    self._after_title_id = 0
    self._raw_after_title = ""
    self._display_group = 0
  end
  self:_apply_title_preview_texts()
  if self._txt_title_info then
    UIUtil.set_text(self._txt_title_info, "")
  end
end

function M:_is_combine_item_selected(title)
  if self._is_independent_tab or not title then
    return false
  end
  if title.is_unequip then
    return self._pre_title_id <= 0 and 0 >= self._after_title_id
  end
  if title.displayorder == 0 then
    return title.titleid == self._pre_title_id
  end
  if title.titleid == self._after_title_id then
    return true
  end
  if self._after_title_id > 1000 and (title.titleid == 1 or title.titleid == 2) then
    local cfg = social_module.in_group_title_cfgs[self._after_title_id]
    return cfg and cfg.groupid == title.titleid
  end
  return false
end

function M:_is_title_equipped(title)
  if not title or title.is_unequip then
    return false
  end
  local title_id = to_title_id(title.titleid)
  if title_id <= 0 then
    return false
  end
  if 0 < self._equipped_independent_title_id then
    return title_id == self._equipped_independent_title_id
  end
  if tonumber(title.displayorder) == title_display_order.pre then
    return title_id == self._equipped_pre_title_id
  end
  if title_id == self._equipped_after_title_id then
    return true
  end
  if self._equipped_after_title_id > 1000 and (title_id == 1 or title_id == 2) then
    local cfg = social_module.in_group_title_cfgs[self._equipped_after_title_id]
    return cfg and cfg.groupid == title_id
  end
  return false
end

function M:_sync_equipped_visuals()
  local title_ids = list_to_table(CsSocialModuleUtil.CurTitleIdList)
  local pre_id = to_title_id(title_ids[1])
  local after_id = to_title_id(title_ids[2])
  local independent_id = 0
  for _, title_id in ipairs(title_ids) do
    local title_cfg = self:_get_title_cfg(title_id)
    if title_cfg and tonumber(title_cfg.displayorder) == title_display_order.independent then
      independent_id = to_title_id(title_cfg.titleid)
      break
    end
  end
  local is_independent = 0 < independent_id
  local unlock_ids = social_module.unlock_title_ids or {}
  self._equipped_independent_title_id = unlock_ids[independent_id] == true and independent_id or 0
  self._equipped_pre_title_id = is_independent and 0 or pre_id
  self._equipped_after_title_id = is_independent and 0 or after_id
  for _, item in pairs(self._item_list) do
    if not_null(item) and item.set_equipped then
      item:set_equipped(self:_is_title_equipped(item._cur_cfg))
    end
  end
  for _, item in pairs(self._group_item_list) do
    if not_null(item) and item.set_equipped then
      item:set_equipped(self:_is_title_equipped(item._cur_cfg))
    end
  end
  for _, item in pairs(self._independent_item_list) do
    if not_null(item) and item.set_equipped then
      local title = item.get_title_cfg and item:get_title_cfg()
      item:set_equipped(self:_is_title_equipped(title))
    end
  end
end

function M:_sync_combine_item_toggles()
  self._syncing_toggles = true
  for _, item in pairs(self._item_list) do
    if not_null(item) and item.get_toggle and item.trans and item.trans.gameObject.activeSelf then
      local tog = item:get_toggle()
      local should_on = self:_is_combine_item_selected(item._cur_cfg)
      if tog.isOn ~= should_on then
        tog.isOn = should_on
      end
    end
  end
  self._syncing_toggles = false
end

function M:_apply_title_preview_texts()
  local gender_title_id = self._is_independent_tab and self._independent_title_id or self._after_title_id
  local gender = social_module:_resolve_title_gender(gender_title_id) or CsLocalizationManagerUtil.GenderPreference or social_module.GENDER_TAG.MALE
  self._pre_title = TextMapUtils.ApplyGenderTag(self._raw_pre_title, gender)
  self._after_title = TextMapUtils.ApplyGenderTag(self._raw_after_title, gender)
  if self._is_independent_tab then
    UIUtil.set_text(self._txt_pre, "")
    UIUtil.set_text(self._txt_after, "")
    return
  end
  local is_reverse_language = self._language_type_cfg and self._language_type_cfg.isreverse ~= 0
  local pre_text_comp = is_reverse_language and self._txt_after or self._txt_pre
  if pre_text_comp then
    UIUtil.set_text(pre_text_comp, self._pre_title)
  end
  local after_text_comp = is_reverse_language and self._txt_pre or self._txt_after
  if after_text_comp then
    UIUtil.set_text(after_text_comp, self._after_title)
  end
end

function M:_set_desc_and_top(txt, raw_title, is_pre)
  if self._txt_title_info then
    UIUtil.set_text(self._txt_title_info, txt)
  end
  if is_pre then
    self._raw_pre_title = raw_title
  else
    self._raw_after_title = raw_title
  end
  self:_apply_title_preview_texts()
end

function M:refresh_group_view(group_id, title_name)
  self:_refresh_group_item()
  UIUtil.set_active(self._trans_group, true)
  self._group_state:SetState(group_id - 1)
  local title_cfgs = social_module.group_id_to_title_cfgs[group_id]
  local group_select_title_id = self:_get_group_selected_title_id(group_id)
  if self._txt_group_title then
    if is_null(social_module.in_group_title_cfgs[group_select_title_id]) then
      UIUtil.set_text(self._txt_group_title, title_name)
    else
      UIUtil.set_text(self._txt_group_title, social_module:resolve_title_text(social_module.in_group_title_cfgs[group_select_title_id].playertitlename, group_select_title_id))
    end
    self._group_type_state:SetState(0)
  end
  for _, title in pairs(title_cfgs) do
    local item = self._group_item_list[title.titleid]
    if not item then
      local title_trans = UIUtil.load_prefab_set_parent(self._trans_group_item, self._trans_group_content)
      item = self:add_panel(title_item_class, title_trans)
      self._group_item_list[title.titleid] = item
    end
    UIUtil.set_active(item.trans, true)
    local tog = item:get_toggle()
    self:bind_callback(tog, function(is_on)
      if self._syncing_toggles then
        return
      end
      if is_on then
        lua_event_module:send_event(lua_event_module.event_type.change_title_group_state, title.groupid)
        self:_set_group_selected_title_id(title.groupid, title.titleid)
        self._after_title_id = title.titleid
        self:_set_desc_and_top(title.playertitledes, title.playertitlename, title.displayorder == 0)
        self._display_group = title.groupid
        if red_point_module:is_recorded_with_id(red_point_module.red_point_type.player_title, title.titleid) then
          red_point_module:delete_record_with_id(red_point_module.red_point_type.player_title, title.titleid)
          item:clear_red_point()
        end
        local resolved = social_module:resolve_title_text(title.playertitlename, title.titleid)
        self._item_list[title.groupid]:set_txt(resolved)
        UIUtil.set_active(self._trans_group, false)
        self:_sync_combine_item_toggles()
      elseif item.trans.gameObject.activeSelf and not tog.group:AnyTogglesOn() and self._after_title_id == title.titleid then
        self._syncing_toggles = true
        tog.isOn = true
        self._syncing_toggles = false
      end
    end)
    item:refresh(title)
    self._syncing_toggles = true
    tog.isOn = title.titleid == self._after_title_id
    self._syncing_toggles = false
  end
  self:_sync_equipped_visuals()
end

return M
