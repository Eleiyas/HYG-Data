local M = G.Class("MiTaiOrderDetailPanel", "UI/MiTai/MiTaiBasePanel")
local base = M.super
local MiTaiUtil = require("UI/MiTai/MiTaiUtil")
local NpcMoveHouseUtil = require("UI/NpcHouseMove/NpcMoveHouseUtil")

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MiTai/MiTaiOrderDetailPanel"
end

function M:on_create()
  MiTaiUtil = require("UI/MiTai/MiTaiUtil")
  self._pools = {
    item = {},
    item_big = {},
    feature = {},
    color = {}
  }
  self._active_entries = {
    item = {},
    item_big = {},
    feature = {},
    color = {}
  }
  base.on_create(self)
  self._toggles = {
    {
      toggle = self._toggle_player_house,
      house_type = 1
    },
    {
      toggle = self._toggle_npc_house,
      house_type = 2
    },
    {
      toggle = self._toggle_function_building,
      house_type = 3
    }
  }
  self._cur_view_mode = 1
  self._is_night = false
  self._cur_house_type = 1
  self._coin_view = self:add_panel(common_ui_module.common_coin_item_view_cls, self._obj_coin_item, {
    coin_id = back_bag_module.coin_type.gold,
    auto_update = true
  })
  self:bind_callbacks()
  self:_refresh_view_mode_state()
  self:_refresh_player_house_only_buttons()
end

function M:on_enable()
  base.on_enable(self)
  if self._is_need_reset_time then
    self._is_need_reset_time = false
    if not is_null(self._time_animator) then
      self._time_animator:SetTrigger("day")
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  self._is_need_reset_time = false
end

function M:refresh_panel()
  self._selected_color_id = 0
  if self.order_list and self.selected_index and self.order_list[self.selected_index] then
    local order = self.order_list[self.selected_index]
    UIUtil.set_active(self._trans_emptystate, false)
    UIUtil.set_active(self._trans_nonemptystate, true)
    self:display_order_details(order)
    self:update_arrow_buttons()
  else
    UIUtil.set_active(self._trans_emptystate, true)
    self.holder:clear_house_obj()
    UIUtil.set_active(self._trans_nonemptystate, false)
  end
  UIUtil.set_active(self._trans_mat_item, false)
  UIUtil.set_active(self._trans_color_item, false)
  UIUtil.set_active(self._trans_feature_entry, false)
end

function M:refresh_color_selection(order_id)
  MiTaiUtil.clear_and_recycle_entries(self._pools.color, self._active_entries.color)
  local color_cfgs = list_to_table(ExcelDataUtil.get_value(typeof(BHouseColorCfg), order_id)) or {}
  if 0 < #color_cfgs then
    UIUtil.set_active(self._trans_color_panel, true)
    local first_toggle
    for i, color in ipairs(color_cfgs) do
      local color_item = MiTaiUtil.add_entry(self._pools.color, self._active_entries.color, self._trans_color_item, self._trans_color_items_parent)
      local item_binder = UIUtil.get_mono_binder_field(color_item)
      local mitai_color_cfg = ExcelDataUtil.get_value(typeof(BMiTaiColorCfg), color.colorid)
      if mitai_color_cfg then
        local trimmed_color_value = string.gsub(mitai_color_cfg.colorvalue, "^%s*(.-)%s*$", "%1")
        UIUtil.set_image_color(item_binder._img_color, trimmed_color_value)
      end
      self:bind_callback(item_binder._toggle, function(is_on)
        if is_on then
          self._selected_color_id = color.colorid
          if mitai_color_cfg then
            self:on_color_selected(mitai_color_cfg)
          end
        end
      end)
      if i == 1 then
        first_toggle = item_binder._toggle
        self._selected_color_id = color.colorid
        if mitai_color_cfg then
          self:on_color_selected(mitai_color_cfg)
        end
      end
    end
    first_toggle:SetIsOnWithoutNotify(true)
  else
    UIUtil.set_active(self._trans_color_panel, false)
  end
end

function M:on_color_selected(mitai_color_cfg)
  self.holder:change_house_obj_material(mitai_color_cfg.materialpath, mitai_color_cfg.doormaterialpath)
end

function M:update_arrow_buttons()
  if #self.order_list <= 1 then
    UIUtil.set_active(self._trans_btn_arrow_left, false)
    UIUtil.set_active(self._trans_btn_arrow_right, false)
  else
    UIUtil.set_active(self._trans_btn_arrow_left, true)
    UIUtil.set_active(self._trans_btn_arrow_right, true)
  end
