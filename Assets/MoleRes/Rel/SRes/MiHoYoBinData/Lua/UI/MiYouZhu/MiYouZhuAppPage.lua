local M = G.Class("MiYouZhuAppPage", G.UIWindow)
local base = G.UIWindow
local reward_detail_panel_cls = "UI/MiYouZhu/MiYouZhuRewardDetailPanel"
local furniture_detail_panel_cls = "UI/MiYouZhu/MiYouZhuFurnitureDetailPanel"
local reward_list_panel_cls = require("UI/MiYouZhu/MiYouZhuRewardItemListPanel")
local order_type_tab_item_cls = "UI/MiYouZhu/MiYouZhuOrderTypeTabItem"
local order_unlock_refresh_interval = 1

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/NpcHouseOrder/MiYouZhuAppPage"
  self.config.type = EUIType.Page
  self.pools = {
    reward_item = {
      pool = {},
      active = {}
    },
    history_star_item = {
      pool = {},
      active = {}
    },
    recent_star_item = {
      pool = {},
      active = {}
    },
    npc_tab_item = {
      pool = {},
      active = {}
    }
  }
  self.active_order_map = {}
  self._order_map = {}
  self.current_order = nil
  self._npc_tab_items = {}
  self._current_npc_item = nil
  self.current_npc_id = nil
  self.current_order_type = npc_house_order_module.order_type.Easy
  self._order_type_tabs = {}
  self._order_unlock_timestamp = nil
  self._order_unlock_refresh_timer = 0
  self._order_unlock_last_text = nil
end

function M:_on_order_selected(order_data)
  if not order_data then
    return
  end
  self.current_order = order_data
  self:_update_detail_panel()
  self:_close_reward_detail_panel()
  self:_close_furniture_detail_panel()
end

function M:_close_reward_detail_panel()
  if self.reward_detail_panel and self.reward_detail_panel.is_active then
    self.reward_detail_panel:set_active(false)
  end
end

function M:_close_furniture_detail_panel()
  if self.furniture_detail_panel and self.furniture_detail_panel.is_active then
    self.furniture_detail_panel:set_active(false)
    if self._state_btn_furn then
      self._state_btn_furn:SetState(0)
    end
  end
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self:_add_ui_listener()
  self:_init_order_type_tabs()
  self.reward_detail_panel = self:add_panel(reward_detail_panel_cls, self._trans_reward_detail_panel)
  self.reward_detail_panel:set_active(false)
  self._order_list_panel = self:add_panel("UI/MiYouZhu/MiYouZhuOrderTotalList", self._trans_order_list_panel)
  self._favor_tag = self:add_panel("UI/MiYouZhu/MiYouZhuOrderFavorTag", self._trans_favor)
  self._favor_reward = self:add_panel(item_module.item_v2_panel_cls_name, self._trans_reward_item)
  self.furniture_detail_panel = self:add_panel(furniture_detail_panel_cls, self._trans_furniture_detail_panel)
  self.furniture_detail_panel:set_active(false)
  if self._state_btn_furn then
    self._state_btn_furn:SetState(0)
  end
end

function M:on_enable()
  base.on_enable(self)
  self:refresh()
  self:init_track_state()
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

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnSyncNpcHouseOrderNotify, pack(self, M._on_order_data_updated))
  self:add_evt_listener(EventID.LuaOnNpcHouseOrderUpdateNotify, pack(self, M._on_order_data_updated))
  self:add_evt_listener(EventID.LuaNpcHouseOrderScreenshotCleared, pack(self, M._on_order_data_updated))
  self:add_evt_listener(EventID.LuaTrackingChange, pack(self, M._on_tracking_changed))
end

function M:_on_order_data_updated()
  if self.is_active then
    self:refresh()
  end
end

