local M = G.Class("BlueprintSubPanel", G.UIPanel)
local base = G.UIPanel
local official_item_cls = "UI/BlueprintHabitat/BlueprintOfficialItem"
local custom_item_cls = "UI/BlueprintHabitat/BlueprintCustomItem"
local empty_state = {has_data = 0, no_data = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/BlueprintHabitat/bluePrintSubPanel"
  self._official_items = {}
  self._mine_items = {}
  self._official_list = {}
  self._mine_list = {}
  self._mine_on_click = nil
  self._official_total = nil
  self._mine_total = nil
  self._is_official_list_rebuilding = false
  self._selected_tab = new_blueprint_module.TAB_STATE.official
  self._ui_state_group = nil
  self._ui_state_group_empty = nil
  self._tog_official = nil
  self._tog_custom = nil
  self._tog_copied = nil
  self._list_official = nil
  self._list_custom = nil
  self._txt_slot = nil
  self._trans_lock = nil
  self._trans_lock_copied = nil
  self._btn_create_blueprint = nil
  self._btn_import = nil
  self._btn_find_more = nil
  self._btn_info = nil
end

function M:on_create()
  base.on_create(self)
  
  function self._on_copied_item_click_cb(data)
    self:_on_copied_item_click(data)
  end
  
  self._on_official_item_change_cb = pack(self, M._on_official_item_change)
  self._on_mine_item_change_cb = pack(self, M._on_mine_item_change)
  self:_bind_callbacks()
  if not_null(self._btn_info) then
    UIUtil.set_active(self._btn_info, true)
  end
end

function M:on_open()
  base.on_open(self)
  local tab = self._extra_data and self._extra_data.tab
  self._selected_tab = tab or new_blueprint_module.TAB_STATE.official
end

function M:on_enable()
  base.on_enable(self)
  self:_apply_selected_tab()
  self:_refresh_current_list()
  self:_refresh_slot_text()
  self:_refresh_tab_lock()
  self:_refresh_official_red_point()
  self:_refresh_mine_stat()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  base.on_close(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.WorldEdit.LuaUI.NewBlueprintDataChanged, pack(self, M._on_custom_blueprint_changed))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.NewBlueprintUnlockedChanged, pack(self, M._on_official_unlocked_changed))
  self:add_evt_listener(EventID.WorldEdit.LuaUI.CopiedBlueprintDataChanged, pack(self, M._on_copied_blueprint_changed))
end

function M:_bind_callbacks()
  local tab_state = new_blueprint_module.TAB_STATE
  self:_bind_tab_callback(self._tog_official, tab_state.official)
  self:_bind_tab_callback(self._tog_custom, tab_state.custom)
  self:_bind_tab_callback(self._tog_copied, tab_state.copied)
  if not_null(self._btn_create_blueprint) then
    self:bind_callback(self._btn_create_blueprint, pack(self, M._on_btn_create_blueprint_click))
  end
  if not_null(self._btn_import) then
    self:bind_callback(self._btn_import, pack(self, M._on_btn_import_click))
  end
  if not_null(self._btn_find_more) then
    self:bind_callback(self._btn_find_more, pack(self, M._on_btn_find_more_click))
  end
  if not_null(self._btn_info) then
    self:bind_callback(self._btn_info, pack(self, M._on_btn_info_click))
  end
end

function M:_bind_tab_callback(toggle, tab)
  if is_null(toggle) then
    return
  end
  self:bind_callback(toggle, function(is_on)
    if is_on then
      self:_on_tab_clicked(tab)
    end
  end)
end

function M:_on_tab_clicked(tab)
  if not self:_is_tab_unlocked(tab) then
    UIUtil.show_tips_by_text_id("Blueprint_UI_001", new_blueprint_module:get_custom_unlock_architect_level())
    self:_fallback_to_official_tab()
    return
  end
  if tab == self._selected_tab then
    return
  end
  self._selected_tab = tab
  self:_switch_state(tab)
  self:_refresh_current_list()
  self:_refresh_slot_text()
  self:_refresh_mine_stat()
end

