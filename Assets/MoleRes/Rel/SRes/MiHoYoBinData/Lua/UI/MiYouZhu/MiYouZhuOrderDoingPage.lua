local M = G.Class("MiYouZhuOrderDoingPage", G.UIWindow)
local base = G.UIWindow
local reward_list_panel_cls = require("UI/MiYouZhu/MiYouZhuRewardItemListPanel")
local HousePhotoCropPixels = {
  Left = 0,
  Right = 0,
  Top = 362,
  Bottom = 362
}
local order_unlock_refresh_interval = 1

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/NpcHouseOrder/MiYouZhuOrderDoingPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self.pools = {
    star_item = {
      pool = {},
      active = {}
    },
    reward_item = {
      pool = {},
      active = {}
    }
  }
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_bind_order_type_tab_callbacks()
  self._order_list_panel = self:add_panel("UI/MiYouZhu/MiYouZhuOrderTotalList", self._trans_order_list_panel)
  self._favor_tag = self:add_panel("UI/MiYouZhu/MiYouZhuOrderFavorTag", self._trans_favor)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  local extra_data = self:get_extra_data()
  self.order = extra_data.order
  self:refresh()
end

function M:on_disable()
  base.on_disable(self)
  self:_reset_order_unlock_countdown()
end

function M:update(delta_time)
  base.update(self, delta_time)
  if not self._order_unlock_timestamp then
    return
  end
  self._order_unlock_refresh_timer = self._order_unlock_refresh_timer + delta_time
  if self._order_unlock_refresh_timer < order_unlock_refresh_interval then
    return
  end
  self._order_unlock_refresh_timer = self._order_unlock_refresh_timer - order_unlock_refresh_interval
  self:_refresh_order_unlock_countdown()
end

function M:on_destroy()
  if not_null(self._house_photo_crop_material) then
    if not_null(self._img_npchouse) and not_null(self._house_photo_base_material) then
      self._img_npchouse.material = self._house_photo_base_material
    end
    UnityObject.Destroy(self._house_photo_crop_material)
    self._house_photo_crop_material = nil
  end
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnSyncNpcHouseOrderNotify, pack(self, M._on_order_data_updated))
  self:add_evt_listener(EventID.LuaOnNpcHouseOrderUpdateNotify, pack(self, M._on_order_data_updated))
  self:add_evt_listener(EventID.LuaNpcHouseOrderScreenshotCleared, pack(self, M._on_order_data_updated))
end

function M:_on_order_data_updated()
  if self.is_active then
    self:refresh()
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_design, pack(self, M._on_btn_design_click))
  self:bind_callback(self._btn_rebuild, pack(self, M._on_btn_design_click))
  self:bind_callback(self._btn_track, function(is_on)
    if is_on then
      UIUtil.show_tips_by_text_id("MiYouZhuOrder_SetGoal")
    else
      UIUtil.show_tips_by_text_id("MiYouZhuOrder_CancelGoal")
    end
    tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.miyouzhu, self.order.OrderCfgId, is_on, true)
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:_on_btn_design_click()
  if not self.order then
    return
  end
  if world_editor_module:try_block_npc_house_decor_with_tip() then
    return
  end
  if npc_house_order_module:is_order_state_finished(self.order) then
    self:_handle_finished_order()
  else
    self:_handle_unfinished_order()
  end
end

function M:_handle_finished_order()
  CsMiTaiModuleUtil.PlaceMitaiDecorationOrder(self.order.OrderCfgId, function(result)
    if result and result.Retcode == 0 then
      if GameSceneUtility.IsCurrentSceneNpcHome(self.quest_cfg.npcid) then
        self:_enter_edit_mode(self.order.OrderCfgId)
      else
        self:_show_travel_confirmation()
      end
    end
  end)
end

function M:_handle_unfinished_order()
  if GameSceneUtility.IsCurrentSceneNpcHome(self.quest_cfg.npcid) then
    self:_enter_edit_mode()
  else
    self:_show_travel_confirmation()
  end
