local M = G.Class("ItemDetailPanel", G.UIPanel)
local base = G.UIPanel
local xiwei_gift_details_dialog = require("UI/ConfirmView/XiweiGiftDetailsDialog")
local NPC_CLOTH_SIZE_ITEM_CLS = "UI/NpcCloth/NpcClothSizeItem"
local season_up_util = gelian_market_module.season_up_util
local color_util = gelian_market_module.color_util
local crop_state_item_cls = "UI/GeLianMarket/GeLianFoodMarketCropStateItem"
local MAX_COLOR_TAG_COUNT = 3
local max_countdown_update_time = 5
local item_bg_state = {
  empty = 0,
  recipe = 1,
  cooking = 2
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/ItemDetailPanel"
  self._stack = nil
  self._first_item = nil
  self._star_cls = nil
  self._content_height = 0
  self._scroll_rect_content_height = 0
  self._all_tag_group_items = nil
  self._countdown = 0
  self._countdown_update_time = 0
  self._is_activity_only = false
  self._is_show = false
  self._npc_cloth_size_item = nil
  self._crop_state_item = nil
end

function M:on_create()
  base.on_create(self)
  if not is_null(self._scroll_rect_content) then
    self._scroll_rect_content_height = self._scroll_rect_content.transform:GetHeight()
    self:bind_callback(self._scroll_rect_content, function(v2)
      self:_refresh_arrow_show_state()
    end)
  end
  if not is_null(self._trans_already_dyed_tag) then
    UIUtil.set_active(self._trans_already_dyed_tag, false)
  end
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_show = true
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._countdown >= 0 then
    self._countdown = self._countdown - deltaTime
    self._countdown_update_time = self._countdown_update_time - deltaTime
    if 0 >= self._countdown_update_time then
      self:_refresh_countdown_ui()
      self._countdown_update_time = max_countdown_update_time
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  self._is_show = false
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_gacha_detail, pack(self, M._on_btn_gacha_detail_click))
  if not_null(self._btn_blueprint_reward) then
    self:bind_callback(self._btn_blueprint_reward, pack(self, M._on_btn_blueprint_reward_click))
  end
  self:bind_callback(self._btn_show_info, pack(self, M._on_btn_show_info_click))
  self:bind_callback(self._btn_info_crop, pack(self, M._on_btn_crop_up_info))
end

function M:_on_btn_gacha_detail_click()
  if self:_is_wrapped_gift_box() then
    UIManagerInstance:open("UI/GachaGiftBox/GiftBoxContentDialog", {
      box_id = self._first_item.ConFigID,
      gift_item_id = self._first_item.GiftBoxExtension.GiftItemId
    })
    return
  end
  local cfg_id = self._first_item.ConFigID
  local data = {box_id = cfg_id}
  if xiwei_gift_details_dialog.try_open(cfg_id, data) then
    return
  end
  UIManagerInstance:open("UI/GachaGiftBox/GachaGiftBoxDialog", data)
end

function M:_on_btn_blueprint_reward_click()
  local blueprint_guid = self._first_item.BlueprintGuid
  if blueprint_guid then
    UIManagerInstance:open("UI/Blueprint/BlueprintEvaluationRewardPage", {blueprint_guid = blueprint_guid})
  end
end

function M:_on_btn_show_info_click()
  item_module:open_item_info_dialog(self._first_item.ConFigID, back_bag_module:get_item_num(self._first_item.ConFigID), self._stack)
end

function M:_on_btn_crop_up_info()
  tutorial_module:open_tutorial_handbook_page_with_tutorial_id(3, 33, 1)
end

