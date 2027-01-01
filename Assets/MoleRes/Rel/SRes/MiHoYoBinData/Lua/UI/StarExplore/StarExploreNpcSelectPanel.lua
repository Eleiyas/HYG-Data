local M = G.Class("StarExploreNpcSelectPanel", G.UIPanel)
local base = G.UIPanel
local star_explore_prepare_npc_item = require("UI/StarExplore/StarExploreCommonNpcItem")
local star_explore_prepare_npc_item_class_name = "UI/StarExplore/StarExploreCommonNpcItem"
local star_explore_npc_info_panel = "UI/StarExplore/StarExploreNpcInfoPanel"
local npc_select_state = star_explore_prepare_npc_item.select_state

function M:on_create()
  base.on_create(self)
  self._npc_items = {}
  self._tag_items = {}
  self._got_npc_ids = {}
  self._favour_level_cfgs = {}
  self._npc_id_to_good_at = {}
  self._npc_info_panel = nil
  self._npc_slots = {
    [1] = self._img_npc_slot_f,
    [2] = self._img_npc_slot_s
  }
  if not_null(self._img_light_first) then
    UIUtil.set_active(self._img_light_first, false)
  end
  if not_null(self._img_light_second) then
    UIUtil.set_active(self._img_light_second, false)
  end
  self:_add_btn_listener()
  self._go_favor_level = 0
  self:_get_favor_level()
end

function M:_set_npc_select_slot(sequence, refresh_info)
  if sequence ~= 1 and sequence ~= 2 then
    return
  end
  self._npc_select_slot = sequence
  self.holder:refresh_npc_slot_light(sequence)
  self:_refresh_selected_npc_item_states()
  if refresh_info ~= false and self._selected_npc ~= nil then
    self:_show_display_npc_info(sequence)
  end
end

function M:_refresh_selected_npc_item_states()
  if self._selected_npc == nil then
    return
  end
  for sequence = 1, 2 do
    local npc_id = self._selected_npc[sequence]
    local npc_item = self._npc_items[npc_id]
    if npc_item ~= nil then
      local select_state = sequence == self._npc_select_slot and npc_select_state.confirm_selected or npc_select_state.selected
      npc_item:set_select_state(select_state)
    end
  end
end

function M:on_enable()
  base.on_enable(self)
  self._selected_npc = {}
  if is_null(self._npc_info_panel) then
    self._npc_info_panel = self:add_panel(star_explore_npc_info_panel, self._trans_npc_info_panel)
  end
  self:_reset_item()
  self:_set_chose_npc()
  self:_get_local_data_and_set_state()
  self:_set_npc_info_visible(false)
  local icon = UIUtil.find_trans(self.trans, "Top/Title/Img")
  if not_null(icon) then
    UIUtil.set_active(icon, false)
  end
end

function M:_set_npc_info_visible(is_visible)
  UIUtil.set_active(self._trans_npc_info_panel, is_visible)
  self._empty_state:SetState(is_visible and 0 or 1)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:_get_local_data_and_set_state()
  self._selected_npc = self:_shallow_copy(self.holder.npc_id)
  local selected_ids = {}
  for seq = 1, 2 do
    local id = self._selected_npc[seq]
    if id ~= nil and not selected_ids[id] and not is_null(self._npc_items[id]) and star_explore_prepare_npc_item.is_npc_selectable(id, self._go_favor_level) then
      selected_ids[id] = true
    else
      self._selected_npc[seq] = nil
    end
  end
  self:_refresh_selected_npc_item_states()
  UIUtil.set_active(self._btn_npc_first, self._selected_npc[1] == nil)
  UIUtil.set_active(self._btn_npc_second, self._selected_npc[2] == nil)
  self:_refresh_npc_info_btn_state()
end

function M:_shallow_copy(orig)
  local copy = {}
  for k, v in pairs(orig) do
    copy[k] = v
  end
  return copy
end

function M:_reset_item()
  for _, npc in pairs(self._npc_items) do
    npc:set_select_state(npc_select_state.unselected)
    UIUtil.set_active(npc.trans, false)
  end
end

