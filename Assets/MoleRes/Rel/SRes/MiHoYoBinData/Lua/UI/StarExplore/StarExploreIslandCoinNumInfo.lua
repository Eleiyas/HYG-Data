local M = G.Class("StarExploreIslandCoinNumInfo", G.UIWindow)
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/StarExplore/StarExploreIslandCoinNumInfo"
  self.config.type = EUIType.Info
end

function M:on_create()
  base.on_create(self)
  self._total_coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item_starnum)
end

function M:on_enable()
  base.on_enable(self)
  self._island_id = self:get_extra_data()
  local island_data = CsStarExplorePrepareModuleUtil.GetCurIslandData()
  if not_null(island_data) then
    self._island_progress = island_data.TokenProgress
    self._token = self._island_progress.Current
    self._total_coin_view:set_data({
      coin_id = back_bag_module.coin_type.star_sea_coin,
      auto_update = false,
      get_num_func = function()
        local offset = 0
        if self._island_progress and self._token then
          offset = self._island_progress.Current - self._token
        end
        return back_bag_module:get_coin(back_bag_module.coin_type.star_sea_coin) + offset
      end
    })
    self:refresh_ui()
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnStellarSeaStarDataNotify, function(data)
    if data.TokenProgress then
      self._island_progress = data.TokenProgress
      self:refresh_ui()
    end
  end)
  self:add_evt_listener(EventID.LeaveStarIslandNotify, function()
    self:close_self()
  end)
end

function M:on_level_prepare()
  base.on_level_prepare(self)
  if not CsStarSeaUtil.IsCurrentSceneMaterialStar() then
    self:close_self()
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_callback(self._btn_leave, function()
    self:_show_confirm_dialog()
  end)
end

function M:refresh_ui()
  self._total_coin_view:refresh()
  self._coin_icon = ExcelDataUtil.get_value(typeof(BItemCfg), back_bag_module.coin_type.star_sea_coin).icon
  UIUtil.set_image(self._img_icon, self._coin_icon, self:get_load_proxy())
  if not_null(self._island_progress) then
    self._token = self._island_progress.Current
    UIUtil.set_text(self._txt_icon, TextMapFormatUtil.FormatInteger(self._island_progress.Current) .. "/" .. TextMapFormatUtil.FormatInteger(self._island_progress.Goal))
  end
  UIUtil.set_active(self._trans_star, self._island_progress.Goal > 0)
end

function M:_show_confirm_dialog()
  local data = {
    infoTxt = UIUtil.get_text_by_id("StellarSea_LeaveIsland"),
    yesTxt = UIUtil.get_text_by_id("StellarSea_LeaveStarSea_SoloYes"),
    noTxt = UIUtil.get_text_by_id("StellarSea_Cancel"),
    style = ConfirmPopupStyle.ItemNumberPopUpWithCancel,
    itemIconPath = self._coin_icon,
    itemCurrentNumber = self._island_progress.Current,
    itemMaxNumber = self._island_progress.Goal,
    yesAction = function()
      self:_leave_island()
    end
  }
  EventCenter.Broadcast(EventID.LuaOpenConfirmPopup, data)
end

function M:_leave_island()
  self:close_self()
  CsStarSeaUtil.LeaveIslandByInteraction()
end

return M
