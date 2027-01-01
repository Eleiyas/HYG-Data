local M = G.Class("LucaEditDetailPanel", G.UIPanel)
local base = G.UIPanel
local UNLOCK_TIPS_TEXT_ID = {
  npc_unmet = "PlanetTreeLucaEditNewPage_txt_44",
  npc_met = "PlanetTreeLucaEditNewPage_txt_45",
  tree_level = "PlanetTreeLucaEditNewPage_txt_41",
  other_star = "PlanetTreeLucaEditNewPage_txt_43",
  season = "PlanetTreeLucaEditNewPage_txt_42"
}

function M:init()
  base.init(self)
  self._luca_id = 0
  self._video_playing_id = 0
  self._video_req_id = 0
end

function M:on_create()
  base.on_create(self)
  self:bind_callbacks()
end

function M:on_disable()
  self:_stop_video()
  base.on_disable(self)
end

function M:bind_callbacks()
  if not is_null(self._btn_equip) then
    self:bind_callback(self._btn_equip, pack(self, M._on_btn_equip_click))
  end
  if not is_null(self._btn_remove) then
    self:bind_callback(self._btn_remove, pack(self, M._on_btn_remove_click))
  end
  if not is_null(self._tog_track) then
    self:bind_callback(self._tog_track, pack(self, M._on_tog_track_changed))
  end
  if not is_null(self._btn_open_video) then
    self:bind_callback(self._btn_open_video, pack(self, M._on_btn_open_video_click))
  end
end

function M:get_luca_id()
  return self._luca_id
end

function M:refresh_unlock(luca_data)
  if luca_data == nil then
    self:set_active(false)
    return
  end
  self:set_active(true)
  self._luca_id = luca_data.id
  local cfg = luca_data.cfg
  UIUtil.set_text(self._txt_luca_type_name, luca_edit_module:get_effect_name(luca_data.effect_id))
  UIUtil.set_text(self._txt_luca_name, cfg.lucaname)
  UIUtil.set_text(self._txt_luca_desc, cfg.lucadescribe)
  self:_refresh_npc_info(cfg)
  self:_refresh_video(cfg)
  self:refresh_unlock_state()
end

function M:refresh_unlock_state()
  local state = luca_edit_module:get_detail_state(self._luca_id)
  self._state_group:SetState(state)
  if state == luca_edit_module.detail_state.not_in_bag then
    self:_refresh_track_toggle()
  end
end

function M:get_replaced_luca_id()
  local conflict_slot = luca_edit_module:get_editing_conflict_slot(self._luca_id)
  if conflict_slot == nil then
    return 0
  end
  return luca_edit_module:get_editing_slot(conflict_slot)
end

function M:_refresh_npc_info(cfg)
  local owner_id = cfg.lucaowner ~= nil and tonumber(cfg.lucaowner) or 0
  local is_npc_source = cfg.lucafromtype == luca_edit_module.from_type.npc and owner_id ~= 0
  UIUtil.set_active(self._trans_npc_info_group, is_npc_source)
  if not is_npc_source then
    return
  end
  UIUtil.set_text(self._txt_npc_info, cfg.lucanpcreview)
  local npc_cfg = npc_module:get_npc_cfg(owner_id)
  if npc_cfg ~= nil then
    UIUtil.set_image(self._img_npc_icon, npc_cfg.iconnamesmall, self:get_load_proxy())
  end
end

function M:_stop_video()
  self._video_req_id = self._video_req_id + 1
  if self._video_playing_id == 0 then
    return
  end
  CsVideoManagerUtil.Stop(self._video_playing_id)
  self._video_playing_id = 0
end

function M:_refresh_video(cfg)
  self:_stop_video()
  if cfg.lucapreviewvideo == nil or cfg.lucapreviewvideo == 0 then
    return
  end
  local req_id = self._video_req_id
  CsCoroutineManagerUtil.InvokeNextFrame(function()
    if req_id ~= self._video_req_id then
      return
    end
    self:_play_video(cfg.lucapreviewvideo)
  end)
end

