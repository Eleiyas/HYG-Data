item_module = item_module or {}

function item_module:add_event()
  item_module:remove_event()
  self._events = {}
  self._events[EventID.LuaShowGetItemTip] = pack(self, self._add_item)
  self._events[EventID.LuaChangePacket] = pack(self, self._on_packet_change)
  self._events[EventID.UpdateCoinData] = pack(self, self._on_item_change_end)
  self._events[EventID.OpenMakeItemFinishInfo] = pack(self, self._open_make_item_finish_info)
  self._events[EventID.OpenGetItemCommonDialog] = pack(self, self._open_get_item_common_dialog)
  self._events[EventID.OpenGetItemCommonDialogAndWaitClose] = pack(self, self._open_get_item_common_dialog_wait_close)
  self._events[EventID.OpenNpcGiftRewardDialog] = pack(self, self._open_npc_gift_reward_dialog)
  self._events[EventID.OnUseCardItemRsp] = pack(self, self._on_use_card_item_rsp)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function item_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function item_module:get_item_name_by_id(item_id, server_data)
  local ret_name = ""
  local cfg = item_module:get_cfg_by_id(item_id)
  if cfg then
    ret_name = cfg.name
    if not is_null(server_data) then
      local npc_house_info = server_data.NpcHouseAnchor
      if not is_null(npc_house_info) then
        local npc_id = npc_house_info.NpcConfigId
        local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_id)
        local npc_name = ""
        if npc_cfg then
          npc_name = UIUtil.get_text_by_id("Item_NpcPossessive", npc_cfg.name)
        end
        return npc_name .. ret_name
      end
    end
  end
  return ret_name
end

function item_module:get_coin_lack_tip(coin_id)
  return UIUtil.get_text_by_id("Common_Coin_Lack_Info", item_module:get_item_name_by_id(coin_id))
end

function item_module:get_item_des_by_id(item_id)
  local item_cfg = item_module:get_cfg_by_id(item_id)
  if is_null(item_cfg) then
    return ""
  end
  return item_cfg.itemdescribe or ""
end

