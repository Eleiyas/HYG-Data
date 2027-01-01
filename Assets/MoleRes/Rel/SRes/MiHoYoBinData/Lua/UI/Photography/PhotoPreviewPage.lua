local M = G.Class("PhotoPreviewPage", G.UIWindow)
local base = G.UIWindow
local preview_panel_cls = "UI/Photography/PhotoPreviewPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Photography/PhotoPreview"
  self.config.type = EUIType.Page
  self._is_close = false
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self:_add_btn_listener()
  self._preview_panel = self:add_panel(preview_panel_cls, self._obj_photo_previrw_panel)
  self._preview_panel:set_active(false)
end

function M:on_open()
  base.on_open(self)
  self._preview_session_id = (self._preview_session_id or 0) + 1
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._preview_panel:reset_after_parent_disable()
  local data = self:get_extra_data()
  if data then
    self:set_extra_data(nil)
    local callback = data.action
    local preview_session_id = self._preview_session_id
    
    function data.action()
      if self._preview_session_id ~= preview_session_id then
        return
      end
      self:close_self()
      if callback then
        local cb = callback
        callback = nil
        cb()
      end
    end
    
    self._preview_panel:set_extra_data(data)
    self._preview_panel:set_active(true)
  end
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

return M
