local M = G.Class("GiftStaffPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._gift_item_list = {}
  self._gift_list = {}
  self._cur_gift_num = 0
  self._gift_num = 0
  self._is_confirming = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  UIUtil.set_active(self._trans_item, false)
  self._gift_num = self:get_extra_data()
end

function M:on_enable()
  base.on_enable(self)
  self._is_confirming = false
end

function M:register_events()
  base.register_events(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_confirm, pack(self, M._on_btn_confirm_click))
end

function M:_on_btn_confirm_click()
  if self._is_confirming then
    return
  end
  local check_idx = {}
  local add_item_guids = {}
  local remove_souvenir_guids = {}
  local souvenir_list = CsMainLandStationModuleUtil.GetStationSouvenirList()
  for i = 0, souvenir_list.Count - 1 do
    local souvenir = souvenir_list[i]
    if not souvenir.IsTaken then
      local is_check = false
      for j, v in ipairs(self._gift_list) do
        if v.state == 1 and not check_idx[j] and v.cfg_id == souvenir.ItemId then
          check_idx[j] = true
          is_check = true
          break
        end
      end
      if not is_check then
        table.insert(remove_souvenir_guids, souvenir.Guid)
      end
    end
  end
  for i, v in ipairs(self._gift_list) do
    if v.state == 1 and not check_idx[i] and v.cfg_id ~= 0 and v.guid ~= 0 then
      table.insert(add_item_guids, v.guid)
    end
  end
  if #add_item_guids == 0 and #remove_souvenir_guids == 0 then
    UIUtil.show_tips_by_text_id("Gift_Interactive_Tips7", self._cur_gift_num, self._gift_num)
    self.holder:close_self()
    return
  end
  self._is_confirming = true
  local cur_num = self._cur_gift_num
  CsMainLandStationModuleUtil.UpdateStationSouvenir(add_item_guids, remove_souvenir_guids, function(is_success)
    self._is_confirming = false
    if not is_success then
      return
    end
    UIUtil.show_tips_by_text_id("Gift_Interactive_Tips7", cur_num, self._gift_num)
    self.holder:close_self()
  end)
end

function M:refresh_item(cur_gift_num, data)
  self._cur_gift_num = cur_gift_num
  self._gift_list = data
  for i = 1, self._gift_num do
    local item = self._gift_item_list[i]
    if not item then
      local go = UIUtil.load_prefab_set_parent(self._trans_item, self._trans_item_root)
      item = self:add_panel("UI/PacketView/GiftStaff/GiftStaffItem", go)
      self._gift_item_list[i] = item
    end
    item:refresh_view(data[i])
  end
end

return M
