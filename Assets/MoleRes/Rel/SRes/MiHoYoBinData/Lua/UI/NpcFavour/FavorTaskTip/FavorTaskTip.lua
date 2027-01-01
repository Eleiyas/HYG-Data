local M = G.Class("FavorTaskTip", G.UIWindow)
local base = G.UIWindow
local AnimTrigger = {
  MissionTodo = "missiontodo",
  Out = "out"
}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/NpcFavour/NpcFavourLevelUpTip"
  self.config.type = EUIType.Dialog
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
  self:bind_callback(self._btn_hide, pack(self, M._play_close_anim))
end

function M:on_enable()
  base.on_enable(self)
  self:_refresh()
end

function M:on_disable()
  base.on_disable(self)
  EntityUtil.set_player_move(true)
  self._is_anim_playing = false
end

local function get_favour_data(extra_data)
  local data = extra_data
  while data and data.level_up_data ~= nil do
    data = data.level_up_data
  end
  return data
end

function M:on_close()
  local favour_data = get_favour_data(self:get_extra_data())
  base.on_close(self)
  UIIdleDetectManagerIns:finish_favour_presentation(favour_data)
end

function M:on_destroy()
  local favour_data = get_favour_data(self:get_extra_data())
  base.on_destroy(self)
  EntityUtil.set_player_move(true)
  UIIdleDetectManagerIns:finish_favour_presentation(favour_data)
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_callback(self._bg_btn, pack(self, M._play_close_anim))
  self:bind_callback(self._btn_goto, pack(self, M._on_goto_btn_click))
end

function M:_on_goto_btn_click()
  if self._is_anim_playing then
    return
  end
  local data = self:get_extra_data()
  while data.level_up_data ~= nil do
    data = data.level_up_data
  end
  if data then
    local npc_id = data.npcId
    local task_id = npc_favour_module:get_favor_task_id_from_memo(npc_id)
    if task_id ~= 0 then
      tracking_module:set_tracking_by_track_type(tracking_module.track_type.memo, tracking_module.data_source_type.task, task_id, true, true)
      tracking_module:set_cur_track_type(tracking_module.track_type.memo)
    end
  end
  self:close_self()
end

function M:_refresh()
  UIUtil.set_active(self._trans_btn_goto, false)
  local data = self:get_extra_data()
  local favour_data = data
  if data then
    while favour_data.level_up_data ~= nil do
      favour_data = favour_data.level_up_data
    end
    local npc_id = favour_data.npcId
    local level = favour_data.level
    local npc_cfg = npc_module:get_npc_cfg(npc_id)
    if npc_favour_module:get_can_memojump(npc_id, level) then
      UIUtil.set_active(self._trans_btn_goto, true)
    end
    if npc_cfg.illustrationname then
      npc_module:set_npc_icon_by_path(self._icon, npc_cfg.illustrationname, self:get_load_proxy())
    end
    local tip_title = npc_favour_module:get_favor_lock_title(npc_id, level)
    local tip_des = npc_favour_module:get_favor_head_condition_str(npc_id, level)
    UIUtil.set_text(self._txt_text_todo_desc, tip_title)
    UIUtil.set_text(self._txt_text_todo_reward, tip_des)
    if not player_module:is_local_player_scene_owner() then
      UIUtil.set_active(self._trans_btn_goto, false)
      UIUtil.set_text_by_id(self._txt_text_todo_reward, "NpcFavourTipGuestLockDesc")
    end
    CsNpcGrowthModuleUtil.SetNpcShownFavorTaskTip(npc_id, level)
  end
  self:_play_anim(AnimTrigger.MissionTodo, function()
    self:_notify_level_unlock_shown(favour_data)
  end)
end

function M:_notify_level_unlock_shown(favour_data)
  if is_null(self.game_obj) or is_null(favour_data) then
    return
  end
  local max_level = npc_favour_module:get_npc_max_lv(favour_data.npcId)
  CsNpcGrowthModuleUtil.SetNpcFavorLevelUnlockShown(favour_data.npcId, math.min(favour_data.level + 1, max_level))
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

return M
