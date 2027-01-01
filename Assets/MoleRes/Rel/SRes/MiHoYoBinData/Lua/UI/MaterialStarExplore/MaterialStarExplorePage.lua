local M = G.Class("MaterialStarExplorePage", G.UIWindow)
local bubble_tip_data = require("UI/NpcBubble/NpcBubbleScrollListTipData")
local slot_num_per_battery = 3
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local BATTERY_ITEM_ID = 30200
local TASK_ISLAND_ICON = "Assets/MoleRes/Rel/SRes/UISprite/Load/MaterialStar/Icon_MaterialStar_Task.png"
local UNLOCK_PROGRESS_ENOUGH_COLOR = Color(0, 0.7843137254901961, 0, 1)
local UNLOCK_PROGRESS_LACK_COLOR = Color(0.9686274509803922, 0.8313725490196079, 0.403921568627451, 1)
local UNLOCK_TIP_LAYOUT_REFRESH_FRAME_COUNT = 2

local function _is_task_island_by_guid(guid)
  if is_null(guid) or guid == 0 then
    return false
  end
  local entity_data = GameplayUtilities_Entities.GetEntityData(guid)
  if is_null(entity_data) then
    return false
  end
  local star = entity_data.StellarSeaStar
  return star ~= nil and star.TaskId ~= nil and 0 < star.TaskId
end

