MainPanelType = {
  ToolBar = 1,
  Tracking = 2,
  EntranceButton = 4,
  PlayerInput = 8,
  Strength = 16,
  FarmingBar = 32,
  DynamicDialog = 64,
  FunctionBuilding = 128,
  MenuWheel = 256,
  NpcWalkTogether = 1024,
  Blueprint = 4096,
  JellyCollision = 16384,
  NpcHangoutGame = 32768,
  HUDCountdownTip = 65536
}
local M = G.Class("MainPage", "UIFramework/Base/UIWindow")
local base = G.UIWindow
local MAIN_PAGE_CTRL_DEBUG = false

local function _format_player_ctrl_cfg(cfg)
  if cfg == nil or cfg.ctrl_cfg == nil or cfg.ui_cfg == nil then
    return "cfg=nil"
  end
  return string.format("ctrl(move=%s,camera=%s,ability=%s) ui(player_ctrl=%s,ability=%s,tip=%s)", tostring(cfg.ctrl_cfg.move), tostring(cfg.ctrl_cfg.camera), tostring(cfg.ctrl_cfg.ability), tostring(cfg.ui_cfg.player_ctrl), tostring(cfg.ui_cfg.ability), tostring(cfg.ui_cfg.tip))
end

local function _log_main_page_diag(self, stage, extra)
  if not MAIN_PAGE_CTRL_DEBUG then
    return
  end
  local is_top = false
  if self.guid and UIManagerInstance and UIManagerInstance.is_top then
    is_top = UIManagerInstance:is_top(self.guid)
  end
  local msg = string.format("[MainPageCtrlDiag] stage=%s frame=%s time=%.3f is_active=%s is_top=%s show_list=%s cur_state=%s %s", tostring(stage), tostring(Time.frameCount), Time.realtimeSinceStartup, tostring(self.is_active), tostring(is_top), tostring(self._show_list), tostring(self.get_cur_ui_state and self:get_cur_ui_state() or "nil"), _format_player_ctrl_cfg(self.config and self.config.player_ctrl_cfg))
  if string.is_valid(extra) then
    msg = msg .. " " .. extra
  end
  Logger.Log(msg)
end

