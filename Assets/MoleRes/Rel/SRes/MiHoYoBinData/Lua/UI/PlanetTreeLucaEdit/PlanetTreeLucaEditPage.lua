local M = G.Class("PlanetTreeLucaEditPage", G.UIWindow)
local base = G.UIWindow
local TAB_ITEM_CLASS = "UI/PlanetTreeLucaEdit/LucaEditTabItem"
local GROUP_ITEM_CLASS = "UI/PlanetTreeLucaEdit/LucaEditGroupItem"
local SLOT_ITEM_CLASS = "UI/PlanetTreeLucaEdit/LucaEditSlotItem"
local DETAIL_PANEL_CLASS = "UI/PlanetTreeLucaEdit/LucaEditDetailPanel"
local CampsiteTaskId = 5003
local TAB_LIST_MOBILE = 1
local TAB_LIST_PCPS = 2

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PlanetTree/PlanetTreeLucaEditNewPage"
  self.config.type = EUIType.Page
  self._tab_items = {
    [TAB_LIST_MOBILE] = {},
    [TAB_LIST_PCPS] = {}
  }
  self._group_items = {}
  self._slot_items = {}
  self._category_ids = {}
  self._cur_category_id = 0
  self._cur_luca_id = 0
  self._is_saving = false
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
  self._unlock_detail_panel = self:add_panel(DETAIL_PANEL_CLASS, self._trans_detail_unlock)
  self._lock_detail_panel = self:add_panel(DETAIL_PANEL_CLASS, self._trans_detail_lock)
end

function M:on_enable()
  base.on_enable(self)
  local target_entity = CsPlanetTreeUtil.GetCurPlanetTreeEntity()
  if task_module:task_is_finish(CampsiteTaskId) then
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity("UIPlanetTreeLucaEditLeft", target_entity, target_entity)
  else
    CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity("UIPlanetTreeLucaEdit", target_entity, target_entity)
  end
  self:_set_saving(false)
  self:_refresh_all()
end

function M:close_self()
  base.close_self(self)
  if task_module:task_is_finish(CampsiteTaskId) then
    CsGameplayUtilitiesCameraUtil.PopState("UIPlanetTreeLucaEditLeft")
  else
    CsGameplayUtilitiesCameraUtil.PopState("UIPlanetTreeLucaEdit")
  end
end

function M:on_disable()
  base.on_disable(self)
  self:_set_saving(false)
  luca_edit_module:clear_edit_session()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnLucaDataUpdate, function()
    if self._is_saving then
      return
    end
    self:_refresh_all()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_save, pack(self, M._on_btn_save_click))
  self:bind_callback(self._btn_remove_all, pack(self, M._on_btn_remove_all_click))
end

function M:_refresh_all()
  luca_edit_module:create_edit_session()
  self._cur_luca_id = 0
  self:_refresh_tabs()
  self:_refresh_slot_list()
  self:_select_default_category()
end

function M:_refresh_tabs()
  self._category_ids = {}
  for _, cfg in ipairs(luca_edit_module:get_all_category_cfgs()) do
    table.insert(self._category_ids, cfg.effectid)
  end
  self:_refresh_tab_list(TAB_LIST_MOBILE, self._list_category_tog_1)
  self:_refresh_tab_list(TAB_LIST_PCPS, self._list_category_tog_2)
end

function M:_refresh_tab_list(list_index, binder)
  local items = self._tab_items[list_index]
  for i, category_id in ipairs(self._category_ids) do
    local item = items[i]
    if item == nil then
      local obj = binder:AddItem(0)
      item = self:add_panel(TAB_ITEM_CLASS, obj)
      self:bind_callback(item:get_tog(), function(is_on)
        if is_on then
          self:on_category_changed(item:get_category_id())
        end
      end)
      items[i] = item
    end
    item:refresh(category_id)
  end
  for i = #self._category_ids + 1, #items do
    items[i]:refresh(nil)
  end
end

function M:on_category_changed(category_id, prefer_luca_id)
  if category_id == 0 or category_id == self._cur_category_id then
    return
  end
  self._cur_category_id = category_id
  self:_sync_tab_selection(category_id)
  UIUtil.set_text(self._txt_category, luca_edit_module:get_category_name(category_id))
  self:_refresh_group_list()
  self:_select_default_luca(prefer_luca_id)
