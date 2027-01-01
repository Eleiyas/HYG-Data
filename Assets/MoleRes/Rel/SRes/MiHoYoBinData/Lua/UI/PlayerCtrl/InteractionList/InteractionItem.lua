local M = G.Class("InteractionItem", G.UIPanel)
local base = G.UIPanel
local interaction_state = {
  default = 0,
  default_lock = 1,
  selected = 2,
  select_lock = 3,
  locked = 4
}

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
  self:_hide_click_and_long_press_progress()
  if self._data then
    CsTutorialModuleUtil.SetInteractionUIDeactive(self._data.guid, self._data.action_type)
  end
  self._data = nil
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:update(delta_time)
  if is_null(self._img_progress) then
    return
  end
  local ratio = click_and_long_press_flow:get_progress_ratio(self._data)
  if ratio == nil then
    self:_hide_click_and_long_press_progress()
    return
  end
  UIUtil.set_active(self._img_progress, true)
  self._img_progress.fillAmount = ratio
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  if not is_null(self._btn) then
    self._btn.onPointerChange:AddListener(pack(self, M._on_pointer_change))
  end
  if not is_null(self._btn_player) then
    self._btn_player.onPointerChange:AddListener(pack(self, M._on_pointer_change))
  end
end

function M:refresh(data, more_than_one)
  click_and_long_press_flow:abort(self)
  self:_hide_click_and_long_press_progress()
  if self._data then
    CsTutorialModuleUtil.SetInteractionUIDeactive(self._data.guid, self._data.action_type)
  end
  self._data = data
  self.more_than_one = more_than_one
  CsTutorialModuleUtil.SetInteractionUIActive(data.guid, data.action_type)
  self:default()
  UIUtil.set_text(self._txt_interact_name, data.name)
  if InputManagerIns:is_touch() then
    UIUtil.set_active(self._short_cut_info_obj, false)
    if self._short_cut_info_mouse then
      UIUtil.set_active(self._short_cut_info_mouse, false)
    end
  end
  local dynamic_tutorial_ui_key = tutorial_module:check_tutorial_dynamic_key(GraphDynamicUIKeyType.Interaction, data.action_type)
  if dynamic_tutorial_ui_key and dynamic_tutorial_ui_key ~= 0 then
    self:set_tutorial_dynamic_key(dynamic_tutorial_ui_key)
  elseif self._tutorial_marker then
    self._tutorial_marker:DeactiveDynamicTutorialKey()
  end
  if not_null(self._state_style) and data.ui_style == player_controller_module.special_ui_style.player_card then
    self._state_style:SetState(1)
    self:_refresh_player_card_style(data)
  elseif not_null(self._state_style) and data.ui_style == player_controller_module.special_ui_style.luck_bag_exchange then
    self._state_style:SetState(1)
    self:_refresh_luck_bag_exchange_style(data)
  elseif not_null(self._state_style) and data.ui_style == player_controller_module.special_ui_style.luck_bag_exchange_tip then
    self._state_style:SetState(1)
    self:_refresh_luck_bag_exchange_tip_style(data)
  else
    if not_null(self._state_style) then
      self._state_style:SetState(0)
    end
    UIUtil.set_active(self._txt_item_name, data.ui_style ~= player_controller_module.special_ui_style.normal)
    UIUtil.set_active(self._obj_price_icon_content, data.ui_style ~= player_controller_module.special_ui_style.normal)
    UIUtil.set_active(self._txt_have_amount, false)
    UIUtil.set_active(self._img_lock_bg, false)
    if data.ui_style == player_controller_module.special_ui_style.gelian then
      self:_refresh_gelian_style(data)
    elseif data.ui_style == player_controller_module.special_ui_style.starsea_islet_ticket then
      self:_refresh_islet_ticket_style(data)
    elseif data.ui_style == player_controller_module.special_ui_style.gallery_exchange then
      self:_refresh_gallery_exchange_style(data)
    end
  end
  if not_null(self._obj_like) then
    UIUtil.set_active(self._obj_like, self._data.action_type == InteractShowType.LighthouseLike)
  end
  LayoutRebuilder.ForceRebuildLayoutImmediate(self.trans)
end

function M:_refresh_gelian_style(data)
  if data.guid and data.guid ~= 0 then
    local name = CsNpcShopUtil.GetProductNameByGuid(data.guid)
    if name then
      UIUtil.set_text(self._txt_item_name, name)
    else
      UIUtil.set_active(self._txt_item_name, false)
    end
    self.price = CsNpcShopUtil.GetProductPriceByGuid(data.guid)
    if self.price and self.price ~= 0 then
      local coin = back_bag_module:get_coin(back_bag_module.coin_type.gold)
      local price_str = TextMapFormatUtil.FormatInteger(self.price)
      if coin >= self.price then
        UIUtil.set_text(self._txt_price, price_str)
      else
        UIUtil.set_text(self._txt_price, string.format("<style=GeLianStore_Lack>%s</style>", price_str))
      end
      item_module:set_item_icon(self._price_icon, back_bag_module.coin_type.gold, nil, nil, self:get_load_proxy())
    else
      UIUtil.set_active(self._obj_price_icon_content, false)
    end
  else
    self:_set_special_ui_deactive()
    Logger.LogWarning("交互信息中缺失 guid, 无法正常显示" .. tostring(data.action_type))
  end