function M:_on_tracking_changed()
  if self.is_active then
    self:_refresh_order_type_tabs()
    self:init_track_state()
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_close_clicked))
  self:bind_callback(self._btn_reward, pack(self, M._on_reward_clicked))
  self:bind_callback(self._btn_furniture_req, pack(self, M._on_furniture_req_clicked))
  self:bind_callback(self._btn_next_step, pack(self, M._on_next_step_clicked))
  self:bind_callback(self._btn_order, pack(self, M._on_next_step_clicked))
  self:bind_callback(self._btn_track, function(is_on)
    tracking_module:set_tracking_by_track_type(tracking_module.track_type.feature, tracking_module.data_source_type.miyouzhu, self.current_order.OrderCfgId, is_on, true)
    self:_refresh_order_type_tabs()
    if is_on then
      UIUtil.show_tips_by_text_id("MiYouZhuOrder_SetGoal")
    else
      UIUtil.show_tips_by_text_id("MiYouZhuOrder_CancelGoal")
    end
  end)
  self:bind_callback(self._btn_tip, pack(self, M._on_tip_clicked))
  self:bind_callback(self._btn_start, pack(self, M._on_start_clicked))
  self:bind_callback(self._btn_go_home, pack(self, M._on_go_home_clicked))
end

function M:init_track_state()
  if self.current_order == nil then
    return
  end
  local is_tracking = CsTrackingModuleUtil.IsTrackingByTrackType(2, 6, self.current_order.OrderCfgId)
  self._btn_track.isOnValue = is_tracking
end

function M:_on_next_step_clicked()
  if world_editor_module:try_block_npc_house_decor_with_tip() then
    return
  end
  if not self.current_order then
    return
  end
  if not self:_is_valid_go_home() then
    UIUtil.show_tips_by_text_id("MiYouZhuOrder_CanNot_Decor")
    return
  end
  local state = npc_house_order_module:get_order_state(self.current_order)
  if state == 0 then
    self:_on_accept_clicked()
  elseif state == 2 then
    self:_on_redesign_clicked()
  end
end

function M:_on_furniture_req_clicked()
  if not self.current_order then
    return
  end
  if self.furniture_detail_panel.is_active then
    self:_close_furniture_detail_panel()
  else
    self.furniture_detail_panel:set_active(true)
    self.furniture_detail_panel:refresh(self.current_order)
    if self._state_btn_furn then
      self._state_btn_furn:SetState(1)
    end
  end
end

function M:_on_reward_clicked()
  if not self.current_order then
    return
  end
  if self.reward_detail_panel.is_active then
    self:_close_reward_detail_panel()
  else
    self.reward_detail_panel:set_active(true)
    self.reward_detail_panel:refresh(self.current_order)
  end
end

function M:_on_close_clicked()
  self:close_self()
end

function M:close_self()
  self:_close_reward_detail_panel()
  self:_close_furniture_detail_panel()
  base.close_self(self)
end

function M:_on_detail_clicked()
  local data = {
    panel = npc_house_order_module.panel_type.detail,
    order = self.order
  }
  UIManagerInstance:open("UI/NpcHouseOrder/NpcHouseOrderPage", data)
end

function M:_on_accept_clicked()
  if world_editor_module:try_block_npc_house_decor_with_tip() then
    return
  end
  if not self.current_order then
    return
  end
  local quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(self.current_order.OrderCfgId)
  if not quest_cfg then
    return
  end
  local npc_name = ""
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), quest_cfg.npcid)
  if npc_cfg then
    npc_name = npc_cfg.name
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Npc_HouseOrder_Accept_Comfirm_Content", npc_name), UIUtil.get_text_by_id("Npc_HouseOrder_Accept_Comfirm_Yes"), UIUtil.get_text_by_id("Npc_HouseOrder_Accept_Comfirm_No"), UIUtil.get_text_by_id("STATION_EDIT_SAVE_TITLE"))
  popup:set_callbacks(function()
    npc_house_order_module:build_npc_order_data(self.current_order)
    if GameSceneUtility.IsCurrentSceneNpcHome(npc_house_order_module.house_order_data.npc_id) then
      if npc_house_order_module:check_npc_house_order() then
        npc_house_order_module:play_accept_performance()
      end
    else
      CsCoroutineManagerUtil.InvokeAfterFrames(15, function()
        self:try_jump_to_npc_house()
      end)
    end
  end)
  popup:show()
