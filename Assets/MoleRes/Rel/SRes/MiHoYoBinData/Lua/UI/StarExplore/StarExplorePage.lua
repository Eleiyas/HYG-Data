local M = G.Class("StarExplorePage", G.UIWindow)
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local star_explore_common_npc_item = require("UI/StarExplore/StarExploreCommonNpcItem")
local star_explore_npc_select_panel_class = "UI/StarExplore/StarExploreNpcSelectPanel"
local BATTERY_ITEM_ID = 30200
local NPC_SLOT_LIGHT_STATE_BRIGHT = 0
local NPC_SLOT_LIGHT_STATE_GLOOMY = 1

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/StarExplore/StarExplorePage"
  self.config.type = EUIType.Page
  self.config.scene_prefab_path = "Scene/Map/4_UI/Map_StarseaCharSelect_Hexia"
end

function M:on_create()
  base.on_create(self)
  self._popu_cls = "UI/StarExplore/StarExploreStallerInfoPopuPanel"
  self._popu_panel = nil
  self._npc_select_panel = nil
  self._star_explore_in = "StarExploreIn"
  self._star_explore_npc = "StarExploreNpc"
  self._star_explore_out = "StarExploreOut"
  self._star_explore_main = "StarExploreMain"
  self.npc_first_root = UIUtil.find_trans(self.ui_scene_obj, "Game/NPC_Car_Location/NPC_01/NPC_Root")
  self.npc_second_root = UIUtil.find_trans(self.ui_scene_obj, "Game/NPC_Car_Location/NPC_02/NPC_Root")
  self.player_root = UIUtil.find_trans(self.ui_scene_obj, "Game/NPC_Car_Location/main/Player")
  self.car_root = UIUtil.find_trans(self.ui_scene_obj, "Game/NPC_Car_Location/Car")
  self._npc_slot_light_group = UIUtil.find_cmpt(self.ui_scene_obj, nil, typeof(HYGVolumetricLightGroup))
  if is_null(self._npc_slot_light_group) then
    Logger.LogError("StarExplorePage 场景未挂 HYGVolumetricLightGroup，NPC 槽位打光不生效")
  end
  self.all_npcs = {}
  self.npc_id = {}
  self.config_id_map_guid = {}
  self.star_id = 1
  self._car_model = nil
  self.renders = {}
  self._car_customization_option_cfg = tvshop_module:get_car_modify_data()
  self._car_infos = tvshop_module:get_car_data()
  self._color_active_index = {}
  self._cur_car_id = 1
  self._cur_select_color = 0
  self._is_modifying = false
  self._navigating_to_car_modify = false
  self._navigating_to_luomi_shop = false
  self._is_closing = false
  self:_get_all_npc()
  self._coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item, {coin_id = 200003, auto_update = false})
  self._star_coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item_1, {coin_id = 30200, auto_update = false})
end

