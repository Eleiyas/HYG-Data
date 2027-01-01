local M = G.Class("FertilizerBlendPacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow
local slot_item_cls = "UI/FertilizerBlend/FertilizerBlendSelectedItem"
local progress_item_cls = "UI/FertilizerBlend/FertilizerBlendProgressItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/FertilizerBlend/FertilizerBlendPage"
  self.config.type = EUIType.Page
  self._stack_num_panel = nil
  self.bag_panel_cls_name = "UI/FertilizerBlend/FertilizerBlendBagPanel"
  self.bag_show_type = back_bag_module.bag_show_type.fertilizer_blend
  self.cur_item_select_type = back_bag_module.packet_item_select_type.num_multi_selected
  self.is_show_coin = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_init_progress_data()
  self._slot_panels = {}
  UIUtil.set_active(self._btn_confirm_push, false)
end

function M:on_enable()
  base.on_enable(self)
  self._target_guid = self._extra_data.guid
  local target_entity = EntityUtil.get_entity(self._target_guid)
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByEntity("FertilizerBlending", target_entity, target_entity)
  EntityUtil.hide_or_show_avatar(player_module:get_player_guid(), false, 0.3)
  for type, data in pairs(self._progress_data) do
    data.value = 0
    self._progress_data[type].panel:set_precent_immediately(0)
  end
  self._state_tip:SetState(0)
  self:refresh_fertilizer_blend_ui()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
end

function M:on_disable()
  base.on_disable(self)
  CsGameplayUtilitiesCameraUtil.PopState("FertilizerBlending")
  EntityUtil.hide_or_show_avatar(player_module:get_player_guid(), true, 0.3)
end

function M:on_destroy()
  self._slot_panels = {}
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_fertilizer_blend_bag_slot_changed, function()
    self:refresh_fertilizer_blend_ui()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_start, pack(self, M._on_btn_start_click))
  self:bind_callback(self._btn_dialog, pack(self, M._on_btn_dialog_click))
  self:bind_callback(self._btn_close_tip, pack(self, M._on_btn_close_tip_click))
  self:bind_callback(self._btn_growth, pack(self, M._on_btn_growth_click))
  self:bind_callback(self._btn_help, pack(self, M._on_btn_help_click))
end

function M:_init_progress_data()
  self._progress_data = {
    [fertilizer_blend_module.element_type.kalium] = {
      panel = {},
      trans = self._trans_progress_k,
      value = 0,
      max = 100,
      text_ids = {
        title_lock = "FertilizerBlending_MoreValue1_Lock",
        title_unlock = "FertilizerBlending_MoreValue1",
        info_lock = "FertilizerBlending_MoreValue2_Lock",
        info_unlock = "FertilizerBlending_MoreValue2"
      }
    },
    [fertilizer_blend_module.element_type.nitrogen] = {
      panel = {},
      trans = self._trans_progress_n,
      value = 0,
      max = 100,
      text_ids = {
        title_lock = "FertilizerBlending_StrongValue1_Lock",
        title_unlock = "FertilizerBlending_StrongValue1",
        info_lock = "FertilizerBlending_StrongValue2_Lock",
        info_unlock = "FertilizerBlending_StrongValue2"
      }
    },
    [fertilizer_blend_module.element_type.phosphorus] = {
      panel = {},
      trans = self._trans_progress_p,
      value = 0,
      max = 100,
      text_ids = {
        title_lock = "FertilizerBlending_SpeedValue1_Lock",
        title_unlock = "FertilizerBlending_SpeedValue1",
        info_lock = "FertilizerBlending_SpeedValue2_Lock",
        info_unlock = "FertilizerBlending_SpeedValue2"
      }
    }
  }
  local elements_max = fertilizer_blend_module:get_elements_max_limit()
  for type, data in pairs(self._progress_data) do
    data.max = 0 < elements_max[type] and elements_max[type] or 100
    data.panel = self:add_panel(progress_item_cls, data.trans)
    data.panel:set_type(type)
    self:bind_callback(data.panel:get_btn(), function()
      self:_on_btn_show_tip_click(type)
    end)
  end
end

