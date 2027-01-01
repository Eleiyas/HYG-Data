local M = G.Class("WorldEditorChooseFilterPanel", G.UIPanel)
local base = G.UIPanel
local choose_type_panel_cls = "UI/WorldEditor/WorldEditorFilter/WorldEditorChooseFilterTypePanel"

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self._type_cls = {}
  self._tags_info = {}
  self._ids_info = {}
  self:bind_callbacks()
  UIUtil.set_active(self._obj_choose_type, false)
end

function M:on_enable()
  base.on_enable(self)
  UIUtil.set_active(self._trans_choose_img, true)
end

function M:refresh()
  if self._extra_data == nil or self._extra_data.group_data == nil then
    return
  end
  self._group_id = self._extra_data.group_id
  self._tags_info = {}
  self._ids_info = {}
  if self._extra_data.selected_info ~= nil then
    if self._extra_data.selected_info.tags ~= nil then
      for _, tag in ipairs(self._extra_data.selected_info.tags) do
        self._tags_info[tag] = true
      end
    end
    if self._extra_data.selected_info.ids ~= nil then
      for sub_group_id, target_ids in pairs(self._extra_data.selected_info.ids) do
        self._ids_info[sub_group_id] = target_ids
      end
    end
  end
  local group_data = self._extra_data.group_data
  if group_data.filter_data_type == world_editor_module.filter_data.tag then
    self:_refresh_ui_with_tags(group_data)
  else
    self:_refresh_ui_with_ids(group_data)
  end
  UIUtil.set_text(self._txt_choose_title, group_data.group_name)
  self._scroll_rect.verticalNormalizedPosition = 1
end

function M:_refresh_ui_with_tags(group_data)
  for i, data in ipairs(group_data.sub_group) do
    if self._type_cls[i] == nil then
      local go = UIUtil.load_prefab_set_parent(self._obj_choose_type, self._trans_choose_type_parent)
      local panel = self:add_panel(choose_type_panel_cls, go)
      self._type_cls[i] = panel
    end
    self._type_cls[i]:set_extra_data({
      filter_data_type = group_data.filter_data_type,
      show_title = #group_data.sub_group > 1,
      sub_group_name = data.sub_group_name,
      infos = data.tags,
      show_type = data.show_type
    })
    self._type_cls[i]:refresh()
  end
  for i = #group_data.sub_group + 1, #self._type_cls do
    self._type_cls[i]:set_extra_data(nil)
    self._type_cls[i]:refresh()
  end
end

function M:_refresh_ui_with_ids(group_data)
  if self._type_cls[1] == nil then
    local go = UIUtil.load_prefab_set_parent(self._obj_choose_type, self._trans_choose_type_parent)
    local panel = self:add_panel(choose_type_panel_cls, go)
    self._type_cls[1] = panel
  end
  local show_type = self.holder:get_group_show_type(self._group_id) or 1
  self._type_cls[1]:set_extra_data({
    filter_data_type = group_data.filter_data_type,
    show_title = false,
    infos = group_data.sub_group,
    show_type = show_type
  })
  self._type_cls[1]:refresh()
  for i = 2, #self._type_cls do
    self._type_cls[i]:set_extra_data(nil)
    self._type_cls[i]:refresh()
  end
end

function M:select_tag(select_tag)
  self._tags_info[select_tag] = true
end

function M:deselect_tag(deselect_tag)
  self._tags_info[deselect_tag] = false
end

function M:select_sub_group_id(sub_group_id, select_ids)
  self._ids_info[sub_group_id] = select_ids
end

function M:deselect_sub_group_id(sub_group_id)
  self._ids_info[sub_group_id] = nil
end

function M:is_tag_selected(tag)
  return self._tags_info[tag] ~= nil and self._tags_info[tag] == true
end

function M:is_sub_group_id_selected(sub_group_id)
  return self._ids_info[sub_group_id] ~= nil and #self._ids_info[sub_group_id] > 0
end

function M:on_disable()
  base.on_disable(self)
  UIUtil.set_active(self._trans_choose_img, false)
end

function M:register_events()
  base.register_events(self)
end

function M:_on_btn_confirm_choose_click()
  self:_set_choose_group_info()
  self.holder:play_anim("anim_chooespanel_out")
  local focus_machine = self.holder.get_focus_machine ~= nil and self.holder:get_focus_machine() or nil
  if focus_machine ~= nil then
    focus_machine:fire("back")
  end
end

function M:_on_btn_reset_choose_click()
  self.holder:set_choose_group_info(self._group_id, {
    tags = {},
    ids = {}
  })
end

function M:_set_choose_group_info()
  local selected_tags = {}
  for tag, is_selected in pairs(self._tags_info) do
    if is_selected then
      table.insert(selected_tags, tag)
    end
  end
  local selected_ids = {}
  for sub_group_id, ids in pairs(self._ids_info) do
    selected_ids[sub_group_id] = table.shallow_copy(ids)
  end
  local selected_info = {tags = selected_tags, ids = selected_ids}
  self.holder:set_choose_group_info(self._group_id, selected_info)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_confirm_choose, pack(self, M._on_btn_confirm_choose_click))
  self:bind_callback(self._btn_reset_choose, pack(self, M._on_btn_reset_choose_click))
end

return M
