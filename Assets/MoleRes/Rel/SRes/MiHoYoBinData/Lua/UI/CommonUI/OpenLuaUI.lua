open_lua_ui_module = open_lua_ui_module or {}
open_lua_ui_module._cname = "open_lua_ui_module"

function open_lua_ui_module:init()
  self._events = nil
  open_lua_ui_module:_add_event()
end

function open_lua_ui_module:close()
  open_lua_ui_module:_remove_event()
end

function open_lua_ui_module:clear_on_disconnect()
end

function open_lua_ui_module:_add_event()
  self:_remove_event()
  self._events = {}
  self._events[EventID.OpenLuaUI] = pack(self, open_lua_ui_module._handle_open_lua_ui)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function open_lua_ui_module:_remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

local function _packet(parameters)
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateBag) then
    EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("CommonTips_FunctionNotEnabled"))
    return
  end
  back_bag_module:open_packet_page(parameters)
end

local function _tool_table(parameters)
  if galactic_bazaar_module:get_match_state_to_open_tool() then
    UIUtil.show_tips_by_text_id("RhythmShow_Tips1")
    return
  end
  recipe_module:set_is_tool_table_state(true)
  recipe_module:open_diy_handbook_new_page()
end

local function _homeward(parameters)
  if CsTravelModuleUtil.CurStarData and CsTravelModuleUtil.CurStarData.StarId == 1 then
    UIManagerInstance:open("UI/Travel/HomewardPage", {
      item_list = parameters[1],
      time = parameters[2],
      extra_item_list = parameters[3],
      crystal_num = parameters[4],
      coin_num = parameters[5]
    })
  end
end

local function _house_upgrade(parameters)
  UIManagerInstance:open("UI/HouseUpgrade/HouseUpgradePage")
end

local function _in_game_letter(parameters)
  UIManagerInstance:open("UI/MailFull/MailFullPage", {
    entry_source = mail_full_module.Source.Letter
  })
end

local function _le_mi_achieve(parameters)
  le_mi_achievement_module:open_le_mi_achieve_page()
end

local function _diy_handbook(parameters)
  local temp_tracking_index = tracking_module:get_temp_tracking_node_index()
  recipe_module:set_is_tool_table_state(false)
  recipe_module:open_diy_handbook_new_page({temp_tracking_index = temp_tracking_index})
end

local function _register(parameters)
  UIManagerInstance:open("UI/RegisterPage/RegisterPage")
end

local function _phone(parameters)
  UINavigatorIns.enter_phone_page()
end

local function _road_sign(parameters)
  UIManagerInstance:open("UI/RoadSignPage/RoadSignPage", parameters[1])
end

local function _loan_sign(parameters)
  UIManagerInstance:open("UI/LoanSignPage/LoanSignPage", parameters[1])
end

local function _dine_together(parameters)
  dine_together_module:open_dine_together_npc_select_page()
end

local function _entity_shop(parameters)
  shop_module:open_entity_shop_page()
end

local function _tv_shopping(parameters)
  local extra_data = {}
  extra_data.tab_type = tvshop_module.TabsType.TvShopTabsLuomi
  extra_data.enter_by_ad = false
  tvshop_module:open_main_page(extra_data, true)
end

local function _task_award_tips(parameters)
  task_module:show_task_get_item_tips()
end

local function _planet_tree(parameters)
  UIManagerInstance:open("UI/PlanetTree/PlanetTreePage")
end

local function _simple_camera(parameters)
  local task_id = parameters and parameters[1] or 0
  local task_photo_index = parameters and parameters[2] or 0
  local can_retake = parameters and parameters[3] or 0
  if task_id and task_id ~= 0 then
    UIManagerInstance:open("UI/Photography/SimplePhotographyPage", {
      task_id = task_id,
      task_photo_index = task_photo_index,
      can_retake = can_retake
    })
  else
    UIManagerInstance:open("UI/Photography/SimplePhotographyPage", can_retake ~= 0 and {can_retake = can_retake} or nil)
  end
end

