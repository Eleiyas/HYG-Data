local M = G.Class("GalacticBazaarDancingPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._action_item_cls = "UI/GalacticBazaar/GalacticBazaarDancingActionItem"
  self._player_item_cls = "UI/GalacticBazaar/GalacticBazaarDancingPlayerItem"
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
  self._callback = nil
  
  function self._action_dispatcher(input)
    if self._callback then
      self._callback(input)
    end
  end
  
  self._action_items = {
    pc = {},
    mobile = {}
  }
  self._player_items = {}
  self._action_item_pool = {
    pool = {},
    active = {}
  }
  self._trans_player_list = {
    [1] = self._trans_player_1,
    [2] = self._trans_player_2,
    [3] = self._trans_player_3,
    [4] = self._trans_player_4
  }
  self._point_states = {
    [1] = self._point_1_state,
    [2] = self._point_2_state,
    [3] = self._point_3_state
  }
  for _, point in pairs(self._point_states) do
    point:SetState(1)
  end
  self._cur_count_down = 0
end

function M:on_enable()
  base.on_enable(self)
  self._id_to_btn = {}
  self._player_uid_to_cls = {}
  UIUtil.set_active(self._txt_popu, false)
  UIUtil.set_text(self._txt_rank, "1")
  UIUtil.set_text(self._txt_score, "0")
  self:_set_player_score()
  self._cur_count_down = galactic_bazaar_module.pre_count_down
  self._max_count_down = galactic_bazaar_module.pre_count_down
  self:_refresh_count_down_slider(self._cur_count_down)
end

function M:on_disable()
  base.on_disable(self)
  for _, item in pairs(self._trans_player_list) do
    UIUtil.set_active(item, false)
  end
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._popu_timer then
    self._popu_timer = self._popu_timer - deltaTime
    if self._popu_timer <= 0 then
      self._popu_timer = nil
      self:_hide_popu()
    end
  end
  if not_null(self._cur_count_down) and 0 < self._cur_count_down then
    local count = self._cur_count_down - deltaTime
    if count < 0 then
      count = 0
    end
    self:_refresh_count_down_slider(count)
  end
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.SceneActivity.OnGalacticBazaarDancingPopu, function(txt)
    self:_show_popu(txt)
  end)
  self:add_evt_listener(EventID.SceneActivity.OnSceneActivityDanceCompetitionScoreChange, function(context)
    self:_refresh_score(context)
  end)
  self:add_evt_listener(EventID.SceneActivity.OnSceneActivityDanceComboChange, function(context)
    self:_refresh_combo(context)
  end)
  self:add_evt_listener(EventID.SceneActivity.OnSceneActivityDancePointChange, function(count)
    self:_refresh_point(count)
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_round_close)
  self:bind_input_and_fun(ActionType.Act.A, function()
    if self._callback then
      self._callback(1)
      if InputManagerIns.is_touch() then
        self._id_to_btn[1]:DoStateTransition(1)
      elseif #self._id_to_btn > 0 then
        self._id_to_btn[1]:SetState(0)
      end
    end
    CsCoroutineManagerUtil.InvokeAfterFrames(10, function()
      if InputManagerIns.is_touch() then
        self._id_to_btn[1]:DoStateTransition(0)
      elseif #self._id_to_btn > 0 then
        self._id_to_btn[1]:SetState(1)
      end
    end)
  end)
  self:bind_input_and_fun(ActionType.Act.W, function()
    if self._callback then
      self._callback(2)
      if InputManagerIns.is_touch() then
        self._id_to_btn[2]:DoStateTransition(1)
      elseif #self._id_to_btn > 0 then
        self._id_to_btn[2]:SetState(0)
      end
    end
    CsCoroutineManagerUtil.InvokeAfterFrames(10, function()
      if InputManagerIns.is_touch() then
        self._id_to_btn[2]:DoStateTransition(0)
      elseif #self._id_to_btn > 0 then
        self._id_to_btn[2]:SetState(1)
      end
    end)
  end)
  self:bind_input_and_fun(ActionType.Act.D, function()
    if self._callback then
      self._callback(3)
      if InputManagerIns.is_touch() then
        self._id_to_btn[3]:DoStateTransition(1)
      elseif #self._id_to_btn > 0 then
        self._id_to_btn[3]:SetState(0)
      end
    end
    CsCoroutineManagerUtil.InvokeAfterFrames(10, function()
      if InputManagerIns.is_touch() then
        self._id_to_btn[3]:DoStateTransition(0)
      elseif #self._id_to_btn > 0 then
        self._id_to_btn[3]:SetState(1)
      end
    end)
  end)
end

