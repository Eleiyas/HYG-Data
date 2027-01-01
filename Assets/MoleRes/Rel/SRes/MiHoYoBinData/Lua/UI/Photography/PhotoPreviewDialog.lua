local M = G.Class("PhotoPreviewDialog", G.UIWindow)
local base = G.UIWindow
local preview_panel_cls = "UI/Photography/PhotoPreviewPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Photography/PhotoPreview"
  self.config.type = EUIType.Dialog
  self._is_close = false
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  UIUtil.set_active(self._obj_photo_previrw_panel, false)
  self._preview_panel = self:add_panel(preview_panel_cls, self._obj_photo_album_pic_panel)
  self._preview_panel:set_active(false)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  local data = self:get_extra_data()
  if data then
    self.callback = data.action
    
    function data.action()
      self:close_self()
      if self.callback then
        self.callback()
        self.callback = nil
      end
    end
    
    self._preview_panel:set_extra_data(data)
    self._preview_panel:set_active(true)
  end
end

function M:on_destroy()
  base.on_destroy(self)
  if self.callback then
    self.callback()
    self.callback = nil
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaPhotoClientLocalDeleteByPhotoId, function(photo_id)
    if self._preview_panel and self._preview_panel:has_deleted_photo_by_photo_id(photo_id) then
      self:close_self()
    end
  end)
  self:add_evt_listener(EventID.LuaPhotoClientLocalDeleteByFileKeys, function(file_key_list)
    if self._preview_panel and self._preview_panel:has_deleted_photo_by_file_keys(file_key_list) then
      self:close_self()
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
end

return M
