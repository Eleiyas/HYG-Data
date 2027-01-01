local M = G.Class("ChatActionDialog", G.UIWindow)
local base = G.UIWindow
local action_ite_class = "UI/ChatAction/ActionItem"
local group_title_class = "UI/ChatAction/ChatActionGroupTitleItem"
local special_action_ids = {
  [1] = 19
}
local GROUP_TITLE_FRIEND = "ChatAction_Group_Friend"
local GROUP_TITLE_COMMON = "ChatAction_Group_Common"
local FRIEND_LOCK_TIPS = "ChatAction_Friend_Lock_Tips"
local GROUP_INDEX_FRIEND = 0
local GROUP_INDEX_COMMON = 1

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/ChatAction/ChatActionPanel"
  self.config.type = EUIType.Dialog
  self._show_reaction = true
  self.config.enable_ui_state = true
  self.config.player_ctrl_cfg = {
    ctrl_cfg = {
      move = false,
      camera = false,
      ability = false
    }
  }
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._group_data_list = {}
  self._group_title_view_tbl = {}
  self._action_item_view_tbl = {}
  self._cfg_id_to_action_item_tbl = {}
  self._action_item_list = {}
  self._reaction_cfgs = ExcelDataUtil.get_table(typeof(BReactionCfg))
end

function M:on_enable()
  base.on_enable(self)
  self._is_activity = self:get_extra_data() and self:get_extra_data().is_activity or false
  self._player_data = self:get_extra_data() and self:get_extra_data().player_data or nil
  self._single_person_only = self:get_extra_data() and self:get_extra_data().single_person_only or false
  self._show_reaction = true
  self:_set_actions()
  UIUtil.set_active(self._trans_tab, not_null(self._player_data))
  if not_null(self._player_data) then
    self._tog_reaction:SetIsOnWithoutNotify(true)
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
end

function M:on_disable()
  base.on_disable(self)
  lua_event_module:send_event(lua_event_module.event_type.on_reaction_dialog_close_and_open, true)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.OpenChatAction, self._btn_close)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, function()
    self:close_self()
  end)
  self:bind_callback(self._btn_close2, function()
    self:close_self()
  end)
  self:bind_callback(self._tog_reaction, function(is_on)
    if is_on then
      self._show_reaction = true
      self:_set_actions()
    end
  end)
  self:bind_callback(self._tog_other, function(is_on)
    if is_on then
      self._show_reaction = false
      self:_set_actions()
    end
  end)
end

function M:_sort_reaction_cfgs()
  local sorted_cfgs = {}
  for _, cfg in pairs(self._reaction_cfgs) do
    if not self._single_person_only or cfg.participant == 1 then
      if self._player_data then
        if cfg.participant ~= 1 then
          if self._show_reaction then
            table.insert(sorted_cfgs, cfg)
          elseif cfg.dontshow == 3 then
            table.insert(sorted_cfgs, cfg)
          end
        end
      elseif self._is_activity then
        if cfg.ifactivitycanuse == 1 then
          table.insert(sorted_cfgs, cfg)
        end
      else
        table.insert(sorted_cfgs, cfg)
      end
    end
  end
  local should_prioritize_special = npc_module:is_npc_following()
  if should_prioritize_special then
    table.sort(sorted_cfgs, function(a, b)
      local a_is_special = table.contains(special_action_ids, a.id)
      local b_is_special = table.contains(special_action_ids, b.id)
      if a_is_special and not b_is_special then
        return true
      elseif not a_is_special and b_is_special then
        return false
      end
      return a.id < b.id
    end)
  end
  return sorted_cfgs
end

function M:_set_actions()
  if not_null(self._player_data) then
    UIUtil.set_active(self._trans_scroll_emoji_list, false)
    self:_set_grouped_actions()
    return
  end
  UIUtil.set_active(self._scroll_grouped_list, false)
  UIUtil.set_active(self._trans_scroll_emoji_list, true)
  self:_set_single_list_actions()
end

