local M = G.Class("InsectFightMainPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow
local insect_item_cls = "UI/InsectFight/InsectItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/InsectFight/InsectFightMainPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self._is_try_fight = false
  self.bag_panel_cls_name = "UI/PacketView/InsectFightBagPanel"
  self.bag_show_type = back_bag_module.bag_show_type.insect_fight
  self._oppo_insect_data = nil
  self._select_insect_data = nil
  self._select_insect_cfg = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._oppo_insect = self:add_panel(insect_item_cls, self._trans_isaki_choose)
  self._my_insect = self:add_panel(insect_item_cls, self._trans_my_choose)
end

function M:check_3c_validate()
  local extra_data = self:get_extra_data()
  if not extra_data then
    Logger.LogError("背包数据不能为nil")
  end
  if not extra_data.interaction_id then
    Logger.LogError("背包interaction_id不能为nil")
  end
  return GameplayUtilities_Avatar.UIDefaultValidatePlayerStates()
end

function M:on_enable()
  self._is_close = false
  self._is_try_fight = false
  self._oppo_insect_data = nil
  self._select_insect_data = nil
  self._select_insect_cfg = nil
  local extra_data = self:get_extra_data()
  local data = CsNPCPersonaGameModuleUtil.GetInsectFightData(extra_data.interaction_id)
  if data then
    local cfg = item_module:get_cfg_by_id(data.InsectId)
    if cfg then
      self._oppo_insect_data = {
        interaction_id = extra_data.interaction_id,
        server_data = data,
        cfg = cfg
      }
      CsPacketModuleUtil.SetInsectFightTag(data.InsectTagId)
    end
    Logger.Log(string.format("[InsectFightMainPage] Npc InsectId:%d, InsectTagId:%d, InsectScale:%.2f", data.InsectId, data.InsectTagId, data.InsectScale))
  end
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_select, pack(self, M._on_btn_select_click))
  self:bind_callback(self._btn_unselect, pack(self, M._on_btn_select_click))
  self:bind_callback(self._btn_replace, pack(self, M._on_btn_select_click))
  self:bind_callback(self._btn_fight, pack(self, M._on_btn_fight_click))
end

function M:_on_btn_close_click()
  if self._is_close or self._is_try_fight then
    return
  end
  self._is_close = true
  self:close_self()
  local extra_data = self:get_extra_data()
  if extra_data and extra_data.on_leave_insect_fight then
    extra_data.on_leave_insect_fight()
    extra_data.on_leave_insect_fight = nil
  end
end

function M:_on_btn_fight_click()
  if is_null(self._select_insect_data) or is_null(self._oppo_insect_data) then
    return
  end
  if self._is_close or self._is_try_fight then
    return
  end
  self._is_try_fight = true
  CsNPCPersonaGameModuleUtil.SpecialInteractionRequest(self._oppo_insect_data.interaction_id, {
    [self._select_insect_data.GUID] = 1
  }, function(ret)
    self._is_try_fight = false
    if ret then
      self._is_close = true
      self:close_self()
      local extra_data = self:get_extra_data()
      if extra_data and extra_data.on_insect_fight_begin then
        extra_data.on_insect_fight_begin()
        extra_data.on_insect_fight_begin = nil
      end
    end
  end)
end

function M:_on_btn_select_click()
  if is_null(self._select_item_data) then
    return
  end
  if not_null(self._select_insect_data) and self._select_insect_data.GUID == self._select_item_data.guid then
    self._select_insect_data = nil
    self._select_insect_cfg = nil
    self.common_bag_panel:set_insect_to_fight()
    self.common_bag_panel:set_item_select_state(0)
  else
    self:_update_selected(self._select_item_data.guid)
    self.common_bag_panel:set_insect_to_fight(self._select_item_data.index)
    self.common_bag_panel:set_item_select_state(0)
  end
  local extra_data = self:get_extra_data()
  if extra_data and extra_data.on_player_selected_insect then
    local guid = self._select_insect_data and self._select_insect_data.GUID or 0
    extra_data.on_player_selected_insect(guid)
  end
  self._my_insect:set_data(self._select_insect_cfg, self._select_insect_data)
  if self._select_insect_data then
    self._my_insect:player_add_anim()
  end
  self:_refresh_insect_rate_bubble()
  self:_refresh_battle_btn_state()
