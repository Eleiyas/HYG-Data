local M = G.Class("ThemeSeasonNpcImpressionHallPage", G.UIWindow)
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local npc_panel_cls = "UI/ThemeSeason/NpcImpressionHallPanel"
local npc_tab_cls = "UI/ThemeSeason/NpcImpressionHallNpcTab"
local sphere_land_stage_cls = "UI/ThemeSeason/Stage/SphereLandStage"
local TAB_GRADUATION = "graduation"
local STAGE_HIDE_NODE_PATHS = {
  "safearea/left",
  "TopBar"
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/BattlePass/NpcImpressionHallPage1.0"
  self.config.type = EUIType.Page
  self.config.scene_prefab_path = ""
  self.config.wait_previous_window_hide_until_show = true
  self._tab_items = {}
  self._selected_npc_index = 0
  self._npc_list = {}
  self._npc_panel = nil
  self._stage = nil
  self._is_graduation_tab = false
  self._coin_view_01 = nil
  self._coin_view_02 = nil
  self._stage_hide_canvas_groups = nil
  self._trans_npc_impression_hall_panel = nil
  self._list_iem = nil
  self._tog_exchange = nil
  self._ui_state_group_can_get_tips = nil
  self._btn_coin_item_01 = nil
  self._btn_coin_item_02 = nil
  self._btn_info_dark = nil
  self._btn_close_normal = nil
end

function M:on_create()
  base.on_create(self)
  self._stage = G.New(sphere_land_stage_cls, self)
  self:_create_npc_panel()
  self:_create_coin_views()
  self:_bind_callbacks()
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.on_theme_season_data_changed, pack(self, M.refresh))
  self:add_lua_listener(lua_event_module.event_type.on_theme_bp_purchased, pack(self, M.refresh))
  self:add_lua_listener(lua_event_module.event_type.on_npc_goods_exchanged, pack(self, M._on_npc_goods_exchanged))
  self:add_evt_listener(EventID.UpdateCoinData, pack(self, M._refresh_tabs_red_point))
  self:add_evt_listener(EventID.RemoteSaveDataChanged, pack(self, M._refresh_tabs_red_point))
end

function M:on_open()
  base.on_open(self)
  theme_season_module:report_page_reach(theme_season_module.REPORT_PAGE_ID.NPC_IMPRESSION_HALL)
  self._selected_npc_index = 0
  local extra = self:get_extra_data()
  self._is_graduation_tab = extra ~= nil and extra.tab == TAB_GRADUATION
  self:_sync_coin_ids()
  if self._npc_panel then
    self._npc_panel:clear_selection_memory()
  end
end

function M:on_enable()
  base.on_enable(self)
  if self._stage then
    self._stage:enter()
    theme_season_module:set_active_exchange_stage(self._stage)
    if theme_season_module:is_npc_bonus_performing() then
      return
    end
    self._stage:resume()
  end
  self:_set_stage_frame_hidden(false)
  self:refresh()
  theme_season_module:try_show_season_expired_popup()
end

function M:on_disable()
  if self._stage then
    theme_season_module:clear_active_exchange_stage(self._stage)
    if not theme_season_module:is_npc_bonus_performing() then
      self._stage:suspend()
    end
  end
  base.on_disable(self)
end

function M:play_exit_anim()
  if self._npc_panel and self._npc_panel.is_active then
    self._npc_panel:play_exit_anims()
  end
  base.play_exit_anim(self)
end

function M:on_close()
  if self._stage then
    theme_season_module:abort_npc_bonus_perform()
    theme_season_module:clear_active_exchange_stage(self._stage)
    self._stage:dispose()
  end
  base.on_close(self)
end

function M:on_destroy()
  if self._stage then
    self._stage:unload()
    self._stage = nil
  end
  self._tab_items = {}
  self._npc_panel = nil
  self._coin_view_01 = nil
  self._coin_view_02 = nil
  self._stage_hide_canvas_groups = nil
  base.on_destroy(self)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
