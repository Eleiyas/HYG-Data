local M = G.Class("NpcMiniGameMainPage", G.UIWindow)
local base = G.UIWindow
local npc_root_name = {
  NpcSmall = "NpcRoot_S",
  NpcMedium = "NpcRoot_M",
  NpcBig = "NpcRoot_L"
}
local card_item_class = "UI/NpcMiniGame/NpcMiniGameCardItem"
local background_renderer_fields = {
  "_render_backdrop",
  "_render_plane"
}
local title_anim_trigger = {
  In = "in",
  Countdown = "countdown",
  None = "none",
  Normal = "normal"
}
local BASE_ASPECT = 1.7777777777777777

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/NpcMiniGame/NpcMiniGameMainPage"
  self.config.type = EUIType.Page
  self.config.scene_prefab_path = "Scene/Map/4_UI/SceneMap_UI_NpcMiniGame"
  self._cur_cam_state = "NpcMiniGameScene"
  self._pos_roots = {}
  self._card_count_group = {}
  self._card_items = {}
  self._card_item_map = {}
  self._card_item_index = {}
  self._cards = {}
  self._pending_updates = {}
  self._current_pos_root = nil
  self._count_down_total = 0
  self._count_down_left = 0
  self._is_count_down_warning = false
  self._pending_init_card_set = false
  self._enter_anim_done = false
  self._pending_release_panels = {}
end

function M:on_create()
  base.on_create(self)
  local scene_binder = UIUtil.get_mono_binder_field(self.ui_scene_obj)
  self._render_backdrop = scene_binder._render_backdrop
  self._render_plane = scene_binder._render_plane
  self._follow_target = UIUtil.find_trans(self.ui_scene_obj, "Art/FollowTarget")
  self._look_target = UIUtil.find_trans(self.ui_scene_obj, "Art/LookTarget")
  self._player_root = UIUtil.find_trans(self.ui_scene_obj, "Art/PlayerRoot")
  self:_init_pos_roots()
  self:_add_event_listeners()
end

function M:_add_event_listeners()
  self:add_evt_listener(EventID.OnNpcMiniGameInitCardDeck, function()
    self:_init_card_set()
  end)
  self:add_evt_listener(EventID.OnNpcMiniGameDeleteCardDeck, function()
    self:_clear_card_set()
  end)
  self:add_evt_listener(EventID.OnNpcMiniGameDeleteCards, function()
    self:_delete_card_list()
  end)
  self:add_evt_listener(EventID.OnNpcMiniGameUpdateTitle, function()
    self:_refresh_title()
  end)
  self:add_evt_listener(EventID.OnNpcMiniGameUpdateCards, function()
    self:_update_card_list()
  end)
  self:add_evt_listener(EventID.OnNpcMiniGameAddCards, function()
    self:_add_card_list()
  end)
  self:add_evt_listener(EventID.OnNpcMiniGameWaitForClickCard, function()
    self:set_wait_highlight(true)
  end)
  self:add_evt_listener(EventID.OnNpcMiniGameStartCountDown, function(duration)
    self:_start_count_down(duration)
  end)
end

function M:_init_pos_roots()
  table.clear(self._pos_roots)
  table.clear(self._card_count_group)
  if is_null(self._trans_anim) then
    return
  end
  local list = {}
  for i = 0, self._trans_anim.childCount - 1 do
    local child = self._trans_anim:GetChild(i)
    if not is_null(child) then
      local name = child.name
      if string.find(name, "^pos_root_") then
        table.insert(list, {
          trans = child,
          name = name,
          count = child.childCount
        })
      end
    end
  end
  table.sort(list, function(a, b)
    if a.count == b.count then
      return a.name < b.name
    end
    return a.count < b.count
  end)
  for i = 1, #list do
    self._pos_roots[i] = list[i].trans
    self._card_count_group[i] = list[i].count
  end
end

function M:on_open()
  base.on_open(self)
  self:_bind_background_texture()
end

function M:on_enable()
  self:_force_remove_leftover_card_items()
  base.on_enable(self)
  CsGameplayUtilitiesCameraUtil.PushStateAndSetTargetByTransform(self._cur_cam_state, self._follow_target, self._look_target)
  self:_load_temp_avatar()
  self:_schedule_aspect_pullback()
  self._count_down_total = 0
  self._count_down_left = 0
  self._is_count_down_warning = false
  self._pending_init_card_set = false
  self._enter_anim_done = false
  UIUtil.set_active(self._trans_countdown, false)
  UIUtil.set_text(self._txt_title, "")
  self:_play_title_anim(title_anim_trigger.None)
  EventCenter.Broadcast(EventID.OnNpcMiniGameMainPageReady, 1)
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
  self._enter_anim_done = true
  self:_flush_pending_init_card_set()
