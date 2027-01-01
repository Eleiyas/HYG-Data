local M = G.Class("MemoPage", G.UIWindow)
local base = G.UIWindow
local category_btn_class_name = "UI/Memo/MemoCategoryBtnItem"
local node_style = {
  grouping = 0,
  bottom = 1,
  top = 2
}
local move_to_item_offset = 55

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Memo/MemoPage"
  self.config.type = EUIType.Page
  self._cur_show_tab = memo_module.tab_type.none
  self._last_show_tab = memo_module.tab_type.none
  self._tbl_tab_pos = nil
  self._tbl_category_scroll_pos = nil
  self._category_scroll_tab = memo_module.tab_type.none
  self._curve_scroll_content = nil
  self._scroller_groups = nil
  self._init_node_count = 0
  self._middle_node_start = 0
  self._tbl_group_cls = nil
  self._tbl_group_instance_id = nil
  self._top_node_items = nil
  self._middle_node_items = nil
  self._bottom_node_items = nil
  self._group_scroll_rect = nil
  self._select_node_data = nil
  self._lst_condition_items = nil
  self._lst_award_items = nil
  self._top_node_item = nil
  self._award_datas = nil
  self._countdown = 0
  self._last_countdown = 0
  self._next_expire_time = 0
  self._expire_watch_node = nil
  self._lock_state = tracking_module.tracking_lock_state.none
  self._tbl_memo_data = nil
  self._select_category_ids = nil
  self._tbl_instance_ids = nil
  self._tbl_category_btn_items = nil
  self._select_category_data = nil
  self._tab_select_info = nil
end

function M:on_create()
  base.on_create(self)
  self._tbl_group_cls = {}
  self._tbl_group_instance_id = {}
  self._top_node_items = {}
  self._middle_node_items = {}
  self._bottom_node_items = {}
  self:_add_ui_listener()
  self:set_ui_culling(self.rect_trans, 2)
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh()
  self:_try_show_season_expired_dialog()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._countdown > 0 then
    self._countdown = self._countdown - deltaTime
    if self._last_countdown - self._countdown >= 1 then
      self:_refresh_txt_countdown()
    end
  end
  self:_check_node_expired()
end

function M:_check_node_expired()
  if self._next_expire_time <= 0 or TimeUtil.ServerUtcTimeSeconds < self._next_expire_time then
    return
  end
  local expired_node = self._expire_watch_node
  self._next_expire_time = 0
  self._expire_watch_node = nil
  if expired_node == nil then
    return
  end
  local is_select = memo_module:check_node_is_select(expired_node.tab_type, expired_node.category_id, expired_node.group_id, expired_node.index)
  self:_show_node_expired_tips(is_select, expired_node.is_tracking)
end

function M:_refresh_expire_watch()
  self._next_expire_time = 0
  self._expire_watch_node = nil
  local now = TimeUtil.ServerUtcTimeSeconds
  for _, group in ipairs(self._scroller_groups or {}) do
    for _, node in ipairs(group.data.nodes) do
      if now < node.end_time and (self._next_expire_time <= 0 or node.end_time < self._next_expire_time) then
        self._next_expire_time = node.end_time
        self._expire_watch_node = node
      end
    end
  end
end

function M:_show_node_expired_tips(is_select, is_tracking)
  local popup = UIUtil.get_confirm_popup()
  popup:set_style(ConfirmPopupStyle.ForcedPopup)
  popup:set_texts(UIUtil.get_text_by_id("Memo_Time_ExpiredTips"), UIUtil.get_text_by_id("Ok_Btn"), nil, UIUtil.get_text_by_id("Memo_Time_ExpiredTitle"))
  popup:set_callbacks(function()
    self._select_category_data = memo_module:get_memo_category_data(self._cur_show_tab, memo_module:get_tab_select_category_id(self._cur_show_tab))
    self._tbl_memo_data[self._cur_show_tab].tbl_data[memo_module:get_tab_select_category_id(self._cur_show_tab)] = self._select_category_data
    if is_select then
      local is_set = self:_refresh_def_select_node(self._select_category_data.top_grouping)
      if not is_set then
        is_set = self:_refresh_def_select_node(self._select_category_data.middle_groupings[1])
        if not is_set then
          self:_refresh_def_select_node(self._select_category_data.bottom_grouping)
        end
      end
    end
    self:_change_tab()
  end)
  popup:show()
end

function M:on_disable()
  base.on_disable(self)
  self._next_expire_time = 0
  self._expire_watch_node = nil
  self._tbl_tab_pos = {}
  self._tbl_category_scroll_pos = {}
  self._category_scroll_tab = memo_module.tab_type.none
end

