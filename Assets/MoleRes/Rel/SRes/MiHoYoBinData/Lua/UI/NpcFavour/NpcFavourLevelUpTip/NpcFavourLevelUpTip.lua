local M = G.Class("NpcFavourLevelUpTip", G.UIWindow)
local base = G.UIWindow
local AnimTrigger = {
  Unlock = "unlock",
  MissionTodo = "missiontodo",
  Both1 = "both_1",
  Both2 = "both_2",
  Out = "out"
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/NpcFavour/NpcFavourLevelUpTip"
  self.config.type = EUIType.Tip
  self.config.handle_input = true
  self.config.player_ctrl_cfg = {
    ctrl_cfg = {
      move = false,
      camera = false,
      ability = false
    },
    ui_cfg = {
      player_ctrl = true,
      ability = true,
      tip = true
    }
  }
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._has_shown_level_up = false
  self._level_up_npc_id = 0
  self:_refresh()
end

function M:on_disable()
  base.on_disable(self)
  EntityUtil.set_player_move(true)
  self._is_waiting_both2_click = false
  self._is_anim_playing = false
  if self._has_shown_level_up and self._level_up_npc_id == 1010 and not CsTutorialManagerUtil.IsNull() then
    CsTutorialManagerUtil.TriggerTutorialTrackingPoint(TutorialTrackingPoint.Blueprint_YunguoLevelUp)
  end
end

function M:on_close()
  local extra_data = self:get_extra_data()
  local favour_data = extra_data and extra_data.level_up_data
  base.on_close(self)
  UIIdleDetectManagerIns:finish_favour_presentation(favour_data)
end

function M:on_destroy()
  local extra_data = self:get_extra_data()
  local favour_data = extra_data and extra_data.level_up_data
  base.on_destroy(self)
  EntityUtil.set_player_move(true)
  UIIdleDetectManagerIns:finish_favour_presentation(favour_data)
end

function M:update(deltaTime)
  if self.is_active then
    LayoutRebuilder.ForceRebuildLayoutImmediate(self._content_trans)
  end
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._bg_btn, pack(self, M._on_bg_btn_click))
  self:bind_callback(self._btn_goto, pack(self, M._on_goto_btn_click))
  self:bind_callback(self._btn_hide, pack(self, M._play_close_anim))
end

function M:_on_bg_btn_click()
  if self._is_anim_playing then
    return
  end
  if self._is_waiting_both2_click then
    self._is_waiting_both2_click = false
    self:_play_anim(AnimTrigger.Both2, function()
      UIUtil.set_active(self._text_clickclose, true)
      self:_notify_level_unlock_shown()
    end)
    self:_refresh_lock_content()
    return
  end
  self:_play_close_anim()
end

function M:_refresh()
  local data = self:get_extra_data()
  if data then
    self._has_shown_level_up = true
    local favour_data = data.level_up_data
    local is_force = data.is_force
    local npc_id = favour_data.npcId
    self._level_up_npc_id = npc_id
    local level = favour_data.level
    local prev_level = favour_data.prevLevel
    local npc_cfg = npc_module:get_npc_cfg(npc_id)
    local favour_cfg = npc_favour_module:get_npc_favour_level_cfg(level, npc_id)
    local cross_level = false
    if prev_level == 1 and favour_data.firstExchange then
      prev_level = 0
      cross_level = true
    end
    local last_favour_cfg = npc_favour_module:get_npc_favour_level_cfg(prev_level, npc_id)
    if npc_cfg.illustrationname then
      npc_module:set_npc_icon_by_path(self._icon, npc_cfg.illustrationname, self:get_load_proxy())
    end
    if favour_cfg and npc_cfg then
      if last_favour_cfg == nil or last_favour_cfg.favorlevelrange ~= favour_cfg.favorlevelrange then
        UIUtil.set_active(self._text_be_friend_with, true)
        UIUtil.set_active(self._text_relation_name, false)
        local relation_text = npc_favour_module:get_relation_establish_text(npc_id, level)
        relation_text = relation_text or UIUtil.get_text_by_id("NpcFavourTipLevelUpDesc", npc_cfg.name)
        UIUtil.set_text(self._text_be_friend_with, relation_text)
      else
        UIUtil.set_active(self._text_be_friend_with, false)
        UIUtil.set_active(self._text_relation_name, false)
      end
      UIUtil.set_text_by_id(self._txt_lv, "NpcFavourTipLevelUpNum", tostring(level))
      UIUtil.set_text_by_id(self._txt_lv_prev, "NpcFavourTipLevelUpNum", tostring(level - 1))
      if level <= 1 or cross_level then
        UIUtil.set_active(self._obj_prev_lv, false)
        UIUtil.set_active(self._obj_arrow, false)
      else
        UIUtil.set_active(self._obj_prev_lv, true)
        UIUtil.set_active(self._obj_arrow, true)
      end
      local common_cfgs = npc_favour_module:get_favor_reward_des_cfgs_with_zero(npc_id, level)
      if #common_cfgs ~= 0 then
        if 2 <= #common_cfgs then
          UIUtil.set_active(self._mission_unlock2, true)
          UIUtil.set_text(self._txt_unlock_title2, common_cfgs[2].popuprewardtitle)
          UIUtil.set_text(self._txt_content2, common_cfgs[2].popuprewarddes)
          UIUtil.set_image(self._mission_icon2, common_cfgs[2].rewardicon, self:get_load_proxy())
        else
          UIUtil.set_active(self._mission_unlock2, false)
        end
        UIUtil.set_text(self._txt_unlock_title1, common_cfgs[1].popuprewardtitle)
        UIUtil.set_text(self._txt_content1, common_cfgs[1].popuprewarddes)
        UIUtil.set_image(self._mission_icon1, common_cfgs[1].rewardicon, self:get_load_proxy())
      end
    end
    if self:_has_mission_lock(favour_data) then
      UIUtil.set_active(self._text_clickclose, false)
      self:_play_anim(AnimTrigger.Both1, function()
        if is_null(self.game_obj) then
          return
        end
        self._is_waiting_both2_click = true
      end)
    else
      self._is_waiting_both2_click = false
      self:_play_anim(AnimTrigger.Unlock, function()
        self:_notify_level_unlock_shown()
      end)
    end
  else
    self:close_self()
  end
