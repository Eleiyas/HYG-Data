local M = G.Class("AddFriendConfirmInfo", G.UIWindow)
local base = G.UIWindow
local red_color_str = "<color=#ea7354>%s</color>"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Passerby/AddFriendConfirmInfo"
  self.config.type = EUIType.Dialog
  self._uid = 0
  self._name = nil
  self._is_from_player_card = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_cancel, pack(self, M._on_btn_cancel_click))
  self:bind_callback(self._btn_add, pack(self, M._on_btn_add_click))
  self:bind_close_btn(self._btn_close)
end

function M:_on_btn_cancel_click()
  self:close_self()
end

function M:_on_btn_add_click()
  if self._to_friend_cfg == nil then
    return
  end
  if social_module:try_block_friend_request_with_tip() then
    return
  end
  if back_bag_module:get_item_num(self._to_friend_cfg.addfrienditemid) < self._to_friend_cfg.addfrienditemcount then
    UIUtil.show_tips_by_text_id("PASSER_FRIEND_INSUFFICIENT")
    return
  end
  self:close_self()
  if self._is_from_player_card then
    CsSocialModuleUtil.PasserByFillSignalReq(self._uid)
    CsSocialModuleUtil.SendFlowerToFriend(player_module:get_player_uid(), self._uid)
  else
    social_module:open_passerby_friends_yoo_hoo_info(true, {
      nick_name = self._name
    }, self._uid)
  end
end

function M:_refresh()
  local extra_data = self:get_extra_data()
  self._uid = extra_data.uid
  self._name = extra_data.name
  self._is_from_player_card = extra_data.is_from_player_card
  local friend_info = CsSocialModuleUtil.GetPasserByBriefInfoByUid(self._uid)
  local signal_strength = not_null(friend_info) and friend_info.SignalStrength or 0
  self._to_friend_cfg = social_module:get_to_friend_cfg(signal_strength)
  self:_refresh_coin_panel()
  if self._to_friend_cfg == nil then
    return
  end
  UIUtil.set_text_by_id(self._txt_title, "SOCIAL_DIRECT_ADD_FRIEND_COMFIRM", string.format(red_color_str, tostring(signal_strength)), social_module:get_passerby_cfg().friendsignalthreshold)
  local num = self._to_friend_cfg.addfrienditemcount
  if num > back_bag_module:get_item_num(self._to_friend_cfg.addfrienditemid) then
    UIUtil.set_text(self._txt_mat_num, string.format(red_color_str, tostring(num)))
  else
    UIUtil.set_text(self._txt_mat_num, tostring(num))
  end
  item_module:set_item_icon(self._img_mat_icon, self._to_friend_cfg.addfrienditemid, nil, nil, self:get_load_proxy())
end

function M:_refresh_coin_panel()
  if not self._rect_coin_parent then
    return
  end
  if self._to_friend_cfg == nil then
    return
  end
  if self._coin_panel == nil then
    self._coin_panel = self:add_panel(back_bag_module.coin_panel_cls, self._rect_coin_parent)
  end
  local lst_coin_data = {
    coin_types = {
      self._to_friend_cfg.addfrienditemid
    },
    is_auto_update = true,
    coin_anim_time = 0.5
  }
  self._coin_panel:set_coin_data(lst_coin_data)
end

return M
