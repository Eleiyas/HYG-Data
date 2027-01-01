local M = G.Class("HairDyeingFlowerBagPanel", "UI/LitePacketView/LiteCommonBagPanel")
local base = G.LiteCommonBagPanel
local flower_bag_title_text_id = "HairDyeing_Flower_AllFlower"
local FILTER_ALL_LABEL_TEXT_ID = "Common_All"
local FILTER_COLOR_LABEL_TEXT_ID = "Bag_Tag_Title_Color"
local color_filter_item_cls = "UI/HairDyeing/HairDyeingFlowerFilterItem"
local COLOR_FILTER_ALL_KEY = 0
local COLOR_FILTER_ALL_ICON = "UISprite/Load/Appearance/Img_HairDyeing_Colorful_03"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/LitePacketView/LiteCommonBagPanel"
  self._filter_tags = nil
  self._filter_ranks = nil
  self._selected_guid_by_item_id = {}
  self._display_guid_by_item_id = {}
  self._display_item_id_order = {}
  self._color_filter_items = nil
end

function M:refresh_color_filter()
  if is_null(self._trans_color_area) then
    return
  end
  local binder = self._trans_color_area
  local cur_tags = self:get_filter_tags()
  local selected_tag = cur_tags and cur_tags[1]
  local systems = hair_dyeing_module:get_flower_color_systems(false) or {}
  local selected_by_tag = {}
  if self.holder and self.holder.get_selected_flower_count_by_color_tag then
    selected_by_tag = self.holder:get_selected_flower_count_by_color_tag() or {}
  end
  local entries = {
    {
      key = COLOR_FILTER_ALL_KEY,
      icon_path = COLOR_FILTER_ALL_ICON,
      color = nil,
      is_on = selected_tag == nil
    }
  }
  for _, sys in ipairs(systems) do
    table.insert(entries, {
      key = sys.tag,
      icon_path = nil,
      color = sys.color,
      count = selected_by_tag[sys.tag] or 0,
      is_on = selected_tag == sys.tag
    })
  end
  self._color_filter_items = self._color_filter_items or {}
  local max_num = math.max(#self._color_filter_items, #entries)
  for i = 1, max_num do
    local entry = entries[i]
    local item = self._color_filter_items[i]
    if item == nil and entry then
      local go = binder:AddItem(0)
      if is_null(go) then
        break
      end
      item = self:add_panel(color_filter_item_cls, go)
      self._color_filter_items[i] = item
    end
    if item then
      if entry then
        item:set_active(true)
        item:set_on_change(function(key, is_on)
          self:_on_color_filter_toggle(key, is_on)
        end)
        item:refresh({
          key = entry.key,
          color = entry.color,
          icon_path = entry.icon_path,
          count = entry.count,
          is_on = entry.is_on
        })
      else
        item:set_active(false)
      end
    end
  end
end

function M:_on_color_filter_toggle(key, is_on)
  if not is_on then
    self:refresh_color_filter()
    return
  end
  hair_dyeing_module:report_before_dye(hair_dyeing_module.before_dye_action.click_filter)
  local tags
  if key ~= COLOR_FILTER_ALL_KEY then
    tags = {key}
  end
  self:set_filter_tags(tags)
end

function M:on_create()
  base.on_create(self)
end

function M:refresh_ui(tog_sort_type)
  base.refresh_ui(self, tog_sort_type)
  self:refresh_title()
  self._ui_state_group_filter:SetState(0)
  self:_fit_grid_rows_to_viewport()
  self:refresh_color_filter()
  self:_refresh_empty_state()
end

function M:_fit_grid_rows_to_viewport()
  if is_null(self._grid_scroller) or is_null(self._trans_bag_items) then
    return
  end
  local row_height = self._trans_bag_items.rect.height
  local view_height = self._grid_scroller.transform:GetHeight() or 0
  if row_height <= 0 or view_height <= 0 then
    return
  end
  local col_item_num = math.ceil(view_height / row_height)
  if view_height == self._bag_scroll_view_height and col_item_num == self._col_item_num then
    return
  end
  self._bag_scroll_view_height = view_height
  self._col_item_num = col_item_num
  self._is_reload_grid_scroller = true
  self:refresh_bag()
end

function M:_refresh_empty_state()
  local show_empty = #(self._lst_cur_show_data or {}) <= 0
  if not is_null(self._obj_is_empty) then
    UIUtil.set_active(self._obj_is_empty, show_empty)
  end
  if not is_null(self._grid_scroller) then
    UIUtil.set_active(self._grid_scroller, not show_empty)
  end
  if not is_null(self._trans_filter) then
    UIUtil.set_active(self._trans_filter, not show_empty)
  end
end

function M:refresh_bag()
  base.refresh_bag(self)
  self:_refresh_empty_state()
end

function M:tog_change()
  base.tog_change(self)
  self:refresh_title()
end

function M:refresh_title()
  if not is_null(self._txt_title) then
    UIUtil.set_text_by_id(self._txt_title, flower_bag_title_text_id)
  end
end

function M:_bind_selected_guid(item_id, guid, item)
  self._selected_guid_by_item_id = self._selected_guid_by_item_id or {}
  self._selected_guid_by_item_id[item_id] = guid
  local select_num = self.holder:get_fixed_select_num(item)
  if self._tbl_cur_multi_stack[guid] ~= select_num then
    self._tbl_cur_multi_stack[guid] = select_num
    back_bag_module:reset_select_stack(item, select_num)
  end
  return guid
end

function M:_get_selected_guid(item_id, preferred_guid)
  self._selected_guid_by_item_id = self._selected_guid_by_item_id or {}
  local selected_guid = self._selected_guid_by_item_id[item_id]
  local display_guid = self._display_guid_by_item_id and self._display_guid_by_item_id[item_id]
  if display_guid ~= nil and selected_guid ~= display_guid then
    local display_item = self:get_item_by_guid(display_guid)
    if not is_null(display_item) and display_item.ConfigId == item_id then
      if selected_guid ~= nil then
        self._tbl_cur_multi_stack[selected_guid] = nil
        back_bag_module:set_select_stack(selected_guid, nil)
      end
      return self:_bind_selected_guid(item_id, display_guid, display_item)
    end
  end
  if selected_guid ~= nil then
    local selected_item = self:get_item_by_guid(selected_guid)
    if not is_null(selected_item) and selected_item.ConfigId == item_id then
      return self:_bind_selected_guid(item_id, selected_guid, selected_item)
    end
    self._selected_guid_by_item_id[item_id] = nil
  end
  for guid, num in pairs(self._tbl_cur_multi_stack or {}) do
    if 0 < num then
      local item = self:get_item_by_guid(guid)
      if not is_null(item) and item.ConfigId == item_id then
        return self:_bind_selected_guid(item_id, guid, item)
      end
    end
  end
  local preferred_item = self:get_item_by_guid(preferred_guid)
  if not is_null(preferred_item) and preferred_item.ConfigId == item_id then
    return self:_bind_selected_guid(item_id, preferred_guid, preferred_item)
  end
  return nil
end

function M:get_item_select_state_by_guid(guid)
  self._selected_guid_by_item_id = self._selected_guid_by_item_id or {}
  local item = self:get_item_by_guid(guid)
  if not is_null(item) and self.holder and self.holder.is_flower_selected then
    if not self.holder:is_flower_selected(item.ConfigId) then
      self._selected_guid_by_item_id[item.ConfigId] = nil
      return false
    end
    return self:_get_selected_guid(item.ConfigId, guid) == guid
  end
  return base.get_item_select_state_by_guid(self, guid)
end

function M:get_item_select_num_by_guid(guid)
  local item = self:get_item_by_guid(guid)
  if not is_null(item) and self.holder and self.holder.is_flower_selected and self.cur_item_select_type == back_bag_module.packet_item_select_type.fixed_num_multi_selected then
    if self:get_item_select_state_by_guid(guid) then
      local owned = math.max(0, back_bag_module:get_item_num(item.ConfigId, false) or 0)
      local fixed_num = self.holder.get_fixed_select_num and self.holder:get_fixed_select_num(item) or 1
      return math.min(owned, fixed_num)
    end
    return 0
  end
  return base.get_item_select_num_by_guid(self, guid)
end

function M:should_auto_click_selected_item_after_bag_change()
  return false
end

function M:get_fixed_select_item_num(server_data)
  if is_null(server_data) then
    return 0
  end
  local item_id = server_data.ConfigId or server_data.ConFigID or 0
  local owned = back_bag_module:get_item_num(item_id, false) or 0
  local fixed_num = 1
  if self.holder and self.holder.get_fixed_select_num then
    fixed_num = self.holder:get_fixed_select_num(server_data) or 1
  end
  return math.max(owned, fixed_num, 1)
end

function M:should_handle_fixed_num_select(by_click, is_force_refresh)
  return by_click == true or is_force_refresh == true
end

function M:_subtract_btn_click(cls)
  if not (self.cur_item_select_type == back_bag_module.packet_item_select_type.fixed_num_multi_selected and self.holder) or not self.holder.is_flower_selected then
    return base._subtract_btn_click(self, cls)
  end
  local cls_data = cls:get_extra_data()
  if is_null(cls_data) or is_null(cls_data.server_data) or not self.holder:is_flower_selected(cls_data.server_data.ConfigId) then
    return
  end
  self.holder:subtract_select_item_num(cls_data.server_data)
  if cls_data.guid == self._select_item_guid then
    self:set_select_item_index(0)
  end
  lua_event_module:send_event(lua_event_module.event_type.update_bag_item_selected_num, cls_data.server_data)
end

function M:_refresh_fixed_num_multi_selected_item(index, is_force_refresh)
  base._refresh_fixed_num_multi_selected_item(self, index, is_force_refresh)
  if self.cur_item_select_type ~= back_bag_module.packet_item_select_type.fixed_num_multi_selected then
    return
  end
  local cls, cls_data = self:_get_item_cls_and_data_by_index(index)
  if not is_null(cls) and not is_null(cls_data) and not is_null(cls_data.server_data) then
    local guid = cls_data.guid
    local is_selected = guid ~= nil and self:get_item_select_state_by_guid(guid)
    if is_selected then
      local owned = math.max(0, back_bag_module:get_item_num(cls_data.server_data.ConfigId, false) or 0)
      local fixed_num = self.holder.get_fixed_select_num and self.holder:get_fixed_select_num(cls_data.server_data) or 1
      cls:set_cur_num_txt(math.min(owned, fixed_num), true)
    else
      cls:set_cur_num_txt(0, true)
    end
  end
end

function M:release_flower_select_stack(item_id)
  if item_id == nil then
    return
  end
  local guids_to_release = {}
  local selected_guid_by_item_id = self._selected_guid_by_item_id or {}
  local selected_guid = selected_guid_by_item_id[item_id]
  if selected_guid ~= nil then
    guids_to_release[selected_guid] = true
  end
  local selected_stacks = self._tbl_cur_multi_stack or {}
  for guid, _ in pairs(selected_stacks) do
    local item = self:get_item_by_guid(guid)
    if not is_null(item) and item.ConfigId == item_id then
      guids_to_release[guid] = true
    end
  end
  for guid, _ in pairs(guids_to_release) do
    back_bag_module:set_select_stack(guid, nil)
    selected_stacks[guid] = nil
  end
  selected_guid_by_item_id[item_id] = nil
end

function M:refresh_data(bag_show_type)
  self._display_item_id_order = {}
  base.refresh_data(self, bag_show_type)
end

function M:refresh_cur_show_data()
  local focused_item_id
  local focused_data = self._lst_cur_show_data and self._lst_cur_show_data[self._select_item_index]
  if focused_data then
    local focused_item = focused_data.server_data or self:get_item_by_guid(focused_data.guid)
    focused_item_id = not is_null(focused_item) and focused_item.ConfigId or nil
  end
  if self._tbl_all_show_data and self.cur_tog_type then
    self._tbl_all_show_data[self.cur_tog_type] = nil
  end
  if self._tbl_item_data_guid_and_index and self.cur_tog_type then
    self._tbl_item_data_guid_and_index[self.cur_tog_type] = nil
  end
  base.refresh_cur_show_data(self)
  if focused_item_id ~= nil then
    self._select_item_index = 0
    for index, item_data in ipairs(self._lst_cur_show_data or {}) do
      local item = self:get_item_by_guid(item_data.guid)
      if not is_null(item) and item.ConfigId == focused_item_id then
        self._select_item_index = index
        break
      end
    end
  end
end

function M:_init_item_extra_data(item_data, index)
  base._init_item_extra_data(self, item_data, index)
  if not is_null(item_data.server_data) then
    item_data.show_count = back_bag_module:get_item_num(item_data.server_data.ConfigId, false)
  end
end

function M:set_filter_tags(tags)
  self._filter_tags = tags and 0 < #tags and tags or nil
  if self._tbl_all_show_data and self.cur_tog_type then
    self._tbl_all_show_data[self.cur_tog_type] = nil
  end
  if self._tbl_item_data_guid_and_index and self.cur_tog_type then
    self._tbl_item_data_guid_and_index[self.cur_tog_type] = nil
  end
  self._is_reload_grid_scroller = true
  self:set_select_item_index(0)
  self:refresh_cur_show_data()
  self:refresh_bag()
  self:_refresh_filter_text()
  self:refresh_color_filter()
end

function M:get_filter_tags()
  return self._filter_tags
end

function M:_get_filter_txt()
  if not is_null(self._txt_filter) then
    return self._txt_filter
  end
end

function M:_refresh_filter_text()
  local txt = self:_get_filter_txt()
  if is_null(txt) then
    return
  end
  local selected_labels = {}
  local tag_set = {}
  for _, tag in ipairs(self._filter_tags or {}) do
    tag_set[tag] = true
  end
  if next(tag_set) ~= nil then
    for _, sys in ipairs(hair_dyeing_module:get_flower_color_systems() or {}) do
      if tag_set[sys.tag] and string.is_valid(sys.label) then
        table.insert(selected_labels, sys.label)
      end
    end
  end
  local filter_text = 0 < #selected_labels and table.concat(selected_labels, "、") or UIUtil.get_text_by_id(FILTER_ALL_LABEL_TEXT_ID)
  UIUtil.set_text(txt, string.format("%s：%s", UIUtil.get_text_by_id(FILTER_COLOR_LABEL_TEXT_ID), filter_text))
end

function M:set_filter_ranks(ranks)
  self._filter_ranks = ranks and 0 < #ranks and ranks or nil
  if self._tbl_all_show_data and self.cur_tog_type then
    self._tbl_all_show_data[self.cur_tog_type] = nil
  end
  if self._tbl_item_data_guid_and_index and self.cur_tog_type then
    self._tbl_item_data_guid_and_index[self.cur_tog_type] = nil
  end
  self._is_reload_grid_scroller = true
  self:set_select_item_index(0)
  self:refresh_cur_show_data()
  self:refresh_bag()
end

function M:get_filter_ranks()
  return self._filter_ranks
end

function M:get_item_guids(select_index)
  local all_guids = base.get_item_guids(self, select_index)
  local has_tag_filter = self._filter_tags ~= nil and #self._filter_tags > 0
  local has_rank_filter = self._filter_ranks ~= nil and 0 < #self._filter_ranks
  local tag_set = {}
  for _, tag in ipairs(self._filter_tags or {}) do
    tag_set[tag] = true
  end
  local rank_set = {}
  for _, rank in ipairs(self._filter_ranks or {}) do
    rank_set[rank] = true
  end
  local item_id_order = {}
  local first_guid_by_item_id = {}
  local available_guids = {}
  for _, guid in ipairs(all_guids) do
    local item = self:get_item_by_guid(guid)
    if not is_null(item) then
      local match_tag = not has_tag_filter
      if has_tag_filter then
        for _, color_tag in ipairs(hair_dyeing_module:get_flower_filter_color_tags(item.ConfigId)) do
          if tag_set[color_tag] then
            match_tag = true
            break
          end
        end
      end
      local match_rank = not has_rank_filter
      if has_rank_filter then
        local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), item.ConfigId)
        match_rank = item_cfg and rank_set[item_cfg.rank] == true
      end
      if match_tag and match_rank then
        available_guids[guid] = true
        if first_guid_by_item_id[item.ConfigId] == nil then
          first_guid_by_item_id[item.ConfigId] = guid
          table.insert(item_id_order, item.ConfigId)
        end
      end
    end
  end
  self._display_item_id_order = self._display_item_id_order or {}
  local keep_display_order = #self._display_item_id_order == #item_id_order
  if keep_display_order then
    for _, item_id in ipairs(self._display_item_id_order) do
      if first_guid_by_item_id[item_id] == nil then
        keep_display_order = false
        break
      end
    end
  end
  if keep_display_order then
    item_id_order = self._display_item_id_order
  else
    self._display_item_id_order = item_id_order
  end
  self._display_guid_by_item_id = self._display_guid_by_item_id or {}
  local filtered = {}
  for _, item_id in ipairs(item_id_order) do
    local guid = self._selected_guid_by_item_id[item_id] or self._display_guid_by_item_id[item_id]
    if guid == nil or not available_guids[guid] then
      guid = first_guid_by_item_id[item_id]
    end
    self._display_guid_by_item_id[item_id] = guid
    table.insert(filtered, guid)
  end
  return filtered
end

return M