function M:show(server_data, show_data)
  if is_null(server_data) then
    self:set_active(false)
    return
  end
  self._countdown = -1
  self._stack = server_data
  self._first_item = server_data.firstItem
  self._countdown_update_time = max_countdown_update_time
  local cfg_id = not_null(self._first_item) and self._first_item.ConFigID or 0
  self._is_activity_only = item_module:get_activity_only_item_info(cfg_id)
  local activity_id = 0
  if not_null(self._first_item) and self._first_item.ActivityId ~= nil then
    activity_id = tonumber(self._first_item.ActivityId) or 0
  end
  if not self._is_activity_only and 0 < activity_id then
    local end_time_utc = activity_center_module:get_activity_end_time_utc(activity_id)
    if end_time_utc <= 0 then
      end_time_utc = self._first_item.ExpireTime
    end
    self._countdown = end_time_utc - TimeUtil.ServerUtcTimeSeconds
  elseif not self._is_activity_only and not_null(self._first_item) and 0 < self._first_item.ExpireTime and item_module:is_time_limit_item(self._first_item.ConFigID) then
    self._countdown = self._first_item.ExpireTime - TimeUtil.ServerUtcTimeSeconds
  end
  self:_refresh_ui(server_data, show_data)
end

function M:hide()
  if not self.is_active then
    return
  end
  if self:is_play_anim() then
    self:stop_playing_anim()
  end
  self:set_active(false)
end

function M:_refresh_ui(stack, show_data)
  local cfg_id = self._first_item.ConFigID
  local is_recipe = item_module:item_is_recipe(cfg_id)
  local is_cooking = item_module:item_is_cooking_recipe(cfg_id)
  if not is_null(self._ui_state_group_item_bg) then
    if is_recipe then
      item_module:set_recipe_card(self._img_recipe_bg, cfg_id, self:get_load_proxy())
    end
    local ui_state = item_bg_state.empty
    if is_recipe then
      ui_state = item_bg_state.recipe
    elseif is_cooking then
      ui_state = item_bg_state.cooking
    end
    self._ui_state_group_item_bg:SetState(ui_state)
  end
  item_module:set_item_big_icon(self._img_icon, 0, self._first_item.cfg, self:get_load_proxy())
  UIUtil.set_text(self._txt_name, item_module:get_item_name_by_id(cfg_id, self._first_item))
  if not_null(self._txt_num) then
    UIUtil.set_text(self._txt_num, TextMapFormatUtil.FormatInteger(stack.Count))
  end
  self._ui_state_group_quality:SetState(self._first_item.cfg.rank)
  self:_refresh_corner_tag_ui(self._first_item, is_recipe)
  self:_refresh_food_perfect_ui(self._first_item)
  self:_refresh_lustrous_ui(self._first_item)
  self:_refresh_des_ui(self._first_item)
  self:_refresh_luka_ui(cfg_id, self._first_item)
  self:_refresh_additional_effects_ui(cfg_id, self._first_item)
  self:_refresh_show_tag_ui(self._first_item)
  self:_refresh_countdown_ui()
  self:_refresh_star_ui(self._first_item)
  self:_refresh_animal_size_ui(self._first_item)
  self:_refresh_floor_area_ui(self._first_item)
  self:_refresh_tag_ui(self._first_item)
  self:_refresh_cloth_size_ui(self._first_item)
  self:_refresh_native_range_tag_ui(self._first_item.idCfg)
  self:_refresh_gacha_detail_btn(cfg_id)
  self:_refresh_blueprint_ui(self._first_item)
  self:_refresh_crop_market_state(show_data)
  self:_refresh_price_fluctuate(show_data)
  self._trans_content:SetAnchoredPosY(0, true)
  if not is_null(self._scroll_rect_content) then
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      self._content_height = self._trans_content:GetHeight()
      self:_refresh_arrow_show_state()
    end)
  end
  if self._is_show then
    Canvas.ForceUpdateCanvases()
    LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_content)
  else
    CsCoroutineManagerUtil.InvokeNextFrame(function()
      Canvas.ForceUpdateCanvases()
      LayoutRebuilder.ForceRebuildLayoutImmediate(self._trans_content)
    end)
  end
end

