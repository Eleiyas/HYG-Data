local M = G.Class("CreatureTankPacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PacketView/CreatureTankPacketPage"
  self.bag_show_type = back_bag_module.bag_show_type.creature_tank
  self.bag_panel_cls_name = "UI/PacketView/CreatureTankBagPanel"
  self.config.type = EUIType.Page
  self._is_close = false
  self._is_init = true
  self._mask_show_time = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  EntityUtil.hide_or_show_avatar(player_module:get_player_guid(), false, 0.3)
  if self._is_close or self._is_init then
    self._is_close = false
    self._is_init = false
    self._cur_tog_type = back_bag_module.bag_main_type.none
    base.on_enable(self)
  else
    self:ui_stack_pop_show()
  end
end

function M:on_disable()
  EntityUtil.hide_or_show_avatar(player_module:get_player_guid(), true, 0.3)
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaAddToCreatureTankOrganisms, function(new_guid)
    if 0 < new_guid then
      self:_on_btn_close_click()
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  CsGameplayUtilitiesCameraUtil.PopState("CreatureTankCloseUp")
  CsCreatureTankModuleUtil.RefreshCreatureTankDisplay(CsCreatureTankModuleUtil.GetCreatureTankGuid(), nil)
  CsCreatureTankModuleUtil.ClearCreatureTankGuid()
  self:close_self()
end

function M:refresh()
  base.refresh(self)
end

function M:refresh_data()
  base.refresh_data(self)
end

function M:refresh_ui()
  base.refresh_ui(self)
end

function M:refresh_selected_ui(select_item_data)
  if not is_null(select_item_data) and not is_null(select_item_data.server_data) then
    CsCreatureTankModuleUtil.RefreshCreatureTankDisplay(CsCreatureTankModuleUtil.GetCreatureTankGuid(), select_item_data.server_data.firstItem)
  end
  base.refresh_selected_ui(self, select_item_data)
end

return M
