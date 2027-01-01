local M = G.Class("InsectFightBagPanel", "UI/LitePacketView/LiteCommonBagPanel")
local base = G.LiteCommonBagPanel

function M:init()
  base.init(self)
  self._fight_insect_index = nil
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self._state_group_tab:SetState(1)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:init_togs()
  self.all_togs = {}
  for _, tog_type in ipairs({
    back_bag_module.bag_main_type.biota
  }) do
    local tog_cls = {
      tog_type = tog_type,
      is_show = true,
      is_unlock = true
    }
    self.all_togs[tog_type] = tog_cls
  end
end

function M:set_insect_to_fight(index)
  if self._fight_insect_index ~= nil then
    local last_cls, last_cls_data = self:_get_item_cls_and_data_by_index(self._fight_insect_index)
    if not is_null(last_cls) and not is_null(last_cls_data) then
      last_cls_data.is_insect_battle = false
      last_cls:refresh()
    end
  end
  self._fight_insect_index = index
  if index == nil then
    return
  end
  local cls, cls_data = self:_get_item_cls_and_data_by_index(index)
  if is_null(cls_data) or is_null(cls_data.server_data) then
    return
  end
  cls_data.is_insect_battle = true
  cls:refresh()
end

function M:_set_tog_is_on(tog_cls)
  self:on_tog_click(tog_cls.tog_type, true)
end

function M:refresh_ui(tog_filter_type)
  self._tbl_item_id = {}
  self._refresh_item_cache = {}
  self._all_tab_infos = list_to_table(CsPacketModuleUtil.GetPacketTabInfos(self._bag_show_type))
  self:on_tog_click(1, self._all_tab_infos[1], true)
  self:set_dropdown_active(false)
end

function M:init_filter_info()
  if self.tbl_bag_show_filter_info[self.cur_tog_type] == nil then
    local filter_data = {}
    self.tbl_bag_show_filter_info[self.cur_tog_type] = {
      filter_datas = filter_data,
      select_index = -1,
      select_filter_data = filter_data[1]
    }
  end
  return true
end

function M:get_item_guids(select_index)
  return list_to_table(CsPacketModuleUtil.GetItemGuids(self._bag_show_type, 0, 0))
end

return M