end

local enter_editor_net_tip_delay = 3

function M:_enter_edit_mode(order_cfg_id)
  if world_editor_module:try_block_npc_house_decor_with_tip() then
    return
  end
  self:close_self()
  if order_cfg_id then
    CsMiTaiModuleUtil.curOrder = CsMiTaiModuleUtil.FindOrder(order_cfg_id)
  else
    CsMiTaiModuleUtil.curOrder = self.order
  end
  world_editor_module:set_pending_miyouzhu_order_entry(true)
  if world_editor_module:enter_world_editor() then
    self:_schedule_enter_editor_net_tip()
  else
    world_editor_module:set_pending_miyouzhu_order_entry(false)
  end
end

function M:_schedule_enter_editor_net_tip()
  CsCoroutineManagerUtil.Invoke(enter_editor_net_tip_delay, function()
    if not UIManagerInstance:is_show("UI/WorldEditor/WorldEditorPage") then
      UIUtil.show_tips_by_text_id("NpcDecorNetCrushTips")
    end
  end)
end

function M:_show_travel_confirmation()
  local popup = UIUtil.get_confirm_popup()
  local npc_name = ""
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), self.quest_cfg.npcid)
  if npc_cfg then
    npc_name = npc_cfg.name
  end
  popup:set_texts(UIUtil.get_text_by_id("Npc_HouseOrder_Jump_To_Npc_House_Content", npc_name), UIUtil.get_text_by_id("Npc_HouseOrder_Jump_To_Npc_House_Yes"), UIUtil.get_text_by_id("Npc_HouseOrder_Jump_To_Npc_House_No"), nil)
  popup:set_callbacks(function()
    CsGameplayUtilitiesSceneUtil.JumpToNpcHouseByPlayerRequest(self.quest_cfg.npcid)
    self:close_self()
  end)
  popup:show()
end

function M:_bind_order_type_tab_callbacks()
  if is_null(self._trans_tab) then
    return
  end
  self._toggles = {
    self._tog_01,
    self._tog_02
  }
  self._toggle_texts = {
    UIUtil.find_text(self._toggles[1].transform, "txt_title"),
    UIUtil.find_text(self._toggles[2].transform, "txt_title")
  }
  self._lock_icon = UIUtil.find_trans(self._toggles[2].transform, "img_icon")
  self._order_types = {
    npc_house_order_module.order_type.Easy,
    npc_house_order_module.order_type.Hard
  }
  for index = 1, 2 do
    local target_order_type = self._order_types[index]
    self:bind_callback(self._toggles[index], function(is_on)
      if not is_on or self._is_refreshing_order_type_tabs then
        return
      end
      self:_switch_order_by_type(target_order_type)
    end)
  end
  if self._toggle_texts[1] then
    UIUtil.set_text_by_id(self._toggle_texts[1], "MiYouZhuApp_SimpleOrder")
  end
  if self._toggle_texts[2] then
    UIUtil.set_text_by_id(self._toggle_texts[2], "MiYouZhuApp_ComplexOrder")
  end
end

function M:_can_display_order(order)
  return not_null(order)
end

function M:_find_order_by_type(order_type)
  if is_null(self.quest_cfg) then
    return nil
  end
  local orders_by_npc = npc_house_order_module:get_order_list_grouped_by_npc(true)
  local npc_orders = orders_by_npc and orders_by_npc[self.quest_cfg.npcid]
  if not npc_orders then
    return nil
  end
  for _, order in ipairs(npc_orders) do
    local quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(order.OrderCfgId)
    if not_null(quest_cfg) and npc_house_order_module:get_order_type(quest_cfg) == order_type then
      return order
    end
  end
  return nil
end