end

function M:_has_mission_lock(favour_data)
  return favour_data.hasMission and npc_favour_module:get_should_show_task(favour_data.npcId, favour_data.level, true)
end

function M:_refresh_level()
  local data = self:get_extra_data()
  if data then
    local favour_data = data.level_up_data
    local level = favour_data.level
    UIUtil.set_text_by_id(self._text_unlock_upgrade, "NpcFavourTipLevelUpNum", level)
  end
end

function M:_notify_level_unlock_shown()
  if is_null(self.game_obj) or self._level_up_npc_id == nil then
    return
  end
  local data = self:get_extra_data()
  local favour_data = data and data.level_up_data or nil
  local max_level = npc_favour_module:get_npc_max_lv(self._level_up_npc_id)
  if favour_data and self:_has_mission_lock(favour_data) then
    CsNpcGrowthModuleUtil.SetNpcFavorLevelUnlockShown(self._level_up_npc_id, math.min(favour_data.level + 1, max_level))
  end
end

function M:_play_anim(trigger, callback)
  self._is_anim_playing = true
  if not_null(self._animator_helper) then
    self._animator_helper:SetTriggerWithCallback(trigger, function()
      self._is_anim_playing = false
      if callback then
        callback()
      end
    end, true)
  else
    self._is_anim_playing = false
    if callback then
      callback()
    end
  end
end

function M:_play_close_anim()
  if self._is_anim_playing then
    return
  end
  self:_play_anim(AnimTrigger.Out, function()
    if is_null(self.game_obj) then
      return
    end
    self:close_self()
  end)
end

function M:_refresh_lock_content()
  UIUtil.set_active(self._trans_btn_goto, false)
  local data = self:get_extra_data()
  if not data then
    return
  end
  local favour_data = data.level_up_data
  local npc_id = favour_data.npcId
  local level = favour_data.level
  local npc_cfg = npc_module:get_npc_cfg(npc_id)
  if npc_favour_module:get_can_memojump(npc_id, level) then
    UIUtil.set_active(self._trans_btn_goto, true)
  end
  if npc_cfg and npc_cfg.illustrationname then
    npc_module:set_npc_icon_by_path(self._icon, npc_cfg.illustrationname, self:get_load_proxy())
  end
  local tip_title = npc_favour_module:get_favor_lock_title(npc_id, level)
  local tip_des = npc_favour_module:get_favor_head_condition_str(npc_id, level)
  UIUtil.set_text(self._txt_text_todo_desc, tip_title)
  UIUtil.set_text(self._txt_text_todo_reward, tip_des)
  CsNpcGrowthModuleUtil.SetNpcShownFavorTaskTip(npc_id, level)
  if not player_module:is_local_player_scene_owner() then
    UIUtil.set_active(self._trans_btn_goto, false)
    UIUtil.set_text_by_id(self._txt_text_todo_reward, "NpcFavourTipGuestLockDesc")
  end
end

function M:_on_goto_btn_click()
  if self._is_anim_playing then
    return
  end
  local data = self:get_extra_data()
  if data then
    local favour_data = data.level_up_data
    local npc_id = favour_data.npcId
    local task_id = npc_favour_module:get_favor_task_id_from_memo(npc_id)
    if task_id ~= 0 then
      tracking_module:set_tracking_by_track_type(tracking_module.track_type.memo, tracking_module.data_source_type.task, task_id, true, true)
      tracking_module:set_cur_track_type(tracking_module.track_type.memo)
    end
  end
  self:close_self()
end

return M