function M:on_enable()
  base.on_enable(self)
  CsGameplayUtilitiesSceneUtil.SuspendWorldTerrain()
  self._is_in_starsea_scene = CsStarExplorePrepareModuleUtil.IsCurrentSceneStarSeaRelated()
  EventCenter.Broadcast(EventID.LuaSetOverheadHintShowState, true)
  local local_galaxy_id = self._is_in_starsea_scene and CsStarExplorePrepareModuleUtil.GetLocalGalaxyId() or CsStarExplorePrepareModuleUtil.GetLocalPlayerGalaxyId()
  if local_galaxy_id == 0 then
    local_galaxy_id = CsStarExplorePrepareModuleUtil.GetLocalPlayerGalaxyId()
  end
  if not_null(local_galaxy_id) then
    local galaxy_data = star_explore_module:get_all_galaxy_datas()[local_galaxy_id]
    if not_null(galaxy_data) and not galaxy_data.IsUncovered then
      CsStarExplorePrepareModuleUtil.StellarSeaGalaxyTravelNoteOpenedReportReq()
    end
  end
  self.sort_npc_ids = {}
  self.enable_npcs = {}
  self.got_npc_ids = {}
  self.sort_unable_npc_ids = {}
  self.npc_id = {}
  CsCoroutineManagerUtil.InvokeAfterFrames(3, function()
    CsBlackScreenManagerUtil.HideBlackScreen(0.2)
  end)
  UIUtil.set_active(self._trans_npc_select_panel, false)
  CsUISceneManagerUtil.ChangeCameraState(self._star_explore_main)
  self._cur_special_star_door_progress = CsStarExploreModuleUtil.GetSpecialStarDoorUnlockProgress()
  self:_set_local_info()
  self:_set_progress_info()
  self:_get_modify_data()
  self:_get_npcs()
  self:_get_npc_id()
  self:create_player_entity()
  UIUtil.set_active(self._trans_pop, false)
  UIUtil.set_active(self._btn_select_first, not self.npc_id[1])
  UIUtil.set_active(self._btn_select_second, not self.npc_id[2])
  local icon = UIUtil.find_trans(self.trans, "Content/GoPagePanel/Top/Title/Img")
  if not_null(icon) then
    UIUtil.set_active(icon, false)
  end
  if 1 <= back_bag_module:get_item_num(30200) then
    UIUtil.set_text(self._txt_cost_num, "<style=Need_Enough>" .. TextMapFormatUtil.FormatInteger(1) .. "</style>")
  else
    UIUtil.set_text(self._txt_cost_num, "<style=Need_Lack>" .. TextMapFormatUtil.FormatInteger(1) .. "</style>")
  end
  if not is_null(self._reddot) then
    self._reddot:ShowRedPoint(red_point_util:car_upgrade_red_point_state())
  end
  self._navigating_to_car_modify = false
  if not is_null(self._btn_car) then
    self._btn_car.interactable = true
  end
  self._navigating_to_luomi_shop = false
  self._is_closing = false
  self._occupy_npcs = {}
  for npc_id, _ in pairs(self.sort_npc_ids) do
    table.insert(self._occupy_npcs, npc_id)
  end
  if not self._is_in_starsea_scene then
    CsStarExplorePrepareModuleUtil.SetNpcStateOccupy(true, self._occupy_npcs)
  end
  UIUtil.set_text_by_id(self._txt_battery_exchange, "UI_StarSea_ExchangeTickets")
  CsShopModuleUtil.TVShopQuerySelfReq()
end

function M:_get_start_layer_cfg()
  local selected_layer_id = self:_get_selected_layer_id()
  local layer_cfg_table = ExcelDataUtil.get_table(typeof(BStellarSeaLayerCfg)) or {}
  local entry_cfg
  for _, cfg in pairs(layer_cfg_table) do
    if selected_layer_id ~= 0 and cfg.id == selected_layer_id then
      return cfg
    end
    if cfg.galaxyid == self._local_galaxy_id and cfg.layer == 1 then
      entry_cfg = cfg
    end
  end
  return entry_cfg
end

function M:_set_local_info()
  if self._is_in_starsea_scene then
    self._local_galaxy_id = CsStarExplorePrepareModuleUtil.GetLocalGalaxyId()
  else
    self._local_galaxy_id = CsStarExplorePrepareModuleUtil.GetLocalPlayerGalaxyId()
  end
  if self._local_galaxy_id == 0 then
    self._local_galaxy_id = 1
  end
  self._layer_cfg = self:_get_start_layer_cfg()
  if not_null(self._layer_cfg) and not_null(self._layer_cfg.name) then
    UIUtil.set_text(self._txt_go_name, self._layer_cfg.name)
  end
  local local_player_uid = CsStarExplorePrepareModuleUtil.GetLocalPlayerUID()
  local is_from_self_island = player_module:get_player_uid() == local_player_uid
  self._ui_go_state:SetState(is_from_self_island and 0 or 1)
  UIUtil.set_text_by_id(self._txt_go_desc, is_from_self_island and "StarExplorePage_text_goto_1" or "StarExplorePage_text_goto_2")
  local player_sync_data = CsSocialModuleUtil.GetPlayerSyncDataByUid(local_player_uid)
end