local function _npc_take_photo_shoot(parameters)
  UIManagerInstance:open("UI/Photography/NpcTakePhotoShootPage", {
    countdown_total = parameters and parameters[1] or 0,
    countdown_remain = parameters and parameters[2] or 0
  })
end

local function _countdown_photo_shoot(parameters)
  local extra_data = {
    countdown_total = parameters and parameters[1] or 0,
    on_shoot_end = parameters and parameters[2] or nil
  }
  if extra_data.countdown_total == 0 then
    extra_data.countdown_total = nil
  end
  UIManagerInstance:open("UI/Photography/CountdownPhotoShootPage", extra_data)
end

local function _npc_hangout_photo_view(parameters)
  UIManagerInstance:open("UI/CommonUI/CommonPhotoViewDialog", {
    sprite = parameters and parameters[1] or nil,
    close_cb = parameters and parameters[2] or nil
  })
end

local function _common_info_tip(parameters)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.common_info_tip, {
    icon = parameters and parameters[1] or nil,
    text = parameters and parameters[2] or nil
  })
end

local function _series_task_tips(parameters)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.series_task_tips, {
    task_id = parameters[1],
    is_start = parameters[2]
  })
end

local function _area_select_tool(parameters)
  if parameters then
    UIManagerInstance:open("UI/FurnitureEditView/BuildingAreaSelectPage", {
      item = parameters[1]
    })
  else
    UIManagerInstance:open("UI/FurnitureEditView/BuildingAreaSelectPage")
  end
end

local function _attrib_unlock_tips(parameters)
  appearance_module:open_attrib_unlock_tips(parameters[1])
end

local function _player_visit(parameters)
  if parameters then
    UIManagerInstance:open("UI/PlayerVisit/PlayerVisitPage", {
      guid = parameters[1]
    })
  else
    UIManagerInstance:open("UI/PlayerVisit/PlayerVisitPage")
  end
end

local function _galactic_bazaar_bulletin(parameters)
  UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarBulletinPage")
end

local function _galactic_bazaar_dance_shop(parameters)
  UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarRewardShopPage")
end

local function _talking_board(parameters)
  UIManagerInstance:open("UI/StarMarket/TalkingBoardPage")
end

local function _planet_choose(parameters)
  UIManagerInstance:open("UI/PlanetChoose/PlanetChoosePage")
end

local function _npc_weeding_box(parameters)
  if parameters then
    UIManagerInstance:open("UI/Npc/NpcWeedingConfirmDialog", parameters[1])
  else
    UIManagerInstance:open("UI/Npc/NpcWeedingConfirmDialog")
  end
end

local function _star_map_detail(parameters)
  if parameters and 1 <= #parameters then
    companion_star_module:open_detail_by_npc_id(parameters[1])
  else
    companion_star_module:open_detail()
  end
end

local function _mi_you_zhu(parameters)
  npc_house_order_module:beiwanglu_open_miyouzhu_page()
end

local function _message_board(parameters)
  family_comment_module:open_main_page()
end

local function _host_message(parameters)
  if string.is_valid(CsPlayerVisitModuleUtil.DisplayPromoImageFileKey) and not player_module:is_local_player_scene_owner() then
    UIManagerInstance:open("UI/MessageBoard/MessageBoardPicPage")
  elseif not player_module:is_local_player_scene_owner() then
    UIManagerInstance:open("UI/MessageBoard/MessageBoardHostContentPage")
  else
    player_visit_module:open_edit_host_note_dialog(parameters and parameters[1])
  end
end

local function _diy_recipe_info(parameters)
  recipe_module:beiwanglu_open_diy_recipe_info_page(parameters[1])
end

local function _magic_chat_table(parameters)
  UIManagerInstance:open("UI/MagicChatTable/MagicChatTableMainPage")
end

local function _open_stall_master_page(parameters)
  local exteral_data = {guid = parameters}
  UIManagerInstance:open("UI/SaleBox/SaleBoxSellerPage", exteral_data)
end

local function _open_stall_buyer_page(parameters)
  local exteral_data = {guid = parameters}
  UIManagerInstance:open("UI/SaleBox/SaleBoxBuyerPage", exteral_data)
end