end

function M:_refresh_player_card_style(data)
  local player_data = EntityUtil.get_avatar_server_data_by_guid(data.guid)
  if is_null(player_data) then
    return
  end
  UIUtil.set_text(self._txt_player, player_data.Nickname)
  local avatar_info = player_data.AvatarInfo
  local avatar_id = avatar_info and avatar_info.AvatarId or 1
  local avatar_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), avatar_id)
  if not_null(avatar_cfg) then
    UIUtil.set_image(self._img_head, avatar_cfg.respath, self:get_load_proxy())
  end
end

function M:_refresh_islet_ticket_style(data)
  self.price = CsStarseaDatabaseUtil.RequiredTicketCountToEnterIslet
  local ticket_id = CsStarseaDatabaseUtil.RequiredTicketIdToEnterIslet
  UIUtil.set_active(self._txt_item_name, false)
  if self.price and self.price ~= 0 then
    local current_ticket_count = back_bag_module:get_item_num(ticket_id)
    local price_str = TextMapFormatUtil.FormatInteger(self.price)
    if current_ticket_count >= self.price then
      UIUtil.set_text(self._txt_price, price_str)
    else
      UIUtil.set_text(self._txt_price, string.format("<style=GeLianStore_Lack>%s</style>", price_str))
    end
    item_module:set_item_icon(self._price_icon, ticket_id, nil, nil, self:get_load_proxy())
  else
    UIUtil.set_active(self._obj_price_icon_content, false)
  end
end

local function _truncate_name(str, max_len)
  if not str then
    return ""
  end
  local len = utf8.len(str)
  if not len or max_len >= len then
    return str
  end
  local byte_end = utf8.offset(str, max_len + 1)
  if not byte_end then
    return str
  end
  return string.sub(str, 1, byte_end - 1) .. "..."
end

function M:_refresh_gallery_exchange_style(data)
  if data.is_gallery_souvenir_unavailable then
    UIUtil.set_active(self._txt_item_name, false)
    UIUtil.set_active(self._obj_price_icon_content, false)
    UIUtil.set_active(self._img_lock_bg, true)
    return
  end
  local item_id = CsInteractionUtil.GetSouvenirItemConfigIdByGuid(data.guid)
  local item_name = item_id ~= 0 and item_module:get_item_name_by_id(item_id) or nil
  local item_count
  if item_name then
    UIUtil.set_active(self._txt_item_name, true)
    local svnr_num = CsInteractionUtil.GetSouvenirNumByGuid(data.guid)
    item_count = svnr_num and 0 < svnr_num and svnr_num or 1
    if 1 < item_count then
      local multiplication_sign = TextMapFormatUtil.GetMultiplySign()
      item_name = item_name .. " " .. multiplication_sign .. TextMapFormatUtil.FormatInteger(item_count)
    end
    UIUtil.set_text(self._txt_item_name, item_name)
  else
    UIUtil.set_active(self._txt_item_name, false)
  end
  if item_id ~= 0 then
    UIUtil.set_active(self._txt_have_amount, true)
    local have_count = back_bag_module:get_item_num(item_id)
    UIUtil.set_text_by_id(self._txt_have_amount, "Battle_Pass_Good_Owen_Item", TextMapFormatUtil.FormatInteger(have_count))
  else
    UIUtil.set_active(self._txt_have_amount, false)
  end
  UIUtil.set_active(self._img_lock_bg, false)
  local token_id = data.gallery_token_id
  if not token_id or token_id == 0 then
    UIUtil.set_active(self._obj_price_icon_content, false)
    return
  end
  UIUtil.set_active(self._obj_price_icon_content, true)
  local price = CsInteractionUtil.GetSouvenirPriceByGuid(data.guid)
  if item_count ~= nil then
    price = price * item_count
  end
  local balance = back_bag_module:get_coin_or_item_num(token_id)
  local price_str = TextMapFormatUtil.FormatInteger(price)
  if price <= 0 or price <= balance then
    UIUtil.set_text(self._txt_price, price_str)
  else
    UIUtil.set_text(self._txt_price, string.format("<style=GeLianStore_Lack>%s</style>", price_str))
  end
  item_module:set_item_icon(self._price_icon, token_id, nil, nil, self:get_load_proxy())
end

