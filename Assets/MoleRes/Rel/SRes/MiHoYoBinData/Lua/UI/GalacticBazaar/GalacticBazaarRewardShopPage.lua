local M = G.Class("GalacticBazaarRewardShopPage", G.UIWindow)
local base = G.UIWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/GalacticBazaarRewardShopPage"
  self.config.type = EUIType.Page
  self._item_id = 0
  self._page_id = 0
  self._packet_goods = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._goods_pool = {
    pool = {},
    active = {}
  }
  self._goods_cls = "UI/GalacticBazaar/GalacticBazaarDanceShopGroup"
  self._tab_pool = {
    pool = {},
    active = {}
  }
  self._tab_cls = "UI/GalacticBazaar/GalacticBazaarDanceShopTab"
  self._should_refresh_avatar = true
  self:_add_ui_listener()
  self._coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item, {
    coin_id = back_bag_module.coin_type.galactic_bazaar,
    auto_update = true,
    extra_events = {
      EventID.SceneActivity.OnBazzarShopDataUpdate
    }
  })
end

function M:on_enable()
  base.on_enable(self)
  self._packet_goods = nil
  self:_refresh_tab()
  BGSceneManagerIns:show(function()
    if self._cur_goods then
      self:_refresh_right(self._cur_goods)
    end
  end)
  self:_refresh_view()
end

function M:on_disable()
  base.on_disable(self)
  BGSceneManagerIns:destroy_react_avatar_model()
  BGSceneManagerIns:hide()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.SceneActivity.OnBazzarShopDataUpdate, function()
    self:_refresh_view()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    BGSceneManagerIns:destroy_react_avatar_model()
    self:close_self()
  end)
  self:bind_callback(self._btn_buy, pack(self, self._on_btn_buy_click))
end

function M:_on_btn_buy_click()
  if self._cur_goods then
    local money_type = item_module.money_type[self._cur_goods.moneytype]
    if not money_type then
      return
    end
    local remain_coin = CsPacketModuleUtil.GetCoinCountById(money_type)
    local price = 0
    local text_id = ""
    if money_type == VirtualItemType.VirtualItemBazzarCoin then
      price = CsSceneActivityModuleUtil.GetBazzarGoodsPrice(self._cur_goods.id)
      text_id = "BazzarStore_Tips1"
    else
      price = self._cur_goods.price
      text_id = "BazzarStore_Tips2"
    end
    if remain_coin < price then
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id(text_id))
    else
      local content = {
        data = self._cur_goods
      }
      UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarDanceShopConfirmDialog", content)
    end
  end
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_show_info, pack(self, M._on_btn_show_info_click))
  self.binder:BindViewCallback(self._3d_model_root, EventTriggerType.PointerDown, pack(self, M._on_pointer_down))
  self.binder:BindViewCallback(self._3d_model_root, EventTriggerType.PointerUp, pack(self, M._on_pointer_up))
  self.binder:BindViewCallback(self._3d_model_root, EventTriggerType.Drag, pack(self, M._on_drag))
end

function M:_refresh_tab()
  self._page_data = galactic_bazaar_module:get_dance_shop_page_data()
  galactic_bazaar_module:generate_and_refreshitems(self, self._tab_pool, self._page_data, self._trans_tab_item, self._trans_tab_parent, self._tab_cls, function(item, data)
    item:refresh_view(data.id, data.page_cfg_list[1], pack(self, self._on_tab_click))
  end)
  if self._tab_pool.active[1] then
    self._tab_pool.active[1]:set_toggle_ison(true)
    self._page_id = self._page_data[1].id
  end
end

function M:_on_tab_click(page_id)
  self._page_id = page_id
  self:_refresh_page_view()
  self._scroll_left:StopMovement()
  self._scroll_left:SetScrollProgress(0)
end

function M:_refresh_view()
  self._scroll_left.verticalNormalizedPosition = 1
  self:_refresh_left()
  self._should_refresh_avatar = true
end

function M:_refresh_left()
  self:_pack_goods()
  self:_refresh_page_view()
end

function M:_refresh_page_view()
  if self._packet_goods == nil then
    return
  end
  local group_list = self._page_data[self._page_id]
  if not group_list then
    return
  end
  UIUtil.set_text(self._txt_title, group_list.page_cfg_list[1].pagename)
  local first_toggle, first_good
  galactic_bazaar_module:generate_and_refreshitems(self, self._goods_pool, group_list.page_cfg_list, self._trans_item, self._trans_content, self._goods_cls, function(item, data)
    local goods_list = self._packet_goods[data.storegroupid] or {}
    item:refresh_view(data.tabname, goods_list, pack(self, self._on_goods_click))
    if not first_toggle then
      first_toggle = item:get_first_toggle()
      if first_toggle then
        first_good = goods_list[1]
      end
    end
  end)
  if first_toggle then
    first_toggle.isOn = true
    self:_on_goods_click(first_good)
  end
end

function M:_on_goods_click(cfg)
  self._cur_goods = cfg
  self:_refresh_right(cfg)
end

