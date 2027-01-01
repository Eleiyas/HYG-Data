mi_tai_score_module = mi_tai_score_module or {}

function mi_tai_score_module:add_event()
  mi_tai_score_module:remove_event()
  self._events = {}
  self._events[EventID.MiTaiEvaluateCameraShow] = pack(self, mi_tai_score_module.show_result_performance_camera_show)
  self._events[EventID.ShowMiTaiEvaluateResultPage] = pack(self, mi_tai_score_module.show_result_page)
  self._events[EventID.OpenMiTaiRatingScorePage] = pack(self, mi_tai_score_module.open_rating_score_page)
  self._events[EventID.BuildMiTaiEvaluateResultData] = pack(self, mi_tai_score_module._on_commit_evaluate)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
end

function mi_tai_score_module:remove_event()
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function mi_tai_score_module:_on_commit_evaluate(result)
  if result and result.Retcode == 0 then
    self:build_evaluate_data(CsMiTaiModuleUtil.mostRecentScore, CsMiTaiModuleUtil.historyMaxScore, result.CommitScore, result.HistoryMaxScore)
  end
end

function mi_tai_score_module:show_result_page()
  UIManagerInstance:open("UI/MiTaiScore/MiTaiResultPage")
end

function mi_tai_score_module:open_rating_score_page()
  local room_list = self._pending_rating_score_room_list
  if room_list == nil then
    Logger.LogError("[MiTaiScoreMain] 没有可用于打开评分界面的房间截图")
    return
  end
  self._pending_rating_score_room_list = nil
  UIManagerInstance:open("UI/MiTaiScore/MiTaiRatingScoreMainPage", {
    room_list = room_list,
    total_score = CsMiTaiModuleUtil.tryEvaluationScore,
    total_evaluation = self.evaluate_data and self.evaluate_data.total_evaluation or "",
    evaluate_data = self.evaluate_data
  })
end

function mi_tai_score_module:commit_score_and_show_rating_result(guid)
  if self._is_committing_rating_score then
    return
  end
  self._is_committing_rating_score = true
  CsMiTaiModuleUtil.CommitPlayerHomeScore(function(result)
    self._is_committing_rating_score = false
    if result == nil or result.Retcode ~= 0 then
      Logger.LogError("[MiTaiScoreMain] 提交评分失败")
      CsPlayerVisitModuleUtil.WorldTempCloseVisitReq(player_visit_module.world_temp_close_visit_reason.calc_score, true)
      return
    end
    if guid then
      UIManagerInstance:close(guid, true)
    end
    UIManagerInstance:open("UI/Performance/BlankPage")
    EntityUtil.hide_or_show_all_avatar(false, 0.1, true)
    CsBlackScreenManagerUtil.ShowBlackScreen(0.1, Color.black, function()
      self:capture_rating_score_rooms(function(room_list)
        if room_list == nil then
          EventCenter.Broadcast(EventID.LuaCloseBlank, nil)
          CsBlackScreenManagerUtil.HideBlackScreen(0)
          EntityUtil.hide_or_show_all_avatar(true, 0.1, true)
          CsPlayerVisitModuleUtil.WorldTempCloseVisitReq(player_visit_module.world_temp_close_visit_reason.calc_score, true)
          return
        end
        self._pending_rating_score_room_list = room_list
        self:show_result_performance()
      end)
    end)
  end)
end

function mi_tai_score_module:capture_rating_score_rooms(callback)
  if self._is_capturing_rating_score_rooms then
    return
  end
  self._is_capturing_rating_score_rooms = true
  local original_lod_bias = QualitySettings.lodBias
  QualitySettings.lodBias = 5
  GameplayUtilities_MiTai.CaptureRatingScoreRoomScreenshots(function(success, room_texture_map)
    QualitySettings.lodBias = original_lod_bias
    self._is_capturing_rating_score_rooms = false
    if not success or is_null(room_texture_map) then
      CsCoroutineManagerUtil.InvokeNextFrame(function()
        self:_destroy_rating_score_room_textures(room_texture_map)
        if callback then
          callback(nil)
        end
        Logger.LogError("[MiTaiScoreMain] 房间截图失败，无法打开评分结算界面")
      end)
      return
    end
    if callback then
      callback(self:_build_rating_score_room_list(room_texture_map))
    end
  end)
end

