local M = G.Class("StarExploreStallerInfoPopuPanel", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  self:_add_btn_callback()
  self._galaxy_item_cls = "UI/StarExplore/StarExploreGallaxyPopuItem"
  self._galaxy_item_pool = {
    pool = {},
    active = {}
  }
end

function M:on_enable()
  base.on_enable(self)
  self._inited = false
  self._galaxy_datas = star_explore_module:get_all_galaxy_datas()
  self._id_to_tog = {}
  self._local_galaxy_id = CsStarExplorePrepareModuleUtil.GetLocalPlayerGalaxyId()
  self._self_galaxy_id = player_module:get_player_data().playerServerData.GalaxyType
  self:_refresh_view()
  if self._id_to_tog[self._local_galaxy_id] then
    if self._id_to_tog[self._local_galaxy_id].isOn then
      self:on_galaxy_click(self._galaxy_datas[self._local_galaxy_id])
    else
      self._id_to_tog[self._local_galaxy_id].isOn = true
    end
  end
end

function M:on_disable()
  base.on_disable(self)
  self:_kill_progress_tweens()
end

function M:_kill_progress_tweens()
  if not_null(self._slider_layer_progress) then
    self._slider_layer_progress:DOKill()
  end
  if not_null(self._slider_island_progress) then
    self._slider_island_progress:DOKill()
  end
  if not_null(self._slider_coin_progress) then
    self._slider_coin_progress:DOKill()
  end
end

function M:bind_input_action()
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.AnimationEventTrigger, function(eventName)
    if eventName == "starexplore_popup_progress" then
      CsCoroutineManagerUtil.Invoke(0.3, function()
        self:_animate_progress_sliders()
      end)
    end
  end)
end

function M:_animate_progress_sliders()
  if not self.is_active or is_null(self._cur_galaxy_cfg) then
    return
  end
  local target_layer = self._cur_galaxy_cfg.FarthestLayer / 2
  if self._cur_galaxy_cfg.FarthestLayer == 0 then
    self._layer_progress_state:SetState(2)
  else
    self._layer_progress_state:SetState(self._cur_galaxy_cfg.FarthestLayer < 2 and 0 or 1)
  end
  local target_island = self._cur_galaxy_cfg.GateProgress.Current / self._cur_galaxy_cfg.GateProgress.Goal
  if self._cur_galaxy_cfg.GateProgress.Current == 0 then
    self._island_progress_state:SetState(2)
  else
    self._island_progress_state:SetState(self._cur_galaxy_cfg.GateProgress.Current < self._cur_galaxy_cfg.GateProgress.Goal and 0 or 1)
  end
  local target_coin = self._cur_galaxy_cfg.TokenProgress.Current / self._cur_galaxy_cfg.TokenProgress.Goal
  if self._cur_galaxy_cfg.TokenProgress.Current == 0 then
    self._coin_progress_state:SetState(2)
  else
    self._coin_progress_state:SetState(self._cur_galaxy_cfg.TokenProgress.Current < self._cur_galaxy_cfg.TokenProgress.Goal and 0 or 1)
  end
  local anim_duration = 0.5
  self._slider_layer_progress:DOValue(target_layer, anim_duration):SetEase(CS.DG.Tweening.Ease.OutQuad)
  self._slider_island_progress:DOValue(target_island, anim_duration):SetEase(CS.DG.Tweening.Ease.OutQuad)
  self._slider_coin_progress:DOValue(target_coin, anim_duration):SetEase(CS.DG.Tweening.Ease.OutQuad)
end

function M:_add_btn_callback()
  self:bind_callback(self._btn_close, function()
    self:_close_popu_panel()
  end)
  self:bind_callback(self._btn_mask, function()
    self:_close_popu_panel()
  end)
end

function M:_close_popu_panel()
  self:set_active(false)
end

function M:_refresh_view()
  galactic_bazaar_module:generate_and_refreshitems(self.holder, self._galaxy_item_pool, self._galaxy_datas, self._trans_galaxy_item, self._trans_galaxy_content, self._galaxy_item_cls, function(item, cfg)
    item:set_data(cfg)
    local tog = item:get_toggle()
    self:bind_callback(tog, function(is_on)
      if is_on then
        self:on_galaxy_click(cfg)
        if self._inited then
          self:_animate_progress_sliders()
        end
        self._inited = true
      end
    end)
    self._id_to_tog[cfg.Id] = tog
  end)
end

function M:on_galaxy_click(cfg)
  self._cur_galaxy_cfg = cfg
  self._lock_state:SetState(cfg.IsUncovered and 0 or 1)
  if self._self_galaxy_id == cfg.Id then
    self._self_galaxy_state:SetState(0)
  else
    self._self_galaxy_state:SetState(1)
  end
  local galaxy_cfg = ExcelDataUtil.get_value(typeof(BStellarSeaGalaxyCfg), cfg.Id)
  if not_null(galaxy_cfg) then
    UIUtil.set_text_by_id(self._txt_title, "StellarSea_FourMajorAreasProgress", galaxy_cfg.galaxyname)
  end
  self:_set_layer_info(cfg)
  self:_set_island_info(cfg)
  self:_set_coin_info(cfg)
end

function M:_set_layer_info(cfg)
  UIUtil.set_text(self._txt_layer_num, "<color=#FAD661><size=40>" .. TextMapFormatUtil.FormatInteger(cfg.FarthestLayer) .. "</size></color>" .. "/" .. TextMapFormatUtil.FormatInteger(2))
  self._slider_layer_progress.value = 0
  self._layer_progress_state:SetState(2)
end

function M:_set_island_info(cfg)
  UIUtil.set_text(self._txt_island_num, "<color=#FAD661><size=40>" .. TextMapFormatUtil.FormatInteger(cfg.GateProgress.Current) .. "</size></color>" .. "/" .. TextMapFormatUtil.FormatInteger(cfg.GateProgress.Goal))
  self._slider_island_progress.value = 0
  self._island_progress_state:SetState(2)
end

function M:_set_coin_info(cfg)
  UIUtil.set_text(self._txt_coin_num, "<color=#FAD661><size=40>" .. TextMapFormatUtil.FormatInteger(cfg.TokenProgress.Current) .. "</size></color>" .. "/" .. TextMapFormatUtil.FormatInteger(cfg.TokenProgress.Goal))
  self._slider_coin_progress.value = 0
  self._coin_progress_state:SetState(2)
  UIUtil.set_image(self._img_coin, ExcelDataUtil.get_value(typeof(BItemCfg), back_bag_module.coin_type.star_sea_coin).icon, self:get_load_proxy())
end

return M
