local M = G.Class("MemoHUDConditionItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._item_ids = nil
  self._index = -1
  self.condition = nil
  self.condition_info = nil
  self.condition_is_empty = false
  self._is_finish = false
  self._cur_plan = 0
  self._is_change_ui = false
  self._is_select = false
  self._cur_jump_info = nil
  self._is_expired = false
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  if self:is_play_anim() then
    self.binder:StopAnimation(true)
  end
  base.on_disable(self)
end

function M:refresh(condition_info, is_or, index, is_expired)
  self._index = index
  self._is_expired = is_expired
  self._is_select = false
  self.condition_is_empty = is_null(condition_info) or not is_null(condition_info.node_infos) or is_null(condition_info.node) or condition_info.node.isEmpty
  self:set_active(not self.condition_is_empty)
  self.condition_info = condition_info
  self._cur_jump_info = nil
  if self.condition_is_empty then
    return
  end
  if not_null(condition_info.node) and not condition_info:IsFinish() then
    self._cur_jump_info = condition_info:GetTrackingJumpInfo()
  end
  self:_refresh_ui(condition_info)
  self:_refresh_or_ui(is_or)
end

function M:refresh_left_icon(node_num)
  if node_num <= 1 then
    self._ui_state_group_left_icon:SetState(0)
  else
    self._ui_state_group_left_icon:SetState(1)
  end
end

function M:_refresh_ui(condition_info)
  local node = condition_info.node
  if is_null(node) then
    return
  end
  self:refresh_cfg_ui(node)
  self:refresh_plan()
end

function M:refresh_cfg_ui(node)
  if is_null(node) then
    return
  end
  self:_set_txt_des()
  local icon_id = node.itemId
  if icon_id <= 0 then
    icon_id = self.condition_info:GetTrackingItemId()
  end
  local is_show_icon = node.isShowIcon and 0 < icon_id
  if not is_null(self._ui_pos_tool) then
    if is_show_icon then
      self._ui_pos_tool:SetPosDataByIndex(0)
    else
      self._ui_pos_tool:SetPosDataByIndex(1)
    end
  end
  if not is_null(self._img_icon) then
    if is_show_icon then
      item_module:set_item_icon(self._img_icon, icon_id, nil, nil, self:get_load_proxy())
    end
    UIUtil.set_active(self._img_icon, is_show_icon)
  end
end

function M:refresh_plan()
  local is_change = false
  if self.condition_is_empty then
    return is_change
  end
  local node = self.condition_info.node
  if is_null(node) then
    return is_change
  end
  local plan_str = ""
  self._is_finish = self.condition_info:IsFinish()
  local cur_num = self.condition_info.triggerCount
  local max_num = self.condition_info.targetCount
  is_change = self._cur_plan ~= cur_num
  self._cur_plan = cur_num
  if node.isShowPlan and not self._is_change_ui then
    plan_str = node.planStr_l10n:ToString()
    if not string.is_valid(plan_str) then
      plan_str = "(%s/%s)"
    end
    plan_str = string.format(plan_str, math.min(cur_num, max_num), max_num)
  end
  self:_set_txt_panel(plan_str)
  return is_change
end

function M:play_finish_anim(call_back)
  if not self:is_need_play_finish_anim() then
    return
  end
  if not self.game_obj.activeInHierarchy then
    return
  end
  self:_set_animator_trigger("completed", function()
    if self:is_need_play_finish_anim() then
      self.condition_info.isPlayFinishAnim = false
      self:_set_animator_trigger("normal")
    end
    if call_back then
      call_back()
    end
  end)
end

function M:play_anim_by_name(anim_name, call_back)
  if not self.game_obj.activeInHierarchy then
    return
  end
  self:_set_animator_trigger(anim_name, function()
    self:_set_animator_trigger("normal")
    if call_back then
      call_back()
    end
  end)
end

function M:_set_animator_trigger(trigger_name, call_back)
  if not_null(self._animator_helper) and string.is_valid(trigger_name) then
    self._animator_helper:SetTriggerWithCallback(trigger_name, call_back, false)
  end
end

function M:is_finish()
  return self._is_finish
end

function M:is_need_play_finish_anim()
  if is_null(self.condition_info) then
    return false
  end
  return self.condition_info.isPlayFinishAnim
end

function M:_set_txt_panel(plan_str)
  self._is_select = false
  if self.holder.get_select_index then
    self._is_select = self.holder:get_select_index() == -1 or self._index - 1 == self.holder:get_select_index()
  end
  local ui_state = 0
  local size = 52
  local is_lock = false
  if self._is_finish then
    ui_state = 1
    plan_str = ""
  elseif self._is_expired then
    ui_state = 4
  else
    local is_in_self_or_public_world = player_module:is_local_player_scene_owner() or level_module:is_cur_public_scene()
    if self.condition_info:OnlyInSelfWorld() and not is_in_self_or_public_world then
      plan_str = ""
      ui_state = 3
      is_lock = true
    elseif self._is_select then
      size = 104
      ui_state = 2
    end
  end
  if not is_null(self._ui_size_adapt_des) then
    self._ui_size_adapt_des:SetHeightMaxSize(size)
    self._ui_size_adapt_des:Refresh()
  end
  self:_set_txt_des(plan_str, is_lock)
  self._ui_state_group_condition:SetState(ui_state)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self.rect_trans)
  if self._is_select then
    self:_refresh_select_ui_state()
  end
