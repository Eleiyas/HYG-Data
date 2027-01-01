local M = G.Class("PlayerBuffItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self._buff_id = 0
  self._buff_cfg = nil
  self._duration = 0
  self._callback = nil
  self._countdown = 0
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  base.on_disable(self)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._duration > 0 and 0 < self._countdown then
    self._countdown = self._countdown - deltaTime
    self:_refresh_countdown_ui()
  end
end

function M:register_events()
  base.register_events(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn_click, pack(self, M._on_btn_click_click))
end

function M:_on_btn_click_click()
  if self._callback then
    self._callback(self._buff_id)
  end
end

function M:refresh(buff_id, show_player_state)
  self._duration = -1
  self._countdown = 0
  buff_id = buff_id or 0
  local is_hide = buff_id <= 0
  if is_hide then
    self._buff_id = 0
    self._buff_cfg = nil
    self:set_active(false)
    return
  end
  if buff_id ~= self._buff_id then
    self._buff_id = buff_id
    self._buff_cfg = CsGameplayUtilitiesBuffUtil.GetBuffConfig(self._buff_id)
    self:_refresh_cfg_ui()
  end
  if is_null(self._buff_cfg) or self._buff_cfg.IconShowType == 0 then
    self:set_active(false)
    return
  end
  self:set_active(true)
  self:_refresh_server_ui(show_player_state == true)
end

function M:_refresh_cfg_ui()
  if is_null(self._buff_cfg) or self._buff_cfg.IconShowType == 0 then
    return
  end
  UIUtil.set_image(self._img_icon, self._buff_cfg.Icon, self:get_load_proxy())
  self._state_group_type:SetState(self._buff_cfg.IconShowType)
end

function M:_refresh_server_ui(show_player_state)
  if not show_player_state then
    UIUtil.set_active(self._txt_num, false)
    UIUtil.set_active(self._slider_countdown, false)
    return
  end
  local is_show = not_null(self._buff_cfg)
  UIUtil.set_active(self._txt_num, is_show)
  if not is_show then
    return
  end
  self._duration = self._buff_cfg.Duration
  UIUtil.set_active(self._slider_countdown, self._duration > 0)
  if self._duration > 0 then
    self._countdown = CsGameplayUtilitiesBuffUtil.GetPlayerBuffRemainingTime(self._buff_id)
    self._slider_countdown.minValue = 0
    self._slider_countdown.maxValue = 1
    self:_refresh_countdown_ui()
  end
  local stack_count = CsGameplayUtilitiesBuffUtil.GetPlayerBuffStackCount(self._buff_id)
  UIUtil.set_active(self._txt_num, 1 < stack_count)
  if 1 < stack_count then
    UIUtil.set_text(self._txt_num, stack_count)
  end
end

function M:_refresh_countdown_ui()
  self._slider_countdown.value = self._countdown / self._duration
end

function M:add_btn_click(callback)
  self._callback = callback
end

function M:get_buff_id()
  return self._buff_id
end

function M:buff_add(buff_id, is_first_get)
  self:refresh(buff_id, true)
  self.trans:SetAsFirstSibling()
  if is_first_get and not_null(self._buff_cfg) and self._buff_cfg.IconShowType ~= 0 then
    self:play_anim("anim_playerbuffitem_in")
  end
end

function M:buff_change(buff_id)
  self:refresh(buff_id, true)
end

function M:buff_remove()
  self:refresh(0, nil)
end

return M
