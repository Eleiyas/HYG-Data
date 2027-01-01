local M = G.Class("HairDyeingExchangePanel", G.UIPanel)
local base = G.UIPanel
local color_sys_item_cls = "UI/HairDyeing/HairDyeingColorSysItem"
local color_item_cls = "UI/HairDyeing/HairDyeingColorItem"
local region_tog_item_cls = "UI/HairDyeing/HairDyeingExchangeRegionTogItem"
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local radiant_tab_key = "radiant"
local exchange_btn_transition_state = {normal = 0, disabled = 4}
local rainbow_confirm_title_text_id = "HairDyeing_Exchange_RainbowConfirmContent1"
local rainbow_confirm_content_text_id = "HairDyeing_Exchange_RainbowConfirmContent"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/HairDyeing/HairDyeingExchangePage"
  self._cur_dye_part = nil
  self._cur_sys_tag = nil
  self._cur_exchange_color = nil
  self._selection_by_dye_part = {}
  self._all_systems = nil
  self._sys_items = nil
  self._color_items = nil
  self._radiant_colors = nil
  self._radiant_items = nil
  self._suppress_color_click = false
  self._region_tog_items = nil
  self._coin_items = nil
  self._on_back = nil
  self._on_haircut = nil
  self._suppress_sys_click = false
  self._rainbow_limit_timer_co = nil
end

function M:on_create()
  local on_ready = self._add_panel_cb
  self._add_panel_cb = nil
  base.on_create(self)
  self:_init_region_tog_items()
  self:bind_callback(self._btn_exchange, pack(self, M._on_btn_exchange))
  self:bind_callback(self._btn_back, pack(self, M._on_btn_back))
  self:bind_callback(self._btn_help, pack(self, M._on_btn_help))
  self:bind_callback(self._btn_change_hair, pack(self, M._on_btn_change_hair))
  self:_init_coin_items()
  self:_update_state_group()
  self:_refresh_cost()
  if on_ready then
    on_ready(self)
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaChangePacket, pack(self, M._refresh_material_state))
  self:add_evt_listener(EventID.UpdateCoinData, pack(self, M._on_coin_changed))
  self:add_lua_listener(lua_event_module.event_type.on_hair_dye_color_owned_changed, pack(self, M._refresh_owned_state))
end

function M:on_enable()
  base.on_enable(self)
  if self._all_systems == nil then
    return
  end
  self:_refresh_exchange_data_keep_selection()
  self:_refresh_coin_items()
end

function M:on_disable()
  self:_stop_rainbow_limit_timer()
  base.on_disable(self)
end

function M:_stop_rainbow_limit_timer()
  if self._rainbow_limit_timer_co ~= nil then
    CsCoroutineManagerUtil.StopCoroutine(self._rainbow_limit_timer_co)
    self._rainbow_limit_timer_co = nil
  end
end

function M:_refresh_owned_state()
  self:_refresh_exchange_data_keep_selection()
end

function M:set_on_back(callback)
  self._on_back = callback
end

function M:set_on_haircut(callback)
  self._on_haircut = callback
end

function M:_reset_dye_session_state()
  self._selection_by_dye_part = {}
  self._cur_sys_tag = nil
  self._cur_exchange_color = nil
end

function M:clear_dye_session_state()
  self:_reset_dye_session_state()
  self:_refresh_cost()
end

function M:_cache_current_part_selection()
  if self._cur_dye_part == nil then
    return
  end
  self._selection_by_dye_part[self._cur_dye_part] = {
    sys_tag = self._cur_sys_tag,
    color_id = self._cur_exchange_color and self._cur_exchange_color.color_id or nil
  }
end

function M:_restore_current_part_selection()
  local selection = self._selection_by_dye_part[self._cur_dye_part]
  if self:_is_radiant_tab() then
    self._cur_sys_tag = nil
    self._cur_exchange_color = nil
    for _, data in ipairs(self._radiant_colors or {}) do
      if selection ~= nil and data.color_id == selection.color_id then
        self._cur_exchange_color = data
        break
      end
    end
    self:_cache_current_part_selection()
    return
  end
  local system = selection ~= nil and self:_get_system_by_tag(selection.sys_tag) or nil
  if system == nil then
    self._cur_sys_tag = nil
    self._cur_exchange_color = nil
    self:_cache_current_part_selection()
    return
  end
  self._cur_sys_tag = system.tag
  self._cur_exchange_color = nil
  for _, data in ipairs(system.colors or {}) do
    if selection.color_id ~= nil and data.color_id == selection.color_id then
      self._cur_exchange_color = data
      break
    end
  end
  self:_cache_current_part_selection()
