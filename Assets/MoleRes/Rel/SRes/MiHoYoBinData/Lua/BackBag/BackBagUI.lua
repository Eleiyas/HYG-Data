local BackBagCommon = require("BackBag.BackBagCommon")
back_bag_module = back_bag_module or {}

function back_bag_module:open_clothe_bag_dialog(npc_id)
  UIManagerInstance:open("UI/PacketView/ClotheBagDialog", npc_id)
end

function back_bag_module:show_sell_item_confirm_dialog(title_txt, coin_type, all_price, items, left_txt, left_callback, right_txt, right_callback, is_show_close_btn, close_callback, extra_data)
  local data = {
    title_txt = title_txt,
    coin_type = coin_type,
    all_price = all_price,
    items = items or {},
    left_txt = left_txt,
    left_callback = left_callback,
    right_txt = right_txt,
    right_callback = right_callback,
    is_show_close_btn = is_show_close_btn or true,
    close_callback = close_callback
  }
  if extra_data then
    for key, value in pairs(extra_data) do
      data[key] = value
    end
  end
  UIManagerInstance:open("UI/ConfirmView/SellItemConfirmDialog", data)
end

function back_bag_module:show_item_price_confirm_dialog(title_txt, coin_type, all_price, current_price, item, item_sale_cfg, left_txt, left_callback, right_txt, right_callback, is_show_close_btn, close_callback)
  local data = {
    title_txt = title_txt,
    coin_type = coin_type,
    all_price = all_price,
    current_price = current_price,
    item = item,
    item_sale_cfg = item_sale_cfg,
    left_txt = left_txt,
    left_callback = left_callback,
    right_txt = right_txt,
    right_callback = right_callback,
    is_show_close_btn = is_show_close_btn or true,
    close_callback = close_callback
  }
  UIManagerInstance:open("UI/ConfirmView/ItemPriceConfirmDialog", data)
end

function back_bag_module:show_buy_item_confirm_dialog(title_txt, coin_type, unit_price, max_count, item, item_sale_cfg, left_txt, left_callback, right_txt, right_callback, is_show_close_btn, close_callback)
  local data = {
    title_txt = title_txt,
    coin_type = coin_type,
    unit_price = unit_price,
    max_count = max_count,
    item = item,
    item_sale_cfg = item_sale_cfg,
    left_txt = left_txt,
    left_callback = left_callback,
    right_txt = right_txt,
    right_callback = right_callback,
    is_show_close_btn = is_show_close_btn or true,
    close_callback = close_callback
  }
  UIManagerInstance:open("UI/ConfirmView/BuyItemConfirmDialog", data)
end

function back_bag_module:open_packet_option_stack_dialog(data)
  UIManagerInstance:open("UI/PacketView/OptionStack/PacketOptionStackDialog", data)
end

function back_bag_module:show_expired_item_dialog(items)
  local dialog = UIManagerInstance:is_show("UI/PacketView/ExpiredItemDialog")
  lua_event_module:send_event(lua_event_module.event_type.hide_item_info_dialog)
  if dialog then
    dialog:append_items(items)
  else
    UIManagerInstance:open("UI/PacketView/ExpiredItemDialog", {items = items})
  end
end

function back_bag_module:open_packet_page(parameters)
  if is_null(parameters) or #parameters <= 0 then
    return
  end
  local open_bag_function = back_bag_module._open_bag_page_functions[parameters[1]]
  if open_bag_function then
    local extra_data = {
      show_mode = parameters[1],
      bag_main_type = parameters[2]
    }
    if parameters[1] == back_bag_module.bag_show_type.bag then
      extra_data.focus_cfg_id = parameters.focus_cfg_id
      extra_data.focus_select = parameters.focus_select
    end
    open_bag_function(extra_data, parameters)
  end
end