function item_module:get_item_model_path(item_id)
  local asset_path
  if item_module:item_is_recipe(item_id) then
    asset_path = BEntityCfg.GetDisplayAssetPath(item_id)
  else
    local id_cfg = item_module:get_id_cfg_by_id(item_id)
    if not is_null(id_cfg) then
      if is_null(id_cfg.entityCfg) then
        asset_path = ""
      else
        asset_path = id_cfg.entityCfg.assetpath
      end
    end
  end
  if not string.is_valid(asset_path) or string.find(asset_path, "#N/A") or asset_path[#asset_path] == "/" then
    return ""
  end
  return asset_path
end

function item_module:_filter_special_type(data)
  local item_cfg = data.cfg
  if UIUtil.is_valid_text_id(item_cfg.textid_getdescribe) then
    UIManagerInstance:open("UI/MiTai/MiTaiItemTip", {data = data})
    return false
  end
  return false
end

function item_module:filter_item_tip_by_data(data)
  if data.IsCoin and (data.id == back_bag_module.coin_type.original_recharge or data.id == back_bag_module.coin_type.secondary_recharge) then
    return true
  end
  if data.ConFigID == 200100 then
    return true
  end
  local dyeing = hair_dyeing_module
  if dyeing ~= nil and dyeing.try_defer_fragment_item_tip ~= nil and dyeing:try_defer_fragment_item_tip(data) then
    return true
  end
  local suppressed_ids = item_module._suppressed_get_item_tip_ids
  if suppressed_ids ~= nil and suppressed_ids[data.ConFigID] then
    return true
  end
  return false
end

function item_module:set_get_item_tip_suppressed(item_id, suppressed)
  if item_id == nil or item_id <= 0 then
    return
  end
  self._suppressed_get_item_tip_ids = self._suppressed_get_item_tip_ids or {}
  self._suppressed_get_item_tip_ids[item_id] = suppressed and true or nil
end

function item_module:show_get_item_tip(item_data)
  if not CsCreatePlayerManagerUtil.IsNull() and CsCreatePlayerManagerUtil.creatingPlayer then
    return
  end
  if RuntimeWorldEditor.Current and RuntimeWorldEditor.Current.IsInEditMode then
    return
  end
  if is_null(item_data) then
    return
  end
  if item_module:_filter_special_type(item_data) then
    return
  end
  if item_module:filter_item_tip_by_data(item_data) then
    return
  end
  if item_module:is_road(item_data.ConFigID) then
    return
  end
  hud_info_module:show_hud_info_ui(hud_info_module.hud_ui_type.get_item_tip, item_data)
end

function item_module:_add_item(item_data)
  if self._item_tips_show_num < 10 then
    self._item_tips_show_num = self._item_tips_show_num + 1
    item_module:show_get_item_tip(item_data)
  end
  if item_data == nil or item_data.IsCoin then
    return
  end
  if item_module:is_road(item_data.ConFigID) then
    return
  end
  if item_data.ConFigID == 22005 then
    item_module:add_auto_eat_item(item_data)
    item_module:auto_use_recipe()
  elseif item_module:is_expansion_ticket(0, item_data.idCfg) or item_module:is_function_unlock(0, item_data.idCfg) then
    if self._auto_learn_secretly then
      item_module:set_auto_learn_secretly(false)
      item_module:add_auto_eat_item(item_data)
      item_module:auto_use_recipe()
    end
  elseif item_module:is_flyer(0, item_data.idCfg) then
    item_module:add_leaflet_data(item_data)
  end
end

function item_module:_on_item_change_end()
  self._item_tips_show_num = 0
end

function item_module:add_leaflet_data(item_data)
  local is_open = false
  if self._tbl_leaflet_data == nil then
    self._tbl_leaflet_data = {}
    is_open = true
  end
  table.insert(self._tbl_leaflet_data, item_data)
  if is_open then
    item_module:open_leaflet_page()
  end
end

function item_module:get_leaflet_data()
  if self._tbl_leaflet_data == nil or #self._tbl_leaflet_data <= 0 then
    return nil
  end
  local ret_data = self._tbl_leaflet_data[1]
  table.remove(self._tbl_leaflet_data, 1)
  return ret_data
end

function item_module:close_leaflet_data()
  self._tbl_leaflet_data = nil
end

function item_module:get_item_total_num_by_cfg_id(cfg_id)
  local packet_num = back_bag_module:get_item_num(cfg_id)
  local depot_num = warehouse_module:get_warehouse_item_num(cfg_id)
  return packet_num + depot_num
end

function item_module:get_item_bag_type_by_id(cfg_id)
  if cfg_id and 0 < cfg_id then
    local cfg = item_module:get_cfg_by_id(cfg_id)
    if cfg then
      return cfg.bagtype
    end
  end
  Logger.LogError("物品未配置bagType item_id = " .. cfg_id)
  return ItemBagType.BagTypeNone
end

function item_module:get_item_quality_by_id(item_id)
  if item_id and 0 < item_id then
    local cfg = item_module:get_cfg_by_id(item_id)
    if cfg then
      return cfg.rank or 0
    end
  end
  return 0
end

function item_module:add_auto_eat_item(item_data)
  if self._auto_eat_item == nil then
    self._auto_eat_item = {}
  end
  table.insert(self._auto_eat_item, item_data)
end

function item_module:auto_use_recipe()
  if self._auto_eat_item == nil then
    return
  end
  if #self._auto_eat_item <= 0 then
    self._auto_eat_item = nil
    return
  end
  local item_data = self._auto_eat_item[1]
  table.remove(self._auto_eat_item, 1)
  item_module:play_eate_req(item_data)
end

function item_module:get_auto_use_recipe_num()
  if self._auto_eat_item == nil then
    return 0
  end
  return #self._auto_eat_item
end

function item_module:can_operate_card_item(show_tip)
  if GameplayUtilities_Avatar.ShouldShowPacketPageUnavailableTip() then
    if show_tip then
      UIUtil.show_tips_by_text_id("Common_Page_Lock_Tip")
    end
    return false
  end
  if GameplayUtilities_Avatar.UIDefaultValidatePlayerStates() == false then
    return false
  end
  if not OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateBag) then
    if show_tip then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id("CommonTips_FunctionNotEnabled"))
    end
    return false
  end
  return true
end

