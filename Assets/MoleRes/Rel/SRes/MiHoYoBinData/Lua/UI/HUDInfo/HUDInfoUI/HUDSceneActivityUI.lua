local M = G.Class("HUDSceneActivityUI", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI
local cfg_time
local cfg = ExcelDataUtil.get_value(typeof(BPlayerCfg), 28)
if cfg and string.is_valid(cfg.paramstr) then
  local param_list = lua_str_split(cfg.paramstr, ",", true)
  cfg_time = param_list and param_list[2] or 10
end
local DEFAULT_HEAD_RESPATH = "UI/CoffeeRpUI/Img_Chat_Avatar0"
local HEAD_STATE = {has_head = 0, no_head = 1}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Social/SocialConfirmDialog"
  self._is_close = false
  self._friend_data = nil
  self._c_time_out_seconds = cfg_time
end

function M:on_create()
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
  local from_uid = self._extra_data.uid
  self._friend_data = social_module:get_friend_info_by_uid(from_uid)
  self._avatar_id = from_uid and CsSceneActivityModuleUtil.GetPlayerAvatarId(from_uid) or 0
  if self._avatar_id == 0 and not_null(self._friend_data) then
    self._avatar_id = self._friend_data.avatar_id
  end
  self._callback = self._extra_data.callback
  self._source = self._extra_data.source
  if self._extra_data.count_down then
    self._c_time_out_seconds = self._extra_data.count_down
  end
  self._is_close = false
  if self._dt_mask_amount then
    self._dt_mask_amount:Kill()
    self._dt_mask_amount = nil
  end
  self._img_progress.fillAmount = 1
  self._img_progress_agree.fillAmount = 1
  self._dt_mask_amount = UIUtil.dt_to_anim(1, 0, self._c_time_out_seconds, function(value)
    self._img_progress.fillAmount = value
    self._img_progress_agree.fillAmount = value
  end, function()
    self._dt_mask_amount = nil
    self:_time_out()
    self:close_self()
  end)
  self._dt_mask_amount:SetEase(Ease.Linear)
  self:_refresh_view()
end

function M:on_disable()
  base.on_disable(self)
  if self._dt_mask_amount then
    self._dt_mask_amount:Kill()
    self._dt_mask_amount = nil
  end
end

function M:on_destroy()
  base.on_destroy(self)
  if self._dt_mask_amount then
    self._dt_mask_amount:Kill()
    self._dt_mask_amount = nil
  end
end

function M:register_events()
  base.register_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_input_and_btn(ActionType.Act.U, self._btn_agree)
  self:bind_callback(self._btn_refuse, pack(self, M._on_refuse))
  self:bind_callback(self._btn_agree, pack(self, M._on_agree))
  self:_bind_joystick_input(self._btn_agree, self._btn_refuse)
end

function M:on_focus_changed(focused)
  base.on_focus_changed(self, focused)
  self:_refresh_joystick_hint(focused)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_close, function()
    self:_on_btn_close_click()
  end)
end

function M:_on_btn_close_click()
  if self._is_close then
    return
  end
  self._is_close = true
  UIManagerInstance:close(self.guid)
end

function M:_refresh_view()
  self:_refresh_head_icon()
  if not_null(self._friend_data) then
    self:_refresh_friend_view()
  end
  if is_null(self._friend_data) then
    UIUtil.set_text(self._txt_name, CsSceneActivityModuleUtil.GetDancePlayerName(self._extra_data.uid))
  end
  UIUtil.set_active(self._trans_apply, true)
  UIUtil.set_text_by_id(self._txt_apply, "RhythmShow_StartInAdvance_StartTips3")
end

function M:_refresh_head_icon()
  local respath = self:_get_head_respath()
  local has_head = respath ~= nil
  if not has_head then
    Logger.Log("[HUDSceneActivityUI] 取不到头像，切无头像版。uid=" .. tostring(self._extra_data.uid) .. " avatar_id=" .. tostring(self._avatar_id))
  end
  self:_set_head_state(has_head)
  if has_head then
    UIUtil.set_image(self._img_head, respath, self:get_load_proxy())
  elseif is_null(self._ui_state_group) then
    UIUtil.set_image(self._img_head, DEFAULT_HEAD_RESPATH, self:get_load_proxy())
  end
end

function M:_get_head_respath()
  if not self._avatar_id or self._avatar_id == 0 then
    return nil
  end
  local head_cfg = ExcelDataUtil.get_value(typeof(BPlayerHeadCfg), self._avatar_id)
  local respath = head_cfg and head_cfg.respath or nil
  return string.is_valid(respath) and respath or nil
end

function M:_set_head_state(has_head)
  if is_null(self._ui_state_group) then
    return
  end
  self._ui_state_group:SetState(has_head and HEAD_STATE.has_head or HEAD_STATE.no_head)
end

function M:_refresh_friend_view()
  if is_null(self._friend_data) then
    return
  end
  local is_best_friend = self._friend_data:is_best_friend()
  UIUtil.set_active(self._trans_intimacy, is_best_friend)
  UIUtil.set_text(self._text_intimacy, self._friend_data:get_intimacy())
  UIUtil.set_active(self._img_progress, true)
  UIUtil.set_active(self._img_progress_agree, false)
  UIUtil.set_text(self._txt_name, CsSceneActivityModuleUtil.GetDancePlayerName(self._friend_data.uid))
end

function M:_on_refuse()
  if self._source == "scene_activity" then
    self._callback(self._extra_data.uid, false)
    self:close_self()
    return
  end
  self:close_self()
end

function M:_on_agree()
  if self._source == "scene_activity" then
    self._callback(self._extra_data.uid, true)
    self:close_self()
    return
  end
  self:close_self()
end

function M:_time_out()
  if self._extra_data.npc_id and self._extra_data.timeout_callback then
    self._extra_data.timeout_callback()
  end
end

return M