end

function M:play_stage_hide(on_end)
  local panel = self._npc_panel
  if panel and panel.is_active then
    panel:play_exit_anims()
  end
  
  local function finish()
    self:_set_stage_frame_hidden(true)
    if panel and panel.is_active then
      panel:set_perform_hidden(true)
    end
    if on_end then
      on_end()
    end
  end
  
  if self._has_binder then
    self.binder:PlayExitAnim(finish)
  else
    finish()
  end
end

function M:play_stage_show(on_end)
  self:_set_stage_frame_hidden(false)
  if self._has_binder then
    self.binder:PlayEnterAnim(nil)
  end
  if self._npc_panel and self._npc_panel.is_active then
    self._npc_panel:set_perform_hidden(false)
    self._npc_panel:replay_enter_anims()
  end
  if on_end then
    on_end()
  end
end

function M:_set_stage_frame_hidden(hidden)
  for _, canvas_group in ipairs(self:_get_stage_hide_canvas_groups()) do
    if not_null(canvas_group) then
      canvas_group.alpha = hidden and 0 or 1
      canvas_group.blocksRaycasts = not hidden
    end
  end
end

function M:_get_stage_hide_canvas_groups()
  if self._stage_hide_canvas_groups then
    return self._stage_hide_canvas_groups
  end
  local result = {}
  if is_null(self.trans) then
    return result
  end
  for _, path in ipairs(STAGE_HIDE_NODE_PATHS) do
    local node = self.trans:Find(path)
    if not_null(node) then
      local canvas_group = node:GetComponent(typeof(CanvasGroup))
      if is_null(canvas_group) then
        canvas_group = node.gameObject:AddComponent(typeof(CanvasGroup))
      end
      result[#result + 1] = canvas_group
    end
  end
  self._stage_hide_canvas_groups = result
  return result
end

function M:_create_npc_panel()
  if not_null(self._trans_npc_impression_hall_panel) then
    self._npc_panel = self:add_panel(npc_panel_cls, self._trans_npc_impression_hall_panel)
    if self._npc_panel and self._stage then
      self._npc_panel:set_stage(self._stage)
    end
  end
end

function M:_sync_coin_ids()
  local season_cfg = theme_season_module:get_cur_season_cfg()
  local coin_id_1 = season_cfg and season_cfg.token1 or 0
  local coin_id_2 = season_cfg and season_cfg.token2 or 0
  if self._coin_view_01 and 0 < coin_id_1 then
    self._coin_view_01:set_coin_id(coin_id_1)
  end
  if self._coin_view_02 and 0 < coin_id_2 then
    self._coin_view_02:set_coin_id(coin_id_2)
  end
end

function M:_create_coin_views()
  local season_cfg = theme_season_module:get_cur_season_cfg()
  local coin_id_1 = season_cfg and season_cfg.token1 or 0
  local coin_id_2 = season_cfg and season_cfg.token2 or 0
  if not_null(self._btn_coin_item_01) and 0 < coin_id_1 then
    self._coin_view_01 = self:add_panel(coin_item_view_cls, self._btn_coin_item_01.transform, {
      coin_id = coin_id_1,
      auto_update = true,
      show_detail = true
    })
    self._coin_view_01:set_show_add(false)
  end
  if not_null(self._btn_coin_item_02) and 0 < coin_id_2 then
    self._coin_view_02 = self:add_panel(coin_item_view_cls, self._btn_coin_item_02.transform, {
      coin_id = coin_id_2,
      auto_update = true,
      show_detail = true
    })
    self._coin_view_02:set_show_add(false)
  end
end

function M:_refresh_coin_visibility()
  if not_null(self._btn_coin_item_01) then
    UIUtil.set_active(self._btn_coin_item_01.transform, not self._is_graduation_tab)
  end
  if not_null(self._btn_coin_item_02) then
    UIUtil.set_active(self._btn_coin_item_02.transform, self._is_graduation_tab)
  end
end

function M:_bind_callbacks()
  self:bind_close_btn(self._btn_close_normal)
  if not_null(self._btn_info_dark) then
    self:bind_callback(self._btn_info_dark, pack(self, M._on_btn_info_click))
  end
  if not_null(self._tog_exchange) then
    self:bind_callback(self._tog_exchange, pack(self, M._on_exchange_tab_toggle_changed))
  end
end

function M:_on_btn_info_click()
  if theme_season_module:try_block_theme_season_with_tip() then
    return
  end
  local season_cfg = theme_season_module:get_cur_season_cfg()
  local intro_id = season_cfg and season_cfg.introductionid or 0
  if 0 < intro_id then
    common_ui_module:show_introduction_dialog(intro_id)
  end
end

function M:refresh()
  theme_season_module:update_season_time_state()
  self._npc_list = self:_get_npc_list()
  self:_refresh_tabs()
  self:_refresh_coin_visibility()
  if self._is_graduation_tab then
    self:_ensure_stage_star()
    self:_refresh_graduation_content()
    self:_sync_tab_visuals()
    return
  end
  if self._selected_npc_index >= 1 and self._selected_npc_index <= #self._npc_list then
    self:_refresh_npc_content()
  else
    self:_select_default_npc()
  end
end

function M:_refresh_tabs()
  local npcs = self._npc_list
  for i = 1, #npcs do
    local npc = npcs[i]
    local tab = self._tab_items[i]
    if tab == nil then
      tab = self:_create_tab_item(i)
      self._tab_items[i] = tab
    end
    if tab then
      tab:refresh(npc, i)
      tab:set_active(true)
    end
  end
  for i = #npcs + 1, #self._tab_items do
    local tab = self._tab_items[i]
    if tab then
      tab:set_active(false)
    end
  end
  if not_null(self._tog_exchange) then
    self._tog_exchange.transform:SetAsLastSibling()
  end
  self:_refresh_exchange_tab_tips()
end

function M:_refresh_tabs_red_point()
  for i = 1, #self._npc_list do
    local tab = self._tab_items[i]
    if tab then
      tab:refresh_red_point()
    end
  end
  self:_refresh_exchange_tab_tips()
end

function M:_refresh_exchange_tab_tips()
  if is_null(self._ui_state_group_can_get_tips) then
    return
  end
  self._ui_state_group_can_get_tips:SetState(theme_season_module:has_graduation_exchangeable() and 1 or 0)
end

function M:_create_tab_item(index)
  if is_null(self._list_iem) then
    return nil
  end
  local obj = self._list_iem:AddItem(0)
  if is_null(obj) then
    return nil
  end
  local tab = self:add_panel(npc_tab_cls, obj)
  if tab == nil then
    return nil
  end
  local toggle = tab:get_toggle()
  if not_null(toggle) then
    self:bind_callback(toggle, pack(self, function(s, is_on)
      s:_on_npc_tab_toggle_changed(index, is_on)
    end))
  end
  return tab
end

function M:switch_to_npc_tab()
  if not self._is_graduation_tab or #self._npc_list == 0 then
    return
  end
  local index = self:_find_incomplete_npc_index(math.max(self._selected_npc_index, 1)) or 1
  self._is_graduation_tab = false
  if self:is_in_show_state() then
    self:_select_npc(index)
  else
    self._selected_npc_index = 0
  end
end

function M:_on_exchange_tab_toggle_changed(is_on)
  if not is_on or self._is_graduation_tab then
    return
  end
  self._is_graduation_tab = true
  self:_refresh_graduation_content()
  self:_sync_tab_visuals()
end

function M:_on_npc_tab_toggle_changed(index, is_on)
  if not is_on then
    return
  end
  if index == self._selected_npc_index and not self._is_graduation_tab then
    return
  end
  if self._stage and self._stage:is_loading() then
    self:_sync_tab_visuals()
    return
  end
  self._is_graduation_tab = false
  self:_select_npc(index)
end

function M:_refresh_graduation_content()
  if self._npc_panel then
    self._npc_panel:refresh_as_graduation()
  end
end

function M:_ensure_stage_star()
  if not self._stage or #self._npc_list == 0 then
    return
  end
  if self._stage:is_ready() or self._stage:is_loading() then
    return
  end
  local npc = self._npc_list[self:_find_incomplete_npc_index(1) or 1]
  if npc then
    self._stage:show_npc(npc.config_id)
  end
end

function M:_on_npc_goods_exchanged()
  theme_season_module:update_season_time_state()
  self._npc_list = self:_get_npc_list()
  self:_refresh_tabs()
  if self._is_graduation_tab then
    return
  end
  self:_try_switch_to_next_incomplete_npc()
end

function M:_select_default_npc()
  if self._is_graduation_tab then
    return
  end
  if self._selected_npc_index >= 1 and self._selected_npc_index <= #self._npc_list then
    return
  end
  if #self._npc_list > 0 then
    self:_select_npc(self:_find_incomplete_npc_index(1) or 1)
    self:_sync_tab_visuals()
  end
end

function M:_try_switch_to_next_incomplete_npc()
  if self._is_graduation_tab then
    return
  end
  local cur_index = self._selected_npc_index
  local cur_npc = self._npc_list[cur_index]
  if cur_npc == nil then
    return
  end
  if not theme_season_module:is_npc_exchange_line_completed(cur_npc.config_id) then
    return
  end
  local next_index = self:_find_incomplete_npc_index(cur_index + 1)
  if next_index and next_index ~= cur_index then
    self:_select_npc(next_index)
  end
end

function M:_find_incomplete_npc_index(start_index)
  local count = #self._npc_list
  if count == 0 then
    return nil
  end
  for offset = 0, count - 1 do
    local index = (start_index - 1 + offset) % count + 1
    local npc = self._npc_list[index]
    if npc and not theme_season_module:is_npc_exchange_line_completed(npc.config_id) then
      return index
    end
  end
  return nil
end

function M:_select_npc(index)
  if index < 1 or index > #self._npc_list then
    return
  end
  self._selected_npc_index = index
  self:_refresh_npc_content()
  self:_sync_tab_visuals()
end

function M:_sync_tab_visuals()
  for i, tab in ipairs(self._tab_items) do
    if tab then
      tab:set_selected(not self._is_graduation_tab and i == self._selected_npc_index)
    end
  end
  if not_null(self._tog_exchange) then
    self._tog_exchange.isOnValue = self._is_graduation_tab
  end
  self:_refresh_coin_visibility()
end

function M:_refresh_npc_content()
  local npc_data = self._npc_list[self._selected_npc_index]
  if not npc_data then
    return
  end
  if self._stage then
    self._stage:show_npc(npc_data.config_id)
  end
  if self._npc_panel then
    self._npc_panel:refresh(npc_data)
  end
end

function M:_get_npc_cfg_data(config_id)
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), config_id)
  if is_null(npc_cfg) then
    return nil
  end
  return {
    name = npc_cfg.name or "",
    icon = npc_cfg.iconnamesmall or ""
  }
end

function M:_get_npc_list()
  local npc_entries = theme_season_module:get_exchange_npc_list()
  local result = {}
  for i = 1, #npc_entries do
    local entry = npc_entries[i]
    if entry.is_season then
      local cfg_data = self:_get_npc_cfg_data(entry.npc_id)
      result[#result + 1] = {
        config_id = entry.npc_id,
        is_season = entry.is_season,
        name = cfg_data and cfg_data.name or "",
        icon = cfg_data and cfg_data.icon or ""
      }
    end
  end
  return result
end

return M