function M:_set_chose_npc()
  local sorted_ids = {}
  local original_index_by_id = {}
  local id_set = {}
  for _, id in ipairs(self.holder.sort_npc_ids) do
    if not id_set[id] then
      id_set[id] = true
      table.insert(sorted_ids, id)
      original_index_by_id[id] = #sorted_ids
    end
  end
  local selected_sequence_by_id = {}
  for sequence = 1, 2 do
    local selected_id = self.holder.npc_id[sequence]
    if selected_id ~= nil and selected_id ~= 0 and selected_sequence_by_id[selected_id] == nil and star_explore_prepare_npc_item.is_npc_selectable(selected_id, self._go_favor_level) then
      selected_sequence_by_id[selected_id] = sequence
    end
  end
  table.sort(sorted_ids, function(a, b)
    local a_selected_sequence = selected_sequence_by_id[a]
    local b_selected_sequence = selected_sequence_by_id[b]
    if a_selected_sequence ~= nil or b_selected_sequence ~= nil then
      if a_selected_sequence ~= nil and b_selected_sequence ~= nil then
        return a_selected_sequence < b_selected_sequence
      end
      return a_selected_sequence ~= nil
    end
    local a_selectable = star_explore_prepare_npc_item.is_npc_selectable(a, self._go_favor_level)
    local b_selectable = star_explore_prepare_npc_item.is_npc_selectable(b, self._go_favor_level)
    if a_selectable ~= b_selectable then
      return a_selectable
    end
    local a_favour_level = CsNpcGrowthModuleUtil.GetNpcFavourLv(a)
    local b_favour_level = CsNpcGrowthModuleUtil.GetNpcFavourLv(b)
    if a_favour_level ~= b_favour_level then
      return a_favour_level > b_favour_level
    end
    return original_index_by_id[a] < original_index_by_id[b]
  end)
  for index, id in ipairs(sorted_ids) do
    local npc
    if self._npc_items[id] then
      npc = self._npc_items[id]
      UIUtil.set_active(npc.trans, true)
    else
      local item = UIUtil.load_prefab_set_parent(self._npc_item, self._trans_content)
      npc = self:add_panel(star_explore_prepare_npc_item_class_name, item)
      self._npc_items[id] = npc
    end
    npc:refresh(id, index)
    npc.trans:SetSiblingIndex(index - 1)
  end
end

function M:on_npc_item_click(npc, id)
  if is_null(npc) or is_null(id) then
    return
  end
  local selected_sequence = self:_find_selected_sequence(id)
  if selected_sequence ~= nil then
    self:_set_temporary_slot_npc(selected_sequence, nil)
    self:_set_npc_select_slot(selected_sequence, false)
    self:_set_npc_info_visible(false)
    return
  end
  local sequence = self._npc_select_slot
  if sequence ~= 1 and sequence ~= 2 then
    sequence = self:_get_available_sequence()
    if sequence == nil then
      self:_show_already_selected_two_tips()
      return
    end
    self:_set_npc_select_slot(sequence)
  end
  if npc:get_select_state() ~= npc_select_state.unselected then
    return
  end
  self:_set_temporary_slot_npc(sequence, id)
  self:_show_npc_info(id)
  local other_sequence = sequence == 1 and 2 or 1
  if self._selected_npc[other_sequence] == nil then
    self:_set_npc_select_slot(other_sequence, false)
  end
end

function M:_find_selected_sequence(id)
  for sequence = 1, 2 do
    if self._selected_npc[sequence] == id then
      return sequence
    end
  end
  return nil
end

function M:_show_npc_info(id)
  local info = self.holder.got_npc_ids[id]
  if info == nil then
    self:_set_npc_info_visible(false)
    return false
  end
  self:_set_npc_info(info)
  self:_set_npc_info_visible(true)
  return true
end

function M:_set_temporary_slot_npc(sequence, id)
  local old_id = self._selected_npc[sequence]
  if old_id == id then
    return
  end
  if old_id ~= nil then
    local old_item = self._npc_items[old_id]
    if old_item ~= nil then
      old_item:set_select_state(npc_select_state.unselected)
    end
    self.holder:set_npc_model(sequence, false, old_id)
  end
  self._selected_npc[sequence] = id
  if id ~= nil then
    self.holder:set_npc_model(sequence, true, id)
  end
  self:_refresh_selected_npc_item_states()
  self:_set_slot_btn_show(sequence, id == nil)
  self:_refresh_npc_info_btn_state()
end

function M:_get_npc_gameplay_state_tip_id(id)
  local text_id = "Tips_StarSeaSelection_InOtherGameplay"
  if CsNPCPersonaGameModuleUtil.IsNpcOnDispatchByNpcId(id) then
    text_id = "Npc_1013_Dispatch_MapText"
  end
  return text_id
end

function M:_show_already_selected_two_tips()
  local tips_info = {}
  tips_info.txt = UIUtil.get_text_by_id("Tips_StarSeaSelection_Already2Guys")
  tips_info.duration = 3
  EventCenter.Broadcast(EventID.LuaShowTips, tips_info)
end

function M:_set_slot_btn_show(sequence, is_show)
  if sequence == 1 then
    UIUtil.set_active(self.holder._btn_select_first, is_show)
    UIUtil.set_active(self._btn_npc_first, is_show)
  elseif sequence == 2 then
    UIUtil.set_active(self.holder._btn_select_second, is_show)
    UIUtil.set_active(self._btn_npc_second, is_show)
  end
  self:_refresh_npc_info_btn_state()
end

function M:_get_display_npc_data(sequence)
  local npc_id = self._selected_npc[sequence]
  if npc_id ~= nil and npc_id ~= 0 then
    return npc_id, 1
  end
  return nil, nil
end

function M:_refresh_npc_info_btn_state()
  local first_npc_id = self:_get_display_npc_data(1)
  local second_npc_id = self:_get_display_npc_data(2)
end

function M:_show_display_npc_info(sequence)
  local npc_id, btn_state = self:_get_display_npc_data(sequence)
  if npc_id == nil or npc_id == 0 then
    self:_set_npc_info_visible(false)
    return false
  end
  local info = self.holder.got_npc_ids[npc_id]
  if info == nil then
    self:_set_npc_info_visible(false)
    return false
  end
  self:_set_npc_info(info)
  self:_set_npc_info_visible(true)
  return true
