local M = G.Class("ColorPanel", G.UIPanel)
local base = G.UIPanel
local item_class_name = "UI/Appearance/AppearanceColorItem"
local region_item_class_name = "UI/Appearance/AppearanceColorRegionItem"
local filter_item_class_name = "UI/CommonUI/SearchFilter/CommonGroupedFilterToggleItem"

local function get_color_sys_of(color_block_id)
  local color_cfg = hair_dyeing_module:get_color_cfg_by_color_id(color_block_id)
  return color_cfg and color_cfg.tag or nil
end

local function get_all_hair_color_systems(hair_id, region_id, unlocked_color_block_ids)
  if hair_id == nil or hair_id <= 0 or not item_module:is_hair(hair_id) then
    return {}
  end
  local color_group_ids = hair_dyeing_module:get_color_group_ids_by_hair_region(hair_id, region_id)
  if is_null(color_group_ids) then
    return {}
  end
  local systems = {}
  local systems_by_tag = {}
  for i = 0, color_group_ids.Count - 1 do
    local color_cfg = hair_dyeing_module:get_color_cfg_by_color_group_id(color_group_ids[i])
    local tag = color_cfg and color_cfg.tag or nil
    if string.is_valid(tag) and systems_by_tag[tag] == nil then
      local system = {
        sys_id = tag,
        label = color_cfg.name,
        count = 0,
        color = hair_dyeing_module:get_display_color_by_color_cfg(color_cfg),
        icon_path = hair_dyeing_module:get_icon_path_by_color_cfg(color_cfg)
      }
      systems_by_tag[tag] = system
      table.insert(systems, system)
    end
  end
  for _, color_block_id in ipairs(unlocked_color_block_ids or {}) do
    local tag = get_color_sys_of(color_block_id)
    local system = tag and systems_by_tag[tag] or nil
    if system ~= nil then
      system.count = system.count + 1
    end
  end
  return systems
end

local FILTER_SYS_ALL_KEY = 0
local FILTER_ALL_LABEL_TEXT_ID = "Common_All"
local FILTER_COLOR_LABEL_TEXT_ID = "Bag_Tag_Title_Color"
local ANIM_TRIGGER = {
  tab_switch = "in",
  refresh = "refresh",
  filter_open = "open"
}

local function get_pointer_down_position()
  if Input.GetMouseButtonDown(0) then
    return Vector2(Input.mousePosition.x, Input.mousePosition.y)
  end
  if 0 < Input.touchCount then
    local touch = Input.GetTouch(0)
    if touch.phase == TouchPhase.Began then
      return Vector2(touch.position.x, touch.position.y)
    end
  end
  return nil
end

local function is_pointer_in_rect(screen_position, target)
  if screen_position == nil or is_null(target) then
    return false
  end
  local rect_trans = target.transform or target
  return RectTransformUtility.RectangleContainsScreenPoint(rect_trans, screen_position, UIManagerInstance.ui_camera)
end

function M:init()
  base.init(self)
  self._is_init = true
  self._tbl_items = nil
  self._tbl_regions = {}
  self._select_index = 0
  self._select_region = 1
  self._filter_sys_set = {}
  self._filter_items = nil
  self._display_color_ids = nil
  self._animator = nil
  self._enable_frame = 0
end

function M:on_create()
  base.on_create(self)
  self._animator = UIUtil.find_animator(self.trans)
  self:bind_callbacks()
end

function M:on_enable()
  base.on_enable(self)
  self._enable_frame = Time.frameCount
end

function M:on_disable()
  base.on_disable(self)
  self:_set_filter_open(false)
end

function M:update(delta_time)
  if base.update then
    base.update(self, delta_time)
  end
  if not self._is_filter_open or Time.frameCount <= (self._filter_open_frame or 0) then
    return
  end
  local screen_position = get_pointer_down_position()
  if screen_position ~= nil and not is_pointer_in_rect(screen_position, self._trans_filter_panel) and not is_pointer_in_rect(screen_position, self._btn_filter) then
    self:_set_filter_open(false)
  end
end

function M:register_events()
  base.register_events(self)
end

