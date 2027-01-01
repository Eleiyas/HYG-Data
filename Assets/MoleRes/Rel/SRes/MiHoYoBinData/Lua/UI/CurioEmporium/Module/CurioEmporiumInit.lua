curio_emporium_module = curio_emporium_module or {}
curio_emporium_module._cname = "curio_emporium_module"
lua_module_mgr:require("UI/CurioEmporium/Module/CurioEmporiumData")
curio_emporium_module.entrance_tag_type = {
  first_recharge = 1,
  season_bp = 2,
  hot_sale = 3,
  top_up_mall = 4,
  monthly_pass = 5,
  gacha = 6,
  gift_pack = 7
}
curio_emporium_module.top_up_currency_id = 200019
curio_emporium_module.entrance_tag_coin_cfg = {
  [curio_emporium_module.entrance_tag_type.first_recharge] = {
    {
      coin_id = curio_emporium_module.top_up_currency_id,
      show_add = true
    }
  },
  [curio_emporium_module.entrance_tag_type.season_bp] = {
    {
      coin_id = curio_emporium_module.top_up_currency_id,
      show_add = true
    }
  },
  [curio_emporium_module.entrance_tag_type.hot_sale] = {
    {
      coin_id = curio_emporium_module.top_up_currency_id,
      show_add = true
    }
  },
  [curio_emporium_module.entrance_tag_type.top_up_mall] = {
    {
      coin_id = curio_emporium_module.top_up_currency_id,
      show_add = false
    }
  },
  [curio_emporium_module.entrance_tag_type.monthly_pass] = {
    {
      coin_id = curio_emporium_module.top_up_currency_id,
      show_add = true
    },
    {coin_id = 200010, show_add = false}
  },
  [curio_emporium_module.entrance_tag_type.gift_pack] = {
    {
      coin_id = curio_emporium_module.top_up_currency_id,
      show_add = true
    }
  },
  [curio_emporium_module.entrance_tag_type.gacha] = {
    {
      coin_id = curio_emporium_module.top_up_currency_id,
      show_add = true
    }
  }
}

function curio_emporium_module:init()
  self._curio_shop_tag_cfgs = nil
  self._curio_shop_top_up_cfgs = nil
  self._gift_unlock_condition_set_by_type = nil
  self._gift_activity_set_by_type = nil
  self._is_first_recharge_state_synced = nil
  self._events = {
    [EventID.LuaOnOpenConditionNotify] = pack(self, self._on_open_condition_notify),
    [EventID.OnEmergencySwitchStateChanged] = pack(self, self._on_emergency_switch_changed),
    [EventID.OnActivityDataChanged] = pack(self, self._on_activity_changed),
    [EventID.OnActivityDataAdded] = pack(self, self._on_activity_changed),
    [EventID.OnActivityRemoved] = pack(self, self._on_activity_changed),
    [EventID.OnActivityListChanged] = pack(self, self._on_activity_changed),
    [EventID.LuaOnFirstRechargeStateChanged] = pack(self, self._on_first_recharge_state_changed)
  }
  for event_id, callback in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, callback)
  end
end

function curio_emporium_module:close()
  self:_invalidate_gift_red_point_cache()
  self._is_first_recharge_state_synced = nil
  self:cancel_first_recharge_state_request()
  if self._events then
    for event_id, callback in pairs(self._events) do
      EventCenter.LuaRemoveListener(event_id, callback)
    end
    self._events = nil
  end
end

function curio_emporium_module:_on_open_condition_notify(condition_id)
  local is_broadcast = self:invalidate_gift_red_point_by_unlock_condition(condition_id)
  if not is_broadcast and self:is_gift_unlock_condition(self.entrance_tag_type.first_recharge, condition_id) then
    EventCenter.Broadcast(EventID.LuaRefreshCurioEmporiumRedPoint, nil)
  end
end

function curio_emporium_module:_on_emergency_switch_changed()
  self:_invalidate_gift_red_point_cache()
  EventCenter.Broadcast(EventID.LuaRefreshCurioEmporiumRedPoint, nil)
end

function curio_emporium_module:_on_activity_changed(activity_id)
  local is_broadcast = self:invalidate_gift_red_point_by_activity(activity_id)
  if not is_broadcast and self:is_gift_activity(self.entrance_tag_type.first_recharge, activity_id) then
    EventCenter.Broadcast(EventID.LuaRefreshCurioEmporiumRedPoint, nil)
  end
end

function curio_emporium_module:_on_first_recharge_state_changed()
  EventCenter.Broadcast(EventID.LuaRefreshCurioEmporiumRedPoint, nil)
end

function curio_emporium_module:clear_on_disconnect()
  self._curio_shop_tag_cfgs = nil
  self._curio_shop_top_up_cfgs = nil
  self._curio_shop_gift_cfgs = nil
  self:_invalidate_gift_red_point_cache()
  self._gift_unlock_condition_set_by_type = nil
  self._gift_activity_set_by_type = nil
  self._shown_gift_set = nil
  self:cancel_first_recharge_state_request()
end

return curio_emporium_module
