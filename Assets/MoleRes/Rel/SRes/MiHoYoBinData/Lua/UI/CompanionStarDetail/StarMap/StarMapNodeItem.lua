local M = G.Class("StarMapNodeItem", G.UIPanel)
local base = G.UIPanel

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
  self:bind_callback(self._btn, pack(self, M._press_node))
end

function M:_press_node()
  self.holder:on_press_node(self)
end

function M:refresh(npc_id, data, pos_scale, offsetX, offsetY)
  local is_completed = CsCompanionStarModuleUtil.IsNodeComplete(npc_id, data.id)
  local need_play_vx = self:_need_play_complete_vx(npc_id, data.id, is_completed)
  if need_play_vx and not_null(self._obj_burst) then
    UIUtil.set_active(self._obj_burst, true)
    CsCoroutineManagerUtil.Invoke(2.0, function()
      if not_null(self._obj_burst) then
        UIUtil.set_active(self._obj_burst, false)
      end
    end)
  end
  self.npc_id = npc_id
  self.pos_scale = pos_scale
  self.node_data = data
  self.node_id = self.node_data.id
  self.is_achieved = CsCompanionStarModuleUtil.IsTrackerComplete(npc_id, self.node_data.trackId, self.node_data.goal)
  self.is_completed = is_completed
  if not self.is_achieved then
    self._state_group:SetState(0)
  elseif not self.is_completed then
    self._state_group:SetState(1)
  else
    self._state_group:SetState(2)
  end
  if offsetX and offsetY then
    self.trans:SetLocalPosition(data.position.x * pos_scale + offsetX, -data.position.y * pos_scale - offsetY, 0)
  end
  if string.is_valid(self.node_data.icon) then
    UIUtil.set_active(self._img_icon1, true)
    UIUtil.set_active(self._img_icon2, true)
    UIUtil.set_active(self._img_icon3, true)
    UIUtil.set_image(self._img_icon1, self.node_data.icon, self:get_load_proxy())
    UIUtil.set_image(self._img_icon2, self.node_data.icon, self:get_load_proxy())
    UIUtil.set_image(self._img_icon3, self.node_data.icon, self:get_load_proxy())
    self:_refresh_burst_icon_scal(self.node_data.icon)
  else
    UIUtil.set_active(self._img_icon1, false)
    UIUtil.set_active(self._img_icon2, false)
    UIUtil.set_active(self._img_icon3, false)
  end
  self:set_select(false)
end

function M:set_select(is_select)
  self._btn:SetSelect(is_select)
end

function M:_refresh_burst_icon_scal(icon_path)
  if is_null(self._img_icon_scal) then
    return
  end
  UIUtil.set_image(self._img_icon_scal, icon_path, self:get_load_proxy())
end

function M:_need_play_complete_vx(npc_id, node_id, is_completed)
  return not_null(self._obj_burst) and self.npc_id == npc_id and self.node_id == node_id and not self.is_completed and is_completed
end

return M
