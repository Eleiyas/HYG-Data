local M = G.Class("MuseumLivingthingShowEditorItem", G.UIPanel)
local base = G.UIPanel
local item_v2_panel_cls = "UI/Item/ItemV2Panel"
local replace_dialog_cls = "UI/Museum/LivingthingReplaceDialog"

function M:init()
  base.init(self)
  self._config_id = nil
  self._on_click = nil
  self._on_checkbox_click = nil
  self._is_exhibited = false
  self._stars = {}
  self._bag_creatures = nil
  self._is_variant = false
  self._star_level = 0
  self._size_scale = 0
end

function M:on_create()
  base.on_create(self)
  if not_null(self._obj_item) then
    self._item_panel = self:add_panel(item_v2_panel_cls, self._obj_item.transform)
  end
  if not_null(self._checkbox_dark) then
    self._toggle_exhibit = self._checkbox_dark:GetComponent(typeof(ToggleEx))
    self:bind_callback(self._toggle_exhibit, pack(self, M._on_checkbox_changed))
  end
  if not_null(self._tog_item) then
    self:bind_callback(self._tog_item, pack(self, M._on_tog_item_changed))
  end
  self:bind_callback(self._btn_switch, pack(self, M._on_btn_switch_click))
end

function M:_on_tog_item_changed(is_on)
  if self._on_click then
    self._on_click(self._config_id, is_on == true)
  end
end

function M:set_select(is_select)
  is_select = is_select == true
  if not_null(self._tog_item) then
    self._tog_item:SetIsOnWithoutNotify(is_select)
  end
  UIUtil.set_active(self._trans_arrow, is_select)
end

function M:_on_checkbox_changed()
  self:_set_checkbox(self._is_exhibited)
  if self._on_checkbox_click then
    self._on_checkbox_click(self._config_id)
  end
end

function M:_set_checkbox(is_on)
  if is_null(self._toggle_exhibit) then
    return
  end
  self._toggle_exhibit:SetIsOnWithoutNotify(is_on == true)
end

function M:refresh(item_data)
  self._config_id = item_data.config_id
  self._on_click = item_data.on_click
  self._on_checkbox_click = item_data.on_checkbox_click
  self._star_level = item_data.star_level or 0
  self._is_variant = item_data.is_variant == true
  self._size_scale = item_data.size_scale or 0
  self._bag_creatures = item_data.bag_creatures
  if self._item_panel then
    self._item_panel:set_item_data(self._config_id, 1)
    self._item_panel:set_lustrous(self._is_variant)
  end
  local item_cfg = item_data.item_cfg
  UIUtil.set_text(self._txt_item_name, not is_null(item_cfg) and item_cfg.name or "")
  self:_refresh_stars(self._star_level)
  self:_refresh_switch_entry()
  self:set_exhibit_state(item_data.is_exhibited, item_data.area_name)
  self:set_select(false)
end

function M:_refresh_switch_entry()
  local has_switchable = false
  for _, bag_info in ipairs(self._bag_creatures or {}) do
    if bag_info.is_variant ~= self._is_variant or bag_info.star_level ~= self._star_level or bag_info.size_scale > self._size_scale then
      has_switchable = true
      break
    end
  end
  self._ui_state_replace:SetState(has_switchable and 0 or 1)
end

function M:_on_btn_switch_click()
  UIManagerInstance:open(replace_dialog_cls, {
    config_id = self._config_id,
    is_variant = self._is_variant,
    star_level = self._star_level,
    size_scale = self._size_scale,
    bag_creatures = self._bag_creatures,
    align_target = self._trans_icon
  })
end

function M:set_exhibit_state(is_exhibited, area_name)
  self._is_exhibited = is_exhibited == true
  self:_set_checkbox(self._is_exhibited)
  local show_area = string.is_valid(area_name)
  UIUtil.set_active(self._trans_item_area, show_area)
  if show_area then
    UIUtil.set_text(self._txt_item_area, area_name)
  end
end

function M:_refresh_stars(star_level)
  if is_null(self._item_star) then
    return
  end
  UIUtil.set_active(self._item_star, false)
  local star_parent = self._item_star.transform.parent
  for i = 1, star_level do
    if i > #self._stars then
      table.insert(self._stars, UIUtil.load_prefab_set_parent(self._item_star, star_parent))
    end
    UIUtil.set_active(self._stars[i], true)
  end
  for i = star_level + 1, #self._stars do
    UIUtil.set_active(self._stars[i], false)
  end
end

function M:get_config_id()
  return self._config_id
end

return M