function M:_is_tab_unlocked(tab)
  local tab_state = new_blueprint_module.TAB_STATE
  if tab == tab_state.custom then
    return new_blueprint_module:is_custom_blueprint_unlocked()
  end
  if tab == tab_state.copied then
    return new_blueprint_module:is_copied_blueprint_unlocked()
  end
  return true
end

function M:_fallback_to_official_tab()
  local tab_state = new_blueprint_module.TAB_STATE
  self._selected_tab = tab_state.official
  if not_null(self._tog_official) then
    self._tog_official.isOn = true
  end
  self:_switch_state(tab_state.official)
end

function M:_on_btn_create_blueprint_click()
  if blueprint_habitat_module:try_block_habitat_with_tip() then
    return
  end
  if new_blueprint_module:intercept_if_custom_slot_full() then
    return
  end
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateSceneOverheadEdit) then
    UIUtil.show_tips_by_text_id("Blueprint_PlanetBuildNotUnlock")
    return
  end
  if new_blueprint_module:try_block_island_build_with_tip() then
    return
  end
  if not world_editor_module:check_can_enter_world_editor() then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Blueprint_CreateConfirm"), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(pack(self, M._confirm_create_blueprint))
  popup:show()
end

function M:_confirm_create_blueprint()
  if blueprint_habitat_module:try_block_habitat_with_tip() then
    return
  end
  if new_blueprint_module:try_block_island_build_with_tip() then
    return
  end
  world_editor_module:enter_world_editor(true, function()
    world_editor_module:set_pending_blueprint_compliance_notice(true)
    UIManagerInstance:close_all_stack_window_without_main_page()
  end)
end

function M:_on_btn_import_click()
  if blueprint_habitat_module:try_block_habitat_with_tip() then
    return
  end
  new_blueprint_module:open_import_code_dialog()
end

function M:_on_btn_info_click()
  new_blueprint_module:open_compliance_notice()
end

function M:_on_btn_find_more_click()
  if blueprint_habitat_module:try_block_habitat_with_tip() then
    return
  end
  if not new_blueprint_module:check_little_corner_unlocked() then
    return
  end
  little_corner_module:open_little_corner_page_with_tab(little_corner_module.little_corner_category.blueprint, little_corner_module.post_source.blueprint_manual)
end

function M:_apply_selected_tab()
  local tab_state = new_blueprint_module.TAB_STATE
  if not self:_is_tab_unlocked(self._selected_tab) then
    self._selected_tab = tab_state.official
  end
  if not_null(self._tog_official) then
    self._tog_official.isOnValue = self._selected_tab == tab_state.official
  end
  if not_null(self._tog_custom) then
    self._tog_custom.isOnValue = self._selected_tab == tab_state.custom
  end
  if not_null(self._tog_copied) then
    self._tog_copied.isOnValue = self._selected_tab == tab_state.copied
  end
  self:_switch_state(self._selected_tab)
end

function M:_refresh_tab_lock()
  if not_null(self._trans_lock) then
    UIUtil.set_active(self._trans_lock, not new_blueprint_module:is_custom_blueprint_unlocked())
  end
  if not_null(self._trans_lock_copied) then
    UIUtil.set_active(self._trans_lock_copied, not new_blueprint_module:is_copied_blueprint_unlocked())
  end
end

function M:_switch_state(state)
  if not_null(self._ui_state_group) then
    self._ui_state_group:SetState(state)
  end
  self:_refresh_empty_state()
end

function M:_refresh_empty_state()
  if is_null(self._ui_state_group_empty) then
    return
  end
  local list = self._selected_tab == new_blueprint_module.TAB_STATE.official and self._list_official or self._list_custom
  self._ui_state_group_empty:SetState(not_null(list) and empty_state.has_data or empty_state.no_data)
end

function M:_refresh_current_list()
  if self._selected_tab == new_blueprint_module.TAB_STATE.official then
    self:_refresh_official_list()
  else
    self:_rebuild_mine_list()
  end
end