function item_module:_on_packet_change(change_data)
  item_module:_on_item_change_end()
  if is_null(change_data) then
    return
  end
  local dic_cfg = {}
  local lst_idea = {}
  local lst_cook = {}
  local add_items = list_to_table(change_data.addItems)
  for _, item_data in ipairs(add_items) do
    item_module:_try_collect_unlearned_card_item(item_data, lst_idea, lst_cook, dic_cfg)
  end
  local change_dic = dic_to_table(change_data.changeItems)
  for guid, change_num in pairs(change_dic) do
    if change_num ~= nil and 0 < change_num then
      local item_data = back_bag_module:get_item_by_guid(guid)
      item_module:_try_collect_unlearned_card_item(item_data, lst_idea, lst_cook, dic_cfg)
    end
  end
  if 0 < #lst_idea then
    lua_event_module:send_event(lua_event_module.event_type.get_new_card_item, lst_idea, back_bag_module.batch_use_card_item_type.idea_card)
  end
  if 0 < #lst_cook then
    lua_event_module:send_event(lua_event_module.event_type.get_new_card_item, lst_cook, back_bag_module.batch_use_card_item_type.cook_recipe)
  end
end

function item_module:_try_collect_unlearned_card_item(item_data, lst_idea, lst_cook, dic_cfg)
  if item_data == nil or item_data.IsCoin then
    return
  end
  local cfg_id = item_data.ConFigID
  if cfg_id == nil or dic_cfg[cfg_id] then
    return
  end
  if item_module:item_is_recipe(cfg_id) then
    local recipe_cfg = recipe_module:get_recipe_cfg_by_id(cfg_id)
    if recipe_cfg ~= nil and not recipe_module:recipe_is_learn(cfg_id) then
      dic_cfg[cfg_id] = true
      table.insert(lst_idea, item_data)
    end
    return
  end
  if item_module:item_is_cooking_recipe(cfg_id) then
    local cook_recipe_cfg = ExcelDataUtil.get_value(typeof(BCookRecipeCfg), cfg_id)
    if is_null(cook_recipe_cfg) then
      return
    end
    local recipe_data = CsCookModuleUtil.GetCookRecipeDataById(cfg_id)
    if recipe_data ~= nil and recipe_data.Proficiency >= recipe_data.MaxProficiency then
      return
    end
    dic_cfg[cfg_id] = true
    table.insert(lst_cook, item_data)
  end
end

function item_module:learn_card_item(item_data, is_cook_recipe)
  if is_null(item_data) then
    return
  end
  if is_cook_recipe then
    item_module:use_card_item_req(item_data, item_data.Count)
    return
  end
  if not CsPacketModuleUtil.CardItemIsLearned(item_data.ConFigID, false) then
    local lst_guid = list_to_table(CsPacketModuleUtil.GetUnlearnedCardItemGuids(false))
    if 1 < #lst_guid then
      UIManagerInstance:open("UI/PacketView/BatchUseCardItemDialog", {
        dialog_type = back_bag_module.batch_use_card_item_type.idea_card,
        lst_guid = item_module:_put_selected_card_guid_first(lst_guid, item_data)
      })
      return
    end
  end
  item_module:use_card_item_req(item_data, 1)
end

function item_module:_put_selected_card_guid_first(lst_guid, item_data)
  local selected_guid = item_data.GUID
  local selected_cfg = item_data.ConFigID
  local lst_sorted = {selected_guid}
  for _, guid in ipairs(lst_guid) do
    if guid ~= selected_guid then
      local other = CsPacketModuleUtil.GetItemByGUID(guid)
      if not is_null(other) and other.ConFigID ~= selected_cfg then
        table.insert(lst_sorted, guid)
      end
    end
  end
  return lst_sorted
end

function item_module:_on_use_card_item_rsp(lst_config_id)
  local lst_recipe_id = {}
  for _, config_id in ipairs(list_to_table(lst_config_id)) do
    if item_module:item_is_recipe(config_id) then
      red_point_module:record_with_id(red_point_module.red_point_type.diy_card_book, config_id)
      table.insert(lst_recipe_id, config_id)
    elseif item_module:item_is_cooking_recipe(config_id) then
    end
  end
  if 0 < #lst_recipe_id then
    item_module:play_recipe_anim(lst_recipe_id)
  end
end

function item_module:play_recipe_anim(lst_recipe_id)
  if lst_recipe_id == nil or #lst_recipe_id <= 0 then
    return
  end
  self._lst_learn_recipe_id = lst_recipe_id
  item_module:set_cur_learn_recipe_id(lst_recipe_id[1])
  item_module:open_learn_recipe_finish_page()
  self._recipe_configId = lst_recipe_id[1]
  player_module:play_learn_anim(self._recipe_configId, function()
    lua_event_module:send_event(lua_event_module.event_type.show_learn_recipe_finish_page, self._lst_learn_recipe_id)
  end)
