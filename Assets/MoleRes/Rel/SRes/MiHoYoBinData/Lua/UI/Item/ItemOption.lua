item_module = item_module or {}

local function _decorate(option_value, option)
  lua_event_module:send_event(lua_event_module.event_type.bag_unselect_item)
  lua_event_module:send_event(lua_event_module.event_type.set_backpack_camera_reset)
  open_lua_ui_module:open_lua_ui(open_lua_ui_module.lua_ui_type.area_select_tool, {option_value})
  return false
end

local function _put_down(option_value, option)
  local dropSuccess, failResult
  if option_value.Count > 1 then
    local function callback(use_num)
      dropSuccess, failResult = CsPacketModuleUtil.DropItem(option_value, IdType.Drop, use_num)
      
      if dropSuccess then
      else
        item_module:_show_drop_item_fail_tips(failResult, IdType.Drop)
      end
    end
    
    item_module:open_bag_item_num_dialog(option.name, back_bag_module:get_item_num_by_guid(option_value.GUID), callback)
  else
    dropSuccess, failResult = CsPacketModuleUtil.DropItem(option_value, IdType.Drop, 1)
    if dropSuccess then
    else
      item_module:_show_drop_item_fail_tips(failResult, IdType.Drop)
    end
  end
end

local function _plant(option_value, option)
  local is_plant = 1
  if player_module:get_player_data() then
    is_plant = player_module:get_player_data():OnClickPlantItem(option_value.ConFigID, option_value.GUID)
  end
  if is_plant == 0 then
    EventCenter.Broadcast(EventID.UIPlantItem, option_value)
    return true
  elseif is_plant == 1 then
    return true
  else
    return false
  end
end

local function _show_off(option_value, option)
  CsGameplayUtilitiesExhibitionUtil.StartExHiBit(option_value.GUID)
  return true
end

local function _pick_up(option_value, option)
  local guid = player_module:get_player_guid()
  CsToolUtil.EquipToolByMakeGuid(guid, option_value.MakeGUID)
  return true
end

local function _bury(option_value, option)
  EventCenter.Broadcast(EventID.UIBuryItem, option_value)
  return true
end

local function _put_away(option_value, option)
  local guid = player_module:get_player_guid()
  local held_item = CsPacketModuleUtil.GetHeldItemInStack(option_value)
  local make_guid = is_null(held_item) and option_value.MakeGUID or held_item.MakeGUID
  CsToolUtil.UnequipToolSpecificByMakeGuid(guid, make_guid)
  return true
end

local function _open_xmeishe_xoidse(option_value, count)
  CsXmeisheXoidseModuleUtil.IsOpenFromBag = true
  item_module:play_eate_req(option_value, count)
end

local function _open(option_value, option)
  if item_module:is_photo(0, option_value.idCfg) then
    if item_module:is_npc_photo(0, option_value.idCfg) then
      local photo_cfg
      UIManagerInstance:open("UI/InGameLetter/PostcardDialog", photo_cfg)
    else
      local file_name = string.format("/Screenshot_%s_%s.png", player_module:get_player_uid(), option_value.MakeGUID)
      CsUIUtil.LoadDiskSprite(file_name, function(sprite)
        if sprite then
          item_module:open_photo_look_page(sprite)
        else
          UIUtil.show_tips_by_text_id("Item_PhotoIsRemove")
        end
      end)
    end
  elseif item_module:is_flyer(0, option_value.idCfg) then
    item_module:add_leaflet_data(option_value)
  elseif item_module:is_drift_box(0, option_value.idCfg) or item_module:is_paperplane(0, option_value.idCfg) or item_module:is_birthday_npc_gift(0, option_value.idCfg) then
    UIManagerInstance:open("UI/InGameLetter/DriftPaperPage", option_value)
  elseif item_module:is_xmeishe_xoidse(0, option_value.idCfg) then
    _open_xmeishe_xoidse(option_value, 1)
    return true
  else
    item_module:add_auto_eat_item(option_value)
    item_module:auto_use_recipe()
  end
end

local function _remember(option_value, option)
  if recipe_module:recipe_is_learn(option_value.ConFigID) then
    UIUtil.show_tips_by_text_id("Item_BookIsLearn")
  else
    item_module:learn_card_item(option_value, false)
  end