function M:_refresh_corner_tag_ui(item, is_recipe)
  if is_null(self._state_group_corner_tag_type) then
    return
  end
  local state = item_module.corner_tag_type.none
  if is_null(item) then
    self._state_group_corner_tag_type:SetState(state)
    return
  end
  if item_module:is_furniture(item.ConFigID) and furniture_dyeing_module:has_already_dyeing_by_guid(item.GUID) then
    state = item_module.corner_tag_type.dyed
  elseif item_module:is_animal(item.ConFigID, item.idCfg) and not CsGalleryModuleUtil.HasDonated(item.ConFigID) then
    state = item_module.corner_tag_type.not_donated
  elseif is_recipe and CsPacketModuleUtil.CardItemIsLearned(item.ConFigID, false) then
    state = item_module.corner_tag_type.learned
  end
  self._state_group_corner_tag_type:SetState(state)
end

function M:_refresh_lustrous_ui(item)
  if is_null(self._ui_state_group_lustrous) then
    return
  end
  self._ui_state_group_lustrous:SetState(item_module:is_lustrous(item) and 1 or 0)
end

function M:_refresh_food_perfect_ui(item)
  if is_null(self._obj_food_perfect) then
    return
  end
  UIUtil.set_active(self._obj_food_perfect, item_module:is_food_perfect(item))
end

function M:_refresh_des_ui(item)
  local is_show = string.is_valid(item.idCfg.funcdescribe)
  UIUtil.set_active(self._txt_des, is_show)
  if is_show then
    UIUtil.set_text(self._txt_des, item.idCfg.funcdescribe)
  end
end

function M:_refresh_luka_ui(cfg_id, item)
  if is_null(self._txt_luka) then
    return
  end
  local is_show = item_module:is_luca_hold(cfg_id, item.idCfg)
  UIUtil.set_active(self._txt_luka, is_show)
  if is_show then
    local str = ""
    local cfg = ExcelDataUtil.get_value(typeof(BLucaHeartCfg), cfg_id)
    if not is_null(cfg) then
      local effect_cfg = ExcelDataUtil.get_value(typeof(BEffectCfg), tonumber(cfg.effect))
      if not is_null(effect_cfg) then
        str = effect_cfg.effectname
      end
    end
    UIUtil.set_text(self._txt_luka, str)
  end
end

function M:_refresh_additional_effects_ui(cfg_id, item)
  local additional_effects = ""
  if item_module:is_food(cfg_id, item.idCfg) then
    additional_effects = item_module:get_buffs_by_item(item)
  elseif item_module:is_seed_bag(cfg_id, item.idCfg) then
    additional_effects = self:_get_seed_bag_additional_effects(item)
  elseif item_module:is_growing_crop(cfg_id, item.idCfg) then
    additional_effects = self:_get_growing_crop_additional_effects(item)
  elseif item_module:is_mature_crop(cfg_id, item.idCfg) then
    additional_effects = self:_get_mature_crop_additional_effects(item)
  end
  UIUtil.set_text(self._txt_additional_effects, additional_effects)
end

function M:_refresh_show_tag_ui(item)
  local id_cfg = item.idCfg
  local show_tags = list_to_table(id_cfg.GameplayShowTags)
  local tag_name = ""
  if #show_tags == 1 then
    tag_name = TagUtil.get_tag_name_in_game(show_tags[1])
  elseif #show_tags == 2 then
    tag_name = string.format(UIUtil.get_text_by_id("Bag_Tag_Dot"), TagUtil.get_tag_name_in_game(show_tags[1]), TagUtil.get_tag_name_in_game(show_tags[2]))
  end
  local is_show = string.is_valid(tag_name)
  UIUtil.set_active(self._obj_show_tag, is_show)
  if is_show then
    UIUtil.set_text(self._txt_show_tag, tag_name)
  end
end