local function _open_appearance_cloth_page(parameters)
  local on_open_failed_callback = parameters[1]
  if appearance_module:try_block_dress_up_with_tip() then
    if on_open_failed_callback ~= nil then
      on_open_failed_callback()
    end
    return
  end
  local exteral_data = {
    type = appearance_module.tab_type.cloth
  }
  if not star_express_module:has_tracking_order() then
    UIManagerInstance:open("UI/Appearance/AppearancePage", exteral_data)
  else
    local function on_yes()
      star_express_module:change_working_state(function()
        if not star_express_module:is_working() then
          star_express_module:take_off_express_clothes()
          
          UIManagerInstance:open("UI/Appearance/AppearancePage", exteral_data)
        end
      end)
    end
    
    local function on_no()
      if on_open_failed_callback ~= nil then
        on_open_failed_callback()
      end
    end
    
    star_express_module:show_confirm_exit_work_pop_up(on_yes, on_no)
  end
end

local function _open_appearance_dress_page(parameters)
  local on_open_failed_callback = parameters[1]
  if appearance_module:try_block_dress_up_with_tip() then
    if on_open_failed_callback ~= nil then
      on_open_failed_callback()
    end
    return
  end
  local exteral_data = {
    type = appearance_module.tab_type.dress
  }
  if not star_express_module:has_tracking_order() then
    UIManagerInstance:open("UI/Appearance/AppearancePage", exteral_data)
  else
    local function on_yes()
      star_express_module:change_working_state(function()
        if not star_express_module:is_working() then
          star_express_module:take_off_express_clothes()
          
          UIManagerInstance:open("UI/Appearance/AppearancePage", exteral_data)
        end
      end)
    end
    
    local function on_no()
      if on_open_failed_callback ~= nil then
        on_open_failed_callback()
      end
    end
    
    star_express_module:show_confirm_exit_work_pop_up(on_yes, on_no)
  end
end

local function _open_furniture_dyeing_packet_page(parameters)
  back_bag_module:open_packet_page({
    back_bag_module.bag_show_type.furniture_dyeing,
    back_bag_module.bag_main_type.normal
  })
end

local function _open_stall_exchange_page(parameter)
  UIManagerInstance:open("UI/SaleBox/SaleBoxRedeemPage")
end

local function _open_gift_table_receive_page(parameters)
  if is_null(parameters) or #parameters <= 0 then
    return
  end
  UIManagerInstance:open("UI/PlayerVisit/PlayerVisitReceiveGiftPage", {
    release_func = parameters[1]
  })
end

local function _open_mystery_box_main_page(parameters)
  local params = list_to_table(parameters)
  if not params or #params == 0 then
    return
  end
  local guid = params[1]
  local success, config_id = CsInteractionUtil.TryGetMysteryBoxItemCfgId(guid)
  if not success then
    return
  end
  local extra_data = {guid = guid, config_id = config_id}
  UIManagerInstance:open("UI/MysteryBox/MysteryBoxMainPage", extra_data)
end

local function _open_npc_take_photo_page(parameters)
  local params = list_to_table(parameters)
  if not params or #params < 4 then
    return
  end
  local is_exhibition = params[4]
  if is_exhibition then
    photo_module:show_rabbit_photo_exhibition(parameters[1], parameters[2], parameters[3])
  else
    photo_module:show_rabbit_take_photo(parameters[1], parameters[2], parameters[3])
  end
end

local function _open_player_card_page(parameters)
  local guid = parameters[1]
  if is_null(guid) then
    return
  end
  local player_data = EntityUtil.get_avatar_server_data_by_guid(guid)
  if is_null(player_data) then
    return
  end
  UIManagerInstance:open("UI/Dialogue/PlayerCardDialog", player_data)
end

