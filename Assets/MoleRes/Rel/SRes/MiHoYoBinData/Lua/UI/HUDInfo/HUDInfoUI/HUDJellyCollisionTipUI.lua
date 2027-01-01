local M = G.Class("HUDJellyCollisionTipUI", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI

function M:init()
  base.init(self)
  self.config.prefab_path = jelly_collision_module.prefab_path
  if tips_info_data == nil then
    require("UI/TipsInfo/TipsInfoData")
    tips_info_data:init()
  end
end

function M:on_enable()
  base.on_enable(self)
  if not self._extra_data then
    return
  end
  self:_show_tips(self._extra_data)
  if self._extra_data.on_enable_cb then
    self._extra_data.on_enable_cb()
  end
end

function M:on_disable()
  base.on_disable(self)
  if self._extra_data and self._extra_data.on_disable_cb then
    self._extra_data.on_disable_cb()
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnJellyCollision, function(_success)
    if self._close_when_collision then
      self:close_self()
    end
  end)
end

function M:_show_tips(data)
  self._close_when_collision = data.close_when_collision == true
  if not_null(self._state_group) then
    self._state_group:SetState(jelly_collision_module:get_cur_state())
  end
  if string.is_valid(data.text_id) then
    UIUtil.set_active(self._trans_tip, true)
    UIUtil.set_text_by_id(self._txt_tip, data.text_id)
  else
    UIUtil.set_active(self._trans_tip, false)
  end
  local duration = tips_info_data:get_delay_time()
  self:start_close_timer(duration)
end

return M