function M:_set_progress_info()
  if not_null(self._galaxy_cfg) then
    UIUtil.set_text_by_id(self._txt_progress_title, "StellarSea_ProgressRecord")
  end
  UIUtil.set_image(self._img_progress_coin, ExcelDataUtil.get_value(typeof(BItemCfg), back_bag_module.coin_type.star_sea_coin).icon, self:get_load_proxy())
  UIUtil.set_image(self._img_progress_pop_coin, ExcelDataUtil.get_value(typeof(BItemCfg), back_bag_module.coin_type.star_sea_coin).icon, self:get_load_proxy())
  self._hexia_galaxy_data = CsStarExplorePrepareModuleUtil.GetGalaxyData(1)
  local progress_level = self._hexia_galaxy_data.FarthestLayer
  local progress_max_level = 2
  local progress_coin = self._hexia_galaxy_data.TokenProgress.Current
  local total_coin = self._hexia_galaxy_data.TokenProgress.Goal
  local progress_total_gate = self._hexia_galaxy_data.GateProgress.Goal
  local progress_cur_gate = self._hexia_galaxy_data.GateProgress.Current
  local is_unlock = self._hexia_galaxy_data.IsUncovered
  local npc_team = {}
  if self._hexia_galaxy_data.NpcTeam then
    npc_team = self._hexia_galaxy_data.NpcTeam.NpcIdList
  end
  self._hexia_info = {
    progress_level = progress_level,
    progress_max_level = progress_max_level,
    progress_coin = progress_coin,
    total_coin = total_coin,
    progress_total_gate = progress_total_gate,
    progress_cur_gate = progress_cur_gate,
    npc_team = npc_team,
    is_unlock = is_unlock
  }
  self._tafa_galaxy_data = CsStarExplorePrepareModuleUtil.GetGalaxyData(2)
  progress_level = self._tafa_galaxy_data.FarthestLayer
  progress_max_level = 2
  progress_coin = self._tafa_galaxy_data.TokenProgress.Current
  total_coin = self._tafa_galaxy_data.TokenProgress.Goal
  progress_total_gate = self._tafa_galaxy_data.GateProgress.Goal
  progress_cur_gate = self._tafa_galaxy_data.GateProgress.Current
  is_unlock = self._tafa_galaxy_data.IsUncovered
  npc_team = {}
  if self._tafa_galaxy_data.NpcTeam then
    npc_team = self._tafa_galaxy_data.NpcTeam.NpcIdList
  end
  self._tafa_info = {
    progress_level = progress_level,
    progress_max_level = progress_max_level,
    progress_coin = progress_coin,
    total_coin = total_coin,
    progress_total_gate = progress_total_gate,
    progress_cur_gate = progress_cur_gate,
    npc_team = npc_team,
    is_unlock = is_unlock
  }
  if self._local_galaxy_id == 1 then
    UIUtil.set_text(self._txt_progress_level, self._hexia_info.progress_level == 0 and "--" or TextMapFormatUtil.FormatInteger(self._hexia_info.progress_level))
    self._layer_state:SetState(self._hexia_info.progress_level < 3 and 0 or 1)
    UIUtil.set_text(self._txt_progress_land, TextMapFormatUtil.FormatInteger(self._hexia_info.progress_cur_gate) .. "/" .. TextMapFormatUtil.FormatInteger(self._hexia_info.progress_total_gate))
    self._island_state:SetState(self._hexia_info.progress_cur_gate < self._hexia_info.progress_total_gate and 0 or 1)
    UIUtil.set_text(self._txt_progress_coin, TextMapFormatUtil.FormatInteger(self._hexia_info.progress_coin) .. "/" .. TextMapFormatUtil.FormatInteger(self._hexia_info.total_coin))
    self._coin_state:SetState(self._hexia_info.progress_coin < self._hexia_info.total_coin and 0 or 1)
  elseif self._local_galaxy_id == 2 then
    UIUtil.set_text(self._txt_progress_level, self._tafa_info.progress_level == 0 and "--" or TextMapFormatUtil.FormatInteger(self._tafa_info.progress_level))
    self._layer_state:SetState(self._tafa_info.progress_level < 3 and 0 or 1)
    UIUtil.set_text(self._txt_progress_land, TextMapFormatUtil.FormatInteger(self._tafa_info.progress_cur_gate) .. "/" .. TextMapFormatUtil.FormatInteger(self._tafa_info.progress_total_gate))
    self._island_state:SetState(self._tafa_info.progress_cur_gate < self._tafa_info.progress_total_gate and 0 or 1)
    UIUtil.set_text(self._txt_progress_coin, TextMapFormatUtil.FormatInteger(self._tafa_info.progress_coin) .. "/" .. TextMapFormatUtil.FormatInteger(self._tafa_info.total_coin))
    self._coin_state:SetState(self._tafa_info.progress_coin < self._tafa_info.total_coin and 0 or 1)
  end
  self:_set_pop_info(1)
end

