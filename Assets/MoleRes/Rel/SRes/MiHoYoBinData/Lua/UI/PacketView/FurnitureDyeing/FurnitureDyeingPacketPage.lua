local M = G.Class("FurnitureDyeingPacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls
local dyeing_coin_id = 87000

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/FurnitureDyeing/FurnitureDyeingPacketPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self.bag_panel_cls_name = "UI/PacketView/FurnitureDyeing/FurnitureDyeingBagPanel"
  self.bag_show_type = back_bag_module.bag_show_type.furniture_dyeing
  self.is_show_coin = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:_init_sort_panel()
  self._coin_view = self:add_panel(coin_item_view_cls, self._obj_coin_item, {
    coin_id = dyeing_coin_id,
    auto_update = true,
    extra_events = {
      EventID.LuaChangePacket
    },
    on_coin_click = function(coin_id, _)
      item_module:open_item_info_dialog(coin_id, back_bag_module:get_coin_or_item_num(coin_id))
    end
  })
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh_sort_panel()
  self._close_for_dyeing = false
  CsGameplayUtilitiesCameraUtil.PushState("FurnitureDyeingSelectPage")
  self._is_close = false
  self.common_bag_panel:set_only_show_undyeing(self._tog_only_undyeing.isOn, false)
end

function M:on_disable()
  if not_null(self._sort_panel) then
    self._sort_panel:on_btn_close_sort_type_click()
  end
  base.on_disable(self)
  self:_clear_sort_data()
  CsGameplayUtilitiesCameraUtil.PopState("FurnitureDyeingSelectPage")
  if not self._close_for_dyeing then
    EventCenter.Broadcast(EventID.CloseMainUINotify)
  end
  self._close_for_dyeing = false
end

function M:on_destroy()
  base.on_destroy(self)
  furniture_dyeing_module:clear_infos()
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:sort_items(guids)
  if self._sort_type == nil or self._sort_func_tb[self._sort_type] == nil then
    return guids
  end
  local sorted_guids = self._sort_func_tb[self._sort_type]:Sort(guids, self._sort_ascending)
  return list_to_table(sorted_guids)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_start_dyeing, pack(self, M._on_btn_start_dyeing_click))
  self:bind_callback(self._tog_only_undyeing, pack(self, M._on_tog_only_undyeing))
end

function M:_on_tog_only_undyeing(is_on)
  self.common_bag_panel:set_only_show_undyeing(is_on, true)
end

function M:_on_btn_start_dyeing_click()
  if self.cur_select_item == nil or self.cur_select_item.server_data == nil then
    return
  end
  furniture_dyeing_module:open_furniture_dyeing_page(self:get_cur_select_item_guid(), self.cur_select_item.server_data.ConfigId)
  self._close_for_dyeing = true
  self:close_self()
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  self:close_self()
end

function M:_init_sort_panel()
  local sort_cfg = LocalDataUtil.get_value(typeof(CS.PacketSortCfg), self.bag_show_type)
  local sort_type_cfgs = list_to_table(sort_cfg:GetSortTypeCfgs())
  local default_sort_type_cfg = sort_cfg.defSortTypeCfg
  if #sort_type_cfgs == 0 then
    return
  end
  self._sort_data = {
    {
      sort_type = 1,
      name = default_sort_type_cfg.sortTitle.textId
    }
  }
  self._sort_func_tb = {
    [1] = default_sort_type_cfg.sortFuncClass
  }
  self._sort_panel = self:add_panel(item_module.sort_panel, self._trans_sort_panel)
  for id, sort_type in ipairs(sort_type_cfgs) do
    table.insert(self._sort_data, {
      sort_type = id + 1,
      name = sort_type.sortTitle.textId
    })
    self._sort_func_tb[id + 1] = sort_type.sortFuncClass
  end
  self._sort_ascending = true
end

function M:_refresh_sort_panel()
  if self._sort_panel == nil then
    return
  end
  self._sort_panel:refresh(self._sort_data, pack(self, M._on_sort_type_changed))
  self._sort_type = 1
end

function M:_clear_sort_data()
  local sort_cfg = LocalDataUtil.get_value(typeof(CS.PacketSortCfg), self.bag_show_type)
  sort_cfg:Clear()
end

function M:_on_sort_type_changed(sort_type, ascending)
  self._sort_type = sort_type
  self._sort_ascending = ascending
  self.common_bag_panel:on_sort_type_changed()
end

return M