function M:refresh_view(callback)
  UIUtil.set_active(self._trans_score, galactic_bazaar_module.is_show_score)
  self._callback = callback
  self._max_count_down = galactic_bazaar_module.pre_count_down or 0
  self:_refresh_count_down_slider(self._max_count_down)
  self:_set_action()
end

function M:_set_action()
  local action_list = galactic_bazaar_module:get_dancing_action_list()
  self._is_touch = InputManagerIns.is_touch()
  local mode = self._is_touch and "mobile" or "pc"
  local trans_list = self._is_touch and {
    self._trans_mob_left,
    self._trans_mob_up,
    self._trans_mob_right
  } or {
    self._trans_pc_left,
    self._trans_pc_up,
    self._trans_pc_right
  }
  self._platform_state:SetState(self._is_touch and 1 or 0)
  self._id_to_btn = {}
  for cached_mode, items in pairs(self._action_items) do
    for _, item in pairs(items) do
      item:set_active(cached_mode == mode)
    end
  end
  local items = self._action_items[mode]
  for index, cfg in ipairs(action_list) do
    local item = items[index]
    if not item then
      item = self:add_panel(self._action_item_cls, trans_list[index])
      items[index] = item
      item:set_data(cfg, self._action_dispatcher)
    else
      item._cfg = cfg
      if not_null(item._action_state) then
        item._action_state:SetState(cfg.uistate)
      end
    end
    item:set_active(true)
    local btn = item:get_btn()
    self._id_to_btn[cfg.id] = btn
    if not self._is_touch then
      btn:SetState(1)
    end
  end
end

function M:_set_player_score()
  galactic_bazaar_module:dance_activity_dancing_player_list()
  if galactic_bazaar_module.dancing_person_list == nil then
    galactic_bazaar_module.dancing_person_list = {}
  end
  local players_by_slot = {}
  for _, player_info in ipairs(galactic_bazaar_module.dancing_person_list) do
    local index = CsSceneActivityModuleUtil.GetPlayerLocationIndex(player_info.PlayerUid)
    if index and 1 <= index and index <= 4 and not is_null(self._trans_player_list[index]) then
      players_by_slot[index] = player_info
    else
      Logger.LogError("GalacticBazaarDancingPanel invalid player slot, uid=" .. tostring(player_info.PlayerUid) .. ", slot=" .. tostring(index))
    end
  end
  for index, player_trans in pairs(self._trans_player_list) do
    local item = self._player_items[index]
    if not item then
      item = self:add_panel(self._player_item_cls, player_trans)
      self._player_items[index] = item
    end
    UIUtil.set_active(player_trans, true)
    local player_info = players_by_slot[index]
    item:set_data(player_info)
    if player_info then
      self._player_uid_to_cls[player_info.PlayerUid] = item
    end
  end
end

function M:_refresh_score(context)
  local item = self._player_uid_to_cls[context.playerId]
  if item then
    item:refresh_score(context)
  end
end

function M:_refresh_combo(context)
  local item = self._player_uid_to_cls[context.playerId]
  if item then
    item:refresh_combos(context)
  end
end

function M:_show_popu(txt)
  UIUtil.set_active(self._txt_popu, true)
  UIUtil.set_text(self._txt_popu, txt)
  self._popu_timer = 1.5
end

function M:_refresh_count_down_slider(count)
  self._cur_count_down = count
  if count <= 0 then
    UIUtil.set_active(self._count_down_slider, false)
    UIUtil.set_active(self._trans_btn_tips, false)
    return
  end
  UIUtil.set_active(self._count_down_slider, true)
  UIUtil.set_active(self._trans_btn_tips, true)
  self._count_down_slider.maxValue = self._max_count_down
  self._count_down_slider.minValue = 0
  self._count_down_slider.value = self._cur_count_down
end

function M:_refresh_point(count)
  UIUtil.set_active(self._trans_points, 0 <= count)
  if count < 1 then
    for _, point in pairs(self._point_states) do
      point:SetState(1)
    end
    return
  end
  for index, point in pairs(self._point_states) do
    if index <= count then
      point:SetState(0)
    else
      point:SetState(1)
    end
  end
end

function M:_show_appraise(appraise)
  UIUtil.set_active(self._txt_appraise, true)
  UIUtil.set_text(self._txt_appraise, appraise)
  self._appraise_timer = 1
end

function M:_hide_popu()
  UIUtil.set_active(self._txt_popu, false)
  UIUtil.set_text(self._txt_popu, "")
end

function M:_hide_appraise()
  UIUtil.set_active(self._txt_appraise, false)
  UIUtil.set_text(self._txt_appraise, "")
end

function M:_add_btn_listener()
end

return M