end

function M:_on_redesign_clicked()
  if world_editor_module:try_block_npc_house_decor_with_tip() then
    return
  end
  if not (self.current_order and self.quest_cfg) or self.quest_cfg.iscanredesign ~= 1 then
    return
  end
  local npc_id = self.quest_cfg.npcid
  if GameSceneUtility.IsCurrentSceneNpcHome(npc_id) then
    local order_id = self.current_order.OrderCfgId
    CsMiTaiModuleUtil.PlaceMitaiDecorationOrder(order_id, function(result)
      if result and result.Retcode == 0 then
        CsMiTaiModuleUtil.curOrder = CsMiTaiModuleUtil.FindOrder(order_id)
        UIManagerInstance:close_all_stack_window_without_main_page()
        world_editor_module:enter_world_editor()
      end
    end)
  else
    local popup = UIUtil.get_confirm_popup()
    local npc_name = ""
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_id)
    if npc_cfg then
      npc_name = npc_cfg.name
    end
    local order_id = self.current_order.OrderCfgId
    
    local function yes_callback()
      CsMiTaiModuleUtil.PlaceMitaiDecorationOrder(order_id, function(result)
        if result and result.Retcode == 0 then
          CsMiTaiModuleUtil.curOrder = CsMiTaiModuleUtil.FindOrder(order_id)
          local guid = player_module:get_player_guid()
          CsToolUtil.TemporaryUnequip(guid)
          self:try_jump_to_npc_house(npc_id)
        end
      end)
    end
    
    popup:set_texts(UIUtil.get_text_by_id("Npc_HouseOrder_Jump_To_Npc_House_Content", npc_name), UIUtil.get_text_by_id("Npc_HouseOrder_Jump_To_Npc_House_Yes"), UIUtil.get_text_by_id("Npc_HouseOrder_Jump_To_Npc_House_No"), nil)
    popup:set_callbacks(yes_callback)
    popup:show()
  end
end

function M:_on_tip_clicked()
  tutorial_module:open_tutorial_handbook_page_with_tutorial_id(4, 9, 1)
end

function M:_on_start_clicked()
  if world_editor_module:try_block_npc_house_decor_with_tip() then
    return
  end
  if not self:_is_valid_go_home() then
    UIUtil.show_tips_by_text_id("MiYouZhuOrder_CanNot_Decor")
    return
  end
  UIManagerInstance:close_all_stack_window_without_main_page()
  CsMiTaiModuleUtil.curOrder = self.current_order
  world_editor_module:enter_world_editor()
end

function M:_on_go_home_clicked()
  if not self:_is_valid_go_home() then
    UIUtil.show_tips_by_text_id("MiYouZhuOrder_CanNot_Decor")
    return
  end
  self:try_jump_to_npc_house()
end

function M:try_jump_to_npc_house(npc_id)
  npc_id = npc_id and npc_id or self.quest_cfg.npcid
  UIManagerInstance:close_all_stack_window_without_main_page()
  CsGameplayUtilitiesSceneUtil.JumpToNpcHouseByPlayerRequest(npc_id)
end

function M:_is_valid_go_home()
  local is_star_sea = CsStarExplorePrepareModuleUtil.IsCurrentSceneStarSeaRelated()
  local is_fake_scene = GameplayUtilities_MiTai.IsCurrentSceneFakeScene() or GameplayUtilities_MiTai.IsNpcHomeWaitingForFakeScene(self.quest_cfg.npcid)
  local is_public_scene = not player_module:is_local_player_scene_owner()
  local is_valid_scene = not is_star_sea and not is_fake_scene and not is_public_scene
  local is_npc_busy = CsNPCPersonaGameModuleUtil.IsNpcOnDispatchByNpcId(self.quest_cfg.npcid) or CsNPCPersonaGameModuleUtil.IsNpcOnJellyfishByNpcId(self.quest_cfg.npcid)
  return not is_npc_busy and is_valid_scene