end

function M:bind_callbacks()
  self:bind_callback(self._btn_arrow_left, pack(self, M.on_btn_arrow_left_clicked))
  self:bind_callback(self._btn_arrow_right, pack(self, M.on_btn_arrow_right_clicked))
  self:bind_callback(self._btn_back, pack(self, M._on_btn_close))
  self:bind_callback(self._btn_confirm, pack(self, M._on_btn_try_purchase))
  self:bind_callback(self._btn_ongoing_order_panel, pack(self, M._on_btn_ongoing_order))
  self:bind_callback(self._btn_switch_mode, pack(self, M._on_btn_switch_mode))
  self:bind_callback(self._btn_time, pack(self, M._on_btn_time))
  for _, toggle_data in ipairs(self._toggles) do
    self:bind_callback(toggle_data.toggle, function(is_on)
      if is_on then
        self._cur_house_type = toggle_data.house_type
        self:_refresh_player_house_only_buttons()
        self:reset_view_to_default()
        self:on_toggle_changed(toggle_data.house_type)
      end
    end)
  end
end

function M:on_toggle_changed(house_type)
  self.order_list = self.holder:get_order_list_by_house_type(house_type, false)
  self.selected_index = 1
  self:refresh_panel()
  self:refresh_red_points()
end

function M:_on_btn_switch_mode()
  if self.holder:is_loading_house() then
    return
  end
  self._cur_view_mode = self._cur_view_mode == 0 and 1 or 0
  self:_refresh_view_mode_state()
  if self._cur_view_mode == 0 then
    self:_refresh_indoor_plan()
    self.holder:clear_house_obj()
  else
    local order = self:get_selected_order()
    if order then
      self.holder:load_house_obj(order, false)
    end
  end
end

function M:_refresh_view_mode_state()
  if not is_null(self._state_mode) then
    self._state_mode:SetState(self._cur_view_mode)
  end
end

function M:_refresh_indoor_plan()
  if not self._cur_house_cfg then
    return
  end
  local plan_path = self._is_night and self._cur_house_cfg.indoorplanpathnight or self._cur_house_cfg.indoorplanpathday
  if not string.is_valid(plan_path) then
    return
  end
  UIUtil.set_image(self._img_indoor_plan, plan_path, self:get_load_proxy())
end

function M:_on_btn_time()
  if self.holder:is_time_switching() then
    return
  end
  local to_night = not self._is_night
  if not self.holder:on_switch_time(to_night) then
    return
  end
  self._is_night = to_night
  if self._cur_view_mode == 0 then
    self:_refresh_indoor_plan()
  end
  if not is_null(self._time_animator) then
    self._time_animator:SetTrigger(to_night and "trans_2" or "trans_3")
  end
end

function M:_refresh_player_house_only_buttons()
  local is_player_house = self._cur_house_type == 1
  UIUtil.set_active(self._btn_switch_mode, is_player_house)
  UIUtil.set_active(self._btn_time, true)
end

function M:reset_view_to_default()
  self._cur_view_mode = 1
  self:_refresh_view_mode_state()
end

function M:_on_btn_close()
  self.holder:close_self()
end

