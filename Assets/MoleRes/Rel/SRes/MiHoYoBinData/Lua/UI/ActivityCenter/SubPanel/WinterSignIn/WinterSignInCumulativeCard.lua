local M = G.Class("WinterSignInCumulativeCard", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._days = 0
  self._reward_id = 0
  self._reward_count = 0
  self._on_claim = nil
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_claim, function()
    if self._on_claim ~= nil and self._days > 0 then
      self._on_claim(self._days)
    end
  end)
  self:bind_callback(self._btn_info, function()
    if self._reward_id > 0 then
      item_module:open_item_or_gift_info_dialog(self._reward_id, self._reward_count)
    end
  end)
end

function M:set_claim_callback(callback)
  self._on_claim = callback
end

function M:refresh(cumulative_slot, signed_days)
  if cumulative_slot == nil then
    return
  end
  local cumulative_state = activity_center_module.calendar_signin_cumulative_state
  local state = cumulative_slot.State
  self._days = cumulative_slot.Days
  self._state_claim:SetState(state)
  self:_refresh_reward(cumulative_slot)
  if state == cumulative_state.Locked then
    local remain = math.max(0, self._days - signed_days)
    local highlighted = string.format("<style=TextHighlight_Light>%d</style>", remain)
    UIUtil.set_text(self._txt_tips_dynamic, UIUtil.get_text_by_id("WinterBreak_CheckIn6", highlighted))
  end
  self._redpoint:ShowRedPoint(state == cumulative_state.Unlocked and RedPointType.GiftRP or RedPointType.None)
end

function M:_refresh_reward(cumulative_slot)
  local rewards = cumulative_slot.Rewards
  if rewards == nil or rewards.Count <= 0 then
    self._reward_id = 0
    self._reward_count = 0
    return
  end
  local reward = rewards[0]
  self._reward_id = reward.ConfigId
  self._reward_count = reward.Count
  local item_cfg = item_module:get_cfg_by_id(reward.ConfigId)
  if item_cfg ~= nil and string.is_valid(item_cfg.tooltableicon) then
    UIUtil.set_image(self._img_icon_dynamic, item_cfg.tooltableicon, self:get_load_proxy())
  end
  local rank = math.min(item_cfg ~= nil and item_cfg.rank or 0, item_module.item_quality.gold)
  UIUtil.set_image_color(self._img_quality, ColorUtil.get_item_quality_color(rank))
  UIUtil.set_text(self._txt_name_dynamic, item_module:get_item_name_by_id(reward.ConfigId))
end

return M
