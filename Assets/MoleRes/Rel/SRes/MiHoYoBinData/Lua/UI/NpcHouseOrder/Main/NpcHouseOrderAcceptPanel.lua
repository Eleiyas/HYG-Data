local M = G.Class("NpcHouseOrderAcceptPanel", G.UIPanel)
local base = G.UIPanel
local NpcHouseOrderUtil = require("UI/NpcHouseOrder/Util/NpcHouseOrderUtil")
local mission_reward_cls = "UI/NpcHouseOrder/Common/NpcHouseOrderMissionRewardItem"
local score_reward_cls = "UI/NpcHouseOrder/Common/NpcHouseOrderRewardScoreItem"

function M:init()
  base.init(self)
  self.score_rewards = {}
  self.mission_rewards = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  local score_reward = self:add_panel(score_reward_cls, self._award_score_entry)
  table.insert(self.score_rewards, score_reward)
  local mission_reward = self:add_panel(mission_reward_cls, self._award_mission_entry)
  table.insert(self.mission_rewards, mission_reward)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close_bg, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_accept, pack(self, M._on_btn_accept_click))
end

function M:_on_btn_close_click()
  self:set_active(false)
end

function M:_on_btn_accept_click()
  if world_editor_module:try_block_npc_house_decor_with_tip() then
    return
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id("Npc_HouseOrder_Accept_Comfirm_Content", self.npc_name), UIUtil.get_text_by_id("Npc_HouseOrder_Accept_Comfirm_Yes"), UIUtil.get_text_by_id("Npc_HouseOrder_Accept_Comfirm_No"), nil)
  popup:set_callbacks(function()
    CsMiTaiModuleUtil.PlaceMitaiDecorationOrder(self.order.OrderCfgId, function(result)
      if result and result.Retcode == 0 then
        npc_house_order_module:build_npc_order_data(self.order)
        if GameSceneUtility.IsCurrentSceneNpcHome(npc_house_order_module.house_order_data.npc_id) then
          if npc_house_order_module:check_npc_house_order() then
            npc_house_order_module:play_accept_performance()
          end
        else
          CsGameplayUtilitiesSceneUtil.JumpToNpcHouseByPlayerRequest(npc_house_order_module.house_order_data.npc_id)
        end
      end
    end)
    self:set_active(false)
  end)
  popup:show()
end

function M:refresh(order)
  self.order = order
  self.quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(self.order.OrderCfgId)
  if not self.quest_cfg then
    return
  end
  UIUtil.set_text(self._txt_npc_bubble, self.quest_cfg.basedes)
  self.npc_name = ""
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), self.quest_cfg.npcid)
  if npc_cfg then
    UIUtil.set_image(self._img_npc, npc_cfg.iconnamesmall, self:get_load_proxy())
    UIUtil.set_text(self._txt_npc_name, npc_cfg.name)
    self.npc_name = npc_cfg.name
  end
  NpcHouseOrderUtil.refresh_award_list(self)
end

function M:_refresh_score_reward()
  for i, panel in ipairs(self.score_rewards) do
    panel:set_active(false)
  end
  local reward_list = npc_house_order_module:get_reward_list(self.order.OrderCfgId)
  for i, reward in ipairs(reward_list) do
    if i > #self.score_rewards then
      local obj = UIUtil.load_prefab_set_parent(self._award_score_entry, self._award_score_trans)
      local item = self:add_panel(score_reward_cls, obj)
      table.insert(self.score_rewards, item)
    end
    local item = self.score_rewards[i]
    item:set_active(true)
    item:refresh(reward)
  end
end

function M:_refresh_mission_reward()
  for i, panel in ipairs(self.mission_rewards) do
    panel:set_active(false)
  end
  local reward_list = npc_house_order_module:get_reward_list(self.order.OrderCfgId)
  for i, reward in ipairs(reward_list) do
    if i > #self.mission_rewards then
      local obj = UIUtil.load_prefab_set_parent(self._award_mission_entry, self._award_mission_trans)
      local item = self:add_panel(mission_reward_cls, obj)
      table.insert(self.mission_rewards, item)
    end
    local item = self.mission_rewards[i]
    item:set_active(true)
    item:refresh(reward)
  end
end

return M
