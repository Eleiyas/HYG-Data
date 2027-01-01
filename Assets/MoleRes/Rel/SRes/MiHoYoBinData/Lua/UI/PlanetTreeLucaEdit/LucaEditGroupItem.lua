local M = G.Class("LucaEditGroupItem", G.UIPanel)
local base = G.UIPanel
local ICON_ITEM_CLASS = "UI/PlanetTreeLucaEdit/LucaEditIconItem"

function M:init()
  base.init(self)
  self._icon_items = {}
  self._effect_id = 0
end

function M:on_create()
  base.on_create(self)
end

function M:refresh(group)
  if group == nil then
    self:set_active(false)
    return
  end
  self:set_active(true)
  self._effect_id = group.effect_id
  UIUtil.set_text(self._txt_type, group.name)
  for i, luca_data in ipairs(group.lucas) do
    local item = self._icon_items[i]
    if item == nil then
      local obj = self._list_luca_item:AddItem(0)
      item = self:add_panel(ICON_ITEM_CLASS, obj)
      self:bind_callback(item:get_tog(), function(is_on)
        if is_on then
          self.holder:on_luca_icon_selected(item)
        end
      end)
      self._icon_items[i] = item
    end
    item:refresh(luca_data)
  end
  for i = #group.lucas + 1, #self._icon_items do
    self._icon_items[i]:refresh(nil)
  end
end

function M:get_effect_id()
  return self._effect_id
end

function M:find_item(luca_id)
  for _, item in ipairs(self._icon_items) do
    if item:get_luca_id() == luca_id then
      return item
    end
  end
  return nil
end

function M:clear_selection()
  for _, item in ipairs(self._icon_items) do
    item:set_selected(false, false)
  end
end

function M:refresh_equip_state()
  for _, item in ipairs(self._icon_items) do
    if item.is_active then
      item:refresh_state()
    end
  end
end

return M
