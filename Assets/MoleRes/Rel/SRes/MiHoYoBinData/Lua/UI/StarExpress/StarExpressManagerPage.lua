local M = G.Class("StarExpressManagerPage", G.UIWindow)
local base = G.UIWindow
local manager_order_item_cls = "UI/StarExpress/StarExpressManagerOrderItem"
local start_working_prefab_name = "UI/StarExpress/StarExpressStartPanel"

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/StarExpress/StarExpressManagerPage"
  self.config.type = EUIType.Page
end

function M:on_create()
  base.on_create(self)
  self:set_ui_culling(self.rect_trans, 2)
  self._order_items = {}
  self._showing_start_working_anim = true
  self._start_working_anim_count = 0
  self:load_prefab_async(start_working_prefab_name, function(obj)
    self._trans_start_working = obj.transform
  end, self.trans, false)
  UIUtil.set_active(self._obj_order_item.transform, false)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self._manager_order_data = star_express_module:get_manager_orders()
  self:_refresh_ui()
  if self._trans_start_working ~= nil then
    UIUtil.set_active(self._trans_start_working, false)
  end
  CsCoroutineManagerUtil.Invoke(2, function()
    if not self.is_active then
      return
    end
    self:_try_play_complete_anim()
  end)
end

function M:_refresh_ui()
  self:_refresh_orders_ui(true)
  self:_refresh_total_info()
end

function M:_refresh_orders_ui(show_order_enter_anim)
  self._is_working = star_express_module:is_working()
  for i, order_data in ipairs(self._manager_order_data) do
    local item_cls = self._order_items[i]
    if item_cls == nil then
      local go = i == 1 and self._obj_order_item or UIUtil.load_prefab_set_parent(self._obj_order_item, self._trans_order_parent)
      item_cls = self:add_panel(manager_order_item_cls, go.transform)
      self._order_items[i] = item_cls
    end
    item_cls:set_extra_data({
      order_data = order_data,
      is_working = self._is_working
    })
    item_cls:refresh(show_order_enter_anim)
  end
  for i = #self._manager_order_data + 1, #self._order_items do
    self._order_items[i]:set_extra_data(nil)
    self._order_items[i]:refresh()
  end
  self._state_working_btn:SetState(self._is_working and 1 or 0)
  self._state_empty:SetState(#self._manager_order_data > 0 and 0 or 1)
  self._animator_helper_btn:SetTriggerWithCallback(self._is_working and "started" or "stopped")
end

function M:_refresh_total_info()
  local total_count = CsStarExpressModuleUtil.TotalCount
  local universe_count = CsStarExpressModuleUtil.UniverseCount
  local total_money = CsStarExpressModuleUtil.TotalMoney
  local txt_order = self._txt_total_order_num
  local txt_visit = self._txt_total_visit_num
  local txt_coin = self._txt_total_coin_num
  UIUtil.do_anim_txt_number_roll(txt_order, 0, total_count, 0.5, 0.1, function()
    UIUtil.set_text(txt_order, TextMapFormatUtil.FormatInteger(total_count))
  end)
  UIUtil.do_anim_txt_number_roll(txt_visit, 0, universe_count, 0.5, 0.1, function()
    UIUtil.set_text(txt_visit, TextMapFormatUtil.FormatInteger(universe_count))
  end)
  UIUtil.do_anim_txt_number_roll(txt_coin, 0, total_money, 0.5, 0.1, function()
    UIUtil.set_text(txt_coin, TextMapFormatUtil.FormatInteger(total_money))
  end)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  if self._showing_start_working_anim then
    self._start_working_anim_count = self._start_working_anim_count + deltaTime
    if self._start_working_anim_count > star_express_module:get_start_work_anim_time() then
      self:_set_start_working_anim(false)
    end
  end
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnStarExpressPlayerDataUpdate, function()
    self._manager_order_data = star_express_module:get_manager_orders()
    self:_refresh_orders_ui(false)
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
  self:bind_close_btn(self._btn_return)
  self:bind_callback(self._btn_state_working, pack(self, M._on_btn_change_work_state_click))
end

function M:_on_btn_change_work_state_click()
  star_express_module:change_working_state(function()
    local is_working = star_express_module:is_working()
    if is_working then
      self._animator_helper_btn:SetTriggerWithCallback("press_start", function()
        self._animator_helper_btn:SetTriggerWithCallback("started")
      end)
      self:_set_start_working_anim(true)
    else
      self._animator_helper_btn:SetTriggerWithCallback("press_stop", function()
        self._animator_helper_btn:SetTriggerWithCallback("stopped")
      end)
      star_express_module:clear_delay_put_on_express_clothes()
      star_express_module:take_off_express_clothes()
    end
    self:_refresh_orders_ui(false)
  end)
end

function M:_set_start_working_anim(show)
  self._showing_start_working_anim = show
  self._start_working_anim_count = 0
  if self._trans_start_working ~= nil then
    UIUtil.set_active(self._trans_start_working, show)
  end
end

function M:_try_play_complete_anim()
  for i, order_data in ipairs(self._manager_order_data) do
    if order_data.CompleteTime ~= 0 and not order_data.HasPlayedCompleteAnim then
      self._order_items[i]:play_complete_anim()
      order_data.HasPlayedCompleteAnim = true
    end
  end
end

return M
