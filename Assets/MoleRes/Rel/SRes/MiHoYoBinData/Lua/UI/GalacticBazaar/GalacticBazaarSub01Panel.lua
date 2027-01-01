local M = G.Class("GalacticBazaarSub01Panel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/GalacticBazaar/GalacticBazaarSub01Panel"
end

function M:on_create()
  base.on_create(self)
  self.mission_tip = nil
  self:_add_btn_listener()
  self._anim_pos_table = {
    self._anim_pos01,
    self._anim_pos03,
    self._anim_pos05,
    self._anim_pos04,
    self._anim_pos02,
    self._anim_pos07,
    self._anim_pos06
  }
  self._ui_state_pos_table = {
    self._ui_state_pos01,
    self._ui_state_pos03,
    self._ui_state_pos05,
    self._ui_state_pos04,
    self._ui_state_pos02,
    self._ui_state_pos07,
    self._ui_state_pos06
  }
  self._get_gift = false
  self._daily_mission_panels = {}
  self._daily_mission_inited = false
  self._refresh_missions_id = {}
  self:_add_ui_listener()
  self._curr_fresh_mission = {}
  self._mission_total = 0
  self._mission_completed = 0
  self._is_finishing_startup_stage = false
  self._daily_stage_entered = false
  local reward_cfg = galactic_bazaar_module:get_startup_reward_cfg(1)
  UIUtil.set_image(self._trans_gift_icon, reward_cfg.iconpath, self:get_load_proxy())
end

function M:on_enable()
  base.on_enable(self)
  self._cfg = self:get_extra_data()
  self._tween = DOTween.Sequence()
  self._get_gift = self._daily_stage_entered or self:_is_all_startup_rewards_taken()
  if self._get_gift then
    self._ui_state_safearea:SetState(1)
    self:_refresh_daily_missions()
  else
    self._ui_state_safearea:SetState(0)
    self:_refresh_missions_status()
  end
  self:_refresh_desc()
end

function M:on_disable()
  if self.mission_tip then
    self.mission_tip:change_state(EUIState.Hide)
  end
  if self._tween then
    self._tween:Kill(false)
    self._tween = nil
  end
  if self._is_finishing_startup_stage then
    self:_enter_daily_stage()
  end
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnBazzarDailyTaskChanged, pack(self, M._refresh_daily_missions))
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_get_all_startup_reward_cfg_ids()
  if self._all_startup_reward_cfg_ids then
    return self._all_startup_reward_cfg_ids
  end
  local ids = {}
  for key, cfg in pairs(ExcelDataUtil.get_table(typeof(BMarketStartUpRewardCfg)) or {}) do
    table.insert(ids, cfg and cfg.id or key)
  end
  self._all_startup_reward_cfg_ids = ids
  return ids
end

function M:_is_all_startup_rewards_taken(extra_taken_reward_cfg_id)
  local all_ids = self:_get_all_startup_reward_cfg_ids()
  if #all_ids <= 0 then
    return false
  end
  local taken_map = {}
  for _, reward_cfg_id in ipairs(list_to_table(CsSceneActivityModuleUtil.GetBazzarTakenStartupRewardIdList()) or {}) do
    taken_map[reward_cfg_id] = true
  end
  if extra_taken_reward_cfg_id and 0 < extra_taken_reward_cfg_id then
    taken_map[extra_taken_reward_cfg_id] = true
  end
  for _, cfg_id in ipairs(all_ids) do
    if not taken_map[cfg_id] then
      return false
    end
  end
  return true
end

function M:_get_startup_reward_cfg_by_need_task_count(need_task_count)
  if not need_task_count or need_task_count <= 0 then
    return nil
  end
  self._startup_reward_cfg_by_need_task_count = self._startup_reward_cfg_by_need_task_count or {}
  local cached_cfg = self._startup_reward_cfg_by_need_task_count[need_task_count]
  if cached_cfg ~= nil then
    return cached_cfg or nil
  end
  local target_cfg
  local cfg_table = ExcelDataUtil.get_table(typeof(BMarketStartUpRewardCfg)) or {}
  for _, cfg in pairs(cfg_table) do
    local cfg_need_task_count = cfg.needTaskCount or cfg.needtaskcount
    if cfg_need_task_count == need_task_count then
      target_cfg = cfg
      break
    end
  end
  target_cfg = target_cfg or galactic_bazaar_module:get_startup_reward_cfg(need_task_count)
  self._startup_reward_cfg_by_need_task_count[need_task_count] = target_cfg or false
  return target_cfg
