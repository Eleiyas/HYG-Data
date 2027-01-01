local M = G.Class("GiftStaffPacketPage", "UI/PacketView/PacketBaseWindow")
local base = G.PacketBaseWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/PlayerVisit/GiftStaffPacketPage"
  self.config.type = EUIType.Page
  self._is_close = false
  self.cur_item_select_type = back_bag_module.packet_item_select_type.num_multi_selected
  self.bag_show_type = back_bag_module.bag_show_type.gift_staff
  self.bag_panel_cls_name = "UI/PacketView/GiftStaffBagPanel"
  self._gift_data = {}
  self._max_num = 0
  self._cur_num = 0
  self._receive_num = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 142)
  if cfg ~= nil and cfg.value ~= 0 then
    self._max_num = cfg.value
  end
  self._gift_panel = self:add_panel("UI/PacketView/GiftStaff/GiftStaffPanel", self._trans_gift, self._max_num)
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self:_clear_gift_data()
  local index = 1
  local souvenir_list = CsMainLandStationModuleUtil.GetStationSouvenirList()
  if souvenir_list then
    for i = 0, souvenir_list.Count - 1 do
      local souvenir = souvenir_list[i]
      for j = 1, souvenir.ItemNum do
        self._gift_data[index].cfg_id = souvenir.ItemId
        self._gift_data[index].state = souvenir.IsTaken and 2 or 1
        self._gift_data[index].guid = souvenir.Guid
        self._gift_data[index].stack_guid = souvenir.Guid
        index = index + 1
      end
      self._cur_num = self._cur_num + souvenir.ItemNum
      if souvenir.IsTaken then
        self._receive_num = self._receive_num + souvenir.ItemNum
      end
    end
  end
  self._gift_panel:refresh_item(self._cur_num, self._gift_data)
end

function M:on_disable()
  base.on_disable(self)
  if self._extra_data and self._extra_data.release_func then
    self._extra_data.release_func()
    self._extra_data.release_func = nil
  end
  EntityUtil.hide_or_show_all_avatar(true, 0.1, true)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_bg, pack(self, M._on_btn_bg_click))
end

function M:_on_btn_close_click()
  self:close_self()
end

function M:close_self()
  if self._is_closing then
    return
  end
  self._is_close = true
  base.close_self(self)
end

function M:_on_btn_bg_click()
  if self.item_detail_panel then
    self.item_detail_panel:change_state(EUIState.Hide)
  end
end

function M:refresh_data()
  base.refresh_data(self)
end

function M:refresh_ui()
  base.refresh_ui(self)
end

function M:get_max_select_item_num(server_data, cur_num)
  local ret_num = cur_num or 0
  local max_count = self.common_bag_panel:get_gift_count(server_data)
  if ret_num >= max_count then
    return ret_num
  elseif self._cur_num >= self._max_num then
    UIUtil.show_tips_by_text_id("Gift_Interactive_Tips8")
    return ret_num
  end
  return ret_num + 1
end

function M:subtract_select_item_num(server_data, cur_num)
  local ret_num = 0
  cur_num = cur_num or 0
  if cur_num <= 0 then
    ret_num = 0
  else
    ret_num = cur_num - 1
  end
  return ret_num
end

function M:on_update_bag_item_selected_num(server_data)
  base.on_update_bag_item_selected_num(self, server_data)
  self:_refresh_select_item(server_data)
end

function M:_refresh_select_item(server_data)
  local all_select_item_data = self:get_all_select_item_data()
  local last_num = self._cur_num
  self._cur_num = self._receive_num
  for k, v in ipairs(all_select_item_data) do
    self._cur_num = self._cur_num + v.num
  end
  if self._cur_num == last_num then
    return
  end
  local selected_guid_map = back_bag_module:get_select_stack_info_by_stack_id(server_data.StackGuid)
  if last_num < self._cur_num then
    local selected_guid = 0
    for guid, count in pairs(selected_guid_map or {}) do
      if 0 < count then
        local gift_count = 0
        for _, gift_data in ipairs(self._gift_data) do
          if gift_data.guid == guid then
            gift_count = gift_count + 1
          end
        end
        if count > gift_count then
          selected_guid = guid
          break
        end
      end
    end
    if selected_guid == 0 then
      Logger.LogWarning("GiftStaffPacketPage selected_guid is zero")
    end
    for i = 1, self._max_num do
      if self._gift_data[i].cfg_id == 0 then
        self._gift_data[i].cfg_id = server_data.firstItem.cfg.id
        self._gift_data[i].state = 1
        self._gift_data[i].guid = selected_guid
        self._gift_data[i].stack_guid = server_data.StackGuid
        break
      end
    end
  elseif self._remove_gift_idx and self._gift_data[self._remove_gift_idx].state == 1 and self._gift_data[self._remove_gift_idx].stack_guid == self._remove_gift_guid then
    self._gift_data[self._remove_gift_idx].cfg_id = 0
    self._gift_data[self._remove_gift_idx].state = 0
    self._gift_data[self._remove_gift_idx].guid = 0
    self._gift_data[self._remove_gift_idx].stack_guid = 0
  else
    for i = self._max_num, 1, -1 do
      if self._gift_data[i].state == 1 and self._gift_data[i].cfg_id == server_data.firstItem.cfg.id then
        self._gift_data[i].cfg_id = 0
        self._gift_data[i].state = 0
        self._gift_data[i].guid = 0
        self._gift_data[i].stack_guid = 0
        break
      end
    end
  end
  self._gift_panel:refresh_item(self._cur_num, self._gift_data)
end

function M:remove_gift_from_table(idx)
  if self._gift_data[idx].stack_guid == 0 then
    return
  end
  self._remove_gift_idx = idx
  self._remove_gift_guid = self._gift_data[idx].stack_guid
  self.common_bag_panel:remove_gift(self._gift_data[idx].stack_guid)
end

function M:_clear_gift_data()
  self._cur_num = 0
  self._receive_num = 0
  self._gift_data = {}
  for i = 1, self._max_num do
    self._gift_data[i] = {
      idx = i,
      cfg_id = 0,
      state = 0,
      guid = 0,
      stack_guid = 0
    }
  end
end

return M
