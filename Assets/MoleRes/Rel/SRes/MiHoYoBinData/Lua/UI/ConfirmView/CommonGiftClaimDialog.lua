local M = G.Class("CommonGiftClaimDialog", G.UIWindow)
local base = G.UIWindow
local item_v2_cls = item_module.item_v2_panel_cls_name
local CELL_NODE_SELECT_STATE = "state_group_select"
local CELL_NODE_ITEM = "obj_item_v2_basic"
local TEXT_ID_SELECT_REMAIN = "CustomGiftPack_SelectedQuantity"
local TEXT_ID_DOUBLE_CHECK = "CustomGiftPack_DoubleCheck"
local TEXT_ID_SELECT_NUM = "CustomGiftPack_SelectedNum"
local SELECT_NUM_COLOR = "#d2a436"
local CELL_SELECT_STATE = {
  normal = 0,
  selected = 1,
  unavailable = 2
}
local CLAIM_STATE = {claimable = 0, unclaimable = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/ConfirmView/CommonGiftClaimDialog"
  self.config.type = EUIType.Dialog
  self._is_hide_close_listener = false
  self._cells = {}
  self._list_inited = false
  self._items = {}
  self._selected_indices = {}
  self._selected_map = {}
  self._focus_index = 0
  self._cfg_choose_k = 1
  self._choose_k = 1
  self._open_num = 1
  self._is_preview = false
  self._claim_pending = false
  self._session_alive = false
  self._gift_item_id = 0
  self._item_guid = 0
  self._item_data = nil
  self._on_confirm = nil
  self._on_close = nil
  self._cur_select_panel = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  if not_null(self._obj_cur_select) then
    self._cur_select_panel = self:add_panel(item_v2_cls, self._obj_cur_select.transform)
  end
end

function M:on_open()
  base.on_open(self)
  self._session_alive = true
  local data = self:get_extra_data() or {}
  self._item_data = data.item_data
  local has_item = not is_null(self._item_data)
  self._item_guid = has_item and self._item_data.GUID or 0
  self._gift_item_id = data.gift_item_id or has_item and self._item_data.ConFigID or 0
  self._is_preview = data.is_preview == true
  self._open_num = math.max(1, math.floor(tonumber(data.open_num) or 1))
  self._on_confirm = data.on_confirm
  self._on_close = data.on_close
  self._claim_pending = false
  self:_clear_selection()
  local pool_id, choose_k = item_module:get_n_choose_k_box_cfg(self._gift_item_id)
  self._items = data.items or self:_resolve_candidate_items(self._gift_item_id)
  self._cfg_choose_k = math.max(1, math.floor(tonumber(data.choose_k or choose_k) or 1))
  self._choose_k = self:_clamp_choose_k(self._cfg_choose_k)
  if #self._items == 0 then
    Logger.LogWarning(string.format("[CommonGiftClaimDialog] 宝箱 %s 没有解析到候选道具(pool_id=%s)", tostring(self._gift_item_id), tostring(pool_id)))
  end
  self._focus_index = 0 < #self._items and 1 or 0
  local first = self._items[1]
  if not self._is_preview and first ~= nil and not first.unavailable then
    self:_select_index(1)
  end
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_title()
  self:_refresh_list()
  self:_refresh_select_num()
  self:_refresh_confirm_btn()
  self:_refresh_cur_select()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  base.on_close(self)
  local on_close = self._on_close
  self._on_close = nil
  self._on_confirm = nil
  self._claim_pending = false
  self._session_alive = false
  if on_close ~= nil then
    on_close()
  end
end

function M:on_destroy()
  for _, cell in pairs(self._cells) do
    if cell.panel ~= nil then
      self:remove_panel(cell.panel)
    end
  end
  self._cells = {}
  self._list_inited = false
  self._cur_select_panel = nil
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_n_choose_k_box_rsp, pack(self, M._on_n_choose_k_box_rsp))
  self:add_lua_listener(lua_event_module.event_type.on_item_owned_state_changed, pack(self, M._on_item_owned_state_changed))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_bg)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_bg, pack(self, M._on_btn_bg_click))
  self:bind_callback(self._btn_cancel, pack(self, M._on_btn_cancel_click))
  self:bind_callback(self._btn_confirm, pack(self, M._on_btn_confirm_click))
  self:bind_callback(self._btn_show_info, pack(self, M._on_btn_show_info_click))
end