local function _open_holding_signboard_page(parameters)
  local guid = parameters[1]
  if is_null(guid) then
    return
  end
  local uid = EntityUtil.get_player_uid_by_entity_guid(guid)
  local is_edit = uid == player_module:get_player_uid()
  local sign_data
  if is_edit then
    local config_id = EntityUtil.get_avatar_hand_tool_id(guid)
    local make_guid = EntityUtil.get_avatar_hand_tool_make_guid(guid)
    if config_id == 0 or make_guid == 0 then
      return
    end
    sign_data = CsHoldingSignModuleUtil.GetEditSignData(true)
    if is_null(sign_data) then
      return
    end
    sign_data.ConfigId = config_id
    sign_data.ConfigGuid = make_guid
  else
    sign_data = CsHoldingSignModuleUtil.GetHoldingSignDataByGuid(guid)
  end
  UIManagerInstance:open("UI/SellSignboard/SellSignboardPage", {
    uid = uid,
    sign_data = sign_data,
    is_edit = is_edit
  })
end

local function _open_cook_checkout_dialog(parameters)
  local change_info = parameters[2]
  local checkout_type = parameters[1]
  UIManagerInstance:open("UI/PacketView/CookCheckoutDialog", {checkout_type = checkout_type, change_info = change_info})
end

local function _open_little_corner_event_page(parameters)
  little_corner_module:open_little_corner_page(2)
end

local function _open_little_corner_past_event_page(parameters)
  little_corner_module:open_little_corner_page(2)
end

local function _open_little_corner_post(parameters)
  EventCenter.Broadcast(EventID.LuaPrepareShowPhotoDialog, nil)
  local post_id = parameters[1]
  little_corner_module:preview_little_corner_post(post_id)
end

local function _open_rabbit_tabletop(parameters)
  if parameters and parameters[1] then
    UIManagerInstance:open("UI/RabbitTabletop/RabbitTabletopMainPage", {
      owner_guid = parameters[1]
    })
  else
    UIManagerInstance:open("UI/RabbitTabletop/RabbitTabletopMainPage")
  end
end

local function _open_spring_festival_exchange_craft(parameters)
  UIManagerInstance:open("UI/MainActivity_y1/SpringFestival/FukubagExchange/SpringFestivalExChangeCraftPage")
end

local function _open_spring_festival_tassel_shopping(parameters)
  UIManagerInstance:open("UI/MainActivity_y1/SpringFestival/TasselShop/SpringFestivalShoppingPage")
end

local function _open_spring_festival_coin_shopping(parameters)
  UIManagerInstance:open("UI/MainActivity_y1/SpringFestival/CoinShop/SpringFestivalCoinShoppingPage")
end

local function _family_comment(parameters)
  family_comment_module:open_main_page()
end

local function _pass_daily_reward(parameters)
  curio_emporium_module:open_daily_reward_dialog()
end

local function _star_etiquette_gift_card(parameters)
  local slot = parameters and parameters[1]
  if is_null(slot) then
    return
  end
  star_etiquette_module:open_gift_card_dialog(slot)
end

local function _open_spring_festival_bartering(parameters)
  local data = {
    npc_id = parameters[1],
    npc_exchangeable_items = list_to_table(parameters[2]),
    npc_exchangeable_item_counts = list_to_table(parameters[3]),
    player_exchangeable_items = list_to_table(parameters[4]),
    player_exchangeable_item_counts = list_to_table(parameters[5])
  }
  UIManagerInstance:open("UI/MainActivity_y1/SpringFestival/SpringFestivalBarteringDialog", data)
end

local function _open_riddle_reward_page(parameters)
  local event_id = parameters and tonumber(parameters[1]) or nil
  if event_id ~= nil and 0 < event_id then
    UIManagerInstance:open("UI/MainActivity_y1/Riddle/RiddleRewardPage", {event_id = event_id})
  else
    UIManagerInstance:open("UI/MainActivity_y1/Riddle/RiddleRewardPage")
  end
end

local function _open_spring_festival_lantern_make_wish_page(parameters)
  UIManagerInstance:open("UI/MainActivity_y1/Riddle/SpringFestivalLanternMakeWishPage", parameters and parameters[1] or {})
end

local function _open_weather_clock(parameters)
  weather_clock_module:open_page()
end

local function _open_hair_dyeing_page(parameters)
  hair_dyeing_module:open_hair_dyeing_page(parameters and parameters[1] or nil)
end

local function _open_hair_dyeing_flower_exchange_page(parameters)
  hair_dyeing_module:open_flower_exchange_page({
    exchange_id = parameters and parameters[1] or nil
  })
