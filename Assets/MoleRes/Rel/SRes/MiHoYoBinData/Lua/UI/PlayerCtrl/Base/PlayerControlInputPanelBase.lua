local M = G.Class("PlayerControlInputPanelBase", G.UIPanel)
local base = G.UIPanel
local ElementPool = require("UI/PlayerCtrl/Base/PlayerCtrlElementPool")
local default_element_cls = "UI/PlayerCtrl/Base/PlayerControlInputElementBase"

function M:init()
  base.init(self)
  self._can_show_long_pick = true
  self.is_fishing = false
  self._show_tool_bar_btn = false
  self._show_pick = false
  self.all_element = {}
  self._element_map = {}
  self._slot_cache = {}
  self._slot_registry = nil
  self._prev_ui_ctrl_mode = PlayerCtrlUIMode.Common
  self._prev_common_btns = 0
end

function M:on_create()
  base.on_create(self)
  self:init_all_element()
end

function M:on_enable()
  base.on_enable(self)
  for _, element in ipairs(self.all_element) do
    if element then
      if element.ui_ctrl_mode_active and not element.is_active then
        element:set_active(true)
      end
      element:refresh()
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  self:_deactivate_all_elements()
end

function M:on_destroy()
  self:recycle_all_elements()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:update(deltaTime)
  if not self.is_active then
    return
  end
  for _, panel in pairs(self.container) do
    if panel.is_active and panel.update then
      panel:update(deltaTime)
    end
  end
  if self._need_refresh then
    self:inner_refresh()
    self._need_refresh = false
  end
end

function M:set_first_sibling()
  self.trans:SetAsFirstSibling()
end

function M:set_last_sibling()
  self.trans:SetAsLastSibling()
end

function M:refresh()
  self._need_refresh = true
end

function M:init_all_element()
end

function M:update_shortcut_pressed_state(common_btns)
  for key, tip in pairs(self.all_element) do
    if tip and tip.update_shortcut_pressed_state and tip.is_active then
      tip:update_shortcut_pressed_state(common_btns)
    end
  end
  local CANCEL_ACTION_MASK = 128
  local cur_mode = player_controller_module:get_cur_ui_ctrl_mode()
  if cur_mode == PlayerCtrlUIMode.ThrowSnowBall then
    local was_down = self._prev_common_btns & CANCEL_ACTION_MASK == CANCEL_ACTION_MASK
    local is_down = common_btns & CANCEL_ACTION_MASK == CANCEL_ACTION_MASK
    if is_down and not was_down then
      EventCenter.Broadcast(EventID.OnCancelSnowBallThrow)
      EventCenter.Broadcast(EventID.ChangeUIControlMode, PlayerCtrlUIMode.Common)
    end
  end
  self._prev_common_btns = common_btns
end

function M:refresh_ui_ctrl_mode()
  local cur_mode = player_controller_module:get_cur_ui_ctrl_mode()
  if cur_mode ~= PlayerCtrlUIMode.Thaw then
    self._prev_ui_ctrl_mode = cur_mode
  end
  local keep_elements = self:_recycle_obsolete_elements()
  self:_load_elements_for_current_mode(keep_elements)
  for _, element in ipairs(self.all_element) do
    if element then
      element.ui_ctrl_mode_active = true
      if not element.is_active then
        element:set_active(true)
      end
      if element.refresh then
        element:refresh()
      end
    end
  end
  self:inner_refresh()
end

function M:inner_refresh()
end

function M:refresh_all_element()
  for key, tip in pairs(self.all_element) do
    if tip then
      tip:refresh()
    end
  end
end

function M:_init_slots()
  self._slot_cache = {}
  self._slot_registry = UIUtil.find_cmpt(self.trans, nil, typeof(SkeletonSlotRegistry))
end