end

function item_module:set_cur_learn_recipe_id(item_id)
  self._cur_learn_recipe_id = item_id or 0
end

function item_module:get_cur_learn_recipe_id()
  return self._cur_learn_recipe_id or 0
end

function item_module:set_cur_make_item_id(item_id)
  self._cur_make_item_id = item_id or 0
end

function item_module:get_cur_make_item_id()
  return self._cur_make_item_id
end

function item_module:set_cur_make_item_num(num)
  self._cur_make_item_num = num or 0
end

function item_module:get_cur_make_item_num()
  return self._cur_make_item_num
end

function item_module:set_item_num_data(data)
  self._item_num_data = data
end

function item_module:get_item_num_data()
  return self._item_num_data
end

function item_module:set_is_flaunt(is_flaunt)
  self._is_flaunt = is_flaunt
end

function item_module:get_is_flaunt()
  return self._is_flaunt or false
end

function item_module:is_show_star(item_guid, item_data)
  if is_null(item_data) then
    item_data = back_bag_module:get_item_by_guid(item_guid)
  end
  if not is_null(item_data) then
    local star_level = item_data.StarLevel
    if is_null(star_level) then
      return false
    end
    return 0 < star_level and star_level < 6
  end
  return false
end

function item_module:is_show_crown(item_guid, item_data)
  if is_null(item_data) then
    item_data = back_bag_module:get_item_by_guid(item_guid)
  end
  if not is_null(item_data) then
    local star_level = item_data.StarLevel
    if is_null(star_level) then
      return false
    end
    return star_level == 6
  end
  return false
end

function item_module:check_item_countdown(server_data, is_bag)
  local rot_time = server_data.RotTime
  if rot_time < 0 or server_data.isSendRot then
    return false
  end
  if rot_time == 0 then
    if is_bag then
      CsPacketModuleUtil.CheckBagItemCountdown(server_data)
    else
      CsWarehouseModuleUtil.CheckWarehouseItemCountdown(server_data)
    end
    return true
  end
  return false
end

function item_module:check_tags(item_id, id_cfg, tbl_tags)
  if tbl_tags == nil or table.count(tbl_tags) <= 0 then
    return false
  end
  id_cfg = id_cfg or item_module:get_id_cfg_by_id(item_id)
  if not is_null(id_cfg) then
    local is_has_tag = true
    for _, tag in pairs(tbl_tags) do
      if not item_module:check_tag(item_id, id_cfg, tag) then
        is_has_tag = false
        break
      end
    end
    return is_has_tag
  end
  return false
end

function item_module:check_tag(item_id, id_cfg, tag)
  if tag == nil or tag <= 0 then
    return false
  end
  if item_id == nil or item_id <= 0 then
    if is_null(id_cfg) then
      return false
    end
    item_id = id_cfg.id
  end
  return TagUtil.config_has_tag(item_id, tag)
end

function item_module:item_is_recipe(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_ideacard)
end

function item_module:item_is_cooking_recipe(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_cookrecipe)
end

function item_module:is_currency(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_money)
end

function item_module:is_virtual_item(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_virtualitem)
end

function item_module:is_player_title(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_payertitle)
end

function item_module:is_hand_decoration(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.chandheldtool_handheldtool_onehandholditem)
end

function item_module:is_insect(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism_animal_landcreature_insect)
end

function item_module:is_organism(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism)
end

function item_module:is_animal(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism_animal)
end

function item_module:is_river_fish(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism_animal_fish_riverfish)
end

function item_module:is_marine_fish(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism_animal_fish_seafish)
end

function item_module:is_reef_organism(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism_animal_sealife)
end

function item_module:is_clothing(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.clothing)
end

function item_module:is_npc_cloth(item_id)
  item_id = tonumber(item_id) or 0
  return 0 < item_id and not is_null(ExcelDataUtil.get_value(typeof(BNpcOutfitsCfg), item_id))
end