end

local function _put_on(option_value, option)
  local make_guid = option_value.MakeGUID
  item_module:set_clothe_equip_state(true, option_value.ConFigID, make_guid)
end

local function _npc_put_on(option_value, option)
  local make_guid = option_value.MakeGUID
  item_module:set_clothe_equip_state(true, option_value.ConFigID, make_guid, npc_module:get_cur_npc_cfg_id())
end

local function _take_off(option_value, option)
  item_module:set_clothe_equip_state(false, option_value.ConFigID, 0)
end

local function _decorate_walls_and_floors(option_value, option)
  local success = CsPacketModuleUtil.ReplaceIndoorFinishDataContainerEntity(option_value)
  if not success then
    UIUtil.show_tips_by_text_id("IndoorFinish_ReplaceFail")
  end
end

local function _use_blueprint(option_value, option)
  if item_module:is_task_item(0, option_value.idCfg) then
    item_module:add_auto_eat_item(option_value)
    item_module:auto_use_recipe()
    return true
  else
    lua_event_module:send_event(lua_event_module.event_type.hide_packet_page, nil)
    open_lua_ui_module:open_lua_ui(open_lua_ui_module.lua_ui_type.area_select_tool, {option_value})
  end
end

local function _store_in_warehouse(option_value, option)
  if back_bag_module:item_is_equip(option_value) then
    return false
  end
  if option_value.Count == 1 then
    local items_for_move = {
      [option_value.GUID] = 1
    }
    local items_for_check = {
      [option_value.ConFigID] = 1
    }
    warehouse_module:add_item_to_warehouse_req(warehouse_module.add_item_to_warehouse_type.home, items_for_move, items_for_check)
  else
    local function callback(use_num)
      local items_for_move = {
        [option_value.GUID] = use_num
      }
      local items_for_check = {
        [option_value.ConFigID] = use_num
      }
      warehouse_module:add_item_to_warehouse_req(warehouse_module.add_item_to_warehouse_type.home, items_for_move, items_for_check)
    end
    
    item_module:open_bag_item_num_dialog(option.name, option_value.Count, callback)
  end
end

local function _release_into_wild(option_value, option)
  CsPacketModuleUtil.SetReleaseIntoWildItem(option_value)
  CsPerformanceManagerUtil.ShowPerformance(3000080001)
end

local function _give_away(option_value, option)
  CsUIUtil.SendNpcGiftCheckReq(npc_module:get_cur_npc_id(), option_value.GUID, npc_module:get_cur_gift_reason())
end

local function _decorate_kitchenware(option_value, option)
  local dropSuccess, failResult = CsPacketModuleUtil.DropItem(option_value, 203, 1)
  if dropSuccess then
    return true
  else
    item_module:_show_drop_item_fail_tips(failResult, 203)
  end
  return false
end

local function _eat(option_value, option, on_eat)
  local function continue_eating()
    local txt_map_id = "Eat_Normal"
    
    if option_value.ConFigID == 2040002 then
      txt_map_id = "Eat_Rot"
    elseif option_value.StarLevel >= 3 then
      txt_map_id = "Eat_FullStar"
    else
      local food_info = option_value.FoodExtension
      if not is_null(food_info) then
        local bit = food_info.FlavorBitMask
        local is_tasty_or_wrong = false
        if math.get_bit(bit, item_module.food_flavor_bit.normal) == 1 then
          txt_map_id = "Eat_Normal"
        elseif math.get_bit(bit, item_module.food_flavor_bit.sweet) == 1 then
          txt_map_id = "Eat_Sweet"
        elseif math.get_bit(bit, item_module.food_flavor_bit.salty) == 1 then
          txt_map_id = "Eat_Salty"
        elseif math.get_bit(bit, item_module.food_flavor_bit.spicy) == 1 then
          txt_map_id = "Eat_Spicy"
        elseif math.get_bit(bit, item_module.food_flavor_bit.tasteless) == 1 then
          txt_map_id = "Eat_Unseasoned"
          is_tasty_or_wrong = true
        elseif math.get_bit(bit, item_module.food_flavor_bit.wrong_taste) == 1 then
          txt_map_id = "Eat_Weird"
          is_tasty_or_wrong = true
        end
        if math.get_bit(bit, item_module.food_flavor_bit.burnt) == 1 then
          if is_tasty_or_wrong then
            txt_map_id = "Eat_OverCookedAndTastyWrong"
          else
            txt_map_id = "Eat_OverCooked"
          end
        end
      end
    end
    CsPacketModuleUtil.EatFood(option_value)
    if on_eat ~= nil then
      on_eat(option_value)
    end
  end
  
  lua_event_module:send_event(lua_event_module.event_type.hide_packet_page, nil)
  cooking_module:check_strength_up_before_eat(option_value.MakeGUID, continue_eating)
  return false