function M:on_destroy()
  self._curve_scroller:Close()
  if not_null(self._scroll_group_list) then
    self._scroll_group_list:Close()
  end
  self._tbl_group_cls = nil
  self._tbl_group_instance_id = nil
  self._top_node_items = nil
  self._middle_node_items = nil
  self._bottom_node_items = nil
  self._group_scroll_rect = nil
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaTrackingChange, function()
    self:_refresh_track_btn_state()
    self._scroll_group_list:RebindAllVisibleItems()
    if is_null(self._select_node_data) then
      return
    end
    local is_tracking = tracking_module:is_tracking_by_track_type(tracking_module.track_type.memo, self._select_node_data.source_type, self._select_node_data.source_id)
    if is_tracking then
      self:close_self()
    end
  end)
  self:add_evt_listener(EventID.LuaTopShowStateChange, function()
    self:_refresh_track_btn_state()
    local is_show = tracking_module:get_is_show_memo_top_item()
    if is_show then
      self:close_self()
    end
  end)
  self:add_lua_listener(lua_event_module.event_type.memo_page_node_item_click, function(new_item, node_data)
    self._select_node_data = node_data
    self._scroll_group_list:RebindAllVisibleItems()
    self:_refresh_node_info_ui()
    self:_refresh_select_group_ui()
    self:_refresh_track_btn_state()
  end)
  self:add_lua_listener(lua_event_module.event_type.show_memo_node_expired_tips, function(is_select, is_tracking)
    self:_show_node_expired_tips(is_select, is_tracking)
  end)
  self:add_lua_listener(lua_event_module.event_type.on_theme_season_expired_task, function()
    self:_try_show_season_expired_dialog()
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:enter_anim_call_back()
  base.enter_anim_call_back(self)
  if self._lst_condition_items == nil then
    return
  end
  for _, cls in ipairs(self._lst_condition_items) do
    cls:play_finish_anim()
  end
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_close)
  self:bind_callback(self._tog_task, pack(self, M._on_tog_task_click))
  self:bind_callback(self._tog_npc, pack(self, M._on_tog_npc_click))
  self:bind_callback(self._btn_open_map, pack(self, M._on_btn_open_map_click))
  self:bind_callback(self._btn_track, pack(self, M._on_btn_track_click))
  self:bind_callback(self._btn_feature, pack(self, M._on_btn_feature_click))
  local group_scroll_rect = self:_get_group_scroll_rect()
  if not_null(group_scroll_rect) then
    group_scroll_rect.onValueChanged:AddListener(pack(self, M._on_scroll_view_grouping_value_change))
  end
end

function M:_get_group_scroll_rect()
  if is_null(self._group_scroll_rect) and not_null(self._scroll_group_list) then
    self._group_scroll_rect = self._scroll_group_list:GetComponent(typeof(ScrollRect))
  end
  return self._group_scroll_rect
end

function M:on_before_close()
  base.on_before_close(self)
  memo_module:clear_node_is_select()
end

function M:_on_tog_task_click(is_on)
  if is_on then
    if self._cur_show_tab == memo_module.tab_type.task then
      return
    end
    self._last_show_tab = self._cur_show_tab
    self._cur_show_tab = memo_module.tab_type.task
    self:_change_tab()
    if red_point_util:get_memo_red_state(memo_module.tab_type.task) then
      CsMemoModuleUtil.ClearTabRedPoint(memo_module.tab_type.task)
      self:_refresh_tog_red()
    end
  end
end

function M:_on_tog_npc_click(is_on)
  if is_on then
    if self._cur_show_tab == memo_module.tab_type.npc then
      return
    end
    self._last_show_tab = self._cur_show_tab
    self._cur_show_tab = memo_module.tab_type.npc
    self:_change_tab()
    if red_point_util:get_memo_red_state(memo_module.tab_type.npc) then
      CsMemoModuleUtil.ClearTabRedPoint(memo_module.tab_type.npc)
      self:_refresh_tog_red()
    end
  end
end

function M:_on_btn_open_map_click()
  CsMap3DManagerUtil.OpenMapUI()
end

function M:_on_btn_track_click()
  if self._select_node_data == nil then
    return
  end
  if self:_should_show_release_npc_tip() then
    npc_module:show_release_following_npc_tip(1, pack(self, M._handle_track_click))
  else
    self:_handle_track_click()
  end
end

function M:_should_show_release_npc_tip()
  local follow_npc_id = CsNPCManagerUtil.GetInvitedNpcId()
  if follow_npc_id == 0 or self._select_node_data.source_type ~= tracking_module.data_source_type.task then
    return false
  end
  local npc_ids = list_to_table(CsTaskManagerUtil.GetLockNpcIdsByTaskId(self._select_node_data.source_id))
  if #npc_ids == 1 and npc_ids[1] == follow_npc_id then
    return true
  end
  return false
end

function M:_handle_track_click()
  if self._select_node_data.group_type ~= memo_module.grouping_type.top then
    local is_tracking = tracking_module:is_tracking_by_track_type(tracking_module.track_type.memo, self._select_node_data.source_type, self._select_node_data.source_id)
    if not is_tracking and self._lock_state == tracking_module.tracking_lock_state.freeze then
      local can_track_when_frozen = not_null(self._select_node_data.tracking_data) and not_null(self._select_node_data.tracking_data.data) and self._select_node_data.tracking_data.data:CanTrackWhenFrozen()
      if not can_track_when_frozen then
        if string.is_valid(self._select_node_data.freeze_detail_title) then
          UIUtil.show_tips(self._select_node_data.freeze_detail_title)
        else
          UIUtil.show_tips(UIUtil.get_text_by_id("Memo_LockConditionTips"))
        end
        return
      end
    end
    tracking_module:set_tracking_by_track_type(tracking_module.track_type.memo, self._select_node_data.source_type, self._select_node_data.source_id, not is_tracking, true)
    if not is_tracking then
      tracking_module:set_cur_track_type(tracking_module.track_type.memo)
      CsTrackingModuleUtil.ClearLastChangeInfoByTrackType(tracking_module.track_type.memo)
    end
  else
    local is_show = tracking_module:get_is_show_memo_top_item()
    tracking_module:set_is_show_memo_top_item(not is_show)
  end
