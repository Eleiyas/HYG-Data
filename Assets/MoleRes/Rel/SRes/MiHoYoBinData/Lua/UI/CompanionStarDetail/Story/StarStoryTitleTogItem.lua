local M = G.Class("StarStoryTitleTogItem", G.UIPanel)
local base = G.UIPanel
local state = {locked = 0, unlocked = 1}

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  self.npc_id = nil
  self.story = nil
  self._tog.isOnValue = false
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

function M:_add_btn_listener()
  self:bind_callback(self._tog, function(is_on)
    if is_on then
      self.holder:on_title_tog_press(self.index)
    end
  end)
end

function M:refresh(story, is_select, index, unlocked, npc_id)
  self.npc_id = npc_id
  self.index = index
  self.story = story
  self._unlocked = unlocked
  self:set_select(is_select)
  if unlocked then
    UIUtil.set_text(self._txt_name_1, story.title_cfg.storytitle)
    UIUtil.set_text(self._txt_name_2, story.title_cfg.storytitle)
    self._state:SetState(state.unlocked)
  else
    UIUtil.set_text(self._txt_name_1, "???")
    UIUtil.set_text(self._txt_name_2, "???")
    self._state:SetState(state.locked)
  end
  self:refresh_red_dot()
end

function M:set_select(is_select)
  local group = self._tog.group
  local origin_allow_switch_off = group and group.allowSwitchOff
  if group and not origin_allow_switch_off then
    group.allowSwitchOff = true
  end
  self._tog.isOnValue = is_select
  if group and not origin_allow_switch_off then
    group.allowSwitchOff = false
  end
end

function M:refresh_red_dot()
  if self.story == nil or self.npc_id == nil or self.npc_id == 0 then
    self._red_point:ShowRedPoint(RedPointType.None)
    return
  end
  local is_got_reward = CsNpcGrowthModuleUtil.IsStoryRewardGot(self.npc_id, self.story.story_order)
  if self._unlocked and not is_got_reward then
    self._red_point:ShowRedPoint(RedPointType.StrongRP)
  else
    self._red_point:ShowRedPoint(RedPointType.None)
  end
end

return M
