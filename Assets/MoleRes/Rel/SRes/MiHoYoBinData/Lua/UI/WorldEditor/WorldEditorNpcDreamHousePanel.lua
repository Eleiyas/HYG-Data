local M = G.Class("WorldEditorNpcDreamHousePanel", G.UIPanel)
local base = G.UIPanel
local detail_panel_cls = "UI/MiYouZhu/MiYouZhuFurnitureEditDetailPanel"
local score_tip_cls = "UI/MiYouZhu/MiYouZhuEditScore"
local three_star_level = 3
local delivery_state = {normal = 0, first_three_star = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/WorldEditor/NpcDreamHousePanel"
  self._is_first_enable = true
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
  self._detail_panel = self:add_panel(detail_panel_cls, self._trans_detail_panel)
  self._top_score_panel = self:add_panel(score_tip_cls, self._trans_top_score)
end

function M:on_enable()
  base.on_enable(self)
  self.order = CsMiTaiModuleUtil.curOrder
  self._last_edit_star = self:_get_current_edit_star()
  if self._is_first_enable then
    self:_init_child_panels()
    self._is_first_enable = false
  end
  self:refresh_ui()
end

function M:_init_child_panels()
  self:active_detail_panel()
  self._detail_panel:refresh(self.order)
  self._top_score_panel:show_top_score()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self._on_furniture_changed_merged, self._on_furniture_changed_ctrl = FuncMergeUtil.new(pack(self, M._on_furniture_changed), {same_frame = true, leading = false})
  self:add_evt_listener(EventID.WorldEdit.LuaUI.LimboOrInventoryUpdated, self._on_furniture_changed_merged)
end

function M:unregister_events()
  if self._on_furniture_changed_ctrl then
    self._on_furniture_changed_ctrl:dispose()
    self._on_furniture_changed_ctrl = nil
    self._on_furniture_changed_merged = nil
  end
  base.unregister_events(self)
end

function M:bind_callbacks()
  self:bind_callback(self._btn_confirm_delivery, pack(self, M.on_submit_clicked))
  self:bind_callback(self._btn_more, pack(self, M.on_more_clicked))
  self:bind_callback(self._btn_help, pack(self, M._on_help_clicked))
  self:bind_callback(self._btn_empty, pack(self, M._on_empty_clicked))
end

function M:on_more_clicked()
  self._animator_detail_panel.enabled = true
  local is_folded
  if self._state_list.CurState ~= 0 then
    self._state_list:SetState(0)
    self._detail_panel:refresh(self.order)
    is_folded = false
  else
    self._state_list:SetState(1)
    is_folded = true
  end
  if self._detail_panel._focus_sm then
    self._detail_panel._focus_sm:refresh()
  end
end

function M:_on_help_clicked()
  if self._btn_empty.gameObject.activeSelf then
    self:_on_empty_clicked()
    return
  end
  self:_refresh_recommend_tips("select")
end

function M:_on_empty_clicked()
  self:_refresh_recommend_tips("unselect")
end

function M:active_detail_panel()
  if self._detail_panel then
    self._animator_detail_panel.enabled = true
    self._state_list:SetState(0)
  end
end

function M:refresh_ui(furniture_list)
  if self._detail_panel.is_active then
    self._detail_panel:refresh(self.order)
  end
  self:_refresh_recommend_tips("in", furniture_list)
  local can_submit = self:_refresh_problem_indicators(furniture_list)
  self:_refresh_submit_animation(furniture_list, can_submit)
end

function M:_on_furniture_changed()
  if not self.is_active then
    return
  end
  local furniture_list = dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.sceneEntities)
  self:refresh_ui(furniture_list)
end

function M:on_submit_clicked()
  local can_submit, is_too_much, blocking_furns, missing_essentials = self:_check_design_problems()
  if can_submit then
    self:_submit_edit()
    return
  end
  local problem_descs = {}
  if missing_essentials then
    table.insert(problem_descs, UIUtil.get_text_by_id("NpcHouse_Order_Problem_MissingEssentials"))
  end
  if blocking_furns and blocking_furns.Count > 0 then
    table.insert(problem_descs, UIUtil.get_text_by_id("NpcHouse_Order_Problem_EntranceBlocked"))
  end
  if is_too_much then
    table.insert(problem_descs, UIUtil.get_text_by_id("NpcHouse_Order_Problem_TooManyItems"))
  end
  local info_start = UIUtil.get_text_by_id("NpcHouse_Order_SubmitConfirm_Start") or ""
  local info_end = UIUtil.get_text_by_id("NpcHouse_Order_SubmitConfirm_Error") or ""
  local problem_text = table.concat(problem_descs, "\n")
  local info
  if 0 < #problem_descs then
    info = string.format([[
%s
%s
%s]], info_start, problem_text, info_end)
  end
  local popup = UIUtil.get_confirm_popup()
  popup:set_only_cancel(true)
  popup:set_texts(info, nil, UIUtil.get_text_by_id("Common_Cancel"), UIUtil.get_text_by_id("NpcHouse_Order_SubmitConfirm_Title"))
  popup:show()
end

function M:_set_delivery_state(state)
  if is_null(self._animator_todo) then
    return
  end
  self._animator_todo:ResetTrigger("normal")
  self._animator_todo:ResetTrigger("firstthreestar")
  self._animator_todo.enabled = true
  if state == delivery_state.first_three_star then
    self._animator_todo:SetTrigger("firstthreestar")
  else
    self._animator_todo:SetTrigger("normal")
  end