function M:_get_slot(slot_id)
  if slot_id == nil then
    return nil
  end
  if self._slot_cache == nil then
    self._slot_cache = {}
  end
  if self._slot_cache[slot_id] then
    return self._slot_cache[slot_id]
  end
  if is_null(self._slot_registry) then
    return nil
  end
  local entry = self._slot_registry:GetSlot(slot_id)
  if entry then
    self._slot_cache[slot_id] = {
      trans = entry.target,
      slot_type = entry.slotType
    }
    return self._slot_cache[slot_id]
  end
  Logger.LogWarning("SkeletonSlotRegistry 中找不到插槽: " .. tostring(slot_id))
  return nil
end

function M:_place_element(element, slot_id)
  local slot = self:_get_slot(slot_id)
  if not slot then
    return
  end
  element.trans:SetParent(slot.trans, false)
  if slot.slot_type == 0 and InputManagerIns:is_touch() then
    element.rect_trans.anchorMin = Vector2.zero
    element.rect_trans.anchorMax = Vector2.one
    element.rect_trans.sizeDelta = Vector2.zero
    element.rect_trans.anchoredPosition = Vector2.zero
    element.trans:SetAsLastSibling()
  end
  if slot.slot_type == 1 then
    element.trans:SetAsLastSibling()
  end
end

function M:_resolve_platform_cfg(cfg, ctrl_mode)
  local group = cfg.platformPrefabs
  if is_null(group) then
    return nil
  end
  if ctrl_mode == ActionType.ControlModeType.TouchScreen then
    return group.touch
  elseif ctrl_mode == ActionType.ControlModeType.KeyboardWithMouse then
    return group.keyMouse
  elseif ctrl_mode == ActionType.ControlModeType.Joypad then
    return group.joypad
  end
  return nil
end

function M:auto_load_elements()
  self:_load_elements_for_current_mode()
  self:_on_all_loaded()
end

function M:_make_element_key(item_type, prefab_path, lua_cls)
  return tostring(item_type) .. "|" .. tostring(prefab_path) .. "|" .. tostring(lua_cls or "")
end

function M:_build_current_mode_entries()
  local ctrl_mode = player_controller_module:get_cur_ctrl_mode()
  local all_cfgs = PlayerControlConfig.GetUIItemCfgList()
  if is_null(all_cfgs) then
    return {}
  end
  local sorted_entries = {}
  for i = 0, all_cfgs.Count - 1 do
    local cfg = all_cfgs[i]
    if not is_null(cfg.itemHashId) and player_controller_module:is_ctrl_ui_item_active(cfg.itemHashId) then
      local plat_cfg = self:_resolve_platform_cfg(cfg, ctrl_mode)
      if plat_cfg and plat_cfg.enabled and string.is_valid(plat_cfg.prefabPath) then
        local lua_cls = string.is_valid(plat_cfg.luaClassPath) and plat_cfg.luaClassPath or default_element_cls
        table.insert(sorted_entries, {
          cfg = cfg,
          prefab_path = plat_cfg.prefabPath,
          lua_cls = lua_cls,
          slot_id = plat_cfg.slotId,
          sort_order = plat_cfg.sortOrder,
          linked_button = plat_cfg.linkedButton,
          icon_path = plat_cfg.iconPath,
          short_cut_config = cfg.overrideShortCut and cfg.shortCutConfig or nil,
          tutorial_ui_key = cfg.tutorialUIKey,
          use_virtual_button = plat_cfg.useVirtualButton,
          virtual_button_type = plat_cfg.virtualButtonType,
          virtual_combo_button_types = plat_cfg.virtualComboButtonTypes,
          key = self:_make_element_key(cfg.itemHashId, plat_cfg.prefabPath, lua_cls)
        })
      end
    end
  end
  table.sort(sorted_entries, function(a, b)
    return a.sort_order < b.sort_order
  end)
  return sorted_entries
end

