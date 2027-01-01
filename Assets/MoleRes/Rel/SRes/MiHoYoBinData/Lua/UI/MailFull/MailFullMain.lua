mail_full_module = mail_full_module or {}
local DELETE_RETRY_SECONDS = 30
local _deleting, _expire_timer
local _expire_timer_seq = 0

function mail_full_module:add_event()
  mail_full_module:remove_event()
  self._events = {}
  self._events[EventID.VCLetterBoxReady] = pack(self, mail_full_module.check_unread)
  self._events[EventID.OnApplicationFocus] = pack(self, mail_full_module._on_application_focus)
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaAddListener(event_id, fun)
  end
  self._lua_events = {}
  self._lua_events[lua_event_module.event_type.on_mails_update] = pack(self, mail_full_module._on_data_update)
  self._lua_events[lua_event_module.event_type.letter_update] = pack(self, mail_full_module._on_data_update)
  for event_type, fun in pairs(self._lua_events) do
    lua_event_module:add_listener(event_type, fun)
  end
end

function mail_full_module:remove_event()
  if self._lua_events ~= nil then
    for event_type, fun in pairs(self._lua_events) do
      lua_event_module:remove_listener(event_type, fun)
    end
    self._lua_events = nil
  end
  if self._events == nil then
    return
  end
  for event_id, fun in pairs(self._events) do
    EventCenter.LuaRemoveListener(event_id, fun)
  end
  self._events = nil
end

function mail_full_module:_on_data_update()
  self:check_unread()
  self:check_expired()
end

function mail_full_module:_on_application_focus(has_focus)
  if not has_focus then
    return
  end
  self:check_expired()
end

local function _server_now()
  return TimeUtil.ServerUtcTimeSeconds
end

local function _stop_expire_timer()
  if _expire_timer ~= nil then
    CsTimerManagerUtil.StopTimer(_expire_timer)
    _expire_timer = nil
  end
  _expire_timer_seq = _expire_timer_seq + 1
end

local function _start_expire_timer(expire_at)
  _stop_expire_timer()
  local seq = _expire_timer_seq
  local delay = math.max(expire_at - _server_now(), 0)
  _expire_timer = CsTimerManagerUtil.StartTimer(delay, function()
    if seq ~= _expire_timer_seq then
      return
    end
    _expire_timer = nil
    mail_full_module:check_expired()
  end, 0, 1, TimerTickPhase.UpdateCoroutine, -1)
end

local function _min_time(a, b)
  if a == nil or b ~= nil and b < a then
    return b
  end
  return a
end

local function _scan_source(source, vms, now)
  local deleting = _deleting[source]
  local alive_deleting = {}
  local expired_keys = {}
  local next_check_at
  for _, vm in ipairs(vms) do
    local expire_at = vm.expire_at
    if expire_at ~= nil and 0 < expire_at then
      if now >= expire_at then
        local sent_at = deleting[vm.key]
        if sent_at == nil or now >= sent_at + DELETE_RETRY_SECONDS then
          table.insert(expired_keys, vm.key)
          sent_at = now
        end
        alive_deleting[vm.key] = sent_at
        next_check_at = _min_time(next_check_at, sent_at + DELETE_RETRY_SECONDS)
      else
        next_check_at = _min_time(next_check_at, expire_at)
      end
    end
  end
  _deleting[source] = alive_deleting
  return expired_keys, next_check_at
end

function mail_full_module:check_expired()
  _deleting = _deleting or {
    [self.Source.Mail] = {},
    [self.Source.Letter] = {}
  }
  local now = _server_now()
  local mail_keys, mail_next = _scan_source(self.Source.Mail, self:get_mail_vms(), now)
  local letter_keys, letter_next = _scan_source(self.Source.Letter, self:get_letter_vms(), now)
  if 0 < #mail_keys then
    if mails_module:is_mail_blocked() then
      for _, key in ipairs(mail_keys) do
        _deleting[self.Source.Mail][key] = nil
      end
    else
      mails_module:del_mail_req(mail_keys)
    end
  end
  if 0 < #letter_keys then
    in_game_letter_module:req_delete_letters_batch(letter_keys)
  end
  local next_check_at = _min_time(mail_next, letter_next)
  if next_check_at ~= nil then
    _start_expire_timer(next_check_at)
  else
    _stop_expire_timer()
  end
end

function mail_full_module:reset_expire_state()
  _stop_expire_timer()
  _deleting = nil
end

return mail_full_module
