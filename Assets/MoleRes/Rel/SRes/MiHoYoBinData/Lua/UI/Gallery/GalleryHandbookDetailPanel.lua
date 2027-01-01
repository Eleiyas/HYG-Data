local M = G.Class("GalleryHandbookDetailPanel", G.UIPanel)
local base = G.UIPanel
local gallery_util = require("UI/Gallery/GalleryUtil")
local rarity_img_dic = {
  [0] = "UISprite/Load/GalleryHandbook/Icon_GalleryDetail_Rarity_N",
  [1] = "UISprite/Load/GalleryHandbook/Icon_GalleryDetail_Rarity_R",
  [2] = "UISprite/Load/GalleryHandbook/Icon_GalleryDetail_Rarity_SR",
  [3] = "UISprite/Load/GalleryHandbook/Icon_GalleryDetail_Rarity_SSR"
}

function M:on_create()
  base.on_create(self)
  self._habit_icons = {}
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data()
  local entity_handbook = extra_data.entity_handbook
  local donated = extra_data.donated
  local item_cfg = extra_data.item_cfg
  local item_cfg_id = item_cfg.id
  if is_null(entity_handbook) or is_null(item_cfg) then
    Logger.LogWarning("entity_handbook or item_cfg is nil.")
    return
  end
  local donation_cfg = ExcelDataUtil.get_value(typeof(BDonationCfg), item_cfg_id)
  if is_null(donation_cfg) then
    Logger.LogWarning("Invalid item_cfg_id for fetching donation config.")
    return
  end
  local donate_type_cfg = ExcelDataUtil.get_value(typeof(BDonateTypeCfg), donation_cfg.donatetypeid)
  if is_null(donate_type_cfg) then
    Logger.LogWarning("Invalid galleryid for fetching donate type config.")
    return
  end
  local gallery_cfg = ExcelDataUtil.get_value(typeof(BGalleryCfg), donate_type_cfg.galleryid)
  if is_null(gallery_cfg) then
    Logger.LogWarning("Invalid galleryid for fetching gallery config.")
    return
  end
  gallery_util.add_coin_panel(self, self._trans_root_coin)
  UIUtil.set_text(self._txt_collectionname, item_cfg.name)
  self:set_rarity(item_cfg.rank)
  self:set_star_level(entity_handbook.StarLevel)
  UIUtil.set_active(self._trans_kingtag, entity_handbook.IsFishBoss)
  BGSceneManagerIns:show_bg_img(gallery_cfg.bookletdetailbg, self:get_load_proxy())
  self._profile, self._profile_handle = EnvironmentSystemManager.GlobalEnviroSkyNew:LoadProfile("Environment/EnviroVolumeProfiles/TOD_GalleryHandbook.asset")
  BGSceneManagerIns:load_enviro_profile(self._profile)
  BGSceneManagerIns:open_directional_light()
  if donated then
    UIUtil.set_active(self._trans_bottom, true)
    UIUtil.set_active(self._trans_bottom_locked, false)
    UIUtil.set_text(self._txt_gallery, gallery_cfg.name)
    if string.is_valid(donation_cfg.title1) and string.is_valid(donation_cfg.tag1) then
      UIUtil.set_text(self._txt_famliy_title, donation_cfg.title1)
      UIUtil.set_text(self._txt_famliy, donation_cfg.tag1)
      UIUtil.set_active(self._trans_famliy, true)
    else
      UIUtil.set_active(self._trans_famliy, false)
    end
    if string.is_valid(donation_cfg.title2) and string.is_valid(donation_cfg.tag2) then
      UIUtil.set_text(self._txt_size_title, donation_cfg.title2)
      UIUtil.set_text(self._txt_size, donation_cfg.tag2)
      UIUtil.set_active(self._trans_size, true)
    else
      UIUtil.set_active(self._trans_size, false)
    end
    local living_area_id_num = tonumber(donation_cfg.livingareaid)
    if living_area_id_num then
      local living_area_cfg = ExcelDataUtil.get_value(typeof(BCreLivingAreaCfg), living_area_id_num)
      if not is_null(living_area_cfg) then
        UIUtil.set_active(self._trans_area, true)
        UIUtil.set_text(self._txt_area, living_area_cfg.areaname)
      else
        UIUtil.set_active(self._trans_area, false)
      end
    else
      UIUtil.set_active(self._trans_area, false)
    end
    local habits_ids_str = donation_cfg.habitsid
    local habits_ids = parse_habit_ids(habits_ids_str)
    local habits_names = ""
    for i = 1, #habits_ids do
      local habit_id = habits_ids[i]
      local habit_cfg = ExcelDataUtil.get_value(typeof(BCreHabitsCfg), habit_id)
      if not is_null(habit_cfg) then
        local icon = self._habit_icons[i]
        if not icon then
          icon = UIUtil.load_prefab_set_parent(self._trans_icon_habit, self._trans_habit, "IconHabit" .. tostring(i), false)
          self._habit_icons[i] = icon
        end
        local img_icon = UIUtil.find_image(icon, "")
        UIUtil.set_image(img_icon, habit_cfg.icon, self:get_load_proxy())
        habits_names = habits_names .. habit_cfg.habitsname .. "\n"
        UIUtil.set_active(icon, true)
        icon.transform:SetSiblingIndex(self._trans_habit.childCount - 2)
      else
        Logger.LogWarning("Invalid habit_id for fetching habits config.")
      end
    end
    for i = #habits_ids + 1, #self._habit_icons do
      UIUtil.set_active(self._habit_icons[i], false)
    end
    if string.is_valid(habits_names) then
      UIUtil.set_active(self._trans_habit, true)
      UIUtil.set_text(self._txt_habit, habits_names)
    else
      UIUtil.set_active(self._trans_habit, false)
    end
    local first_get_time = entity_handbook.Time
    if first_get_time then
      local formatted_time = TextMapFormatUtil.FormatDateYMD(TimeUtil.GetUtcDateTimeFromUnixTimeSeconds(first_get_time):ToLocalTime())
      UIUtil.set_text(self._txt_firstget, formatted_time)
    else
      Logger.LogWarning("Invalid or missing first get time for entity handbook.")
    end
    UIUtil.set_text(self._txt_introduce, donation_cfg.description)
  else
    UIUtil.set_active(self._trans_bottom, false)
    UIUtil.set_active(self._trans_bottom_locked, true)
  end