end

function M:play_exit_anim()
  self:_clear_aspect_pullback()
  CsGameplayUtilitiesCameraUtil.PopState(self._cur_cam_state)
  self:_destroy_temp_avatar()
  self:_clear_card_set()
  base.play_exit_anim(self)
  UIUtil.set_active(self.ui_scene_obj, false)
  CsUISceneManagerUtil.ExitUIScene()
end

function M:_exit_ui_scene()
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_close()
  self:_release_background_texture()
  base.on_close(self)
end

function M:_bind_background_texture()
  if CsNpcMiniGameManagerUtil.IsNull() then
    return
  end
  local texture = CsNpcMiniGameManagerUtil.GetCapturedBackgroundRenderTexture()
  if is_null(texture) then
    return
  end
  self._background_material_entries = {}
  for _, field_name in ipairs(background_renderer_fields) do
    local renderer = self[field_name]
    if is_null(renderer) then
      Logger.LogWarning("NpcMiniGame background renderer is missing: " .. field_name)
    else
      local material = renderer.material
      table.insert(self._background_material_entries, {
        material = material,
        add_texture = material:GetTexture("_AddTexture"),
        base_out_of_bounds_black = material:GetFloat("_BaseOutOfBoundsBlack")
      })
      material:SetTexture("_BaseTexture", texture)
      material:SetTexture("_AddTexture", nil)
      material:SetFloat("_UseRampAsBackground", 0)
      material:SetFloat("_BaseOutOfBoundsBlack", 1)
      material:DisableKeyword("_BG_USE_RAMP")
    end
  end
end

function M:_release_background_texture()
  if self._background_material_entries ~= nil then
    for _, entry in ipairs(self._background_material_entries) do
      if not_null(entry.material) then
        entry.material:SetTexture("_BaseTexture", nil)
        entry.material:SetTexture("_AddTexture", entry.add_texture)
        entry.material:SetFloat("_UseRampAsBackground", 1)
        entry.material:SetFloat("_BaseOutOfBoundsBlack", entry.base_out_of_bounds_black)
        entry.material:EnableKeyword("_BG_USE_RAMP")
      end
    end
    self._background_material_entries = nil
  end
  if not CsNpcMiniGameManagerUtil.IsNull() then
    CsNpcMiniGameManagerUtil.ReleaseCapturedBackgroundTexture()
  end
end

function M:_load_temp_avatar()
  CsNpcMiniGameManagerUtil.CreateTempPlayer(self._player_root)
  local avatar_cfg = ExcelDataUtil.get_value(typeof(BAvatarCfg), self._extra_data)
  if avatar_cfg == nil or not string.is_valid(avatar_cfg.avatarshapetype) then
    return
  end
  local root_name = npc_root_name[avatar_cfg.avatarshapetype]
  self._npc_root = UIUtil.find_trans(self.ui_scene_obj, "Art/" .. root_name)
  CsNpcMiniGameManagerUtil.CreateTempNpc(self._npc_root, self._extra_data)
end

function M:_destroy_temp_avatar()
  CsNpcMiniGameManagerUtil.DestroyTempPlayer()
  CsNpcMiniGameManagerUtil.DestroyTempNpc()
end

function M:_clear_aspect_pullback()
  if self._aspect_pullback_coroutine then
    CsCoroutineManagerUtil.StopCoroutine(self._aspect_pullback_coroutine)
    self._aspect_pullback_coroutine = nil
  end
end

function M:_reset_camera_targets()
  if is_null(self._follow_target) or is_null(self._look_target) then
    return
  end
  if self._follow_base_pos == nil then
    self._follow_base_pos = self._follow_target.localPosition
    self._look_base_pos = self._look_target.localPosition
    return
  end
  self._follow_target.localPosition = self._follow_base_pos
  self._look_target.localPosition = self._look_base_pos
end

function M:_schedule_aspect_pullback()
  self:_clear_aspect_pullback()
  self:_reset_camera_targets()
  self._last_screen_aspect = nil
  self._aspect_pullback_coroutine = CsCoroutineManagerUtil.InvokeAfterFrames(1, function()
    self._aspect_pullback_coroutine = nil
    if not self.is_active then
      return
    end
    self:_check_screen_aspect_changed()
  end)
end

function M:_get_screen_aspect()
  local height = CS.UnityEngine.Screen.height
  if height <= 0 then
    return nil
  end
  return CS.UnityEngine.Screen.width / height
end

