local M = G.Class("CurioEmporiumEntrancePackPanel", G.CurioEmporiumEntrancePanelBase)
local base = G.CurioEmporiumEntrancePanelBase
local PACK_TYPE = 7
local introduction_id
local NAME_TEXT_ID = "Store_Flash_sale_SpringFestival"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/CurioEmporium/CurioEmporiumPackPanel"
end

function M:on_create()
  self._cfg = nil
  self._next_gift_time_change = nil
  self._refresh_check_timer = nil
  base.on_create(self)
  self:_add_btn_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnOpenConditionNotify, pack(self, M._on_open_condition_notify))
  self:add_evt_listener(EventID.OnActivityDataChanged, pack(self, M._on_activity_changed))
  self:add_evt_listener(EventID.OnActivityDataAdded, pack(self, M._on_activity_changed))
  self:add_evt_listener(EventID.OnActivityRemoved, pack(self, M._on_activity_changed))
  self:add_evt_listener(EventID.OnActivityListChanged, pack(self, M._on_activity_changed))
end

function M:_on_open_condition_notify(condition_id)
  if is_null(self.game_obj) or not self:is_in_show_state() then
    return
  end
  if not curio_emporium_module:is_gift_unlock_condition(PACK_TYPE, condition_id) then
    return
  end
  self:_try_refresh_gift()
end

function M:_on_activity_changed(activity_id)
  if is_null(self.game_obj) or not self:is_in_show_state() then
    return
  end
  if activity_id and activity_id ~= 0 and not curio_emporium_module:is_gift_activity(PACK_TYPE, activity_id) then
    return
  end
  self:_try_refresh_gift()
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:update(deltaTime)
  if self._next_gift_time_change then
    self._refresh_check_timer = (self._refresh_check_timer or 0) + deltaTime
    if self._refresh_check_timer >= 1 then
      self._refresh_check_timer = 0
      if TimeUtil.ServerUtcTimeSeconds >= self._next_gift_time_change then
        self:_try_refresh_gift()
      end
    end
  end
  if self._cfg then
    self._time_refresh_timer = (self._time_refresh_timer or 0) + deltaTime
    if 1 <= self._time_refresh_timer then
      self._time_refresh_timer = self._time_refresh_timer - 1
      self:_refresh_time()
    end
  end
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_btn_listener()
  self:bind_callback(self._btn_jump, pack(self, M._on_jump_click))
  self:bind_callback(self._btn_info, pack(self, M._on_info_click))
  if not is_null(self._btn_info) then
    UIUtil.set_active(self._btn_info, introduction_id ~= nil)
  end
end

function M:set_tag_cfg(cfg)
  base.set_tag_cfg(self, cfg)
  self:_refresh_ad_des()
end

function M:refresh()
  base.refresh(self)
  local cfgs = curio_emporium_module:get_gift_cfg_by_type(PACK_TYPE)
  self._next_gift_time_change = curio_emporium_module:get_next_gift_time_change(PACK_TYPE)
  if not cfgs or #cfgs == 0 then
    self._cfg = nil
    UIUtil.set_active(self._obj_root, false)
    self:_refresh_time()
    return
  end
  self._cfg = cfgs[1]
  UIUtil.set_active(self._obj_root, true)
  self:_refresh_detail()
end

function M:_try_refresh_gift()
  self._next_gift_time_change = curio_emporium_module:get_next_gift_time_change(PACK_TYPE)
  local cfgs = curio_emporium_module:get_gift_cfg_by_type(PACK_TYPE)
  local cfg = cfgs and cfgs[1] or nil
  local cur_id = self._cfg and self._cfg.id or nil
  local new_id = cfg and cfg.id or nil
  if cur_id == new_id then
    return false
  end
  self:refresh()
  if self.holder and self.holder.refresh_tag_visibility then
    self.holder:refresh_tag_visibility()
  end
  return true
end

function M:_refresh_detail()
  self._time_refresh_timer = 0
  self:_refresh_ad_des()
  self:_refresh_name()
  self:_refresh_time()
  self:_refresh_jump_btn_state()
  self:_mark_gift_shown()
end

function M:_mark_gift_shown()
  if not self._cfg then
    return
  end
  if curio_emporium_module:is_gift_shown(self._cfg.id) then
    return
  end
  curio_emporium_module:mark_gift_shown(self._cfg.id)
  if self.holder and self.holder.refresh_all_tag_red_point then
    self.holder:refresh_all_tag_red_point()
  end
end

function M:_refresh_ad_des()
  if is_null(self._txt_ad_des) then
    return
  end
  UIUtil.set_text(self._txt_ad_des, self._tag_cfg and self._tag_cfg.advdesc or "")
end

function M:_refresh_name()
  if is_null(self._txt_name) then
    return
  end
  UIUtil.set_text_by_id(self._txt_name, NAME_TEXT_ID)
end

function M:_refresh_time()
  if is_null(self._obj_bg_time) then
    return
  end
  local cfg = self._cfg
  if not cfg then
    UIUtil.set_active(self._obj_bg_time, false)
    return
  end
  local end_ts = curio_emporium_module:get_gift_end_time(cfg)
  if end_ts <= 0 then
    UIUtil.set_active(self._obj_bg_time, false)
    return
  end
  local remain_seconds = end_ts - TimeUtil.ServerUtcTimeSeconds
  if remain_seconds <= 0 then
    UIUtil.set_active(self._obj_bg_time, false)
    return
  end
  UIUtil.set_active(self._obj_bg_time, true)
  if not is_null(self._txt_time) then
    local time_text = curio_emporium_module:format_remain_time(remain_seconds)
    UIUtil.set_text_by_id(self._txt_time, "Curio_Emporium_Good_Time_Prefix", time_text)
  end
end

function M:_get_jump_value(index)
  local tag_cfg = self._tag_cfg
  if not (tag_cfg and tag_cfg.jumpLength) or index >= tag_cfg.jumpLength then
    return nil
  end
  local value = tag_cfg:jump(index)
  if not value or value <= 0 then
    return nil
  end
  return value
end

function M:_get_jump_tag_id()
  return self:_get_jump_value(0)
end

function M:_get_jump_gift_id()
  return self:_get_jump_value(1)
end

function M:_refresh_jump_btn_state()
  if is_null(self._btn_jump) then
    return
  end
  local tag_id = self:_get_jump_tag_id()
  local visible = self._cfg ~= nil and tag_id ~= nil and curio_emporium_module:is_tag_visible(tag_id)
  UIUtil.set_active(self._btn_jump, visible)
end

function M:_on_jump_click()
  if curio_emporium_module:try_block_store_with_tip() then
    return
  end
  if curio_emporium_module:try_block_tag_with_tip(curio_emporium_module.entrance_tag_type.gift_pack) then
    return
  end
  if not self._cfg then
    return
  end
  local tag_id = self:_get_jump_tag_id()
  if not tag_id then
    return
  end
  if curio_emporium_module:try_block_tag_with_tip(tag_id) then
    return
  end
  if self.holder and self.holder.change_tag then
    self.holder:change_tag(tag_id, self:_get_jump_gift_id())
  end
end

function M:_on_info_click()
  if not self._cfg or not introduction_id then
    return
  end
  common_ui_module:show_introduction_dialog(introduction_id)
end

return M