end

local function _learn_recipe(option_value, option)
  local recipe_data = CsCookModuleUtil.GetCookRecipeDataById(option_value.ConFigID)
  if recipe_data ~= nil and recipe_data.Proficiency >= recipe_data.MaxProficiency then
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("Cook_Tips_LearnedMax"))
    return false
  end
  item_module:learn_card_item(option_value, true)
end

local function _hold_food_in_hand(option_value, option)
  local guid = player_module:get_player_guid()
  CsToolUtil.EquipToolByMakeGuid(guid, option_value.MakeGUID)
  return true
end

local function _give_gift(option_value, option)
  local self_guid = player_module:get_player_guid()
  local target_guid = CsReactionModuleUtil.InteractiveGiftTargetGuid
  if target_guid == 0 then
    Logger.LogWarning("[ItemOption._give_gift] InteractiveGiftTargetGuid is 0, abort")
    return false
  end
  CsToolUtil.EquipToolByMakeGuidWithCallback(self_guid, option_value.MakeGUID, function(is_success)
    if not is_success then
      Logger.LogWarning("[ItemOption._give_gift] EquipTool failed, skip StartHoldableShare")
      return
    end
    CsToolUtil.StartHoldableShare(target_guid)
  end)
  return true
end

local function _wrap_gift(option_value, option)
  local extra_data = {
    show_mode = back_bag_module.bag_show_type.gift,
    paper_guid = option_value.GUID
  }
  UIManagerInstance:open("UI/NpcBirthday/NpcBirthdayPacketWrapPage", extra_data)
  return true
end

local function _decorate_with_food_here(option_value, option)
  lua_event_module:send_event(lua_event_module.event_type.hide_packet_page, nil)
  open_lua_ui_module:open_lua_ui(open_lua_ui_module.lua_ui_type.area_select_tool, {option_value})
  return true
end

local function _use_expansion_board(option_value, option)
  if GameSceneUtility.IsExpansionBoardLimitReached() then
    UIUtil.show_tips_by_text_id("ExtendableBoard_Exceeds_Scene_Limit")
    return false
  end
  lua_event_module:send_event(lua_event_module.event_type.hide_packet_page, nil)
  open_lua_ui_module:open_lua_ui(open_lua_ui_module.lua_ui_type.area_select_tool, {option_value})
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.packet_use_expansion_board, "PacketUseExpansionBoard", {})
  return false
end

local function _emote(option_value, option)
  CommandUtil.AllocateLockAvatarCmd(1, true)
  CommandUtil.AllocateTryToggleItemCmd(1, true)
  CommandUtil.AllocateEntityAnimCmd(1, "Wave")
  CommandUtil.AllocateTryToggleItemCmd(1, false)
  return true
end

local function _sell(option_value, option)
  local items = {}
  for _, v in pairs(option_value) do
    items[v.server_data.GUID] = v.num
  end
  return CsPacketModuleUtil.PlaySellReq(items)
end

local function _task_submit(option_value, option)
  local lst_send_data = {}
  for guid, num in pairs(option_value.items) do
    if lst_send_data[guid] == nil and 0 < num then
      lst_send_data[guid] = 0
    end
    lst_send_data[guid] = lst_send_data[guid] + num
  end
  if option_value.is_delay_submit then
    CsPacketModuleUtil.SetDelayDeliveryItems(lst_send_data)
    lua_event_module:send_event(lua_event_module.event_type.item_option_delay_submit)
    return
  end
  lua_event_module:send_event(lua_event_module.event_type.item_option_submit_send, back_bag_module:handle_task_item_req(lst_send_data))
