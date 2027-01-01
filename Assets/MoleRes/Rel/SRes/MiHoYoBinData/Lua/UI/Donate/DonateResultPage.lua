local M = G.Class("DonateResultPage", G.UIWindow)
local base = G.UIWindow
local item_class_name = "UI/Donate/DonateResultItem"
local gallery_util = require("UI/Gallery/GalleryUtil")
local gallery_handbook_detail_panel_class_name = "UI/Gallery/GalleryHandbookDetailPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/DonateResult/DonateResultPage"
  self.config.type = EUIType.Page
  self._item_id_list = {}
  self._item_panel_dic = {}
end

function M:on_create()
  base.on_create(self)
  self._gallery_handbook_detail_panel = self:add_panel(gallery_handbook_detail_panel_class_name, self._trans_gallery_handbook_detail_panel)
  self:bind_callback(self._btn_bg, function()
    self:close_self()
  end)
end

function M:on_enable()
  base.on_enable(self)
  local extra_data = self:get_extra_data()
  self._item_id_list = list_to_table(extra_data.itemIdList)
  self._is_loading_3d = false
  self:_refresh_grid_scroller()
  gallery_util.add_coin_panel(self, self._trans_rect_coin_parent)
  local coupon_income = self:_calc_coupon_income()
  UIUtil.set_text(self._txt_coupon_num, TextMapFormatUtil.GetMultiplySign() .. TextMapFormatUtil.FormatInteger(coupon_income))
end

function M:_refresh_grid_scroller()
  self._scroller_items:Init(pack(self, M._refresh_item), #self._item_id_list)
  self._scroller_items:RefreshCurrent()
end

function M:_refresh_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local identity_item = self._item_panel_dic[instance_id]
  if is_null(identity_item) then
    identity_item = self:add_panel(item_class_name, trans)
    self._item_panel_dic[instance_id] = identity_item
  end
  local item_id = self._item_id_list[index]
  UIUtil.set_active(trans, true)
  identity_item:refresh_data(item_id)
  local btn = identity_item:get_btn()
  self:bind_callback(btn, function()
  end)
end

function M:close_self()
  if not self._is_loading_3d then
    if self._gallery_handbook_detail_panel.is_active then
      self:_close_detail_panel()
    end
    CsGalleryModuleUtil.SendReadReq()
    EventCenter.Broadcast(EventID.Performance.OnDonatePendingListEnd, 0)
    base.close_self(self)
  end
end

function M:_open_detail_panel(item_id)
  if not self._is_loading_3d then
    self._is_loading_3d = true
    BGSceneManagerIns:show(function()
      UIUtil.set_active(self._trans_content, false)
      self._gallery_handbook_detail_panel:set_extra_data({
        item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), item_id),
        donated = true,
        entity_handbook = CsGalleryModuleUtil.GetBiotaHandbookById(item_id)
      })
      local btn_return = self._gallery_handbook_detail_panel:get_btn_return()
      self:bind_callback(btn_return, function()
        self:_close_detail_panel()
      end)
      BGSceneManagerIns:show_item(item_id, self._gallery_handbook_detail_panel._trans_item_rect, function(go)
        BGSceneManagerIns:clear_model()
        CsCoroutineManagerUtil.InvokeNextFrame(function()
          BGSceneManagerIns:show_item(item_id, self._gallery_handbook_detail_panel._trans_item_rect, function(go)
            self._gallery_handbook_detail_panel:set_active(true)
            self._is_loading_3d = false
          end, self.__cname)
        end)
      end, self.__cname)
    end, true)
  end
end

function M:_close_detail_panel()
  if not self._is_loading_3d then
    BGSceneManagerIns:hide()
    self._gallery_handbook_detail_panel:set_active(false)
    UIUtil.set_active(self._trans_content, true)
  end
end

function M:handle_back(action)
  if not self._is_loading_3d then
    if self._gallery_handbook_detail_panel.is_active then
      self:_close_detail_panel()
    else
      self:close_self()
    end
  end
  action.handled = true
end

function M:_calc_coupon_income()
  local total_coupon_count = 0
  for _, item_id in ipairs(self._item_id_list) do
    local donation_cfg = ExcelDataUtil.get_value(typeof(BDonationCfg), item_id)
    if donation_cfg then
      total_coupon_count = total_coupon_count + donation_cfg.couponcount
    else
      Logger.LogWarning("Invalid item_id for fetching donation config: " .. tostring(item_id))
    end
  end
  return total_coupon_count
end

return M
