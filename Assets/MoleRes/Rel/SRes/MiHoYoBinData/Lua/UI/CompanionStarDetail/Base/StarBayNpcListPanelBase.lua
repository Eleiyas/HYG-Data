local M = G.Class("StarBayNpcListPanelBase", G.StarPanelBase)
local base = G.StarPanelBase
local default_npc_icon_cls = "UI/CompanionStarDetail/StarNpcIconItem"
local default_min_npc_icon_count = 6
local max_favor_level = 8
local first_max_favor_npc_key = TutorialUIKey.CompanionStar_FirstMaxFavorNpc

function M:init()
  base.init(self)
  self._npc_icon_cls = default_npc_icon_cls
  self._min_npc_icon_count = default_min_npc_icon_count
  self._npc_icons = {}
  self._first_max_favor_npc_index = nil
  self._first_max_favor_npc_rect = nil
  self._last_move_tutorial_id = nil
  self._last_move_node_index = nil
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.Tutorial.LuaShowTutorial, pack(self, M._on_tutorial_node_enter))
end

function M:show()
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_starmap, function()
    InputManagerIns:lock_input(input_lock_from.Common)
    companion_star_module:init_star_river(companion_star_module.galaxy_type.companion_star, nil, function(success)
      InputManagerIns:unlock_input(input_lock_from.Common)
      if success then
        CsNPCSphereLandManagerUtil.HideStar()
        companion_star_module:start_to_companion_star_camera()
        local content = {
          galaxy_type = companion_star_module.galaxy_type.companion_star,
          enter = true,
          galaxy_id = self:_get_cur_star_data().npcstarmapid
        }
        UIManagerInstance:open("UI/CompanionStarMap/StarMapPage", content)
      end
    end)
  end)
end

function M:_get_cur_star_data()
  return self.holder and self.holder.cur_star_data or nil
end

function M:_get_galaxy_unlock_data()
  return self.holder and self.holder.galaxy_unlock_data or {}
end

function M:_calc_cur_select_index(galaxy_unlock_data, cur_star_data)
  if is_null(cur_star_data) then
    return 0
  end
  local cur_select_index = 0
  for i, v in ipairs(galaxy_unlock_data) do
    if v.npcid == cur_star_data.npcid then
      cur_select_index = i
      break
    end
  end
  return cur_select_index
end

function M:_find_first_max_favor_npc_index(galaxy_unlock_data)
  for index, star_data in ipairs(galaxy_unlock_data) do
    if CsNpcGrowthModuleUtil.GetNpcFavourLv(star_data.npcid) == max_favor_level then
      return index
    end
  end
  return nil
end

function M:_refresh_first_max_favor_npc_key(index, item)
  if self._first_max_favor_npc_rect == item.rect_trans and index ~= self._first_max_favor_npc_index then
    self:_clear_first_max_favor_npc_key()
  end
  if index ~= self._first_max_favor_npc_index or is_null(item.rect_trans) then
    return
  end
  if self._first_max_favor_npc_rect == item.rect_trans then
    return
  end
  self:_clear_first_max_favor_npc_key()
  self._first_max_favor_npc_rect = item.rect_trans
  CsTutorialManagerUtil.RegisterTutorialUIElement(first_max_favor_npc_key, self._first_max_favor_npc_rect)
end

function M:_clear_first_max_favor_npc_key()
  if is_null(self._first_max_favor_npc_rect) then
    self._first_max_favor_npc_rect = nil
    return
  end
  CsTutorialManagerUtil.UnregisterTutorialUIElement(first_max_favor_npc_key, self._first_max_favor_npc_rect)
  self._first_max_favor_npc_rect = nil
end

function M:_prepare_first_max_favor_npc_key(galaxy_unlock_data)
  local target_index = self:_find_first_max_favor_npc_index(galaxy_unlock_data)
  if target_index ~= self._first_max_favor_npc_index then
    self:_clear_first_max_favor_npc_key()
  end
  self._first_max_favor_npc_index = target_index
end

function M:_on_tutorial_node_enter()
  self:_try_move_to_first_max_favor_npc()
end

function M:_try_move_to_first_max_favor_npc(force)
  if not self:is_in_show_state() or not self._first_max_favor_npc_index then
    return
  end
  if not CsTutorialManagerUtil.IsCurrentNodeUsingUIKey(first_max_favor_npc_key) then
    return
  end
  local tutorial_id = CsTutorialManagerUtil.currentTutorialId
  local node_index = CsTutorialManagerUtil.currentRunNodeIndex
  if not force and self._last_move_tutorial_id == tutorial_id and self._last_move_node_index == node_index then
    return
  end
  if not self:_move_to_first_max_favor_npc(self._first_max_favor_npc_index - 1) then
    return
  end
  self._last_move_tutorial_id = tutorial_id
  self._last_move_node_index = node_index
end

function M:_move_to_first_max_favor_npc(index)
  return false
end

function M:on_disable()
  self:_clear_first_max_favor_npc_key()
  self._last_move_tutorial_id = nil
  self._last_move_node_index = nil
  base.on_disable(self)
end

function M:_ensure_npc_icon(i)
  if i <= #self._npc_icons then
    return self._npc_icons[i]
  end
  local obj = i == 1 and self._trans_head_icon or UIUtil.load_prefab_set_parent(self._trans_head_icon, self._trans_content)
  local item = self:add_panel(self._npc_icon_cls, obj)
  table.insert(self._npc_icons, item)
  return item
end

function M:press_npc(star_data)
  if self.holder and self.holder.press_npc then
    self.holder:press_npc(star_data)
  end
end

function M:refresh_npc_item(item, star_data, is_select, index)
  if item and item.refresh then
    item:refresh(star_data, is_select)
    self:_refresh_first_max_favor_npc_key(index, item)
  end
end

function M:refresh_handicon_red_point()
  for _, icon in ipairs(self._npc_icons) do
    if icon and icon.is_active and icon.refresh_red_dot then
      icon:refresh_red_dot()
    end
  end
end

function M:refresh()
  local cur_star_data = self:_get_cur_star_data()
  local galaxy_unlock_data = self:_get_galaxy_unlock_data()
  self:_prepare_first_max_favor_npc_key(galaxy_unlock_data)
  local cur_select_index = self:_calc_cur_select_index(galaxy_unlock_data, cur_star_data)
  local count = #galaxy_unlock_data
  local max_count = math.max(self._min_npc_icon_count, count)
  for i = 1, max_count do
    local item = self:_ensure_npc_icon(i)
    if item then
      item:set_active(true)
      self:refresh_npc_item(item, galaxy_unlock_data[i], cur_select_index == i, i)
    end
  end
  if max_count < #self._npc_icons then
    for i = max_count + 1, #self._npc_icons do
      local item = self._npc_icons[i]
      if item then
        item:set_active(false)
      end
    end
  end
end

return M