function M:_check_screen_aspect_changed()
  if not self.is_active then
    return
  end
  local aspect = self:_get_screen_aspect()
  if aspect == nil then
    return
  end
  if self._last_screen_aspect ~= nil and math.abs(aspect - self._last_screen_aspect) < 0.001 then
    return
  end
  self._last_screen_aspect = aspect
  self:_reset_camera_targets()
  self:_apply_aspect_pullback()
end

function M:_apply_aspect_pullback()
  if is_null(self._follow_target) or is_null(self._look_target) then
    return
  end
  local aspect = self:_get_screen_aspect()
  if aspect == nil or aspect >= BASE_ASPECT then
    return
  end
  local axis = self._follow_target.position - self._look_target.position
  local distance = axis.magnitude
  if distance <= 0 then
    return
  end
  axis = axis / distance
  local pullback = distance * (BASE_ASPECT / aspect - 1)
  local offset = axis * pullback
  self._follow_target.position = self._follow_target.position + offset
  self._look_target.position = self._look_target.position + offset
end

function M:on_destroy()
  self:_clear_aspect_pullback()
  self:_release_pending_panels()
  self:_release_background_texture()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_start_count_down(duration)
  local total_time = tonumber(duration) or 0
  if total_time <= 0 then
    self._count_down_total = 0
    self._count_down_left = 0
    self._is_count_down_warning = false
    UIUtil.set_active(self._trans_countdown, false)
    self:_play_title_anim(title_anim_trigger.None)
    EventCenter.Broadcast(EventID.OnNpcMiniGameEndCountDown, nil)
    if not_null(self._img_fill) then
      self._img_fill.fillAmount = 0
    end
    return
  end
  self._count_down_total = total_time
  self._count_down_left = total_time
  self._is_count_down_warning = false
  UIUtil.set_active(self._trans_countdown, true)
  self:_play_title_anim(title_anim_trigger.Normal)
  if not_null(self._img_fill) then
    self._img_fill.fillAmount = 1
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  self:_check_screen_aspect_changed()
  if self._count_down_left ~= nil and self._count_down_left > 0 then
    self._count_down_left = self._count_down_left - deltaTime
    local remain_time = math.max(self._count_down_left, 0)
    local progress = 0
    if 0 < self._count_down_total then
      progress = remain_time / self._count_down_total
    end
    if not_null(self._img_fill) then
      self._img_fill.fillAmount = progress
    end
    if remain_time <= 0 then
      self._count_down_left = 0
      self._is_count_down_warning = false
      UIUtil.set_active(self._trans_countdown, false)
      self:_play_title_anim(title_anim_trigger.None)
      EventCenter.Broadcast(EventID.OnNpcMiniGameEndCountDown, nil)
    elseif not self._is_count_down_warning and remain_time <= self._count_down_total * 0.25 then
      self._is_count_down_warning = true
      self:_play_title_anim(title_anim_trigger.Countdown)
    end
  end
end

function M:_play_title_anim(trigger)
  if not_null(self._title_animator_helper) then
    self._title_animator_helper:SetTriggerWithCallback(trigger)
  end
end

function M:_set_title(title)
  UIUtil.set_active(self._trans_countdown, false)
  UIUtil.set_text(self._txt_title, title)
  self:_play_title_anim(title_anim_trigger.In)
end

function M:_refresh_title()
  local card_deck = CsNpcMiniGameManagerUtil.CurrentDeck
  if not_null(card_deck) then
    self:_set_title(card_deck.TitleText)
  end
end

function M:_init_card_set()
  if self._enter_anim_done then
    self:_do_init_card_set()
  else
    self._pending_init_card_set = true
  end
end

function M:_flush_pending_init_card_set()
  if not self._pending_init_card_set then
    return
  end
  self._pending_init_card_set = false
  self:_do_init_card_set()
end

