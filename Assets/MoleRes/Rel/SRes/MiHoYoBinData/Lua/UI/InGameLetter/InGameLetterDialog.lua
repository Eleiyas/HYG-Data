local M = G.Class("InGameLetterDialog", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/InGameLetter/InGameLetterDialog"
  self.config.type = EUIType.Page
  self._is_close = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self.in_game_letter_item_cls_name = "UI/InGameLetter/InGameLetterItem"
  self._tab_filter_tbl = {
    M._filter_none,
    M._filter_readed,
    M._filter_no_attachment,
    M._filter_not_from_npc,
    M._filter_not_favour,
    M._filter_mix
  }
  self._letter_item_tbl = {}
  self._show_letter_arr = {}
  self._select_tab_index = 1
  self._click_letter_callback = pack(self, M._click_letter)
  self._scroller_initialized = false
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._letter_arr = mail_full_module:get_letter_vms()
  if self._select_tab_index == 1 then
    UIUtil.find_cmpt(self._tab_parent_trans, "Tab1", typeof(ToggleEx)).isOn = true
  end
  self:_refresh_view()
  CsGameplayUtilitiesCameraUtil.PopState("Packet")
  CsGameplayUtilitiesCameraUtil.PushUIState("MailBox")
  if self._is_make then
    self._is_make = false
  end
  self._keep_camera_ui_state = false
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, false)
  InputManagerIns:lock_3C(self, input_lock_type.lock_all)
end

function M:on_disable()
  base.on_disable(self)
  self._letter_grid_scroller:Close()
  if self._keep_camera_ui_state then
    return
  end
  CsGameplayUtilitiesCameraUtil.PopState("MailBox")
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
  InputManagerIns:unlock_3C(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.letter_update, pack(self, M._on_letter_update))
  self:add_lua_listener(lua_event_module.event_type.letter_state_update, pack(self, M._refresh_over_flow))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  for i = 1, 6 do
    local toggle = UIUtil.find_cmpt(self._tab_parent_trans, string.format("Tab%s", tostring(i)), typeof(ToggleEx))
    self:bind_callback(toggle, function()
      if i > #self._tab_filter_tbl then
        return
      end
      self._select_tab_index = i
      self._letter_item_tbl = {}
      self._scroller_initialized = false
      self:_refresh_view()
    end)
  end
  self:bind_callback(self._over_flow_btn, pack(self, M._click_over_flow_check))
end

