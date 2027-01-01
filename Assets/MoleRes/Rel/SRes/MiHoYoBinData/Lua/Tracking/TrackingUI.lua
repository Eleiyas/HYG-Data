tracking_module = tracking_module or {}

function tracking_module:set_tracking_ui_title(track_data, img_icon, txt_title, load_proxy)
  local title_str = track_data.title_str or ""
  if track_data.source_type == tracking_module.data_source_type.codex then
    title_str = UIUtil.get_text_by_id("Codex_Mat_Tracking", title_str)
  end
  local is_show_feature_icon = false
  if track_data.source_type == tracking_module.data_source_type.recipe then
    is_show_feature_icon = true
    recipe_module:set_recipe_icon(img_icon, track_data.source_id, load_proxy, true)
  elseif track_data.source_type == tracking_module.data_source_type.mitaicobuild then
    is_show_feature_icon = false
  elseif track_data.source_type == tracking_module.data_source_type.companion_star then
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), track_data.source_id)
    if npc_cfg then
      UIUtil.set_image(img_icon, npc_cfg.iconnamesmall, load_proxy)
      is_show_feature_icon = true
    else
      is_show_feature_icon = false
    end
  elseif track_data.source_type == tracking_module.data_source_type.miyouzhu then
    local quest_cfg = npc_house_order_module:get_npc_design_quest_cfg(track_data.source_id)
    if quest_cfg then
      local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), quest_cfg.npcid)
      if npc_cfg then
        UIUtil.set_image(img_icon, npc_cfg.iconnamesmall, load_proxy)
        is_show_feature_icon = true
      else
        is_show_feature_icon = false
      end
    end
  elseif track_data.source_type == tracking_module.data_source_type.star_express_npc or track_data.source_type == tracking_module.data_source_type.star_express_cook then
    local order_data = star_express_module:get_managed_order_by_id(track_data.source_id)
    if order_data ~= nil then
      if star_express_module:get_order_type(order_data) == star_express_module.order_type.home then
        local npc_cfg = npc_module:get_npc_cfg(order_data.NpcId)
        if npc_cfg then
          UIUtil.set_image(img_icon, npc_cfg.iconnamesmall, load_proxy)
          is_show_feature_icon = true
        end
      else
        UIUtil.set_image(img_icon, star_express_module.stranger_head_icon_path, load_proxy)
        is_show_feature_icon = true
      end
    end
  elseif track_data.source_type == tracking_module.data_source_type.activity then
    local icon_name = CsActivityCenterModuleUtil.GetTrackingIcon(track_data.source_id)
    if string.is_valid(icon_name) then
      UIUtil.set_image(img_icon, icon_name, load_proxy)
      is_show_feature_icon = true
    end
  elseif track_data.source_type == tracking_module.data_source_type.theme_season_daily_task then
    local icon_name = theme_season_module:get_season_daily_mission_icon_path()
    if string.is_valid(icon_name) then
      UIUtil.set_image(img_icon, icon_name, load_proxy)
      is_show_feature_icon = true
    end
  elseif track_data.source_type == tracking_module.data_source_type.luca_heart and item_module:has_cfg_by_id(track_data.source_id) then
    local cfg = item_module:get_cfg_by_id(track_data.source_id)
    if cfg and string.is_valid(cfg.icon) then
      UIUtil.set_image(img_icon, cfg.icon, load_proxy)
      is_show_feature_icon = true
    end
  end
  UIUtil.set_text(txt_title, title_str)
  return is_show_feature_icon
end

function tracking_module:feature_jump_by_tracking_data(tracking_data)
  if is_null(tracking_data) then
    return
  end
  if tracking_data.source_type == tracking_module.data_source_type.recipe then
    recipe_module:beiwanglu_open_diy_recipe_info_page(tracking_data.source_id)
  elseif tracking_data.source_type == tracking_module.data_source_type.miyouzhu then
    npc_house_order_module:beiwanglu_open_miyouzhu_page({
      order_id = tracking_data.source_id
    })
  elseif tracking_data.source_type == tracking_module.data_source_type.mitaicobuild then
    UIManagerInstance:open("UI/MiTai/MiTaiCoBuildBoxPage", tracking_data.source_id)
  elseif tracking_data.source_type == tracking_module.data_source_type.companion_star then
    if CsGameplayUtilitiesPlayerUtil.IsLocalPlayerSceneOwner() then
      companion_star_module:open_detail_by_npc_id(tracking_data.source_id)
    end
  elseif tracking_data.source_type == tracking_module.data_source_type.lemi_achievement then
    le_mi_achievement_module:open_le_mi_achieve_page({
      achieve_id = tracking_data.source_id
    })
  elseif tracking_data.source_type == tracking_module.data_source_type.theme_season_daily_task then
    theme_season_module:open_daily_page()
  elseif tracking_data.source_type == tracking_module.data_source_type.star_express_npc or tracking_data.source_type == tracking_module.data_source_type.star_express_cook then
    star_express_module:open_main_page()
  elseif tracking_data.source_type == tracking_module.data_source_type.codex then
    UIManagerInstance:open("UI/Codex/DetailPage/ItemDetailPageV2", {
      item_id = tracking_data.source_id,
      enter_type = codex_module.codex_page_enter_type.tracking_jump
    })
  elseif tracking_data.source_type == tracking_module.data_source_type.habitat_restore then
    blueprint_habitat_module:open_habitat_info_page(tracking_data.source_id, false)
  elseif tracking_data.source_type == tracking_module.data_source_type.blueprint then
    UIManagerInstance:open("UI/BlueprintHabitat/BlueprintInfoPage", {
      blueprint_id = tracking_data.source_id
    })
  elseif tracking_data.source_type == tracking_module.data_source_type.custom_blueprint then
    new_blueprint_module:open_info_page_by_guid(tracking_data.source_id)
  elseif tracking_data.source_type == tracking_module.data_source_type.activity then
    activity_center_module:open_activity_from_tracking(tracking_data.source_id)
  end
end

return tracking_module
