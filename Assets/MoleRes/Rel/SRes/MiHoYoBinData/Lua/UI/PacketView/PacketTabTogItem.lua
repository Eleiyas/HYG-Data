local M = G.Class("PacketTabTogItem", G.UIPanel)
local base = G.UIPanel
local kMaxSearchCountShow = 99
local kSearchCountOverflowText = "99+"

function M:init()
  base.init(self)
  self._index = 0
  self._info = nil
  self._is_on_callback = nil
  self._is_show = false
  self._is_hide_in_ui = false
  self._is_lock = false
  self._is_new_tag_shown = nil
  self._search_count = 0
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
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._tog_tab, pack(self, M._on_tog_tab_click))
  self:bind_callback(self._btn_lock, pack(self, M._on_btn_lock_click))
end

function M:_on_tog_tab_click(is_on)
  if is_on and self._is_on_callback ~= nil then
    self._is_on_callback(self._index, self._info)
  end
end

function M:_on_btn_lock_click()
  UIUtil.show_tips_by_text_id("Bag_Tips_Lock")
end

function M:refresh(index, info, is_on_callback)
  self._index = index
  self._info = info
  self._is_on_callback = is_on_callback
  self._is_show = info.IsShow
  self._is_hide_in_ui = info.isHideInUI
  if self._is_show and not self._is_hide_in_ui then
    self:set_active(true)
  else
    self:set_active(false)
  end
  self._is_lock = info.isLock
  if not_null(self._txt_bag_type) then
    if info.SetNpcId then
      local npc_name = info:GetName()
      UIUtil.set_text(self._txt_bag_type, string.format(UIUtil.get_text_by_id("NpcChangeClothes_NpcClothBag"), npc_name, npc_name))
    else
      UIUtil.set_text(self._txt_bag_type, info:GetName())
    end
  end
  UIUtil.set_image(self._img_select_icon, info:GetIconPath(), self:get_load_proxy())
  UIUtil.set_image(self._img_unselect_icon, info:GetIconPath(), self:get_load_proxy())
  self._search_count = 0
  self:_refresh_search_count_ui(0)
  self:_refresh_interactable(false)
  UIUtil.set_active(self._btn_lock, self._is_lock)
  if info and info.tutorialUIKey then
    if self._is_show then
      self:refresh_tutorial_key(info.tutorialUIKey)
    else
      self:refresh_tutorial_key(0)
    end
  end
end

function M:refresh_tutorial_key(dynamic_tutorial_ui_key)
  if dynamic_tutorial_ui_key and dynamic_tutorial_ui_key ~= 0 then
    self._tutorial_marker:ActiveDynamicTutorialKey(dynamic_tutorial_ui_key)
  else
    self._tutorial_marker:DeactiveDynamicTutorialKey()
  end
end

function M:set_is_on(is_on)
  if not is_on then
    local group = self._tog_tab.group
    local allow_switch_off = not_null(group) and group.allowSwitchOff
    if not_null(group) then
      group.allowSwitchOff = true
    end
    self._tog_tab.isOn = false
    if not_null(group) then
      group.allowSwitchOff = allow_switch_off
    end
    return true
  end
  if self:can_select() then
    if self._tog_tab.isOn then
      self:_on_tog_tab_click(true)
    else
      self._tog_tab.isOn = true
    end
    return true
  end
  return false
end

function M:can_select()
  return self._is_show and not self._is_hide_in_ui and not self._is_lock and self._tog_tab.interactable
end

function M:refresh_tracking_ui(bag_show_type, tracking_data)
  local is_tracking = self._is_show and not self._is_lock
  is_tracking = is_tracking and CsPacketModuleUtil.IsTrackingByBackPackType(bag_show_type, self._index - 1)
  UIUtil.set_active(self._obj_tracking_point, is_tracking)
  if is_tracking then
    self._ui_state_group_tracking_type:SetState(tracking_module:get_tracking_point_style(tracking_data.track_type, tracking_data.source_type, tracking_data.source_id))
  end
end

function M:refresh_new_tag_ui()
  if is_null(self._red_point) then
    return
  end
  local has_new = self._is_show and not self._is_lock and CsPacketModuleUtil.HasNewTagByPacketTabIndex(self._index - 1)
  if self._is_new_tag_shown == has_new then
    return
  end
  self._is_new_tag_shown = has_new
  self._red_point:ShowRedPoint(has_new and RedPointType.NewRp or RedPointType.None)
end

function M:refresh_search_count(is_searching)
  local count = 0
  if is_searching and self._is_show and not self._is_lock then
    count = CsPacketModuleUtil.GetSearchTabCount(self._index - 1)
  end
  self._search_count = count
  self:_refresh_search_count_ui(count)
  self:_refresh_interactable(is_searching)
end

function M:_refresh_search_count_ui(count)
  if is_null(self._txt_num) then
    return
  end
  if 0 < count then
    UIUtil.set_text(self._txt_num, count > kMaxSearchCountShow and kSearchCountOverflowText or tostring(count))
  end
  UIUtil.set_active(self._txt_num, 0 < count)
end

function M:_refresh_interactable(is_searching)
  self._tog_tab.interactable = not self._is_lock and (not is_searching or self._search_count > 0)
end

function M:show_transfer_effect()
end

return M