end

function M:_refresh_missions_status()
  local tmp_startup_missions = galactic_bazaar_module:get_startup_tasks()
  local new_completed_startup_tasks = galactic_bazaar_module:get_new_completed_startup_task()
  local AllIsCompleted = true
  self._mission_completed = 0
  self._mission_total = 0
  if not new_completed_startup_tasks or next(new_completed_startup_tasks) == nil then
    self._is_fresh_status = false
    for k, v in pairs(tmp_startup_missions) do
      self._mission_total = self._mission_total + 1
      local state = self._ui_state_pos_table[k]
      if state and v.IsCompleted == true then
        state:SetState(1)
        self._mission_completed = self._mission_completed + 1
      else
        AllIsCompleted = false
      end
    end
  else
    self._is_fresh_status = false
    for k, v in pairs(tmp_startup_missions) do
      self._mission_total = self._mission_total + 1
      local state = self._ui_state_pos_table[k]
      local new_completed = new_completed_startup_tasks[k]
      if new_completed then
        self._is_fresh_status = true
        self._curr_fresh_mission[k] = true
      elseif v.IsCompleted then
        state:SetState(1)
      else
        state:SetState(0)
      end
      table.insert(self._refresh_missions_id, k)
      if v.IsCompleted == true then
        self._mission_completed = self._mission_completed + 1
      else
        AllIsCompleted = false
      end
    end
  end
  if self._clone_point and self._clone_point_parent then
    self._clone_point_panels = self._clone_point_panels or {}
    self._clone_point_panel_by_reward_cfg_id = self._clone_point_panel_by_reward_cfg_id or {}
    if #self._clone_point_panels == 0 then
      local idx = 1
      local clone_count = self._mission_total - 1
      if clone_count and 0 < clone_count then
        for i = 1, clone_count do
          local go = UIUtil.load_prefab_set_parent(self._clone_point, self._clone_point_parent)
          local reward_cfg = self:_get_startup_reward_cfg_by_need_task_count(i)
          local panel = self:add_panel("UI/GalacticBazaar/GalacticBazaarSub01Point", go, {
            cfg = reward_cfg,
            on_receive = function(reward_cfg_id)
              self:_take_startup_point_reward(i, reward_cfg_id)
            end,
            status = 2
          })
          self._clone_point_panels[idx] = panel
          if reward_cfg and reward_cfg.id then
            self._clone_point_panel_by_reward_cfg_id[reward_cfg.id] = panel
          end
          idx = idx + 1
        end
      end
      if self._clone_point_end then
        local reward_cfg_end = self:_get_startup_reward_cfg_by_need_task_count(self._mission_total)
        local panel_end = self:add_panel("UI/GalacticBazaar/GalacticBazaarSub01Point", self._clone_point_end, {
          cfg = reward_cfg_end,
          on_receive = function(reward_cfg_id)
            self:_take_startup_point_reward(self._mission_total, reward_cfg_id)
          end,
          status = 2
        })
        self._clone_point_panels[idx] = panel_end
        if reward_cfg_end and reward_cfg_end.id then
          self._clone_point_panel_by_reward_cfg_id[reward_cfg_end.id] = panel_end
        end
      end
    end
  end
  local completed_task_count = CsSceneActivityModuleUtil.GetBazzarStartupCompletedTaskCount() or 0
  local taken_reward_config_id_list = list_to_table(CsSceneActivityModuleUtil.GetBazzarTakenStartupRewardIdList()) or {}
  local cnt = 0
  for _ in pairs(self._curr_fresh_mission) do
    cnt = cnt + 1
  end
  local shown = self._mission_completed - cnt
  for i, panel in ipairs(self._clone_point_panels) do
    if not self._is_fresh_status then
      if completed_task_count >= i then
        panel:SetState(1)
      else
        panel:SetState(2)
      end
    elseif shown <= 0 then
      panel:SetState(2)
    elseif i < shown then
      panel:SetState(1)
    elseif i == shown then
      if shown > self._mission_total then
        panel:SetState(1)
      elseif self._is_fresh_status then
        panel:SetState(1)
      else
        panel:SetState(0)
      end
    else
      panel:SetState(2)
    end
  end
  for _, reward_cfg_id in ipairs(taken_reward_config_id_list) do
    local panel = self._clone_point_panel_by_reward_cfg_id and self._clone_point_panel_by_reward_cfg_id[reward_cfg_id]
    if panel then
      panel:SetState(3)
    end
  end
  local ratio
  if shown <= 0 then
    ratio = 0
  elseif shown >= self._mission_total or 1 >= self._mission_total then
    ratio = 1
  else
    ratio = (shown - 1) / (self._mission_total - 1)
  end
  self._slider_missionstate.value = ratio
  UIUtil.set_text_by_id(self._text_missionstate, "GalacticBazaarSub01Panel_text_FrontDesc_8", TextMapFormatUtil.FormatInteger(shown), TextMapFormatUtil.FormatInteger(self._mission_total))
  self._all_completed = AllIsCompleted
  self:_refresh_mission_progress_state()
  if self._is_fresh_status then
    self._tween = DOTween.Sequence()
    self._tween:Append(UIUtil.dt_to_anim(0, 1, 1, nil, function()
      self:_open_mission_panel()
    end))
  end
  self:_try_finish_startup_stage()