end

local function _open_set_timer_dialog(parameters)
  local guid = parameters and parameters[1]
  if is_null(guid) then
    return
  end
  UIManagerInstance:open("UI/Interact/SetTimerDialog", guid)
end

local function _open_galactic_bazaar_dance_select_music_page(parameters)
  local data
  if parameters and parameters[1] and parameters[1].onResult then
    data = {
      on_result = parameters[1].onResult
    }
  end
  UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarDanceSelectMusicPage", data)
end

local function _open_photo_frame_page(parameters)
  if is_null(parameters) or #parameters < 2 then
    return
  end
  UIManagerInstance:open("UI/InGameLetter/PhotoFramePage", {
    item_id = parameters[1],
    photo_key = parameters[2],
    birthday_time = parameters[3]
  })
end

local function _npc_topic_dialog(parameters)
  local npc_id = parameters[1] or 0
  local topic_id = parameters[2] or 0
  local confirm_cb = parameters[3] or nil
  local cancel_cb = parameters[4] or nil
  UIManagerInstance:open("UI/Dialogue/NPCTopicDialog", {
    npc_id = npc_id,
    topic_id = topic_id,
    confirm_cb = confirm_cb,
    cancel_cb = cancel_cb
  })
end

local function _open_item_info_dialog(parameters)
  local cfg_id = parameters and parameters[1]
  if cfg_id == nil or cfg_id == 0 then
    return
  end
  item_module:open_item_info_dialog(cfg_id, 0)
end

local function _open_npc_cloth_gelian_shop(parameters)
  local shop_id = parameters and parameters[1] or 0
  local level = parameters and parameters[2] or 0
  local open_recycle_tab = parameters and parameters[3] == 1
  local recycle_only = parameters and parameters[4] == 1
  local camera_target_guid = parameters and parameters[5] or 0
  shop_module:open_npc_cloth_gelian_sell_page({
    shop_id = shop_id,
    level = level,
    recycle_only = recycle_only,
    camera_target_guid = camera_target_guid,
    tab = (recycle_only or open_recycle_tab) and "recycle" or "buy"
  })
end

local function _theme_season_hud_info(parameters)
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.theme_season_hud_info, {
    task_id = parameters[1],
    is_start = parameters[2]
  })
end

local function _open_npc_cloth_machine_shop(parameters)
  local shop_id = parameters and parameters[1] or 0
  local level = parameters and parameters[2] or 0
  local npc_id = parameters and parameters[3] or 0
  shop_module:open_npc_cloth_machine_sell_page({
    shop_id = shop_id,
    level = level,
    npc_id = npc_id
  })
end

local function _mobile_hud_custom(parameters)
  UIManagerInstance:open("UI/MobileHUDCustom/MobileHUDCustomPage")
end

local function _open_gelian_market_social_page()
  if gelian_market_module:try_block_crop_market_with_tip() then
    return
  end
  if CsGeLianMarketModuleUtil.QueryPlayerData(CS.miHoYo.HYG.GeLianMarketScope.Self).State.IsUnlock ~= true then
    UIUtil.show_tips_by_text_id("Market_InfoBoard_Unlock_Tip")
    return
  end
  UIManagerInstance:open("UI/GeLianMarket/GeLianMarketSocialPage", {is_galactic = true})
end

local function _open_curio_emporium(parameters)
  local tag_id = parameters and parameters[1] or nil
  if tag_id == 0 then
    tag_id = nil
  end
  local close_cb = parameters and parameters[2] or nil
  if not curio_emporium_module:open_curio_emporium_page(tag_id, close_cb) and close_cb then
    close_cb()
  end
end

local function _cook_start(parameters)
  UIManagerInstance:open("UI/Cooking/CookStartPage")
end

local function _museum_answer(parameters)
  UIManagerInstance:open("UI/Museum/MuseumAnswerPage", {
    close_cb = parameters and parameters[1] or nil
  })
end

local function _museum_choose_livingthing(parameters)
  UIManagerInstance:open("UI/Museum/MuseumChooseLivingthingDialog", {
    close_cb = parameters and parameters[1] or nil
  })