function M:_refresh_countdown_ui()
  if not_null(self._trans_activityonly) then
    UIUtil.set_active(self._trans_activityonly, self._is_activity_only)
  end
  if is_null(self._obj_countdown) then
    return
  end
  local is_show_countdown = not self._is_activity_only and self._countdown ~= -1
  UIUtil.set_active(self._obj_countdown, is_show_countdown)
  if self._countdown == -1 or self._first_item.ActivityId == 0 and 0 >= self._first_item.ExpireTime then
    return
  end
  local day, hour, min = LuaTimeUtil.split_time(math.floor(self._countdown))
  local str = ""
  if 0 < day then
    str = string.format(string.gsub(UIUtil.get_text_by_id("TimeLimitItem_Time_day"), "%%%d*d", "%%s"), TextMapFormatUtil.FormatInteger(day))
  elseif 0 < hour then
    str = string.format(string.gsub(UIUtil.get_text_by_id("TimeLimitItem_Time_hour"), "%%%d*d", "%%s"), TextMapFormatUtil.FormatInteger(hour))
  elseif 0 < min then
    str = string.format(string.gsub(UIUtil.get_text_by_id("TimeLimitItem_Time_minute"), "%%%d*d", "%%s"), TextMapFormatUtil.FormatInteger(min))
  else
    str = UIUtil.get_text_by_id("TimeLimitItem_Time_second")
  end
  UIUtil.set_text(self._txt_countdown, str)
end

function M:_refresh_star_ui(item)
  if self._star_cls == nil then
    self._star_cls = item_module:init_star_cls(self._trans_star_level)
  end
  item_module:set_star_cls(self._star_cls, item)
end

function M:_refresh_animal_size_ui(item)
  local is_show = item_module:is_animal(item.ConFigID, item.idCfg)
  UIUtil.set_active(self._obj_animal_size, is_show)
  if is_show then
    if self._stack:IsSingle() then
      UIUtil.set_text(self._txt_animal_size, string.format("%s%s", TextMapFormatUtil.FormatDecimal(CsPacketModuleUtil.GetOrganismSizeByItem(item), 2), UIUtil.get_text_by_id("Codex_SizeCM")))
    else
      local min_size, max_size = CsPacketModuleUtil.GetOrganismMinAndMaxSizeByStack(self._stack)
      if min_size == max_size then
        UIUtil.set_text(self._txt_animal_size, string.format("%s%s", TextMapFormatUtil.FormatDecimal(min_size, 2), UIUtil.get_text_by_id("Codex_SizeCM")))
      else
        UIUtil.set_text(self._txt_animal_size, string.format("%s~%s%s", TextMapFormatUtil.FormatDecimal(min_size, 2), TextMapFormatUtil.FormatDecimal(max_size, 2), UIUtil.get_text_by_id("Codex_SizeCM")))
      end
    end
  end
end

function M:_refresh_floor_area_ui(item)
  if is_null(self._obj_floor_area) then
    return
  end
  local is_furniture = item_module:is_furniture(item.ConFigID, item.idCfg)
  local is_building_pack = item_module:is_building_pack(item.ConFigID, item.idCfg)
  UIUtil.set_active(self._obj_floor_area, is_furniture or is_building_pack)
  if is_furniture or is_building_pack then
    local size_x, size_y = 0, 0
    if is_furniture then
      local entity_cfg = item.entityCfg
      if entity_cfg then
        size_x = entity_cfg.sizex * 0.5
        size_y = entity_cfg.sizez * 0.5
      end
    else
      local cfgs = list_to_table(ExcelDataUtil.get_value(typeof(BHouseAreaCfg), item.ConFigID))
      if 0 < #cfgs then
        size_x = cfgs[1].houseareax2 * 0.5
        size_y = cfgs[1].houseareay2 * 0.5
      end
    end
    UIUtil.set_text(self._txt_floor_area, string.format("%s %s %s", TextMapFormatUtil.FormatDecimal(size_x, 1), TextMapFormatUtil.GetMultiplySign(), TextMapFormatUtil.FormatDecimal(size_y, 1)))
    self._trans_floor_area:SetLocalScale(math.min(size_x, 3), math.min(size_y, 3), 1)
  end
end

function M:_get_food_taste_type(item)
  if is_null(item.FoodExtension) then
    return ""
  end
  return ""
end