end

local function _donate(option_value, option)
  CsGalleryModuleUtil.ClearDonationPendingList()
  for _, v in pairs(option_value) do
    CsGalleryModuleUtil.AddDonationPendingItem(v)
  end
  return true
end

local function _replace_put_down(option_value, option)
  local dropSuccess, failResult = CsPacketModuleUtil.ReplaceAndDropTheItem(option_value, IdType.Drop, option_value.Count)
  if dropSuccess then
    back_bag_module:set_replace_item_type(back_bag_module.replace_item_type.drop)
  else
    item_module:_show_drop_item_fail_tips(failResult, IdType.Drop)
  end
end

local function _replace_release_into_wild(option_value, option)
  CsPacketModuleUtil.SetReleaseIntoWildItem(option_value)
  back_bag_module:set_replace_item_type(back_bag_module.replace_item_type.release)
  return true
end

local function _collection_submit(option_value, option)
  local lst_send_data = {}
  for guid, num in pairs(option_value.items) do
    if lst_send_data[guid] == nil and 0 < num then
      lst_send_data[guid] = 0
    end
    lst_send_data[guid] = lst_send_data[guid] + num
  end
  if option_value.is_delay_submit then
    CsPacketModuleUtil.SetDelayDeliveryItems(lst_send_data)
    lua_event_module:send_event(lua_event_module.event_type.item_option_delay_submit)
    return
  end
  lua_event_module:send_event(lua_event_module.event_type.item_option_submit_send, CsCollectionModuleUtil.TimeDiaryDonateReq(option_value.tracker_id, lst_send_data))
end

local function _common_submit(option_value, option)
  local lst_send_data = {}
  for guid, num in pairs(option_value.items) do
    if lst_send_data[guid] == nil and 0 < num then
      lst_send_data[guid] = 0
    end
    lst_send_data[guid] = lst_send_data[guid] + num
  end
  CsPacketModuleUtil.SetDelayDeliveryItems(lst_send_data)
  lua_event_module:send_event(lua_event_module.event_type.item_option_common_submit)
end

local function _equip_to_quick_slot(option_value, option)
  local stack_guid = CsPacketModuleUtil.GetStackGuidByItemGuid(option_value.GUID)
  local empty_slot_index = CsQuickFarmingModuleUtil.GetFirstEmptySlotIndex()
  if 0 < empty_slot_index then
    CsQuickFarmingModuleUtil.SetSlotData(empty_slot_index, stack_guid, option_value.ConFigID)
    return true
  else
    UIUtil.show_tips_by_text_id("QuickFarming_SlotFull_Tips")
  end
  return false
end

local function _unequip_from_quick_slot(option_value, option)
  local stack_guid = CsPacketModuleUtil.GetStackGuidByItemGuid(option_value.GUID)
  local slot_index = CsQuickFarmingModuleUtil.GetSlotIndexForStack(stack_guid)
  if slot_index <= 0 then
    slot_index = CsQuickFarmingModuleUtil.GetSlotIndexForItemId(option_value.ConFigID)
  end
  if 0 < slot_index then
    CsQuickFarmingModuleUtil.ClearSlotData(slot_index)
    return true
  end
  return false
end

local function _put_blueprint(option_value, option)
  lua_event_module:send_event(lua_event_module.event_type.hide_packet_page, nil)
  EventCenter.Broadcast(EventID.LuaOpenBlueprintAreaSelectPage, option_value)
  return false
end

local function open_favor_box(option_value, option)
  local all_npc_data = list_to_table(CsNpcGrowthModuleUtil.GetFavourGiftBoxNpcList())
  if all_npc_data and 0 < #all_npc_data then
    lua_event_module:send_event(lua_event_module.event_type.hide_packet_page, nil)
    local item_makeguid = option_value.MakeGUID
    local extra_data = {item_guid = item_makeguid, all_npc_data = all_npc_data}
    UIManagerInstance:open("UI/NpcFavour/FavorGiftPacket/FavorGiftPacketPage", extra_data)
  else
    UIUtil.show_tips_by_text_id("NpcFavourGiftBoxNoNpcTip")
  end
  return false