function back_bag_module:try_open_bag_entrance()
  if GameplayUtilities_Avatar.ShouldShowPacketPageUnavailableTip() then
    UIUtil.show_tips_by_text_id("Common_Page_Lock_Tip")
    return
  end
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateBag) then
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("CommonTips_FunctionNotEnabled"))
    return
  end
  if GameplayUtilities_Avatar.IsPlayerInTpsFarmMode() and GameplayUtilities_Shovel.IsPlayerHoldingShovel() then
    back_bag_module:open_packet_page({
      back_bag_module.bag_show_type.farming,
      back_bag_module.bag_main_type.normal
    })
    return
  end
  local def_main_type = back_bag_module.bag_main_type.normal
  if CsSocialModuleUtil.IsSelfInGather() or CsPacketModuleUtil.GetItemCountByBackPackType(back_bag_module.bag_main_type.momentary) > 0 then
    def_main_type = back_bag_module.bag_main_type.momentary
  end
  back_bag_module:open_packet_page({
    back_bag_module.bag_show_type.bag,
    def_main_type
  })
end

local function _open_new_packet_page(extra_data, parameters)
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.player_open_normal_packet, "PlayerOpenNormalPacket", {})
  CsGameplayUtilitiesCameraUtil.PushState("UIBackpack")
  extra_data.show_cook_quick_eat = parameters[3]
  UIManagerInstance:open("UI/PacketView/NewPacketPage", extra_data)
end

local function _open_task_submit_packet_page(extra_data, parameters)
  if parameters then
    back_bag_module:set_delivery_task_step_id(parameters[3])
    extra_data.is_delay_delivery = parameters[4] ~= nil and parameters[4] == 1
  end
  back_bag_module:_open_submit_packet_page(extra_data)
end

local function _open_collection_submit_packet_page(extra_data, parameters)
  if parameters then
    extra_data.tracker_id = parameters[3]
  end
  back_bag_module:_open_submit_packet_page(extra_data)
end

local function _open_common_submit_packet_page(extra_data, parameters)
  if parameters then
    extra_data.conditions = parameters[3]
    extra_data.is_delay_submit = true
    extra_data.is_all_conditions_met_for_submit = not_null(parameters[6]) and parameters[6] > 0
  end
  back_bag_module:_open_submit_packet_page(extra_data)
end

local function _open_npc_diy_card_exchange_packet_page(extra_data, parameters)
  UIManagerInstance:open("UI/NpcDiyCardExchange/NpcDiyCardExchangePacketPage", extra_data)
end

local function _open_insect_fight_packet_page(extra_data, parameters)
  extra_data.interaction_id = parameters[3]
  extra_data.on_player_selected_insect = parameters[4]
  extra_data.on_insect_fight_begin = parameters[5]
  extra_data.on_leave_insect_fight = parameters[6]
  UIManagerInstance:open("UI/InsectFight/InsectFightMainPage", extra_data)
end

function back_bag_module:_open_submit_packet_page(extra_data)
  UIManagerInstance:open("UI/PacketView/SubmitPacketPage", extra_data)
end

local function _open_gift_packet_page(extra_data, parameters)
  if parameters then
    local npc_cfg_id = EntityUtil.get_cfg_id_by_guid(parameters[3])
    npc_module:set_cur_npc_cfg_id(npc_cfg_id)
    npc_module:set_cur_gift_reason(parameters[4])
  end
  UIManagerInstance:open("UI/PacketView/GiftPacketPage", extra_data)
end

local function _open_interactive_gift_packet_page(extra_data, parameters)
  extra_data.target_guid = parameters and parameters[3] or 0
  UIManagerInstance:open("UI/PacketView/InteractiveGiftPacketPage", extra_data)
end

local function _open_npc_birthday_decor_packet_page(extra_data, parameters)
  extra_data = extra_data or {}
  extra_data.show_mode = back_bag_module.bag_show_type.npc_birthday_decor
  extra_data.birthday_npc_id = parameters[3]
  UIManagerInstance:open("UI/NpcBirthday/NpcBirthdayPacketDecorPage", extra_data)
end

local function _open_npc_birthday_gift_packet_page(extra_data, parameters)
  extra_data = extra_data or {}
  extra_data.show_mode = back_bag_module.bag_show_type.npc_birthday_gift
  extra_data.birthday_npc_id = parameters[3]
  extra_data.is_affair = parameters[4]
  extra_data.affair_id = parameters[5]
  UIManagerInstance:open("UI/NpcBirthday/NpcBirthdayPacketGiftPage", extra_data)
end