function M:_refresh_arrow_show_state()
  if self._content_height <= self._scroll_rect_content_height then
    UIUtil.set_active(self._obj_arrow_top, false)
    UIUtil.set_active(self._obj_arrow_bottom, false)
    return
  end
  local pos_y = self._trans_content:GetAnchoredPosY()
  UIUtil.set_active(self._obj_arrow_top, 20 <= pos_y)
  UIUtil.set_active(self._obj_arrow_bottom, pos_y < self._content_height - self._scroll_rect_content_height - 20)
end

function M:_refresh_tag_ui(item)
  if is_null(item) or is_null(item.cfg) or is_null(self._trans_tag_group) then
    return
  end
  local item_cfg = item.cfg
  local tag_infos = item_module:get_item_group_tags(item_cfg)
  item_module:merge_dyeing_tags_to_color_group(item, tag_infos, MAX_COLOR_TAG_COUNT)
  if self._all_tag_group_items == nil then
    self._all_tag_group_items = {}
  end
  local max_num = math.max(#self._all_tag_group_items, #tag_infos)
  for i = 1, max_num do
    local cls = self._all_tag_group_items[i]
    local tag_info = tag_infos[i]
    if cls == nil then
      cls = self:_init_tag_group_item()
      self._all_tag_group_items[i] = cls
    end
    cls:refresh(tag_info)
  end
end

function M:_refresh_cloth_size_ui(item)
  if is_null(self._obj_cloth_size) or is_null(item) then
    return
  end
  if self._npc_cloth_size_item == nil then
    self._npc_cloth_size_item = self:add_panel(NPC_CLOTH_SIZE_ITEM_CLS, self._obj_cloth_size)
  end
  self._npc_cloth_size_item:refresh_by_item_id(item.ConFigID, item.cfg, {show_player_same = false})
end

function M:_refresh_native_range_tag_ui(cfg)
  if is_null(self._obj_native_range) then
    return
  end
  if is_null(cfg) then
    UIUtil.set_active(self._obj_native_range, false)
    return
  end
  local tag = cfg.NativeRangeTag
  UIUtil.set_active(self._obj_native_range, 0 < tag)
  if 0 < tag then
    UIUtil.set_text(self._txt_native_range, TagUtil.get_tag_name_in_game(tag))
    UIUtil.set_image(self._img_native_range_icon, TagUtil.get_tag_icon(tag), self:get_load_proxy())
  end
end

function M:_init_tag_group_item()
  local trans = self._trans_tag_group:AddChildFromPrefab(self._trans_tag_group_item)
  return self:add_panel("UI/PacketView/TagGroupItem", trans)
end

function M:_refresh_gacha_detail_btn(cfg_id)
  if is_null(self._btn_gacha_detail) then
    return
  end
  local cfg = ExcelDataUtil.get_value(typeof(BItemUseCfg), cfg_id)
  UIUtil.set_active(self._btn_gacha_detail, self:_is_gacha_box(cfg) or self:_is_wrapped_gift_box())
end

function M:_is_wrapped_gift_box()
  return not_null(self._first_item) and self._first_item.GiftBoxExtension ~= nil
end

function M:_is_gacha_box(cfg)
  return not_null(cfg) and cfg.effecttype == "ITEM_USE_EFFECT_OPEN_RANDOM_BOX"
end

function M:_refresh_blueprint_ui(item)
  if is_null(self._trans_blueprint_evaluation) then
    return
  end
  local blueprint_guid = item.BlueprintGuid
  local is_blueprint, blueprint_data = CsBlueprintModuleUtil.PlayerBlueprintMap:TryGetValue(blueprint_guid)
  local blueprint_type = CsBlueprintModuleUtil.GetBlueprintType(blueprint_guid)
  local is_score_bp = blueprint_type == blueprint_module.blueprint_type.score
  UIUtil.set_active(self._trans_blueprint_evaluation, is_blueprint and is_score_bp)
  if is_blueprint and is_score_bp then
    local star_count = blueprint_data and blueprint_data.ScoreData.CurStarLevel or 0
    self._state_blueprint_star:SetState(star_count)
    if star_count <= 0 then
      UIUtil.set_text_by_id(self._txt_blueprint_grade, "Blueprint_Result_NoResult")
    elseif star_count == 1 then
      UIUtil.set_text_by_id(self._txt_blueprint_grade, "Blueprint_Result_OneStar")
    elseif star_count == 2 then
      UIUtil.set_text_by_id(self._txt_blueprint_grade, "Blueprint_Result_TwoStar")
    elseif star_count == 3 then
      UIUtil.set_text_by_id(self._txt_blueprint_grade, "Blueprint_Result_ThreeStar")
    end
  end
end

function M:_get_seed_bag_additional_effects(item)
  local cfg = ExcelDataUtil.get_value(typeof(BCropPlantCfg), item.ConFigID)
  if is_null(cfg) then
    return ""
  end
  return string.format(UIUtil.get_text_by_id("Bag_Crop_Seed_Func"), cfg.stageseedlingidlistLength, cfg.growthround)
end

function M:_get_growing_crop_additional_effects(item)
  local remaining_day = 0
  local cfgs = ExcelDataUtil.get_table(typeof(BCropPlantCfg)) or {}
  for _, cfg in pairs(cfgs) do
    for i = 0, cfg.stageseedlingidlistLength do
      if cfg:stageseedlingidlist(i) == item.ConFigID then
        remaining_day = cfg.stageseedlingidlistLength - i
        break
      end
    end
  end
  return string.format(UIUtil.get_text_by_id("Bag_Crop_Grow_Func"), remaining_day)
end

function M:_get_mature_crop_additional_effects(item)
  local cfgs = ExcelDataUtil.get_table(typeof(BCropPlantCfg)) or {}
  for _, cfg in pairs(cfgs) do
    for i = 0, cfg.fruitplantidlistLength do
      if cfg:fruitplantidlist(i) == item.ConFigID then
        return UIUtil.get_text_by_id("Bag_Crop_Mature_Func")
      end
    end
  end
  return ""
end

function M:_refresh_price_fluctuate(show_data)
  if is_null(self._obj_price_fluctuate) then
    return
  end
  local trend_value = show_data and show_data.trend_value or nil
  local is_show = trend_value ~= nil and trend_value ~= 100
  UIUtil.set_active(self._obj_price_fluctuate, is_show)
  if not is_show then
    return
  end
  local is_rise = 100 < trend_value
  self._state_group_fluctuate:SetState(is_rise and 0 or 1)
  local text_color_key = color_util.get_trend_color_key(color_util.TREND_STATE.Flat, true)
  local bg_color_key = color_util.get_direction_bg_color_key(is_rise)
  local fluctuate = (trend_value - 100) / 100
  local fluctuate_text = TextMapFormatUtil.FormatPercent(fluctuate, 0)
  if is_rise then
    fluctuate_text = "+" .. fluctuate_text
  end
  UIUtil.set_text(self._txt_amount_dynamic, fluctuate_text, text_color_key)
  UIUtil.set_image_color(self._img_arrowl, text_color_key)
  UIUtil.set_image_color(self._img_bg, bg_color_key)
end

function M:_refresh_crop_market_state(show_data)
  if is_null(self._trans_crop_state) or not item_module:is_fruits_crop(self._first_item.ConFigID) then
    UIUtil.set_active(self._trans_crop_state, false)
    return
  end
  if not CsGeLianMarketModuleUtil.IsSelfUnlock() then
    UIUtil.set_active(self._trans_crop_state, false)
    return
  end
  local selling_tags = list_to_table(CsGeLianMarketModuleUtil.GetSellingTagsByConfigIds({
    self._first_item.ConFigID
  })) or {}
  if #selling_tags <= 0 then
    UIUtil.set_active(self._trans_crop_state, false)
    return
  end
  local is_up, period_id, expire_time = season_up_util.get_up_info(self._first_item)
  UIUtil.set_active(self._trans_crop_state, true)
  if self._crop_state_item == nil then
    self._crop_state_item = self:add_panel(crop_state_item_cls, self._trans_crop_state)
  end
  self._crop_state_item:render({
    is_up = is_up,
    period_id = period_id,
    expire_time = expire_time
  })
end

return M