end

function M:_in_order_home(order)
  local quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(order.OrderCfgId)
  return GameSceneUtility.IsCurrentSceneNpcHome(quest_cfg.npcid)
end

function M:load_order_data()
  local all_unfinished_orders, all_finished_orders = npc_house_order_module:get_order_list(true)
  self._order_map = {}
  for _, order in ipairs(all_unfinished_orders) do
    if npc_house_order_module:get_npc_design_quest_cfg(order.OrderCfgId) then
      self._order_map[order.OrderCfgId] = order
    end
  end
  for _, order in ipairs(all_finished_orders) do
    if npc_house_order_module:get_npc_design_quest_cfg(order.OrderCfgId) then
      self._order_map[order.OrderCfgId] = order
    end
  end
  self._orders_by_npc = npc_house_order_module:get_order_list_grouped_by_npc(true)
end

function M:refresh()
  self:load_order_data()
  UIUtil.set_active(self._trans_order, false)
  UIUtil.set_active(self._trans_reward, false)
  self:_refresh_npc_list()
  local extra_data = self:get_extra_data()
  local tracking_order
  if extra_data and extra_data.order_id then
    tracking_order = extra_data.order_id
    local item = self.active_order_map[extra_data.order_id]
    if item then
      CsUIUtil.SetItemInVisibleArea(item.trans, self._scroll_view)
    end
    extra_data.order_id = nil
  end
  if tracking_order then
    self:_select_tracking_order(tracking_order)
  elseif self._npc_id_list and #self._npc_id_list > 0 then
    self:_on_npc_selected(self._npc_id_list[1])
    self._scroll_view.verticalNormalizedPosition = 1.0
  end
end

function M:_select_tracking_order(order_id)
  local order = self._order_map[order_id]
  if not order or not self._orders_by_npc then
    return
  end
  local quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(order_id)
  if quest_cfg then
    self.current_order_type = npc_house_order_module:get_order_type(quest_cfg)
  end
  for npc_id, orders in pairs(self._orders_by_npc) do
    for _, npc_order in ipairs(orders) do
      if npc_order.OrderCfgId == order_id then
        self:_on_npc_selected(npc_id, order_id)
        return
      end
    end
  end
end

function M:_restore_selected_order(npc_id, order_id)
  if not npc_id or not self._orders_by_npc[npc_id] then
    return false
  end
  if order_id and self._order_map[order_id] then
    self:_on_npc_selected(npc_id, order_id)
  else
    self:_on_npc_selected(npc_id)
  end
  return true
end

function M:_select_order(order_id)
  if not order_id then
    return
  end
  local order_data = self._order_map[order_id]
  self:_on_order_selected(order_data)
  self:_mark_selected_order_as_read(order_data)
end

function M:_mark_selected_order_as_read(order_data)
  if not (not is_null(order_data) and npc_house_order_module:is_order_state_unreleased(order_data)) or npc_house_order_module:is_order_read(order_data.OrderCfgId) then
    return
  end
  npc_house_order_module:mark_order_as_read(order_data.OrderCfgId)
  self:_refresh_order_type_tabs()
  if self._current_npc_item then
    self._current_npc_item:refresh_red_point()
  end
end

