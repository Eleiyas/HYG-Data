local item_v2_cls = item_module.item_v2_panel_cls_name
local M = G.Class("GalacticBazaarSub01DailyMissionItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._item_costneed_panel = nil
  self._item_get_panel = nil
end

function M:on_create()
  base.on_create(self)
  if not_null(self._obj_item_costneed) then
    self._item_costneed_panel = self:add_panel(item_v2_cls, self._obj_item_costneed)
  end
  if not_null(self._obj_item_get) then
    self._item_get_panel = self:add_panel(item_v2_cls, self._obj_item_get)
  end
  self:_add_ui_listener()
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:set_data(task_data)
  self._task_data = task_data
  if not task_data then
    UIUtil.set_active(self.trans, false)
    return
  end
  UIUtil.set_active(self.trans, true)
  self._task_id = task_data.TaskId
  self._can_get_reward = task_data.IsCompleted and task_data.TakeRewardTime == 0
  local task_cfg = galactic_bazaar_module:get_market_task_cfg(task_data.TaskId)
  if not task_cfg then
    UIUtil.set_active(self.trans, false)
    return
  end
  UIUtil.set_text_by_id(self._txt_title, "Bizarre_DailyTask_Title")
  self:_set_text_by_id(self._text_missiondesc, task_cfg.taskdescription, task_cfg.textid1, task_cfg.textid2)
  local tracker_id = task_cfg.trackerid
  local tracker_data = CsTrackerModuleUtil.GetTrackerDataByCfgId(tracker_id)
  local num_str = ""
  if tracker_data then
    local goal_str = TextMapFormatUtil.FormatInteger(tracker_data.Condition.GoalCount)
    if task_data.IsCompleted or task_data.TakeRewardTime > 0 then
      num_str = "<color=#bb7842>" .. goal_str .. "</color>/" .. goal_str
    else
      num_str = "<color=#bb7842>" .. TextMapFormatUtil.FormatInteger(tracker_data.Condition.TriggerCount) .. "</color>/" .. goal_str
    end
  end
  if self._txt_num then
    UIUtil.set_text(self._txt_num, num_str)
  end
  self:_apply_state()
  local reward_cfg = galactic_bazaar_module:get_random_pool_cfg(task_data.RewardId)
  if reward_cfg[1] == nil then
    return
  end
  local config_id = reward_cfg[1].configid
  local num = reward_cfg[1].num or 0
  self:_set_reward_item(self._item_costneed_panel, config_id, num)
  self:_set_reward_item(self._item_get_panel, config_id, num)
end

function M:_set_reward_item(item_panel, config_id, num)
  if not item_panel then
    return
  end
  item_panel:set_item_data(config_id)
  item_panel:set_num(num)
  item_panel:bind_item_info_btn(config_id)
end

function M:_add_ui_listener()
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_missionstate, pack(self, M._on_btn_missionstate_click))
end

function M:_apply_state()
  self:_refresh_claim_redpoint()
  local task_data = self._task_data
  if not task_data or not self._ui_state_btn_state then
    return
  end
  if task_data.TakeRewardTime > 0 then
    self._ui_state_btn_state:SetState(2)
    if self._btn_missionstate then
      self._btn_missionstate.interactable = false
    end
  elseif task_data.IsCompleted then
    self._ui_state_btn_state:SetState(1)
    if self._btn_missionstate then
      self._btn_missionstate.interactable = true
    end
  else
    self._ui_state_btn_state:SetState(0)
    if self._btn_missionstate then
      self._btn_missionstate.interactable = false
    end
  end
end

function M:_refresh_claim_redpoint()
  if is_null(self._redpoint) then
    return
  end
  if is_null(self._redpoint_cmpt) then
    if self._redpoint.ShowRedPoint ~= nil then
      self._redpoint_cmpt = self._redpoint
    else
      self._redpoint_cmpt = self._redpoint:GetComponent(typeof(MonoRedPointContainer))
    end
  end
  if is_null(self._redpoint_cmpt) then
    return
  end
  self._redpoint_cmpt:ShowRedPoint(self._can_get_reward and RedPointType.GiftRP or RedPointType.None)
end

function M:_on_btn_missionstate_click()
  if self._can_get_reward then
    CsSceneActivityModuleUtil.BazzarDailyTaskTakeRewardReq(self._task_id)
  end
end

function M:_set_text_by_id(txt, text_id, text_id_additional_1, text_id_additional_2)
  local text_additional_1, text_additional_2
  if text_id_additional_1 ~= nil and text_id_additional_1 ~= "" then
    text_additional_1 = UIUtil.get_text_by_id(text_id_additional_1)
  end
  if text_id_additional_2 ~= nil and text_id_additional_2 ~= "" then
    text_additional_2 = UIUtil.get_text_by_id(text_id_additional_2)
  end
  if text_additional_1 ~= nil and text_additional_2 ~= nil then
    UIUtil.set_text_by_id(txt, text_id, text_additional_1, text_additional_2)
  elseif text_additional_1 ~= nil then
    UIUtil.set_text_by_id(txt, text_id, text_additional_1)
  else
    UIUtil.set_text_by_id(txt, text_id)
  end
end

return M