function M:init()
  base.init(self)
  self._is_close = false
  self.config.prefab_path = "UI/MaterialStarExplore/MaterialStarExplorePage"
  self.config.type = EUIType.Page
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

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._exitbtn, function()
    local popup = UIUtil.get_confirm_popup()
    local title = UIUtil.get_text_by_id("StellarSea_LeaveStarSeaTipsTitle")
    local content = UIUtil.get_text_by_id("StellarSea_LeaveStarSeaTips")
    popup:set_texts(content, UIUtil.get_text_by_id("Common_Yes"), UIUtil.get_text_by_id("Common_No"), title)
    popup:set_callbacks(function()
      self._is_end = true
      self:_on_cs_end()
    end)
    popup:show()
  end)
  self:bind_input_and_btn(ActionType.Act.Back, self._exitbtn)
  self:bind_input_and_fun(ActionType.Act.OpenPhone, function()
  end)
  self:add_evt_listener(EventID.LuaShowCommonTransitionIn, function()
    self._bubble_suppressed = true
    EventCenter.Broadcast(EventID.LuaHideIslandBubble, nil)
  end)
  self:add_evt_listener(EventID.LuaShowCommonTransitionOut, function()
    self._bubble_suppressed = false
  end)
  self:add_evt_listener(EventID.LuaSetLoadingState, function(is_loading)
    if not is_loading then
      self._bubble_suppressed = false
    end
  end)
  self:add_evt_listener(EventID.LuaShowIslandBubble, function(data)
    if self._bubble_suppressed then
      return
    end
    if data.isVisit == true then
      local info = data.guid
      local is_task_island = _is_task_island_by_guid(info)
      scene_ui_manager:open_scene(scene_ui_manager.SceneType.IslandBubble, {
        guid = info,
        isVisit = data.isVisit,
        curCollection = data.curCollection,
        totalCollection = data.totalCollection,
        islandId = data.islandId,
        isTaskIsland = is_task_island,
        taskIcon = is_task_island and TASK_ISLAND_ICON or nil
      }, function(scene)
        scene:_add_hint({
          guid = info,
          isVisit = data.isVisit,
          curCollection = data.curCollection,
          totalCollection = data.totalCollection,
          islandId = data.islandId,
          isTaskIsland = is_task_island,
          taskIcon = is_task_island and TASK_ISLAND_ICON or nil
        })
        if is_task_island and not is_null(scene) then
          local hint_item = scene._tbl_cur_show_hint and scene._tbl_cur_show_hint[info]
          if hint_item and not is_null(hint_item._img_icon) then
            UIUtil.set_image(hint_item._img_icon, TASK_ISLAND_ICON, self:get_load_proxy())
          end
        end
      end)
    end
  end)
  self:add_evt_listener(EventID.LuaShowLightHouseTeleport, function(data)
    UIManagerInstance:open("UI/StarExplore/StarExploreTeleportationPage", {light_house_guid = data})
  end)
  self:bind_callback(self._btn_radar, function()
    UIManagerInstance:open("UI/StarExplore/StarExploreTeleportationPage")
  end)
  self:bind_input_and_btn(ActionType.Act.M, self._btn_radar)
  self:add_evt_listener(EventID.LuaShowIslandInfo, function(data)
    UIManagerInstance:open("UI/MaterialStarExplore/IslandDetailsPanel", data)
  end)
  self._search_panel = self:add_panel(G.New("UI/MaterialStarExplore/MaterialStarExploreSearchPanel"), self._trans_search_panel)
  self._search_panel:set_active(false)
  self._radar_panel = self:add_panel(G.New("UI/MaterialStarExplore/MaterialStarExploreRadarPanel"), self.trans)
  self:bind_input_and_fun(ActionType.Act.F, self._on_F)
  self:bind_input_and_fun(ActionType.Act.StarSeaSpeedUp, self._on_speed_up_click)
  self._target_nitro_val = 0
  self._cur_nitro_val = 0
  self._in_fake_mode = false
  self._fake_target_val = 0
  self._decline_speed = CsStarSeaUtil.GetDeclineSpeed()
  self._coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item, {coin_id = BATTERY_ITEM_ID, auto_update = false})
  self._star_coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item_1, {
    coin_id = back_bag_module.coin_type.star_sea_coin,
    auto_update = false
  })
  self._unlock_island_tip:SetActive(false)
  self._unlock_island_coin_on_tip:SetActive(false)
  self._lock_island_tip_trans = UIUtil.find_trans(self._unlock_island_tip, "")
  self._lock_island_tip_rect_trans = UIUtil.find_rect_trans(self._unlock_island_tip, "")
  self._lock_island_tip_info = {
    guid = 0,
    is_showing = false,
    text = "",
    tip_obj = nil,
    extra_data = nil
  }
  self._lt_infos = {}
  self._coin_on_infos = {}
  self._unlock_tip_refresh_version = 0
  self._unlock_tip_distance_limit = nil
  self._unlock_tip_coin_icon = nil
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:on_enable()
  base.on_enable(self)
  bubble_tip_data:set_limit(self, 2)
  self._in_fake_mode = false
  self._is_show_settle = false
  self._is_end = false
  self._is_close = false
  self._enter_triggered = false
  self._leave_pressed = false
  self._interaction:SetActive(false)
  self._exitbtn.gameObject:SetActive(true)
  self:_set_local_info()
  self:_invalidate_unlock_tip_display_cache()
  if not self._bubble_suppressed then
    CsStarSeaManagerV2Util.ResyncIslandBubbles()
  end
end