local function _open_sell_packet_page(extra_data, parameters)
  if shop_module:try_block_glenn_shop_with_tip() then
    return
  end
  if parameters then
    extra_data.tab = parameters[3]
    extra_data.npc_id = parameters[4]
  end
  UIManagerInstance:open("UI/PacketView/SellPacketPage", extra_data)
end

local function _open_donate_packet_page(extra_data, parameters)
  if parameters then
    if donateDialog == nil then
      require("UI/Donate/DonateDialog")
    end
    extra_data.single_choice_donate = parameters[3] == 0 and true or false
    extra_data.show_identify_page = parameters[4] == 1 and true or false
    extra_data.donate_type_list = parameters[5]
    extra_data.task_id = parameters[6]
  end
  UIManagerInstance:open("UI/PacketView/DonatePacketPage", extra_data)
end

local function _open_cook_packet_page(extra_data, parameters)
  if parameters then
    if CsNetManagerUtil.isReLogin then
      return
    end
    local cook_ware_cfg_id = EntityUtil.get_entity_cfg_id(parameters[3])
    cooking_module:set_cur_selected_cook_ware_guid(parameters[3])
    cooking_module:set_cur_selected_cook_ware_cfg_id(CsGameplayUtilitiesCookUtil.GetCookwareConfigId(parameters[3]))
  end
  extra_data.bag_main_type = back_bag_module.bag_main_type.none
  UIManagerInstance:open("UI/PacketView/CookPacketPage", extra_data)
end

local function _open_replace_packet_page(extra_data, parameters)
  UIManagerInstance:open("UI/PacketView/ReplacePacketPage", extra_data)
end

local function _open_depot_packet_page(extra_data, parameters)
  UIManagerInstance:open("UI/PacketView/DepotPacketPage", extra_data)
end

local function _open_farming_packet_page(extra_data, parameters)
  UIManagerInstance:open("UI/PacketView/FarmingPacketPage", extra_data)
end

local function _open_gelian_market_packet_page(extra_data, parameters)
  gelian_market_module:open_main_page(extra_data)
end

local function _open_creature_tank_packet_page(extra_data, parameters)
  if parameters then
    extra_data.tab = parameters[2]
    CsCreatureTankModuleUtil.SetCreatureTankGuid(parameters[3])
  end
  CsGameplayUtilitiesCameraUtil.SetFollowAndLookAtByGuid("CreatureTankCloseUp", parameters[3])
  UIManagerInstance:open("UI/PacketView/CreatureTankPacketPage", extra_data)
end

local function _open_npc_cloth_packet_page(extra_data, parameters)
  if parameters then
    extra_data.tab = parameters[2]
    npc_module:set_cur_npc_cfg_id(parameters[3])
  end
  if CsGameplayUtilitiesCameraUtil.CanPushAvatarCloseUp("NpcClothPacket", EntityUtil.get_entity(EntityUtil.get_npc_guid_by_config_id(parameters[3]))) then
    CsGameplayUtilitiesCameraUtil.SetAvatarCloseUp("NpcClothPacket", EntityUtil.get_entity(EntityUtil.get_npc_guid_by_config_id(parameters[3])))
  end
  UIManagerInstance:open("UI/PacketView/Npc/NpcClothPacketPage", extra_data)
end

local function _open_npc_blueprint_seed_box_page(extra_data, parameters)
  if CsSpecialActivityUtil.IsNpcPlantingGoalRunning(1010) then
    UIUtil.show_tips_by_text_id("Blueprint_1010_Seedbox_Unusable_Tips")
    EventCenter.Broadcast(EventID.SeedBoxPageEnd, nil)
    return
  end
  extra_data.guid = parameters[3]
  UIManagerInstance:open("UI/Blueprint/NpcBlueprintSeedBoxPage", extra_data)
end

local function _open_sale_box_seller_page(extra_data, parameters)
  extra_data.slot_index = parameters[3]
  extra_data.sale_box_guid = parameters[4]
  extra_data.add_success_callback = parameters[5]
  UIManagerInstance:open("UI/SaleBox/SaleBoxPacketPage", extra_data)
end

local function _open_dispatch_packet_page(extra_data, parameters)
  extra_data.special_interaction_id = parameters[3]
  UIManagerInstance:open("UI/NpcDispatch/NpcDispatchPacketPage", extra_data)