function M:_refresh_right(cfg)
  self._item_id = cfg.itemid
  self:_clear_select()
  local item_cfg = ExcelDataUtil.get_value(typeof(BItemCfg), self._item_id)
  if item_cfg then
    UIUtil.set_text(self._txt_goods_name, item_cfg.name)
  end
  local goods_num = back_bag_module:get_item_num(self._item_id)
  if item_module:is_appearance_style_unlock_card(self._item_id) then
    local unlock_cfg = ExcelDataUtil.get_value(typeof(BColorUnlockCfg), self._item_id)
    if not is_null(unlock_cfg) and appearance_module:is_style_unlocked(unlock_cfg.styleid) then
      goods_num = 1
    end
  end
  UIUtil.set_text(self._txt_goods_num, goods_num)
  UIUtil.set_active(self._3d_model_root, true)
  local can_buy = true
  if item_module:is_reaction_card(self._item_id) then
    BGSceneManagerIns:show_react_item(self._item_id, self._should_refresh_avatar, self._3d_model_root, true)
    UIUtil.set_active(self._img_item_icon, false)
    UIUtil.set_active(self._3d_model_image_root, false)
    UIUtil.set_active(self._trans_color_unlock_card, false)
    UIUtil.set_active(self._trans_unlock_style, false)
    self._should_refresh_avatar = false
    local reaction_card_cfg = ExcelDataUtil.get_value(typeof(BReactionCardCfg), self._item_id)
    if reaction_card_cfg ~= nil then
      local reaction_id = reaction_card_cfg.unlockreactionid
      if CsGameplayUtilitiesReactionUtil.CheckReactionUnlock(reaction_id) then
        can_buy = false
        UIUtil.set_text(self._txt_goods_num, 1)
      end
    end
  elseif self:_can_show_model(self._item_id) then
    if item_module:is_clothing(self._item_id) then
      BGSceneManagerIns:show_item(self._item_id, self._3d_model_root, nil, self.__cname)
    else
      BGSceneManagerIns:show_item(self._item_id, self._3d_model_root, nil, self.__cname)
    end
    UIUtil.set_active(self._img_item_icon, false)
    UIUtil.set_active(self._3d_model_image_root, false)
    UIUtil.set_active(self._trans_color_unlock_card, false)
    UIUtil.set_active(self._trans_unlock_style, false)
  elseif self:_show_icon(self._item_id) then
    UIUtil.set_active(self._img_item_icon, true)
    UIUtil.set_active(self._3d_model_image_root, false)
    UIUtil.set_active(self._trans_color_unlock_card, false)
    UIUtil.set_active(self._trans_unlock_style, false)
    item_module:set_item_big_icon(self._img_item_icon, self._item_id, item_cfg, self:get_load_proxy())
    BGSceneManagerIns:clear_model()
  elseif item_module:is_appearance_style_unlock_card(self._item_id) then
    UIUtil.set_active(self._trans_unlock_style, true)
    UIUtil.set_active(self._trans_color_unlock_card, false)
    UIUtil.set_active(self._img_item_icon, false)
    item_module:set_appearance_unlock_card(self._img_unlock_style_bg, self._item_id, self:get_load_proxy())
    item_module:set_item_big_icon(self._img_unlock_style, self._item_id, nil, self:get_load_proxy())
  elseif item_module:is_appearance_color_unlock_card(self._item_id) then
    UIUtil.set_active(self._trans_color_unlock_card, true)
    UIUtil.set_active(self._trans_unlock_style, false)
    UIUtil.set_active(self._img_item_icon, false)
    item_module:set_appearance_unlock_card(self._img_unlock_color_bg, self._item_id, self:get_load_proxy())
    item_module:set_appearance_unlock_color(self._img_unlock_color, self._item_id)
  else
    UIUtil.set_active(self._img_item_icon, false)
    UIUtil.set_active(self._3d_model_image_root, true)
    local cfg = item_module:get_cfg_by_id(self._item_id)
    item_module:set_item_big_icon(self._3d_model_image, 0, cfg, self:get_load_proxy())
    BGSceneManagerIns:clear_model()
  end
  local is_locked = galactic_bazaar_module:check_good_locked(cfg.id)
  self._state_group_lock:SetState(is_locked and 1 or 0)
  self._btn_buy.interactable = not is_locked
  if is_locked then
    local current, target = galactic_bazaar_module:get_good_lock_progress(cfg.id)
    UIUtil.set_text_by_id(self._txt_lock_tips, galactic_bazaar_module:get_good_lock_tips(cfg.id), target - current)
  end
  if galactic_bazaar_module:check_good_sold_out(cfg.id) or not can_buy then
    UIUtil.set_active(self._btn_buy, false)
  else
    UIUtil.set_active(self._btn_buy, true)
  end
end

function M:_can_show_model(item_id)
  return not item_module:item_is_recipe(item_id) and not item_module:is_lottery(item_id) and not item_module:is_appearance_color_unlock_card(item_id) and not item_module:is_streetgift(item_id)
end

function M:_show_icon(item_id)
  return item_module:is_lottery(item_id) or item_module:is_streetgift(item_id)
end

function M:_clear_select()
  BGSceneManagerIns:clear_model()
end

function M:_on_btn_show_info_click()
  item_module:open_item_info_dialog(self._item_id, 0)
end

function M:_on_pointer_down(evt)
  ModelPreviewManagerIns:on_pointer_down_on_model(evt)
end

function M:_on_drag(evt)
  ModelPreviewManagerIns:on_drag_model(evt)
end

function M:_on_pointer_up(evt)
  ModelPreviewManagerIns:on_pointer_up_on_model(evt)
end

function M:_pack_goods()
  self._packet_goods = {}
  local reward_list = galactic_bazaar_module:get_dance_shop_list()
  for _, goods_cfg in ipairs(reward_list) do
    if goods_cfg.groupid then
      if not self._packet_goods[goods_cfg.groupid] then
        self._packet_goods[goods_cfg.groupid] = {}
      end
      table.insert(self._packet_goods[goods_cfg.groupid], goods_cfg)
    end
  end
end

return M