function M:_set_local_info()
  self._cur_special_star_door_progress = CsStarExploreModuleUtil.GetSpecialStarDoorUnlockProgress()
  self._coin_view:refresh()
  self._star_coin_view:refresh()
  self._local_galaxy_id = CsStarExplorePrepareModuleUtil.GetLocalGalaxyId()
  if self._local_galaxy_id == 0 then
    self._local_galaxy_id = 1
  end
  self._galaxy_data = CsStarExplorePrepareModuleUtil.GetGalaxyData(self._local_galaxy_id)
  self._galaxy_cfg = ExcelDataUtil.get_value(typeof(BStellarSeaGalaxyCfg), self._local_galaxy_id)
  local galaxy_id = CsStarSeaManagerV2Util.GetGalaxyId()
  local layer_id = CsStarSeaManagerV2Util.GetLayerId()
  local layer_cfg_id = 0
  local layer_cfg_table = ExcelDataUtil.get_table(typeof(BStellarSeaLayerCfg)) or {}
  for _, cfg in pairs(layer_cfg_table) do
    if cfg.galaxyid == galaxy_id and cfg.layer == layer_id then
      layer_cfg_id = cfg.id
      break
    end
  end
  local cur_drift_drop_num = CsStarSeaManagerV2Util.GetLayerCurDriftDropNum(layer_cfg_id)
  local goal_drift_drop_num = CsStarSeaManagerV2Util.GetLayerGoalDriftDropNum(layer_cfg_id)
  UIUtil.set_text(self._txt_token_progress, TextMapFormatUtil.FormatInteger(cur_drift_drop_num) .. "/" .. TextMapFormatUtil.FormatInteger(goal_drift_drop_num))
  self:_refresh_zone_text()
  UIUtil.set_text(self._txt_island_progress, TextMapFormatUtil.FormatInteger(self._galaxy_data.GateProgress.Current) .. "/" .. TextMapFormatUtil.FormatInteger(self._galaxy_data.GateProgress.Goal))
  UIUtil.set_image(self._img_token, ExcelDataUtil.get_value(typeof(BItemCfg), back_bag_module.coin_type.star_sea_coin).icon, self:get_load_proxy())
  self._cur_level = CsStarSeaManagerV2Util.GetCarLevel()
end

function M:_refresh_zone_text()
  local galaxy_id = CsStarSeaManagerV2Util.GetGalaxyId()
  local layer_id = CsStarSeaManagerV2Util.GetLayerId()
  local layer_cfg_table = ExcelDataUtil.get_table(typeof(BStellarSeaLayerCfg)) or {}
  for _, cfg in pairs(layer_cfg_table) do
    if cfg.galaxyid == galaxy_id and cfg.layer == layer_id then
      if cfg.name ~= nil and cfg.name ~= "" then
        UIUtil.set_text(self._txt_local, cfg.name)
      end
      break
    end
  end
end

function M:on_disable()
  bubble_tip_data:clear_limit(self)
  EventCenter.Broadcast(EventID.LuaHideIslandBubble, nil)
  scene_ui_manager:close_scene(scene_ui_manager.SceneType.IslandBubble)
  base.on_disable(self)
end

function M:on_destroy()
  self._drive_manager = nil
  base.on_destroy(self)
end

function M:update(deltaTime)
  self:_refresh_radar()
  self:_update_unlock_tip()
end

function M:_on_trigger_scan()
  if self._is_end then
    return
  end
  EventCenter.Broadcast(EventID.ScanTrigger)
end

function M:_on_speed_up_click()
  if CsStarSeaManagerV2Util.GetCarLevel() < 3 then
    return
  end
  EventCenter.Broadcast(EventID.SpeedUpClicked)
  if self.cur_nitro_num and self.cur_nitro_num <= 0 then
    UIUtil.show_tips_by_text_id("UI_StarSea_NoNitro")
  end
end

function M:_on_open_radar_panel()
end

function M:_on_F()
  if self._interaction.activeInHierarchy then
    if self._leave_pressed then
      return
    end
    self._leave_pressed = true
    self:_on_cs_end()
  end
end

function M:_on_cs_end()
  if not CsStarExploreModuleUtil.HasConsumedStarAnchor() then
    EventCenter.Broadcast(EventID.LuaRemoveBubblePage, nil)
    CsStarSeaUtil.QuitStarSea()
    return
  end
  local progress = star_explore_module:get_left_item_data()
  if is_null(progress) or is_null(progress.NpcList) then
    Logger.LogError("[StarExplore] settlement progress missing when leaving, fallback to QuitStarSea")
    EventCenter.Broadcast(EventID.LuaRemoveBubblePage, nil)
    CsStarSeaUtil.QuitStarSea()
    return
  end
  local npc_ids = list_to_table(progress.NpcList)
  star_explore_module:open_star_explore_settlement_page(table.count(npc_ids) + 1, npc_ids)
end

