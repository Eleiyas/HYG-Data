local M = G.Class("GalacticBazaarBulletinTaskItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:set_data(task_data)
  self:set_active(task_data ~= nil)
  if task_data == nil then
    return
  end
  self._task_id = task_data.TaskId
  self._can_get_reward = task_data.IsCompleted and task_data.TakeRewardTime == 0
  local task_cfg = galactic_bazaar_module:get_market_task_cfg(task_data.TaskId)
  if task_cfg == nil then
    return
  end
  self:_set_text_by_id(self._txt_task_name, task_cfg.taskdescription, task_cfg.textid1, task_cfg.textid2)
  local tracker_id = task_cfg.trackerid
  local tracker_data = CsTrackerModuleUtil.GetTrackerDataByCfgId(tracker_id)
  local num_str = ""
  if tracker_data ~= nil then
    local goal_str = TextMapFormatUtil.FormatInteger(tracker_data.Condition.GoalCount)
    if task_data.IsCompleted or task_data.TakeRewardTime > 0 then
      num_str = "(" .. goal_str .. "/" .. goal_str .. ")"
    else
      num_str = "(" .. TextMapFormatUtil.FormatInteger(tracker_data.Condition.TriggerCount) .. "/" .. goal_str .. ")"
    end
  end
  UIUtil.set_text(self._txt_num, num_str)
  if task_data.TakeRewardTime > 0 then
    self._state_group:SetState(2)
    self._btn_get.interactable = false
  elseif task_data.IsCompleted then
    self._state_group:SetState(1)
    self._btn_get.interactable = true
  else
    self._state_group:SetState(0)
  end
  self._reward_item_cls = item_module:init_item_cls(self._trans_item, item_module.quality_ui_type.def)
  local reward_cfg = galactic_bazaar_module:get_random_pool_cfg(task_data.RewardId)
  if reward_cfg[1] == nil then
    return
  end
  self:bind_callback(self._reward_item_cls.btn, function()
    item_module:open_item_info_dialog(reward_cfg[1].configid, reward_cfg[1].num)
  end)
  item_module:set_item_cls(self._reward_item_cls, reward_cfg[1].configid, reward_cfg[1].num, self.holder:get_load_proxy())
end

function M:register_events()
  base.register_events(self)
end

function M:_on_btn_get_click()
  if self._can_get_reward then
    CsSceneActivityModuleUtil.BazzarDailyTaskTakeRewardReq(self._task_id)
  end
end

function M:bind_callbacks()
  self:bind_callback(self._btn_get, pack(self, M._on_btn_get_click))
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
