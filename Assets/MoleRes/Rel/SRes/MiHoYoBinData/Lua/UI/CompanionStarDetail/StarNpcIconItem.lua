local M = G.Class("StarNpcIconItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._tog_headicon, function(is_on)
    if is_on and self.star_data then
      self.holder:press_npc(self.star_data)
    end
  end)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:refresh(star_data, is_select)
  self.star_data = star_data
  local group = self._tog_headicon.group
  local origin_allow_switch_off = group and group.allowSwitchOff
  if group and not origin_allow_switch_off then
    group.allowSwitchOff = true
  end
  self._tog_headicon.isOnValue = is_select
  if group and not origin_allow_switch_off then
    group.allowSwitchOff = false
  end
  if self.star_data == nil then
    self._ui_state:SetState(1)
  else
    self._ui_state:SetState(0)
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), self.star_data.npcid)
    UIUtil.set_image(self._icon_npc, npc_cfg.iconnamesmall, self:get_load_proxy())
  end
  if self.star_data then
    local dynamic_tutorial_ui_key = tutorial_module:check_tutorial_dynamic_key(GraphDynamicUIKeyType.StarMapDetailNpc, self.star_data.npcid)
    if dynamic_tutorial_ui_key and dynamic_tutorial_ui_key ~= 0 then
      self.dynamic_tutorial_ui_key:ActiveDynamicTutorialKey(dynamic_tutorial_ui_key)
    else
      self.dynamic_tutorial_ui_key:DeactiveDynamicTutorialKey()
    end
  else
    self.dynamic_tutorial_ui_key:DeactiveDynamicTutorialKey()
  end
end

function M:refresh_red_dot()
  if is_null(self._red_point) then
    return
  end
  local npc_id = self.star_data and self.star_data.npcid or 0
  local season_red_point = theme_season_module:get_npc_exchange_red_point_type(npc_id)
  if season_red_point ~= RedPointType.None then
    self._red_point:ShowRedPoint(season_red_point)
  elseif 0 < npc_id and companion_star_module:check_npc_red_point(npc_id) then
    self._red_point:ShowRedPoint(RedPointType.StrongRP)
  else
    self._red_point:ShowRedPoint(RedPointType.None)
  end
end

return M