end

function M:_get_current_edit_star(furniture_list)
  if is_null(self.order) then
    return 0
  end
  furniture_list = furniture_list or dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.sceneEntities)
  local score = CsMiTaiModuleUtil.CalculateFurnitureScore(self.order, furniture_list)
  return npc_house_order_module:get_star_count_by_score(self.order.OrderCfgId, score)
end

function M:_refresh_submit_animation(furniture_list, can_submit)
  local current_star = self:_get_current_edit_star(furniture_list)
  if can_submit == nil then
    can_submit = select(1, self:_check_design_problems(furniture_list))
  end
  local is_first_three_star = not is_null(self.order) and can_submit and self.order.HistoryMaxStar < three_star_level and current_star >= three_star_level
  local state = is_first_three_star and delivery_state.first_three_star or delivery_state.normal
  self:_set_delivery_state(state)
end

function M:_submit_edit()
  if world_editor_module:try_block_npc_house_decor_with_tip() then
    return
  end
  npc_house_order_module:set_submit_order(self.order)
  world_editor_module:exit_world_editor(true, false, false)
end

function M:_refresh_recommend_tips(anim_trigger, furniture_list)
  local recommend_tips = npc_house_order_module:get_order_score_tips(self.order, furniture_list)
  local is_active = self._btn_help.gameObject.activeSelf
  if anim_trigger == "in" then
    UIUtil.set_active(self._btn_help, recommend_tips)
    UIUtil.set_active(self._btn_empty, false)
    if not is_active and self._btn_help.gameObject.activeSelf then
      self._animator_help.enabled = true
      self._animator_help:SetTrigger(anim_trigger)
    end
    UIUtil.set_text_by_id(self._txt_help, "PASSER_BY_PROMPT")
  else
    if not is_active then
      return
    end
    self._animator_help.enabled = true
    if anim_trigger == "select" then
      UIUtil.set_text(self._txt_help, recommend_tips)
      UIUtil.set_active(self._btn_empty, true)
      self._animator_help:SetTrigger(anim_trigger)
    else
      UIUtil.set_text_by_id(self._txt_help, "PASSER_BY_PROMPT")
      UIUtil.set_active(self._btn_empty, false)
      self._animator_help:SetTrigger(anim_trigger)
    end
  end
end

function M:_refresh_problem_indicators(furniture_list)
  local can_submit, is_too_much, blocking_furns, missing_essentials = self:_check_design_problems(furniture_list)
  local has_blocking = blocking_furns and blocking_furns.Count > 0
  if has_blocking then
    if not self._is_blocking_tip_shown then
      UIUtil.show_tips_by_text_id("NpcHouse_Order_Problem_EntranceBlocked")
      self._is_blocking_tip_shown = true
    end
    if self._is_too_much_tip_shown and not is_too_much then
      self._is_too_much_tip_shown = false
    end
    return can_submit
  end
  if is_too_much and not self._is_too_much_tip_shown then
    UIUtil.show_tips_by_text_id("NpcHouse_Order_Problem_TooManyItems")
  end
  self._is_blocking_tip_shown = false
  self._is_too_much_tip_shown = is_too_much
  return can_submit
end

function M:_check_design_problems(furniture_list)
  furniture_list = furniture_list or dic_to_list_table(RuntimeWorldEditor.Current.eicEntityEditHandler.sceneEntities)
  local overall_satisfied, _, _ = npc_house_order_module:check_order_condition_by_runtime_furniture_list(self.order, furniture_list)
  local blocking_furns = CsGameplayUtilitiesUtil.GetFurnitureBlockingEntrance()
  local door_blocked = blocking_furns and blocking_furns.Count > 0
  local walkable_percentage = CsGameplayUtilitiesUtil.CalculateCurrentSceneWalkableAreaPercentage()
  local min_walkable_percentage = GameplayUtilities.MiTai.GetMinWalkableAreaPercentage()
  local is_too_much_floor_furniture = walkable_percentage < min_walkable_percentage
  local can_submit = overall_satisfied and not door_blocked and not is_too_much_floor_furniture
  local missing_essentials = not overall_satisfied
  return can_submit, is_too_much_floor_furniture, blocking_furns, missing_essentials
end

function M:reset_enable_state()
  if self._detail_panel then
    self._detail_panel:set_show_optional(false)
  end
  self._is_blocking_tip_shown = false
  self._is_too_much_tip_shown = false
  self._is_first_enable = true
  self:set_animator_enable(true)
end

function M:set_animator_enable(enable)
  self._animator_detail_panel.enabled = enable
  if enable then
    self._animator_detail_panel:Rebind()
  end
  self._animator_help.enabled = enable
  self._animator_todo.enabled = enable
  self._top_score_panel:set_animator_enable(enable)
end

function M:replay_open_anim()
  if not is_null(self._state_list) then
    self._state_list:SetState(self._state_list.CurState)
  end
end

function M:is_steady_shown()
  local sm = self._state_machine
  if is_null(sm) then
    return self.is_active
  end
  local target = sm._target_state
  return sm._cur_state == EUIState.Show and (target == nil or target == EUIState.Show)
end

function M:is_order_list_expanded()
  return not is_null(self._state_list) and self._state_list.CurState == 0
end

function M:get_focus_machine()
  if is_null(self._detail_panel) then
    return nil
  end
  return self._detail_panel:get_focus_machine()
end

return M