end

function M:_sync_tab_selection(category_id)
  for _, items in pairs(self._tab_items) do
    for _, item in ipairs(items) do
      if item.is_active and item:get_category_id() == category_id then
        item:set_selected(true, false)
      end
    end
  end
end

function M:_refresh_group_list()
  local groups = luca_edit_module:get_orig_group_list(self._cur_category_id)
  for i, group in ipairs(groups) do
    local item = self._group_items[i]
    if item == nil then
      local obj = self._list_luca_group_item:AddItem(0)
      item = self:add_panel(GROUP_ITEM_CLASS, obj)
      self._group_items[i] = item
    end
    item:refresh(group)
  end
  for i = #groups + 1, #self._group_items do
    self._group_items[i]:refresh(nil)
  end
end

function M:_refresh_slot_list()
  for i = 1, luca_edit_module:get_slot_num() do
    local item = self._slot_items[i]
    if item == nil then
      local obj = self._list_luca_slot:AddItem(0)
      item = self:add_panel(SLOT_ITEM_CLASS, obj)
      self._slot_items[i] = item
    end
    item:refresh(i, self._cur_luca_id)
  end
  UIUtil.set_text(self._txt_selected_luca_num, luca_edit_module:get_editing_equipped_count())
  UIUtil.set_text(self._txt_all_luca_num, "/" .. luca_edit_module:get_unlock_slot_num())
end

function M:_select_default_category()
  if #self._category_ids == 0 then
    return
  end
  self._cur_category_id = 0
  self:on_category_changed(self._category_ids[1])
end

function M:_select_default_luca(prefer_luca_id)
  self._cur_luca_id = 0
  for _, group_item in ipairs(self._group_items) do
    group_item:clear_selection()
  end
  local luca_id = prefer_luca_id or self:_get_default_luca_id()
  if luca_id == 0 then
    self._unlock_detail_panel:set_active(false)
    self._lock_detail_panel:set_active(false)
    self:_refresh_slot_list()
    return
  end
  self:_select_luca(luca_id, true)
end

function M:_get_default_luca_id()
  local first_id = 0
  local first_unlock_id = 0
  for _, group in ipairs(luca_edit_module:get_orig_group_list(self._cur_category_id)) do
    for _, data in ipairs(group.lucas) do
      if luca_edit_module:is_editing_equipped(data.id) then
        return data.id
      end
      if first_unlock_id == 0 and data.is_unlock then
        first_unlock_id = data.id
      end
      if first_id == 0 then
        first_id = data.id
      end
    end
  end
  return first_unlock_id ~= 0 and first_unlock_id or first_id
end

function M:_select_luca(luca_id, mark_read)
  self._cur_luca_id = luca_id
  local item = self:_find_icon_item(luca_id)
  if item ~= nil then
    item:set_selected(true, false)
    if mark_read then
      item:mark_read()
      self:_refresh_tab_red_dot()
    end
  end
  self:_show_detail(luca_id)
  self:_refresh_slot_list()
end

function M:_find_icon_item(luca_id)
  for _, group_item in ipairs(self._group_items) do
    local item = group_item:find_item(luca_id)
    if item ~= nil then
      return item
    end
  end
  return nil
end

function M:_refresh_tab_red_dot()
  for _, items in pairs(self._tab_items) do
    for _, item in ipairs(items) do
      if item.is_active then
        item:refresh_red_dot()
      end
    end
  end
end

function M:_refresh_tab_selected_num()
  for _, items in pairs(self._tab_items) do
    for _, item in ipairs(items) do
      if item.is_active then
        item:refresh_selected_num()
      end
    end
  end
end

function M:_show_detail(luca_id)
  local luca_data = luca_edit_module:get_orig_luca(luca_id)
  if luca_data == nil then
    self._unlock_detail_panel:set_active(false)
    self._lock_detail_panel:set_active(false)
    return
  end
  if luca_data.is_unlock then
    self._lock_detail_panel:set_active(false)
    self._unlock_detail_panel:refresh_unlock(luca_data)
  else
    self._unlock_detail_panel:set_active(false)
    self._lock_detail_panel:refresh_lock(luca_data)
  end
end

