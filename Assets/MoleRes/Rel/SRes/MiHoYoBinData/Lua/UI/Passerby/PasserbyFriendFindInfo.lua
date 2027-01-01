local M = G.Class("PasserbyFriendFindInfo", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Passerby/PasserbyFriendFindInfo"
  self.config.type = EUIType.Dialog
  self._passerby_cfg = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._friend_item_cls = "UI/Friend/StarSeacherFriendItem"
  self._friend_items = {}
  self._person_pool = {
    pool = {},
    active = {}
  }
  self._passerby_cfg = ExcelDataUtil.get_value(typeof(BPasserByConstantCfg), 1)
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_view(self:get_extra_data())
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._btn_add_as_friend, pack(self, M._on_btn_add_as_friend_click))
  self:bind_callback(self._btn_add_as_passerby_friend, pack(self, M._on_btn_add_as_passerby_friend_click))
end

function M:_on_btn_add_as_friend_click()
  if #social_module:get_friend_info_tbl() >= social_module.friend_num_upper_limmt then
    UIUtil.show_tips_by_text_id("Friend_Full_Text")
    return
  end
  if social_module:is_friend(self._friend_data.uid) then
    UIUtil.show_tips_by_text_id("SOCIAL_ALREADY_FRIEND")
    return
  end
  if back_bag_module:get_coin(self._passerby_cfg.directfrienditemid) < self._passerby_cfg.directfrienditemnum then
    UIUtil.show_tips_by_text_id("SOCIAL_DIRECT_ADD_FRIEND_ITEM_INSUFFICIENT")
    return
  end
  social_module:open_passerby_friends_yoo_hoo_info(true, self._friend_data, self._friend_data.uid)
  self:close_self()
end

function M:_on_btn_add_as_passerby_friend_click()
  if social_module:try_block_friend_request_with_tip() then
    return
  end
  if CsSocialModuleUtil.GetAllPasserbyFriendCount() >= social_module.passerby_friend_num_upper_limmt then
    UIUtil.show_tips_by_text_id("SOCIAL_PASSER_BY_MAX")
    return
  end
  if CsSocialModuleUtil.IsPasserbyFriend(self._friend_data.uid) then
    UIUtil.show_tips_by_text_id("SOCIAL_PASSER_BY_ALREADY_EXIST")
    return
  end
  CsSocialModuleUtil.AddPasserByReq(self._friend_data.uid)
  self:close_self()
end

function M:_refresh_view(friend_info_tbl)
  self._friend_info_tbl = friend_info_tbl
  self._friend_data = self._friend_info_tbl[1]
  galactic_bazaar_module:generate_and_refreshitems(self, self._person_pool, self._friend_info_tbl, self._trans_item, self._trans_content, self._friend_item_cls, function(item, data)
    item:set_data(data)
  end)
  self:_refresh_coin_panel()
  self:_refresh_btn_add_as_friend_ui()
end

function M:_refresh_btn_add_as_friend_ui()
  item_module:set_item_icon(self._img_add_as_friend_mat_icon, self._passerby_cfg.directfrienditemid, nil, nil, self:get_load_proxy())
  UIUtil.set_text(self._txt_add_as_friend_mat_num, self._passerby_cfg.directfrienditemnum)
  self._btn_add_as_friend.interactable = back_bag_module:get_coin(self._passerby_cfg.directfrienditemid) >= self._passerby_cfg.directfrienditemnum
end

function M:_on_friend_list(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local friend_item = self._friend_items[instance_id]
  local friend_data = self._friend_info_tbl[index]
  if not friend_item then
    friend_item = self:add_panel(self._friend_item_cls, trans)
    self._friend_items[instance_id] = friend_item
  end
  friend_item:set_data(friend_data)
end

function M:_refresh_coin_panel()
  if not self._rect_coin_parent then
    return
  end
  if self._coin_panel == nil then
    self._coin_panel = self:add_panel(back_bag_module.coin_panel_cls, self._rect_coin_parent)
  end
  local lst_coin_data = {
    coin_types = {
      self._passerby_cfg.directfrienditemid
    },
    is_auto_update = true,
    coin_anim_time = 0.5
  }
  self._coin_panel:set_coin_data(lst_coin_data)
end

return M
