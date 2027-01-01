local M = G.Class("CommonFilterDialog", G.UIWindow)
local base = G.UIWindow
local EItemType = {
  SizeList = "SizeList",
  Text = "Text",
  TextCount = "TextCount",
  TextColorCount = "TextColorCount"
}
M.EItemType = EItemType
local item_prefab_paths = {
  [EItemType.SizeList] = "UI/CommonUI/Filter/FilterItem_SizeList",
  [EItemType.Text] = "UI/CommonUI/Filter/FilterItem_Text",
  [EItemType.TextCount] = "UI/CommonUI/Filter/FilterItem_TextCount",
  [EItemType.TextColorCount] = "UI/CommonUI/Filter/FilterItem_TextColorCount"
}

local function clone_selected(source)
  local selected = {}
  for group_key, group_selected in pairs(source or {}) do
    selected[group_key] = {}
    for item_key, is_on in pairs(group_selected) do
      if is_on == true then
        selected[group_key][item_key] = true
      end
    end
  end
  return selected
end

local function is_multi_select(group_data)
  if group_data.is_multi ~= nil then
    return group_data.is_multi == true
  end
  return group_data.item_type ~= EItemType.SizeList
end

local function set_text(txt, text, text_id)
  if is_null(txt) then
    return
  end
  if string.is_valid(text_id) then
    UIUtil.set_text_by_id(txt, text_id)
  else
    UIUtil.set_text(txt, text or "")
  end
end

local EItemState = {Single = 0, Multi = 1}

local function set_item_state(item_go, state)
  local state_group = item_go:GetComponentInChildren(typeof(UIStateChangeGroup), true)
  if not_null(state_group) then
    state_group:SetState(state)
  end
end

local function find_item_toggle(item_go)
  local cmpts = item_go:GetComponentsInChildren(typeof(ToggleEx), true)
  local fallback
  for i = 0, cmpts.Length - 1 do
    local tog = cmpts[i]
    if tog.gameObject.activeSelf then
      return tog
    end
    fallback = fallback or tog
  end
  return fallback
end

local function ensure_toggle_group(trans)
  local go = trans.gameObject
  local tog_group = go:GetComponent(typeof(ToggleGroupEx))
  if is_null(tog_group) then
    tog_group = go:AddComponent(typeof(ToggleGroupEx))
  end
  tog_group.allowSwitchOff = true
  return tog_group
end

local function ensure_text_width(txt)
  if is_null(txt) then
    return
  end
  local layout_type = typeof(CS.UnityEngine.UI.LayoutElement)
  local layout = txt.gameObject:GetComponent(layout_type)
  if is_null(layout) then
    layout = txt.gameObject:AddComponent(layout_type)
  end
  layout.flexibleWidth = 1
end

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CommonUI/Filter/CommonFilterDialog"
  self.config.type = EUIType.Dialog
  self._item_templates = {}
  self._groups = {}
  self._draft_selected = {}
end

function M:on_prepare()
  base.on_prepare(self)
  for item_type, path in pairs(item_prefab_paths) do
    self._prepare_loading_count = self._prepare_loading_count + 1
    self:load_prefab_async(path, function(go)
      self._item_templates[item_type] = go
      self._prepare_loading_count = self._prepare_loading_count - 1
    end, nil, false)
  end
end

function M:on_create()
  base.on_create(self)
  for _, go in pairs(self._item_templates) do
    go.transform:SetParent(self.trans, false)
  end
  self._trans_group_parent = self._obj_filter_group.transform.parent
  UIUtil.set_active(self._obj_filter_group, false)
  self:bind_close_btn(self._btn_close)
  self:bind_close_btn(self._btn_bg)
  self:bind_callback(self._btn_reset, pack(self, M._on_click_reset))
  self:bind_callback(self._btn_confirm, pack(self, M._on_click_confirm))
end

function M:on_enable()
  base.on_enable(self)
  local data = self:get_extra_data() or {}
  self._groups_data = data.groups or {}
  self._confirm_callback = data.on_confirm
  self._draft_selected = clone_selected(data.selected)
  if string.is_valid(data.title_text_id) then
    UIUtil.set_text_by_id(self._txt_title, data.title_text_id)
  end
  UIUtil.set_text_by_id(self._txt_reset, string.is_valid(data.reset_text_id) and data.reset_text_id or "Common_Btn_Cancel")
  UIUtil.set_text_by_id(self._txt_confirm, string.is_valid(data.confirm_text_id) and data.confirm_text_id or "Common_Btn_Confirm")
  self:_refresh_groups()
end

