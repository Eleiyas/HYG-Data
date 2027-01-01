local M = G.Class("CoinPanel", G.UIPanel)
local base = G.UIPanel
local coin_item_view_cls = common_ui_module.common_coin_item_view_cls

function M:init()
  base.init(self)
  self._all_coin_type = nil
  self._all_coin_cfg = {}
  self._is_auto_update = false
  self._coin_anim_time = 0
  self._all_items = nil
  self._all_coin_index = nil
  self._on_coin_click = nil
  self._on_add_click = nil
  self._hide_tween = nil
  self._pending_anim = nil
  self.config.handle_input = true
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
end

function M:on_disable()
  self:_kill_hide_timer()
  base.on_disable(self)
end

function M:on_destroy()
  self:_kill_hide_timer()
  base.on_destroy(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
  self:bind_focus_action(ActionType.Act.FocusCoinPanel, ActionType.EType.ButtonLongPressed)
  self:bind_unfocus_action(ActionType.Act.Back)
  InputActionUtil.bind_d_pad_horizontal(self, M._on_coin_navi_action, true)
  self:bind_input_and_fun(ActionType.Act.ButtonSouth, M._on_coin_navi_submit)
end

function M:on_focus_changed(focused)
  base.on_focus_changed(self, focused)
  if focused then
    if self._navi_layout_adapter then
      self._navi_layout_adapter:Refresh()
    end
    if self._navi_scroll then
      self._navi_scroll:Focus()
    end
  elseif self._navi_scroll then
    self._navi_scroll:Unfocus()
  end
end

function M:_on_coin_navi_action(action)
  local navi = self._navi_scroll
  if not navi then
    return
  end
  if InputActionUtil.is_left(action) then
    navi:TryMove(NaviDir.Left)
  elseif InputActionUtil.is_right(action) then
    navi:TryMove(NaviDir.Right)
  end
end

function M:_on_coin_navi_submit(action)
  local navi = self._navi_scroll
  if not navi then
    return
  end
  navi:Submit()
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.UpdateCoinData, function(virtual_item)
    if not self._is_auto_update then
      return
    end
    if is_null(virtual_item) then
      return
    end
    self:update_coin(virtual_item.ConFigID, self._coin_anim_time)
  end)
end

function M:set_coin_data(coin_data)
  if is_null(coin_data) then
    return
  end
  self._all_coin_index = {}
  self._all_coin_type = {}
  self._all_coin_cfg = {}
  if coin_data.coin_items then
    for _, cfg in ipairs(coin_data.coin_items) do
      if cfg.coin_id and cfg.coin_id > 0 then
        table.insert(self._all_coin_type, cfg.coin_id)
        table.insert(self._all_coin_cfg, cfg)
      end
    end
  else
    for _, coin_type in ipairs(coin_data.coin_types or {}) do
      if 0 < coin_type then
        table.insert(self._all_coin_type, coin_type)
        table.insert(self._all_coin_cfg, {coin_id = coin_type})
      end
    end
  end
  self._is_auto_update = coin_data.is_auto_update or false
  self._coin_anim_time = coin_data.coin_anim_time or 0
  self._on_coin_click = coin_data.on_coin_click
  self._on_add_click = coin_data.on_add_click
  for i, v in ipairs(self._all_coin_type) do
    self._all_coin_index[v] = i
  end
  self:refresh_items()
end

