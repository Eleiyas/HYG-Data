local M = G.Class("MemoNodeItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._height = 0
  self._node_data = nil
  self._is_select = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self._height = self.rect_trans.rect.height
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_select, pack(self, M.on_btn_select_click))
end

function M:on_btn_select_click()
  if self._is_select then
    return
  end
  self:_apply_select()
  lua_event_module:send_event(lua_event_module.event_type.memo_page_node_item_click, self, self._node_data)
end

function M:_apply_select()
  if self._node_data.source_type == tracking_module.data_source_type.task then
    if task_module:get_task_red_point_state(self._node_data.source_id) then
      task_module:set_task_red_point_state(self._node_data.source_id)
    end
  elseif not red_point_module:is_recorded_with_id(red_point_module.red_point_type.npc_event, self._node_data.source_id) then
    red_point_module:record_with_id(red_point_module.red_point_type.npc_event, self._node_data.source_id)
  end
  memo_module:set_tab_select_info(self._node_data.tab_type, self._node_data.category_id, self._node_data.group_id, self._node_data.index)
  self:_refresh_new()
end

function M:refresh(node_data)
  self._is_select = false
  self._node_data = node_data
  local is_hide = is_null(node_data)
  self:set_active(not is_hide)
  if is_hide then
    return false
  end
  self:_refresh_ui()
  if memo_module:check_node_is_select(self._node_data.tab_type, self._node_data.category_id, self._node_data.group_id, self._node_data.index) then
    self:_apply_select()
  end
  self:refresh_select()
  return true
end

function M:refresh_select()
  if is_null(self._node_data) then
    self._is_select = false
    return
  end
  self._is_select = memo_module:check_node_is_select(self._node_data.tab_type, self._node_data.category_id, self._node_data.group_id, self._node_data.index)
  self._btn_select:SetSelect(self._is_select)
end

function M:_refresh_ui()
  if self._node_data.is_crossing_day then
    self._ui_state_group_icon:SetState(0)
  elseif 0 < self._node_data.end_time then
    self._ui_state_group_icon:SetState(1)
  else
    self._ui_state_group_icon:SetState(2)
  end
  local lock_state = tracking_module:get_tracking_lock_state(self._node_data.tracking_data)
  local title_state = 0
  if lock_state == tracking_module.tracking_lock_state.none then
    if not is_null(self._node_data.scene_info) and string.is_valid(self._node_data.scene_info:GetSceneTitle()) then
      title_state = 1
      UIUtil.set_text(self._txt_scene_name, self._node_data.scene_info:GetSceneTitle())
    end
  elseif lock_state == tracking_module.tracking_lock_state.freeze then
    title_state = 3
    UIUtil.set_text(self._txt_back_tips, self._node_data.freeze_brief_title)
  else
    title_state = 2
  end
  self._ui_state_group_title:SetState(title_state)
  self:_refresh_new()
  self:_refresh_style()
  self:refresh_tracking_ui(true)
  self:_refresh_award_bubble()
  UIUtil.set_text(self._txt_title, self._node_data.title)
end

function M:_refresh_new()
  local is_new = false
  if self._node_data.source_type == tracking_module.data_source_type.task then
    is_new = task_module:get_task_red_point_state(self._node_data.source_id)
  else
    is_new = not red_point_module:is_recorded_with_id(red_point_module.red_point_type.npc_event, self._node_data.source_id)
  end
  if is_new then
    self._red_point_new:ShowRedPoint(RedPointType.NewRp)
  else
    self._red_point_new:ShowRedPoint(RedPointType.None)
  end
end

function M:_refresh_style()
  self._ui_state_group_style:SetState(tracking_module:get_tracking_point_style(tracking_module.track_type.memo, self._node_data.source_type, self._node_data.source_id))
end

function M:refresh_tracking_ui(is_new_data)
  if is_new_data then
    self._node_data.is_tracking = tracking_module:is_tracking_by_track_type(tracking_module.track_type.memo, self._node_data.source_type, self._node_data.source_id)
  end
  UIUtil.set_active(self._obj_track_title, task_module:task_is_ongoing(self._node_data.source_id) and self._node_data.is_tracking)
end

function M:get_pos()
  return self.trans:GetPosition()
end

function M:get_height()
  return self._height
end

function M:_refresh_award_bubble()
  if is_null(self._img_bubble) then
    return
  end
  local icon_path = ""
  if self._node_data.is_favor then
    icon_path = "UISprite/Load/Item/10326_favorbox_s"
  elseif self._node_data.is_show_award_tips_bubble then
    local award_cfg_dic = ExcelDataUtil.get_table(typeof(BRandomPoolCfg))
    local award_cfgs = list_to_table(award_cfg_dic[self._node_data.reward_id] or {})
    if 0 < #award_cfgs then
      local cfg = award_cfgs[1]
      local id = 0
      if cfg.policy == 1 then
        id = 0 < cfg.rewarddisplay and cfg.rewarddisplay or cfg.configid
      elseif cfg.policy == 2 and 0 < cfg.rewarddisplay then
        id = cfg.rewarddisplay
      end
      if id <= 0 then
        id = 10310
      end
      icon_path = item_module:get_item_icon(id)
    end
  end
  local is_show = (self._node_data.is_favor or self._node_data.is_show_award_tips_bubble) and string.is_valid(icon_path)
  UIUtil.set_active(self._obj_bubble, is_show)
  if is_show then
    UIUtil.set_image(self._img_bubble, icon_path, self:get_load_proxy())
  end
end

return M