function M:_switch_order_by_type(order_type)
  local target_order = self:_find_order_by_type(order_type)
  if not self:_can_display_order(target_order) then
    self:_refresh_order_type_tabs()
    return
  end
  if not_null(self.order) and self.order.OrderCfgId == target_order.OrderCfgId then
    return
  end
  self.order = target_order
  self:refresh()
end

function M:_refresh_order_type_tabs()
  if not self._trans_tab then
    return
  end
  for index, order_type in ipairs(self._order_types) do
    local order = self:_find_order_by_type(order_type)
    local can_display = self:_can_display_order(order)
    self._toggles[index].interactable = can_display
    if not_null(self._lock_icon) and order_type == npc_house_order_module.order_type.Hard then
      UIUtil.set_active(self._lock_icon, not can_display)
    end
  end
  local order_type = npc_house_order_module:get_order_type(self.quest_cfg)
  local active_idx = order_type == npc_house_order_module.order_type.Hard and 2 or 1
  self._is_refreshing_order_type_tabs = true
  self._toggles[active_idx].isOn = true
  self._is_refreshing_order_type_tabs = false
end

function M:refresh()
  UIUtil.set_active(self._trans_btn_design, true)
  if not self.order then
    return
  end
  self.quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(self.order.OrderCfgId)
  if not self.quest_cfg then
    return
  end
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), self.quest_cfg.npcid)
  if npc_cfg then
    UIUtil.set_image(self._img_icon_npc, npc_cfg.iconnamesmall, self:get_load_proxy())
    UIUtil.set_text_by_id(self._txt_title, "MiYouZhuOrderDoing_NPCsOrder", npc_cfg.name)
  end
  self:_reset_order_unlock_countdown()
  local state_idx
  if npc_house_order_module:is_order_state_visible(self.order) or npc_house_order_module:is_order_state_unreleased(self.order) then
    state_idx = 2
  elseif npc_house_order_module:is_order_state_finished(self.order) then
    state_idx = 1
  else
    state_idx = 0
  end
  if self._state_first_time then
    self._state_first_time:SetState(state_idx)
  end
  if state_idx == 0 then
    self:_refresh_unfinished_view()
  elseif state_idx == 1 then
    self:_refresh_finished_view()
  else
    self:_refresh_order_unlock_tip()
  end
  UIUtil.set_text(self._txt_name, self.quest_cfg.name)
  self:_refresh_order_type_tabs()
  local is_track = CsTrackingModuleUtil.IsTrackingByTrackType(tracking_module.track_type.feature, tracking_module.data_source_type.miyouzhu, self.order.OrderCfgId)
  self._btn_track.isOnValue = is_track
end

function M:_refresh_unfinished_view()
  self._order_list_panel:refresh(self.order, 1)
  self._favor_tag:refresh(self.order)
end

function M:_refresh_finished_view()
  self:_set_house_photo(self._img_npchouse)
  self:_refresh_stars()
  self:_refresh_rewards()
end

function M:_refresh_order_unlock_tip()
  if not self._txt_order_unlock then
    return
  end
  if npc_house_order_module:is_order_state_unreleased(self.order) then
    UIUtil.set_text_by_id(self._txt_order_unlock, "MiYouZhuApp_OrderNotAccepted")
    return
  end
  self._order_unlock_timestamp = npc_house_order_module:get_order_unlock_timestamp(self.quest_cfg)
  if not self._order_unlock_timestamp then
    UIUtil.set_text_by_id(self._txt_order_unlock, "MiYouZhuApp_SimpleNotFinish")
    return
  end
  self:_refresh_order_unlock_countdown()
end

function M:_refresh_order_unlock_countdown()
  self._order_unlock_timestamp, self._order_unlock_last_text = npc_house_order_module:refresh_order_unlock_countdown(self._txt_order_unlock, self._order_unlock_timestamp, self._order_unlock_last_text)
  if not self._order_unlock_timestamp then
    self._order_unlock_refresh_timer = 0
  end
end

function M:_reset_order_unlock_countdown()
  self._order_unlock_timestamp = nil
  self._order_unlock_refresh_timer = 0
  self._order_unlock_last_text = nil