end

function M:_on_scroll_view_grouping_value_change(v2)
  self:_refresh_arrow_show_state()
end

function M:_on_btn_feature_click()
  memo_module:open_feature_dialog()
end

function M:_refresh()
  self._select_node_data = nil
  self._cur_show_tab = memo_module.tab_type.none
  self._last_show_tab = self._cur_show_tab
  self._tbl_memo_data = memo_module:get_memo_data()
  self._tab_select_info = nil
  local extra_data = self:get_extra_data()
  local is_navigation = false
  local tab_type, category_id
  if not_null(extra_data) then
    tab_type = extra_data.tab_type or memo_module.tab_type.none
    category_id = extra_data.category_id or 0
    is_navigation = tab_type ~= memo_module.tab_type.none and 0 < category_id and 0 < (extra_data.node_id or 0)
    if is_navigation then
      self._tab_select_info = {
        tab_type = tab_type,
        category_id = category_id,
        node_id = extra_data.node_id
      }
    end
  end
  if not is_navigation then
    is_navigation, tab_type, category_id = CsMemoModuleUtil.GetMemoNavigationInfo()
  end
  if is_navigation then
    memo_module:set_tab_select_category_id(tab_type, category_id)
  else
    tab_type = memo_module.tab_type.none
    category_id = 0
  end
  if tab_type == memo_module.tab_type.none or tab_type == memo_module.tab_type.task then
    if self._tog_task.isOn then
      self:_on_tog_task_click(true)
    else
      self._tog_task.isOn = true
    end
  elseif self._tog_npc.isOn then
    self:_on_tog_npc_click(true)
  else
    self._tog_npc.isOn = true
  end
  if CsMemoModuleUtil.IsShowHUDRedPoint() then
    CsMemoModuleUtil.ClearHUDRedPoint()
  end
  self:_refresh_tog_red()
  self:_refresh_btn_feature_show_state()
  self:_refresh_tog_npc_show_state()
  self:_navigate_to_select_ui()
end

function M:_change_tab()
  self:_save_category_scroll_pos(self._category_scroll_tab)
  self:_reset_category_btn()
  local category_id = memo_module:get_tab_select_category_id(self._cur_show_tab)
  local category_info = self._tbl_memo_data[self._cur_show_tab] or {}
  if category_id <= 0 then
    if category_info.ids and 0 < #category_info.ids then
      category_id = category_info.ids[1] or 0
      memo_module:set_tab_select_category_id(self._cur_show_tab, category_id)
    end
  elseif category_info.ids and 0 < #category_info.ids and not table.contains(category_info.ids, category_id) then
    category_id = category_info.ids[1] or 0
  end
  self:_select_category(category_id, true)
  if not self:_restore_category_scroll_pos(self._cur_show_tab) then
    self:_scroll_to_category(category_id)
  end
end

function M:_change_category()
  self._scroll_group_list:StopMovement()
  self:_refresh_select_groups()
  local is_empty = #self._select_category_data.middle_groupings <= 0 and self._select_category_data.top_grouping == nil and (self._select_category_data.bottom_grouping == nil or 0 >= #self._select_category_data.bottom_grouping.nodes)
  UIUtil.set_active(self._trans_left_ui, not is_empty)
  UIUtil.set_active(self._trans_node_info, not is_empty)
  UIUtil.set_active(self._trans_empty, is_empty)
  if is_empty then
    UIUtil.set_text_by_id(self._txt_empty_title, "MemoPage_Title_9")
    self._next_expire_time = 0
    self._expire_watch_node = nil
    return
  end
  self:_refresh_title()
  self:_refresh_group_list()
  self:_refresh_expire_watch()
  self:_sync_select_node_from_info()
  self:_restore_tab_pos()
  self._scroll_group_list:RebindAllVisibleItems()
  self:_refresh_node_info_ui()
  self:_refresh_select_group_ui()
  self:_refresh_track_btn_state()
  self:_refresh_arrow_show_state()
end