function M:_set_pop_info(galaxy_id)
  if galaxy_id == 1 then
    UIUtil.set_text_by_id(self._txt_pop_title, "StellarSea_FourMajorAreasProgress", ExcelDataUtil.get_value(typeof(BStellarSeaGalaxyCfg), 1).galaxyname)
    UIUtil.set_text(self._txt_grogress_pop_level, "<color=#dcb044>" .. TextMapFormatUtil.FormatInteger(self._hexia_info.progress_level) .. "<color=#695c3a>")
    UIUtil.set_text(self._txt_progress_pop_land, "<color=#dcb044>" .. TextMapFormatUtil.FormatInteger(self._hexia_info.progress_cur_gate) .. "<color=#695c3a>" .. "/" .. TextMapFormatUtil.FormatInteger(self._hexia_info.progress_total_gate))
    UIUtil.set_text(self._txt_progress_pop_coin, "<color=#dcb044>" .. TextMapFormatUtil.FormatInteger(self._hexia_info.progress_coin) .. "<color=#695c3a>" .. "/" .. TextMapFormatUtil.FormatInteger(self._hexia_info.total_coin))
  elseif galaxy_id == 2 then
    UIUtil.set_text_by_id(self._txt_pop_title, "StellarSea_FourMajorAreasProgress", ExcelDataUtil.get_value(typeof(BStellarSeaGalaxyCfg), 2).galaxyname)
    UIUtil.set_text(self._txt_grogress_pop_level, "<color=#dcb044>" .. TextMapFormatUtil.FormatInteger(self._tafa_info.progress_level) .. "<color=#695c3a>")
    UIUtil.set_text(self._txt_progress_pop_land, "<color=#dcb044>" .. TextMapFormatUtil.FormatInteger(self._tafa_info.progress_cur_gate) .. "<color=#695c3a>" .. "/" .. TextMapFormatUtil.FormatInteger(self._tafa_info.progress_total_gate))
    UIUtil.set_text(self._txt_progress_pop_coin, "<color=#dcb044>" .. TextMapFormatUtil.FormatInteger(self._tafa_info.progress_coin) .. "<color=#695c3a>" .. "/" .. TextMapFormatUtil.FormatInteger(self._tafa_info.total_coin))
  end
end

function M:on_disable()
  base.on_disable(self)
  if not self._navigating_to_luomi_shop and not self._navigating_to_car_modify and not self._is_closing then
    CsBlackScreenManagerUtil.HideBlackScreen(0)
  end
  CsGameplayUtilitiesSceneUtil.ResumeWorldTerrain()
  self:turn_off_npc_slot_light()
  self:remove_all_entity()
  self:_remove_player_entity()
  CsSettingManagerUtil.EnableSphereLand = true
  if not self._is_in_starsea_scene then
    CsStarExplorePrepareModuleUtil.SetNpcStateOccupy(false, self._occupy_npcs)
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.UpdateCoinData, function()
    self._coin_view:refresh()
    self._star_coin_view:refresh()
    if not is_null(self._reddot) then
      self._reddot:ShowRedPoint(red_point_util:car_upgrade_red_point_state())
    end
  end)
  self:add_evt_listener(EventID.LuaChangePacket, function()
    self._coin_view:refresh()
    self._star_coin_view:refresh()
    if not is_null(self._reddot) then
      self._reddot:ShowRedPoint(red_point_util:car_upgrade_red_point_state())
    end
  end)
  self:add_evt_listener(EventID.CarLevelChange, function()
    if not is_null(self._reddot) then
      self._reddot:ShowRedPoint(red_point_util:car_upgrade_red_point_state())
    end
  end)
end

function M:_open_luomi_shop()
  if tvshop_module:try_block_tv_shop_with_tip() then
    return
  end
  if self._navigating_to_luomi_shop or self._is_closing then
    return
  end
  self._navigating_to_luomi_shop = true
  EventCenter.Broadcast(EventID.LuaRemoveBubblePage, nil)
  local selected_layer_id = self:_get_selected_layer_id()
  local selected_npc_ids = {
    self.npc_id[1] or 0,
    self.npc_id[2] or 0
  }
  CsBlackScreenManagerUtil.ShowBlackScreen(0.25, Color.black, function()
    if tvshop_module:try_block_tv_shop_with_tip() then
      self._navigating_to_luomi_shop = false
      CsBlackScreenManagerUtil.HideBlackScreen(0.25, nil, 0.5)
      return
    end
    CsUISceneManagerUtil.ChangeCameraState("FreeLook")
    UIManagerInstance:close(self.guid)
    UIManagerInstance:open("UI/TVShopping/TVShoppingNewPage", {
      tab_type = tvshop_module.TabsType.TvShopTabsLuomi,
      enter_by_ad = false,
      from_star_explore = true,
      selected_layer_id = selected_layer_id,
      selected_npc_ids = selected_npc_ids,
      item_id = 30200
    })
    CsBlackScreenManagerUtil.HideBlackScreen(0.25, nil, 0.5)
  end)