function M:_on_btn_bg_click()
  self:_close()
end

function M:_on_btn_cancel_click()
  self:_close()
end

function M:_on_btn_show_info_click()
  local item_data = self._items[self._focus_index]
  if item_data == nil then
    return
  end
  self:_show_item_info(item_data.config_id)
end

function M:_on_btn_confirm_click()
  if self._is_preview or self._claim_pending or #self._items == 0 then
    return
  end
  if 0 >= self._choose_k then
    Logger.LogWarning(string.format("[CommonGiftClaimDialog] 宝箱 %s 没有可领取的候选，不发开箱请求", tostring(self._gift_item_id)))
    return
  end
  local remain = self._choose_k - #self._selected_indices
  if 0 < remain then
    UIUtil.show_tips_by_text_id(TEXT_ID_SELECT_REMAIN, remain)
    return
  end
  if self._item_guid == 0 then
    Logger.LogError("[CommonGiftClaimDialog] 没有宝箱 guid，无法开箱(从纯预览入口打开的?)")
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id(TEXT_ID_DOUBLE_CHECK), UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"))
  popup:set_callbacks(function()
    self:_send_claim_req()
  end)
  popup:show()
end

function M:_send_claim_req()
  if not self._session_alive or self._is_preview or self._claim_pending then
    return
  end
  if #self._selected_indices ~= self._choose_k or self._item_guid == 0 then
    return
  end
  local selected_ids = {}
  for _, index in ipairs(self._selected_indices) do
    local item_data = self._items[index]
    if item_data ~= nil and not item_data.unavailable then
      table.insert(selected_ids, item_data.config_id)
    end
  end
  if not item_module:n_choose_k_box_req(self._item_guid, self._open_num, selected_ids) then
    return
  end
  self._claim_pending = true
  self:_refresh_confirm_btn()
end

function M:_close()
  self:close_self()
end

function M:_refresh_title()
  if is_null(self._txt_title) then
    return
  end
  local name = ""
  if self._gift_item_id > 0 then
    name = item_module:get_item_name_by_id(self._gift_item_id, self._item_data)
  end
  UIUtil.set_text(self._txt_title, name)
end