function M:_update_detail_panel()
  if not self.current_order then
    return
  end
  self.quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(self.current_order.OrderCfgId)
  if not self.quest_cfg then
    return
  end
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), self.quest_cfg.npcid)
  if npc_cfg then
    UIUtil.set_text(self._txt_name, npc_cfg.name)
  end
  local state = npc_house_order_module:get_order_state(self.current_order)
  self._state_detail:SetState(state)
  self:_refresh_order_unlock_state(self.current_order)
  local is_visible = self.current_order.OrderStateCase == MitaiDecorationOrder.OrderStateOneofCase.Visible
  local is_accept = self.current_order.OrderStateCase == MitaiDecorationOrder.OrderStateOneofCase.Accept
  local is_released = self.current_order.OrderStateCase == MitaiDecorationOrder.OrderStateOneofCase.Release
  local is_finished = self.current_order.OrderStateCase == MitaiDecorationOrder.OrderStateOneofCase.Finish
  local recent_score = self.current_order.MostRecentScore or 0
  local history_max_score = self.current_order.HistoryMaxScore or 0
  UIUtil.set_text(self._txt_order_name, self.quest_cfg.name)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._txt_order_name.transform.parent)
  UIUtil.set_text(self._txt_order_desc, self.quest_cfg.basedes or "")
  UIUtil.set_active(self._trans_requirement, is_visible)
  UIUtil.set_active(self._btn_reward, is_accept)
  if is_visible then
    UIUtil.set_text(self._text_required, self.quest_cfg.unlockconditiondesc)
  end
  if self._img_house then
    local sprite = npc_house_order_module:get_order_house_icon(self.current_order.OrderCfgId)
    if sprite then
      UIUtil.set_image(self._img_house, sprite, self:get_load_proxy())
    else
      local default_pic_cfg = ExcelDataUtil.get_value(typeof(BNpcDefaultPic), self.quest_cfg.npcid)
      if not_null(default_pic_cfg) then
        UIUtil.set_image(self._img_house, default_pic_cfg.defaultpicpath, self:get_load_proxy())
      end
    end
  end
  UIUtil.set_active(self._btn_order, is_released)
  if is_accept then
    self:_refresh_furniture_list(self.current_order)
    local is_home = GameSceneUtility.IsCurrentSceneNpcHome(self.quest_cfg.npcid)
    UIUtil.set_active(self._btn_start, is_home)
    UIUtil.set_active(self._btn_go_home, not is_home)
    UIUtil.set_active(self._btn_furniture_req, false)
  else
    reward_list_panel_cls:refresh_list(self, self.current_order, self.pools, self._trans_reward_root, self._trans_reward, self._slider_reward, self._state_slider)
    self._state_finish:SetState(is_finished and 1 or 0)
    self._state_btn_next:SetState(is_finished and 1 or 0)
    if is_visible or is_released then
      UIUtil.set_active(self._btn_next_step, false)
    end
    UIUtil.set_active(self._btn_furniture_req, is_finished)
    UIUtil.set_active(self._btn_start, false)
    UIUtil.set_active(self._btn_go_home, false)
    if is_finished then
      self:init_track_state()
      UIUtil.set_text(self._txt_finish_star, tostring(recent_score))
      UIUtil.set_active(self._trans_recent_star_root, true)
      UIUtil.set_active(self._trans_recent_star, false)
      UIUtil.set_text(self._txt_recent_star_num, tostring(recent_score))
      npc_house_order_module:refresh_star_items(self._trans_recent_star_root, self._trans_recent_star, self.current_order, self.pools.recent_star_item, true)
      npc_house_order_module:refresh_star_items(self._trans_history_star_root, self._trans_history_star, self.current_order, self.pools.history_star_item, false)
      if self._txt_history_star_num then
        UIUtil.set_text(self._txt_history_star_num, tostring(history_max_score))
      end
      if self._txt_order_desc then
        local comment = npc_house_order_module:get_comment_by_score(self.current_order.OrderCfgId, self.current_order.MostRecentScore)
        UIUtil.set_text(self._txt_order_desc, comment)
      end
    else
      local data = npc_house_order_module:get_order_favor_reward_data(self.current_order.OrderCfgId)
      self._favor_reward:set_item_data(data.item_id, data.item_count or 1)
      self._favor_reward:bind_item_info_btn(data.item_id, false)
    end
  end