end

function M:_get_available_sequence()
  if self._selected_npc[1] == nil then
    return 1
  end
  if self._selected_npc[2] == nil then
    return 2
  end
  return nil
end

function M:_sync_confirmed_npc_data()
  self.holder.npc_id = self:_shallow_copy(self._selected_npc)
  if is_null(self.holder.npc_id[1]) then
    CsLocalSaveDataUtil.SetInt(LocalSaveID.StarExploreNpcFirst, 0)
  else
    CsLocalSaveDataUtil.SetInt(LocalSaveID.StarExploreNpcFirst, self.holder.npc_id[1])
  end
  if is_null(self.holder.npc_id[2]) then
    CsLocalSaveDataUtil.SetInt(LocalSaveID.StarExploreNpcSecond, 0)
  else
    CsLocalSaveDataUtil.SetInt(LocalSaveID.StarExploreNpcSecond, self.holder.npc_id[2])
  end
end

function M:_restore_confirmed_npc_models()
  self.holder:remove_all_entity()
  for sequence = 1, 2 do
    local id = self.holder.npc_id[sequence]
    if id ~= nil and id ~= 0 then
      self.holder:set_npc_model(sequence, true, id)
    end
  end
end

function M:_has_selection_changed()
  for sequence = 1, 2 do
    if self._selected_npc[sequence] ~= self.holder.npc_id[sequence] then
      return true
    end
  end
  return false
end

function M:_close_without_confirm()
  self.holder:show_npc_select_panel(false)
  self.holder:create_player_entity()
end

function M:_discard_and_close()
  self:_restore_confirmed_npc_models()
  self:_close_without_confirm()
end

function M:_show_discard_selection_confirm()
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("AdvPartner_PrepareUI_Tips"), UIUtil.get_text_by_id("AdvPartner_PrepareUI_Tips_Comfirm"), UIUtil.get_text_by_id("AdvPartner_PrepareUI_Tips_Cancel"), UIUtil.get_text_by_id("AdvPartner_PrepareUI_Tips_Title"))
  popup:set_style(ConfirmPopupStyle.NormalWithClose)
  popup:set_callbacks(function()
    self:_sync_confirmed_npc_data()
    self:_set_npc_info_visible(false)
    self.holder:show_npc_select_panel(false)
    self.holder:create_player_entity()
  end, function()
    self:_discard_and_close()
  end)
  popup:show()
end

function M:_remove_and_shift(t, index)
  if index < 1 or index > #t then
    return
  end
  for i = index, #t - 1 do
    t[i] = t[i + 1]
  end
  t[#t] = nil
  return t
end

function M:_set_npc_info(npc)
  if self._npc_info_panel == nil or npc == nil then
    return
  end
  self._npc_info_panel:set_active(true)
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc.ConfigId)
  if npc_cfg == nil then
    return
  end
  local favor_desc = CsNpcGrowthModuleUtil.GetNpcFavourLv(npc.ConfigId) ~= 0 and self._favour_level_cfgs[CsNpcGrowthModuleUtil.GetNpcFavourLv(npc.ConfigId)].favortitle or UIUtil.get_text_by_id("")
  self._npc_info_panel:set_info(UIUtil.get_text_by_id("UI_StarSeaSelection_CharacterInfoTitle", npc_cfg.name), favor_desc, CsNpcGrowthModuleUtil.GetNpcFavourLv(npc.ConfigId), npc.ConfigId, npc_cfg.iconnamesmall)
end

function M:_get_favor_level()
  local cfgs = ExcelDataUtil.get_table(typeof(BFavorLevelCfg)) or {}
  for k, v in pairs(cfgs) do
    local id = tonumber(k)
    local sub_data = {}
    for _, vv in pairs(v) do
      table.insert(sub_data, vv)
      if self._go_favor_level == 0 and vv.travelpermission == 1 then
        self._go_favor_level = vv.favorlevel
      end
    end
    table.sort(sub_data, function(a, b)
      return a.favorlevel < b.favorlevel
    end)
    self._favour_level_cfgs = sub_data
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_return)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_npc_first, function()
    self:_set_npc_select_slot(1)
  end)
  self:bind_callback(self._btn_npc_second, function()
    self:_set_npc_select_slot(2)
  end)
  self:bind_callback(self._btn_first_npc_info, function()
    self:_set_npc_select_slot(1)
  end)
  self:bind_callback(self._btn_second_npc_info, function()
    self:_set_npc_select_slot(2)
  end)
  self:bind_callback(self._btn_confirm, function()
    self:_sync_confirmed_npc_data()
    self:_set_npc_info_visible(false)
    self.holder:show_npc_select_panel(false)
    self.holder:create_player_entity()
  end)
  self:bind_callback(self._btn_return, function()
    if self:_has_selection_changed() then
      self:_show_discard_selection_confirm()
    else
      self:_close_without_confirm()
    end
  end)
end

function M:set_npc_select(sequence)
  self:_set_npc_select_slot(sequence)
end

return M