end

function M:_refresh_daily_missions()
  if not self._get_gift then
    return
  end
  self._all_completed = true
  self:_refresh_mission_progress_state()
  for k, v in pairs(self._ui_state_pos_table) do
    v:SetState(1)
  end
  local daily_task_list = CsSceneActivityModuleUtil.GetBazzarDailyTaskList()
  local daily_tasks = list_to_table(daily_task_list)
  if not daily_tasks or #daily_tasks == 0 then
    return
  end
  for i, task in ipairs(daily_tasks) do
    local panel = self._daily_mission_panels[i]
    if not panel then
      local go = UIUtil.load_prefab_set_parent(self._trans_daily_missionstate, self._trans_daily_missionstate_parent)
      panel = self:add_panel("UI/GalacticBazaar/GalacticBazaarSub01DailyMissionItem", go)
      self._daily_mission_panels[i] = panel
    end
    panel:set_data(task)
  end
  self._daily_mission_inited = true
end

function M:_refresh_mission_progress_state()
  local last_point_reached = false
  if self._clone_point_panels and #self._clone_point_panels > 0 then
    local last_point_panel = self._clone_point_panels[#self._clone_point_panels]
    if last_point_panel and last_point_panel.can_receive then
      last_point_reached = last_point_panel:can_receive()
    end
  end
  local can_receive_final = self._all_completed and last_point_reached
  self._ui_state_missiong_progress:SetState(can_receive_final and 1 or 0)
  UIUtil.set_active(self._trans_btn_check, not can_receive_final)
  UIUtil.set_active(self._trans_btn_receive, can_receive_final)
  self._receive_reddot:ShowRedPoint(can_receive_final and red_point_module.point_style_type.strong_rp or red_point_module.point_style_type.none)
end

function M:_try_finish_startup_stage(extra_taken_reward_cfg_id)
  if self._get_gift or self._is_finishing_startup_stage then
    return
  end
  if self:_is_all_startup_rewards_taken(extra_taken_reward_cfg_id) then
    self._is_finishing_startup_stage = true
    self._get_gift = true
    self:_play_startup_finish_anim()
  end
end

function M:_open_mission_panel()
  _, self.mission_tip = UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarMissionTip", {sub01panel = self})
end

function M:_open_map_dialog()
  UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarMapDialog")
end

function M:fresh_slider_and_icons()
  if not self._curr_fresh_mission then
    return
  end
  local cnt = 0
  for _ in pairs(self._curr_fresh_mission) do
    cnt = cnt + 1
  end
  if cnt ~= 0 then
    if self._tween then
      self._tween = nil
    end
    
    local function pos(m)
      if m <= 1 then
        return 0
      end
      if m >= self._mission_total or 1 >= self._mission_total then
        return 1
      end
      return (m - 1) / (self._mission_total - 1)
    end
    
    self._tween = DOTween.Sequence()
    self._tween:AppendInterval(0.75)
    local tmp_index = 1
    for k, v in pairs(self._curr_fresh_mission) do
      local curr_mission = self._mission_completed - cnt + tmp_index
      tmp_index = tmp_index + 1
      self._tween:Append(UIUtil.dt_to_anim(pos(curr_mission - 1), pos(curr_mission), 0.5, function(value)
        self._slider_missionstate.value = value
      end, function()
        self._anim_pos_table[k]:SetTrigger("trans")
        self._clone_point_panels[curr_mission]:SetState(0)
        UIUtil.set_text_by_id(self._text_missionstate, "GalacticBazaarSub01Panel_text_FrontDesc_8", TextMapFormatUtil.FormatInteger(curr_mission), TextMapFormatUtil.FormatInteger(self._mission_total))
        self:_refresh_mission_progress_state()
      end))
    end
    if self._all_completed then
      self._tween:Append(UIUtil.dt_to_anim(0, 1, 0, nil, function()
        self:_refresh_mission_progress_state()
      end))
    end
    self._tween:Append(UIUtil.dt_to_anim(0, 0, 0, nil, function()
      self._tween = nil
    end))
  end
  self._curr_fresh_mission = {}
end

function M:_play_startup_finish_anim()
  self._tween = DOTween.Sequence()
  self._tween:Append(UIUtil.dt_to_anim(0, 1, 0.75, nil, function()
    _, self.FistTimeTip = UIManagerInstance:open("UI/GalacticBazaar/GalacticBazaarFinishFistTimeTip")
  end))
  self._tween:Append(UIUtil.dt_to_anim(0, 1, 2, nil, function()
    self:_close_finish_tip()
  end))
  self._tween:Append(UIUtil.dt_to_anim(0, 1, 0.75, nil, function()
    self:_enter_daily_stage()
  end))
end

function M:_close_finish_tip()
  local tip = self.FistTimeTip
  self.FistTimeTip = nil
  if tip and tip:get_state_machine_enable() then
    tip:change_state(EUIState.Hide)
  end
end

function M:_enter_daily_stage()
  if self._daily_stage_entered then
    return
  end
  self._daily_stage_entered = true
  self._get_gift = true
  self:_close_finish_tip()
  self._ui_state_safearea:SetState(1)
  if not_null(self._anim_safearea) then
    self._anim_safearea:SetTrigger("trans")
  end
  self:_refresh_daily_missions()
  self:_refresh_desc()
  lua_event_module:send_event(lua_event_module.event_type.on_galactic_bazaar_startup_stage_finished)
end

function M:_refresh_desc()
  if not self._cfg then
    return
  end
  if self._get_gift then
    UIUtil.set_text(self._text_mainname, self._cfg.changetitle)
    UIUtil.set_text(self._text_mainnamedes, self._cfg.changetext)
  else
    UIUtil.set_text(self._text_mainname, self._cfg.title)
    UIUtil.set_text(self._text_mainnamedes, self._cfg.text)
  end
end

function M:_take_startup_point_reward(reward_index, reward_cfg_id)
  if not reward_index or reward_index <= 0 then
    return
  end
  CsSceneActivityModuleUtil.BazzarStartupRewardTakeReq(reward_index, function(rsp)
    if not rsp or rsp.Retcode ~= 0 then
      return
    end
    local rsp_reward_cfg_id = rsp.RewardConfigId or rsp.rewardConfigId or rsp.rewardconfigid or reward_cfg_id or 0
    local panel
    if rsp_reward_cfg_id and 0 < rsp_reward_cfg_id then
      panel = self._clone_point_panel_by_reward_cfg_id and self._clone_point_panel_by_reward_cfg_id[rsp_reward_cfg_id]
    end
    panel = panel or self._clone_point_panels and self._clone_point_panels[reward_index]
    if panel then
      panel:SetState(3)
    end
    galactic_bazaar_module:mark_startup_point_reward_taken(rsp_reward_cfg_id)
    lua_event_module:send_event(lua_event_module.event_type.on_galactic_new_startup_task_completed_state_changed)
    self:_refresh_mission_progress_state()
    self:_try_finish_startup_stage(rsp_reward_cfg_id)
  end)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_check, pack(self, M._open_mission_panel))
  self:bind_callback(self._btn_receive, pack(self, M._open_mission_panel))
  self:bind_callback(self._btn_map, pack(self, M._open_map_dialog))
end

function M:_add_ui_listener()
end

return M
