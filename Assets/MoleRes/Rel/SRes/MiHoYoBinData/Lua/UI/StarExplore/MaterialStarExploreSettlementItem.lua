local M = G.Class("MaterialStarExploreSettlementItem", G.UIPanel)
local base = G.UIPanel
local process_state = {
  uncollected = 0,
  partial = 1,
  full = 2
}

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:register_events()
  base.register_events(self)
end

function M:on_enable()
  base.on_enable(self)
  self._type = 0
end

function M:on_disable()
  base.on_disable(self)
end

function M:_add_ui_listener()
  self:bind_callback(self._btn, pack(self, M._on_btn_click))
end

function M:_on_btn_click()
  if self._type == 0 then
    item_module:open_item_info_dialog(self._data.config_id, self._data.progress.Current)
  elseif self._type == 1 then
    item_module:open_item_info_dialog(self._data.ConfigId, self._data.Count)
  elseif self._type == 2 then
    item_module:open_item_info_dialog(self._data.ConfigId, self._data.Count)
  end
end

function M:_set_item_icon(config_id, item_cfg)
  if item_module:item_is_recipe(config_id) then
    local item_icon = recipe_module:get_recipe_item_icon(config_id)
    UIUtil.set_image(self._img_icon_recipe, item_icon, self:get_load_proxy())
    item_module:set_recipe_card(self._img_bg_recipe, config_id, self:get_load_proxy())
    UIUtil.set_active(self._img_icon, false)
    UIUtil.set_active(self._img_bg_recipe, true)
    UIUtil.set_active(self._img_icon_recipe, true)
    return
  end
  if is_null(item_cfg) then
    return
  end
  UIUtil.set_active(self._img_icon, true)
  UIUtil.set_active(self._img_bg_recipe, false)
  UIUtil.set_active(self._img_icon_recipe, false)
  UIUtil.set_image(self._img_icon, item_cfg.icon, self:get_load_proxy())
end

local function get_item_cfg_or_log(config_id)
  local cfg = ExcelDataUtil.get_value(typeof(BItemCfg), config_id)
  if is_null(cfg) then
    Logger.LogError("[StarExplore] 结算道具配置缺失，configId=" .. tostring(config_id))
    return nil
  end
  return cfg
end

function M:set_data(data, type)
  self._data = data
  self._type = type
  if type == 0 then
    local current = data.progress.Current
    local goal = data.progress.Goal
    UIUtil.set_text(self._txt_num, current)
    UIUtil.set_text(self._txt_total, "/" .. goal)
    UIUtil.set_image(self._img_icon, data.icon, self:get_load_proxy())
    local state = process_state.uncollected
    if current <= 0 then
      state = process_state.uncollected
    elseif current < goal then
      state = process_state.partial
    else
      state = process_state.full
    end
    self._state_group_process:SetState(state)
  elseif type == 1 then
    local item_cfg = get_item_cfg_or_log(data.ConfigId)
    self:_set_item_icon(data.ConfigId, item_cfg)
    self._quality_state:SetState(item_cfg and item_cfg.rank or 0)
    self._num_state:SetState(data.Count == 1 and 1 or 0)
    UIUtil.set_text(self._txt_num, data.Count)
    self._obtain_state:SetState(data.IsNpcGiven and 0 or 1)
    if data.IsNpcGiven then
      local npc_cfg = ExcelDataUtil.get_value(typeof(BNpcCfg), data.GiverNpcId)
      if not_null(npc_cfg) then
        UIUtil.set_image(self._img_npc_icon, npc_cfg.iconnamesmall, self:get_load_proxy())
      end
    end
    if data.IsNew then
      self._red_point:ShowRedPoint(RedPointType.NewRp)
    else
      self._red_point:ShowRedPoint(RedPointType.None)
    end
  elseif type == 2 then
    UIUtil.set_text(self._txt_num, data.Count)
    local item_cfg = get_item_cfg_or_log(data.ConfigId)
    self:_set_item_icon(data.ConfigId, item_cfg)
    self._ui_state_group_quality:SetState(item_cfg and item_cfg.rank or 0)
  end
end

return M
