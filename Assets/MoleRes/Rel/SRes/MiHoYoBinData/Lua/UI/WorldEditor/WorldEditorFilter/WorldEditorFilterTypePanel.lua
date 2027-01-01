local M = G.Class("WorldEditorFilterTypePanel", G.UIPanel)
local base = G.UIPanel
local selected_tag_item_cls = "UI/WorldEditor/WorldEditorFilter/WorldEditorFilterTypeTagItem"

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self._selected_tag_items = {}
  UIUtil.set_active(self._obj_selected_filter_item, false)
  UIUtil.set_active(self._trans_selected_filter_parent, true)
  if not_null(self._trans_bag_item) then
    UIUtil.set_active(self._trans_bag_item, false)
  end
end

function M:on_enable()
  base.on_enable(self)
end

function M:refresh_ui(group_name, group_id)
  UIUtil.set_text(self._txt_title, group_name)
  self._group_id = group_id
end

function M:refresh_tags(selected_tags)
  self._selected_tags = table.shallow_copy(selected_tags)
  local show_type = self.holder:get_group_show_type(self._group_id)
  for i = 1, #selected_tags do
    if self._selected_tag_items[i] == nil then
      local go = i == 1 and self._obj_selected_filter_item or UIUtil.load_prefab_set_parent(self._obj_selected_filter_item, self._trans_selected_filter_parent)
      local panel = self:add_panel(selected_tag_item_cls, go)
      self:bind_callback(panel:get_btn(), function()
        self:on_deselect_btn_click(panel)
      end)
      self._selected_tag_items[i] = panel
    end
    local tab_icon = self.holder:get_icon_by_tag(selected_tags[i])
    self._selected_tag_items[i]:set_extra_data({
      tag = selected_tags[i],
      tab_icon = tab_icon,
      show_type = show_type
    })
    self._selected_tag_items[i]:refresh()
  end
  for i = #selected_tags + 1, #self._selected_tag_items do
    self._selected_tag_items[i]:set_extra_data(nil)
    self._selected_tag_items[i]:refresh()
  end
end

function M:refresh_ids(selected_ids)
  self._selected_ids = {}
  local index = 1
  local show_type = self.holder:get_group_show_type(self._group_id)
  if selected_ids ~= nil then
    for sub_group_id, target_ids in pairs(selected_ids) do
      self._selected_ids[sub_group_id] = table.shallow_copy(target_ids)
      if self._selected_tag_items[index] == nil then
        local go = index == 1 and self._obj_selected_filter_item or UIUtil.load_prefab_set_parent(self._obj_selected_filter_item, self._trans_selected_filter_parent)
        local panel = self:add_panel(selected_tag_item_cls, go)
        self:bind_callback(panel:get_btn(), function()
          self:on_deselect_btn_click(panel)
        end)
        self._selected_tag_items[index] = panel
      end
      local sub_group_name = self.holder:get_sub_group_name(self._group_id, sub_group_id)
      local sub_group_icon = self.holder:get_sub_group_icon(self._group_id, sub_group_id)
      self._selected_tag_items[index]:set_extra_data({
        sub_group_id = sub_group_id,
        sub_group_name = sub_group_name,
        sub_group_icon = sub_group_icon,
        show_type = show_type
      })
      self._selected_tag_items[index]:refresh()
      index = index + 1
    end
  end
  for i = index, #self._selected_tag_items do
    self._selected_tag_items[i]:set_extra_data(nil)
    self._selected_tag_items[i]:refresh()
  end
end

function M:on_deselect_btn_click(panel)
  if panel:get_tag() ~= nil then
    for i = #self._selected_tags, 1, -1 do
      if self._selected_tags[i] == panel:get_tag() then
        table.remove(self._selected_tags, i)
        break
      end
    end
  else
    self._selected_ids[panel:get_sub_group_id()] = nil
  end
  local selected_info = {
    tags = self._selected_tags,
    ids = self._selected_ids
  }
  self.holder:set_choose_group_info(self._group_id, selected_info)
end

function M:on_disable()
  base.on_disable(self)
end

function M:get_btn_add()
  return self._btn_add
end

function M:get_group_id()
  return self._group_id
end

return M