function M:_refresh_groups()
  self:_clear_groups()
  for _, group_data in ipairs(self._groups_data) do
    table.insert(self._groups, self:_create_group(group_data))
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_group_parent)
end

function M:_clear_groups()
  for _, group in ipairs(self._groups) do
    if not_null(group.go) then
      GameObject.Destroy(group.go)
    end
  end
  self._groups = {}
end

function M:_create_group(group_data)
  local go = GameObject.Instantiate(self._obj_filter_group, self._trans_group_parent)
  UIUtil.set_active(go, true)
  local group = UIUtil.get_mono_binder_field(go.transform)
  group.go = go
  group.key = group_data.key
  group.is_multi = is_multi_select(group_data)
  group.items = {}
  set_text(group._txt_title_root, group_data.title, group_data.title_text_id)
  self:_init_group_fold(group)
  local template = self._item_templates[group_data.item_type]
  if is_null(template) then
    Logger.LogError("CommonFilterDialog invalid item_type: " .. tostring(group_data.item_type))
    return group
  end
  local group_selected = self._draft_selected[group.key] or {}
  local item_state = group.is_multi and EItemState.Multi or EItemState.Single
  local tog_group = not group.is_multi and ensure_toggle_group(group._trans_root) or nil
  for _, item_data in ipairs(group_data.items or {}) do
    local item_go = GameObject.Instantiate(template, group._trans_root)
    UIUtil.set_active(item_go, true)
    local item = UIUtil.get_mono_binder_field(item_go.transform)
    item.key = item_data.key
    set_item_state(item_go, item_state)
    item.tog = find_item_toggle(item_go)
    self:_refresh_item(item, group_data.item_type, item_data)
    self:_setup_item_toggle(group, item, tog_group, group_selected)
    table.insert(group.items, item)
  end
  return group
end

function M:_setup_item_toggle(group, item, tog_group, group_selected)
  local tog = item.tog
  if is_null(tog) then
    return
  end
  tog.group = tog_group
  local is_on = group_selected[item.key] == true
  if is_on and not group.is_multi and group.has_selected then
    is_on = false
    group_selected[item.key] = nil
  end
  group.has_selected = group.has_selected or is_on
  tog:SetIsOnWithoutNotify(is_on)
  self:bind_callback(tog, function(on)
    self:_on_item_toggle(group, item, on)
  end)
end

function M:_init_group_fold(group)
  group.is_expand = true
  UIUtil.set_active(group._trans_root, true)
  if is_null(group._tog_fold) then
    return
  end
  group._tog_fold:SetIsOnWithoutNotify(false)
  self:bind_callback(group._tog_fold, function(is_on)
    self:_set_group_expand(group, not is_on)
  end)
end

function M:_set_group_expand(group, is_expand)
  group.is_expand = is_expand == true
  UIUtil.set_active(group._trans_root, group.is_expand)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_group_parent)
end

function M:_refresh_item(item, item_type, item_data)
  if item_type == EItemType.SizeList then
    self:_refresh_star(item._obj_item_star, item_data.star or item_data.key)
    return
  end
  set_text(item._txt, item_data.label, item_data.label_text_id)
  ensure_text_width(item._txt)
  if item_type == EItemType.Text then
    return
  end
  UIUtil.set_text(item._txt_num, tostring(item_data.count or 0))
  if item_type == EItemType.TextColorCount then
    if string.is_valid(item_data.icon_path) then
      UIUtil.set_image(item._img_icon, item_data.icon_path, self:get_load_proxy())
    end
    if item_data.color ~= nil then
      UIUtil.set_image_color(item._img_icon, item_data.color)
    end
  end
end

function M:_refresh_star(obj_star, star_count)
  local parent = obj_star.transform.parent
  for _ = 2, star_count or 1 do
    GameObject.Instantiate(obj_star, parent)
  end
end

function M:_on_item_toggle(group, item, is_on)
  self._draft_selected[group.key] = self._draft_selected[group.key] or {}
  self._draft_selected[group.key][item.key] = is_on or nil
end

function M:_on_click_reset()
  self._draft_selected = {}
  for _, group in ipairs(self._groups) do
    group.has_selected = false
    for _, item in ipairs(group.items) do
      if not_null(item.tog) then
        item.tog:SetIsOnWithoutNotify(false)
      end
    end
  end
end

function M:_on_click_confirm()
  if self._confirm_callback then
    self._confirm_callback(clone_selected(self._draft_selected))
  end
  self:close_self()
end

function M:on_destroy()
  self:_clear_groups()
  base.on_destroy(self)
end

return M