function M:_play_video(video_cfg_id)
  local video_task = VideoTask()
  if video_task:InitByCfgId(video_cfg_id) then
    video_task.screenImage = self._img_video
    video_task.isLoop = true
    self._video_playing_id = CsVideoManagerUtil.Play(video_task)
  end
end

function M:_refresh_track_toggle()
  self._tog_track:SetIsOnWithoutNotify(CsLucaHeartModuleUtil.IsLucaHeartTracking(self._luca_id))
end

function M:_on_btn_equip_click()
  self.holder:on_luca_equip_click(self._luca_id)
end

function M:_on_btn_remove_click()
  self.holder:on_luca_remove_click(self._luca_id)
end

function M:_on_btn_open_video_click()
  luca_edit_module:open_check_luca_dialog(self._luca_id)
end

function M:_on_tog_track_changed(is_on)
  if not is_on then
    UIUtil.show_tips_by_text_id("PlanetTreeLucaEditNewPage_txt_27")
    CsLucaHeartModuleUtil.StopLucaHeartTracking(self._luca_id, true)
    return
  end
  local luca_id = self._luca_id
  CsLucaHeartModuleUtil.StartLucaHeartTracking(luca_id, true, function(started)
    if is_null(self._tog_track) or self._luca_id ~= luca_id then
      return
    end
    if started then
      UIUtil.show_tips_by_text_id("PlanetTreeLucaEditNewPage_txt_26")
    else
      self:_refresh_track_toggle()
    end
  end)
end

function M:refresh_lock(luca_data)
  if luca_data == nil then
    self:set_active(false)
    return
  end
  self:set_active(true)
  self._luca_id = luca_data.id
  local cfg = luca_data.cfg
  UIUtil.set_text(self._txt_luca_type_name, luca_edit_module:get_effect_name(luca_data.effect_id))
  UIUtil.set_text(self._txt_luca_name, cfg.lucaname)
  self:_refresh_lock_state(cfg)
end

function M:_refresh_lock_state(cfg)
  local state = luca_edit_module.lock_state
  local owner_id = cfg.lucaowner ~= nil and tonumber(cfg.lucaowner) or 0
  local is_npc_source = cfg.lucafromtype == luca_edit_module.from_type.npc and owner_id ~= 0
  local is_npc_met = false
  if is_npc_source then
    is_npc_met = CsCompanionStarModuleUtil.ExchangedContact(owner_id)
    self._lock_state_group:SetState(is_npc_met and state.npc_met or state.npc_unmet)
    local npc_cfg = npc_module:get_npc_cfg(owner_id)
    if npc_cfg ~= nil then
      UIUtil.set_image(self._img_npc_icon, npc_cfg.iconnamesmall, self:get_load_proxy())
    end
  else
    self._lock_state_group:SetState(state.not_npc)
  end
  UIUtil.set_text_by_id(self._txt_unlock_desc, cfg.lucaunlocktip)
  UIUtil.set_text(self._txt_unlock_btn_tips, self:_get_unlock_tips_text(cfg, is_npc_met))
end

function M:_get_unlock_tips_text(cfg, is_npc_met)
  local from_type = luca_edit_module.from_type
  if cfg.lucafromtype == from_type.npc then
    return UIUtil.get_text_by_id(is_npc_met and UNLOCK_TIPS_TEXT_ID.npc_met or UNLOCK_TIPS_TEXT_ID.npc_unmet)
  end
  if cfg.lucafromtype == from_type.tree_level then
    return UIUtil.get_text_by_id(UNLOCK_TIPS_TEXT_ID.tree_level, luca_edit_module:get_luca_unlock_level(cfg.lucaid))
  end
  if cfg.lucafromtype == from_type.other_star then
    return UIUtil.get_text_by_id(UNLOCK_TIPS_TEXT_ID.other_star)
  end
  if cfg.lucafromtype == from_type.season then
    return UIUtil.get_text_by_id(UNLOCK_TIPS_TEXT_ID.season)
  end
  Logger.LogWarning("[LucaEdit] unknown lucafromtype: " .. tostring(cfg.lucafromtype) .. " lucaid=" .. tostring(cfg.lucaid))
  return ""
end

return M