end

function M:_on_btn_battery_exchange_click()
  self:_open_luomi_shop()
end

function M:_close_with_black_screen(before_close_cb)
  if self._is_closing or self._navigating_to_luomi_shop or self._navigating_to_car_modify then
    return
  end
  self._is_closing = true
  EventCenter.Broadcast(EventID.LuaRemoveBubblePage, nil)
  CsBlackScreenManagerUtil.ShowBlackScreen(0.25, Color.black, function()
    if before_close_cb then
      before_close_cb()
    end
    CsUISceneManagerUtil.ChangeCameraState("FreeLook")
    CsCoroutineManagerUtil.InvokeAfterFrames(3, function()
      EventCenter.Broadcast(EventID.LuaOnStarExplorePrepareReturn, 1)
    end)
    UIManagerInstance:close(self.guid)
    CsBlackScreenManagerUtil.HideBlackScreen(0.25, nil, 0.5)
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
  self:bind_callback(self._btn_close, function()
    self:_close_with_black_screen()
  end)
  self:bind_callback(self._btn_select_first, function()
    self:_show_select_panel(1)
    self:_remove_player_entity()
  end)
  self:bind_callback(self._btn_select_second, function()
    self:_show_select_panel(2)
    self:_remove_player_entity()
  end)
  self:bind_callback(self._btn_big_select_first, function()
    self:_show_select_panel(1)
    self:_remove_player_entity()
  end)
  self:bind_callback(self._btn_big_select_second, function()
    self:_show_select_panel(2)
    self:_remove_player_entity()
  end)
  self:bind_callback(self._btn_go, function()
    if self._is_in_starsea_scene then
      self:_handle_go_btn_click()
      return
    end
    if CsGameplayUtilitiesUtil.IsPlayerBagFull() then
      UIUtil.show_tips_by_text_id("Bag_OperationFailTips_Full")
      return
    end
    if CsNPCManagerUtil.GetInvitedNpcId() ~= 0 then
      npc_module:show_release_following_npc_tip(3, pack(self, M._check_battery_before_go))
    else
      self:_check_battery_before_go()
    end
  end)
  self:bind_callback(self._btn_progress, function()
    self:_show_popu_panel()
  end)
  self:bind_callback(self._btn_car, function()
    if self._navigating_to_car_modify or self._is_closing then
      return
    end
    self._navigating_to_car_modify = true
    if not is_null(self._btn_car) then
      self._btn_car.interactable = false
    end
    EventCenter.Broadcast(EventID.LuaRemoveBubblePage, nil)
    CsBlackScreenManagerUtil.ShowBlackScreen(0.25, Color.black, function()
      CsUISceneManagerUtil.ChangeCameraState("FreeLook")
      UIManagerInstance:close(self.guid)
      UIManagerInstance:open("UI/TVShopping/CarModifyNewPage", "star_explore")
      CsBlackScreenManagerUtil.HideBlackScreen(0.25, nil, 0.5)
    end)
  end)
  self:bind_callback(self._btn_battery_exchange, pack(self, M._on_btn_battery_exchange_click))
end

function M:_show_popu_panel()
  if is_null(self._popu_panel) then
    self._popu_panel = self:add_panel(self._popu_cls, self._trans_pop)
  end
  self._popu_panel:set_active(true)
end

function M:create_player_entity()
  if is_null(self._player_guid) then
    self._player_guid = CsStarExplorePrepareModuleUtil.CreatePlayerEntity(Vector3(self.player_root.position.x, self.player_root.position.y, self.player_root.position.z), self.player_root.rotation)
  end
end

function M:_check_battery_before_go()
  if back_bag_module:get_coin_or_item_num(BATTERY_ITEM_ID) >= 10 then
    self:_handle_go_btn_click()
    return
  end
  local goods = self:_get_goods_by_item_id(BATTERY_ITEM_ID)
  local has_battery = back_bag_module:get_coin_or_item_num(BATTERY_ITEM_ID) >= 1
  local has_exchange_times = goods ~= nil and (goods.SoldNum or 0) < (goods.LimitNum or 0)
  local is_coin_enough = goods ~= nil and CsPacketModuleUtil.GetCoinCountById(goods.CostTokenId or 0) >= (goods.Price or 0)
  if has_exchange_times and is_coin_enough then
    self:_show_battery_exchange_tip(goods)
  elseif has_battery then
    self:_handle_go_btn_click()
  elseif has_exchange_times and not is_coin_enough then
    self:_show_battery_lack_tip("StellarSea_DepartConfirm_ContinueAsk_2")
  else
    self:_show_battery_lack_tip("StellarSea_DepartConfirm_ContinueAsk")
  end
end

function M:_show_battery_exchange_tip(goods)
  local anchor_num = string.format("<color=#d2a436>%s</color>", TextMapFormatUtil.FormatInteger(back_bag_module:get_coin_or_item_num(BATTERY_ITEM_ID)))
  local exchanges_left = TextMapFormatUtil.FormatInteger((goods.LimitNum or 0) - (goods.SoldNum or 0))
  UIManagerInstance:open("UI/StarExplore/StarExploreNpcTipsPopup", {
    title = UIUtil.get_text_by_id("StellarSea_DepartConfirm_Title"),
    content = UIUtil.get_text_by_id("StellarSea_DepartConfirm_AnchorCount", anchor_num) .. "\n" .. UIUtil.get_text_by_id("StellarSea_DepartConfirm_ExchangeRemain", exchanges_left) .. "\n" .. UIUtil.get_text_by_id("StellarSea_DepartConfirm_ExchangeAsk"),
    icon = "UISprite/Load/RoleItem/0005Npc_Shasha_s",
    show_close_btn = true,
    yes_callback = pack(self, M._open_luomi_shop),
    no_callback = pack(self, M._handle_go_btn_click),
    yes_text = UIUtil.get_text_by_id("StellarSea_DepartConfirm_Exchange_Btn"),
    no_text = UIUtil.get_text_by_id("StellarSea_DepartConfirm_Direct_Btn"),
    coin_ids = {200003, 30200}
  })
end

function M:_show_battery_lack_tip(ask_text_id)
  local anchor_num = string.format("<color=#ea7354>%s</color>", TextMapFormatUtil.FormatInteger(back_bag_module:get_coin_or_item_num(BATTERY_ITEM_ID)))
  UIManagerInstance:open("UI/StarExplore/StarExploreNpcTipsPopup", {
    title = UIUtil.get_text_by_id("StellarSea_DepartConfirm_Title"),
    content = UIUtil.get_text_by_id("StellarSea_DepartConfirm_AnchorCount", anchor_num) .. "\n" .. UIUtil.get_text_by_id(ask_text_id or "StellarSea_DepartConfirm_ContinueAsk"),
    icon = "UISprite/Load/RoleItem/0005Npc_Shasha_s",
    yes_callback = pack(self, M._handle_go_btn_click),
    yes_text = UIUtil.get_text_by_id("StellarSea_DepartConfirm_Still_Btn"),
    no_text = UIUtil.get_text_by_id("StellarSea_DepartConfirm_Cancel_Btn"),
    coin_ids = {200003, 30200}
  })
end

function M:_handle_go_btn_click()
  if is_null(self.npc_id[1]) then
    self.npc_id[1] = 0
  end
  if is_null(self.npc_id[2]) then
    self.npc_id[2] = 0
  end
  if self._is_in_starsea_scene then
    self:_close_with_black_screen(function()
      CsStarExplorePrepareModuleUtil.ApplyStellarTeamChange(self.npc_id)
    end)
  else
    EventCenter.Broadcast(EventID.LuaOnStarExplorePrepareReturn, 0)
    CsStarExplorePrepareModuleUtil.StellarSeaSetNpcTeamReq(self.npc_id)
    CsStarSeaUtil.StartOnceStellarSea(self:_get_selected_layer_id())
  end
end

function M:_get_selected_layer_id()
  local extra_data = self:get_extra_data()
  if type(extra_data) ~= "table" then
    return 0
  end
  return extra_data.selected_layer_id or 0
end

function M:_remove_player_entity()
  if not is_null(self._player_guid) then
    EntityUtil.destroy_entity_by_guid(self._player_guid)
  end
  self._player_guid = nil
end

function M:_set_selected_npc()
  for seq, id in pairs(self.npc_id) do
    if not is_null(self.enable_npcs[id]) then
      self:set_npc_model(seq, true, id)
    end
  end
end

function M:_get_preselected_npc_team()
  local extra_data = self:get_extra_data()
  if type(extra_data) ~= "table" or type(extra_data.selected_npc_ids) ~= "table" then
    return nil
  end
  local npc_team = {}
  for sequence = 1, 2 do
    local npc_id = extra_data.selected_npc_ids[sequence]
    if npc_id ~= nil and npc_id ~= 0 then
      npc_team[sequence - 1] = npc_id
    end
  end
  return npc_team
end

function M:_get_npc_id()
  local npc_team = self:_get_preselected_npc_team()
  local has_preselected = npc_team ~= nil
  if has_preselected then
  elseif self._is_in_starsea_scene then
    npc_team = {}
    local team_list = CsStarSeaManagerV2Util.TeamNpcIdList
    if team_list ~= nil and team_list.Count ~= nil then
      for i = 0, team_list.Count - 1 do
        npc_team[i] = team_list[i]
      end
    end
  elseif self._local_galaxy_id == 1 then
    npc_team = self._hexia_info.npc_team
  elseif self._local_galaxy_id == 2 then
    npc_team = self._tafa_info.npc_team
  else
    npc_team = {}
  end
  if not has_preselected and not player_module:is_local_player_scene_owner() then
    npc_team = {}
  end
  if npc_team[0] then
    local npc_f = npc_team[0]
    if has_preselected or not is_null(self.enable_npcs[npc_f]) and star_explore_common_npc_item.is_npc_selectable(npc_f) then
      self.npc_id[1] = npc_f
      self:set_npc_model(1, true, npc_f)
      UIUtil.set_active(self._btn_select_first, false)
    else
      UIUtil.set_active(self._btn_select_first, true)
    end
  end
  if npc_team[1] then
    local npc_s = npc_team[1]
    if has_preselected or not is_null(self.enable_npcs[npc_s]) and star_explore_common_npc_item.is_npc_selectable(npc_s) then
      self.npc_id[2] = npc_s
      self:set_npc_model(2, true, npc_s)
      UIUtil.set_active(self._btn_select_second, false)
    else
      UIUtil.set_active(self._btn_select_second, true)
    end
  end
end

function M:set_npc_model(sequence, show, id)
  if not is_null(self.config_id_map_guid[id]) and show then
    return
  end
  local root = sequence == 1 and self.npc_first_root or self.npc_second_root
  if show then
    local guid = CsStarExplorePrepareModuleUtil.CreateNpcEntity(tonumber(id), Vector3(root.position.x, root.position.y, root.position.z), root.rotation, true)
    self.config_id_map_guid[id] = guid
  elseif self.config_id_map_guid[id] then
    EventCenter.Broadcast(EventID.LuaRemoveBubblePage, tonumber(self.config_id_map_guid[id]))
    EntityUtil.destroy_entity_by_guid(self.config_id_map_guid[id])
    self.config_id_map_guid[id] = nil
  end
end

function M:clear_car_obj()
  UIUtil.remove_all_child(self.car_root)
end

function M:load_car_obj()
  self:clear_car_obj()
  UIUtil.set_active(self.car_root, true)
  self:load_prefab_async(self._car_infos[1].carassetpath, function(go)
    go.transform:SetParent(self.car_root, false)
    UIUtil.set_active(go, true)
    self._car_model = go
    if table.count(self._renders) <= 0 then
      self:_get_renders()
    end
    if self._is_modifying then
      self:_set_renders_material(UIUtil.get_material(self._car_customization_option_cfg[self._cur_car_id][self._cur_select_color].assetpath, self:get_load_proxy()))
    else
      self:_set_renders_material(UIUtil.get_material(self._car_customization_option_cfg[self._cur_car_id][self._color_active_index[self._cur_car_id]].assetpath, self:get_load_proxy()))
    end
  end, self.car_root, false)
end

function M:_get_renders()
  if is_null(self._car_model) then
    return
  end
  local cs_root = UIUtil.find_trans(self._car_model.transform, "Art/Item_4Car_huanxuexiaoche_lodroot")
  if is_null(cs_root) then
    return
  end
  self.renders = list_to_table(CsCarModificationModuleUtil.GetCarRenderers(cs_root))
end

function M:_set_renders_material(material)
  if not material then
    return
  end
  if not self.renders then
    return
  end
  for _, render in ipairs(self.renders) do
    if not is_null(render) then
      local materials = render.materials
      if materials then
        materials[0] = material
        render.materials = materials
      end
    end
  end
end

function M:_get_modify_data()
  local car_infos = dic_to_table(CsCarModificationModuleUtil.GetCarInfos())
  for car_id, info in pairs(car_infos) do
    if info.PendingCustomizationIndexList.Count > 0 then
      self._is_modifying = true
    end
    for i = 0, info.CustomizationList.Count - 1 do
      if info.CustomizationList[i].CustomizationType == 1 then
        self._color_active_index[car_id] = info.CustomizationList[i].ActiveOptionIndex
      end
    end
  end
end

function M:_get_all_npc()
  self.all_npcs = ExcelDataUtil.get_table(typeof(BNpcCfg) or {}) or {}
end

function M:_get_npcs()
  self.got_npc_ids = dic_to_table(CsStarExplorePrepareModuleUtil.GetAllNpc())
  for id, npc in pairs(self.all_npcs) do
    if CsStarExplorePrepareModuleUtil.IsCanTakeStarSea(id, WorldOccupyType.WorldOccupyStellar) and self.got_npc_ids[id] then
      self.enable_npcs[id] = npc
      table.insert(self.sort_npc_ids, id)
    end
    if self.got_npc_ids[id] and not CsStarExplorePrepareModuleUtil.IsCanTakeStarSea(id, WorldOccupyType.WorldOccupyStellar) then
      table.insert(self.sort_unable_npc_ids, id)
    end
  end
  table.sort(self.sort_npc_ids, function(a, b)
    return CsNpcGrowthModuleUtil.GetNpcFavourLv(a) > CsNpcGrowthModuleUtil.GetNpcFavourLv(b)
  end)
  table.sort(self.sort_unable_npc_ids, function(a, b)
    return CsNpcGrowthModuleUtil.GetNpcFavourLv(a) > CsNpcGrowthModuleUtil.GetNpcFavourLv(b)
  end)
  for _, id in pairs(self.sort_unable_npc_ids) do
    table.insert(self.sort_npc_ids, id)
  end
end

function M:remove_all_entity()
  for _, guid in pairs(self.config_id_map_guid) do
    EventCenter.Broadcast(EventID.OnNpcBubbleRemove, tonumber(guid))
    EntityUtil.destroy_entity_by_guid(guid)
  end
  self.config_id_map_guid = {}
end

function M:remove_not_confirm_npc()
  for id, guid in pairs(self.config_id_map_guid) do
    if id ~= self.npc_id[1] and id ~= self.npc_id[2] then
      EventCenter.Broadcast(EventID.LuaRemoveBubblePage, tonumber(guid))
      EntityUtil.destroy_entity_by_guid(guid)
      self.config_id_map_guid[id] = nil
    end
  end
end

function M:_show_select_panel(npc_select)
  if is_null(self._npc_select_panel) then
    self._npc_select_panel = self:add_panel(star_explore_npc_select_panel_class, self._trans_npc_select_panel)
  end
  self:show_npc_select_panel(true, npc_select)
end

function M:refresh_npc_slot_light(sequence)
  if is_null(self._npc_slot_light_group) then
    return
  end
  for slot = 1, 2 do
    local state = slot == sequence and NPC_SLOT_LIGHT_STATE_BRIGHT or NPC_SLOT_LIGHT_STATE_GLOOMY
    self._npc_slot_light_group:SetChannelState(slot - 1, state)
  end
end

function M:turn_off_npc_slot_light()
  if is_null(self._npc_slot_light_group) then
    return
  end
  self._npc_slot_light_group:TurnOffAllChannels()
end

function M:show_npc_select_panel(show, npc_select)
  UIUtil.set_active(self._trans_go, not show)
  self._npc_select_panel:set_active(show)
  if npc_select then
    self._npc_select_panel:set_npc_select(npc_select)
  end
  if not show then
    self:turn_off_npc_slot_light()
  end
  UIUtil.set_active(self._btn_select_first, not self.npc_id[1])
  UIUtil.set_active(self._btn_select_second, not self.npc_id[2])
  if show then
    CsUISceneManagerUtil.ChangeCameraState(self._star_explore_npc)
  else
    CsUISceneManagerUtil.ChangeCameraState(self._star_explore_main)
    self:_set_selected_npc()
  end
end

function M:_get_goods_by_item_id(item_id)
  local server_data = tvshop_module:get_tvshop_data()
  if server_data == nil then
    return nil
  end
  for _, page_data in ipairs(array_to_table(server_data.PageList)) do
    for _, goods in ipairs(array_to_table(page_data.GoodList)) do
      if goods.ItemConfigId == item_id then
        return goods
      end
    end
  end
  return nil
end

return M