function M:_refresh_select_groups()
  if is_null(self._tbl_memo_data[self._cur_show_tab]) or is_null(self._tbl_memo_data[self._cur_show_tab].tbl_data) then
    return
  end
  self._select_category_data = self._tbl_memo_data[self._cur_show_tab].tbl_data[memo_module:get_tab_select_category_id(self._cur_show_tab)]
  if is_null(self._select_category_data) then
    self._select_category_data = memo_module:get_memo_category_data(self._cur_show_tab, memo_module:get_tab_select_category_id(self._cur_show_tab))
    self._tbl_memo_data[self._cur_show_tab].tbl_data[memo_module:get_tab_select_category_id(self._cur_show_tab)] = self._select_category_data
  end
  if is_null(self._select_category_data) then
    return
  end
  local select_info = memo_module:get_tab_select_info(self._cur_show_tab, memo_module:get_tab_select_category_id(self._cur_show_tab))
  if table.is_null(select_info) then
    if not_null(self._tab_select_info) then
      local is_set_tracking = self:_set_tracking_node_by_select_info(self._select_category_data.top_grouping)
      if is_set_tracking then
        goto lbl_127
      end
      for _, grouping in ipairs(self._select_category_data.middle_groupings) do
        is_set_tracking = self:_set_tracking_node_by_select_info(grouping)
        if is_set_tracking then
          break
        end
      end
      if not is_set_tracking then
        self:_set_tracking_node_by_select_info(self._select_category_data.bottom_grouping)
      end
    else
      local is_set_tracking = self:_set_tracking_node(self._select_category_data.top_grouping)
      if not is_set_tracking then
        for _, grouping in ipairs(self._select_category_data.middle_groupings) do
          is_set_tracking = self:_set_tracking_node(grouping)
          if is_set_tracking then
            break
          end
        end
        if not is_set_tracking then
          self:_set_tracking_node(self._select_category_data.bottom_grouping)
        end
      end
    end
    ::lbl_127::
    select_info = memo_module:get_tab_select_info(self._cur_show_tab, memo_module:get_tab_select_category_id(self._cur_show_tab))
  end
  if table.is_null(select_info) then
    local is_set = self:_refresh_def_select_node(self._select_category_data.top_grouping)
    if is_set then
      return
    end
    is_set = self:_refresh_def_select_node(self._select_category_data.middle_groupings[1])
    if is_set then
      return
    end
    self:_refresh_def_select_node(self._select_category_data.bottom_grouping)
  end
end

function M:_get_tab_pos()
  if self._tbl_tab_pos == nil then
    return 0
  end
  return (self._tbl_tab_pos[self._cur_show_tab] or {})[memo_module:get_tab_select_category_id(self._cur_show_tab)] or 0
end

function M:_save_tab_pos(save_tab, category_id)
  if category_id <= 0 then
    return
  end
  if self._tbl_tab_pos == nil then
    self._tbl_tab_pos = {}
  end
  if self._tbl_tab_pos[save_tab] == nil then
    self._tbl_tab_pos[save_tab] = {}
  end
  local scroll_rect = self:_get_group_scroll_rect()
  if is_null(scroll_rect) or is_null(scroll_rect.content) then
    return
  end
  self._tbl_tab_pos[save_tab][category_id] = scroll_rect.content:GetAnchoredPosY()
end

function M:_restore_tab_pos()
  local scroll_rect = self:_get_group_scroll_rect()
  if is_null(scroll_rect) or is_null(scroll_rect.content) then
    return
  end
  scroll_rect.content:SetAnchoredPosY(self:_get_tab_pos())
  self._scroll_group_list:Refresh()
end

function M:_set_tracking_node(grouping)
  if is_null(grouping) then
    return false
  end
  for _, node in ipairs(grouping.nodes) do
    if node.is_tracking then
      memo_module:set_tab_select_info(self._cur_show_tab, node.category_id, node.group_id, node.index)
      return true
    end
  end
  return false
end

function M:_set_tracking_node_by_select_info(grouping)
  if is_null(grouping) then
    return false
  end
  for _, node in ipairs(grouping.nodes) do
    if self._tab_select_info.category_id == node.category_id and self._tab_select_info.node_id == node.source_id then
      memo_module:set_tab_select_info(self._cur_show_tab, node.category_id, node.group_id, node.index)
      return true
    end
  end
  return false
end

function M:_refresh_def_select_node(grouping)
  if is_null(grouping) then
    return false
  end
  for _, node in ipairs(grouping.nodes) do
    memo_module:set_tab_select_info(self._cur_show_tab, node.category_id, grouping.group_id, node.index)
    return true
  end
  return false
end

function M:_refresh_title()
  local category_id = memo_module:get_tab_select_category_id(self._cur_show_tab)
  if self._cur_show_tab == memo_module.tab_type.task then
    self._ui_state_group_group_title:SetState(category_id)
  else
    local npc_cfg = npc_module:get_npc_cfg(category_id)
    self._ui_state_group_group_title:SetState(0)
    if not_null(npc_cfg) then
      UIUtil.set_text(self._txt_group_title, npc_module:get_npc_name_by_id(category_id))
    else
      UIUtil.set_text_by_id(self._txt_group_title, "Memo_UnknownNPC")
    end
  end
end