function M:_invalidate_unlock_tip_display_cache()
  for _, tip_info in pairs(self._lt_infos) do
    tip_info._condition_type = nil
    tip_info._progress_cur = nil
    tip_info._progress_target = nil
    tip_info._progress_is_full = nil
    tip_info._progress_percent = nil
    tip_info._coin_icon = nil
    tip_info._layout_refresh_frames = UNLOCK_TIP_LAYOUT_REFRESH_FRAME_COUNT
  end
end

function M:_update_unlock_tip()
  local locked_island_count = CsStarSeaUtil.GetLockedIslandCount()
  self._unlock_tip_refresh_version = self._unlock_tip_refresh_version + 1
  local refresh_version = self._unlock_tip_refresh_version
  if 0 < locked_island_count and self._unlock_tip_distance_limit == nil then
    self._unlock_tip_distance_limit = ExcelDataUtil.get_value(typeof(BPlayerCfg), 115).value
  end
  for list_index = 0, locked_island_count - 1 do
    local guid = CsStarSeaUtil.GetLockedIslandGuidAt(list_index)
    local tip_info = self._lt_infos[guid]
    if tip_info == nil then
      local tip_obj = GameObject.Instantiate(self._unlock_island_tip, self._unlock_island_tip.transform.parent)
      local tip_trans = tip_obj.transform
      local tip_rect_trans = UIUtil.find_rect_trans(tip_obj, "")
      tip_obj:SetActive(true)
      tip_info = {
        guid = guid,
        is_showing = false,
        text = "",
        tip_obj = tip_obj,
        extra_data = nil,
        tip_binder = UIUtil.get_mono_binder_field(tip_trans),
        tip_trans = tip_trans,
        tip_rect_trans = tip_rect_trans,
        tip_height = tip_rect_trans.sizeDelta.y,
        _layout_refresh_frames = UNLOCK_TIP_LAYOUT_REFRESH_FRAME_COUNT,
        _prev_is_full = false,
        _is_full = false,
        _is_active = true
      }
      self._lt_infos[guid] = tip_info
      tip_info.tip_binder.state_unlock:SetState(0)
    end
    tip_info._refresh_version = refresh_version
    local binder = tip_info.tip_binder
    if binder ~= nil then
      local is_collect = CsStarSeaUtil.IsIslandUnlockConditionCollected(guid)
      local is_cost = CsStarSeaUtil.IsIslandUnlockConditionCost(guid)
      if is_collect then
        local condition_changed = tip_info._condition_type ~= 1
        if condition_changed then
          tip_info._condition_type = 1
          if not is_null(binder.txt_progress_desc) then
            UIUtil.set_text_by_id(binder.txt_progress_desc, "StellarSea_Unlock_Collect")
            tip_info._layout_refresh_frames = UNLOCK_TIP_LAYOUT_REFRESH_FRAME_COUNT
          end
          if not is_null(binder.trans_progress_bar) then
            UIUtil.set_active(binder.trans_progress_bar, true)
          end
        end
        local cur = CsStarSeaUtil.GetIslandUnlockCur(guid)
        local target = CsStarSeaUtil.GetIslandUnlockTarget(guid)
        local percent = CsStarSeaUtil.GetIslandUnlockProgressPercent(guid)
        local is_full = CsStarSeaUtil.IsIslandUnlockProgressFull(guid)
        tip_info._is_full = is_full
        if not is_null(binder.txt_progress_bar) and (condition_changed or tip_info._progress_cur ~= cur or tip_info._progress_target ~= target or tip_info._progress_is_full ~= is_full) then
          local style_name = is_full and "Need_Enough" or "Need_Lack"
          local text = string.format("<style=%s>%s</style>/%s", style_name, TextMapFormatUtil.FormatInteger(cur), TextMapFormatUtil.FormatInteger(target))
          UIUtil.set_text(binder.txt_progress_bar, text)
          tip_info._layout_refresh_frames = UNLOCK_TIP_LAYOUT_REFRESH_FRAME_COUNT
        end
        if not is_null(binder.slider_progress) and (condition_changed or tip_info._progress_percent ~= percent) then
          binder.slider_progress.value = percent
        end
        if not is_null(binder.img_fill) and (condition_changed or tip_info._progress_is_full ~= is_full) then
          binder.img_fill.color = is_full and UNLOCK_PROGRESS_ENOUGH_COLOR or UNLOCK_PROGRESS_LACK_COLOR
        end
        if not is_null(binder.img_coin) then
          if self._unlock_tip_coin_icon == nil then
            self._unlock_tip_coin_icon = ExcelDataUtil.get_value(typeof(BItemCfg), back_bag_module.coin_type.star_sea_coin).icon
          end
          if tip_info._coin_icon ~= self._unlock_tip_coin_icon then
            UIUtil.set_image(binder.img_coin, self._unlock_tip_coin_icon, self:get_load_proxy())
            tip_info._coin_icon = self._unlock_tip_coin_icon
          end
        end
        tip_info._progress_cur = cur
        tip_info._progress_target = target
        tip_info._progress_is_full = is_full
        tip_info._progress_percent = percent
      elseif is_cost then
        local condition_changed = tip_info._condition_type ~= 2
        if condition_changed then
          tip_info._condition_type = 2
          if not is_null(binder.trans_progress_bar) then
            UIUtil.set_active(binder.trans_progress_bar, false)
          end
        end
        local target = CsStarSeaUtil.GetIslandUnlockTarget(guid)
        local is_full = CsStarSeaUtil.IsIslandUnlockProgressFull(guid)
        tip_info._is_full = is_full
        if not is_null(binder.txt_progress_desc) and (condition_changed or tip_info._progress_target ~= target or tip_info._progress_is_full ~= is_full) then
          local target_text = TextMapFormatUtil.FormatInteger(target)
          if is_full then
            UIUtil.set_text_by_id(binder.txt_progress_desc, "StellarSea_Unlock_ConsumeCan_New", "", target_text)
          else
            UIUtil.set_text_by_id(binder.txt_progress_desc, "StellarSea_Unlock_ConsumeCanot_New", "", target_text)
          end
          tip_info._layout_refresh_frames = UNLOCK_TIP_LAYOUT_REFRESH_FRAME_COUNT
        end
        tip_info._progress_target = target
        tip_info._progress_is_full = is_full
      end
    end
    local distance = CsStarSeaUtil.GetEntityDistanceToCar(guid)
    local is_active = distance < self._unlock_tip_distance_limit
    if tip_info._is_active ~= is_active then
      tip_info.tip_obj:SetActive(is_active)
      tip_info._is_active = is_active
    end
    if is_active then
      local layout_refresh_frames = rawget(tip_info, "_layout_refresh_frames")
      if layout_refresh_frames ~= nil and 0 < layout_refresh_frames then
        tip_info.tip_height = tip_info.tip_rect_trans.sizeDelta.y
        tip_info._layout_refresh_frames = layout_refresh_frames - 1
      end
      local has_position, world_x, world_y, world_z = CsUIUtil.TryGetEntityPositionByGuid(tip_info.guid)
      if has_position then
        local ui_x, ui_y = UIUtil.world_to_ui(world_x, world_y + 5, world_z)
        tip_info.tip_trans:SetLocalPosition(ui_x, ui_y + tip_info.tip_height, 0)
      end
    end
  end
  for guid, tip_info in pairs(self._lt_infos) do
    if tip_info._refresh_version ~= refresh_version then
      if tip_info.tip_obj ~= nil then
        GameObject.Destroy(tip_info.tip_obj)
      end
      self._lt_infos[guid] = nil
    end
  end