function M:refresh_items()
  if self._all_items == nil then
    self._all_items = {}
  end
  if self._all_coin_type == nil then
    self._all_coin_type = {}
  end
  local max_num = math.max(#self._all_items, #self._all_coin_type)
  for i = 1, max_num do
    local coin_view = self._all_items[i]
    local coin_type = self._all_coin_type[i]
    if coin_view == nil then
      if coin_type and 0 < coin_type then
        local loading_item = {coin_id = coin_type, is_loading = true}
        self._all_items[i] = loading_item
        self.holder:load_prefab_async(back_bag_module.coin_item_path, function(obj)
          local current_coin_type = self._all_coin_type[i]
          if self._all_items[i] ~= loading_item or current_coin_type == nil or current_coin_type <= 0 or current_coin_type ~= loading_item.coin_id then
            UIUtil.destroy_go(obj)
            if self._all_items[i] == loading_item then
              self._all_items[i] = nil
            end
            return
          end
          coin_view = self:add_panel(coin_item_view_cls, obj, {
            coin_id = current_coin_type,
            coin_list = self._all_coin_type,
            auto_update = false,
            anim_time = self._coin_anim_time,
            on_coin_click = self._on_coin_click,
            on_add_click = self._on_add_click
          })
          local coin_cfg = self._all_coin_cfg[i]
          coin_view:set_show_add(coin_cfg ~= nil and coin_cfg.show_add == true)
          self._all_items[i] = coin_view
          LayoutRebuilder.ForceRebuildLayoutImmediate(self.trans)
          if self._navi_layout_adapter then
            self._navi_layout_adapter:Refresh()
          end
          self:_try_play_pending_anim()
        end, self.trans, true)
      end
    elseif coin_view.is_loading then
      self._all_items[i].coin_id = coin_type
    else
      if coin_type and 0 < coin_type then
        coin_view:set_data({
          coin_id = coin_type,
          coin_list = self._all_coin_type,
          auto_update = false,
          anim_time = self._coin_anim_time,
          on_coin_click = self._on_coin_click,
          on_add_click = self._on_add_click
        })
        local coin_cfg = self._all_coin_cfg[i]
        coin_view:set_show_add(coin_cfg ~= nil and coin_cfg.show_add == true)
        coin_view:set_active(true)
      else
        coin_view:set_active(false)
      end
      LayoutRebuilder.ForceRebuildLayoutImmediate(self.trans)
      if self._navi_layout_adapter then
        self._navi_layout_adapter:Refresh()
      end
    end
  end
  self:_try_play_pending_anim()
end

function M:update_all_coin(anim_time)
  anim_time = anim_time or self._coin_anim_time
  for _, coin_type in ipairs(self._all_coin_type) do
    self:update_coin(coin_type, anim_time)
  end
end

function M:update_coin(coin_type, anim_time)
  local index = self._all_coin_index[coin_type]
  if index == nil then
    return
  end
  local coin_view = self._all_items[index]
  if is_null(coin_view) or coin_view.is_loading then
    return
  end
  coin_view:animated_refresh(anim_time)
  LayoutRebuilder.ForceRebuildLayoutImmediate(self.trans)
end

function M:play_gain_and_hide(coin_origins, anim_time, stasis_time)
  if is_null(coin_origins) then
    return
  end
  local origins = {}
  local has_any = false
  for coin_type, origin in pairs(coin_origins) do
    if coin_type and 0 < coin_type then
      origins[coin_type] = origin or 0
      has_any = true
    end
  end
  if not has_any then
    return
  end
  self._pending_anim = {
    origins = origins,
    anim_time = anim_time or 0,
    stasis_time = stasis_time or 0
  }
  self:_try_play_pending_anim()
end

function M:_try_play_pending_anim()
  local req = self._pending_anim
  if req == nil then
    return
  end
  local played_any = false
  for coin_type, origin in pairs(req.origins) do
    local index = self._all_coin_index and self._all_coin_index[coin_type]
    if index == nil then
      req.origins[coin_type] = nil
    else
      local coin_view = index and self._all_items and self._all_items[index]
      if not is_null(coin_view) and not coin_view.is_loading then
        coin_view._cur_coin_num = origin - 1
        coin_view:animated_refresh(req.anim_time)
        req.origins[coin_type] = nil
        played_any = true
      end
    end
  end
  if played_any then
    LayoutRebuilder.ForceRebuildLayoutImmediate(self.trans)
  end
  if next(req.origins) ~= nil then
    return
  end
  self._pending_anim = nil
  self:_kill_hide_timer()
  self._hide_tween = DOTween.Sequence()
  self._hide_tween:AppendInterval((req.anim_time or 0) + (req.stasis_time or 0))
  self._hide_tween:AppendCallback(function()
    self:_auto_hide()
  end)
end

function M:_auto_hide()
  self:_kill_hide_timer()
  self._pending_anim = nil
  self:set_coin_data({
    coin_types = {},
    is_auto_update = false,
    coin_anim_time = 0
  })
end

function M:_kill_hide_timer()
  if self._hide_tween then
    self._hide_tween:Kill()
    self._hide_tween = nil
  end
end

return M
