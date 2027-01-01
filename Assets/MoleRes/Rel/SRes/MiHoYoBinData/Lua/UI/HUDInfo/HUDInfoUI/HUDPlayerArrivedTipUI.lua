local M = G.Class("HUDPlayerArrivedTipUI", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI
local show_time = 3

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Chat/PlayerArrivedTips"
end

function M:on_create()
  base.on_create(self)
  self._player_name = nil
end

function M:on_enable()
  base.on_enable(self)
  if level_module:is_loading() then
    self:_close_self()
    return
  end
  self:_parse_tip_data(self:get_extra_data())
  UIUtil.set_text(self._txt_name, self._player_name or "")
  self:_refresh_head_icon()
  self:start_close_timer(show_time, function(ui)
    ui:_close_self()
  end)
end

function M:on_disable()
  base.on_disable(self)
  chat_module:on_sys_hint_tip_closed()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaSetLoadingState, function(is_loading)
    if is_loading then
      self:_close_self()
    end
  end)
end

function M:_parse_tip_data(tip_data)
  if type(tip_data) == "table" then
    self._player_name = tip_data.name
    self._avatar_id = tip_data.avatar_id or 0
  else
    self._player_name = tip_data
    self._avatar_id = 0
  end
end

function M:_refresh_head_icon()
  if is_null(self._img_head) then
    return
  end
  UIUtil.set_player_avatar(self._img_head, self._avatar_id, self:get_load_proxy())
end

function M:_close_self()
  self:close_self()
end

return M