end

local function _open_furniture_dyeing_page(extra_data, parameters)
  UIManagerInstance:open("UI/PacketView/FurnitureDyeing/FurnitureDyeingPacketPage", extra_data)
end

local function _open_appraisal_packet_page(extra_data, parameters)
  UIManagerInstance:open("UI/PacketView/AppraisalPacketPage", extra_data)
end

local function _open_gift_table_packet_page(extra_data, parameters)
  extra_data.release_func = parameters[3]
  EntityUtil.hide_or_show_all_avatar(false, 0.1, true)
  UIManagerInstance:open("UI/PacketView/GiftTablePacketPage", extra_data)
end

local function _open_gift_staff_packet_page(extra_data, parameters)
  extra_data.release_func = parameters[3]
  EntityUtil.hide_or_show_all_avatar(false, 0.1, true)
  UIManagerInstance:open("UI/PacketView/GiftStaffPacketPage", extra_data)
end

local function _open_fertilizer_blend_packet_page(extra_data, parameters)
  extra_data.guid = parameters[3]
  UIManagerInstance:open("UI/FertilizerBlend/FertilizerBlendPacketPage", extra_data)
end

local function _open_gemstone_packet_page(extra_data, parameters)
  extra_data.special_interaction_id = parameters[3]
  extra_data.is_task_mode = parameters[4]
  UIManagerInstance:open("UI/Gemstone/GemstonePacketPage", extra_data)
end

back_bag_module._open_bag_page_functions = {
  [back_bag_module.bag_show_type.bag] = _open_new_packet_page,
  [back_bag_module.bag_show_type.sell] = _open_sell_packet_page,
  [back_bag_module.bag_show_type.gift] = _open_gift_packet_page,
  [back_bag_module.bag_show_type.donate] = _open_donate_packet_page,
  [back_bag_module.bag_show_type.delivery] = _open_task_submit_packet_page,
  [back_bag_module.bag_show_type.cooking] = _open_cook_packet_page,
  [back_bag_module.bag_show_type.replace_bag] = _open_replace_packet_page,
  [back_bag_module.bag_show_type.depot_bag] = _open_depot_packet_page,
  [back_bag_module.bag_show_type.collection_submit] = _open_collection_submit_packet_page,
  [back_bag_module.bag_show_type.common_submit] = _open_common_submit_packet_page,
  [back_bag_module.bag_show_type.gelian_market] = _open_gelian_market_packet_page,
  [back_bag_module.bag_show_type.farming] = _open_farming_packet_page,
  [back_bag_module.bag_show_type.creature_tank] = _open_creature_tank_packet_page,
  [back_bag_module.bag_show_type.npc_cloth] = _open_npc_cloth_packet_page,
  [back_bag_module.bag_show_type.npc_seed_box] = _open_npc_blueprint_seed_box_page,
  [back_bag_module.bag_show_type.sale_box_seller] = _open_sale_box_seller_page,
  [back_bag_module.bag_show_type.npc_dispatch] = _open_dispatch_packet_page,
  [back_bag_module.bag_show_type.furniture_dyeing] = _open_furniture_dyeing_page,
  [back_bag_module.bag_show_type.appraisal] = _open_appraisal_packet_page,
  [back_bag_module.bag_show_type.gift_table] = _open_gift_table_packet_page,
  [back_bag_module.bag_show_type.gift_staff] = _open_gift_staff_packet_page,
  [back_bag_module.bag_show_type.fertilizer_blend] = _open_fertilizer_blend_packet_page,
  [back_bag_module.bag_show_type.gemstone] = _open_gemstone_packet_page,
  [back_bag_module.bag_show_type.interactive_gift] = _open_interactive_gift_packet_page,
  [back_bag_module.bag_show_type.npc_birthday_decor] = _open_npc_birthday_decor_packet_page,
  [back_bag_module.bag_show_type.npc_birthday_gift] = _open_npc_birthday_gift_packet_page,
  [back_bag_module.bag_show_type.npc_diy_card_exchange] = _open_npc_diy_card_exchange_packet_page,
  [back_bag_module.bag_show_type.insect_fight] = _open_insect_fight_packet_page
}
return back_bag_module
