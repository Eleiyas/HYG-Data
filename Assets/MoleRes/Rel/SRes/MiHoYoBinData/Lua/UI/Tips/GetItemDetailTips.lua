local M = G.Class("GetItemDetailTips", G.UIWindow)
local base = G.UIWindow
local TipState = {Showing = 1, Hiding = 2}

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/Tips/GetItemDetailTips"
  self.config.type = EUIType.Tip
  self.config.is_singleton = true
  self._enter_anim_duration = 0.3
  self._show_duration = 3.0
  self._exit_anim_duration = 0.3
  self._hide_duration = 0.6
end

function M:on_create()
  base.on_create(self)
  self._cfg_ids = {}
end

function M:on_enable()
  base.on_enable(self)
  self._shown_duration = 0.0
  self._hided_duration = 0.0
  self._inner_state = TipState.Hiding
  self._curr_id = -1
  self:_show()
end

function M:update(deltaTime)
  self:_state_tick(deltaTime)
  self:_try_switch_state()
  if self:_need_close() then
    self:_close_self()
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:_refresh_extra_data()
  local args = self._extra_data
  self._extra_data = {}
  for i = 0, args.Length - 1 do
    table.insert(self._extra_data, args[i])
  end
end

function M:_try_switch_state()
  if self._inner_state == TipState.Showing then
    self:_try_to_hide()
  else
    self:_try_to_show()
  end
end

function M:_try_to_hide()
  if self._shown_duration >= self._show_duration + self._enter_anim_duration then
    self:_hide()
  end
end

function M:_try_to_show()
  if self._hided_duration >= self._hide_duration + self._exit_anim_duration then
    self:_show()
  end
end

function M:_state_tick(deltaTime)
  if self._inner_state == TipState.Showing then
    self._shown_duration = self._shown_duration + deltaTime
  else
    self._hided_duration = self._hided_duration + deltaTime
  end
end

function M:_show()
  if #self._extra_data <= 0 then
    return
  end
  self._curr_id = self._extra_data[1]
  local cfg = item_module:get_cfg_by_id(self._curr_id)
  self:_show_item_detail(cfg)
end

function M:_show_item_detail(cfg)
  item_module:set_item_icon(self._img_icon, cfg.id, cfg, nil, self:get_load_proxy())
  UIUtil.set_text(self._txt_detail, cfg.getdescribe)
  UIUtil.set_text(self._txt_name, cfg.name)
  self._state_quality:SetState(cfg.rank)
  self.binder:PlayAnimation("GetItemDetailTipsAnimShow")
  self:_switch_state(TipState.Showing)
end

function M:_hide()
  table.remove(self._extra_data, 1)
  self.binder:PlayAnimation("GetItemDetailTipsAnimHide")
  self:_switch_state(TipState.Hiding)
end

function M:_switch_state(state)
  if state == TipState.Showing then
    self._shown_duration = 0.0
  else
    self._hided_duration = 0.0
  end
  self._inner_state = state
end

function M:_close_self()
  UIManagerInstance:close(self.guid)
end

function M:_need_close()
  return #self._extra_data <= 0
end

return M