local tracking_area_panel_priority = {
  MainPanelType.NpcHangoutGame,
  MainPanelType.Blueprint,
  MainPanelType.Tracking
}
local tracking_area_panel_set = {
  [MainPanelType.Tracking] = true,
  [MainPanelType.Blueprint] = true,
  [MainPanelType.NpcHangoutGame] = true
}
local main_panel_class_name = {
  [MainPanelType.ToolBar] = "UI/MainPage/ToolWheelPanel",
  [MainPanelType.EntranceButton] = "UI/MainPage/EntrancePanel",
  [MainPanelType.PlayerInput] = "UI/MainPage/MainPlayerInputPanel",
  [MainPanelType.Strength] = "UI/MainPage/StrengthPanel",
  [MainPanelType.Tracking] = "UI/Tracking/TrackingMainPanel",
  [MainPanelType.FarmingBar] = "UI/QuickPlant/QuickFarmingPanel",
  [MainPanelType.DynamicDialog] = "UI/MainPage/DynamicDialogPanel",
  [MainPanelType.FunctionBuilding] = "UI/MainPage/FunctionBuildingPanel",
  [MainPanelType.NpcWalkTogether] = "UI/MainPage/NpcWalkTogetherPanel",
  [MainPanelType.Blueprint] = "UI/Blueprint/BlueprintHUDPanel",
  [MainPanelType.JellyCollision] = "UI/JellyCollision/JellyCollisionPanel",
  [MainPanelType.NpcHangoutGame] = "UI/NpcHangoutGame/NpcHangoutGameMainPanel",
  [MainPanelType.MenuWheel] = "UI/MainPage/MenuWheelPanel",
  [MainPanelType.HUDCountdownTip] = "UI/AdvanceNotice/HUDCountdownTip"
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/MainPage"
  self.config.player_ctrl_cfg = {
    ctrl_cfg = {
      move = false,
      camera = false,
      ability = false
    },
    ui_cfg = {
      player_ctrl = true,
      ability = true,
      tip = true
    }
  }
  self._show_list = 0
  self._tracking_area_requests = {
    [MainPanelType.Tracking] = true,
    [MainPanelType.Blueprint] = false,
    [MainPanelType.NpcHangoutGame] = false
  }
  self._input_handle_list = {
    MainPanelType.FarmingBar,
    MainPanelType.ToolBar,
    MainPanelType.MenuWheel,
    MainPanelType.EntranceButton,
    MainPanelType.PlayerInput,
    MainPanelType.Tracking,
    MainPanelType.Blueprint,
    MainPanelType.Strength
  }
end

function M:on_create()
  base.on_create(self)
  self._p = {}
end

function M:on_enable()
  self:_sync_blueprint_tracking_request()
  base.on_enable(self)
  _log_main_page_diag(self, "on_enable")
  self:show_panels()
  self:_set_camera_state(true)
  local entrance_panel = self:get_panel(MainPanelType.EntranceButton)
  if entrance_panel == nil or is_null(entrance_panel.game_obj) then
    self:refresh_ability_availability()
  end
  overhead_hint_module:show_all_hint()
  CsDynamicDialogModuleUtil.ShowNext()
  overhead_hint_module:show_hint_by_orders({
    overhead_hint_module.overhead_hint_order.tracking
  })
  lua_event_module:send_event(lua_event_module.event_type.dispatch_main_page_active, true)
  self:_refresh_hud_tip(CsAdvanceNoticeModuleUtil.GetCurHudTip())
end

function M:on_disable()
  base.on_disable(self)
  _log_main_page_diag(self, "on_disable")
  CsDynamicDialogModuleUtil.Interrupt()
  self:hide_panel(MainPanelType.DynamicDialog)
  overhead_hint_module:hide_hint_by_orders({
    overhead_hint_module.overhead_hint_order.tracking
  })
  lua_event_module:send_event(lua_event_module.event_type.dispatch_main_page_active, false)
end

function M:set_active(active)
  base.set_active(self, active)
end

function M:on_level_prepare()
  base.on_level_prepare(self)
  galactic_bazaar_module:set_gouhuo_state(0)
end

function M:_reset_panel_layout(panel)
  panel.trans:SetLocalPosition(0, 0, 0)
  panel.trans:SetLocalScale(1, 1, 1)
  panel.rect_trans:SetOffsetMax(0, 0)
  panel.rect_trans:SetOffsetMin(0, 0)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaSetLoadingState, function(is_loading)
    if not is_loading then
      if self._p[MainPanelType.ToolBar] then
        CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.open_tool_wheel_panel, "OpenToolWheelPanel", {
          info = string.format("LuaSetLoadingState : player_module:get_can_equip_tool() = %s , sceneId = %s", tostring(player_module:get_can_equip_tool()), level_module:get_cur_scene_id())
        })
        self:show_panel(MainPanelType.ToolBar)
      end
      self:_refresh_npc_walk_together()
      self:_check_is_show_enter_theme_season_scene_tips()
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.set_main_camera_state, function(state)
    if state ~= nil then
      self:_set_camera_state(state)
    end
  end)
  self:add_evt_listener(EventID.LuaShowDynamicDialog, function(data)
    self:show_panel(MainPanelType.DynamicDialog, function(success)
      if success then
        local panel = self:get_panel(MainPanelType.DynamicDialog)
        panel:refresh_panel(data)
      end
    end)
  end)
  self:add_evt_listener(EventID.LuaHideDynamicDialog, function()
    self:hide_panel(MainPanelType.DynamicDialog)
  end)
  self:add_evt_listener(EventID.LuaOpenBlueprintHUD, function(guid)
    self:set_tracking_area_panel_active(MainPanelType.Blueprint, true)
  end)
  self:add_evt_listener(EventID.LuaCloseBlueprintHUD, function(guid)
    self:set_tracking_area_panel_active(MainPanelType.Blueprint, false)
  end)
  self:add_evt_listener(EventID.OnNpcPartnerStatusChange, function(guid)
    self:_refresh_npc_walk_together()
  end)
  self:add_lua_listener(lua_event_module.event_type.refresh_main_page_panel, function(panel_type, is_active)
    if panel_type ~= nil then
      if tracking_area_panel_set[panel_type] then
        self:set_tracking_area_panel_active(panel_type, is_active)
      elseif is_active then
        self:show_panel(panel_type)
      else
        self:hide_panel(panel_type)
      end
    end
  end)
  self:add_evt_listener(EventID.LuaRefreshHudTip, function(data)
    self:_refresh_hud_tip(data)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_friend_connect, function(add_uid)
    social_module:open_friend_connect_info(add_uid, false)
  end)
  self:add_lua_listener(lua_event_module.event_type.get_new_card_item, pack(self, M._on_get_new_card_item))
  self:add_evt_listener(EventID.OnJellyCollisionStart, function(ctx)
    local end_time = ctx and ctx.expireTime or 0
    jelly_collision_module:set_cur_item_id(ctx and ctx.itemConfigId or nil)
    local is_show = self:is_panel_active(MainPanelType.JellyCollision)
    if not is_show or is_null(is_show) or not jelly_collision_module:has_remain_time() then
      jelly_collision_module:set_show_countdown(false)
      self:show_panel(MainPanelType.JellyCollision, function(success)
        if success then
          jelly_collision_module:show_start_end_tip(true)
          jelly_collision_module:set_end_time(end_time)
        else
          jelly_collision_module:set_show_countdown(true)
        end
      end)
    else
      jelly_collision_module:set_end_time(end_time)
      local panel = self:get_panel(MainPanelType.JellyCollision)
      if not_null(panel) then
        panel:refresh_item_style()
      end
    end
  end)
  self:add_evt_listener(EventID.OnJellyCollisionEnd, function(config_id)
    if jelly_collision_module:get_cur_item_id() ~= config_id then
      return
    end
    local is_show = self:is_panel_active(MainPanelType.JellyCollision)
    if is_show and not is_null(is_show) then
      self:hide_panel(MainPanelType.JellyCollision)
      jelly_collision_module:show_start_end_tip(false)
    end
  end)