end

function M:_refresh_order_unlock_state(order)
  self:_reset_order_unlock_countdown()
  if not self._state_order_unlock then
    return
  end
  local quest_cfg = self.quest_cfg
  local order_type = npc_house_order_module:get_order_type(quest_cfg)
  local is_hard = order_type == npc_house_order_module.order_type.Hard
  local is_visible = npc_house_order_module:is_order_state_visible(order)
  if is_hard and is_visible then
    self._state_order_unlock:SetState(1)
    self:_refresh_order_unlock_tip()
  else
    self._state_order_unlock:SetState(0)
  end
end

function M:_refresh_order_unlock_tip()
  if not self._txt_order_unlock then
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

function M:_refresh_npc_list()
  local npc_id_list = self:_get_npc_id_list()
  if not npc_id_list then
    return
  end
  self:_clear_and_recycle_npc_items()
  for _, npc_id in ipairs(npc_id_list) do
    local orders = self._orders_by_npc[npc_id]
    self:_add_npc_item(npc_id, orders)
  end
end

function M:_get_npc_id_list()
  if not self._orders_by_npc then
    return nil
  end
  self._npc_id_list = {}
  for id, _ in pairs(self._orders_by_npc) do
    table.insert(self._npc_id_list, id)
  end
  table.sort(self._npc_id_list, function(a, b)
    local priority_a = self:_get_npc_order_priority(self._orders_by_npc[a])
    local priority_b = self:_get_npc_order_priority(self._orders_by_npc[b])
    if priority_a ~= priority_b then
      return priority_a > priority_b
    end
    return a < b
  end)
  return self._npc_id_list
end

function M:_get_npc_order_priority(orders)
  local has_visible = false
  local has_accepted = false
  local has_unreleased = false
  for _, order in ipairs(orders) do
    if npc_house_order_module:is_order_state_unreleased(order) then
      if not npc_house_order_module:is_order_read(order.OrderCfgId) then
        return 4
      end
      has_unreleased = true
    elseif npc_house_order_module:is_order_state_accepted(order) then
      has_accepted = true
    end
  end
  if has_unreleased then
    return 3
  end
  if has_accepted then
    return 1
  end
  return 0
end

function M:_add_npc_item(npc_id, orders)
  local item = npc_house_order_module:add_entry(self, self.pools.npc_tab_item.pool, self.pools.npc_tab_item.active, self._trans_order, self._trans_order_content_root, "UI/MiYouZhu/MiYouZhuNpcTabItem", function(entry)
    entry.holder = self
    entry:refresh(npc_id, orders)
    entry:set_selected(false)
  end)
  return item
end

function M:_clear_and_recycle_npc_items()
  npc_house_order_module:clear_and_recycle_entries(self.pools.npc_tab_item.active, self.pools.npc_tab_item.pool)
  self._current_npc_item = nil
end

function M:_on_npc_item_refresh(trans, index)
  local instance_id = trans:GetInstanceID()
  local item = self._npc_tab_items[instance_id]
  if not item then
    item = self:add_panel("UI/MiYouZhu/MiYouZhuNpcTabItem", trans)
    item.holder = self
    self._npc_tab_items[instance_id] = item
  end
  local npc_id = self._npc_id_list[index + 1]
  local orders = self._orders_by_npc[npc_id]
  item:refresh(npc_id, orders)
end

function M:_init_order_type_tabs()
  if is_null(self._tab_list_binder) then
    return
  end
  local tab_defs = {
    {
      order_type = npc_house_order_module.order_type.Easy,
      text_id = "MiYouZhuApp_SimpleOrder",
      img_path = "UISprite/Load/NpcHouse/MiYouZhu_SimpleOrder.png"
    },
    {
      order_type = npc_house_order_module.order_type.Hard,
      text_id = "MiYouZhuApp_ComplexOrder",
      img_path = "UISprite/Load/NpcHouse/MiYouZhu_ComplexOrder.png"
    }
  }
  for _, def in ipairs(tab_defs) do
    local obj = self._tab_list_binder:AddItem(0)
    if not_null(obj) then
      local tab_item = self:add_panel(order_type_tab_item_cls, obj, {
        binder = self.binder
      })
      tab_item:setup(def.order_type, def.text_id, def.img_path, pack(self, M._on_order_type_tab_selected))
      table.insert(self._order_type_tabs, tab_item)
      tab_item:set_active(true)
    end
  end
