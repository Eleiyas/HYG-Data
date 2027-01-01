local M = G.Class("HUDOnlineGetItemTipUI", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI
local show_time = 1.2

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/HUDInfo/HUDOnlineGetItemTipUI"
end

function M:on_create()
  base.on_create(self)
  self._item_cls = nil
end

function M:on_enable()
  base.on_enable(self)
  self._tips_rect:SetLocalPositionX(-300)
  if self._item_cls == nil then
    self._item_cls = item_module:init_item_cls(self._tips_rect, item_module.quality_ui_type.def)
  end
  if self._extra_data then
    self:_refresh_item()
    self:start_close_timer(show_time)
  end
  self._name_score = ""
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:_refresh_item()
  local icon_sprite, name
  local item_id = self._extra_data.ItemId
  local add_count = 0
  local need_show_star = false
  local cfg = item_module:get_cfg_by_id(item_id)
  if is_null(cfg) then
    Logger.LogError("配置文件错误, 查询不到Cfg!!! CifId = " .. item_id)
  end
  icon_sprite = cfg.icon
  if item_module:item_is_recipe(0, cfg.idCfg) then
    name = self:_get_recipe_name(item_id)
  else
    name = item_module:get_item_name_by_id(item_id, nil)
  end
  add_count = self._extra_data.ItemCount
  if 1 < add_count then
    name = name .. " × " .. tostring(add_count)
  end
  item_module:set_item_cls(self._item_cls, item_id, 0, self:get_load_proxy(), nil)
  self:_refresh_quality_base(item_id, cfg)
  UIUtil.set_active(self._name, not need_show_star)
  UIUtil.set_active(self._obj_name_star_node, need_show_star)
  UIUtil.set_text(self._name, name)
  UIUtil.set_text(self._txt_name2, name)
  local visitor_info = CsSocialModuleUtil.GetVisitorInfoByUid(self._extra_data.PlayerUid)
  UIUtil.set_text(self._txt_player_name, visitor_info and visitor_info.NickName or "test")
end

function M:_refresh_quality_base(item_id, cfg)
  if not is_null(self._state_group_quality) then
    self._state_group_quality:SetState(tonumber(cfg.rank) or 0)
  end
end

function M:_get_recipe_name(recipe_id)
  local data = recipe_module:get_recipe_cfg_by_id(recipe_id)
  if data then
    return data.name
  end
  return ""
end

return M