function M:_refresh_official_list()
  if is_null(self._list_official) then
    return
  end
  self._official_list = new_blueprint_module:get_discovered_sorted_list()
  self._is_official_list_rebuilding = true
  self._official_total = new_blueprint_module:reload_list_with_empty_fill(self._list_official, self._on_official_item_change_cb, #self._official_list, self._official_total)
  self._is_official_list_rebuilding = false
  self:_refresh_empty_state()
  self:_refresh_official_red_point()
end

function M:_on_official_item_change(trans, index)
  local item = self:_get_item_panel(self._official_items, official_item_cls, trans)
  local is_new_recorded = item:refresh(self._official_list[index + 1])
  if is_new_recorded and not self._is_official_list_rebuilding then
    self:_refresh_official_red_point()
  end
end

function M:_rebuild_mine_list()
  self:_refresh_mine_list(nil)
end

function M:_reload_mine_list()
  self:_refresh_mine_list(self._mine_total)
end

function M:_refresh_mine_list(current_total)
  if is_null(self._list_custom) then
    return
  end
  local is_copied_tab = self._selected_tab == new_blueprint_module.TAB_STATE.copied
  self._mine_list = is_copied_tab and new_blueprint_module:get_copied_sorted_list() or new_blueprint_module:get_custom_sorted_list()
  self._mine_on_click = is_copied_tab and self._on_copied_item_click_cb or nil
  self._mine_total = new_blueprint_module:reload_list_with_empty_fill(self._list_custom, self._on_mine_item_change_cb, #self._mine_list, current_total)
  self:_refresh_empty_state()
end

function M:_on_mine_item_change(trans, index)
  local item = self:_get_item_panel(self._mine_items, custom_item_cls, trans)
  item:refresh(self._mine_list[index + 1], self._mine_on_click)
end

function M:_get_item_panel(pool, cls, trans)
  local instance_id = trans:GetInstanceID()
  local item = pool[instance_id]
  if item == nil then
    item = self:add_panel(cls, trans)
    pool[instance_id] = item
  end
  return item
end

function M:_refresh_mine_stat()
  local tab_state = new_blueprint_module.TAB_STATE
  local domain_define = new_blueprint_module.BLUEPRINT_DOMAIN
  if self._selected_tab == tab_state.custom then
    new_blueprint_module:refresh_stat_by_domain(domain_define.custom)
  elseif self._selected_tab == tab_state.copied then
    new_blueprint_module:refresh_stat_by_domain(domain_define.copied)
  end
end

function M:_on_copied_item_click(data)
  if data == nil then
    return
  end
  UIManagerInstance:open("UI/BlueprintHabitat/BlueprintCopiedInfoPage", {
    bp_guid = data.BpGuid
  })
end

function M:_on_custom_blueprint_changed(arg)
  if self._selected_tab == new_blueprint_module.TAB_STATE.custom then
    self:_reload_mine_list()
    self:_refresh_slot_text()
  end
end

function M:_on_copied_blueprint_changed(arg)
  if self._selected_tab == new_blueprint_module.TAB_STATE.copied then
    self:_reload_mine_list()
    self:_refresh_slot_text()
  end
end

function M:_on_official_unlocked_changed(arg)
  if self._selected_tab == new_blueprint_module.TAB_STATE.official then
    self:_refresh_official_list()
    return
  end
  self:_refresh_official_red_point()
end

function M:_refresh_official_red_point()
  local red_state = RedPointType.None
  if new_blueprint_module:has_any_blueprint_unlock_not_recorded() then
    red_state = RedPointType.NewRp
  end
  self._red_point_official:ShowRedPoint(red_state)
end

function M:_refresh_slot_text()
  if is_null(self._txt_slot) then
    return
  end
  local used, limit, text_id
  if self._selected_tab == new_blueprint_module.TAB_STATE.copied then
    used = new_blueprint_module:get_copied_used_count()
    limit = new_blueprint_module:get_copied_slot_limit()
    text_id = "Blueprint_UI_019"
  else
    used = new_blueprint_module:get_custom_used_count()
    limit = new_blueprint_module:get_custom_slot_limit()
    text_id = "Blueprint_UI_008"
  end
  UIUtil.set_text(self._txt_slot, UIUtil.get_text_by_id(text_id, used, limit))
end

return M
