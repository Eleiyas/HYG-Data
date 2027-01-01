local M = G.Class("BasePlayPanel", G.UIPanel)
local base = G.UIPanel
local UIState = {Normal = 0, Active = 1}

function M:init()
  base.init(self)
  self._cache_ui_state = {}
  self._pointer_stop_callback = {}
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:adpat_custom_settings()
end

function M:_add_ui_listener()
end

function M:on_disable()
  for i = 1, #self._cache_ui_state do
    self:_stop_callback(i)
    for _, cmpt in ipairs(self._cache_ui_state[i]) do
      cmpt:SetState(UIState.Normal)
    end
  end
  self._pointer_stop_callback = {}
  CsGameplayUtilitiesInstrumentUtil.FreeplayPerformEnd(EntityUtil.get_player_entity_guid())
end

function M:_bind_layout_btns(layout_trans)
  for i = 0, layout_trans.childCount - 1 do
    local btn_trans = UIUtil.get_child(layout_trans, i)
    local cmpt = UIUtil.find_cmpt(btn_trans, nil, typeof(UIStateChangeGroup))
    self._cache_ui_state[i + 1] = self._cache_ui_state[i + 1] or {}
    table.insert(self._cache_ui_state[i + 1], cmpt)
    self:_bind_play_btn(btn_trans, function()
      cmpt:SetState(UIState.Active)
      self:_play_callback(i + 1)
    end, function()
      cmpt:SetState(UIState.Normal)
      self:_stop_callback(i + 1)
    end)
  end
end

function M:_bind_play_btn(btn_trans, play_callback, stop_callback)
  self.binder:BindViewCallback(btn_trans, EventTriggerType.PointerDown, function(event)
    play_callback()
    self._pointer_stop_callback[event.pointerId] = stop_callback
  end)
  self.binder:BindViewCallback(btn_trans, EventTriggerType.PointerUp, function(event)
    local cb = self._pointer_stop_callback[event.pointerId]
    if cb then
      cb()
      self._pointer_stop_callback[event.pointerId] = nil
    end
  end)
  self.binder:BindViewCallback(btn_trans, EventTriggerType.PointerEnter, function(event)
    if event.pointerPress ~= nil then
      play_callback()
      self._pointer_stop_callback[event.pointerId] = stop_callback
    end
  end)
  self.binder:BindViewCallback(btn_trans, EventTriggerType.PointerExit, function(event)
    if event.pointerPress ~= nil then
      stop_callback()
      if self._pointer_stop_callback[event.pointerId] == stop_callback then
        self._pointer_stop_callback[event.pointerId] = nil
      end
    end
  end)
end

function M:_bind_btn_shortcut()
  local bind_btns = self:_get_bind_shortcut_btn()
  for index, btn in ipairs(bind_btns) do
    self:bind_input_and_fun(btn, function()
      if self._cache_ui_state[index] then
        for _, cmpt in ipairs(self._cache_ui_state[index]) do
          cmpt:SetState(UIState.Active)
        end
      end
      self:_play_callback(index)
    end, ActionType.EType.ButtonPressed)
    self:bind_input_and_fun(btn, function()
      if self._cache_ui_state[index] then
        for _, cmpt in ipairs(self._cache_ui_state[index]) do
          cmpt:SetState(UIState.Normal)
        end
      end
      self:_stop_callback(index)
    end, ActionType.EType.ButtonReleased)
  end
end

function M:_play_callback(index)
  return nil
end

function M:_stop_callback(index)
  return nil
end

function M:_get_bind_shortcut_btn()
  return {}
end

return M