end

local function _museum_today_unlocked_codex_info(parameters)
  local creature_id = parameters and parameters[1] or nil
  if creature_id == nil or creature_id == 0 then
    return
  end
  UIManagerInstance:open("UI/Codex/ComplexDetailPage/ComplexCodexInfoPage", {
    item_id = creature_id,
    enter_type = codex_module.codex_page_enter_type.codex_hud_tip,
    navigation_item_ids = {creature_id}
  })
end

local function _gem_stone_reward_tip()
  UIManagerInstance:open("UI/Gemstone/GemstoneResultShowInfo")
end

open_lua_ui_module.lua_ui_type = {
  none = 0,
  packet = 1,
  tool_table = 2,
  homeward = 5,
  house_upgrade = 6,
  in_game_letter = 7,
  le_mi_achieve = 8,
  diy_handbook = 9,
  register = 10,
  phone = 11,
  road_sign = 12,
  loan_sign = 13,
  dine_together = 15,
  entity_shop = 16,
  tv_shopping = 17,
  task_award_tips = 18,
  planet_tree = 19,
  simple_camera = 20,
  series_task_tips = 21,
  area_select_tool = 22,
  attrib_unlock_tips = 23,
  player_visit = 24,
  galactic_bazaar_bulletin = 25,
  npc_weeding_box = 26,
  galactic_bazaar_dance_shop = 27,
  talking_board = 28,
  planet_choose = 29,
  star_map_detail = 30,
  mi_you_zhu = 31,
  message_board = 32,
  host_message = 33,
  diy_recipe_info = 34,
  magic_chat_table = 35,
  stall_seller = 37,
  stall_buyer = 38,
  appearance_cloth = 39,
  appearance_dress = 40,
  furniture_dyeing_packet = 41,
  stall_exchange = 42,
  gift_table_receive = 43,
  mystery_box_main = 44,
  npc_take_photo = 45,
  player_card = 46,
  holding_signboard = 47,
  cook_checkout_dialog = 48,
  little_corner_event_page = 49,
  little_corner_past_event_page = 50,
  little_corner_post = 51,
  rabbit_tabletop = 52,
  weather_clock = 53,
  galactic_bazaar_dance_select_music = 54,
  set_timer_dialog = 55,
  photo_frame_page = 56,
  npc_topic_dialog = 57,
  item_info_dialog = 58,
  npc_cloth_gelian_shop = 59,
  theme_season_hud_info = 60,
  npc_cloth_machine_shop = 61,
  spring_festival_exchange_craft = 62,
  spring_festival_tassel_shopping = 63,
  spring_festival_bartering = 64,
  riddle_reward_page = 65,
  spring_festival_lantern_make_wish_page = 66,
  mobile_hud_custom = 67,
  spring_festival_coin_shopping = 68,
  family_comment = 69,
  pass_daily_reward = 70,
  star_etiquette_gift_card = 71,
  hair_dyeing = 72,
  gelian_food_market_social_page = 73,
  hair_dyeing_flower_exchange = 74,
  npc_take_photo_shoot = 75,
  common_info_tip = 76,
  curio_emporium = 77,
  station_promo_pic = 78,
  cook_start = 79,
  countdown_photo_shoot = 80,
  npc_hangout_photo_view = 81,
  museum_answer = 82,
  museum_choose_livingthing = 83,
  museum_today_unlocked_codex_info = 84,
  gem_stone_reward_tip = 85
}
local ui_type_functions = {
  [open_lua_ui_module.lua_ui_type.packet] = _packet,
  [open_lua_ui_module.lua_ui_type.tool_table] = _tool_table,
  [open_lua_ui_module.lua_ui_type.homeward] = _homeward,
  [open_lua_ui_module.lua_ui_type.house_upgrade] = _house_upgrade,
  [open_lua_ui_module.lua_ui_type.in_game_letter] = _in_game_letter,
  [open_lua_ui_module.lua_ui_type.le_mi_achieve] = _le_mi_achieve,
  [open_lua_ui_module.lua_ui_type.diy_handbook] = _diy_handbook,
  [open_lua_ui_module.lua_ui_type.register] = _register,
  [open_lua_ui_module.lua_ui_type.phone] = _phone,
  [open_lua_ui_module.lua_ui_type.road_sign] = _road_sign,
  [open_lua_ui_module.lua_ui_type.loan_sign] = _loan_sign,
  [open_lua_ui_module.lua_ui_type.dine_together] = _dine_together,
  [open_lua_ui_module.lua_ui_type.entity_shop] = _entity_shop,
  [open_lua_ui_module.lua_ui_type.tv_shopping] = _tv_shopping,
  [open_lua_ui_module.lua_ui_type.task_award_tips] = _task_award_tips,
  [open_lua_ui_module.lua_ui_type.planet_tree] = _planet_tree,
  [open_lua_ui_module.lua_ui_type.simple_camera] = _simple_camera,
  [open_lua_ui_module.lua_ui_type.series_task_tips] = _series_task_tips,
  [open_lua_ui_module.lua_ui_type.area_select_tool] = _area_select_tool,
  [open_lua_ui_module.lua_ui_type.attrib_unlock_tips] = _attrib_unlock_tips,
  [open_lua_ui_module.lua_ui_type.player_visit] = _player_visit,
  [open_lua_ui_module.lua_ui_type.galactic_bazaar_bulletin] = _galactic_bazaar_bulletin,
  [open_lua_ui_module.lua_ui_type.npc_weeding_box] = _npc_weeding_box,
  [open_lua_ui_module.lua_ui_type.galactic_bazaar_dance_shop] = _galactic_bazaar_dance_shop,
  [open_lua_ui_module.lua_ui_type.talking_board] = _talking_board,
  [open_lua_ui_module.lua_ui_type.planet_choose] = _planet_choose,
  [open_lua_ui_module.lua_ui_type.star_map_detail] = _star_map_detail,
  [open_lua_ui_module.lua_ui_type.mi_you_zhu] = _mi_you_zhu,
  [open_lua_ui_module.lua_ui_type.message_board] = _message_board,
  [open_lua_ui_module.lua_ui_type.host_message] = _host_message,
  [open_lua_ui_module.lua_ui_type.diy_recipe_info] = _diy_recipe_info,
  [open_lua_ui_module.lua_ui_type.magic_chat_table] = _magic_chat_table,
  [open_lua_ui_module.lua_ui_type.stall_seller] = _open_stall_master_page,
  [open_lua_ui_module.lua_ui_type.stall_buyer] = _open_stall_buyer_page,
  [open_lua_ui_module.lua_ui_type.appearance_cloth] = _open_appearance_cloth_page,
  [open_lua_ui_module.lua_ui_type.appearance_dress] = _open_appearance_dress_page,
  [open_lua_ui_module.lua_ui_type.furniture_dyeing_packet] = _open_furniture_dyeing_packet_page,
  [open_lua_ui_module.lua_ui_type.stall_exchange] = _open_stall_exchange_page,
  [open_lua_ui_module.lua_ui_type.gift_table_receive] = _open_gift_table_receive_page,
  [open_lua_ui_module.lua_ui_type.mystery_box_main] = _open_mystery_box_main_page,
  [open_lua_ui_module.lua_ui_type.npc_take_photo] = _open_npc_take_photo_page,
  [open_lua_ui_module.lua_ui_type.player_card] = _open_player_card_page,
  [open_lua_ui_module.lua_ui_type.holding_signboard] = _open_holding_signboard_page,
  [open_lua_ui_module.lua_ui_type.cook_checkout_dialog] = _open_cook_checkout_dialog,
  [open_lua_ui_module.lua_ui_type.little_corner_event_page] = _open_little_corner_event_page,
  [open_lua_ui_module.lua_ui_type.little_corner_past_event_page] = _open_little_corner_past_event_page,
  [open_lua_ui_module.lua_ui_type.little_corner_post] = _open_little_corner_post,
  [open_lua_ui_module.lua_ui_type.rabbit_tabletop] = _open_rabbit_tabletop,
  [open_lua_ui_module.lua_ui_type.weather_clock] = _open_weather_clock,
  [open_lua_ui_module.lua_ui_type.galactic_bazaar_dance_select_music] = _open_galactic_bazaar_dance_select_music_page,
  [open_lua_ui_module.lua_ui_type.set_timer_dialog] = _open_set_timer_dialog,
  [open_lua_ui_module.lua_ui_type.photo_frame_page] = _open_photo_frame_page,
  [open_lua_ui_module.lua_ui_type.npc_topic_dialog] = _npc_topic_dialog,
  [open_lua_ui_module.lua_ui_type.item_info_dialog] = _open_item_info_dialog,
  [open_lua_ui_module.lua_ui_type.npc_cloth_gelian_shop] = _open_npc_cloth_gelian_shop,
  [open_lua_ui_module.lua_ui_type.theme_season_hud_info] = _theme_season_hud_info,
  [open_lua_ui_module.lua_ui_type.npc_cloth_machine_shop] = _open_npc_cloth_machine_shop,
  [open_lua_ui_module.lua_ui_type.spring_festival_exchange_craft] = _open_spring_festival_exchange_craft,
  [open_lua_ui_module.lua_ui_type.spring_festival_tassel_shopping] = _open_spring_festival_tassel_shopping,
  [open_lua_ui_module.lua_ui_type.spring_festival_bartering] = _open_spring_festival_bartering,
  [open_lua_ui_module.lua_ui_type.mobile_hud_custom] = _mobile_hud_custom,
  [open_lua_ui_module.lua_ui_type.riddle_reward_page] = _open_riddle_reward_page,
  [open_lua_ui_module.lua_ui_type.spring_festival_lantern_make_wish_page] = _open_spring_festival_lantern_make_wish_page,
  [open_lua_ui_module.lua_ui_type.spring_festival_coin_shopping] = _open_spring_festival_coin_shopping,
  [open_lua_ui_module.lua_ui_type.family_comment] = _family_comment,
  [open_lua_ui_module.lua_ui_type.pass_daily_reward] = _pass_daily_reward,
  [open_lua_ui_module.lua_ui_type.star_etiquette_gift_card] = _star_etiquette_gift_card,
  [open_lua_ui_module.lua_ui_type.hair_dyeing] = _open_hair_dyeing_page,
  [open_lua_ui_module.lua_ui_type.gelian_food_market_social_page] = _open_gelian_market_social_page,
  [open_lua_ui_module.lua_ui_type.hair_dyeing_flower_exchange] = _open_hair_dyeing_flower_exchange_page,
  [open_lua_ui_module.lua_ui_type.npc_take_photo_shoot] = _npc_take_photo_shoot,
  [open_lua_ui_module.lua_ui_type.common_info_tip] = _common_info_tip,
  [open_lua_ui_module.lua_ui_type.curio_emporium] = _open_curio_emporium,
  [open_lua_ui_module.lua_ui_type.station_promo_pic] = _host_message,
  [open_lua_ui_module.lua_ui_type.cook_start] = _cook_start,
  [open_lua_ui_module.lua_ui_type.countdown_photo_shoot] = _countdown_photo_shoot,
  [open_lua_ui_module.lua_ui_type.npc_hangout_photo_view] = _npc_hangout_photo_view,
  [open_lua_ui_module.lua_ui_type.museum_answer] = _museum_answer,
  [open_lua_ui_module.lua_ui_type.museum_choose_livingthing] = _museum_choose_livingthing,
  [open_lua_ui_module.lua_ui_type.museum_today_unlocked_codex_info] = _museum_today_unlocked_codex_info,
  [open_lua_ui_module.lua_ui_type.gem_stone_reward_tip] = _gem_stone_reward_tip
}

function open_lua_ui_module:_handle_open_lua_ui(ui_data)
  if is_null(ui_data) then
    return
  end
  local option_callback = ui_type_functions[ui_data.uiType]
  if option_callback then
    option_callback(array_to_table(ui_data.parameters))
  end
end

function open_lua_ui_module:open_lua_ui(ui_type, parameters)
  local option_callback = ui_type_functions[ui_type]
  if option_callback then
    option_callback(array_to_table(parameters or {}))
  end
end

return open_lua_ui_module
