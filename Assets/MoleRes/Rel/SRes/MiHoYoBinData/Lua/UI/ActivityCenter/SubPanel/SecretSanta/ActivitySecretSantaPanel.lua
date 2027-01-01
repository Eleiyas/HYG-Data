local M = G.Class("ActivitySecretSantaPanel", "UI/ActivityCenter/SubPanel/ActivityBasePanel")
local base = G.ActivityBasePanel
local action_item_cls = "UI/ActivityCenter/SubPanel/SecretSanta/ActivitySecretSantaActionItem"
local reward_panel_cls = "UI/ActivityCenter/Common/CommonActivityReward"

function M:init()
  base.init(self)
  self._reward_panel = nil
end

function M:on_create()
  base.on_create(self)
  self._action_btn = self._layout_btn_binder:GetItem(0)
  self._action_btn_item = self:add_panel(action_item_cls, self._action_btn)
  if not_null(self._commonactivity_reward) then
    self._reward_panel = self:add_panel(reward_panel_cls, self._commonactivity_reward)
  end
  self:bind_callback(self._btn_hotselling, pack(self, M._on_btn_hotselling_click))
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnSecretSantaUpdate, pack(self, self.refresh))
  self:add_evt_listener(EventID.LuaTrackingChange, pack(self, self._refresh_action))
  self:add_evt_listener(EventID.onDailyRefresh, pack(self, self.refresh))
end

function M:refresh()
  base.refresh(self)
  self:_refresh_rewards()
  self:_refresh_action()
  self:_refresh_red_point()
end

function M:update(delta_time)
  base.update(self, delta_time)
end

function M:_refresh_action()
  if self._action_btn_item == nil then
    return
  end
  local action = star_etiquette_module:get_activity_center_tracking_action()
  self._tracking_action = action
  self._state_group:SetState(action.state)
  local text = action.text
  if not string.is_valid(text) and action.text_id ~= nil then
    text = UIUtil.get_text_by_id(action.text_id)
  end
  if string.is_valid(text) then
    self._action_btn_item:refresh(text, pack(self, M._on_action_click))
    UIUtil.set_text(self._text_lock, text)
  end
end

function M:_on_action_click()
  star_etiquette_module:execute_activity_center_tracking_action(self._tracking_action)
end

function M:_on_btn_hotselling_click()
  if not level_module:is_in_self_main_island_or_indoor() then
    UIUtil.show_tips(UIUtil.get_text_by_id("LuomiStore_Activity_Button_Tips"))
    return
  end
  tvshop_module:open_main_page({
    tab_type = tvshop_module.TabsType.TvShopTabsLuomi,
    enter_by_ad = false,
    activity_id = self._activity_id
  })
end

function M:_refresh_red_point()
  if is_null(self._red_point) then
    return
  end
  if not (self._tracking_action and self._tracking_action.target) or self._tracking_action.target.kind ~= activity_center_module.tracking_kind.feature then
    self._red_point:ShowRedPoint(RedPointType.None)
    return
  end
  local red_point_type = star_etiquette_module:get_activity_center_reward_red_point_type()
  self._red_point:ShowRedPoint(red_point_type)
end

function M:_refresh_rewards()
  if self._reward_panel == nil then
    return
  end
  local reward_list = activity_center_module:get_activity_reward_list(self._activity_id)
  local is_show_reward_plus = activity_center_module:is_activity_reward_list_plus_enabled(self._activity_id)
  self._reward_panel:refresh(reward_list, is_show_reward_plus, self._activity_id)
end

return M