function M:_on_btn_close_click()
  self:close_self()
  fertilizer_blend_module:on_close_main_page()
end

function M:_do_put_in_item(server_data, num)
  if is_null(server_data) or num == nil or num <= 0 then
    return
  end
  local selected_guids = {}
  local select_stack_info = back_bag_module:get_select_stack_info_by_stack_id(server_data.StackGuid)
  if select_stack_info ~= nil then
    for selected_guid, _ in pairs(select_stack_info) do
      table.insert(selected_guids, selected_guid)
    end
  end
  fertilizer_blend_module:add_selected_item(server_data.ConfigId, server_data.StackGuid, selected_guids, num, server_data:IsSingle())
  self:refresh_fertilizer_blend_ui()
end

function M:_on_btn_start_click()
  fertilizer_blend_module:start_fertilizer_blend(self._target_guid, function()
    self:close_self()
    fertilizer_blend_module:on_close_main_page()
  end)
end

function M:_on_btn_dialog_click()
  common_ui_module:show_introduction_dialog(common_ui_module.introduction_dialog_type.fertilizer_blend)
end

function M:_on_btn_show_tip_click(type)
  self._state_tip:SetState(type)
  local text_ids = self._progress_data[type].text_ids
  if self._progress_data[type].panel:is_unlocked() then
    UIUtil.set_text_by_id(self._txt_tip_title, text_ids.title_unlock)
    UIUtil.set_text_by_id(self._txt_tip_info, text_ids.info_unlock)
  else
    UIUtil.set_text_by_id(self._txt_tip_title, text_ids.title_lock)
    UIUtil.set_text_by_id(self._txt_tip_info, text_ids.info_lock)
  end
  if not red_point_module:is_recorded_with_id(red_point_module.red_point_type.fertilizer_blend_knp, type) then
    red_point_module:record_with_id(red_point_module.red_point_type.fertilizer_blend_knp, type)
    self._progress_data[type].panel:refresh()
  end
end

function M:_on_btn_close_tip_click()
  self._state_tip:SetState(0)
end

function M:_on_btn_growth_click()
  crop_growth_module:open_page()
end

function M:_on_btn_help_click()
  tutorial_module:open_tutorial_handbook_page_with_tutorial_id(6, 1, 1)
end

function M:refresh_ui()
  base.refresh_ui(self)
  self._stack_num_panel:change_state(EUIState.Hide)
  UIUtil.set_active(self._btn_confirm_push, false)
  self:_refresh_crop_growth()
end

function M:_refresh_crop_growth()
  UIUtil.set_text(self._txt_growth_lv, tostring(crop_growth_module:get_display_level()))
  if crop_growth_module:is_can_upgrade() then
    self._red_growth:ShowRedPoint(RedPointType.GiftRP)
  else
    self._red_growth:ShowRedPoint(RedPointType.None)
  end
end

function M:refresh_fertilizer_blend_ui()
  self:refresh_slot_ui()
  self:_refresh_tips()
  self:_refresh_progress_ui()
end

function M:refresh_selected_ui(select_item_data)
  base.refresh_selected_ui(self, select_item_data)
  if is_null(select_item_data) then
    self._stack_num_panel:change_state(EUIState.Hide)
    UIUtil.set_active(self._btn_confirm_push, false)
  end
end

function M:refresh_slot_ui()
  local items = fertilizer_blend_module:get_ordered_selected_items()
  for i = 1, #items do
    local cls = self._slot_panels[i]
    if cls == nil then
      local obj = self._list_slot:AddItem(0)
      cls = self:add_panel(slot_item_cls, obj)
      self._slot_panels[i] = cls
    end
    cls:refresh(items[i])
  end
  for i = #items + 1, #self._slot_panels do
    self._slot_panels[i]:refresh(nil)
  end
end

function M:_refresh_tips()
  local has_selected_any_item = fertilizer_blend_module:get_selected_items_count() > 0
  self._btn_start.interactable = has_selected_any_item
  if has_selected_any_item then
    self._state_empty:SetState(1)
  else
    self._state_empty:SetState(0)
  end
  local total_num = fertilizer_blend_module:get_total_selected_num()
  local max_num = fertilizer_blend_module.total_put_in_max_num
  UIUtil.set_text(self._txt_num, string.format("%d/%d", total_num, max_num))
  self._state_num_max:SetState(total_num >= max_num and 1 or 0)