end

function M:refresh_after_appearance()
  self._suppress_sys_click = true
  if hair_dyeing_module:get_cur_style_id() <= 0 then
    hair_dyeing_module:sync_cur_style_id_from_appearance()
  end
  if not (self._cur_dye_part ~= hair_dyeing_module.dye_part.region or hair_dyeing_module:has_gradient_region()) or self._cur_dye_part == radiant_tab_key and not hair_dyeing_module:is_current_style_dyeable() then
    self._cur_dye_part = hair_dyeing_module.dye_part.global
  end
  self:_refresh_region_tog_items()
  self:_refresh_exchange_data_keep_selection()
  self:_refresh_coin_items()
  self:_ensure_sys_group_allow_switch_off()
  self._suppress_sys_click = false
  self:apply_region_brightness_pulse()
end

function M:refresh(entry_data)
  self._suppress_sys_click = true
  self:_reset_dye_session_state()
  if hair_dyeing_module:get_cur_style_id() <= 0 then
    hair_dyeing_module:sync_cur_style_id_from_appearance()
  end
  self._cur_dye_part = hair_dyeing_module.dye_part.global
  self:_refresh_region_tog_items()
  self:_refresh_exchange_data()
  self:_cache_current_part_selection()
  self:_refresh_coin_items()
  self:_refresh_color_sys_list()
  self:_ensure_sys_group_allow_switch_off()
  self:_clear_auto_sys_selection()
  self:_refresh_color_list()
  self:_refresh_cost()
  self._suppress_sys_click = false
  self:apply_region_brightness_pulse()
end

function M:_ensure_sys_group_allow_switch_off()
  local first = self._sys_items and self._sys_items[1] or nil
  local tog = first and first._tog_item or nil
  if is_null(tog) or is_null(tog.group) then
    return
  end
  tog.group.allowSwitchOff = true
end

function M:_clear_auto_sys_selection()
  self._cur_sys_tag = nil
  self._cur_exchange_color = nil
  self:_cache_current_part_selection()
  for _, item in ipairs(self._sys_items or {}) do
    item:set_selected(false)
  end
end

function M:_init_coin_items()
  self._coin_items = self._coin_items or {}
  local coin_ids = self:_get_coin_item_ids()
  local parent = self._trans_coin_item.parent
  for i, coin_id in ipairs(coin_ids) do
    local trans = self._trans_coin_item
    if 1 < i then
      local go = UIUtil.load_prefab_set_parent(self._trans_coin_item.gameObject, parent)
      trans = go.transform
    end
    local is_fragment_reward = hair_dyeing_module:is_fragment_exchange_reward(coin_id)
    local item = self:add_panel(coin_item_view_cls, trans, {
      coin_id = coin_id,
      auto_update = true,
      show_detail = true,
      extra_events = {
        EventID.LuaChangePacket
      },
      on_add_click = is_fragment_reward and function()
        hair_dyeing_module:open_fragment_exchange_dialog()
      end or nil
    })
    item:set_show_add(is_fragment_reward)
    self._coin_items[i] = item
  end
  self._btn_help.transform:SetAsLastSibling()
end

function M:_get_coin_item_ids()
  return {
    hair_dyeing_module.currency.inspiration_active,
    hair_dyeing_module.currency.inspiration_paid,
    hair_dyeing_module.currency.rainbow_inspiration
  }
end

function M:_refresh_coin_items()
  for _, item in ipairs(self._coin_items or {}) do
    item:refresh()
  end
end

function M:_refresh_material_state()
  self:_refresh_coin_items()
  self:_refresh_cost()
end

function M:_on_coin_changed(virtual_item)
  if is_null(virtual_item) then
    return
  end
  for _, coin_id in ipairs(self:_get_coin_item_ids()) do
    if virtual_item.ConFigID == coin_id then
      self:_refresh_material_state()
      return
    end
  end
end

