local M = G.Class("StarBayNpcListPcPanel", "UI/CompanionStarDetail/Base/StarBayNpcListPanelBase")
local base = G.StarBayNpcListPanelBase
local npc_icon_cls = "UI/CompanionStarDetail/StarNpcIconItem"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CompanionStar/StarBay/StarBayNpcSelectPCPanel"
  self._npc_item_panels = {}
  self._is_init = true
  self._last_reload_count = nil
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:show()
  base.show(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:refresh_npc_item(item, star_data, is_select, index)
  base.refresh_npc_item(self, item, star_data, is_select, index)
  item:refresh_red_dot()
end

function M:_calc_min_fill_count()
  if is_null(self._trans_scroll_view) then
    return nil
  end
  local scroll_w = self._trans_scroll_view.rect and self._trans_scroll_view.rect.width or 0
  local item_w = self._trans_head_icon.rect and self._trans_head_icon.rect.width or 0
  if scroll_w <= 0 or item_w <= 0 then
    return nil
  end
  return math.max(1, math.ceil(scroll_w / item_w))
end

function M:refresh()
  local cur_star_data = self:_get_cur_star_data()
  local galaxy_unlock_data = self:_get_galaxy_unlock_data()
  local cur_select_index = self:_calc_cur_select_index(galaxy_unlock_data, cur_star_data)
  local min_count = self:_calc_min_fill_count() or self._min_npc_icon_count
  local max_count = math.max(min_count, #galaxy_unlock_data)
  self._cur_select_index = cur_select_index
  self._galaxy_unlock_data = galaxy_unlock_data
  self:_prepare_first_max_favor_npc_key(galaxy_unlock_data)
  if self._is_init then
    self._grid_scroller:Init(pack(self, M._refresh_list_item), max_count)
    self._is_init = false
  elseif self._last_reload_count == max_count then
    self._grid_scroller:RefreshCurrent()
  else
    self._grid_scroller:ReLoad(pack(self, M._refresh_list_item), max_count)
  end
  self._last_reload_count = max_count
  self:_try_move_to_first_max_favor_npc(true)
end

function M:_move_to_first_max_favor_npc(index)
  if self._is_init then
    return false
  end
  self._grid_scroller:MoveTo(index)
  return true
end

function M:_refresh_list_item(trans, index)
  local lua_index = index + 1
  local instance_id = trans:GetInstanceID()
  local item = self._npc_item_panels[instance_id]
  if not item then
    item = self:add_panel(npc_icon_cls, trans)
    self._npc_item_panels[instance_id] = item
  end
  item:set_active(true)
  local star_data = self._galaxy_unlock_data and self._galaxy_unlock_data[lua_index] or nil
  self:refresh_npc_item(item, star_data, self._cur_select_index == lua_index, lua_index)
end

function M:refresh_handicon_red_point()
  for _, item in pairs(self._npc_item_panels) do
    if item and item.refresh_red_dot then
      item:refresh_red_dot()
    end
  end
end

return M