function item_module:get_cloth_size_text_id(cfg_id)
  local npc_outfit_cfg = ExcelDataUtil.get_value(typeof(CS.miHoYo.HYG.ExcelData.BNpcOutfitsCfg), cfg_id)
  if is_null(npc_outfit_cfg) then
    return nil
  end
  local has_path1 = string.is_valid(npc_outfit_cfg.assetpath1)
  local has_path2 = string.is_valid(npc_outfit_cfg.assettpath2)
  local has_path3 = string.is_valid(npc_outfit_cfg.assettpath3)
  local path_count = (has_path1 and 1 or 0) + (has_path2 and 1 or 0) + (has_path3 and 1 or 0)
  if has_path1 and has_path2 and has_path3 then
    return "ClothSizeDisplay_SML"
  elseif has_path1 and has_path2 and not has_path3 then
    return "ClothSizeDisplay_SM"
  elseif path_count == 1 then
    return "ClothSizeDisplay_NPC"
  else
    return "ClothSizeDisplay_NULL"
  end
end

function item_module:is_eyes(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.clothing_eyes)
end

function item_module:is_eyebrow(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.clothing_eyebrow)
end

function item_module:is_hair(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.clothing_hair)
end

function item_module:is_skin(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.clothing_skin)
end

function item_module:is_photo(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_photo)
end

function item_module:is_task_item(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.cfunction_taskitem)
end

function item_module:is_flyer(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_flyer)
end

function item_module:is_paperplane(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism_othercreature_flyingmeteor_paperplane)
end

function item_module:is_drift_box(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.driftbox)
end

function item_module:is_birthday_npc_gift(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, 562168896)
end

function item_module:is_expansion_ticket(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_backpackexpansionticket)
end

function item_module:is_function_unlock(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_toolring)
end

function item_module:is_seed_bag(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.chandheldtool_handheldtool_tool_seedbag)
end

function item_module:is_growing_crop(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism_plant_crop_growingcrop)
end

function item_module:is_mature_crop(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism_plant_crop_maturecrop)
end

function item_module:is_tool(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.chandheldtool_handheldtool_tool)
end

function item_module:is_condiment(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.condiment)
end

function item_module:is_npc_photo(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_photo_npcphoto)
end

function item_module:is_golden_ingredients(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.ingredients_ingredients_rank_ingredients_golden)
end

function item_module:is_purple_ingredients(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.ingredients_ingredients_rank_ingredients_purple)
end

function item_module:is_ingredients(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.ingredients)
end

function item_module:is_food(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.food)
end

function item_module:is_food_perfect(item)
  if is_null(item) or is_null(item.FoodExtension) then
    return false
  end
  local level = item.FoodExtension.CookProficiencyLevel or 0
  if level <= 0 then
    return false
  end
  local max_lv = CsCookModuleUtil.MaxCookProficiencyLevel or 0
  return 0 < max_lv and level >= max_lv
end

function item_module:is_lustrous(item)
  if is_null(item) then
    return false
  end
  return 0 < (item.ColorVariantId or 0)
end

function item_module:get_item_sell_price(item)
  if is_null(item) then
    return 0
  end
  return CsPacketModuleUtil.GetItemPrice(item.GUID, item)
end

function item_module:get_item_show_buff_id(item)
  if is_null(item) or is_null(item.FoodExtension) then
    return 0
  end
  return CsPacketModuleUtil.GetFirstShowBuffIdByItem(item)
end

function item_module:get_sell_price_range_str(min_price, max_price)
  if min_price == max_price then
    return TextMapFormatUtil.FormatInteger(min_price)
  end
  return string.format("%s~%s", TextMapFormatUtil.FormatInteger(min_price), TextMapFormatUtil.FormatInteger(max_price))
end

function item_module:is_stack_need_select_by_price(stack)
  if is_null(stack) or stack:IsSingle() or stack.Count <= 1 then
    return false
  end
  return item_module:is_food(stack.ConfigId)
end

function item_module:is_handheld_tool(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.chandheldtool_handheldtool)
end

function item_module:is_contain_cup(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.food_containtype_contain_cup)
end

function item_module:is_contain_coffee_cup(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.chandheldtool_handheldtool_performitem_coffeecup)
end

function item_module:is_road(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.unlockitem_unlockroad)
end

function item_module:is_furniture(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.furniture)
end

function item_module:is_wall_paper(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.furniture_hardsurfaces_wallpaneling)
end

function item_module:is_auto_use(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.cfunction_autouseitem)
end

function item_module:is_unlock_appearance_card(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.unlockappearancecard)
end

function item_module:is_luca_hold(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.chandheldtool_handheldtool_performitem_lucahold)
end

function item_module:is_clothing_handheld(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.clothing_handheld)
end

function item_module:is_building_pack(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.building_house_buildingpack)
end