end

function M:_set_house_photo(img_target)
  if not img_target then
    return
  end
  local default_pic_cfg = ExcelDataUtil.get_value(typeof(BNpcDefaultPic), self.quest_cfg.npcid)
  local sprite = npc_house_order_module:get_order_house_icon(self.order.OrderCfgId)
  if not_null(sprite) then
    UIUtil.set_image(img_target, sprite)
    self:_apply_house_photo_crop(img_target, sprite)
  elseif not_null(default_pic_cfg) then
    UIUtil.set_image(img_target, default_pic_cfg.defaultpicpath, self:get_load_proxy())
    self:_apply_house_photo_crop(img_target, img_target.sprite)
  end
end

function M:_apply_house_photo_crop(img_target, sprite)
  if is_null(sprite) or is_null(sprite.texture) or sprite.texture.width <= 0 or 0 >= sprite.texture.height then
    self:_reset_house_photo_crop(img_target)
    return
  end
  if is_null(self._house_photo_base_material) then
    self._house_photo_base_material = img_target.material
  end
  if is_null(self._house_photo_base_material) then
    return
  end
  if is_null(self._house_photo_crop_material) then
    self._house_photo_crop_material = Material(self._house_photo_base_material)
  end
  local texture_width = sprite.texture.width
  local texture_height = sprite.texture.height
  local crop_left = math.max(0, math.min(HousePhotoCropPixels.Left, texture_width - 1))
  local crop_right = math.max(0, math.min(HousePhotoCropPixels.Right, texture_width - crop_left - 1))
  local crop_bottom = math.max(0, math.min(HousePhotoCropPixels.Bottom, texture_height - 1))
  local crop_top = math.max(0, math.min(HousePhotoCropPixels.Top, texture_height - crop_bottom - 1))
  local scale_x = (texture_width - crop_left - crop_right) / texture_width
  local scale_y = (texture_height - crop_top - crop_bottom) / texture_height
  local offset_x = crop_left / texture_width
  local offset_y = crop_bottom / texture_height
  self._house_photo_crop_material:SetVector("_MainTexScaleOffset", Vector4(scale_x, scale_y, offset_x, offset_y))
  img_target.material = self._house_photo_crop_material
end

function M:_reset_house_photo_crop(img_target)
  if not_null(self._house_photo_base_material) then
    img_target.material = self._house_photo_base_material
  end
end

function M:_refresh_stars()
  UIUtil.set_active(self._trans_star, false)
  npc_house_order_module:clear_and_recycle_entries(self.pools.star_item.active, self.pools.star_item.pool)
  if not self.order then
    return
  end
  local pass_type = npc_house_order_module:get_pass_type(self.order.OrderCfgId)
  if pass_type == 1 then
    UIUtil.set_active(self._trans_star_root, false)
    if npc_house_order_module:check_pass_by_score(self.order.OrderCfgId, self.order.MostRecentScore) then
      UIUtil.set_text_by_id(self._txt_star_num, "Npc_HouseOrder_Order_Pass")
    else
      UIUtil.set_text_by_id(self._txt_star_num, "Npc_HouseOrder_Order_Not_Pass")
    end
  else
    UIUtil.set_active(self._trans_star_root, true)
    UIUtil.set_text(self._txt_star_num, tostring(self.order.MostRecentScore or 0))
    npc_house_order_module:refresh_star_items(self._trans_star_root, self._trans_star, self.order, self.pools.star_item, true)
  end
end

function M:_refresh_rewards()
  UIUtil.set_active(self._trans_reward, false)
  npc_house_order_module:clear_and_recycle_entries(self.pools.reward_item.active, self.pools.reward_item.pool)
  if not self.order then
    return
  end
  reward_list_panel_cls:refresh_list(self, self.order, self.pools, self._trans_reward_root, self._trans_reward, self._slider_reward, self._state_slider)
end

return M