function M:_on_btn_try_purchase()
  local selected_order = self:get_selected_order()
  if not selected_order then
    return
  end
  local house_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), selected_order.Id)
  if not house_cfg then
    return
  end
  if not selected_order.UnlockOrder then
    if house_cfg.unlocktips then
      UIUtil.show_tips(house_cfg.unlocktips)
    end
    return
  end
  if house_cfg.housetype == 2 then
    if not MiTaiUtil.is_saving_requirement_met(selected_order) then
      UIUtil.show_tips_by_text_id("MiTai_Insufficient_Blueprint")
      return
    end
    if house_cfg.rank == 1 and CsNpcInvitationModuleUtil.GetSettledOnIslandNpcCount() >= NpcMoveHouseUtil.get_resident_limit() then
      UIUtil.show_tips_by_text_id("MiTai_Island_NPC_Full")
      return
    end
    self.holder:show_contract_panel(selected_order, self._selected_color_id or 0)
    return
  end
  local coin_material
  for _, material in ipairs(MiTaiUtil.parse_material(selected_order, true)) do
    if ExcelDataUtil.get_value(typeof(BIdCfg), material.mat_id) then
      coin_material = material
      break
    end
  end
  if not coin_material then
    return
  end
  local required_coin = coin_material.discounted_num or coin_material.original_num
  local saved_coin = 0
  if selected_order.UnlockOrder.PurchaseSavedItemMap and selected_order.UnlockOrder.PurchaseSavedItemMap:ContainsKey(coin_material.mat_id) then
    saved_coin = selected_order.UnlockOrder.PurchaseSavedItemMap[coin_material.mat_id]
  end
  if required_coin <= saved_coin then
    self:reset_house_model()
    self.holder:show_contract_panel(selected_order, self._selected_color_id or 0)
    return
  end
  local player_coin = MiTaiUtil.get_player_material_count(coin_material.mat_id)
  local max_selectable = math.min(player_coin, required_coin - saved_coin)
  if max_selectable < 1 then
    UIUtil.show_tips_by_text_id("MiTai_Insufficient_Coins", MiTaiUtil.get_coin_name(coin_material.mat_id))
    return
  end
  UIManagerInstance:open("UI/MiTai/MiTaiCoinSavingDialog", {
    mat_id = coin_material.mat_id,
    max_num = max_selectable,
    order = selected_order,
    player_has_num = player_coin,
    required_num = required_coin,
    saved_num = saved_coin
  })
end

function M:_on_btn_ongoing_order()
  self.holder:show_ongoing_order_panel()
end

function M:on_btn_arrow_left_clicked()
  self:select_previous_order()
end

function M:on_btn_arrow_right_clicked()
  self:select_next_order()
end

function M:reset_house_model()
  local selected_order = self:get_selected_order()
  if not selected_order then
    return
  end
  if self._cur_view_mode ~= 1 then
    self._cur_view_mode = 1
    self:_refresh_view_mode_state()
    self.holder:load_house_obj(selected_order, false)
  end
end

function M:display_order_details(order)
  if not order then
    return
  end
  local house_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), order.Id)
  self._cur_house_cfg = house_cfg
  if self._cur_view_mode == 0 then
    self:_refresh_indoor_plan()
    self.holder:clear_house_obj()
  else
    self.holder:load_house_obj(order, true)
  end
  local has_red_point = not red_point_module:is_recorded_with_id(red_point_module.red_point_type.mitai_unread_order, order.Id)
  if has_red_point then
    self._reddot:ShowRedPoint(RedPointType.UnlockRP)
    red_point_module:record_with_id(red_point_module.red_point_type.mitai_unread_order, order.Id)
  else
    self._reddot:ShowRedPoint(RedPointType.None)
  end
  self:refresh_red_points()
  if house_cfg then
    if self._cur_house_type == 1 then
      UIUtil.set_active(self._trans_lock_score, order.ReleasedOrder and not order.UnlockOrder)
      UIUtil.set_text(self._txt_unlock_condition, house_cfg.unlockconddes)
      UIUtil.set_text_by_id(self._txt_unlock_now_score, "MiTai_Order_UnlockTip2", CsMiTaiModuleUtil.historyMaxScore)
    else
      UIUtil.set_active(self._trans_lock_score, not MiTaiUtil.is_saving_requirement_met(order))
      UIUtil.set_text_by_id(self._txt_unlock_condition, "Mitai_Order_NPCUnlockTip")
      UIUtil.set_text(self._txt_unlock_now_score, "")
    end
    UIUtil.set_text(self._txt_buildingname, house_cfg.name)
    UIUtil.set_text(self._txt_buildingdetail, house_cfg.slogan)
    MiTaiUtil.set_text_and_visibility(self._trans_outdoor_size, self._txt_outdoor_size, MiTaiUtil.localize_multiply_sign(house_cfg.descoutdoor))
    local indoor_desc = string.is_valid(house_cfg.descindoor) and house_cfg.descindoor or house_cfg.descindoortext or ""
    MiTaiUtil.set_text_and_visibility(self._trans_indoor_size, self._txt_indoor_size, MiTaiUtil.localize_multiply_sign(indoor_desc))
    MiTaiUtil.set_text_and_visibility(self._trans_depot_size, self._txt_depot_size, house_cfg.descstash)
    MiTaiUtil.set_text_and_visibility(self._trans_desc_other, self._txt_desc_other, house_cfg.descother)
    MiTaiUtil.set_service_type_text(self._txt_title, house_cfg)
    MiTaiUtil.set_npc_icon(self._img_icon_npc, self._trans_icon_npc, order, self:get_load_proxy())
    MiTaiUtil.set_discount_visibility(self._trans_discount, self._img_discount, order, self:get_load_proxy())
    MiTaiUtil.update_material_entries(self._pools.item, self._active_entries.item, order, self._trans_mat_item, self._trans_mat_parent, true, true, self:get_load_proxy(), nil, pack(self, self.bind_callback), true, self._pools.item_big, self._active_entries.item_big, self._trans_item_big, self._trans_item_big_parent, self.holder:get_btn_closearea())
    self:refresh_color_selection(order.Id)
    self:refresh_purchase_button_text(order)
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_content_detail)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_feature_parent)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_mat_parent)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_color_items_parent)
end

