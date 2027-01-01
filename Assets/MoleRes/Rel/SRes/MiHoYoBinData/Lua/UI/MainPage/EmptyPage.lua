local M = G.Class("EmptyPage", G.UIWindow)
local base = G.UIWindow
local FREE_LOOK_PLAYER_CTRL_CFG = {
  ctrl_cfg = {
    move = false,
    camera = true,
    ability = false
  }
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/MainPage"
  self.config.type = EUIType.Page
  self._is_close = false
end

function M:set_extra_data(extra_data)
  base.set_extra_data(self, extra_data)
  local allow_free_look = type(extra_data) == "table" and extra_data.allow_free_look == true or extra_data == true
  if allow_free_look then
    self.config.player_ctrl_cfg = FREE_LOOK_PLAYER_CTRL_CFG
  else
    self.config.player_ctrl_cfg = nil
  end
  if self.is_active then
    InputManagerIns:set_mouse_active(not allow_free_look)
    if allow_free_look then
      self:_exit_ui_state()
    else
      self:_enter_ui_state()
    end
  end
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

return M
