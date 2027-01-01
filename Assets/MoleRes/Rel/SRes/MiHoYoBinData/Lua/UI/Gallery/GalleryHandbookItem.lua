local M = G.Class("GalleryHandbookItem", G.UIPanel)
local base = G.UIPanel
local gallery_util = require("UI/Gallery/GalleryUtil")

function M:on_create()
  base.on_create(self)
  self:set_active(true)
end

function M:get_app_icon(config_id)
  local donation_cfg = ExcelDataUtil.get_value(typeof(BDonationCfg), config_id)
  if donation_cfg == nil then
    Logger.LogError("Donation config not found for config_id: " .. tostring(config_id))
    return nil
  end
  local donate_type_id = donation_cfg.donatetypeid
  local donate_type_cfg = ExcelDataUtil.get_value(typeof(BDonateTypeCfg), donate_type_id)
  if donate_type_cfg == nil then
    Logger.LogError("Donate type config not found for donate_type_id: " .. tostring(donate_type_id))
    return nil
  end
  local app_type_cfg = ExcelDataUtil.get_value(typeof(BMusAppTypeCfg), donate_type_cfg.apptypeid)
  if app_type_cfg == nil then
    Logger.LogError("App type config not found for app_type_id: " .. tostring(donate_type_cfg.apptypeid))
    return nil
  end
  return app_type_cfg.icon
end

function M:set_data(entity_handbook, config_id)
  if entity_handbook == nil then
    self:set_lock_state(true)
    self:set_red_mark_state(gallery_util.RedDotState.None)
    local lock_icon = self:get_app_icon(config_id)
    self:set_locked_type_icon(lock_icon)
    self:bind_callback(self._btn, function()
    end)
  else
    self:set_lock_state(false)
    if entity_handbook.State == gallery_util.EntityHandBookState.HandbookStateNone then
      self:set_donated(false)
      if entity_handbook.IsRead then
        self:set_red_mark_state(gallery_util.RedDotState.None)
      else
        self:set_red_mark_state(gallery_util.RedDotState.New)
        CsGalleryModuleUtil.ReadHandbook(config_id)
      end
    else
      self:set_donated(true)
      if entity_handbook.IsRead then
        self:set_red_mark_state(gallery_util.RedDotState.None)
      else
        self:set_red_mark_state(gallery_util.RedDotState.Common)
      end
    end
    local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), config_id)
    local rank = item_cfg.rank
    self:set_rank(rank)
    self:set_star_level(entity_handbook.StarLevel)
    self:set_name(item_cfg.name)
    self:set_icon(item_cfg.tooltableicon)
    UIUtil.set_active(self._trans_king, entity_handbook.IsFishBoss)
  end
end

function M:set_name(name)
  UIUtil.set_text(self._txt_name, name)
end

function M:set_icon(icon)
  UIUtil.set_image(self._img_icon, icon, self:get_load_proxy())
end

function M:set_locked_type_icon(icon)
  UIUtil.set_image(self._img_locked_icon_type, icon, self:get_load_proxy())
end

function M:set_lock_state(is_lock)
  UIUtil.set_active(self._trans_locked_state, is_lock)
  UIUtil.set_active(self._trans_unlocked_state, not is_lock)
end

function M:set_donated(donated)
  UIUtil.set_active(self._trans_undonate_mark, not donated)
end

function M:set_red_mark_state(state)
  local red_point_type
  if state == gallery_util.RedDotState.New then
    red_point_type = RedPointType.NewRp
  elseif state == gallery_util.RedDotState.Common then
    red_point_type = RedPointType.WeakRP
  else
    red_point_type = RedPointType.None
  end
  self._red_point:ShowRedPoint(red_point_type)
end

function M:set_rank(rank)
  local icon = gallery_util.get_rank_img(rank)
  UIUtil.set_image(self._img_rarity, icon, self:get_load_proxy())
  if not_null(self._ui_state_group_quality) then
    self._ui_state_group_quality:SetState(rank)
  end
end

function M:set_star_level(level)
  local icon = gallery_util.star_level_img_dic[level]
  if icon then
    UIUtil.set_image(self._img_icon_level, icon, self:get_load_proxy())
  else
    Logger.LogWarning("Invalid star level for setting icon level image.")
  end
end

function M:get_btn()
  return self._btn
end

return M