end

function M:refresh()
  base.refresh(self)
end

function M:refresh_data()
  base.refresh_data(self)
end

function M:refresh_ui()
  base.refresh_ui(self)
  if self._oppo_insect_data then
    self._oppo_insect:set_data(self._oppo_insect_data.cfg, nil, self._oppo_insect_data.server_data.InsectScale)
  else
    self._oppo_insect:set_data()
  end
  self._my_insect:set_data(self._select_insect_cfg, self._select_insect_data)
  self:_refresh_insect_rate_bubble()
  self:_refresh_battle_btn_state()
end

function M:_auto_select_first_fightable_insect()
  local show_data = self.common_bag_panel._lst_cur_show_data
  if is_null(show_data) then
    return
  end
  for _, item_data in ipairs(show_data) do
    if not is_null(item_data) and not is_null(item_data.server_data) then
      local item = back_bag_module:get_item_by_guid(item_data.server_data.SourceGuid)
      if not is_null(item) and not CsNPCPersonaGameModuleUtil.IsInsectFought(item) then
        self.common_bag_panel:set_item_select_state(item_data.index)
        return
      end
    end
  end
end

function M:refresh_detail_panel(select_item_data)
  self._select_item_data = select_item_data
  if not is_null(select_item_data) then
    self.item_detail_panel:show(select_item_data.server_data)
    self.item_detail_panel:change_state(EUIState.Show)
  else
    self.item_detail_panel:change_state(EUIState.Hide)
  end
  self:refresh_select_btn_state()
end

function M:refresh_select_btn_state()
  if is_null(self._select_item_data) then
    UIUtil.set_active(self._btn_select, false)
    UIUtil.set_active(self._btn_unselect, false)
    UIUtil.set_active(self._btn_replace, false)
    return
  end
  UIUtil.set_active(self._btn_select, self._select_insect_data == nil)
  UIUtil.set_active(self._btn_unselect, self._select_insect_data and self._select_item_data.guid == self._select_insect_data.GUID)
  UIUtil.set_active(self._btn_replace, self._select_insect_data and self._select_item_data.guid ~= self._select_insect_data.GUID)
end

function M:_update_selected(guid)
  local item = back_bag_module:get_item_by_guid(guid)
  if is_null(item) then
    return
  end
  self._select_insect_data = item
  self._select_insect_cfg = item_module:get_cfg_by_id(item.ConFigID)
end

function M:_update_select_insect_by_guid(guid)
  self:_update_selected(guid)
  local extra_data = self:get_extra_data()
  if extra_data and extra_data.on_player_selected_insect then
    extra_data.on_player_selected_insect(guid)
  end
end

function M:_refresh_after_my_insect_change()
  self:_refresh_my_insect()
  self:_refresh_insect_rate_bubble()
  self:_refresh_battle_btn_state()
end

function M:_refresh_my_insect()
  self._my_insect:set_data(self._select_insect_cfg, self._select_insect_data)
  if self._select_insect_data then
    self._my_insect:player_add_anim()
  end
end

function M:_refresh_battle_btn_state()
  local can_fight = not is_null(self._select_insect_data)
  self._btn_fight.interactable = can_fight
  self._state_fight_btn:SetState(can_fight and 1 or 0)
end

function M:_refresh_insect_rate_bubble()
  local win_rates
  if self._select_insect_data and self._oppo_insect_data then
    win_rates = BInsectFightCfg.GetConfigsBySpinteractionId(self._oppo_insect_data.interaction_id)
  end
  UIUtil.set_active(self._trans_bubble, win_rates)
  if win_rates then
    local diff = CsNPCPersonaGameModuleUtil.PredictInsectFightDifference(self._oppo_insect_data.interaction_id, self._select_insect_data.GUID)
    local state = 0
    for i = 0, win_rates.Count - 1 do
      local rate = win_rates[i]
      if diff >= rate.insectgap then
        state = i
      end
    end
    UIUtil.set_text(self._txt_bubble_tip, win_rates[state].ratetext)
    self._state_bubble:SetState(state)
    Logger.Log(string.format("[InsectFightMainPage] Insect diff:%.2f", diff))
  end
end

return M