function M:_refesh_show_letter()
  self._show_letter_arr = {}
  local filter_function = self._tab_filter_tbl[self._select_tab_index]
  for _, letter_vm in ipairs(self._letter_arr) do
    if not filter_function(self, letter_vm) then
      table.insert(self._show_letter_arr, letter_vm)
    end
  end
  table.sort(self._show_letter_arr, function(a, b)
    return a.recv_time > b.recv_time
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:_on_letter_update(action, guid)
  if action == "delete" and guid then
    self:_on_letter_deleted(guid)
  else
    self:_refresh_view()
  end
end

function M:_on_letter_deleted(guid)
  local current_frame = CS.UnityEngine.Time.frameCount
  if self._last_full_refresh_frame and current_frame - self._last_full_refresh_frame <= 1 then
    self:_refresh_view()
    return
  end
  local deleted_index = -1
  for i, letter_vm in ipairs(self._letter_arr) do
    if letter_vm.key == guid then
      table.remove(self._letter_arr, i)
      break
    end
  end
  for i, letter_vm in ipairs(self._show_letter_arr) do
    if letter_vm.key == guid then
      deleted_index = i - 1
      table.remove(self._show_letter_arr, i)
      break
    end
  end
  local letter_count = in_game_letter_module:get_all_letter_count()
  local letter_capacity = in_game_letter_module:get_max_letter_num()
  local show_letter_count = #self._show_letter_arr
  local letter_is_empty = show_letter_count <= 0
  UIUtil.set_active(self._nothing_trans, letter_is_empty)
  UIUtil.set_text(self._num_text, string.format("%s/%s", tostring(letter_count), tostring(letter_capacity)))
  self._letter_grid_scroller:ForceIncrementalUpdate(show_letter_count, 0)
  self:_refresh_over_flow()
end

function M:_refresh_view()
  local title_text_id = string.format("LETTER_TAB_TITLE_%s", tostring(self._select_tab_index))
  UIUtil.set_text_by_id(self._title_text, title_text_id)
  self._letter_arr = mail_full_module:get_letter_vms()
  table.sort(self._letter_arr, function(a, b)
    return a.recv_time > b.recv_time
  end)
  self:_refesh_show_letter()
  local letter_count = in_game_letter_module:get_all_letter_count()
  local letter_capacity = in_game_letter_module:get_max_letter_num()
  local show_letter_count = #self._show_letter_arr
  local letter_is_empty = show_letter_count <= 0
  UIUtil.set_active(self._nothing_trans, letter_is_empty)
  UIUtil.set_text(self._num_text, string.format("%s/%s", tostring(letter_count), tostring(letter_capacity)))
  self._letter_grid_scroller:Init(pack(self, M._refresh_letter), show_letter_count)
  self._scroller_initialized = true
  self._last_full_refresh_frame = CS.UnityEngine.Time.frameCount
  self:_refresh_over_flow()
end

function M:_refresh_letter(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local cls = self._letter_item_tbl[instance_id]
  if cls == nil then
    cls = self:add_panel(self.in_game_letter_item_cls_name, trans)
    self._letter_item_tbl[instance_id] = cls
  end
  local letter_vm = self._show_letter_arr[index]
  if letter_vm then
    cls:refresh(letter_vm, self._click_letter_callback)
    UIUtil.set_active(trans, true)
  else
    UIUtil.set_active(trans, false)
  end
end

function M:_click_letter(letter_vm)
  if is_null(letter_vm) then
    return
  end
  print("_on_click" .. tostring(letter_vm))
  self._keep_camera_ui_state = true
  UIManagerInstance:open("UI/InGameLetter/InGameLetterPaperPage", letter_vm.raw)
end

function M:_click_over_flow_check()
  local letter_capacity = in_game_letter_module:get_max_letter_num()
  local letter_count = #self._letter_arr
  local letter_buffered_num = #in_game_letter_module:get_buffered_letter()
  if letter_capacity < letter_count + letter_buffered_num then
    UIUtil.show_tips_by_text_id("NO_SPACE_TO_GET_LETTER")
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(string.format(UIUtil.get_text_by_id("LETTER_GET_BUFF_CONFIRM"), tostring(letter_buffered_num)), UIUtil.get_text_by_id("GET_BUFFERED_LETTER"), UIUtil.get_text_by_id("Common_No"), nil)
  popup:set_callbacks(function()
    in_game_letter_module:req_get_letter_from_buffer()
  end)
  popup:show()
end

function M:_refresh_over_flow()
  local letter_capacity = in_game_letter_module:get_max_letter_num()
  local all_letter_count = in_game_letter_module:get_all_letter_count()
  local letter_count = math.min(#self._letter_arr, letter_capacity)
  local letter_warning_num = in_game_letter_module:get_warn_letter_num()
  local letter_buffered_num = #in_game_letter_module:get_buffered_letter()
  local over_flow_warning = letter_count >= letter_warning_num
  local over_flow_error = 0 < letter_buffered_num
  local over_flow_color = ColorUtil.C.letter_over_flow_warning
  if over_flow_error then
    over_flow_color = ColorUtil.C.letter_over_flow_error
  end
  local is_over_flow = letter_count >= letter_warning_num or 0 < letter_buffered_num
  UIUtil.set_active(self._over_flow_btn_trans, is_over_flow)
  UIUtil.set_text(self._over_flow_text, string.format("%s/%s", all_letter_count, letter_capacity))
  UIUtil.set_text_color(self._over_flow_text, over_flow_color)
  UIUtil.set_active(self._over_flow_warning_trans, over_flow_warning)
  UIUtil.set_active(self._over_flow_error_trans, over_flow_error)
  UIUtil.set_active(self._over_flow_check_trans, over_flow_error)
end

function M:_filter_none(letter_vm)
  return false
end

function M:_filter_readed(letter_vm)
  if is_null(letter_vm) then
    return true
  end
  return letter_vm.is_read
end

function M:_filter_no_attachment(letter_vm)
  if is_null(letter_vm) then
    return true
  end
  return not mail_full_module:vm_has_reward_not_taken(letter_vm)
end

function M:_filter_not_from_npc(letter_vm)
  if is_null(letter_vm) then
    return true
  end
  return letter_vm.raw:is_from_npc()
end

function M:_filter_not_favour(letter_vm)
  return true
end

function M:_filter_mix(letter_vm)
  if is_null(letter_vm) then
    return true
  end
  return not self:_filter_no_attachment(letter_vm) and not self:_filter_not_from_npc(letter_vm) and not self:_filter_readed(letter_vm)
end

return M