end

local function _put_into_creature_tank(option_value, option)
  CsCreatureTankModuleUtil.SceneCreatureTankInteractReq(option_value.MakeGUID)
  return false
end

local function _take_from_to_creature_tank(option_value, option)
  CsCreatureTankModuleUtil.SceneCreatureTankInteractReq(0)
  return false
end

local function blueprint_view_furniture(option_value, option)
  local blueprint_guid = option_value.BlueprintGuid
  UIManagerInstance:open("UI/Blueprint/BlueprintPackagePage", {blueprint_guid = blueprint_guid})
end

local function _view_organisms_in_creature_tank(option_value, option)
  local item = CsPacketModuleUtil.GetCreatureItemByCreatureTankGuid(option_value.GUID)
  item_module:open_item_info_dialog(item.ConFigID, item.Count, item)
  return false
end

local function _fertilize(option_value, option)
  lua_event_module:send_event(lua_event_module.event_type.hide_packet_page, nil)
  CsFarmingUtil.EquipFertFromBag(option_value.ConFigID)
  return false
end

local function _appraisal_submit(option_value, option)
  local popup = UIUtil.get_confirm_popup()
  local item_name = item_module:get_item_name_by_id(option_value.ConFigID)
  popup:set_texts(UIUtil.get_text_by_id("Appraisal_Doublecheck", item_name), UIUtil.get_text_by_id("Common_Accept"), UIUtil.get_text_by_id("Common_No"))
  popup:set_callbacks(function()
    CsSceneActivityModuleUtil.JoinAppraisalCompetition(galactic_bazaar_module:get_cur_activity_id(), option_value.GUID)
  end)
  popup:show()
  return false
end

local function _gift_table_put_down(option_value, option)
  local station_data = CsMainLandStationModuleUtil.StationData
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 143)
  if cfg ~= nil and cfg.value ~= 0 and station_data.DailyPutGiftCount >= cfg.value then
    UIUtil.show_tips_by_text_id("Gift_Interactive_Tips4")
    return false
  end
  local player_data = CsMainLandStationModuleUtil.PlayerData
  local host_uid = player_module:get_scene_owner_uid()
  if player_data.DailyPutGiftUidList:Contains(host_uid) then
    UIUtil.show_tips_by_text_id("Gift_Interactive_Tips3")
    return false
  end
  CsMainLandStationModuleUtil.PutStationGift(option_value.GUID, 1, function(is_suc)
    if is_suc then
      UIUtil.show_tips_by_text_id("Gift_Interactive_Tips12")
    end
  end)
  return true
end

local function _open_all_xmeishe_xoidse(option_value, option)
  _open_xmeishe_xoidse(option_value, option_value.Count)
  return true
end

local function _edit_sell_signboard(option_value, option)
  if CsGameplayUtilitiesEmergencySwitchUtil.IsSwitchOnByType(EmergencySwitchType.EmergencySwitchCloseHoldingSign) then
    CsGameplayUtilitiesEmergencySwitchUtil.ShowEmergencySwitchTip()
    return false
  end
  local sign_data = CsHoldingSignModuleUtil.GetEditSignData(true)
  sign_data.ConfigId = option_value.ConFigID
  sign_data.ConfigGuid = option_value.GUID
  UIManagerInstance:open("UI/SellSignboard/SellSignboardPage", {
    is_edit = true,
    sign_data = sign_data,
    uid = player_module:get_player_uid()
  })
  return true
end

local function _view_blueprint_design(option_value, option)
  UIManagerInstance:open("UI/Blueprint/BlueprintDesignPage", {
    blueprint_guid = option_value.BlueprintGuid
  })
  return false
end

local function _view_photo(option_value, option)
  local cfg_id = option_value.ConFigID
  local img_path = item_module:get_item_photo_image_path(cfg_id)
  if is_null(img_path) or img_path == "" then
    UIUtil.show_tips_by_text_id("Item_PhotoIsRemove")
    return false
  end
  item_module:open_photo_look_page(img_path)
  return false
end

