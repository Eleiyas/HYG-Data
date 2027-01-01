local M = G.Class("GuideBoardTextTop", G.UIWindow)
local base = G.UIWindow
local text_item_cls = "UI/LoanSignPage/GuideBoardTextItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LoanSignPage/GuideBoardTextTop"
  self.config.is_always_cache = true
  self.config.type = EUIType.Scene
  self.relief_items = {}
  self.display_items = {}
  self._pending_data = {}
  self._is_created = false
end

function M:on_create()
  base.on_create(self)
  local item = self:add_panel(text_item_cls, self._obj_ex)
  item._is_display_pool = false
  item:set_active(false)
  table.insert(self.relief_items, item)
  if self._screen_text_ex then
    local display_item = self:add_panel(text_item_cls, self._screen_text_ex)
    display_item._is_display_pool = true
    display_item:set_active(false)
    table.insert(self.display_items, display_item)
  end
  self._is_created = true
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data()
  self:set_extra_data(nil)
  self:create_text(extra_data)
  self:_flush_pending()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaCloseUITexText, function()
    UIUtil.set_active(self._obj_txt, false)
  end)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:_is_display_type(data)
  if data == nil then
    return false
  end
  if UITextTextureType ~= nil then
    return data.type == UITextTextureType.Display
  end
  return data.type == 1
end

function M:create_text(data)
  if data == nil then
    return
  end
  self:change_state(EUIState.Show)
  if not self._is_created or not self.is_active then
    table.insert(self._pending_data, data)
    return
  end
  local is_display = self:_is_display_type(data)
  local item = is_display and self:_get_display_text_item() or self:_get_text_item()
  if item then
    item:set_active(true)
    item:create_text(data)
  end
end

function M:_flush_pending()
  if self._pending_data == nil or #self._pending_data == 0 then
    return
  end
  local pending = self._pending_data
  self._pending_data = {}
  for i = 1, #pending do
    self:create_text(pending[i])
  end
end

function M:_get_text_item()
  if self.relief_items and #self.relief_items > 0 then
    local item = self.relief_items[1]
    table.remove(self.relief_items, 1)
    return item
  end
  local obj = UIUtil.load_prefab_set_parent(self._obj_ex, self.trans)
  local item = self:add_panel(text_item_cls, obj)
  item._is_display_pool = false
  return item
end

function M:_get_display_text_item()
  if self.display_items and #self.display_items > 0 then
    local item = self.display_items[1]
    table.remove(self.display_items, 1)
    return item
  end
  if self._screen_text_ex == nil then
    return nil
  end
  local obj = UIUtil.load_prefab_set_parent(self._screen_text_ex, self.trans)
  local item = self:add_panel(text_item_cls, obj)
  item._is_display_pool = true
  return item
end

function M:recycle_item(item)
  item:set_active(false)
  if item._is_display_pool then
    table.insert(self.display_items, item)
  else
    table.insert(self.relief_items, item)
  end
end

function M:on_level_destroy()
  self._pending_data = {}
  for _, panel in pairs(self.container) do
    if panel.is_active and panel.on_level_destroy then
      panel:on_level_destroy()
    end
  end
end

return M