end

function M:_refresh_progress_ui()
  local is_preview_unlocked = fertilizer_blend_module:is_element_unlocked(fertilizer_blend_module.element_type.nitrogen)
  self._state_preview_unlock:SetState(is_preview_unlocked and 1 or 0)
  fertilizer_blend_module:refresh_elements_value()
  for type, data in pairs(self._progress_data) do
    data.value = fertilizer_blend_module:get_element_value(type)
    self._progress_data[type].panel:set_precent(100 * data.value / data.max)
  end
  local min, max, is_max = fertilizer_blend_module:get_preview_output_num()
  UIUtil.set_active(self._trans_proportion_tip, is_preview_unlocked and is_max)
  if min == 0 and max == 0 then
    UIUtil.set_active(self._trans_consuming, false)
    self._state_output_max:SetState(0)
    return
  end
  UIUtil.set_active(self._trans_consuming, true)
  if min ~= max then
    UIUtil.set_text_by_id(self._txt_output, "Planting_Fertilizer_Num", string.format("%s~%s", TextMapFormatUtil.FormatInteger(min), TextMapFormatUtil.FormatInteger(max)))
  else
    UIUtil.set_text_by_id(self._txt_output, "Planting_Fertilizer_Num", TextMapFormatUtil.FormatInteger(min))
  end
  self._state_output_max:SetState(is_max and 1 or 0)
  local consuming_seconds = fertilizer_blend_module:get_consuming_time_seconds(max)
  UIUtil.set_text(self._txt_time, UIUtil.format_left_time(consuming_seconds))
end

function M:on_update_bag_item_selected_num(server_data)
  base.on_update_bag_item_selected_num(self, server_data)
  if is_null(server_data) then
    return
  end
  if self:get_cur_select_item_guid() <= 0 then
    self._stack_num_panel:change_state(EUIState.Hide)
    UIUtil.set_active(self._btn_confirm_push, false)
    return
  end
  if server_data.StackGuid ~= self:get_cur_select_item_guid() then
    return
  end
  local cur_num = self:get_cur_select_item_num()
  if cur_num <= 0 then
    self._stack_num_panel:change_state(EUIState.Hide)
    UIUtil.set_active(self._btn_confirm_push, false)
    return
  end
  local other_selected_num = fertilizer_blend_module:get_total_selected_num_exclude(server_data.StackGuid)
  local max_num = fertilizer_blend_module.total_put_in_max_num
  local remain = max_num - other_selected_num
  if remain <= 0 then
    UIUtil.show_tips_by_text_id("FertilizerBlending_PutInto_Full_Tips")
    self._stack_num_panel:change_state(EUIState.Hide)
    UIUtil.set_active(self._btn_confirm_push, false)
    self:refresh_cur_select_item_num(0)
    return
  end
  local panel_max_num = math.min(server_data.Count, remain)
  if not fertilizer_blend_module:has_selected_item(server_data.StackGuid) then
    cur_num = fertilizer_blend_module:get_auto_put_in_num(server_data.ConfigId, panel_max_num)
  else
    cur_num = math.min(cur_num, panel_max_num)
  end
  self:refresh_cur_select_item_num(cur_num)
  self._stack_num_panel:change_state(EUIState.Show)
  self._stack_num_panel:show({
    cur_num = cur_num,
    max_num = panel_max_num,
    min_num = 1,
    server_data = server_data,
    is_show_sell_coin = false,
    num_change_callback = function(new_num)
      self:refresh_cur_select_item_num(new_num)
      self:_do_put_in_item(server_data, new_num)
    end
  })
  self:_do_put_in_item(server_data, cur_num)
end

function M:subtract_select_item_num(server_data, cur_num)
  if not is_null(server_data) then
    fertilizer_blend_module:remove_selected_item_by_stack_guid(server_data.StackGuid)
    self:refresh_fertilizer_blend_ui()
  end
  return 0
end

return M