local function _view_birthday_photo(option_value, option)
  if is_null(option_value) or is_null(option_value.PlayerPhotoExtension) then
    UIUtil.show_tips_by_text_id("Item_PhotoIsRemove")
    return false
  end
  local photo_key = option_value.PlayerPhotoExtension.PhotoKey
  if not string.is_valid(photo_key) then
    UIUtil.show_tips_by_text_id("Item_PhotoIsRemove")
    return false
  end
  UIManagerInstance:open("UI/InGameLetter/PhotoFramePage", {
    item_id = option_value.ConFigID,
    photo_key = photo_key,
    birthday_time = option_value.PlayerPhotoExtension.BirthdayTime
  })
  return false
end

local function _gift_bp_coupon(option_value, option)
  return theme_season_module:open_bp_gift_dialog(option_value.ConFigID)
end

local function _use_bp_coupon(option_value, option)
  theme_season_module:try_use_unlock_bp_item(option_value)
  return false
end

local SELECT_GIFT_PACK_CLAIM_DIALOG_PATH = "UI/ConfirmView/CommonGiftClaimDialog"

local function _open_select_gift_pack(option_value, option)
  UIManagerInstance:open(SELECT_GIFT_PACK_CLAIM_DIALOG_PATH, {
    item_data = option_value,
    gift_item_id = option_value.ConFigID
  })
  return false
end

local function _preview_select_gift_pack(option_value, option)
  item_module:open_n_choose_k_box_preview(option_value.ConFigID, option_value)
  return false
end

