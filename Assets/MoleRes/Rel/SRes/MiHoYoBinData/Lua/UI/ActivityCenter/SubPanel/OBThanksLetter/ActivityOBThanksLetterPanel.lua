local M = G.Class("ActivityOBThanksLetterPanel", "UI/ActivityCenter/SubPanel/ActivityBasePanel")
local base = G.ActivityBasePanel
local ACTION_ITEM_CLS = "UI/ActivityCenter/SubPanel/SecretSanta/ActivitySecretSantaActionItem"
local panel_state = {unclaimed = 1, claimed = 2}
local item_claim_state = {unclaimed = 0, claimed = 1}

function M:init()
  base.init(self)
  self._reward_items = {}
  self._action_btn_item = nil
  self._pending_auto_open = false
  self._has_warned_missing_data = false
end

function M:on_create()
  base.on_create(self)
  self._action_btn_item = self:add_panel(ACTION_ITEM_CLS, self._layout_btn_binder:GetItem(0))
end

function M:on_enable()
  base.on_enable(self)
  self._pending_auto_open = true
  self:_try_auto_open_letter()
end

function M:refresh()
  base.refresh(self)
  local data = self:_get_mail_reward_data()
  local is_taken = data ~= nil and data.IsTaken
  self._state_group:SetState(is_taken and panel_state.claimed or panel_state.unclaimed)
  self:_refresh_button()
  self:_refresh_rewards(is_taken)
  self:_try_auto_open_letter()
end

function M:_get_mail_reward_data()
  local data = activity_center_module:get_mail_reward_data(self._activity_id)
  if data == nil and not self._has_warned_missing_data then
    self._has_warned_missing_data = true
    Logger.LogWarning("[ActivityOBThanksLetter] no mail_reward data (component missing or not received yet), activity_id = " .. tostring(self._activity_id))
  end
  return data
end

function M:_refresh_button()
  if self._action_btn_item == nil then
    return
  end
  self._action_btn_item:refresh(UIUtil.get_text_by_id("OBThanksLetterDialog_txt_4"), pack(self, M._on_btn_view_letter_click))
end

function M:_refresh_rewards(is_taken)
  local reward_list = activity_center_module:get_mail_reward_list(self._activity_id) or {}
  local has_reward = 0 < #reward_list
  local claim_state = is_taken and item_claim_state.claimed or item_claim_state.unclaimed
  UIUtil.set_active(self._scroll_reward, has_reward)
  UIUtil.set_active(self._trans_reward_title, has_reward)
  for i, entry in ipairs(reward_list) do
    local item = self._reward_items[i]
    if item == nil then
      local obj = self._layout_items_binder:AddItem(0)
      if not_null(obj) then
        item = self:add_panel(item_module.item_v2_panel_cls_name, obj)
        self._reward_items[i] = item
      end
    end
    if item ~= nil then
      item:set_item_data(entry.item_id, entry.count)
      item:bind_item_info_btn(entry.item_id, nil, true)
      item._state_group_claim:SetState(claim_state)
      item:set_active(true)
    end
  end
  for i = #reward_list + 1, #self._reward_items do
    self._reward_items[i]:set_active(false)
  end
end

function M:_try_auto_open_letter()
  if not self._pending_auto_open or not self:is_in_show_state() then
    return
  end
  local data = activity_center_module:get_mail_reward_data(self._activity_id)
  if data ~= nil and data.IsTaken then
    self._pending_auto_open = false
    return
  end
  if not activity_center_module:can_take_mail_reward(self._activity_id) then
    return
  end
  self._pending_auto_open = false
  activity_center_module:open_ob_thanks_letter_dialog(self._activity_id, false)
end

function M:_on_btn_view_letter_click()
  local data = activity_center_module:get_mail_reward_data(self._activity_id)
  if data == nil then
    return
  end
  if not data.IsTaken then
    if not self._pending_auto_open and activity_center_module:can_take_mail_reward(self._activity_id) then
      activity_center_module:open_ob_thanks_letter_dialog(self._activity_id, false)
    end
    return
  end
  activity_center_module:open_ob_thanks_letter_dialog(self._activity_id, true)
end

return M