end

function M:bind_input_and_btn(action_type, btn)
end

function M:_on_get_new_card_item(lst_item, card_type)
  if lst_item == nil or #lst_item <= 0 then
    return
  end
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.get_card_tips, {card_type = card_type, lst_item = lst_item})
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self.is_active == false then
    return
  end
  if self.need_set_sibling then
    self:_set_sibling()
  end
end

function M:_set_sibling()
  local args = self._show_list
  for _, val in pairs(self._p) do
    if args & _ == _ and not self:is_panel_active(_) then
      return
    end
  end
  self.need_set_sibling = false
  local tool_wheel = self:get_panel(MainPanelType.ToolBar)
  if tool_wheel then
    tool_wheel:set_last_sibling()
  end
end

function M:show_panels()
  gacha_module:set_is_query_by_entrance(false)
  local args = self._show_list
  args = args | MainPanelType.EntranceButton
  args = args | MainPanelType.PlayerInput
  args = args | MainPanelType.ToolBar
  args = self:_show_tracking_area_panels(args)
  args = args | MainPanelType.MenuWheel
  args = args | MainPanelType.Strength
  if CsGameplayUtilitiesWorldUtil.IsSelfWorld() and CsNPCManagerUtil.GetInvitedNpcId() ~= 0 then
    args = args | MainPanelType.NpcWalkTogether
  else
    args = args & ~MainPanelType.NpcWalkTogether
  end
  args = tonumber(args)
  for _, val in pairs(MainPanelType) do
    if args & val == val then
      self:show_panel(val)
    else
      self:hide_panel(val)
    end
  end
  self._show_list = args
  self:set_extra_data(self._show_list)
end

function M:show_panel(itype, callback)
  if self._p[itype] then
    local panel = self._p[itype]
    panel:change_state(EUIState.Show)
    if panel.refresh and not_null(panel.game_obj) then
      panel:refresh()
    end
    if self._show_list & itype == 0 then
      self._show_list = self._show_list + itype
    end
    if callback then
      callback(true)
    end
  elseif table.contains(MainPanelType, itype) then
    local class_name = main_panel_class_name[itype]
    if type(class_name) == "function" then
      class_name = class_name()
    end
    if class_name == nil then
      return
    end
    Logger.Log("MainPage, type = " .. tostring(itype) .. "class_name = " .. tostring(class_name))
    if self._p[itype] then
      self:remove_panel_async(self._p[itype])
      self._p[itype] = nil
    end
    self._p[itype] = self:add_panel_async(class_name, nil, self.trans, function(panel)
      self._p[itype] = panel
      self:_reset_panel_layout(self._p[itype])
      local should_show = not tracking_area_panel_set[itype] or self:_get_tracking_area_panel() == itype
      if should_show then
        if self._show_list & itype == 0 then
          self._show_list = self._show_list + itype
        end
      else
        panel:change_state(EUIState.Hide)
        if self._show_list & itype == itype then
          self._show_list = self._show_list - itype
        end
      end
      if callback then
        callback(should_show)
      end
      self:set_extra_data(self._show_list)
      self.need_set_sibling = true
    end)
    self._p[itype]:change_state(EUIState.Show)
  else
    if callback then
      callback(false)
    end
    Logger.LogError("主界面显示类型错�?? type : " .. itype)
  end
  self:set_extra_data(self._show_list)
  self.need_set_sibling = true