end

function M:refresh_tracking_state()
  if not self._is_select then
    return
  end
  self:_refresh_select_ui_state()
end

function M:_refresh_select_ui_state()
  if not_null(self._ui_state_group_tracking) then
    local has_tracking_target = self.holder:has_tracking_target()
    if has_tracking_target then
      self._ui_state_group_tracking:SetState(0)
    else
      self._ui_state_group_tracking:SetState(1)
    end
  end
end

function M:_set_txt_des(plan, is_lock)
  if self.condition_is_empty then
    return
  end
  local node = self.condition_info.node
  if is_null(node) then
    return
  end
  local des = ""
  if not is_null(node.conditionDes_l10n) then
    des = node.conditionDes_l10n:ToString()
  elseif not_null(self.condition_info.desc) then
    des = self.condition_info:desc()
  end
  if is_lock then
    des = string.format("%s%s", UIUtil.get_text_by_id("Visit_Memo_Tips4"), des)
  end
  local has_num_str = ""
  local is_show_bag_has_num = node.isShowBagHasNum
  if is_show_bag_has_num then
    if self._is_select then
      has_num_str = string.format(" <sprite name=Img_Task_TextBag>%s", self.condition_info.bagHaveCount)
    else
      has_num_str = string.format(" <sprite name=Img_Task_TextBag_NoSelect>%s", self.condition_info.bagHaveCount)
    end
  end
  if string.is_valid(plan) then
    plan = string.format("%s%s", plan, has_num_str)
  else
    plan = has_num_str
  end
  if not_null(self._ui_size_adapt_des) then
    if string.is_valid(des) then
      des = TextMapUtils.LayoutTextFilter(des)
      des = TextMapTagUtil.HandleTextMapTag(des)
      if not CsLocalizationManagerUtil.IsNull() then
        des = TextMapUtils.ApplyGenderTag(des, CsLocalizationManagerUtil.GenderPreference)
      end
      des = TextMapUtils.RestoreCommaPlaceholder(des)
    end
    des = self._txt_des:GetTextToFitSize(des, "... ", plan, self._ui_size_adapt_des:GetMaxSizeX(), self._ui_size_adapt_des:GetMaxSizeY())
  end
  if self._is_select and not_null(self._cur_jump_info) then
    if string.is_valid(has_num_str) then
      des = string.gsub(des, has_num_str, "")
    end
    des = string.format("<u>%s</u>", des)
    des = des .. has_num_str
  end
  UIUtil.set_text(self._txt_des, des)
  if not_null(self._txt_des_add) then
    UIUtil.set_text(self._txt_des_add, des)
  end
end

function M:_refresh_or_ui(is_or)
  if is_null(self._ui_state_group_or) then
    return
  end
  local ui_state = 0
  if is_or then
    ui_state = 1
  end
  self._ui_state_group_or:SetState(ui_state)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self.rect_trans)
end

function M:get_height()
  if is_null(self.condition_info) or self.condition_is_empty then
    return 0
  end
  return self.rect_trans:GetHeight()
end

function M:get_btn()
  return self._btn_click
end

function M:jump_to()
  if not self._is_select or is_null(self._cur_jump_info) then
    return
  end
  if self._cur_jump_info.jumpSourceType == tracking_module.data_source_type.recipe then
    local item_id = self._cur_jump_info.jumpParam
    if not recipe_module:recipe_is_learn(item_id) then
      local tips_id = ""
      if back_bag_module:get_item_num(item_id) > 0 then
        tips_id = "Memo_DIYCardInBag"
      else
        tips_id = "Memo_NoDIYCard"
      end
      EventCenter.Broadcast(EventID.LuaShowTips, UIUtil.get_text_by_id(tips_id))
      return
    end
  end
  self._cur_jump_info:Invoke()
end

return M