function M:_set_grouped_actions()
  self._cfg_id_to_action_item_tbl = {}
  if is_null(self._scroll_grouped_list) then
    return
  end
  local friend_items, common_items
  if self._show_reaction then
    friend_items, common_items = self:_build_friend_and_common_items()
  else
    common_items = self:_build_other_interaction_items()
    friend_items = {}
  end
  self._group_data_list = {}
  if 0 < #friend_items then
    table.insert(self._group_data_list, {
      title_text_id = GROUP_TITLE_FRIEND,
      is_friend_group = true,
      items = friend_items
    })
  end
  if 0 < #common_items then
    table.insert(self._group_data_list, {
      title_text_id = GROUP_TITLE_COMMON,
      is_friend_group = false,
      items = common_items
    })
  end
  local has_any_group = #self._group_data_list > 0
  UIUtil.set_active(self._trans_empty, not has_any_group)
  UIUtil.set_active(self._scroll_grouped_list, has_any_group)
  if not has_any_group then
    return
  end
  self:_refresh_grouped_scroller()
  self:_refresh_action_items()
end

function M:_set_single_list_actions()
  self._cfg_id_to_action_item_tbl = {}
  local index = 1
  UIUtil.set_active(self._trans_empty, false)
  local sorted_cfgs = self:_sort_reaction_cfgs()
  for _, cfg in ipairs(sorted_cfgs) do
    if CsGameplayUtilitiesReactionUtil.CheckReactionUnlock(cfg.id) or not self._show_reaction then
      local action = self:_get_action_item(index, cfg)
      action:set_active(true)
      self:_setup_action(action, cfg, false)
      index = index + 1
    end
  end
  for i = index, #self._action_item_list do
    self._action_item_list[i]:set_active(false)
  end
  self:_refresh_action_items()
end

function M:_get_action_item(index, cfg)
  local action = self._action_item_list[index] or self:_create_action_item()
  self._cfg_id_to_action_item_tbl[cfg.id] = action
  return action
end

function M:_create_action_item()
  local item = UIUtil.load_prefab_set_parent(self._trans_item, self._trans_content)
  local action = self:add_panel(action_ite_class, item)
  table.insert(self._action_item_list, action)
  return action
end

function M:_build_friend_and_common_items()
  local all_friend_card_ids = list_to_table(CsSocialModuleUtil.GetAllFriendshipReactionCardIds())
  local friend_data = social_module:get_friend_info_by_uid(self._player_data.PlayerUid)
  local moonlets = friend_data and friend_data:get_moonlets()
  local cur_level = moonlets and moonlets.Count or 0
  local friend_items = {}
  local friend_reaction_id_set = {}
  for _, card_id in ipairs(all_friend_card_ids) do
    local card_cfg = ExcelDataUtil.get_value(typeof(BReactionCardCfg), card_id)
    local cfg = card_cfg and ExcelDataUtil.get_value(typeof(BReactionCfg), card_cfg.unlockreactionid)
    if cfg then
      local is_unlocked = CsSocialModuleUtil.IsReactionCardUnlockedAtLevel(card_id, cur_level)
      table.insert(friend_items, {
        cfg = cfg,
        is_friend_locked = not is_unlocked
      })
      friend_reaction_id_set[cfg.id] = true
    end
  end
  local common_items = {}
  local sorted_cfgs = self:_sort_reaction_cfgs()
  for _, cfg in ipairs(sorted_cfgs) do
    if CsGameplayUtilitiesReactionUtil.CheckReactionUnlock(cfg.id) and not friend_reaction_id_set[cfg.id] then
      table.insert(common_items, {cfg = cfg, is_friend_locked = false})
    end
  end
  return friend_items, common_items
end

function M:_build_other_interaction_items()
  local items = {}
  local sorted_cfgs = self:_sort_reaction_cfgs()
  for _, cfg in ipairs(sorted_cfgs) do
    table.insert(items, {cfg = cfg, is_friend_locked = false})
  end
  return items
end

function M:_refresh_grouped_scroller()
  local node_count = #self._group_data_list
  self._scroll_grouped_list:SetNodeCount(node_count)
  for index, group_data in ipairs(self._group_data_list) do
    local node_index = index - 1
    local item_count = #group_data.items
    self._scroll_grouped_list:ExpandNode(node_index, 0)
    self._scroll_grouped_list:Init(node_index, 0, item_count, pack(self, M._on_group_item_bind), pack(self, M._on_group_node_init))
    self._scroll_grouped_list:ExpandNode(node_index, 0)
  end
  self._scroll_grouped_list:Refresh()
  self._scroll_grouped_list:RebindAllVisibleItems()
  self._scroll_grouped_list:MoveToNode(0)
end

