local M = G.Class("MiTaiScorePage", G.UIWindow)
local base = G.UIWindow

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MiTaiScore/MiTaiEvaluateMainPage"
  self.config.type = EUIType.Page
  self.config.input_lock_type = input_lock_type.lock_all
  self._is_close = false
  self._wait_for_temp_close_count_down = false
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._is_close = false
  self._wait_for_temp_close_count_down = false
  self.cur_score = 0
  self.max_score = 0
  self.new_score = CsMiTaiModuleUtil.mostRecentScore
  self.new_max_score = CsMiTaiModuleUtil.historyMaxScore
  self:refresh()
  mi_tai_score_module:enter_scene()
  UIUtil.set_active(self._chat_bubble_obj, false)
  CsCoroutineManagerUtil.Invoke(1, function()
    if self.is_active then
      UIUtil.set_active(self._chat_bubble_obj, true)
    end
  end)
end

function M:on_disable()
  base.on_disable(self)
  self._wait_for_temp_close_count_down = false
  mi_tai_score_module:exit_scene()
end

function M:on_destroy()
  base.on_destroy(self)
  mi_tai_score_module:destroy_scene()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnWorldTempCloseVisitFailed, pack(self, M._on_world_temp_close_visit_failed))
  self:add_lua_listener(lua_event_module.event_type.on_world_temp_close_count_down, pack(self, M._on_world_temp_close_count_down))
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.Back, self._btn_close)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close_click))
  self:bind_callback(self._btn_score, pack(self, M._on_btn_score_click))
  self:bind_callback(self._btn_level, pack(self, M._on_btn_level_click))
  self:bind_callback(self._btn_info, pack(self, M._on_btn_info_click))
end

function M:_on_btn_level_click()
  UIManagerInstance:open("UI/MiTaiScore/HomeRatingPage")
end

function M:_on_btn_info_click()
  common_ui_module:show_introduction_dialog(common_ui_module.introduction_dialog_type.mitai_score)
end

function M:_on_btn_score_click()
  if CsMiTaiModuleUtil.dailyCommitScoreCount < CsMiTaiModuleUtil.MaxEvaluateTimes then
    if GameSceneUtility.IsCurrentScenePlayerHome() then
      self:_check_and_handle_world_temp_close_visit()
    elseif GameSceneUtility.CheckPlayerHousePathway() then
      local popup = UIUtil.get_confirm_popup()
      popup:set_texts(UIUtil.get_text_by_id("MiTai_Score_Evaluate_Jump_Scene_Tip"), UIUtil.get_text_by_id("MiTai_Score_Evaluate_Jump_Scene_Yes"), UIUtil.get_text_by_id("No"), nil)
      popup:set_callbacks(function()
        self:_check_and_handle_world_temp_close_visit()
      end)
      popup:show()
    else
      UIUtil.show_tips_by_text_id("MiTai_Score_Scene_Error_Tip")
    end
  else
    UIUtil.show_tips_by_text_id("MiTai_Score_Auth_Failed_Tip")
  end
end

function M:_check_and_handle_world_temp_close_visit()
  local tip_text = UIUtil.get_text_by_id("Visit_HouseClosed_Check")
  local reason = player_visit_module.world_temp_close_visit_reason.calc_score
  player_visit_module:check_and_handle_world_temp_close_visit(tip_text, reason, nil, function()
    self._wait_for_temp_close_count_down = true
  end)
end

function M:_on_world_temp_close_visit_failed()
  if not self._wait_for_temp_close_count_down then
    return
  end
  if CsPlayerVisitModuleUtil.GetWorldTempCloseVisitReason() ~= player_visit_module.world_temp_close_visit_reason.calc_score then
    return
  end
  self._wait_for_temp_close_count_down = false
end

function M:_on_world_temp_close_count_down()
  if not self._wait_for_temp_close_count_down then
    return
  end
  if CsPlayerVisitModuleUtil.GetWorldTempCloseVisitReason() ~= player_visit_module.world_temp_close_visit_reason.calc_score then
    return
  end
  self._wait_for_temp_close_count_down = false
  self:_request_evaluate()
end

function M:_request_evaluate()
  InputManagerIns:lock_input_while(1)
  local times = CsMiTaiModuleUtil.TryEvaluatePLayerHomeScore(function(result)
    if result and result.Retcode == 0 then
      if GameSceneUtility.IsCurrentScenePlayerHome() then
        if result.EvaluateScore == 0 then
          UIUtil.show_tips_by_text_id("MiTaiScore_Can_Not_Show_Performance_Tip")
          CsPlayerVisitModuleUtil.WorldTempCloseVisitReq(player_visit_module.world_temp_close_visit_reason.calc_score, true)
        else
          mi_tai_score_module:commit_score_and_show_rating_result()
        end
      else
        GameSceneUtility.JumpPlayerHouse()
      end
    end
  end)
  if times >= CsMiTaiModuleUtil.MaxEvaluateTimes then
    UIUtil.show_tips_by_text_id("MiTai_Score_Auth_Failed_Tip")
  end
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  mi_tai_score_module:pre_exit_scene()
  CsCoroutineManagerUtil.Invoke(0.5, function()
    UIManagerInstance:close(self.guid)
  end)
end

function M:refresh()
  local cur_score = self.new_score
  local cur_max_score = self.new_max_score
  UIUtil.set_text(self._txt_cur_score, TextMapFormatUtil.FormatInteger(cur_score))
  UIUtil.set_text(self._txt_highest_score, TextMapFormatUtil.FormatInteger(cur_max_score))
  local btn_text = UIUtil.get_text_by_id("MiTai_Score_Evaluate_Btn_Text")
  UIUtil.set_text(self._txt_evaluate, btn_text)
  self.cur_score = cur_score
  self.max_score = cur_max_score
  local level_cfg = mi_tai_score_module:get_score_level_cfg(self.max_score)
  local current_level = level_cfg and level_cfg.level or 0
  if level_cfg then
    UIUtil.set_text(self._txt_level_tile, level_cfg.des)
    UIUtil.set_text(self._txt_level_name, level_cfg.des)
  else
    UIUtil.set_text(self._txt_level_tile, "")
    UIUtil.set_text(self._txt_level_name, "")
  end
  UIUtil.set_text(self._txt_level, TextMapFormatUtil.FormatInteger(current_level))
  UIUtil.set_text(self._txt_level_title, TextMapFormatUtil.FormatInteger(current_level))
  local next_level_cfg = mi_tai_score_module:get_score_next_level_cfg(self.max_score)
  local is_max_level = level_cfg ~= nil and next_level_cfg ~= nil and level_cfg.level == next_level_cfg.level
  self._state_group_level:SetState(is_max_level and 1 or 0)
  if next_level_cfg and not is_max_level then
    UIUtil.set_text(self._txt_progress, string.format("%s/%s", TextMapFormatUtil.FormatInteger(self.max_score), TextMapFormatUtil.FormatInteger(next_level_cfg.score)))
    local progress = 0 < next_level_cfg.score and math.min(1, self.max_score / next_level_cfg.score) or 0
    self._progress_slider.value = progress
  else
    UIUtil.set_text_by_id(self._txt_progress, "MitaiScore_Progress_MaxChara")
    self._progress_slider.value = is_max_level and 1 or 0
  end
  local tip = UIUtil.get_text_by_id("MiTai_Score_Auth_NPC_Tip" .. tostring(math.random(1, 6)))
  UIUtil.set_text(self._txt_chat, tip)
end

return M