end

function M:_update_coin_on_tip()
  local alllcGuid_0 = CsStarSeaUtil.GetAllCoinOnUnlockedIslandGuid()
  if not is_null(alllcGuid_0) then
    local alllcdGuid = list_to_table(alllcGuid_0)
    for _, guid in ipairs(alllcdGuid) do
      local tip_info = self._coin_on_infos[guid]
      if tip_info == nil then
        local newlt = GameObject.Instantiate(self._unlock_island_coin_on_tip, self._unlock_island_coin_on_tip.transform.parent)
        newlt:SetActive(true)
        self._coin_on_infos[guid] = {
          guid = guid,
          is_showing = false,
          text = "",
          tip_obj = newlt,
          extra_data = nil
        }
      end
      tip_info = self._coin_on_infos[guid]
      local dis = CsStarSeaUtil.GetEntityDistanceToCar(guid)
      local active = dis < ExcelDataUtil.get_value(typeof(BPlayerCfg), 115).value
      if active then
        tip_info.tip_obj:SetActive(true)
        tip_info = self._coin_on_infos[guid]
        local entity = GameplayUtilities_Entities.GetEntity(tip_info.guid)
        local world_pos = entity:GetPosition()
        local ux, uy = UIUtil.world_to_ui(world_pos.x, world_pos.y + 10, world_pos.z)
        local trans = UIUtil.find_trans(tip_info.tip_obj, "")
        local rect_trans = UIUtil.find_rect_trans(tip_info.tip_obj, "")
        local pos = Vector3.zero
        pos:Set(ux, uy + rect_trans.sizeDelta.y, 0)
        trans.localPosition = pos
      else
        tip_info.tip_obj:SetActive(false)
      end
    end
    for guid, tip_info in pairs(self._coin_on_infos) do
      local found = false
      for _, g in ipairs(alllcdGuid) do
        if g == guid then
          found = true
          break
        end
      end
      if not found then
        if tip_info.tip_obj ~= nil then
          GameObject.Destroy(tip_info.tip_obj)
        end
        self._coin_on_infos[guid] = nil
      end
    end
  end