function mi_tai_score_module:_build_rating_score_room_list(room_texture_map)
  local room_list = {}
  for region_id, texture in pairs(room_texture_map) do
    local room_size = GameplayUtilities_MiTai.GetRatingScoreRoomSize(region_id)
    local room_score = CsMiTaiModuleUtil.GetRoomEvaluateResult(region_id)
    local room_name = GameplayUtilities_MiTai.GetRatingScoreRoomName(region_id)
    if not string.is_valid(room_name) then
      room_name = UIUtil.get_text_by_id("WorldEditor_Room_DefaultName", #room_list + 1)
    end
    table.insert(room_list, {
      region_id = region_id,
      texture = texture,
      room_width = room_size.x,
      room_height = room_size.y,
      room_name = room_name,
      score = room_score and room_score.score or 0,
      highest_evaluation = CsMiTaiModuleUtil.GetRoomHighestPriorityEvaluation(region_id),
      lowest_evaluation = CsMiTaiModuleUtil.GetRoomLowestPriorityEvaluation(region_id)
    })
  end
  table.sort(room_list, function(left, right)
    return left.region_id < right.region_id
  end)
  return room_list
end

function mi_tai_score_module:release_rating_score_room_textures(room_list)
  if room_list == nil then
    return
  end
  for _, room_data in ipairs(room_list) do
    if not is_null(room_data.texture) then
      GameObject.Destroy(room_data.texture)
      room_data.texture = nil
    end
  end
end

function mi_tai_score_module:_destroy_rating_score_room_textures(room_texture_map)
  if is_null(room_texture_map) then
    return
  end
  for _, texture in pairs(room_texture_map) do
    if not is_null(texture) then
      GameObject.Destroy(texture)
    end
  end
end

function mi_tai_score_module:show_result_performance_camera_show(type)
  if self.score_cam_ctrl then
    if type == 1 then
      self.score_cam_ctrl:SwitchToShow()
    elseif type == 2 then
      self.score_cam_ctrl:SwitchToResult()
    end
  end
end

function mi_tai_score_module:show_result_performance()
  CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
    error_type = "mitai_score",
    error_info = "mitai_score_performance_step_1"
  })
  EntityUtil.hide_or_show_all_avatar(false, 0.1, true)
  self.evaluate_npc = EntityUtil.create_virtual_npc(self.evaluate_npc_id, nil, nil, nil, nil, true)
  if self.evaluate_npc ~= 0 then
    self:_init_cam_root(function(succeeded)
      if self.score_cam_ctrl then
        self.score_cam_ctrl:RegisterStreamingAnchor()
      end
      CsBlackScreenManagerUtil.HideBlackScreen(0.15)
      CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
        error_type = "mitai_score",
        error_info = "mitai_score_performance_step_2"
      })
      if succeeded then
        self:start_to_score_result_camera()
        if self.score_cam_ctrl then
          self.score_cam_ctrl:SwitchToWalk()
        end
        CsUIUtil.MiTaiEvaluateResultShow(self.evaluate_npc, function(finish)
          CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
            error_type = "mitai_score",
            error_info = "mitai_score_performance_step_3" .. tostring(finish)
          })
          if finish then
            CsBlackScreenManagerUtil.StartBlackScreen(0.2, 0.4, 0.2, function()
              CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
                error_type = "mitai_score",
                error_info = "mitai_score_performance_step_4"
              })
              if self.score_cam_ctrl then
                self.score_cam_ctrl:SwitchToStand()
              end
              local succ, pos = self:_get_empty_pos()
              CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
                error_type = "mitai_score",
                error_info = "mitai_score_performance_step_5" .. tostring(succ)
              })
              if succ then
                EntityUtil.stop_avavar_move(self.evaluate_npc)
                EntityUtil.set_entity_position_by_guid(self.evaluate_npc, pos.x, pos.y, pos.z)
                self.cam_look:LookAt(self.cam_target)
                self.cam_look:SetLocalEulerAnglesX(0)
                self.cam_look:SetLocalEulerAnglesZ(0)
                local target_quaternion = self.cam_look.rotation
                EntityUtil.set_entity_rotation_by_guid(self.evaluate_npc, target_quaternion.x, target_quaternion.y, target_quaternion.z, target_quaternion.w)
                CsBuriedPointReportManagerUtil.ReportActionFromLuaTable(BuriedPointReportActionEnum.error_report, "ErrorReport", {
                  error_type = "mitai_score",
                  error_info = "mitai_score_performance_step_6"
                })
                CsPerformanceManagerUtil.ShowPerformance(3001180001, function()
                  self:result_performance_end()
                end, self.evaluate_npc)
              else
                self:result_performance_end()
              end
            end)
          else
            self:result_performance_end()
          end
        end)
      else
        self:result_performance_end()
      end
    end)
  end
end

function mi_tai_score_module:_get_empty_pos()
  local succ, pos = GameSceneUtility.TryGetEmptyPos2X2()
  if not succ then
    succ, pos = GameSceneUtility.TryGetEmptyPos()
  end
  return succ, pos
end

function mi_tai_score_module:result_performance_end()
  self:exit_score_result_camera()
  if self.evaluate_npc ~= 0 then
    EntityUtil.destroy_entity_by_guid(self.evaluate_npc)
  end
  if self.score_cam_ctrl then
    self.score_cam_ctrl:UnregisterStreamingAnchor()
  end
  self.evaluate_npc = 0
  if self._pending_rating_score_room_list then
    self:release_rating_score_room_textures(self._pending_rating_score_room_list)
    self._pending_rating_score_room_list = nil
  end
  EventCenter.Broadcast(EventID.LuaCloseBlank, nil)
  CsPlayerVisitModuleUtil.WorldTempCloseVisitReq(player_visit_module.world_temp_close_visit_reason.calc_score, true)
  EntityUtil.hide_or_show_all_avatar(true, 0.1, true)
end

return mi_tai_score_module