item_module.item_option_function_type = {
  decorate = 1,
  put_down = 2,
  plant = 3,
  show_off = 4,
  pick_up = 5,
  bury = 6,
  put_away = 7,
  open = 8,
  remember = 9,
  put_on = 10,
  take_off = 11,
  decorate_walls_and_floors = 12,
  use_blueprint = 13,
  store_in_warehouse = 14,
  release_into_wild = 15,
  give_away = 16,
  decorate_kitchenware = 17,
  eat = 18,
  learn_recipe = 19,
  hold_food_in_hand = 20,
  decorate_with_food_here = 21,
  use_expansion_board = 22,
  emote = 23,
  sell = 24,
  task_submit = 25,
  donate = 26,
  replace_put_down = 27,
  replace_release_into_wild = 28,
  collection_submit = 29,
  equip_to_quick_slot = 30,
  unequip_from_quick_slot = 31,
  common_submit = 32,
  put_blueprint = 33,
  open_favor_box = 34,
  put_into_creature_tank = 35,
  take_from_to_creature_tank = 36,
  blueprint_view_furniture = 37,
  view_organisms_in_creature_tank = 38,
  npc_put_on = 39,
  bridge_or_slope_furniture = 40,
  fertilize = 41,
  appraisal_submit = 42,
  gift_table_put_down = 43,
  open_all_xmeishe_xoidse = 45,
  edit_sell_signboard = 46,
  view_blueprint_design = 47,
  view_photo = 48,
  view_birthday_photo = 49,
  give_gift = 50,
  wrap_gift = 51,
  gift_bp_coupon = 52,
  use_bp_coupon = 53,
  open_select_gift_pack = 54,
  preview_select_gift_pack = 55
}
local item_option_functions = {
  [item_module.item_option_function_type.decorate] = _decorate,
  [item_module.item_option_function_type.put_down] = _put_down,
  [item_module.item_option_function_type.plant] = _plant,
  [item_module.item_option_function_type.show_off] = _show_off,
  [item_module.item_option_function_type.pick_up] = _pick_up,
  [item_module.item_option_function_type.bury] = _bury,
  [item_module.item_option_function_type.put_away] = _put_away,
  [item_module.item_option_function_type.open] = _open,
  [item_module.item_option_function_type.remember] = _remember,
  [item_module.item_option_function_type.put_on] = _put_on,
  [item_module.item_option_function_type.take_off] = _take_off,
  [item_module.item_option_function_type.decorate_walls_and_floors] = _decorate_walls_and_floors,
  [item_module.item_option_function_type.use_blueprint] = _use_blueprint,
  [item_module.item_option_function_type.store_in_warehouse] = _store_in_warehouse,
  [item_module.item_option_function_type.release_into_wild] = _release_into_wild,
  [item_module.item_option_function_type.give_away] = _give_away,
  [item_module.item_option_function_type.decorate_kitchenware] = _decorate_kitchenware,
  [item_module.item_option_function_type.eat] = _eat,
  [item_module.item_option_function_type.learn_recipe] = _learn_recipe,
  [item_module.item_option_function_type.hold_food_in_hand] = _hold_food_in_hand,
  [item_module.item_option_function_type.decorate_with_food_here] = _decorate_with_food_here,
  [item_module.item_option_function_type.use_expansion_board] = _use_expansion_board,
  [item_module.item_option_function_type.emote] = _emote,
  [item_module.item_option_function_type.sell] = _sell,
  [item_module.item_option_function_type.task_submit] = _task_submit,
  [item_module.item_option_function_type.donate] = _donate,
  [item_module.item_option_function_type.replace_put_down] = _replace_put_down,
  [item_module.item_option_function_type.replace_release_into_wild] = _replace_release_into_wild,
  [item_module.item_option_function_type.collection_submit] = _collection_submit,
  [item_module.item_option_function_type.equip_to_quick_slot] = _equip_to_quick_slot,
  [item_module.item_option_function_type.unequip_from_quick_slot] = _unequip_from_quick_slot,
  [item_module.item_option_function_type.common_submit] = _common_submit,
  [item_module.item_option_function_type.put_blueprint] = _put_blueprint,
  [item_module.item_option_function_type.open_favor_box] = open_favor_box,
  [item_module.item_option_function_type.put_into_creature_tank] = _put_into_creature_tank,
  [item_module.item_option_function_type.take_from_to_creature_tank] = _take_from_to_creature_tank,
  [item_module.item_option_function_type.blueprint_view_furniture] = blueprint_view_furniture,
  [item_module.item_option_function_type.view_organisms_in_creature_tank] = _view_organisms_in_creature_tank,
  [item_module.item_option_function_type.npc_put_on] = _npc_put_on,
  [item_module.item_option_function_type.bridge_or_slope_furniture] = _use_blueprint,
  [item_module.item_option_function_type.fertilize] = _fertilize,
  [item_module.item_option_function_type.appraisal_submit] = _appraisal_submit,
  [item_module.item_option_function_type.gift_table_put_down] = _gift_table_put_down,
  [item_module.item_option_function_type.open_all_xmeishe_xoidse] = _open_all_xmeishe_xoidse,
  [item_module.item_option_function_type.edit_sell_signboard] = _edit_sell_signboard,
  [item_module.item_option_function_type.view_blueprint_design] = _view_blueprint_design,
  [item_module.item_option_function_type.view_photo] = _view_photo,
  [item_module.item_option_function_type.view_birthday_photo] = _view_birthday_photo,
  [item_module.item_option_function_type.give_gift] = _give_gift,
  [item_module.item_option_function_type.wrap_gift] = _wrap_gift,
  [item_module.item_option_function_type.gift_bp_coupon] = _gift_bp_coupon,
  [item_module.item_option_function_type.use_bp_coupon] = _use_bp_coupon,
  [item_module.item_option_function_type.open_select_gift_pack] = _open_select_gift_pack,
  [item_module.item_option_function_type.preview_select_gift_pack] = _preview_select_gift_pack
}

function item_module:use_item_new(option_value, option)
  if option_value == nil or option == nil then
    return false
  end
  local is_close_self = false
  local option_callback = item_option_functions[option.optionfunction]
  if option_callback then
    is_close_self = option_callback(option_value, option)
  end
  return is_close_self
end

