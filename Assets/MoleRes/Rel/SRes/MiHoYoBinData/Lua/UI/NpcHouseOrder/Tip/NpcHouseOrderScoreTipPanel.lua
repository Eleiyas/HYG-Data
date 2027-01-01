local M = G.Class("NpcHouseOrderScoreTipPanel", G.UIWindow)
local base = G.UIPanel
local score_tip_item_cls = "UI/NpcHouseOrder/Tip/NpcHouseOrderScoreTipItem"
local LightUpScoreSoundMap = {
  [1] = WType.event.Play_ui_fb_score_scoreProgressBar_star_01,
  [2] = WType.event.Play_ui_fb_score_scoreProgressBar_star_02,
  [3] = WType.event.Play_ui_fb_score_scoreProgressBar_star_03,
  [4] = WType.event.Play_ui_fb_score_scoreProgressBar_star_04,
  [5] = WType.event.Play_ui_fb_score_scoreProgressBar_star_05
}
local lerp_ratio = 0.2
local lerp_threshold = 5

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self._score_tip_item_panel = {}
end

function M:on_enable()
  base.on_enable(self)
  self._cur_score = 0
  self._display_score = 0
  self._next_score_index = 1
end

function M:on_disable()
  base.on_disable(self)
end

function M:update(deltaTime)
  if not self.is_active then
    return
  end
  if self._is_lerping and self._score_level then
    local diff = math.abs(self._cur_score - self._display_score)
    if diff < lerp_threshold then
      self._display_score = self._cur_score
      self._is_lerping = false
    else
      self._display_score = self:_lerp(self._display_score, self._cur_score, lerp_ratio)
    end
    while self._next_score_index <= #self._score_level and self._display_score >= self._score_level[self._next_score_index] do
      local item_index = #self._score_level - self._next_score_index + 1
      self._score_tip_item_panel[item_index]:set_score_light()
      local light_up_sound = LightUpScoreSoundMap[self._next_score_index]
      if light_up_sound then
        AudioManagerIns:post_event(light_up_sound)
      end
      self._next_score_index = self._next_score_index + 1
    end
    self:_refresh_score_items(self._display_score)
  end
end

function M:_lerp(a, b, t)
  return a + (b - a) * t
end

function M:_refresh_score_items(score)
  for _, item_panel in ipairs(self._score_tip_item_panel) do
    item_panel:set_score(score)
    item_panel:set_reward_state(score)
  end
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.npc_house_score_refresh, pack(self, self._refresh_top_score))
  self:add_lua_listener(lua_event_module.event_type.npc_house_score_set, pack(self, self._set_top_score))
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:show_top_score()
  self._cur_score = 0
  self._display_score = 0
  self._next_score_index = 1
  self._is_lerping = false
  for _, item_panel in ipairs(self._score_tip_item_panel) do
    item_panel:set_score_black()
  end
  local cur_order = CsMiTaiModuleUtil.curOrder
  local prev_order = CsMiTaiModuleUtil.prevOrder
  self._score_level = npc_house_order_module:get_order_score_level(cur_order.OrderCfgId)
  if #self._score_level == 0 then
    return
  end
  for i = #self._score_tip_item_panel + 1, #self._score_level do
    local go = self._score_item_binder:AddItem(0, false)
    self._score_tip_item_panel[i] = self:add_panel(score_tip_item_cls, go)
  end
  for score_index, score in ipairs(self._score_level) do
    local item_index = #self._score_level - score_index + 1
    local item_panel = self._score_tip_item_panel[item_index]
    item_panel:set_extra_data({
      score = score,
      segment_score = score - (self._score_level[score_index - 1] or 0),
      index = score_index,
      is_last = score_index == #self._score_level
    })
    item_panel:refresh_view()
  end
  for i = #self._score_level + 1, #self._score_tip_item_panel do
    self._score_tip_item_panel[i]:set_extra_data(nil)
    self._score_tip_item_panel[i]:refresh_view()
  end
  self:_refresh_score_items(0)
end

function M:_refresh_top_score(score)
  if not self._score_level or #self._score_level == 0 then
    return
  end
  self._cur_score = math.min(self._cur_score + score, self._score_level[#self._score_level])
  self._is_lerping = true
end

function M:_set_top_score(score)
  if not self._score_level or #self._score_level == 0 then
    return
  end
  self._cur_score = math.min(score, self._score_level[#self._score_level])
  self._is_lerping = true
end

return M
