local M = G.Class("MiYouZhuOrderPage", G.UIWindow)
local base = G.UIWindow
local reward_list_panel_cls = require("UI/MiYouZhu/MiYouZhuRewardItemListPanel")

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/NpcHouseOrder/MiYouZhuOrderPage"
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
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  local extra_data = self:get_extra_data()
  self.order = extra_data.order
  self:refresh(true)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaNpcHouseOrderScreenshotCleared, pack(self, M._on_house_screenshot_cleared))
end

function M:_on_house_screenshot_cleared()
  if self.is_active then
    self:refresh(false)
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_design, pack(self, M._on_btn_design_click))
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
  world_editor_module:enter_world_editor()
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

function M:refresh(init_show)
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
    UIUtil.set_text(self._txt_title, self.quest_cfg.name)
  end
  self._state_change:SetState(1)
  self._state_finish:SetState(1)
  npc_house_order_module:refresh_reward_slider(self._slider_reward, self._state_slider, self.order)
  self:_set_house_photo(self._img_photo, self.order.HistoryMaxScore > 0)
  self:_refresh_stars()
  self:_refresh_rewards()
end

function M:_set_house_photo(img_target, use_finished_photo)
  if not img_target then
    return
  end
  local default_pic_cfg = ExcelDataUtil.get_value(typeof(BNpcDefaultPic), self.quest_cfg.npcid)
  if use_finished_photo then
    local sprite = npc_house_order_module:get_order_house_icon(self.order.OrderCfgId)
    if sprite then
      UIUtil.set_image(img_target, sprite)
    elseif not_null(default_pic_cfg) then
      UIUtil.set_image(img_target, default_pic_cfg.defaultpicpath, self:get_load_proxy())
    end
  elseif not_null(default_pic_cfg) then
    UIUtil.set_image(img_target, default_pic_cfg.defaultpicpath, self:get_load_proxy())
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