function M:refresh(outfit_id, style_id)
  self._select_region = 1
  self._filter_sys_set = {}
  self._color_block_ids = {}
  self._cur_style_id = 0
  if item_module:is_skin(style_id) then
    self:set_active(false)
    return
  end
  if 0 < style_id then
    self._cur_style_id = style_id
    self._is_eyebrow = item_module:is_eyebrow(style_id)
    local all_color_ids_dic = CsDyeingModuleUtil.GetHairAssetColorBlocks(self._cur_style_id)
    local all_color_block_ids = {}
    if all_color_ids_dic ~= nil then
      local all_color_ids_tb = dic_to_table(all_color_ids_dic)
      for _, ids_list in ipairs(all_color_ids_tb) do
        table.insert(all_color_block_ids, list_to_table(ids_list))
      end
    end
    for i = 1, #all_color_block_ids do
      local unlocked_color_ids = appearance_module:get_unlocked_color_ids_by_style_id(style_id, i)
      for _, color_id in ipairs(all_color_block_ids[i]) do
        if self._color_block_ids[i] == nil then
          self._color_block_ids[i] = {}
        end
        if table.contains(unlocked_color_ids, color_id) then
          table.insert(self._color_block_ids[i], color_id)
        end
      end
      local default_color_id = CsDyeingModuleUtil.GetHairAssetDefaultColorBlockByRegionId(style_id, i)
      local ids = self._color_block_ids[i]
      if ids ~= nil and default_color_id ~= nil and 0 < default_color_id then
        for idx, id in ipairs(ids) do
          if id == default_color_id then
            if 1 < idx then
              table.remove(ids, idx)
              table.insert(ids, 1, default_color_id)
            end
            break
          end
        end
      end
    end
  end
  if #self._color_block_ids <= 0 then
    self:set_active(false)
    return
  end
  local is_eyes = self._cur_style_id ~= 0 and item_module:is_eyes(self._cur_style_id)
  if is_eyes then
    local fixed = false
    for region_id, ids in ipairs(self._color_block_ids) do
      if 0 < #ids then
        local has_active = false
        for _, color_id in ipairs(ids) do
          if appearance_module:color_block_is_active(self._cur_style_id, region_id, color_id) then
            has_active = true
            break
          end
        end
        if not has_active and CsAppearanceManagerUtil.PreviewAppearanceColor(self._cur_style_id, region_id, ids[1]) then
          fixed = true
        end
      end
    end
    if fixed then
      CsAppearanceManagerUtil.SetEyebrowFollowColor(CsAppearanceManagerUtil.IsEyebrowFollowColor())
    end
  end
  self:_refresh_region(#self._color_block_ids, is_eyes)
  self:_refresh_color()
  self:_refresh_color_sys_filter()
  self:_refresh_filter_text()
  self:_set_filter_open(false)
  for i, cls in ipairs(self._tbl_regions) do
    cls:get_toggle():SetIsOnWithoutNotify(i == 1)
  end
end

function M:play_tab_switch_anim()
  self:_set_anim_trigger(ANIM_TRIGGER.tab_switch)
end

function M:_play_refresh_anim()
  if Time.frameCount == self._enable_frame then
    return
  end
  self:_set_anim_trigger(ANIM_TRIGGER.refresh)
end

function M:_set_anim_trigger(trigger)
  if is_null(self._animator) or not self._animator.gameObject.activeInHierarchy then
    return
  end
  for _, name in pairs(ANIM_TRIGGER) do
    self._animator:ResetTrigger(name)
  end
  self._animator:SetTrigger(trigger)
end

function M:_refresh_color()
  if self._tbl_items == nil then
    self._tbl_items = {}
  end
  if #self._color_block_ids <= 0 then
    return
  end
  self._select_index = 0
  self._tbl_instance_ids = {}
  self._display_color_ids = self:_get_display_color_ids(self._select_region)
  if not is_null(self._ui_state_group) then
    local is_empty = 0 >= #(self._color_block_ids[self._select_region] or {})
    self._ui_state_group:SetState(is_empty and 1 or 0)
  end
  local count = math.max(#self._display_color_ids, #self._tbl_items)
  if self._is_init then
    self._tbl_items = {}
    self._grid_scroller:Init(pack(self, M._refresh_item), count)
    self._is_init = false
  else
    self._grid_scroller:ReLoad(pack(self, M._refresh_item), count)
    self._grid_scroller:MoveTo(0)
  end
  if self._is_eyebrow then
    self._toggle_eyebrow_follow.isOn = false
  end
  UIUtil.set_active(self._trans_eyebrow_follow, false)
end

function M:refresh_items()
  if self._cur_style_id ~= 0 and not item_module:is_skin(self._cur_style_id) then
    self._grid_scroller:RefreshCurrent()
  end
end

function M:_refresh_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  self._tbl_instance_ids[index] = instance_id
  local cls = self._tbl_items[instance_id]
  if is_null(cls) then
    cls = self:add_panel(item_class_name, trans)
    self:bind_callback(cls:get_btn(), function()
      if self:showing_eyebrow_follow() then
        local popup = UIUtil.get_confirm_popup()
        popup:set_texts(UIUtil.get_text_by_id("Appearance_EyebrowColor_Tips"), UIUtil.get_text_by_id("Common_Accept"), UIUtil.get_text_by_id("Common_No"))
        popup:set_callbacks(function()
          self:_on_color_button_click(cls)
          self._toggle_eyebrow_follow.isOn = false
        end)
        popup:show()
      else
        self:_on_color_button_click(cls)
      end
    end)
    self._tbl_items[instance_id] = cls
  end
  local display_ids = self._display_color_ids or self._color_block_ids[self._select_region]
  if display_ids ~= nil and display_ids[index] ~= nil then
    local color_block_id = display_ids[index]
    cls:set_active(true)
    cls:refresh(color_block_id, index)
    if self._select_index == 0 and cls:is_color_active() then
      self._select_index = index
      cls:refresh_active_and_select_state()
    end
  else
    cls:set_active(false)
  end
end

function M:_is_preview_rainbow_base()
  for _, color_id in ipairs(self._color_block_ids[1] or {}) do
    if appearance_module:color_block_is_active(self._cur_style_id, 1, color_id) then
      local data = CsDyeingModuleUtil.GetColorBlockData(color_id)
      return not is_null(data) and data.replaceMaterial and string.is_valid(data.replaceMaterialPath)
    end
  end
  return false
end

function M:_on_color_button_click(cls)
  if self._select_region ~= 1 and item_module:is_hair(self._cur_style_id) and self:_is_preview_rainbow_base() then
    UIUtil.show_tips_by_text_id("HairDyeing_UI_Tips5")
    return
  end
  if self._select_index ~= cls:get_index() then
    self:_change_select_index(cls:get_index(), cls)
  end
  local is_refresh = false
  local is_hair_region1 = item_module:is_hair(self._cur_style_id) and self._select_region == 1
  if cls:is_color_active() and not is_hair_region1 then
    return
  end
  is_refresh = appearance_module:active_color_by_block_id(self._cur_style_id, self._select_region, cls:get_color_block_id())
  if is_refresh then
    self._grid_scroller:RefreshCurrent()
    self.holder:refresh_undo_and_redo_btn()
  end
end

function M:_refresh_region(region_count, is_eyes)
  UIUtil.set_active(self._trans_region, 1 < region_count)
  if region_count <= 1 then
    return
  end
  for i = 1, region_count do
    local cls = self._tbl_regions[i]
    if cls == nil then
      local go = i == 1 and self._obj_region_item or UIUtil.load_prefab_set_parent(self._obj_region_item, self._trans_region_parent)
      cls = self:add_panel(region_item_class_name, go.transform)
      self:bind_callback(cls:get_toggle(), function(is_on)
        if is_on then
          self._select_region = cls:get_index()
          self:_refresh_color_sys_filter()
          self:_refresh_color()
          self:_refresh_filter_text()
          self:_play_refresh_anim()
        end
      end)
      self._tbl_regions[i] = cls
    end
    cls:set_active(true)
    cls:refresh(i, is_eyes)
  end
  for i = region_count + 1, #self._tbl_regions do
    self._tbl_regions[i]:set_active(false)
  end
end

function M:refresh_select()
  if not self.is_active then
    return
  end
  for _, cls in pairs(self._tbl_items) do
    cls:refresh_active_and_select_state()
  end
end

function M:get_select_index()
  return self._select_index
end

function M:_change_select_index(new_index, new_cls)
  local instance_id = self._tbl_instance_ids[self._select_index]
  self._select_index = new_index
  if instance_id == nil then
    return
  end
  local last_cls = self._tbl_items[instance_id]
  if last_cls then
    last_cls:refresh_active_and_select_state()
  end
  new_cls:refresh_active_and_select_state()
end

function M:bind_callbacks()
  self:bind_callback(self._toggle_eyebrow_follow, function(is_on)
    CsAppearanceManagerUtil.SetEyebrowFollowColor(is_on)
    self:refresh_items()
  end)
  if self._btn_filter then
    self:bind_callback(self._btn_filter, pack(self, M._on_btn_filter))
  end
  self:_set_filter_open(false)
end

function M:_on_btn_filter()
  self:_set_filter_open(not self._is_filter_open)
end

function M:_set_filter_open(is_open)
  self._is_filter_open = is_open == true
  self._filter_open_frame = self._is_filter_open and Time.frameCount or 0
  if not is_null(self._trans_filter_panel) then
    UIUtil.set_active(self._trans_filter_panel, self._is_filter_open)
  end
  if self._is_filter_open then
    self:_reapply_filter_swatches()
    self:_set_anim_trigger(ANIM_TRIGGER.filter_open)
  end
  if not is_null(self._ui_state_group_filter) then
    self._ui_state_group_filter:SetState(self._is_filter_open and 1 or 0)
  end
end

function M:_reapply_filter_swatches()
  if self._filter_items == nil then
    return
  end
  for _, item in ipairs(self._filter_items) do
    if item ~= nil and item.reapply_swatch_color then
      item:reapply_swatch_color()
    end
  end
end

function M:get_cur_style_id()
  return self._cur_style_id
end

function M:get_cur_region_id()
  return self._select_region
end

function M:showing_eyebrow_follow()
  return false
end

function M:_build_filter_entries()
  local systems = get_all_hair_color_systems(self._cur_style_id, self._select_region, self._color_block_ids[self._select_region])
  local available_systems = {}
  for _, system in ipairs(systems) do
    available_systems[system.sys_id] = true
  end
  for sys_id in pairs(self._filter_sys_set) do
    if not available_systems[sys_id] then
      self._filter_sys_set[sys_id] = nil
    end
  end
  local is_all_on = next(self._filter_sys_set) == nil
  local all_unlocked_count = #(self._color_block_ids[self._select_region] or {})
  local entries = {
    {
      key = FILTER_SYS_ALL_KEY,
      label_text_id = FILTER_ALL_LABEL_TEXT_ID,
      count = all_unlocked_count,
      is_on = is_all_on,
      use_color_state = false
    }
  }
  for _, sys in ipairs(systems) do
    table.insert(entries, {
      key = sys.sys_id,
      label = sys.label,
      label_text_id = sys.label_text_id,
      count = sys.count,
      color = sys.color,
      swatch_icon_path = sys.icon_path,
      is_on = self._filter_sys_set[sys.sys_id] == true,
      use_color_state = true
    })
  end
  return entries
end

function M:_refresh_color_sys_filter()
  if self._filter_list_binder == nil then
    return
  end
  local entries = self:_build_filter_entries()
  if self._filter_items == nil then
    self._filter_items = {}
  end
  local max_num = math.max(#self._filter_items, #entries)
  for i = 1, max_num do
    local entry = entries[i]
    local item = self._filter_items[i]
    if item == nil and entry then
      local go = self._filter_list_binder:AddItem(0)
      item = self:add_panel(filter_item_class_name, go)
      self._filter_items[i] = item
    end
    if item then
      if entry then
        item:refresh({
          key = entry.key,
          label = entry.label,
          label_text_id = entry.label_text_id,
          count = entry.count,
          use_color_state = entry.use_color_state,
          color = entry.color,
          swatch_icon_path = entry.swatch_icon_path,
          is_on = entry.is_on,
          on_change = function(key, is_on)
            self:_on_filter_sys_changed(key, is_on)
          end
        })
      else
        item:set_active(false)
      end
    end
  end
end

function M:_on_filter_sys_changed(key, is_on)
  if key == FILTER_SYS_ALL_KEY then
    self._filter_sys_set = {}
  elseif is_on then
    self._filter_sys_set[key] = true
  else
    self._filter_sys_set[key] = nil
  end
  self:_refresh_color()
  self:_refresh_color_sys_filter()
  self:_refresh_filter_text()
end

function M:_refresh_filter_text()
  if is_null(self._txt_filter) then
    return
  end
  local selected_labels = {}
  for _, entry in ipairs(self:_build_filter_entries()) do
    if entry.key ~= FILTER_SYS_ALL_KEY and entry.is_on and string.is_valid(entry.label) then
      table.insert(selected_labels, entry.label)
    end
  end
  local filter_text = 0 < #selected_labels and table.concat(selected_labels, "、") or UIUtil.get_text_by_id(FILTER_ALL_LABEL_TEXT_ID)
  UIUtil.set_text(self._txt_filter, string.format("%s：%s", UIUtil.get_text_by_id(FILTER_COLOR_LABEL_TEXT_ID), filter_text))
end

function M:_get_display_color_ids(region)
  local ids = self._color_block_ids[region] or {}
  if next(self._filter_sys_set) == nil then
    return ids
  end
  local result = {}
  for _, id in ipairs(ids) do
    local sys = get_color_sys_of(id)
    if sys ~= nil and self._filter_sys_set[sys] then
      table.insert(result, id)
    end
  end
  return result
end

return M