function M:_preview_cur_color()
  if self._cur_exchange_color == nil then
    return
  end
  hair_dyeing_module:preview_exchange_hair_color(self._cur_exchange_color.color_id, self:_get_cur_dye_part())
end

function M:_init_region_tog_items()
  self._region_tog_items = {
    self:_create_region_tog_item(self._tog_global_color, hair_dyeing_module.dye_part.global),
    self:_create_region_tog_item(self._tog_local_color, hair_dyeing_module.dye_part.region),
    self:_create_region_tog_item(self._tog_radiant_hair, radiant_tab_key)
  }
end

function M:_create_region_tog_item(toggle, dye_part)
  local item = self:add_panel(region_tog_item_cls, toggle.transform, {toggle = toggle})
  item:setup(dye_part, pack(self, M._on_region_selected))
  return item
end

function M:_refresh_region_tog_items()
  for _, item in ipairs(self._region_tog_items or {}) do
    item:refresh(item:get_dye_part() == self._cur_dye_part)
  end
end

function M:_on_region_selected(dye_part)
  if self._suppress_sys_click or dye_part == nil or dye_part == self._cur_dye_part then
    return
  end
  if dye_part == hair_dyeing_module.dye_part.region and not hair_dyeing_module:has_gradient_region() then
    UIUtil.show_tips_by_text_id("HairDyeing_UI_Tips1")
    self:_refresh_region_tog_items()
    return
  end
  if dye_part == radiant_tab_key and not hair_dyeing_module:is_current_style_dyeable() then
    UIUtil.show_tips_by_text_id("HairDyeing_Fail_NeedChangeHair")
    self:_refresh_region_tog_items()
    return
  end
  self:_cache_current_part_selection()
  self._cur_dye_part = dye_part
  hair_dyeing_module:report_before_dye(hair_dyeing_module.before_dye_action.switch_dye_part)
  self:_refresh_region_tog_items()
  self:_refresh_exchange_data_keep_selection()
  self:apply_region_brightness_pulse()
end

function M:apply_region_brightness_pulse()
  hair_dyeing_module:set_region_brightness_pulse(self:_get_cur_dye_part(), true)
end

