local M = G.Class("StarSeaExploreSettlementRightPanel", G.UIPanel)
local base = G.UIPanel
local npc_gift_state = {has_gift = 0, no_gift = 1}

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._item_cls = "UI/StarExplore/StarSeaExploreSettlementIslandItem"
  self._gift_item_cls = "UI/StarExplore/MaterialStarExploreSettlementItem"
  self._collector_pool = {
    pool = {},
    active = {}
  }
  self._npc_gift_items = {}
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_box, function()
    item_module:open_item_info_dialog(10517, self._progress.CurGetBox)
  end)
  self:bind_callback(self._btn_advance_box, function()
    item_module:open_item_info_dialog(10518, self._progress.CurGetAdvanceBox)
  end)
  self:bind_callback(self._btn_coin, function()
    item_module:open_item_info_dialog(back_bag_module.coin_type.star_sea_coin, self._progress.CurGetToken)
  end)
end

function M:_create_npc_gift_item()
  local item_transform = self._npcgain_list:AddItem(0)
  if is_null(item_transform) then
    return nil
  end
  return {
    transform = item_transform,
    npc_head_image = UIUtil.find_cmpt(item_transform, "img_npc_head_dynamic", typeof(ImageEx)),
    npc_name_text = UIUtil.find_cmpt(item_transform, "txt_npc_name", typeof(TextEx)),
    gift_item_list = UIUtil.find_cmpt(item_transform, "scroll_list/item_list", typeof(ListItemBinder)),
    gift_item_panels = {}
  }
end

function M:_refresh_npc_gift_item(npc_gift_item, gift_data)
  local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), gift_data.collector_id)
  if not_null(npc_cfg) then
    UIUtil.set_image(npc_gift_item.npc_head_image, npc_cfg.iconnamesmall, self:get_load_proxy())
    UIUtil.set_text(npc_gift_item.npc_name_text, npc_cfg.name)
  end
  local gift_item_datas = gift_data.data or {}
  local max_item_count = math.max(#npc_gift_item.gift_item_panels, #gift_item_datas)
  for item_index = 1, max_item_count do
    local gift_item_data = gift_item_datas[item_index]
    local gift_item_panel = npc_gift_item.gift_item_panels[item_index]
    if not gift_item_panel and gift_item_data then
      local gift_item_transform = npc_gift_item.gift_item_list:AddItem(0)
      if not_null(gift_item_transform) then
        gift_item_panel = self:add_panel(self._gift_item_cls, gift_item_transform)
        npc_gift_item.gift_item_panels[item_index] = gift_item_panel
      end
    end
    if gift_item_panel then
      gift_item_panel:set_active(gift_item_data ~= nil)
      if gift_item_data then
        gift_item_panel:set_data(gift_item_data, 2)
      end
    end
  end
end

function M:_refresh_npc_gift_list(gift_datas)
  gift_datas = gift_datas or {}
  self._gfit_state:SetState(0 < #gift_datas and npc_gift_state.has_gift or npc_gift_state.no_gift)
  local max_npc_count = math.max(#self._npc_gift_items, #gift_datas)
  for npc_index = 1, max_npc_count do
    local gift_data = gift_datas[npc_index]
    local npc_gift_item = self._npc_gift_items[npc_index]
    if not npc_gift_item and gift_data then
      npc_gift_item = self:_create_npc_gift_item()
      self._npc_gift_items[npc_index] = npc_gift_item
    end
    if npc_gift_item then
      UIUtil.set_active(npc_gift_item.transform, gift_data ~= nil)
      if gift_data then
        self:_refresh_npc_gift_item(npc_gift_item, gift_data)
      end
    end
  end
end

function M:refresh_view()
  self._progress = star_explore_module:get_left_item_data()
  local star_sea_coin_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), back_bag_module.coin_type.star_sea_coin)
  UIUtil.set_image(self._img_coin, star_sea_coin_cfg.icon, self:get_load_proxy())
  UIUtil.set_text(self._txt_coin, star_sea_coin_cfg.name)
  UIUtil.set_text_by_id(self._txt_coin_num, "StellarSea_Settlement_Luzhu_Progress", self._progress.CurGetToken, self._progress.VisitedLayerDriftStarProgress.Current, self._progress.VisitedLayerDriftStarProgress.Goal)
  UIUtil.set_active(self._trans_box, self._progress.CurGetBox > 0)
  local box_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), 10517)
  UIUtil.set_image(self._img_box, box_cfg.icon, self:get_load_proxy())
  UIUtil.set_text(self._txt_box, box_cfg.name)
  UIUtil.set_text(self._txt_box_num, "+" .. TextMapFormatUtil.FormatInteger(self._progress.CurGetBox))
  UIUtil.set_active(self._trans_advance_box, 0 < self._progress.CurGetAdvanceBox)
  local box_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), 10518)
  UIUtil.set_image(self._img_advance_box, box_cfg.icon, self:get_load_proxy())
  UIUtil.set_text(self._txt_advance_box, box_cfg.name)
  UIUtil.set_text(self._txt_advance_box_num, "+" .. TextMapFormatUtil.FormatInteger(self._progress.CurGetAdvanceBox))
  local index = 1
  local collector_datas, gift_datas = star_explore_module:get_right_item_datas()
  galactic_bazaar_module:generate_and_refreshitems(self.holder, self._collector_pool, collector_datas, self._trans_item, self._trans_content, self._item_cls, function(item, collector_data)
    item:set_data(collector_data, 2, index)
    index = index + 1
  end)
  self:_refresh_npc_gift_list(gift_datas)
end

function M:reset_collector_pool()
  for _, item in pairs(self._collector_pool.active) do
    UIUtil.set_active(item._trans, false)
  end
end

function M:is_play_box_anim()
  return self._progress.CurGetBox > 0
end

function M:is_play_advance_box_anim()
  return self._progress.CurGetAdvanceBox > 0
end

function M:show_settle_items()
  self:_show_settle_item(self._trans_coin, "anim_starseaexploresettlementpage_right_coin", true)
  self:_show_settle_item(self._trans_box, "anim_starseaexploresettlementpage_right_box", self:is_play_box_anim())
  self:_show_settle_item(self._trans_advance_box, "anim_starseaexploresettlementpage_right_box", self:is_play_advance_box_anim())
end

function M:_show_settle_item(trans, clip_name, has_content)
  if is_null(trans) then
    return
  end
  UIUtil.set_active(trans, has_content)
  if not has_content then
    return
  end
  local animation = trans:GetComponent(typeof(Animation))
  if not_null(animation) then
    animation:Play(clip_name)
  end
end

function M:play_settle_anim(anim_name, callback)
  self._anim_helper:Play(anim_name, function()
    if callback then
      callback()
    end
  end)
end

return M