function M:_do_init_card_set()
  self._layout_generation = (self._layout_generation or 0) + 1
  local card_deck = CsNpcMiniGameManagerUtil.CurrentDeck
  self:_set_title(card_deck.TitleText)
  local card_list = card_deck.Cards
  local cards = list_to_table(card_list)
  local pos_root = self:_get_pos_root_by_card_count(#cards)
  self:_set_current_pos_root(pos_root)
  if is_null(pos_root) then
    return
  end
  self._cards = cards
  table.clear(self._card_items)
  table.clear(self._card_item_map)
  table.clear(self._card_item_index)
  self._custom_layout:Init(function(item, index)
    local index = index + 1
    local instance_id = item:GetInstanceID()
    local cls = self._card_items[instance_id]
    if cls == nil then
      cls = self:add_panel(card_item_class, item)
      self._card_items[instance_id] = cls
    end
    self._card_item_index[index] = cls
    local card_data = self._cards[index]
    if is_null(card_data) or cls == nil then
      cls:set_active(false)
      return
    end
    cls:set_active(true)
    cls:refresh(card_data)
    self._card_item_map[card_data.DeckCardId] = cls
  end)
end

function M:_delete_card_list()
  local removed_ids = list_to_table(CsNpcMiniGameManagerUtil.LastRemovedDeckCardIds)
  if removed_ids ~= nil and 0 < #removed_ids then
    self:_remove_card_items_with_delete(removed_ids)
    CsCoroutineManagerUtil.Invoke(0.5, function()
      if not self.is_active then
        return
      end
      if not self._enter_anim_done then
        return
      end
      self:_reload_cards(false)
    end)
    return
  end
end

function M:_update_card_list()
  local updates = list_to_table(CsNpcMiniGameManagerUtil.LastCardUpdates)
  if updates == nil or #updates == 0 then
    return
  end
  if self._cards == nil or #self._cards == 0 then
    return
  end
  for i = 1, #updates do
    local info = updates[i]
    if info ~= nil then
      local cls = self._card_item_map[info.DeckCardId]
      local card_data = self:_get_card_by_deck_id(info.DeckCardId)
      if not is_null(info.NewCard) then
        self:_replace_card_by_deck_id(info.DeckCardId, info.NewCard)
        card_data = info.NewCard
      end
      if cls ~= nil and not is_null(card_data) then
        cls:set_active(true)
        cls:play_update(card_data, info.UpdateType)
      end
    end
  end
end

function M:_get_card_by_deck_id(deck_card_id)
  if self._cards == nil then
    return nil
  end
  for i = 1, #self._cards do
    local card = self._cards[i]
    if card ~= nil and card.DeckCardId == deck_card_id then
      return card
    end
  end
  return nil
end

function M:_replace_card_by_deck_id(deck_card_id, new_card)
  if self._cards == nil or is_null(new_card) then
    return
  end
  for i = 1, #self._cards do
    local card = self._cards[i]
    if card ~= nil and card.DeckCardId == deck_card_id then
      self._cards[i] = new_card
      return
    end
  end
end

function M:_add_card_list()
  local added_ids = list_to_table(CsNpcMiniGameManagerUtil.LastAddedDeckCardIds)
  if added_ids == nil or #added_ids == 0 then
    self:_reload_cards(false)
    return
  end
  local all_cards = list_to_table(CsNpcMiniGameManagerUtil.CurrentDeck.Cards) or {}
  local total_count = #all_cards
  local add_count = #added_ids
  local old_count = math.max(total_count - add_count, 0)
  local pos_root = self:_get_pos_root_by_card_count(total_count)
  local need_switch = pos_root ~= self._current_pos_root
  if need_switch then
    self:_set_current_pos_root(pos_root)
    if is_null(pos_root) then
      return
    end
    local old_cards = {}
    for i = 1, old_count do
      old_cards[i] = all_cards[i]
    end
    self._cards = old_cards
    self:_remove_card_items(false)
    table.clear(self._card_item_index)
    self._custom_layout:ReLoad(function(item, index)
      local index = index + 1
      local instance_id = item:GetInstanceID()
      local cls = self._card_items[instance_id]
      if cls == nil then
        cls = self:add_panel(card_item_class, item)
        self._card_items[instance_id] = cls
      end
      self._card_item_index[index] = cls
      local card_data = self._cards[index]
      if is_null(card_data) or cls == nil then
        cls:set_active(false)
        return
      end
      cls:set_active(true)
      cls:refresh(card_data)
      self._card_item_map[card_data.DeckCardId] = cls
    end)
  end
  for i = old_count + 1, total_count do
    local card_data = all_cards[i]
    local cls = self._card_item_index[i]
    if cls ~= nil and not is_null(card_data) then
      cls:add_on_enable()
      cls:set_active(true)
      cls:refresh(card_data)
      self._card_item_map[card_data.DeckCardId] = cls
    end
  end
  self._cards = all_cards
end

function M:_reload_cards(is_play_out)
  local card_list = CsNpcMiniGameManagerUtil.CurrentDeck.Cards
  local cards = list_to_table(card_list)
  local pos_root = self:_get_pos_root_by_card_count(#cards)
  self:_set_current_pos_root(pos_root)
  if is_null(pos_root) then
    return
  end
  self._cards = cards
  self:_remove_card_items(is_play_out)
  table.clear(self._card_item_index)
  self._custom_layout:ReLoad(function(item, index)
    local index = index + 1
    local instance_id = item:GetInstanceID()
    local cls = self._card_items[instance_id]
    if cls == nil then
      cls = self:add_panel(card_item_class, item)
      self._card_items[instance_id] = cls
    end
    self._card_item_index[index] = cls
    local card_data = self._cards[index]
    if is_null(card_data) or cls == nil then
      cls:set_active(false)
      return
    end
    cls:set_active(true)
    cls:refresh(card_data)
    self._card_item_map[card_data.DeckCardId] = cls
  end)
end

function M:_clear_card_set()
  self:_remove_card_items_with_out(function()
    self:_set_current_pos_root(nil)
    self._custom_layout:Clear()
  end)
  self._cards = {}
end

function M:_get_pos_root_by_card_count(card_count)
  for i, count in ipairs(self._card_count_group) do
    if card_count <= count then
      return self._pos_roots[i]
    end
  end
  return nil
end

function M:_set_current_pos_root(pos_root)
  self._current_pos_root = pos_root
  self._custom_layout:SetPositionRoot(pos_root)
end

function M:_hide_card_items()
  for _, cls in pairs(self._card_items) do
    cls:set_active(false)
  end
end

function M:_force_remove_leftover_card_items()
  self:_release_pending_panels()
  if self._card_items == nil or next(self._card_items) == nil then
    return
  end
  self._layout_generation = (self._layout_generation or 0) + 1
  local items = {}
  for _, cls in pairs(self._card_items) do
    table.insert(items, cls)
  end
  table.clear(self._card_items)
  table.clear(self._card_item_map)
  table.clear(self._card_item_index)
  for _, cls in ipairs(items) do
    self:remove_panel(cls)
  end
end

function M:_stash_pending_release(items)
  if items == nil then
    return
  end
  if is_null(self.game_obj) then
    return
  end
  if self._pending_release_panels == nil then
    self._pending_release_panels = {}
  end
  for _, cls in ipairs(items) do
    table.insert(self._pending_release_panels, cls)
  end
end

function M:_release_pending_panels()
  if self._pending_release_panels == nil then
    return
  end
  for _, cls in ipairs(self._pending_release_panels) do
    cls.is_active = false
    cls.game_obj = nil
    cls._has_binder = false
    self:remove_panel(cls)
  end
  table.clear(self._pending_release_panels)
end

function M:_remove_card_items_with_out(callback)
  local items = {}
  for _, cls in pairs(self._card_items) do
    table.insert(items, cls)
    if cls ~= nil and cls.play_out ~= nil then
      cls:play_out()
    end
  end
  table.clear(self._card_items)
  table.clear(self._card_item_map)
  table.clear(self._card_item_index)
  self._layout_generation = (self._layout_generation or 0) + 1
  local generation = self._layout_generation
  CsCoroutineManagerUtil.Invoke(0.4, function()
    if self._layout_generation ~= generation then
      self:_stash_pending_release(items)
      return
    end
    for _, cls in ipairs(items) do
      self:remove_panel(cls)
    end
    if callback then
      callback()
    end
  end)
end

function M:_remove_card_items_with_delete(removed_ids)
  local removed_items = {}
  for i = 1, #removed_ids do
    local deck_card_id = removed_ids[i]
    local cls = deck_card_id ~= nil and self._card_item_map[deck_card_id] or nil
    if cls ~= nil then
      cls:play_delete()
      table.insert(removed_items, cls)
      self._card_item_map[deck_card_id] = nil
      for instance_id, item_cls in pairs(self._card_items) do
        if item_cls == cls then
          self._card_items[instance_id] = nil
          break
        end
      end
    end
  end
  self._layout_generation = (self._layout_generation or 0) + 1
  local generation = self._layout_generation
  CsCoroutineManagerUtil.Invoke(0.4, function()
    if self._layout_generation ~= generation then
      self:_stash_pending_release(removed_items)
      return
    end
    for _, cls in ipairs(removed_items) do
      self:remove_panel(cls)
    end
  end)
end

function M:_remove_card_items(is_play_out)
  if is_play_out == nil or is_play_out then
    self:_remove_card_items_with_out()
    return
  end
  for _, cls in pairs(self._card_items) do
    self:remove_panel(cls)
  end
  table.clear(self._card_items)
  table.clear(self._card_item_map)
  table.clear(self._card_item_index)
end

function M:set_wait_highlight(is_wait)
  for _, cls in pairs(self._card_item_map) do
    if cls ~= nil then
      cls:set_wait_highlight(is_wait)
    end
  end
end

return M
