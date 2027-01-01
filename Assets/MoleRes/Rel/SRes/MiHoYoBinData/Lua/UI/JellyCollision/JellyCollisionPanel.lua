local M = G.Class("JellyCollisionPanel", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
  self.config.prefab_path = jelly_collision_module.prefab_path
  self._item_config_id = nil
end

function M:get_item_config_id()
  return jelly_collision_module:get_cur_item_id()
end

function M:refresh_item_style()
  if not_null(self._state_group) then
    self._state_group:SetState(jelly_collision_module:get_cur_state())
  end
  self:refresh()
end

function M:on_create()
  base.on_create(self)
end

function M:on_enable()
  base.on_enable(self)
  self._remain_time = jelly_collision_module:get_remain_time()
  if self._remain_time <= 0 or not jelly_collision_module:can_show_countdown() then
    self:set_countdown_active(false)
  end
  self:refresh_item_style()
end

function M:update(deltaTime)
  base.update(self, deltaTime)
  self._remain_time = jelly_collision_module:get_remain_time()
  if self._remain_time <= 0 or not jelly_collision_module:can_show_countdown() then
    self:set_countdown_active(false)
    return
  end
  self:set_countdown_active(true)
  UIUtil.set_text_by_id(self._txt_countdown, "MagicDrink_Jelly_Timeunit", tostring(self._remain_time))
end

function M:refresh()
  if self._item_config_id ~= self:get_item_config_id() then
    self._item_config_id = self:get_item_config_id()
    self._daily_count = nil
    self._once_reward_num = nil
  end
  if self._daily_count == nil or self._once_reward_num == nil then
    local drink_cfg = ExcelDataUtil.get_value(typeof(BMagicDrinkRewardCfg), self:get_item_config_id())
    if drink_cfg == nil then
      Logger.LogError("[碰撞果冻] 魔法饮料奖励配置为空, item_id = " .. tostring(self:get_item_config_id()))
      return
    end
    self._daily_count = drink_cfg.daytimes
    local cfg = dic_to_list_table(ExcelDataUtil.get_value(typeof(BRandomPoolCfg), drink_cfg.randompoolid))
    if cfg[1] == nil then
      Logger.LogError("[碰撞果冻] 通用奖励配置为空")
      return
    end
    self._once_reward_num = cfg[1].num
    UIUtil.set_image(self._icon_coin, item_module:get_item_icon(cfg[1].configid), self:get_load_proxy())
  end
  self._coin_num = CsPerformHoldableUtil.GetCurrentJellyCollisionCountWithConfigId(self:get_item_config_id())
  UIUtil.set_text(self._txt_today_num, tostring(self._coin_num * self._once_reward_num))
  UIUtil.set_active(self._trans_limit, self._coin_num >= self._daily_count)
end

function M:set_countdown_active(active)
  UIUtil.set_active(self._trans_countdown, active)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaOnJellyCollision, function(success)
    if success == 0 then
      self:refresh()
    end
  end)
end

return M