function M:_refresh_select_num()
  if is_null(self._txt_select_num) then
    return
  end
  local num_str = string.format("<color=%s>%d</color>", SELECT_NUM_COLOR, #self._selected_indices)
  if UIUtil.is_valid_text_id(TEXT_ID_SELECT_NUM) then
    UIUtil.set_text_by_id(self._txt_select_num, TEXT_ID_SELECT_NUM, num_str, self._choose_k)
  else
    UIUtil.set_text(self._txt_select_num, string.format("%s/%d", num_str, self._choose_k))
  end
end

function M:_refresh_confirm_btn()
  if is_null(self._btn_confirm) then
    return
  end
  UIUtil.set_active(self._btn_confirm, not self._is_preview)
  self._btn_confirm.interactable = not self._claim_pending and self._choose_k > 0
end

function M:_refresh_cur_select()
  local item_data = self._items[self._focus_index]
  if not_null(self._obj_cur_select) then
    local info_root = self._obj_cur_select.transform.parent
    if not_null(info_root) then
      UIUtil.set_active(info_root, item_data ~= nil)
    end
  end
  if item_data == nil then
    return
  end
  local config_id = item_data.config_id
  if self._cur_select_panel ~= nil then
    self._cur_select_panel:set_item_data(config_id, item_data.num)
  end
  if not_null(self._txt_cur_select) then
    UIUtil.set_text(self._txt_cur_select, item_module:get_item_name_by_id(config_id))
  end
  if not_null(self._txt_cur_have_num) then
    UIUtil.set_text(self._txt_cur_have_num, UIUtil.get_text_by_id("CommonGiftClaimDialog_txt_have_1", tostring(back_bag_module:get_coin_or_item_num(config_id))))
  end
  if not_null(self._state_group_claim) then
    self._state_group_claim:SetState(item_data.unavailable and CLAIM_STATE.unclaimable or CLAIM_STATE.claimable)
  end
  if not_null(self._trans_learn) then
    local is_learned_recipe = item_module:item_is_recipe(config_id) and recipe_module:recipe_is_learn(config_id) == true
    UIUtil.set_active(self._trans_learn, is_learned_recipe)
  end
end

function M:_refresh_list()
  if is_null(self._scroll_item_list) then
    Logger.LogError("[CommonGiftClaimDialog] _scroll_item_list 未绑定，候选列表不显示")
    return
  end
  local count = #self._items
  if not self._list_inited then
    self._scroll_item_list:Init(pack(self, M._on_refresh_cell), count)
    self._list_inited = true
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      if is_null(self.game_obj) or is_null(self._scroll_item_list) then
        return
      end
      CS.UnityEngine.Canvas.ForceUpdateCanvases()
      self._scroll_item_list:ReLoad(pack(self, M._on_refresh_cell), #self._items)
    end)
  else
    self._scroll_item_list:ReLoad(pack(self, M._on_refresh_cell), count)
  end
end

function M:_on_refresh_cell(trans, index)
  local cell = self:_get_or_create_cell(trans)
  if cell == nil then
    return
  end
  cell.index = index + 1
  local item_data = self._items[cell.index]
  if item_data == nil then
    return
  end
  if cell.panel ~= nil then
    cell.panel:set_item_data(item_data.config_id, item_data.num)
  end
  self:_apply_cell_state(cell)
end

function M:_get_or_create_cell(trans)
  if is_null(trans) then
    return nil
  end
  local inst_id = trans:GetInstanceID()
  local cell = self._cells[inst_id]
  if cell ~= nil then
    return cell
  end
  local panel = self:add_panel(item_v2_cls, trans)
  local select_state = panel ~= nil and panel._select_state or nil
  if is_null(select_state) then
    select_state = UIUtil.find_cmpt(trans, CELL_NODE_SELECT_STATE, typeof(UIStateChangeGroup))
  end
  cell = {
    trans = trans,
    index = 0,
    toggle = trans:GetComponent(typeof(ToggleEx)),
    select_state = select_state,
    panel = panel
  }
  if not_null(cell.toggle) then
    cell.toggle.group = nil
    self:bind_callback(cell.toggle, function(is_on)
      self:_on_cell_toggled(cell, is_on)
    end)
  end
  local item_btn = UIUtil.find_cmpt(trans, CELL_NODE_ITEM, typeof(ButtonEx))
  if not_null(item_btn) then
    self:bind_callback(item_btn, function()
      self:_on_cell_clicked(cell)
    end)
  end
  self._cells[inst_id] = cell
  return cell
end

function M:_should_toggle_on(cell, item_data)
  if item_data == nil then
    return false
  end
  if self._is_preview then
    return self._focus_index == cell.index
  end
  if self._selected_map[cell.index] then
    return true
  end
  return item_data.unavailable == true and self._focus_index == cell.index
end

function M:_apply_cell_state(cell)
  local item_data = self._items[cell.index]
  local state = CELL_SELECT_STATE.normal
  if item_data ~= nil and item_data.unavailable then
    state = CELL_SELECT_STATE.unavailable
  elseif self._selected_map[cell.index] then
    state = CELL_SELECT_STATE.selected
  end
  if not_null(cell.select_state) then
    cell.select_state:SetState(state)
  end
  if not_null(cell.toggle) then
    local is_on = self:_should_toggle_on(cell, item_data)
    if cell.toggle.isOn ~= is_on then
      cell.toggle:SetIsOnWithoutNotify(is_on)
    end
    cell.toggle.interactable = true
  end
end

function M:_refresh_all_cells()
  for _, cell in pairs(self._cells) do
    if cell.index > 0 and cell.index <= #self._items then
      self:_apply_cell_state(cell)
    end
  end
end

function M:_on_cell_toggled(cell, is_on)
  local index = cell.index
  local item_data = self._items[index]
  if item_data == nil then
    return
  end
  self._focus_index = index
  if not self._is_preview and not self._claim_pending then
    if is_on then
      if not item_data.unavailable and not self._selected_map[index] then
        local can_add = true
        if #self._selected_indices >= self._choose_k then
          if self._choose_k == 1 then
            self:_deselect_index(self._selected_indices[1])
          else
            can_add = false
          end
        end
        if can_add then
          self:_select_index(index)
        end
      end
    else
      self:_deselect_index(index)
    end
  end
  self:_refresh_all_cells()
  self:_refresh_select_num()
  self:_refresh_confirm_btn()
  self:_refresh_cur_select()
end

function M:_on_cell_clicked(cell)
  if self._items[cell.index] == nil then
    return
  end
  self:_on_cell_toggled(cell, not self._selected_map[cell.index])
end

function M:_clear_selection()
  self._selected_indices = {}
  self._selected_map = {}
  self._focus_index = 0
end

function M:_select_index(index)
  if self._selected_map[index] then
    return
  end
  self._selected_map[index] = true
  table.insert(self._selected_indices, index)
end

function M:_deselect_index(index)
  if index == nil or not self._selected_map[index] then
    return
  end
  self._selected_map[index] = nil
  for i, v in ipairs(self._selected_indices) do
    if v == index then
      table.remove(self._selected_indices, i)
      break
    end
  end
end

function M:_show_item_info(config_id)
  if config_id == nil or config_id <= 0 then
    return
  end
  UIUtil.set_active(self.game_obj, false)
  item_module:open_item_info_dialog_by_data({
    cfg_id = config_id,
    on_close = function()
      if self.is_active and not is_null(self.game_obj) then
        UIUtil.set_active(self.game_obj, true)
      end
    end
  })
end

function M:_is_item_unavailable(config_id)
  return item_module:is_item_obtain_once_obtained(config_id)
end

function M:_resolve_candidate_items(gift_item_id)
  local items = item_module:get_n_choose_k_box_candidates(gift_item_id)
  for _, item_data in ipairs(items) do
    item_data.unavailable = self:_is_item_unavailable(item_data.config_id)
  end
  table.sort(items, function(a, b)
    if a.unavailable ~= b.unavailable then
      return not a.unavailable
    end
    if a.rank ~= b.rank then
      return a.rank > b.rank
    end
    return a.order < b.order
  end)
  return items
end

function M:_clamp_choose_k(cfg_choose_k)
  local k = math.max(1, math.floor(tonumber(cfg_choose_k) or 1))
  local n = #self._items
  if n == 0 then
    return k
  end
  if k > n then
    Logger.LogWarning(string.format("[CommonGiftClaimDialog] 宝箱 %s 的 k=%d 大于候选数 N=%d，按 N 处理", tostring(self._gift_item_id), k, n))
    k = n
  end
  local obtainable_count = 0
  for _, item_data in ipairs(self._items) do
    if not item_data.unavailable then
      obtainable_count = obtainable_count + 1
    end
  end
  return math.min(k, obtainable_count)
end

function M:_on_item_owned_state_changed(changed_ids, is_full_sync)
  if not self._session_alive or #self._items == 0 then
    return
  end
  local changed_set
  if not is_full_sync then
    changed_set = {}
    for _, config_id in ipairs(changed_ids or {}) do
      changed_set[config_id] = true
    end
  end
  local dirty = false
  for index, item_data in ipairs(self._items) do
    if changed_set == nil or changed_set[item_data.config_id] then
      local unavailable = self:_is_item_unavailable(item_data.config_id)
      if unavailable ~= (item_data.unavailable == true) then
        item_data.unavailable = unavailable
        dirty = true
        if unavailable then
          self:_deselect_index(index)
        end
      end
    end
  end
  if not dirty then
    return
  end
  self._choose_k = self:_clamp_choose_k(self._cfg_choose_k)
  self:_refresh_all_cells()
  self:_refresh_select_num()
  self:_refresh_confirm_btn()
  self:_refresh_cur_select()
end

function M:_on_n_choose_k_box_rsp(result)
  if not self._claim_pending or result == nil then
    return
  end
  if result.item_config_id ~= 0 and result.item_config_id ~= self._gift_item_id then
    return
  end
  self._claim_pending = false
  if result.retcode ~= 0 then
    self:_refresh_all_cells()
    self:_refresh_confirm_btn()
    return
  end
  local on_confirm = self._on_confirm
  self._on_confirm = nil
  self._on_close = nil
  if on_confirm ~= nil then
    on_confirm(result)
  end
  self:_show_granted_items(result.granted_items)
  self:close_self()
end

function M:_show_granted_items(granted_items)
  local items = {}
  for _, entry in ipairs(granted_items or {}) do
    if entry.config_id ~= nil and entry.config_id > 0 then
      local item = CS.Proto.Item()
      item.ConFigID = entry.config_id
      item.Count = entry.num or 0
      table.insert(items, item)
    end
  end
  if #items == 0 then
    Logger.LogWarning("[CommonGiftClaimDialog] 开箱回包 granted_items 为空，不弹获得弹窗")
    return
  end
  item_module:open_get_item_common_dialog(items)
end

return M