function item_module:is_tool_skin(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_toolskin)
end

function item_module:is_npc_photo_by_server_data(server_data)
  if is_null(server_data) then
    return false
  end
  local id_cfg = item_module:get_id_cfg_by_id(server_data.ConFigID)
  if is_null(id_cfg) then
    return false
  end
  return item_module:is_npc_photo(server_data.ConFigID, id_cfg)
end

function item_module:is_fruits_crop(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism_plant_crop_fruitscrop)
end

function item_module:is_eye_color_unlock(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.unlockappearancecard_unlockcolor_unlockeyecolor)
end

function item_module:is_hair_color_unlock(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.unlockappearancecard_unlockcolor_unlockhaircolor)
end

function item_module:is_reaction_card(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_reactioncard)
end

function item_module:is_appearance_color_unlock_card(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.unlockappearancecard_unlockcolor)
end

function item_module:is_appearance_style_unlock_card(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.unlockappearancecard_unlockstyle)
end

function item_module:is_eye_style_unlock(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.unlockappearancecard_unlockstyle_unlockeye)
end

function item_module:is_hair_style_unlock(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.unlockappearancecard_unlockstyle_unlockhair)
end

item_module.card_item_show_type = {
  Normal = 0,
  Recipe = 1,
  Cookbook = 2,
  AppearanceCard = 3,
  ColorCard = 4,
  Suit = 5,
  IdeaCard = 6
}

function item_module:get_card_item_show_type(item_id, id_cfg)
  local show_type = item_module.card_item_show_type
  if item_module:item_is_recipe(item_id, id_cfg) then
    return show_type.IdeaCard
  elseif item_module:item_is_cooking_recipe(item_id, id_cfg) then
    return show_type.Cookbook
  elseif item_module:is_unlock_appearance_card(item_id, id_cfg) then
    if item_module:is_hair_color_unlock(item_id, id_cfg) or item_module:is_eye_color_unlock(item_id, id_cfg) or item_module:is_hair_style_unlock(item_id, id_cfg) or item_module:is_eye_style_unlock(item_id, id_cfg) then
      return show_type.ColorCard
    else
      return show_type.AppearanceCard
    end
  end
  return show_type.Normal
end

function item_module:is_lottery(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_lottery)
end

function item_module:is_streetgift(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_streetgift)
end

function item_module:is_gift(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_gift)
end

function item_module:is_fertilizer_bag(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.chandheldtool_handheldtool_tool_fertilizerbag)
end

function item_module:is_send_gift(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_present)
end

function item_module:is_xmeishe_xoidse(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.specialitem_xmeishexoidse)
end

function item_module:is_furniture_set(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.set_furnitureset)
end

function item_module:is_time_limit_item(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.timelimititem)
end

function item_module:get_time_limit_cfg(item_id)
  if item_id == nil or item_id <= 0 then
    return nil
  end
  if self._time_limit_cfg_dict == nil then
    self._time_limit_cfg_dict = {}
    local cfgs = ExcelDataUtil.get_table(typeof(BTimeLimitItemCfg)) or {}
    for _, cfg in pairs(cfgs) do
      local id_list = list_to_table(cfg.ImelimitItemList)
      for _, id in ipairs(id_list) do
        self._time_limit_cfg_dict[id] = cfg
      end
    end
  end
  return self._time_limit_cfg_dict[item_id]
end

function item_module:get_activity_only_item_info(item_id, id_cfg)
  if not item_module:is_time_limit_item(item_id, id_cfg) then
    return false, 0
  end
  if item_id == nil or item_id <= 0 then
    if is_null(id_cfg) then
      return false, 0
    end
    item_id = id_cfg.id
  end
  local cfg = item_module:get_time_limit_cfg(item_id)
  if cfg == nil or cfg.timelimittype ~= 4 then
    return false, 0
  end
  local is_activity_only = cfg.isitemcountdown == true or cfg.isitemcountdown == 1
  if not is_activity_only then
    return false, 0
  end
  local activity_id = tonumber(cfg.timelimitparam) or 0
  if activity_id <= 0 then
    return false, 0
  end
  return true, activity_id
end

function item_module:is_poison_item(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.cfunction_ingredients_poison)
end

function item_module:is_flower_plant_item(item_id, id_cfg)
  return item_module:check_tag(item_id, id_cfg, EntityTagTags.Tags.organism_plant_lowplant_flowerplant)
end

return item_module or {}
