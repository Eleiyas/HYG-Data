local M = G.Class("StarExpressTipsDialog", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI
local auto_close_duration = 2

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/StarExpress/StarExpressTipsDialog"
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self:start_close_timer(auto_close_duration)
  local state = self._extra_data ~= nil and self._extra_data.state or star_express_module.tips_dialog_state.start_deliver
  if state == star_express_module.tips_dialog_state.all_delivered then
    local rider_level = star_express_module:get_rider_level()
    local rider_level_cfg = star_express_module:get_rider_level_cfg(rider_level)
    local max_order_num = rider_level_cfg ~= nil and (rider_level_cfg.maxordernum or 0) or 0
    local daily_accept_count = CsStarExpressModuleUtil.DailyAcceptCount or 0
    if 0 < max_order_num - daily_accept_count then
      state = star_express_module.tips_dialog_state.delivered
    end
  end
  self._ui_state_group:SetState(state)
  UIUtil.set_text_by_id(self._txt_title1, "StarExpress_Hud_StartDeliver")
  UIUtil.set_text_by_id(self._txt_title2, "StarExpress_Hud_Delivered")
  UIUtil.set_text_by_id(self._txt_title3, "StarExpress_Hud_AllDelivered")
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

return M