end

function M:hide_panel(type)
  if self._p[type] then
    self._p[type]:change_state(EUIState.Hide)
    if self._show_list & type == type then
      self._show_list = self._show_list - type
    end
  end
  self:set_extra_data(self._show_list)
end

function M:get_panel(type)
  if self._p and self._p[type] then
    return self._p[type]
  end
  return nil
end

function M:handle_input_action(action)
  if action == nil or action.handled then
    return
  end
  for i = 1, #self._input_handle_list do
    local panel_id = self._input_handle_list[i]
    if self._show_list & panel_id == panel_id and self._p[panel_id] and not action.handled then
      local panel = self._p[panel_id]
      panel:handle_input_action(action)
      if not panel.config.input_penetrate then
        break
      end
    end
  end
end

function M:is_panel_active(type)
  return self._p[type] and self._p[type].is_active
end

function M:is_all_panels_ready()
  if not self.is_active or self._p == nil or self:is_play_anim() then
    return false
  end
  local show_list = self._show_list
  for panel_type, panel in pairs(self._p) do
    if show_list & panel_type == panel_type and (not panel.is_active or panel:is_play_anim()) then
      return false
    end
  end
  return true
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:refresh_ability_availability()
  _log_main_page_diag(self, "refresh_ability_availability_begin", "ability_state=" .. tostring(player_module:get_ability_availability_state()))
  local is_top = UIManagerInstance:is_top(self.guid)
  local state = player_module:get_ability_availability_state()
  if state == false then
    self.config.player_ctrl_cfg = {
      ctrl_cfg = {
        move = true,
        camera = true,
        ability = false
      },
      ui_cfg = {
        player_ctrl = true,
        ability = false,
        tip = false
      }
    }
  else
    self.config.player_ctrl_cfg = {
      ctrl_cfg = {
        move = true,
        camera = true,
        ability = true
      },
      ui_cfg = {
        player_ctrl = true,
        ability = true,
        tip = true
      }
    }
  end
  self:_refresh_hud_solo_ui_cfg()
  if self.is_active and is_top then
    player_controller:apply_player_ctrl_cfg(self, self.config.player_ctrl_cfg)
  elseif not is_top then
    _log_main_page_diag(self, "refresh_ability_availability_skip_not_top")
  end
  _log_main_page_diag(self, "refresh_ability_availability_end")
end

function M:set_player_ctrl_cfg(move_ctrl, camera_ctrl, ability_ctrl)
  _log_main_page_diag(self, "set_player_ctrl_cfg_begin", string.format("args(move=%s,camera=%s,ability=%s)", tostring(move_ctrl), tostring(camera_ctrl), tostring(ability_ctrl)))
  self.config.player_ctrl_cfg.ctrl_cfg = {
    move = move_ctrl,
    camera = camera_ctrl,
    ability = ability_ctrl
  }
  player_controller:apply_player_ctrl_cfg(self, self.config.player_ctrl_cfg)
  _log_main_page_diag(self, "set_player_ctrl_cfg_end")
end

function M:set_player_ui_cfg(player_ctrl, ability, tip)
  _log_main_page_diag(self, "set_player_ui_cfg_begin", string.format("args(player_ctrl=%s,ability=%s,tip=%s)", tostring(player_ctrl), tostring(ability), tostring(tip)))
  self.config.player_ctrl_cfg.ui_cfg = {
    player_ctrl = player_ctrl,
    ability = ability,
    tip = tip
  }
  player_controller:apply_player_ctrl_cfg(self, self.config.player_ctrl_cfg)
  _log_main_page_diag(self, "set_player_ui_cfg_end")
end

function M:_refresh_hud_solo_ui_cfg()
  if not self._hud_solo_show_list then
    return
  end
  if self.config.player_ctrl_cfg.ui_cfg ~= nil then
    self._hud_solo_ui_cfg = self.config.player_ctrl_cfg.ui_cfg
    self.config.player_ctrl_cfg.ui_cfg = nil
  end
end