function M:_set_interact_player_head(guid)
  local player_data = EntityUtil.get_avatar_server_data_by_guid(guid)
  if is_null(player_data) then
    return
  end
  local avatar_info = player_data.AvatarInfo
  UIUtil.set_player_avatar(self._img_head, avatar_info and avatar_info.AvatarId or 0, self:get_load_proxy())
end

function M:_refresh_luck_bag_exchange_style(data)
  self:_set_interact_player_head(data.guid)
  local item_id = CsToolUtil.GetCurrentToolConfigId(data.guid)
  local icon = item_id ~= 0 and item_module:get_item_big_icon(item_id) or nil
  if not string.is_valid(icon) then
    UIUtil.set_text_by_id(self._txt_player, "SpringFestival_WrongPlayerExchange")
    Logger.LogWarning("交换绣球按钮未取到绣球图标, guid = " .. tostring(data.guid) .. ", item_id = " .. tostring(item_id))
    return
  end
  local content = UIUtil.get_text_by_id("SpringFestival_PlayerExchange", icon, item_module:get_item_name_by_id(item_id))
  local expect_data = data
  UIUtil.set_text_with_dynamic_sprite(self._txt_player, content, function(is_success)
    if is_null(self.game_obj) or self._data ~= expect_data then
      return
    end
    if not is_success then
      Logger.LogWarning("交换绣球按钮的绣球图标加载失败, item_id = " .. tostring(item_id))
    end
  end)
end

function M:_refresh_luck_bag_exchange_tip_style(data)
  self:_set_interact_player_head(data.guid)
  UIUtil.set_text_by_id(self._txt_player, "SpringFestival_WrongPlayerExchange")
end

function M:_set_special_ui_deactive()
  UIUtil.set_active(self._txt_item_name, false)
  UIUtil.set_active(self._obj_price_icon_content, false)
  UIUtil.set_active(self._txt_have_amount, false)
  UIUtil.set_active(self._img_lock_bg, false)
end

function M:select()
  if not InputManagerIns:is_touch() then
    if self:is_locked() then
      self._ui_state:SetState(interaction_state.select_lock)
    else
      self._ui_state:SetState(interaction_state.selected)
    end
    UIUtil.set_active(self._short_cut_info_obj, true)
    if self._short_cut_info_mouse then
      UIUtil.set_active(self._short_cut_info_mouse, self.more_than_one and true)
    end
  elseif self:is_locked() then
    self:locked()
  end
  return self._data
end

function M:default()
  if self:is_locked() then
    self._ui_state:SetState(interaction_state.default_lock)
  else
    self._ui_state:SetState(interaction_state.default)
  end
  UIUtil.set_active(self._short_cut_info_obj, false)
  if self._short_cut_info_mouse then
    UIUtil.set_active(self._short_cut_info_mouse, false)
  end
end

function M:locked()
  self._ui_state:SetState(interaction_state.locked)
  UIUtil.set_active(self._short_cut_info_obj, false)
  if self._short_cut_info_mouse then
    UIUtil.set_active(self._short_cut_info_mouse, false)
  end
end

function M:is_locked()
  return self._data and self._data.is_locked
end

function M:is_pass_through()
  return self._data and self._data.lock_pass_through
end

function M:_hide_click_and_long_press_progress()
  if not is_null(self._img_progress) then
    self._img_progress.fillAmount = 0
    UIUtil.set_active(self._img_progress, false)
  end
end

function M:press()
  if self._data then
    if self:is_locked() and self:is_pass_through() == false then
      local tip_id = player_controller_module:get_lock_tip_text_id(self._data.lock_tip_type)
      UIUtil.show_tips_by_text_id(tip_id)
    elseif self._data.ui_style == player_controller_module.special_ui_style.luck_bag_exchange_tip then
      UIUtil.show_tips_by_text_id("SpringFestival_PlayerCantExchange")
    else
      CsUIUtil.OnOptionItemClick(self._data.arg_type, self._data.numArg)
    end
  end
end

function M:is_pointer_pressed()
  if not is_null(self._btn) and self._btn.IsPointerPressed then
    return true
  end
  if not is_null(self._btn_player) and self._btn_player.IsPointerPressed then
    return true
  end
  return false
end

function M:_on_pointer_change(is_down)
  if not is_down or not self._data then
    return
  end
  if not self._data.is_click_and_long_press then
    self:press_with_audio()
    return
  end
  click_and_long_press_flow:begin(self._data, self, "pointer")
end

function M:press_with_audio()
  self:press()
  if not is_null(self._uiAudio) then
    self._uiAudio:TriggerUIAudio(CS.miHoYo.HYG.Audio.UIAudioType.Click)
  end
end

function M:set_tutorial_dynamic_key(dynamic_key)
  if self._tutorial_marker then
    self._tutorial_marker:ActiveDynamicTutorialKey(dynamic_key)
  end
end

function M:get_data()
  return self._data
end

return M