function M:_on_group_node_init(node_trans, node_index)
  local group_data = self._group_data_list[node_index + 1]
  if group_data == nil then
    return
  end
  local instance_id = node_trans:GetInstanceID()
  local title_view = self._group_title_view_tbl[instance_id]
  if title_view == nil then
    title_view = self:add_panel(group_title_class, node_trans)
    self._group_title_view_tbl[instance_id] = title_view
  end
  title_view:refresh(group_data.title_text_id)
end

function M:_on_group_item_bind(item_trans, node_index, item_index)
  local group_data = self._group_data_list[node_index + 1]
  local item_data = group_data and group_data.items and group_data.items[item_index + 1] or nil
  if item_data == nil then
    return
  end
  local instance_id = item_trans:GetInstanceID()
  local action = self._action_item_view_tbl[instance_id]
  if action == nil then
    action = self:add_panel(action_ite_class, item_trans)
    self._action_item_view_tbl[instance_id] = action
  end
  local cfg = item_data.cfg
  action:set_active(true)
  self._cfg_id_to_action_item_tbl[cfg.id] = action
  self:_setup_action(action, cfg, item_data.is_friend_locked == true)
end

function M:_refresh_action_items()
  if GameplayUtilities_Avatar.UIDefaultValidatePlayerStates() then
    for id, item in pairs(self._cfg_id_to_action_item_tbl) do
      item:get_btn().interactable = true
      item._canvas_group.alpha = 1
    end
  end
  if GameplayUtilities_Avatar.UIReactionGetPlayerState() == 1 then
    for id, item in pairs(self._cfg_id_to_action_item_tbl) do
      if self._reaction_cfgs[id].canplaywhensit ~= 1 then
        item:get_btn().interactable = false
        item._canvas_group.alpha = 0.5
      end
    end
  end
end

function M:_setup_action(action, cfg, is_friend_locked)
  is_friend_locked = is_friend_locked == true
  action:set_data(cfg)
  action:set_friend_stage_locked(is_friend_locked, cfg.requiredtrackergoalid)
  local btn = action:get_btn()
  self:bind_callback(btn, function()
    if is_friend_locked then
      UIUtil.show_tips_by_text_id(FRIEND_LOCK_TIPS)
      return
    end
    if action:is_lock_by_tracker(cfg.requiredtrackergoalid) then
      local tips_param = action:get_unworn_clothes_tips(cfg.requiredtrackergoalid)
      UIUtil.show_tips_by_text_id("Action_Suit_Tips1", tips_param)
      return
    end
    action:set_red_point()
    if not self._show_reaction then
      CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.furnish_reaction, "Reaction", {
        id = cfg.id
      })
      if cfg.id == 10011 then
        self:_open_photo_face_to_face_share()
      else
        self:_open_interactive_gift_bag(cfg)
      end
      self:close_self()
      return
    end
    if ReactionClickThrottle:blocked() then
      return
    end
    ReactionClickThrottle:mark()
    CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.furnish_reaction, "Reaction", {
      id = cfg.id
    })
    local target_guid = 0
    if cfg.participant == 2 and self._player_data then
      target_guid = self._player_data.PlayerGuid
    end
    CsGameplayUtilitiesReactionUtil.EnterReactionState(player_module:get_player_guid(), cfg.id, target_guid)
    if cfg.id == 9 or cfg.id == 50 then
      self:close_self()
    end
  end)
end

function M:_open_interactive_gift_bag(cfg)
  local player_guid = 0
  if self._player_data and self._player_data.PlayerGuid then
    player_guid = self._player_data.PlayerGuid
  end
  if cfg and cfg.id then
    CsReactionModuleUtil.SetInteractiveGiftTagsByReactionId(cfg.id)
  end
  back_bag_module:open_packet_page({
    back_bag_module.bag_show_type.interactive_gift,
    back_bag_module.bag_main_type.none,
    player_guid
  })
end

function M:_open_photo_face_to_face_share()
  if photo_module:try_block_face_to_face_share_with_tip() then
    return
  end
  local uid = self._player_data and self._player_data.PlayerUid or 0
  if uid == 0 then
    return
  end
  photo_module:open_album_page({
    is_multiple_select_mode = true,
    multiple_mode_max_select_num = photo_module:get_share_photo_max_num(),
    multiple_mode_select_callback = function(selected_photos)
      if table.is_null(selected_photos) then
        return
      end
      local share_photos = {}
      for _, photo_data in pairs(selected_photos) do
        table.insert(share_photos, photo_data)
      end
      if #share_photos <= 0 then
        return
      end
      photo_module:share_photo_multiple(share_photos, uid)
    end
  })
end

return M