function item_module:_show_drop_item_fail_tips(fail_result, drop_type)
  if drop_type == 203 then
    drop_type = 9
  end
  local fail_result_str = ""
  if fail_result == PlaceFailureReason.None then
    fail_result_str = "None"
  elseif fail_result == PlaceFailureReason.ProhibitedInCurrentLevel then
    fail_result_str = "ProhibitedInCurrentLevel"
  elseif fail_result == PlaceFailureReason.FailToFindAnyValidPlacementPoints then
    fail_result_str = "FailToFindAnyValidPlacementPoints"
  elseif fail_result == PlaceFailureReason.ProhibitedInTargetPlane then
    fail_result_str = "ProhibitedInTargetPlane"
  elseif fail_result == PlaceFailureReason.InvalidPlaneCell then
    fail_result_str = "InvalidPlaneCell"
  elseif fail_result == PlaceFailureReason.InvalidTerrainCell then
    fail_result_str = "InvalidTerrainCell"
  elseif fail_result == PlaceFailureReason.InvalidTerrainCellType then
    fail_result_str = "InvalidTerrainCellType"
  elseif fail_result == PlaceFailureReason.InvalidTerrainCellElevaion then
    fail_result_str = "InvalidTerrainCellElevaion"
  elseif fail_result == PlaceFailureReason.OverlapWithAvatar then
    fail_result_str = "OverlapWithAvatar"
  elseif fail_result == PlaceFailureReason.FailToParityCheck then
    fail_result_str = "FailToParityCheck"
  elseif fail_result == PlaceFailureReason.OverlapWithOtherGridEntity then
    fail_result_str = "OverlapWithOtherGridEntity"
  elseif fail_result == PlaceFailureReason.FailToZoneRule then
    fail_result_str = "FailToZoneRule"
  elseif fail_result == PlaceFailureReason.InnerReanson then
    fail_result_str = "InnerReanson"
  elseif fail_result == PlaceFailureReason.NotFoundInEntityCfg then
    fail_result_str = "NotFoundInEntityCfg"
  elseif fail_result == PlaceFailureReason.InvalidParameter then
    fail_result_str = "InvalidParameter"
  elseif fail_result == PlaceFailureReason.InvalidPlacementCfgId then
    fail_result_str = "InvalidPlacementCfgId"
  elseif fail_result == PlaceFailureReason.InvalidPlane then
    fail_result_str = "InvalidPlane"
  elseif fail_result == PlaceFailureReason.Overload then
    fail_result_str = "Overload"
  end
  if string.is_valid(fail_result_str) then
    local fail_str = UIUtil.get_text_by_id(string.format("DropError_%s_%s", fail_result_str, drop_type))
    if not string.is_valid(fail_str) then
      fail_str = fail_result_str
    end
    UIUtil.show_tips(fail_str)
  end
end

local LOBSTER_HOLD_ITEM_IDS = {
  [90068] = true,
  [90069] = true,
  [90070] = true,
  [90071] = true
}

local function _try_block_lobster_headwear_with_tip(cfg_id)
  local hold_id = CsToolUtil.GetCurrentToolConfigId(player_module:get_player_guid()) or 0
  if not LOBSTER_HOLD_ITEM_IDS[hold_id] then
    return false
  end
  if not TagUtil.config_has_tag(cfg_id, EntityTagTags.Tags.clothing_headwear) then
    return false
  end
  UIUtil.show_tips_by_text_id("Tip_LobsterBanCloth")
  return true
end

function item_module:set_clothe_equip_state(is_put_on, cfg_id, make_guid, npc_id)
  if (npc_id == nil or npc_id <= 0) and appearance_module:try_block_dress_up_with_tip() then
    return
  end
  if (npc_id == nil or npc_id <= 0) and _try_block_lobster_headwear_with_tip(cfg_id) then
    return
  end
  local guid
  if npc_id == nil or npc_id <= 0 then
    guid = player_module:get_player_guid()
  else
    guid = EntityUtil.get_npc_guid_by_config_id(npc_id)
  end
  if is_put_on then
    CsGameplayUtilitiesAvatarUtil.PutOnWearable(guid, cfg_id, make_guid, true, 0 < back_bag_module:get_item_num_by_guid(make_guid))
  else
    CsGameplayUtilitiesAvatarUtil.TakeOffWearable(guid, cfg_id, true)
  end
end

local function _report_food_bag_quick_eat(option_value)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.food_bag_quick_eat, "FoodBagQuickEat", {
    item_id = option_value.ConFigID
  })
end

function item_module:quick_eat_food(item_data)
  CsCookModuleUtil.SetHasQuickEatFood(true)
  _eat(item_data, nil, _report_food_bag_quick_eat)
end

return item_module
