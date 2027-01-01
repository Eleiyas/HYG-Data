local M = G.Class("TitleItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
  self:bind_input_action()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_destroy()
  base.on_destroy(self)
  self._cur_cfg = nil
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_callback(self._btn_open_group, function()
    if not_null(self._cur_cfg.displaygroup) then
      self.holder:refresh_group_view(self._cur_cfg.displaygroup, social_module:resolve_title_text(self._cur_cfg.playertitlename, self._cur_cfg.titleid))
    else
      self.holder:refresh_group_view(self._cur_cfg.groupid, social_module:resolve_title_text(self._cur_cfg.playertitlename, self._cur_cfg.titleid))
    end
    if self.holder._sync_combine_item_toggles then
      self.holder:_sync_combine_item_toggles()
    end
  end)
end

function M:_add_ui_listener()
  self:add_lua_listener(lua_event_module.event_type.change_title_group_state, pack(self, M.set_open_group_state))
end

function M:refresh(title_cfg)
  self._cur_cfg = title_cfg
  local group_id
  if is_null(self._cur_cfg.displaygroup) then
    group_id = self._cur_cfg.groupid
  else
    group_id = self._cur_cfg.displaygroup
  end
  local group_select_title_id = CsSocialModuleUtil.GetGroupSelectTitleId(group_id)
  if 0 < group_id then
    if 0 < group_select_title_id and title_cfg.titleid < 1000 then
      self._group_state:SetState(1)
    else
      self._group_state:SetState(0)
    end
  else
    self._group_state:SetState(0)
  end
  if title_cfg.titleid == 1 or title_cfg.titleid == 2 then
    self._group_state:SetState(1)
  end
  if (title_cfg.titleid == 1 or title_cfg.titleid == 2) and 1000 < group_select_title_id then
    if self._txt then
      UIUtil.set_text(self._txt, social_module:resolve_title_text(social_module.in_group_title_cfgs[group_select_title_id].playertitlename, group_select_title_id))
    end
  elseif self._txt then
    UIUtil.set_text(self._txt, social_module:resolve_title_text(title_cfg.playertitlename, title_cfg.titleid))
  end
  local is_unlocked = title_cfg.is_unequip or social_module.unlock_title_ids[title_cfg.titleid]
  if is_unlocked then
    self._ui_state:SetState(0)
    self._toggle.interactable = true
  else
    self._ui_state:SetState(1)
    self._toggle.interactable = false
  end
  if 0 < group_id then
    self._toggle.interactable = true
    self._ui_state:SetState(0)
  end
  self:_set_red_mark_state()
end

function M:_set_red_mark_state()
  local red_point_type
  if not self._cur_cfg.is_unequip and red_point_module:is_recorded_with_id(red_point_module.red_point_type.player_title, self._cur_cfg.titleid) then
    red_point_type = RedPointType.StrongRP
  else
    red_point_type = RedPointType.None
  end
  self._red_dot:ShowRedPoint(red_point_type)
end

function M:clear_red_point()
  if not_null(self._red_dot) then
    self._red_dot:ShowRedPoint(RedPointType.None)
  end
end

function M:get_toggle()
  return self._toggle
end

function M:set_equipped(is_equipped)
  if is_null(self._ui_state_group_is_select) then
    return
  end
  self._ui_state_group_is_select:SetState(is_equipped and 1 or 0)
end

function M:set_open_group_btn(is_show)
  self._group_state:SetState(is_show and 1 or 0)
end

function M:set_txt(txt)
  if self._txt then
    UIUtil.set_text(self._txt, txt)
  end
end

function M:set_open_group_state(title_id)
  if self._cur_cfg.titleid == title_id then
    self._group_state:SetState(1)
  end
end

return M