end

function M:on_disable()
  BGSceneManagerIns:unload_enviro_profile()
  self._profile = nil
  if self._profile_handle ~= nil then
    CsUIUtil.DismissResource(self._profile_handle)
    self._profile_handle = nil
  end
  base.on_disable(self)
end

function M:on_destroy()
  if self.is_active then
    BGSceneManagerIns:unload_enviro_profile()
    self._profile = nil
    if self._profile_handle ~= nil then
      CsUIUtil.DismissResource(self._profile_handle)
      self._profile_handle = nil
    end
  end
  base.on_destroy(self)
end

function M:_load_background(bg_path)
  UIUtil.remove_all_child(self._trans_bg)
  CsUIUtil.LoadPrefabAsync(bg_path, function(go, handle)
    go.transform:SetSiblingIndex(0)
  end, self._trans_bg)
end

function parse_habit_ids(habit_ids)
  local list = {}
  for num_str in habit_ids:gmatch("([^;]+)") do
    table.insert(list, math.floor(tonumber(num_str)))
  end
  return list
end

function M:get_btn_return()
  return self._btn_return
end

function M:set_rarity(rarity)
  local rarity_icon = rarity_img_dic[rarity]
  if rarity_icon then
    UIUtil.set_image(self._img_icon_rarity, rarity_icon, self:get_load_proxy())
  else
    Logger.LogWarning("Invalid rarity for setting rarity image.")
  end
end

function M:set_star_level(level)
  local icon = gallery_util.star_level_img_dic[level]
  if icon then
    UIUtil.set_image(self._img_icon_level, icon, self:get_load_proxy())
  else
    Logger.LogWarning("Invalid star level for setting star level image.")
  end
end

return M
