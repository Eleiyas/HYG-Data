local M = G.Class("PlayerVisitPerRecordPanel", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  if not is_null(self._btn_edit) then
    self:bind_callback(self._btn_edit, function()
      if self.holder.guide_board_guid then
        local guide_board_guid = self.holder.guide_board_guid
        if not is_null(self.holder) then
          self.holder:close_self()
        end
        UIManagerInstance:open("UI/RoadSignPage/RoadSignPage", guide_board_guid)
      else
        Logger.Log("guide_board_guid 为 null")
      end
    end)
  end
  self._visit_record_permission_pools = {
    visit_permission_dropdownitem_pool = {
      pool = {},
      active = {}
    },
    visit_record_item_pool = {
      pool = {},
      active = {}
    }
  }
  self:bind_callback(self._tog_setting, function(is_on)
    if not is_on then
      return
    end
    self:_refresh_tab(0)
  end)
  self:bind_callback(self._tog_visit, function(is_on)
    if not is_on then
      return
    end
    self:_refresh_tab(1)
    self._red_point_visit:ShowRedPoint(red_point_module.point_style_type.none)
  end)
  self:bind_callback(self._btn_npc, function()
    UIManagerInstance:open("UI/CommonUI/CommonNpcSelectDialog", {
      title_key = "Station_OptiNeighbor_Title",
      button_state = 2,
      npc_list = player_visit_module:get_settled_npc_list(),
      current_npc_id = CsMainLandStationModuleUtil.GetStationServiceNpc(),
      on_confirm = function(npc_id)
        if npc_id ~= CsMainLandStationModuleUtil.GetStationServiceNpc() then
          CsMainLandStationModuleUtil.SetStationServiceNpc(npc_id)
        end
      end,
      on_cancel = function()
        CsMainLandStationModuleUtil.SetStationServiceNpc(0)
      end
    })
  end)
end

function M:on_enable()
  base.on_enable(self)
  if not is_null(self._btn_edit) then
    UIUtil.set_active(self._btn_edit, false)
  end
end

function M:on_disable()
  self:_clear_red_point()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnStationServiceNpcChanged, pack(self, self._refresh_npc))
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:refresh_ui()
  if is_null(self._txt_total_count) or is_null(self._txt_today_count) then
    Logger.LogWarning("PlayerVisitPerRecordPanel: refresh_ui - UI components are null")
    return
  end
  if CsPlayerVisitModuleUtil then
    local total_count = CsPlayerVisitModuleUtil.GetHistoryVisitCount()
    UIUtil.set_text(self._txt_total_count, UIUtil.get_text_by_id("PlayerVisitPage_Total_8") .. tostring(total_count))
    local today_count = CsPlayerVisitModuleUtil.GetDailyVisitCount()
    UIUtil.set_text(self._txt_today_count, UIUtil.get_text_by_id("PlayerVisitPage_Today_5") .. tostring(today_count))
    UIUtil.set_text(self._txt_like_count, CsPlayerVisitModuleUtil.LikeCount)
  end
  if not player_visit_module then
    Logger.LogWarning("PlayerVisitPerRecordPanel: refresh_ui - player_visit_module is null")
    return
  end
  if is_null(self._trans_permission) or is_null(self._trans_permission_root) then
    Logger.LogWarning("PlayerVisitPerRecordPanel: refresh_ui - permission transforms are null")
  else
    player_visit_module:refresh_player_visit_permission(self, self._visit_record_permission_pools, self._trans_permission, self._trans_permission_root)
  end
  if is_null(self._trans_record) or is_null(self._trans_record_root) then
    Logger.LogWarning("PlayerVisitPerRecordPanel: refresh_ui - record transforms are null")
  else
    player_visit_module:refresh_visit_record_list(self, self._visit_record_permission_pools, self._trans_record, self._trans_record_root)
  end
  if table.count(player_visit_module:get_player_visit_list()) < 1 then
    UIUtil.set_active(self.holder._trans_empty, true)
  else
    UIUtil.set_active(self.holder._trans_empty, false)
  end
  UIUtil.set_toggle_ison(self._tog_setting, true)
  self:_refresh_tab(0)
  self:_refresh_npc()
  local red_point_state = red_point_util:get_player_visit_history_red_point_state()
  self._red_point_visit:ShowRedPoint(red_point_state)
end

function M:_clear_red_point()
  local record_infos = player_visit_module:get_player_visit_list()
  for _, v in pairs(record_infos) do
    if not red_point_module:is_recorded_with_id(red_point_module.red_point_type.player_new_visit_record, v.VisitTimestamp) then
      red_point_module:record_with_id(red_point_module.red_point_type.player_new_visit_record, v.VisitTimestamp)
    end
  end
end

function M:_refresh_tab(state)
  self._state_tab:SetState(state)
end

function M:_refresh_npc()
  local is_public = level_module:is_cur_public_scene()
  UIUtil.set_active(self._trans_npc, not is_public)
  if is_public then
    return
  end
  local is_upgrade_station = player_visit_module:is_upgrade_station()
  self._state_unlock_npc:SetState(is_upgrade_station and 0 or 1)
  if not is_upgrade_station then
    return
  end
  local npc_id = CsMainLandStationModuleUtil.GetStationServiceNpc()
  self._state_npc:SetState(npc_id == 0 and 0 or 1)
  if npc_id ~= 0 then
    local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), npc_id)
    if npc_cfg then
      UIUtil.set_text(self._txt_npc, npc_cfg.name)
      UIUtil.set_image(self._img_npc, npc_cfg.iconnamesmall, self:get_load_proxy())
    end
  end
end

return M