function M:_refresh_group_list()
  local top_grouping = self._select_category_data.top_grouping
  local middle_groupings = self._select_category_data.middle_groupings or {}
  local bottom_grouping = self._select_category_data.bottom_grouping
  self._scroller_groups = {}
  self._middle_node_start = not_null(top_grouping) and 1 or 0
  local node_count = self._middle_node_start + #middle_groupings + (not_null(bottom_grouping) and 1 or 0)
  UIUtil.set_active(self._scroll_group_list, 0 < node_count)
  if node_count <= 0 then
    return
  end
  self._scroll_group_list:SetNodeCount(node_count)
  if not_null(top_grouping) then
    table.insert(self._scroller_groups, {
      data = top_grouping,
      style = node_style.top
    })
    if 0 < self._init_node_count then
      self._scroll_group_list:Reload(0, node_style.top, #top_grouping.nodes, pack(self, M._refresh_top_node_item), pack(self, M._top_node_item))
    else
      self._scroll_group_list:Init(0, node_style.top, #top_grouping.nodes, pack(self, M._refresh_top_node_item), pack(self, M._top_node_item))
    end
    self._scroll_group_list:ExpandNode(0, 0)
  end
  for i, grouping in ipairs(middle_groupings) do
    local node_index = self._middle_node_start + i - 1
    table.insert(self._scroller_groups, {
      data = grouping,
      style = node_style.grouping
    })
    if node_index < self._init_node_count then
      self._scroll_group_list:Reload(node_index, node_style.grouping, #grouping.nodes, pack(self, M._refresh_middle_node_item), pack(self, M._middle_node_item))
    else
      self._scroll_group_list:Init(node_index, node_style.grouping, #grouping.nodes, pack(self, M._refresh_middle_node_item), pack(self, M._middle_node_item))
    end
    if grouping.is_open then
      self._scroll_group_list:ExpandNode(node_index, 0)
    else
      self._scroll_group_list:CollapseNode(node_index, 0)
    end
  end
  if not_null(bottom_grouping) then
    local node_index = node_count - 1
    table.insert(self._scroller_groups, {
      data = bottom_grouping,
      style = node_style.bottom
    })
    if node_index < self._init_node_count then
      self._scroll_group_list:Reload(node_index, node_style.bottom, #bottom_grouping.nodes, pack(self, M._refresh_bottom_node_item), pack(self, M._bottom_node_item))
    else
      self._scroll_group_list:Init(node_index, node_style.bottom, #bottom_grouping.nodes, pack(self, M._refresh_bottom_node_item), pack(self, M._bottom_node_item))
    end
    self._scroll_group_list:ExpandNode(node_index, 0)
  end
  self._init_node_count = math.max(self._init_node_count, node_count)
  self._scroll_group_list:Refresh()
end

function M:_top_node_item(node, node_index)
  if is_null(self._select_category_data.top_grouping) then
    return
  end
  local instance_id = node:GetInstanceID()
  local cls = self._tbl_group_cls[instance_id]
  self._tbl_group_instance_id[node_index] = instance_id
  if cls == nil then
    cls = self:add_panel(memo_module.empty_grouping_item_cls_name, node)
    self._tbl_group_cls[instance_id] = cls
  end
  cls:refresh(self._select_category_data.top_grouping)
end

function M:_refresh_top_node_item(trans, node_index, index)
  if is_null(self._select_category_data.top_grouping) then
    return
  end
  local instance_id = trans:GetInstanceID()
  local cls = self._top_node_items[instance_id]
  if cls == nil then
    cls = self:add_panel(memo_module.top_node_item_cls_name, trans)
    self._top_node_items[instance_id] = cls
  end
  cls:refresh(self._select_category_data.top_grouping.nodes[index + 1])
end

function M:_middle_node_item(node, node_index)
  local i = node_index - self._middle_node_start + 1
  local group_data = self._select_category_data.middle_groupings[i]
  if group_data == nil then
    return
  end
  local instance_id = node:GetInstanceID()
  local cls = self._tbl_group_cls[instance_id]
  self._tbl_group_instance_id[node_index] = instance_id
  if cls == nil then
    cls = self:add_panel(memo_module.grouping_item_cls_name, node)
    self._tbl_group_cls[instance_id] = cls
  end
  cls:refresh(group_data, self._scroll_group_list, node_index)
  if not_null(self._select_node_data) then
    cls:refresh_select_ui(self._select_node_data.group_id)
  end
end

function M:_refresh_middle_node_item(trans, node_index, index)
  local group_data = self._select_category_data.middle_groupings[node_index - self._middle_node_start + 1]
  if group_data == nil then
    return
  end
  local instance_id = trans:GetInstanceID()
  local cls = self._middle_node_items[instance_id]
  if cls == nil then
    cls = self:add_panel(memo_module.node_item_cls_name, trans)
    self._middle_node_items[instance_id] = cls
  end
  cls:refresh(group_data.nodes[index + 1])
end

function M:_bottom_node_item(node, node_index)
  if is_null(self._select_category_data.bottom_grouping) then
    return
  end
  local instance_id = node:GetInstanceID()
  local cls = self._tbl_group_cls[instance_id]
  self._tbl_group_instance_id[node_index] = instance_id
  if cls == nil then
    cls = self:add_panel(memo_module.empty_grouping_item_cls_name, node)
    self._tbl_group_cls[instance_id] = cls
  end
  cls:refresh(self._select_category_data.bottom_grouping)
end

function M:_refresh_bottom_node_item(trans, node_index, index)
  if is_null(self._select_category_data.bottom_grouping) then
    return
  end
  local instance_id = trans:GetInstanceID()
  local cls = self._bottom_node_items[instance_id]
  if cls == nil then
    cls = self:add_panel(memo_module.node_item_cls_name, trans)
    self._bottom_node_items[instance_id] = cls
  end
  cls:refresh(self._select_category_data.bottom_grouping.nodes[index + 1])
end

function M:_sync_select_node_from_info()
  self._select_node_data = nil
  local select_info = memo_module:get_tab_select_info(self._cur_show_tab, memo_module:get_tab_select_category_id(self._cur_show_tab))
  if table.is_null(select_info) then
    return
  end
  for _, group in ipairs(self._scroller_groups or {}) do
    if group.data.group_id == select_info.group_id then
      for _, node in ipairs(group.data.nodes) do
        if node.index == select_info.node_index then
          self._select_node_data = node
          return
        end
      end
    end
  end
end

function M:_find_select_node_index()
  if is_null(self._select_node_data) then
    return -1, -1
  end
  for index, group in ipairs(self._scroller_groups or {}) do
    if group.data.group_id == self._select_node_data.group_id then
      for i, node in ipairs(group.data.nodes) do
        if node.index == self._select_node_data.index then
          return index - 1, i - 1
        end
      end
    end
  end
  return -1, -1
end

function M:_refresh_arrow_show_state()
  local scroll_rect = self:_get_group_scroll_rect()
  if is_null(scroll_rect) or is_null(scroll_rect.content) then
    return
  end
  local pos_y = scroll_rect.content:GetAnchoredPosY()
  local view_height = not_null(scroll_rect.viewport) and scroll_rect.viewport.rect.height or 0
  UIUtil.set_active(self._obj_arrow_top, 55 <= pos_y)
  UIUtil.set_active(self._obj_arrow_bottom, pos_y < scroll_rect.content.rect.height - view_height - 55)
end

function M:_refresh_select_group_ui()
  if is_null(self._select_node_data) then
    return
  end
  for i = 1, #(self._select_category_data.middle_groupings or {}) do
    local cls = self:_get_group_cls_by_index(self._middle_node_start + i - 1)
    if cls ~= nil then
      cls:refresh_select_ui(self._select_node_data.group_id)
    end
  end
end

function M:_get_group_cls_by_index(node_index)
  local instance_id = self._tbl_group_instance_id[node_index]
  if is_null(instance_id) then
    return nil
  end
  return self._tbl_group_cls[instance_id]
end

function M:_refresh_tog_red()
  self._red_point_task:ShowRedPoint(red_point_util:get_memo_red_state(memo_module.tab_type.task))
  self._red_point_npc:ShowRedPoint(red_point_util:get_memo_red_state(memo_module.tab_type.npc))
end

function M:_refresh_btn_feature_show_state()
  UIUtil.set_active(self._btn_feature, OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateFunctionMemorandum))
end

function M:_refresh_tog_npc_show_state()
  local is_open = OpenStateUtil.GetStateIsOpen(OpenStateType.OpenStateResidentMemorandum)
  UIUtil.set_active(self._tog_npc, is_open)
  UIUtil.set_active(self._red_point_npc, is_open)
  UIUtil.set_active(self._obj_npc_tog_bg, is_open)
end

function M:_navigate_to_select_ui()
  if is_null(self._select_node_data) or is_null(self._scroll_group_list) then
    return
  end
  local node_index, item_index = self:_find_select_node_index()
  if node_index < 0 then
    return
  end
  local scroll_rect = self:_get_group_scroll_rect()
  local view_height = not_null(scroll_rect) and not_null(scroll_rect.viewport) and scroll_rect.viewport.rect.height or 0
  local group_cls = self:_get_group_cls_by_index(node_index)
  local group_height = not_null(group_cls) and group_cls.rect_trans.rect.height or 0
  if item_index == 0 or view_height >= group_height + move_to_item_offset then
    self._scroll_group_list:MoveToNode(node_index, -move_to_item_offset)
  else
    self._scroll_group_list:MoveToItem(node_index, item_index)
  end
  self:_refresh_arrow_show_state()
end

function M:_reset_category_btn()
  local category_info = self._tbl_memo_data[self._cur_show_tab]
  if is_null(category_info) then
    return
  end
  self._select_category_ids = category_info.ids or {}
  if self._tbl_category_btn_items == nil then
    self._tbl_category_btn_items = {}
    self._tbl_instance_ids = {}
    self._curve_scroller:Init(pack(self, self._refresh_category_btn_item), #self._select_category_ids)
  else
    self._curve_scroller:ReLoad(pack(self, M._refresh_category_btn_item), #self._select_category_ids)
  end
  self._category_scroll_tab = self._cur_show_tab
end

function M:_get_curve_scroll_content()
  if is_null(self._curve_scroll_content) then
    local scroll_rect = self._curve_scroller:GetComponent(typeof(ScrollRect))
    self._curve_scroll_content = not_null(scroll_rect) and scroll_rect.content or nil
  end
  return self._curve_scroll_content
end

function M:_save_category_scroll_pos(save_tab)
  if save_tab == nil or save_tab == memo_module.tab_type.none then
    return
  end
  local content = self:_get_curve_scroll_content()
  if is_null(content) then
    return
  end
  if self._tbl_category_scroll_pos == nil then
    self._tbl_category_scroll_pos = {}
  end
  self._tbl_category_scroll_pos[save_tab] = content:GetAnchoredPosY()
end

function M:_restore_category_scroll_pos(tab)
  local pos_y = (self._tbl_category_scroll_pos or {})[tab]
  if pos_y == nil then
    return false
  end
  local content = self:_get_curve_scroll_content()
  if is_null(content) then
    return false
  end
  content:SetAnchoredPosY(pos_y)
  self._curve_scroller:RefreshCurrent()
  return true
end

function M:_scroll_to_category(category_id)
  if is_null(self._curve_scroller) or category_id <= 0 then
    return
  end
  for i, id in ipairs(self._select_category_ids or {}) do
    if id == category_id then
      self._curve_scroller:ScrollTo(i - 1)
      return
    end
  end
end

function M:_refresh_category_btn_item(trans, index)
  index = index + 1
  local instance_id = trans:GetInstanceID()
  local category_id = self._select_category_ids[index]
  self._tbl_instance_ids[category_id] = instance_id
  local cls = self._tbl_category_btn_items[instance_id]
  if is_null(cls) then
    cls = self:add_panel(category_btn_class_name, trans)
    cls:add_btn_click_callback(pack(self, self._select_category))
    self._tbl_category_btn_items[instance_id] = cls
  end
  cls:refresh(self._cur_show_tab, self._select_category_ids[index])
  cls:refresh_select_state()
  if self._cur_show_tab == memo_module.tab_type.npc then
    cls:refresh_tutorial_key(index)
  else
    cls:refresh_tutorial_key(0)
  end
end

function M:_select_category(category_id, is_init)
  if memo_module:get_tab_select_category_id(self._cur_show_tab) == category_id and not is_init then
    return
  end
  local save_tab = self._last_show_tab
  if not is_init then
    save_tab = self._cur_show_tab
  end
  self:_save_tab_pos(save_tab, memo_module:get_tab_select_category_id(save_tab))
  local last_instance_id = self._tbl_instance_ids[memo_module:get_tab_select_category_id(self._cur_show_tab)]
  local new_instance_id = self._tbl_instance_ids[category_id]
  local last_cls = self._tbl_category_btn_items[last_instance_id]
  local new_cls = self._tbl_category_btn_items[new_instance_id]
  memo_module:set_tab_select_category_id(self._cur_show_tab, category_id)
  if not_null(last_cls) then
    last_cls:refresh_select_state()
  end
  if not_null(new_cls) then
    new_cls:refresh_select_state()
    new_cls:refresh_red()
  end
  self:_change_category()
end

function M:_refresh_node_info_ui()
  self:_refresh_award_items()
  self:_refresh_node_condition_ui()
  if is_null(self._select_node_data) then
    UIUtil.set_active(self._trans_node_info, false)
    return
  end
  UIUtil.set_active(self._trans_node_info, true)
  UIUtil.set_text_with_dynamic_sprite(self._txt_node_desc, self._select_node_data.desc)
  UIUtil.set_text(self._txt_node_title, self._select_node_data.title)
  UIUtil.set_active(self._obj_icon_favour, self._select_node_data.is_favor)
  UIUtil.set_active(self._obj_crossing_day, self._select_node_data.is_crossing_day)
  self:_refresh_scene_ui()
  self:_refresh_back_tips_special()
  self:_refresh_countdown_ui()
end

function M:_refresh_back_tips_special()
  if is_null(self._trans_back_tips_special) then
    return
  end
  local tips = self._select_node_data.special_back_tips
  local has_tips = string.is_valid(tips)
  UIUtil.set_active(self._trans_back_tips_special, has_tips)
  if has_tips then
    UIUtil.set_text(self._txt_back_tips_special, tips)
  end
end

function M:_refresh_node_condition_ui()
  local tracking_tree = not_null(self._select_node_data) and self._select_node_data.tracking_tree or nil
  if tracking_tree == nil or tracking_tree.node_infos == nil or #tracking_tree.node_infos <= 0 then
    UIUtil.set_active(self._trans_condition, false)
    return
  end
  UIUtil.set_active(self._trans_condition, true)
  if self._lst_condition_items == nil then
    self._lst_condition_items = {}
  end
  local max_num = math.max(#self._lst_condition_items, #tracking_tree.node_infos)
  for i = 1, max_num do
    local cls = self._lst_condition_items[i]
    local info = tracking_tree.node_infos[i]
    if cls == nil then
      local trans = self._trans_condition:AddChildFromPrefab(self._trans_item_condition)
      cls = self:add_panel(memo_module.memo_page_condition_item_cls_name, trans)
      self._lst_condition_items[i] = cls
    end
    local is_freeze = not_null(self._select_node_data.tracking_data.data) and self._select_node_data.tracking_data.data:IsFreeze()
    cls:refresh(info, not tracking_tree.is_and and i < #tracking_tree.node_infos, is_freeze)
  end
end

function M:_refresh_scene_ui()
  self._lock_state = tracking_module:get_tracking_lock_state(self._select_node_data.tracking_data)
  self._ui_state_back_tips:SetState(self._lock_state)
  if self._lock_state ~= tracking_module.tracking_lock_state.none then
    UIUtil.set_active(self._obj_scene, false)
    if self._lock_state == tracking_module.tracking_lock_state.freeze then
      UIUtil.set_text(self._txt_back_tips, self._select_node_data.freeze_detail_title)
    end
    return
  end
  local scene_str = ""
  if not_null(self._select_node_data.scene_info) then
    if self._select_node_data.scene_info.isNeedCheckInTaskScene and self._select_node_data.scene_info:CurSceneIsEquals() then
      scene_str = UIUtil.get_text_by_id("Memo_CurrentRegionDisplay")
    else
      scene_str = self._select_node_data.scene_info:GetSceneTitle()
    end
  end
  UIUtil.set_active(self._obj_scene, string.is_valid(scene_str))
  if string.is_valid(scene_str) then
    UIUtil.set_text(self._txt_node_scene, scene_str)
  end
end

function M:_refresh_countdown_ui()
  self._countdown = 0
  self._last_countdown = 0
  UIUtil.set_active(self._obj_countdown, 0 < self._select_node_data.end_time)
  if 0 >= self._select_node_data.end_time then
    return
  end
  self._countdown = self._select_node_data.end_time - TimeUtil.ServerUtcTimeSeconds
  self:_refresh_txt_countdown()
end

function M:_refresh_txt_countdown()
  self._last_countdown = self._countdown
  local day, hour, min = LuaTimeUtil.split_time(math.max(0, math.floor(self._countdown)))
  local str = ""
  if 0 < day then
    str = string.format(UIUtil.get_text_by_id("Memo_Time_day"), day)
  elseif 0 < hour then
    str = string.format(UIUtil.get_text_by_id("Memo_Time_hour"), hour)
  elseif 0 < min then
    str = string.format(UIUtil.get_text_by_id("Memo_Time_minute"), min)
  else
    str = UIUtil.get_text_by_id("Memo_Time_second")
  end
  UIUtil.set_text(self._txt_countdown, str)
end

function M:_refresh_award_items()
  if is_null(self._select_node_data) then
    UIUtil.set_active(self._trans_award, false)
    return
  end
  if self._lst_award_items == nil then
    self._lst_award_items = {}
  end
  self._award_datas = {}
  local temp_datas = {}
  if self._select_node_data.reward_id > 0 then
    local award_cfg_dic = dic_to_table(ExcelDataUtil.get_table(typeof(BRandomPoolCfg)) or {})
    local award_cfgs = list_to_table(award_cfg_dic[self._select_node_data.reward_id] or {})
    for _, cfg in ipairs(award_cfgs) do
      if cfg.policy == 1 then
        local id = 0 < cfg.rewarddisplay and cfg.rewarddisplay or cfg.configid
        temp_datas[id] = (temp_datas[id] or 0) + cfg.num
      elseif cfg.policy == 2 and 0 < cfg.rewarddisplay then
        temp_datas[cfg.rewarddisplay] = (temp_datas[cfg.rewarddisplay] or 0) + cfg.num
        break
      end
    end
    local item_ids = {}
    for id, _ in pairs(temp_datas) do
      local cfg = item_module:get_cfg_by_id(id)
      if not is_null(cfg) and cfg.isshowinpage == 0 then
        table.insert(item_ids, id)
      end
    end
    if #item_ids <= 0 then
      table.insert(item_ids, 10310)
    end
    item_ids = list_to_table(CsMemoManagerUtil.AwardItemIdSort(item_ids))
    local num = 0
    for _, id in ipairs(item_ids) do
      if id == 10310 then
        num = 1
      else
        num = temp_datas[id] or 0
      end
      if 0 < num then
        table.insert(self._award_datas, {
          id = id,
          min_num = num,
          max_num = 0
        })
      end
    end
  end
  if 0 < self._select_node_data.luca_bottle_num then
    table.insert(self._award_datas, {
      id = 20072,
      min_num = self._select_node_data.luca_bottle_num,
      max_num = self._select_node_data.luca_bottle_num
    })
  end
  local data
  for i = #self._select_node_data.display_reward_items, 1, -1 do
    data = self._select_node_data.display_reward_items[i]
    if 0 < data:GetItemId() and (0 < data:GetMaxNum() or 0 < data:GetMinNum()) then
      table.insert(self._award_datas, 1, {
        id = data:GetItemId(),
        min_num = data:GetMinNum(),
        max_num = data:GetMaxNum()
      })
    end
  end
  UIUtil.set_active(self._trans_award, #self._award_datas > 0)
  if #self._award_datas <= 0 then
    return
  end
  local max_num = math.max(#self._lst_award_items, #self._award_datas)
  for i = 1, max_num do
    local cls = self._lst_award_items[i]
    local item_data = self._award_datas[i]
    if cls == nil then
      local trans = self._trans_award_parent:AddChildFromPrefab(self._trans_award_item)
      cls = self:add_panel(memo_module.award_item_cls_name, trans)
      self._lst_award_items[i] = cls
    end
    cls:refresh(item_data)
  end
end

function M:_refresh_track_btn_state()
  UIUtil.set_active(self._btn_open_map, false)
  if self._select_node_data == nil then
    return
  end
  local is_show_track_btn = true
  UIUtil.set_active(self._btn_track, is_show_track_btn)
  if not is_show_track_btn then
    return
  end
  local state = 0
  if self._select_node_data.group_type ~= memo_module.grouping_type.top then
    local is_tracking = tracking_module:is_tracking_by_track_type(tracking_module.track_type.memo, self._select_node_data.source_type, self._select_node_data.source_id)
    if is_tracking then
      state = 1
    end
  else
    state = 2
    if tracking_module:get_is_show_memo_top_item() then
      state = 3
    end
  end
  self._ui_state_group_btn_track_title:SetState(state)
end

function M:_try_show_season_expired_dialog()
  theme_season_module:try_show_memo_expired_task_dialog(function()
    if is_null(self.game_obj) then
      return
    end
    self:_refresh()
  end)
end

return M