function M:_recycle_one_element(element)
  if not element or not element._pool_prefab_path then
    return
  end
  if element.on_pool_recycle then
    element:on_pool_recycle()
  end
  if not_null(element._tutorial_marker_cache) then
    element._tutorial_marker_cache:ClearTutorialKey()
    element._tutorial_marker_cache = nil
  end
  element.ui_ctrl_mode_active = false
  if element.is_active then
    element:set_active(false)
  end
  table.removewhere(self.container, function(t)
    return t == element
  end)
  ElementPool:recycle(element._pool_prefab_path, element._pool_lua_cls, element)
end

function M:_recycle_obsolete_elements()
  local sorted_entries = self:_build_current_mode_entries()
  local need_keys = {}
  for _, entry in ipairs(sorted_entries) do
    need_keys[entry.key] = true
  end
  local keep_elements = {}
  for _, element in ipairs(self.all_element) do
    local key = self:_make_element_key(element.ctrl_mode_item_type, element._pool_prefab_path, element._pool_lua_cls)
    if need_keys[key] and keep_elements[key] == nil then
      keep_elements[key] = element
    else
      self:_recycle_one_element(element)
    end
  end
  return keep_elements
end

function M:_load_elements_for_current_mode(keep_elements)
  self.all_element = {}
  self._element_map = {}
  local sorted_entries = self:_build_current_mode_entries()
  for _, entry in ipairs(sorted_entries) do
    local cfg = entry.cfg
    local lua_cls = entry.lua_cls
    local slot_trans = self:_get_slot_trans(entry.slot_id)
    if is_null(slot_trans) then
      slot_trans = self.trans
    end
    if is_null(slot_trans) then
      Logger.LogError("PlayerControlInputPanelBase:_load_elements_for_current_mode slot_trans destroyed, slot_id=" .. tostring(entry.slot_id))
    else
      local element = keep_elements and keep_elements[entry.key] or nil
      if element and (is_null(element.trans) or is_null(element.game_obj)) then
        element = nil
      end
      if element == nil then
        element = ElementPool:get(entry.prefab_path, lua_cls)
      end
      if element then
        element.trans:SetParent(slot_trans, false)
        if not table.contains(self.container, element) then
          table.insert(self.container, element)
        end
        self:_place_element(element, entry.slot_id)
      else
        local proxy = self:get_prefab_load_proxy()
        local go = proxy:LoadPrefab(entry.prefab_path, slot_trans, true)
        if not_null(go) then
          go.name = cfg.nameEn
          element = self:add_panel(lua_cls, go.transform)
          element._pool_prefab_path = entry.prefab_path
          element._pool_lua_cls = lua_cls
          self:_place_element(element, entry.slot_id)
        end
      end
      if element then
        self:_register_element(element, cfg, entry)
      end
    end
  end
end

function M:_find_ui_item_cfg(item_type)
  local all_cfgs = PlayerControlConfig.GetUIItemCfgList()
  if is_null(all_cfgs) then
    return nil
  end
  for i = 0, all_cfgs.Count - 1 do
    local cfg = all_cfgs[i]
    if not is_null(cfg.itemHashId) and cfg.itemHashId == item_type then
      return cfg
    end
  end
  return nil
end

function M:_can_preload_element_on_platform()
  local runtime_platform = ApplicationUtil.GetTargetPlatform()
  return runtime_platform == CS.Proto.PlatformType.Pc or runtime_platform == CS.Proto.PlatformType.Android
end

