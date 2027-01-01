local M = G.Class("GameplayInteractItem", G.PlayerControlInputElementBase)
local base = G.PlayerControlInputElementBase

function M:init()
  base.init(self)
  self._data = nil
  self._click_bound = false
  self._loop_num_arg = nil
end

function M:on_create()
  base.on_create(self)
  self._animator = UIUtil.find_cmpt(self.trans, nil, typeof(Animator))
  self:_ensure_click_bound()
end

function M:on_enable()
  base.on_enable(self)
  if is_null(self.game_obj) then
    return
  end
  if self.ctrl_mode_item_type == nil then
    UIUtil.set_active(self.game_obj, false)
    return
  end
  self:inner_refresh()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaGameplayInteractLoop, function(ctx)
    if ctx == nil then
      return
    end
    self:_on_gameplay_interact_loop(ctx.numArg, ctx.enable)
  end)
end

function M:inner_refresh()
  self:_ensure_click_bound()
  local data = player_controller_module:get_gameplay_interact_data_by_item(self.ctrl_mode_item_type)
  self._data = data
  local has_data = data ~= nil
  local next_num = has_data and data.numArg or nil
  if self._loop_num_arg ~= next_num then
    self:_reset_loop_anim()
    self._loop_num_arg = next_num
  end
  local icon = has_data and player_controller_module:get_gameplay_interact_icon(data.gameplay_interact_cfg_id, data.action_type) or ""
  if not is_null(self.game_obj) and self.game_obj.activeSelf ~= has_data then
    if not has_data then
      self:_reset_press_visual()
    end
    UIUtil.set_active(self.game_obj, has_data)
    if has_data then
      self:_reset_press_visual()
    end
  end
  if not_null(self._tutorial_ui_key) then
    local is_seat_standup = has_data and data.tag and data.tag.TagId == 391775534
    if is_seat_standup then
      self._tutorial_ui_key:ActiveDynamicTutorialKey(TutorialUIKey.TouchControl_SeatStandUp)
    else
      self._tutorial_ui_key:DeactiveDynamicTutorialKey()
    end
  end
  if not has_data then
    return
  end
  if self.set_icon then
    self:set_icon(icon)
  end
  if self._txt_name then
    UIUtil.set_text(self._txt_name, data.name or "")
  end
  local slot_index = player_controller_module:get_gameplay_interact_slot_index(self.ctrl_mode_item_type)
  if self._txt_index and slot_index then
    UIUtil.set_text(self._txt_index, tostring(slot_index))
  end
  if InputManagerIns:is_touch() then
    return
  end
  local short_cut_cfg = player_controller_module:get_gameplay_interact_shortcut_cfg(data.gameplay_interact_cfg_id)
  if short_cut_cfg and not_null(self._short_cut_info) then
    self._short_cut_info:Setup(short_cut_cfg)
  end
end

function M:_ensure_click_bound()
  if self._click_bound then
    return
  end
  local btn = UIUtil.find_button_ex(self.trans)
  if is_null(btn) then
    local target = self._bg or self.game_obj
    if not_null(target) then
      btn = target:AddComponent(typeof(ButtonEx))
    end
  end
  if not_null(btn) then
    self:bind_callback(btn, pack(self, M._on_press))
  end
  self._click_bound = true
end

function M:_reset_press_visual()
  if is_null(self.game_obj) or not self.game_obj.activeInHierarchy then
    return
  end
  if self._ui_state then
    self._ui_state:SetState(0)
    self._ui_state:ResetState()
  end
  if not_null(self._animator) then
    self._animator:ResetTrigger("click_once")
    self._animator:ResetTrigger("click_start")
    self._animator:Play("normal", 0, 0)
    self._animator:Update(0)
  end
  self.trans.localScale = Vector3.one
  if self._icon then
    self._icon.transform.localScale = Vector3.one
  end
end

function M:_on_press()
  self:_reset_press_visual()
  player_controller_module:press_gameplay_interact_by_item(self.ctrl_mode_item_type)
end

function M:on_pool_recycle()
  self:_reset_loop_anim()
  self._loop_num_arg = nil
  self._data = nil
end

function M:_on_gameplay_interact_loop(num_arg, enable)
  local data = self._data
  if data == nil or data.numArg ~= num_arg then
    return
  end
  if enable then
    self:_play_loop_anim()
  else
    self:_reset_loop_anim()
  end
end

function M:_play_loop_anim()
  local go = self._loop_go
  if is_null(go) then
    return
  end
  UIUtil.set_active(go, true)
  local anim = self._loop_anim
  if is_null(anim) then
    return
  end
  local clip = anim.clip
  if not_null(clip) then
    anim:Play(clip.name)
  else
    anim:Play()
  end
end

function M:_reset_loop_anim()
  local go = self._loop_go
  if is_null(go) then
    return
  end
  local anim = self._loop_anim
  if not_null(anim) and go.activeInHierarchy then
    anim:Stop()
    local clip = anim.clip
    if not_null(clip) then
      local state = anim:get_Item(clip.name)
      if not_null(state) then
        state.time = 0
        state.enabled = true
        anim:Sample()
        state.enabled = false
      end
    end
  end
  if go.activeSelf then
    UIUtil.set_active(go, false)
  end
end

return M