end

function M:_refresh_order_type_tabs()
  for _, tab_item in ipairs(self._order_type_tabs) do
    local order_type = tab_item:get_order_type()
    local order = self:_get_current_npc_order_by_type(order_type)
    tab_item:refresh(order, order_type == self.current_order_type)
  end
end

function M:_on_npc_selected(npc_id, order_id)
  if not npc_id then
    return
  end
  local new_item = self:_find_npc_item(npc_id)
  if self._current_npc_item and self._current_npc_item ~= new_item then
    self._current_npc_item:set_selected(false)
  end
  self._current_npc_item = new_item
  if new_item then
    new_item:set_selected(true)
  end
  self.current_npc_id = npc_id
  if order_id then
    local quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(order_id)
    if quest_cfg then
      self.current_order_type = npc_house_order_module:get_order_type(quest_cfg)
    end
  end
  self:_ensure_current_order_type()
  if order_id and self._order_map[order_id] then
    self:_select_order(order_id)
  else
    self:_select_first_order_of_current()
  end
  self:_refresh_order_type_tabs()
end

function M:_find_npc_item(npc_id)
  for _, item in ipairs(self.pools.npc_tab_item.active) do
    if item._npc_id == npc_id then
      return item
    end
  end
  return nil
end

function M:_on_order_type_tab_selected(order_type)
  self.current_order_type = order_type
  self:_select_first_order_of_current()
  self:_refresh_order_type_tabs()
  if self._current_npc_item then
    self._current_npc_item:refresh_red_point()
  end
end

function M:_get_current_npc_order_by_type(order_type)
  if not self.current_npc_id or not self._orders_by_npc then
    return nil
  end
  local npc_orders = self._orders_by_npc[self.current_npc_id]
  for _, order in ipairs(npc_orders or {}) do
    local cfg = npc_house_order_module:get_npc_design_quest_cfg(order.OrderCfgId)
    if cfg and npc_house_order_module:get_order_type(cfg) == order_type then
      return order
    end
  end
  return nil
end

function M:_ensure_current_order_type()
  if self:_get_current_npc_order_by_type(self.current_order_type) then
    return
  end
  local default_types = {
    npc_house_order_module.order_type.Easy,
    npc_house_order_module.order_type.Hard
  }
  for _, order_type in ipairs(default_types) do
    if self:_get_current_npc_order_by_type(order_type) then
      self.current_order_type = order_type
      return
    end
  end
end

function M:_get_filtered_orders()
  if not self.current_npc_id or not self._orders_by_npc then
    return nil
  end
  local npc_orders = self._orders_by_npc[self.current_npc_id]
  if not npc_orders then
    return nil
  end
  local filtered = {}
  for _, order in ipairs(npc_orders) do
    local cfg = npc_house_order_module:get_npc_design_quest_cfg(order.OrderCfgId)
    if cfg and npc_house_order_module:get_order_type(cfg) == self.current_order_type then
      table.insert(filtered, order)
    end
  end
  return filtered
end

function M:_select_first_order_of_current()
  self:_close_reward_detail_panel()
  self:_close_furniture_detail_panel()
  local orders = self:_get_filtered_orders()
  if orders and 0 < #orders then
    self:_select_order(orders[1].OrderCfgId)
  end
end

function M:_refresh_furniture_list(order_data)
  self:init_track_state()
  self._order_list_panel:refresh(order_data, 2)
  self._favor_tag:refresh(order_data)
end

return M