function M:enter_hud_solo_mode()
  if self._hud_solo_show_list then
    return
  end
  self._hud_solo_show_list = self._show_list
  self._hud_solo_ui_cfg = self.config.player_ctrl_cfg.ui_cfg
  local keep_mask = MainPanelType.MenuWheel
  local tracking_area_panel = self:_get_tracking_area_panel()
  if tracking_area_panel then
    keep_mask = keep_mask | tracking_area_panel
  end
  for _, panel_type in pairs(MainPanelType) do
    if keep_mask & panel_type ~= panel_type then
      self:hide_panel(panel_type)
      local panel = self:get_panel(panel_type)
      if panel then
        if panel._state_machine and panel:get_state_machine_enable() then
          panel._state_machine:update(0)
        end
        panel:stop_playing_anim()
      end
    end
  end
  self.config.player_ctrl_cfg.ui_cfg = nil
  player_controller:apply_player_ctrl_cfg(self, self.config.player_ctrl_cfg)
end

function M:exit_hud_solo_mode()
  if not self._hud_solo_show_list then
    return
  end
  local saved_show_list = self._hud_solo_show_list
  local saved_ui_cfg = self._hud_solo_ui_cfg
  self._hud_solo_show_list = nil
  self._hud_solo_ui_cfg = nil
  self.config.player_ctrl_cfg.ui_cfg = saved_ui_cfg
  self._show_list = saved_show_list
  if not self.is_active then
    return
  end
  player_controller:apply_player_ctrl_cfg(self, self.config.player_ctrl_cfg)
  self:show_panels()
end

function M:_set_camera_state(state)
  self.config.player_ctrl_cfg.ctrl_cfg.camera = state
  player_controller:sync_page_ctrl_to_cs(self.config.player_ctrl_cfg.ctrl_cfg)
end

function M:_refresh_hud_tip(data)
  self._hud_tip_data = data
  if is_null(data) then
    self:hide_panel(MainPanelType.HUDCountdownTip)
    return
  end
  self:show_panel(MainPanelType.HUDCountdownTip, function(success)
    if not success then
      return
    end
    local cur = self._hud_tip_data
    if is_null(cur) then
      self:hide_panel(MainPanelType.HUDCountdownTip)
      return
    end
    local panel = self:get_panel(MainPanelType.HUDCountdownTip)
    if not_null(panel) then
      panel:set_data(cur)
    end
  end)
end

function M:_refresh_npc_walk_together()
  if self:_need_show_npc_walk_together() then
    self:show_panel(MainPanelType.NpcWalkTogether)
  else
    self:hide_panel(MainPanelType.NpcWalkTogether)
  end
end

function M:_need_show_npc_walk_together()
  return CsGameplayUtilitiesWorldUtil.IsSelfWorld() and CsNPCManagerUtil.GetInvitedNpcId() ~= 0
end

function M:_check_is_show_enter_theme_season_scene_tips()
  if CsGameplayUtilitiesSceneUtil.IsInSeasonScene() then
    local scene_name = level_module:get_world_display_name(level_module:get_cur_scene_id())
    if scene_name.ToStringExplicit then
      scene_name = scene_name:ToStringExplicit()
    end
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("SeasonStory_EnterSceneTip", scene_name))
  end
end

function M:_sync_blueprint_tracking_request()
  self._tracking_area_requests[MainPanelType.Blueprint] = CsBlueprintModuleUtil.CurrentOpenBlueprintGUID > 0
  local blueprint_panel = self._p and self._p[MainPanelType.Blueprint]
  if blueprint_panel and not self._tracking_area_requests[MainPanelType.Blueprint] then
    blueprint_panel._holder_cascade_show_state = nil
  end
end

function M:_show_tracking_area_panels(args)
  self._tracking_area_requests[MainPanelType.Tracking] = true
  self._tracking_area_requests[MainPanelType.Blueprint] = CsBlueprintModuleUtil.CurrentOpenBlueprintGUID > 0
  for _, panel_type in ipairs(tracking_area_panel_priority) do
    args = args & ~panel_type
  end
  local tracking_area_panel = self:_get_tracking_area_panel()
  if tracking_area_panel then
    args = args | tracking_area_panel
  end
  return args
end

function M:_get_tracking_area_panel()
  for _, panel_type in ipairs(tracking_area_panel_priority) do
    if self._tracking_area_requests[panel_type] then
      return panel_type
    end
  end
  return nil
end

function M:set_tracking_area_panel_active(panel_type, is_active)
  self._tracking_area_requests[panel_type] = is_active == true
  local active_panel_type = self:_get_tracking_area_panel()
  for _, tracking_panel_type in ipairs(tracking_area_panel_priority) do
    if tracking_panel_type == active_panel_type then
      self:show_panel(tracking_panel_type)
    else
      self:hide_panel(tracking_panel_type)
      local panel = self._p[tracking_panel_type]
      if panel and panel:is_play_anim() then
        panel:stop_playing_anim()
      end
    end
  end
end

return M
