local M = G.Class("LivingthingReplaceDialog", G.UIWindow)
local base = G.UIWindow
local STAR_MAX = 3
local STATE_ON = 0
local STATE_OFF = 1

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Museum/LivingthingReplaceDialog"
  self.config.type = EUIType.Dialog
  self._config_id = nil
  self._bag_creatures = {}
  self._is_variant = false
  self._star_level = 0
  self._size_scale = 0
  self._sel_variant = false
  self._session_token = 0
end

function M:on_create()
  base.on_create(self)
  self._star_togs = {}
  self._star_states = {
    self._ui_state_star1,
    self._ui_state_star2,
    self._ui_state_star3
  }
  if not_null(self._btn_close) then
    self:bind_callback(self._btn_close, function()
      self:close_self()
    end)
  end
  for star_level = 1, STAR_MAX do
    local toggle = self:_get_toggle(self["_tog_star" .. star_level])
    self._star_togs[star_level] = toggle
    if not_null(toggle) then
      self:bind_callback(toggle, function()
        self:_on_star_toggle(star_level)
      end)
    end
  end
  self:bind_callback(self._tog_convention, function()
    self:_on_appearance_toggle(false)
  end)
  self:bind_callback(self._tog_hetero, function()
    self:_on_appearance_toggle(true)
  end)
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data() or {}
  self._config_id = extra_data.config_id
  self._bag_creatures = extra_data.bag_creatures or {}
  self._is_variant = extra_data.is_variant == true
  self._star_level = extra_data.star_level or 0
  self._size_scale = extra_data.size_scale or 0
  self._sel_variant = self._is_variant
  self:_align_to_target(extra_data.align_target)
  self:_set_appearance_toggles()
  self:_set_star_toggles()
  self:_refresh_appearance_states()
  self:_refresh_star_states()
end

function M:on_disable()
  base.on_disable(self)
  self._session_token = (self._session_token or 0) + 1
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_fun(ActionType.Act.Esc, function()
    self:close_self()
  end)
  self:bind_input_and_fun(ActionType.Act.Back, function()
    self:close_self()
  end)
end

function M:_get_toggle(field)
  if is_null(field) then
    return nil
  end
  return field:GetComponent(typeof(ToggleEx))
end

function M:_align_to_target(align_target)
  if is_null(align_target) or is_null(self.rect_trans) then
    return
  end
  self.rect_trans:SetPivot(0, 0.5)
  local pos = CsUIUtil.CalculateCanvasLocalPosition(align_target, UIManagerInstance.canvas_rect, 1, 0.5)
  self.rect_trans:SetAnchoredPos(pos.x, pos.y)
end

function M:_set_appearance_toggles()
  if not_null(self._tog_convention) then
    self._tog_convention:SetIsOnWithoutNotify(not self._sel_variant)
  end
  if not_null(self._tog_hetero) then
    self._tog_hetero:SetIsOnWithoutNotify(self._sel_variant)
  end
end

function M:_set_star_toggles()
  for star_level = 1, STAR_MAX do
    local toggle = self._star_togs[star_level]
    if not_null(toggle) then
      toggle:SetIsOnWithoutNotify(star_level == self._star_level)
    end
  end
end

function M:_refresh_appearance_states()
  self:_set_ui_state(self._ui_state_convention, self:_is_appearance_on(false))
  self:_set_ui_state(self._ui_state_hetero, self:_is_appearance_on(true))
end

function M:_is_appearance_on(is_variant)
  if self._is_variant == is_variant then
    return true
  end
  for _, bag_info in ipairs(self._bag_creatures) do
    if bag_info.is_variant == is_variant then
      return true
    end
  end
  return false
end

function M:_refresh_star_states()
  for star_level = 1, STAR_MAX do
    self:_set_ui_state(self._star_states[star_level], self:_is_star_on(star_level))
  end
end

function M:_is_star_on(star_level)
  if self:_is_cur_bucket(star_level) then
    return true
  end
  return self:_find_best_in_bag(star_level) ~= nil
end

function M:_is_cur_bucket(star_level)
  return star_level == self._star_level and self._sel_variant == self._is_variant
end

function M:_set_ui_state(state_group, is_on)
  if is_null(state_group) then
    return
  end
  state_group:SetState(is_on and STATE_ON or STATE_OFF)
end

function M:_on_appearance_toggle(is_variant)
  if is_variant ~= self._sel_variant and self:_is_appearance_on(is_variant) then
    self._sel_variant = is_variant
    self:_refresh_star_states()
  end
  self:_set_appearance_toggles()
end

function M:_on_star_toggle(star_level)
  self:_set_star_toggles()
  local best = self:_find_best_in_bag(star_level)
  if self:_is_cur_bucket(star_level) then
    if best == nil or best.size_scale <= self._size_scale then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Gallery_Filter_DisplayStatus_tips2"))
      return
    end
  elseif best == nil then
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Gallery_Filter_DisplayStatus_tips1"))
    return
  end
  self:_send_replace(best.guid)
end

function M:_find_best_in_bag(star_level)
  local best
  for _, bag_info in ipairs(self._bag_creatures) do
    if bag_info.star_level == star_level and bag_info.is_variant == self._sel_variant and (best == nil or bag_info.size_scale > best.size_scale) then
      best = bag_info
    end
  end
  return best
end

function M:_send_replace(item_guid)
  local session_token = self._session_token
  CsGalleryModuleUtil.SendMuseumReplaceDonateByGuidReq(item_guid, function(retcode, replaced_count)
    if retcode ~= 0 or replaced_count <= 0 then
      return
    end
    if session_token == self._session_token then
      self:close_self()
    end
  end)
end

return M
