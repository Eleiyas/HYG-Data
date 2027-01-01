local M = G.Class("ActivityExternalLinkItem", G.UIPanel)
local base = G.UIPanel
local claim_state = {unclaimed = 0, claimed = 1}

function M:init()
  base.init(self)
  self._link_id = 0
  self._url = nil
  self._on_click = nil
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_item, pack(self, M._on_btn_item_click))
end

function M:_on_btn_item_click()
  activity_center_module:open_url(self._url, 2)
  if self._on_click ~= nil and self._link_id > 0 then
    self._on_click(self._link_id)
  end
end

function M:set_click_callback(callback)
  self._on_click = callback
end

function M:refresh(cfg, state, reward_item_id, reward_count)
  if cfg == nil then
    return
  end
  self._link_id = cfg.id
  self._url = cfg.url
  local is_claimed = state == activity_center_module.external_link_slot_state.Claimed
  self._state_group_claim:SetState(is_claimed and claim_state.claimed or claim_state.unclaimed)
  if string.is_valid(cfg.socialmediaiconpath) then
    UIUtil.set_image(self._img_icon, cfg.socialmediaiconpath, self:get_load_proxy())
  end
  UIUtil.set_text(self._txt_title, cfg.socialmedianame or "")
  self:_refresh_reward(reward_item_id, reward_count)
end

function M:_refresh_reward(reward_item_id, reward_count)
  if reward_item_id == nil or reward_item_id <= 0 then
    return
  end
  local item_cfg = item_module:get_cfg_by_id(reward_item_id)
  if item_cfg ~= nil and string.is_valid(item_cfg.icon) then
    UIUtil.set_image(self._img_coin, item_cfg.icon, self:get_load_proxy())
  end
  UIUtil.set_text(self._txt_coin_num, "x" .. tostring(reward_count))
end

return M