function M:_on_draft_changed()
  for _, group_item in ipairs(self._group_items) do
    if group_item.is_active then
      group_item:refresh_equip_state()
    end
  end
  if self._cur_luca_id ~= 0 and self._unlock_detail_panel.is_active then
    self._unlock_detail_panel:refresh_unlock_state()
  end
  self:_refresh_tab_selected_num()
  self:_refresh_slot_list()
end

function M:on_luca_icon_selected(item)
  local luca_id = item:get_luca_id()
  if luca_id == 0 or luca_id == self._cur_luca_id then
    return
  end
  self:_select_luca(luca_id, true)
end

function M:on_luca_slot_clicked(slot_index, luca_id)
  local category_id = luca_edit_module:get_luca_category_id(luca_id)
  if category_id ~= 0 and category_id ~= self._cur_category_id then
    self:on_category_changed(category_id, luca_id)
    return
  end
  self:_select_luca(luca_id, true)
end

function M:on_luca_equip_click(luca_id)
  local result_enum = luca_edit_module.equip_result
  local result, _, replaced_luca_id = luca_edit_module:try_equip(luca_id)
  if result == result_enum.replace then
    self:_show_replace_confirm(luca_id, replaced_luca_id)
    return
  end
  if result == result_enum.ok then
    self:_on_draft_changed()
  end
end

function M:_show_replace_confirm(luca_id, replaced_luca_id)
  local cur_cfg = luca_edit_module:get_luca_cfg(luca_id)
  local replaced_cfg = luca_edit_module:get_luca_cfg(replaced_luca_id)
  if cur_cfg == nil or replaced_cfg == nil then
    return
  end
  local content = UIUtil.get_text_by_id(luca_edit_module.text_id.replace_ask, replaced_cfg.lucaname, cur_cfg.lucaname)
  local yes_txt = UIUtil.get_text_by_id("Common_Action_Confirm_OK")
  local cancel_txt = UIUtil.get_text_by_id("Common_Action_Cancel")
  common_ui_module:show_confirm_popup(content, yes_txt, cancel_txt, nil, function()
    luca_edit_module:try_equip(luca_id, true)
    UIUtil.show_tips_by_text_id(luca_edit_module.text_id.replaced)
    self:_on_draft_changed()
  end)
end

function M:on_luca_remove_click(luca_id)
  if luca_edit_module:unequip(luca_id) then
    self:_on_draft_changed()
  end
end

function M:_on_btn_remove_all_click()
  if luca_edit_module:get_editing_equipped_count() == 0 then
    return
  end
  local content = UIUtil.get_text_by_id(luca_edit_module.text_id.remove_all_content)
  local title = UIUtil.get_text_by_id(luca_edit_module.text_id.remove_all_title)
  local yes_txt = UIUtil.get_text_by_id("Common_Action_Confirm_OK")
  local cancel_txt = UIUtil.get_text_by_id("Common_Action_Cancel")
  common_ui_module:show_confirm_popup(content, yes_txt, cancel_txt, title, function()
    luca_edit_module:clear_all()
    self:_on_draft_changed()
  end)
end

function M:_on_btn_save_click()
  if self._is_saving then
    return
  end
  if not luca_edit_module:is_editing_dirty() then
    UIUtil.show_tips_by_text_id(luca_edit_module.text_id.no_change)
    return
  end
  self:_do_save(nil)
end

function M:_set_saving(is_saving)
  self._is_saving = is_saving
  UIUtil.set_active(self._trans_mask, is_saving)
end

function M:_do_save(on_success)
  self:_set_saving(true)
  luca_edit_module:submit(function(success)
    self:_set_saving(false)
    if not success then
      return
    end
    luca_edit_module:show_submit_tips()
    if on_success ~= nil then
      on_success()
    else
      self:_refresh_all()
    end
  end)
end

function M:_on_btn_close_click()
  if self._is_saving then
    return
  end
  if not luca_edit_module:is_editing_dirty() then
    self:close_self()
    return
  end
  local content = UIUtil.get_text_by_id(luca_edit_module.text_id.exit_ask)
  local yes_txt = UIUtil.get_text_by_id("Common_Action_Confirm_OK")
  local cancel_txt = UIUtil.get_text_by_id("Common_Action_Cancel")
  common_ui_module:show_confirm_popup(content, yes_txt, cancel_txt, nil, function()
    self:_do_save(function()
      self:close_self()
    end)
  end, function()
    self:close_self()
  end)
end

return M
