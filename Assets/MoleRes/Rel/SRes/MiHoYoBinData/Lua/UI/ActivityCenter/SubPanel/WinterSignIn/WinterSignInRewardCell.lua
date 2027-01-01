local M = G.Class("WinterSignInRewardCell", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._day = 0
  self._on_click = nil
  self._obj_bubble_make_up = nil
  self._bubble_anim_helper = nil
  self._bubble_animation = nil
  self._bubble_clip_names = {}
  self._bubble_visible = nil
  self._bubble_anim_token = 0
  self._bubble_exiting = false
  self._is_make_up = false
  self._in_view = true
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn, function()
    if self._on_click ~= nil and self._day > 0 then
      self._on_click(self._day)
    end
  end)
end

function M:set_click_callback(callback)
  self._on_click = callback
end

function M:set_make_up_bubble(obj)
  self._obj_bubble_make_up = obj
  self._bubble_anim_helper = obj:GetComponent(typeof(UIAnimationHelper))
  self._bubble_animation = obj:GetComponent(typeof(Animation))
  self._bubble_clip_names = {}
  if not is_null(self._bubble_anim_helper) then
    local animas = self._bubble_anim_helper.allAnimas
    for i = 0, animas.Count - 1 do
      table.insert(self._bubble_clip_names, animas[i].clipName)
    end
  end
end

function M:on_enable()
  base.on_enable(self)
  self:_reset_bubble_state()
end

function M:on_disable()
  base.on_disable(self)
  self:_reset_bubble_state()
end

function M:_reset_bubble_state()
  self._bubble_anim_token = self._bubble_anim_token + 1
  self._bubble_visible = nil
  self._bubble_exiting = false
end

function M:refresh(slot_data, card_state)
  if slot_data == nil then
    return
  end
  self._day = slot_data.Day
  self._state_claim:SetState(card_state)
  self._is_make_up = card_state == activity_center_module.winter_sign_in_card_state.make_up
  self:_refresh_make_up_bubble()
  UIUtil.set_text(self._txt_day_dynamic, UIUtil.get_text_by_id("WinterBreak_CheckIn5", tostring(slot_data.Day)))
  self:_refresh_reward(slot_data)
  local is_claimable = card_state == activity_center_module.winter_sign_in_card_state.claimable
  self._redpoint:ShowRedPoint(is_claimable and RedPointType.GiftRP or RedPointType.None)
end

function M:on_enter_viewport()
  self._in_view = true
  self:_refresh_make_up_bubble()
end

function M:on_exit_viewport()
  self._in_view = false
  self:_refresh_make_up_bubble()
end

function M:_refresh_make_up_bubble()
  if self._obj_bubble_make_up == nil then
    return
  end
  local visible = self._is_make_up and self._in_view
  if visible == self._bubble_visible then
    UIUtil.set_active(self._obj_bubble_make_up, visible or self._bubble_exiting)
    return
  end
  local was_visible = self._bubble_visible
  self._bubble_visible = visible
  self._bubble_anim_token = self._bubble_anim_token + 1
  if visible then
    self:_play_bubble_enter()
  elseif was_visible then
    self:_play_bubble_exit()
  else
    self._bubble_exiting = false
    UIUtil.set_active(self._obj_bubble_make_up, false)
  end
end

function M:_play_bubble_enter()
  self._bubble_exiting = false
  UIUtil.set_active(self._obj_bubble_make_up, true)
  if is_null(self._bubble_anim_helper) then
    return
  end
  self._bubble_anim_helper:PlayEnter(nil)
  self:_set_bubble_anim_reverse(false)
end

function M:_play_bubble_exit()
  if is_null(self._bubble_anim_helper) then
    self._bubble_exiting = false
    UIUtil.set_active(self._obj_bubble_make_up, false)
    return
  end
  local token = self._bubble_anim_token
  self._bubble_exiting = true
  UIUtil.set_active(self._obj_bubble_make_up, true)
  self._bubble_anim_helper:PlayExit(function()
    if token ~= self._bubble_anim_token then
      return
    end
    self._bubble_exiting = false
    UIUtil.set_active(self._obj_bubble_make_up, false)
  end)
  self:_set_bubble_anim_reverse(true)
end

function M:_set_bubble_anim_reverse(reverse)
  local anim = self._bubble_animation
  if is_null(anim) then
    return
  end
  for _, clip_name in ipairs(self._bubble_clip_names) do
    local state = anim:get_Item(clip_name)
    if state ~= nil then
      state.speed = reverse and -1 or 1
      if reverse and anim:IsPlaying(clip_name) then
        state.normalizedTime = 1
      end
    end
  end
end

function M:_refresh_reward(slot_data)
  local rewards = slot_data.Rewards
  if rewards == nil or rewards.Count <= 0 then
    return
  end
  local reward = rewards[0]
  local item_cfg = item_module:get_cfg_by_id(reward.ConfigId)
  if item_cfg ~= nil and string.is_valid(item_cfg.icon) then
    UIUtil.set_image(self._img_icon_dynamic, item_cfg.icon, self:get_load_proxy())
  end
  UIUtil.set_text(self._txt_num_dynamic, "x" .. tostring(reward.Count))
  self._state_quality:SetState(item_cfg ~= nil and item_cfg.rank or 0)
end

return M