function M:_refresh_color_sys_list()
  self._sys_items = self._sys_items or {}
  local parent = self._trans_color_sys_item.parent
  local max_num = math.max(#self._sys_items, #self._all_systems)
  for i = 1, max_num do
    local data = self._all_systems[i]
    local item = self._sys_items[i]
    if item == nil and data then
      local go = i == 1 and self._trans_color_sys_item.gameObject or UIUtil.load_prefab_set_parent(self._trans_color_sys_item.gameObject, parent)
      item = self:add_panel(color_sys_item_cls, go.transform)
      item:set_on_click(function(sys_tag, is_on)
        self:_on_sys_click(sys_tag, is_on)
      end)
      self._sys_items[i] = item
    end
    if item then
      if data then
        item:set_active(true)
        item:refresh({
          sys_id = data.tag,
          display_color = data.display_color,
          icon_path = data.icon_path,
          owned = false,
          selected = self._cur_sys_tag == data.tag
        })
      else
        item:set_active(false)
      end
    end
  end
end

function M:_on_sys_click(sys_tag, is_on)
  if self._suppress_sys_click then
    return
  end
  if not is_on then
    if self._cur_sys_tag == sys_tag then
      self._cur_sys_tag = nil
      self._cur_exchange_color = nil
      self:_cache_current_part_selection()
      self:_refresh_color_list()
      self:_preview_cur_color()
      self:_refresh_cost()
    end
    return
  end
  self._cur_sys_tag = sys_tag
  local system = self:_get_system_by_tag(sys_tag)
  self._cur_exchange_color = system and system.colors and system.colors[1] or nil
  self:_cache_current_part_selection()
  for _, item in ipairs(self._sys_items or {}) do
    item:set_selected(item:get_sys_id() == sys_tag)
  end
  self:_refresh_color_list()
  self:_preview_cur_color()
  self:_refresh_cost()
end

function M:_get_system_by_tag(sys_tag)
  for _, system in ipairs(self._all_systems or {}) do
    if system.tag == sys_tag then
      return system
    end
  end
  return nil
end

function M:_refresh_target_text()
  local system = self:_get_system_by_tag(self._cur_sys_tag)
  if system == nil or not string.is_valid(system.label) then
    return
  end
  UIUtil.set_text_by_id(self._txt_target, "HairDyeing_Exchange_SelectTargetColor", system.label)
end

function M:_get_cur_style_id()
  return hair_dyeing_module:get_cur_style_id()
end

function M:_is_radiant_tab()
  return self._cur_dye_part == radiant_tab_key
end

function M:_get_cur_dye_part()
  return self:_is_radiant_tab() and hair_dyeing_module.dye_part.global or self._cur_dye_part
end

function M:_get_region_id_for_color_filter()
  return self:_get_cur_dye_part() == hair_dyeing_module.dye_part.region and 2 or 1
end

function M:_is_exchange_color_unlocked(color_data)
  if color_data == nil then
    return false
  end
  return hair_dyeing_module:is_color_owned(self:_get_cur_style_id(), self:_get_cur_dye_part(), color_data.color_id)
end

function M:_refresh_exchange_data()
  local systems = hair_dyeing_module:get_exchange_color_systems(self:_get_cur_style_id(), self:_get_region_id_for_color_filter()) or {}
  self._all_systems = {}
  self._radiant_colors = {}
  local radiant_color_ids = {}
  for _, system in ipairs(systems) do
    local colors = {}
    for _, data in ipairs(system.colors or {}) do
      if data.exchange_type == hair_dyeing_module.exchange_inspiration_type.rainbow then
        if not radiant_color_ids[data.color_id] then
          radiant_color_ids[data.color_id] = true
          table.insert(self._radiant_colors, data)
        end
      else
        table.insert(colors, data)
      end
    end
    if not self:_is_radiant_tab() and 0 < #colors then
      table.insert(self._all_systems, {
        tag = system.tag,
        label = system.label,
        display_color = system.display_color,
        icon_path = system.icon_path,
        sort = system.sort,
        colors = colors
      })
    end
  end
  table.sort(self._radiant_colors, function(first, second)
    if (first.sort or 0) ~= (second.sort or 0) then
      return (first.sort or 0) < (second.sort or 0)
    end
    return first.color_id < second.color_id
  end)
end

function M:_refresh_exchange_data_keep_selection()
  local was_suppress_sys_click = self._suppress_sys_click
  self._suppress_sys_click = true
  self:_refresh_exchange_data()
  self:_restore_current_part_selection()
  self:_refresh_color_sys_list()
  self:_refresh_color_list()
  self:_refresh_cost()
  self:_preview_cur_color()
  self._suppress_sys_click = was_suppress_sys_click
end

function M:_get_cur_colors()
  if self:_is_radiant_tab() then
    return self._radiant_colors or {}
  end
  local system = self:_get_system_by_tag(self._cur_sys_tag)
  return system and system.colors or {}
end

function M:_refresh_color_list()
  self._suppress_color_click = true
  self:_update_state_group()
  self:_refresh_target_text()
  local is_radiant = self:_is_radiant_tab()
  local colors = self:_get_cur_colors()
  self._color_items = self:_refresh_color_items(self._trans_color_item, self._color_items, not is_radiant and colors or {})
  self._radiant_items = self:_refresh_color_items(self._trans_item_radiant, self._radiant_items, is_radiant and colors or {})
  self:_refresh_rainbow_limit()
  self._suppress_color_click = false
end

function M:_refresh_color_items(template, items, colors)
  items = items or {}
  if #colors == 0 and #items == 0 then
    UIUtil.set_active(template, false)
  end
  local parent = template.parent
  local max_num = math.max(#items, #colors)
  for i = 1, max_num do
    local data = colors[i]
    local item = items[i]
    if item == nil and data then
      local go = i == 1 and template.gameObject or UIUtil.load_prefab_set_parent(template.gameObject, parent)
      item = self:add_panel(color_item_cls, go.transform)
      item:set_on_click(function(color_id)
        self:_on_color_click(color_id)
      end)
      if not_null(item._tog_item) and not_null(item._tog_item.group) then
        item._tog_item.group.allowSwitchOff = true
      end
      items[i] = item
    end
    if item then
      if data then
        item:set_active(true)
        item:refresh({
          color_id = data.color_id,
          owned = self:_is_exchange_color_unlocked(data),
          selected = self._cur_exchange_color ~= nil and self._cur_exchange_color.color_id == data.color_id
        })
      else
        item:set_active(false)
      end
    end
  end
  return items
end

function M:_update_state_group()
  local state = self:_is_radiant_tab() and 2 or self._cur_sys_tag ~= nil and 1 or 0
  self._ui_state_group:SetState(state)
  self:_refresh_exchange_btn_state()
end

function M:_on_color_click(color_id)
  if self._suppress_color_click then
    return
  end
  local selected_color
  for _, data in ipairs(self:_get_cur_colors()) do
    if data.color_id == color_id then
      selected_color = data
      break
    end
  end
  if selected_color == nil then
    return
  end
  self._cur_exchange_color = selected_color
  self:_cache_current_part_selection()
  local items = self:_is_radiant_tab() and self._radiant_items or self._color_items
  for _, item in ipairs(items or {}) do
    item:set_selected(item:get_color_id() == color_id)
  end
  self:_preview_cur_color()
  self:_refresh_cost()
end

function M:_refresh_cost()
  local material_id = self:_get_cur_material_id()
  if material_id and 0 < material_id then
    item_module:set_item_icon(self._img_icon_coin, material_id, nil, nil, self:get_load_proxy())
  end
  local cost = self:_get_cur_cost()
  local owned = material_id and hair_dyeing_module:get_material_num(material_id) or 0
  local cost_text = cost > owned and string.format("<style=TextWarning_Light>%d</style>", cost) or tostring(cost)
  UIUtil.set_text(self._txt_cost_num, cost_text)
  self:_refresh_exchange_btn_state()
end

function M:_refresh_exchange_btn_state()
  local has_selected_color = self._cur_exchange_color ~= nil
  local is_owned = has_selected_color and self:_is_exchange_color_unlocked(self._cur_exchange_color) == true
  UIUtil.set_active(self._btn_exchange, has_selected_color and not is_owned)
  UIUtil.set_active(self._trans_owned, is_owned)
  local is_material_enough = has_selected_color and self:_is_material_enough()
  if not is_null(self._img_bg_mask) then
    UIUtil.set_active(self._img_bg_mask, has_selected_color and not is_owned and not is_material_enough)
  end
  if not has_selected_color or is_owned or is_null(self._ui_transition_btn) then
    return
  end
  local state = is_material_enough and exchange_btn_transition_state.normal or exchange_btn_transition_state.disabled
  self._ui_transition_btn:SetState(state)
end

function M:_refresh_rainbow_limit()
  self:_stop_rainbow_limit_timer()
  if not self:_is_radiant_tab() then
    return
  end
  local refresh_delay
  for i, data in ipairs(self._radiant_colors or {}) do
    local remain_seconds = self:_is_exchange_color_unlocked(data) and 0 or hair_dyeing_module:get_rainbow_exchange_remain_seconds(data.color_id)
    local item = self._radiant_items and self._radiant_items[i] or nil
    if item ~= nil then
      item:refresh_countdown(remain_seconds)
    end
    if 0 < remain_seconds then
      local interval = 86400 <= remain_seconds and 3600 or 60
      local delay = math.min(remain_seconds, remain_seconds % interval + 1)
      refresh_delay = refresh_delay and math.min(refresh_delay, delay) or delay
    end
  end
  if refresh_delay == nil then
    return
  end
  self._rainbow_limit_timer_co = CsCoroutineManagerUtil.Invoke(refresh_delay + 0.1, function()
    self._rainbow_limit_timer_co = nil
    if not is_null(self.game_obj) and self.is_active then
      self:_refresh_exchange_data_keep_selection()
    end
  end)
end

function M:_get_cur_cost()
  if self._cur_exchange_color == nil then
    return 0
  end
  return self._cur_exchange_color.cost_num or 0
end

function M:_get_cur_material_id()
  if self._cur_exchange_color == nil then
    return nil
  end
  return self._cur_exchange_color.cost_item_id
end

function M:_is_material_enough()
  local material_id = self:_get_cur_material_id()
  if material_id == nil or material_id <= 0 then
    return false
  end
  return hair_dyeing_module:is_material_enough(material_id, self:_get_cur_cost())
end

function M:_on_btn_exchange()
  if not hair_dyeing_module:is_current_style_dyeable() then
    hair_dyeing_module:show_cannot_dye_prompt(self._on_haircut)
    return
  end
  if self._cur_exchange_color == nil then
    UIUtil.show_tips_by_text_id("HairDyeing_Exchange_SelectColor")
    return
  end
  if self:_is_exchange_color_unlocked(self._cur_exchange_color) then
    return
  end
  if not self:_is_material_enough() then
    local material_id = self:_get_cur_material_id()
    local fragment_cfg = hair_dyeing_module:get_fragment_exchange_config()
    if fragment_cfg ~= nil and material_id == fragment_cfg.reward_item_id and hair_dyeing_module:get_material_num(fragment_cfg.cost_item_id) > 0 then
      hair_dyeing_module:open_fragment_exchange_dialog()
      return
    end
    local material_name = material_id and item_module:get_item_name_by_id(material_id) or ""
    UIUtil.show_tips_by_text_id("HairDyeing_Exchange_NotEnough1", material_name)
    return
  end
  local color_cfg = self._cur_exchange_color.color_cfg
  local req_data = {
    style_id = self:_get_cur_style_id(),
    dye_part = self:_get_cur_dye_part(),
    region = self:_get_region_id_for_color_filter(),
    color_id = self._cur_exchange_color.color_id,
    color_cfg_id = color_cfg and color_cfg.color or 0,
    inspiration_item_id = self:_get_cur_material_id(),
    inspiration_item_count = self:_get_cur_cost(),
    exchange_type = self._cur_exchange_color.exchange_type
  }
  if self:_need_rainbow_exchange_confirm(req_data) then
    self:_show_rainbow_exchange_confirm(req_data)
    return
  end
  self:_request_exchange(req_data)
end

function M:_need_rainbow_exchange_confirm(req_data)
  if req_data == nil then
    return false
  end
  return req_data.exchange_type == hair_dyeing_module.exchange_inspiration_type.rainbow or req_data.inspiration_item_id == hair_dyeing_module.currency.rainbow_inspiration
end

function M:_show_rainbow_exchange_confirm(req_data)
  local material_name = req_data.inspiration_item_id and item_module:get_item_name_by_id(req_data.inspiration_item_id) or ""
  local popup = UIUtil.get_confirm_popup()
  popup:set_texts(UIUtil.get_text_by_id(rainbow_confirm_content_text_id, material_name), UIUtil.get_text_by_id("Common_Confirm"), UIUtil.get_text_by_id("Common_Cancel"), UIUtil.get_text_by_id(rainbow_confirm_title_text_id))
  popup:set_callbacks(function()
    if is_null(self.game_obj) then
      return
    end
    if hair_dyeing_module:is_color_owned(req_data.style_id, req_data.dye_part, req_data.color_id) then
      self:_refresh_exchange_data_keep_selection()
      return
    end
    if hair_dyeing_module:get_rainbow_exchange_remain_seconds(req_data.color_id) == 0 then
      self:_refresh_exchange_data_keep_selection()
      return
    end
    if not hair_dyeing_module:is_material_enough(req_data.inspiration_item_id, req_data.inspiration_item_count) then
      UIUtil.show_tips_by_text_id("HairDyeing_Exchange_NotEnough1", material_name)
      return
    end
    self:_request_exchange(req_data)
  end)
  popup:show()
end

function M:_request_exchange(req_data)
  hair_dyeing_module:request_exchange_hair_color(req_data, function(rsp)
    if rsp ~= nil and rsp.Retcode ~= 0 and not is_null(self.game_obj) then
      self:_refresh_exchange_data_keep_selection()
    end
  end)
end

function M:_on_btn_back()
  if self._on_back then
    self._on_back()
  end
end

function M:_on_btn_change_hair()
  hair_dyeing_module:report_before_dye(hair_dyeing_module.before_dye_action.click_haircut)
  if self._on_haircut then
    self._on_haircut()
    return
  end
  appearance_module:open_appearance_page_with_preset({
    type = appearance_module.tab_type.dress,
    preset_attrib_type = appearance_module.appearance_attrib_type.hair_style,
    from_hair_dyeing = true
  })
end

function M:_on_btn_help()
  hair_dyeing_module:open_help_dialog()
end

return M