function M:update_order_detail(new_order_list)
  if new_order_list then
    self.order_list = new_order_list
  end
  local order = self.order_list[self.selected_index]
  if not order then
    self.selected_index = 1
    order = self.order_list[self.selected_index]
    if not order then
      return
    end
  end
  MiTaiUtil.update_material_entries(self._pools.item, self._active_entries.item, order, self._trans_mat_item, self._trans_mat_parent, true, true, self:get_load_proxy(), nil, pack(self, self.bind_callback), true, nil, nil, nil, nil, self.holder:get_btn_closearea())
  self:refresh_purchase_button_text(order)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_mat_parent)
end

function M:select_previous_order()
  if self.holder:is_loading_house() then
    return
  end
  if self.selected_index > 1 then
    self.selected_index = self.selected_index - 1
  else
    self.selected_index = #self.order_list
  end
  self:display_order_details(self.order_list[self.selected_index])
end

function M:select_next_order()
  if self.holder:is_loading_house() then
    return
  end
  if self.selected_index < #self.order_list then
    self.selected_index = self.selected_index + 1
  else
    self.selected_index = 1
  end
  self:display_order_details(self.order_list[self.selected_index])
end

function M:get_selected_order()
  if not self.order_list then
    return nil
  end
  return self.order_list[self.selected_index]
end

function M:get_selected_color_id()
  return self._selected_color_id or 0
end

function M:get_current_house_type()
  return self._cur_house_type
end

function M:is_night()
  return self._is_night == true
end

function M:refresh_purchase_button_text(order)
  if not order then
    return
  end
  local house_cfg = ExcelDataUtil.get_value(typeof(BHouseServerCfg), order.Id)
  if not house_cfg then
    return
  end
  if house_cfg.housetype == 2 then
    UIUtil.set_active(self._btn_confirm, MiTaiUtil.is_saving_requirement_met(order))
    UIUtil.set_text_by_id(self._txt_try_purchase, "MiTai_Btn_Claim")
    return
  else
    UIUtil.set_active(self._btn_confirm, order.UnlockOrder)
  end
  local is_met = MiTaiUtil.is_saving_requirement_met(order)
  UIUtil.set_text_by_id(self._txt_try_purchase, is_met and "MiTai_Btn_PlaceOrder" or "MiTai_Btn_Save")
end

function M:reset_time_to_day()
  self._is_night = false
  self._is_need_reset_time = true
end

function M:set_toggle(house_type)
  if self._toggles and self._toggles[house_type] then
    for _, toggle_data in ipairs(self._toggles) do
      if toggle_data.toggle.isOn then
        toggle_data.toggle.isOn = false
      end
    end
    self._toggles[house_type].toggle.isOn = true
  end
end

function M:refresh_red_points()
  if not self._toggles then
    return
  end
  for _, toggle_data in ipairs(self._toggles) do
    local has_red_point = false
    local orders = self.holder:get_order_list_by_house_type(toggle_data.house_type, true)
    if orders then
      for _, order in ipairs(orders) do
        if not red_point_module:is_recorded_with_id(red_point_module.red_point_type.mitai_unread_order, order.Id) then
          has_red_point = true
          break
        end
      end
    end
    local toggle_binder = UIUtil.get_mono_binder_field(toggle_data.toggle.gameObject)
    if has_red_point then
      toggle_binder._reddot:ShowRedPoint(RedPointType.WeakRP)
    else
      toggle_binder._reddot:ShowRedPoint(RedPointType.None)
    end
  end
end

function M:guard_buttons(interactable)
  if self._btn_confirm then
    self._btn_confirm.interactable = interactable
  end
  if self._btn_ongoing_order_panel then
    self._btn_ongoing_order_panel.interactable = interactable
  end
end

return M