function M:_preload_element(item_type)
  if not self:_can_preload_element_on_platform() then
    return
  end
  if self._element_map and self._element_map[item_type] then
    return
  end
  local cfg = self:_find_ui_item_cfg(item_type)
  if is_null(cfg) then
    return
  end
  local ctrl_mode = player_controller_module:get_cur_ctrl_mode()
  local plat_cfg = self:_resolve_platform_cfg(cfg, ctrl_mode)
  if not (plat_cfg and plat_cfg.enabled) or not string.is_valid(plat_cfg.prefabPath) then
    return
  end
  local lua_cls = string.is_valid(plat_cfg.luaClassPath) and plat_cfg.luaClassPath or default_element_cls
  local slot_trans = self:_get_slot_trans(plat_cfg.slotId)
  if is_null(slot_trans) then
    slot_trans = self.trans
  end
  if is_null(slot_trans) then
    return
  end
  local proxy = self:get_prefab_load_proxy()
  local go = proxy:LoadPrefab(plat_cfg.prefabPath, slot_trans, true)
  if is_null(go) then
    return
  end
  go.name = cfg.nameEn
  local element = self:add_panel(lua_cls, go.transform)
  if element then
    element._pool_prefab_path = plat_cfg.prefabPath
    element._pool_lua_cls = lua_cls
    self:_recycle_one_element(element)
  end
end

function M:_preload_elements(item_types)
  if item_types == nil then
    return
  end
  for _, item_type in ipairs(item_types) do
    self:_preload_element(item_type)
  end
end

function M:_get_slot_trans(slot_id)
  local slot = self:_get_slot(slot_id)
  return slot and slot.trans or self.trans
end

local function _virtual_button_config_changed(vb, new_type, new_combo)
  if is_null(vb) then
    return true
  end
  if vb.button ~= new_type then
    return true
  end
  local cur_combo = vb.comboButtons
  local cur_count = is_null(cur_combo) and 0 or cur_combo.Count
  local new_count = is_null(new_combo) and 0 or new_combo.Count
  if cur_count ~= new_count then
    return true
  end
  for i = 0, new_count - 1 do
    if cur_combo[i] ~= new_combo[i] then
      return true
    end
  end
  return false
end

function M:_register_element(element, cfg, entry)
  if entry.linked_button and entry.linked_button ~= 0 then
    element:set_linked_btn_type(entry.linked_button)
  end
  if not is_null(cfg.itemHashId) then
    element.ctrl_mode_item_type = cfg.itemHashId
  end
  element._cfg_icon_path = entry.icon_path
  if string.is_valid(entry.icon_path) and element.set_icon then
    element:set_icon(entry.icon_path)
  end
  if not is_null(entry.short_cut_config) and not_null(element._short_cut_info) then
    element._short_cut_info:Setup(entry.short_cut_config)
  end
  if entry.use_virtual_button then
    local vb = element._virtual_button
    if is_null(vb) then
      vb = UIUtil.find_cmpt(element.trans, nil, typeof(VirtualButton))
    end
    if not_null(vb) and _virtual_button_config_changed(vb, entry.virtual_button_type, entry.virtual_combo_button_types) then
      vb:ApplyConfig(entry.virtual_button_type, entry.virtual_combo_button_types)
    end
  end
  if entry.tutorial_ui_key and entry.tutorial_ui_key ~= 0 then
    local marker = element._tutorial_marker
    if is_null(marker) then
      marker = UIUtil.find_cmpt(element.trans, nil, typeof(MonoTutorialUIElementMarker))
    end
    if not_null(marker) then
      element._tutorial_marker_cache = marker
      marker:SetTutorialKey(entry.tutorial_ui_key)
    end
  end
  table.insert(self.all_element, element)
  if element.ctrl_mode_item_type then
    self._element_map[element.ctrl_mode_item_type] = element
  end
end

function M:_on_all_loaded()
  self._loading = false
  for _, element in ipairs(self.all_element) do
    if element then
      element.ui_ctrl_mode_active = true
    end
  end
  self:inner_refresh()
  self:refresh()
end

function M:recycle_all_elements()
  for _, element in ipairs(self.all_element) do
    self:_recycle_one_element(element)
  end
  self.all_element = {}
  self._element_map = {}
end

function M:_deactivate_all_elements()
  for _, element in ipairs(self.all_element) do
    if element and element.is_active then
      element:set_active(false)
    end
  end
end

function M:get_element(item_type)
  return self._element_map[item_type]
end

return M
