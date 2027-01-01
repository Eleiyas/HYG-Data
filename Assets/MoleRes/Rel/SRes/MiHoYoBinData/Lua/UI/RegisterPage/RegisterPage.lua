local M = G.Class("RegisterPage", G.UIWindow)
local base = G.UIWindow
local panel_type = {
  qr = 1,
  download = 2,
  open = 3,
  register = 4,
  complete = 5,
  video = 6
}
local panel_cls = {
  [panel_type.qr] = "UI/RegisterPage/RegisterQRPanel",
  [panel_type.download] = "UI/RegisterPage/RegisterDownloadPanel",
  [panel_type.open] = "UI/RegisterPage/RegisterOpenAppPanel",
  [panel_type.register] = "UI/RegisterPage/RegisterPanel",
  [panel_type.complete] = "UI/RegisterPage/RegisterCompletePanel",
  [panel_type.video] = "UI/RegisterPage/RegisterVideoPanel"
}
local panel_obj = {
  [panel_type.qr] = "_qr_panel",
  [panel_type.download] = "_download_panel",
  [panel_type.open] = "_opening_panel",
  [panel_type.register] = "_register_panel",
  [panel_type.complete] = "_completed_panel",
  [panel_type.video] = "_introduce_video_panel"
}
local title_panel_cls = "UI/Social/TitlePanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/RegisterPage/RegisterPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self._panels = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  for _, v in pairs(panel_type) do
    self._panels[v] = self:add_panel(panel_cls[v], self[panel_obj[v]])
    self._panels[v]:set_active(false)
  end
  self._title_panel = self:add_panel_async(title_panel_cls, nil, self.trans)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._register_succeed = false
  UIUtil.set_active(self._panels_obj, true)
  self:show_panel(panel_type.register)
  self:_refresh_title()
  CsHYGGlobalPostProcessManagerUtil.EnableBlur(0, 0.4)
end

function M:on_disable()
  base.on_disable(self)
  for key, val in pairs(panel_type) do
    if self._panels[val] and self._panels[val].is_active then
      self._panels[val]:set_active(false)
    end
  end
  CsHYGGlobalPostProcessManagerUtil.DisableBlur()
  if self._register_succeed then
    EventCenter.Broadcast(EventID.Performance.OnRegisterPageEnd, 1)
  else
    EventCenter.Broadcast(EventID.Performance.OnRegisterPageEnd, 0)
  end
end

function M:on_destroy()
  base.on_destroy(self)
  if self.is_active then
    CsHYGGlobalPostProcessManagerUtil.DisableBlur()
  end
end

function M:close_self()
  base.close_self(self)
end

function M:update(deltaTime)
  if self.is_active then
    UIUtil.set_text(self._txt_time, os.date("%H:%M"))
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnPlayerTitleChange, pack(self, M._refresh_title))
end

function M:_refresh_title()
  local title = social_module:get_self_display_title()
  UIUtil.set_active(self._btn_title, title == "")
  UIUtil.set_active(self.btn_title_re, title ~= "")
  UIUtil.set_text(self._txt_title, title)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:handle_back(action)
  action:handle()
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
  self:bind_callback(self._btn_title, function()
    self._title_panel:change_state(EUIState.Show)
  end)
  self:bind_callback(self.btn_title_re, function()
    self._title_panel:change_state(EUIState.Show)
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:show_panel(type)
  for key, val in pairs(panel_type) do
    if self._panels[val] and self._panels[val].is_active then
      self._panels[val]:set_active(false)
    end
  end
  if self._panels[type] then
    self._panels[type]:set_active(true)
  end
end

function M:set_register_succeed()
  self._register_succeed = true
end

function M:show_panels_obj()
  UIUtil.set_active(self._panels_obj, true)
end

return M