end

function M:_play_unlock_tip_animation()
  for guid, tip_info in pairs(self._lt_infos) do
    if tip_info.tip_obj ~= nil and not is_null(tip_info.tip_obj) and tip_info.tip_obj.activeInHierarchy then
      local binder = tip_info.tip_binder
      if binder ~= nil and tip_info._is_full then
        binder.state_unlock:SetState(1)
      end
      break
    end
  end
end

function M:_lerp(a, b, t)
  return a + (b - a) * t
end

function M:_on_finish_trip()
  self._is_end = true
end

function M:_check_enter()
  if self._is_end or self._enter_triggered then
    return
  end
  local _star_info = CsStarSeaManagerUtil.GetCurTriggeringStarIconInfo()
  if not is_null(_star_info) then
    self:_enter_star()
  else
    self._interaction:SetActive(false)
  end
end

function M:_enter_star()
  CsStarSeaManagerUtil.OnUIGoStarTrigger()
  self._enter_triggered = true
  self:_on_btn_close_click()
end

function M:_refresh_radar()
  if not is_null(self._radar_panel) then
    self._radar_panel:_refresh_info()
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnGalaxyDataNotify, function()
    self:_set_local_info()
  end)
  self:add_evt_listener(EventID.OnIslandUnlockAndLand, function()
    self:_play_unlock_tip_animation()
  end)
  self:add_evt_listener(EventID.RefreshStarSeaLocationText, function()
    self:_refresh_zone_text()
    self:_try_show_zone_tips()
  end)
  self:add_evt_listener(EventID.onAfterLanguageChange, pack(self, M._invalidate_unlock_tip_display_cache))
end

function M:_try_show_zone_tips()
  local zone_tips = CsStarSeaUtil.GetCurrentZoneTips()
  if zone_tips ~= nil and zone_tips ~= "" then
    UIUtil.show_tips_by_text_id(zone_tips)
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_open_island_choose_panel()
end

function M:set_player_ctrl_cfg(move_ctrl, camera_ctrl, ability_ctrl)
  self.config.player_ctrl_cfg.ctrl_cfg = {
    move = move_ctrl,
    camera = camera_ctrl,
    ability = ability_ctrl
  }
  player_controller:apply_player_ctrl_cfg(self, self.config.player_ctrl_cfg)
end

return M
