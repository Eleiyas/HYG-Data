local M = G.Class("HUDGetItemTipUI", "UI/HUDInfo/HUDInfoUI/HUDInfoBaseUI")
local base = G.HUDInfoBaseUI
local show_time = 1.2

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/MainPage/HUDInfo/HUDGetItemTipUI"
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
  local icon_sprite, name, item_id
  local add_count = 0
  local need_show_star = false
  if is_null(self._extra_data.cfg) then
    Logger.LogError("配置文件错误, 查询不到Cfg!!! CifId = " .. self._extra_data.ConFigID)
  end
  item_id = self._extra_data.ConFigID
  icon_sprite = self._extra_data.cfg.icon
  need_show_star = item_module:is_food(0, self._extra_data.cfg.idCfg) and 0 < self._extra_data.StarLevel
  if item_module:item_is_recipe(0, self._extra_data.cfg.idCfg) then
    name = self:_get_recipe_name(self._extra_data.ConFigID)
  else
    name = item_module:get_item_name_by_id(self._extra_data.ConFigID, self._extra_data)
  end
  add_count = self._extra_data.Count
  if 1 < add_count or self._extra_data.IsCoin then
    name = name .. " × " .. tostring(add_count)
  end
  item_module:set_item_cls(self._item_cls, item_id, 0, self:get_load_proxy(), self._extra_data)
  self:_refresh_quality_base(item_id)
  self:_refresh_npc_cloth_quality(item_id)
  UIUtil.set_active(self._name, not need_show_star)
  UIUtil.set_active(self._obj_name_star_node, need_show_star)
  UIUtil.set_text(self._name, name)
  UIUtil.set_text(self._txt_name2, name)
  if need_show_star then
    if not self._star_obj_list then
      self._star_obj_list = {}
      for i = 1, self._trans_star_node.childCount do
        self._star_obj_list[i] = UIUtil.get_child(self._trans_star_node, i - 1)
      end
    end
    for index, star_obj in ipairs(self._star_obj_list) do
      UIUtil.set_active(star_obj, index <= self._extra_data.StarLevel)
    end
  end
end

function M:_refresh_quality_base(item_id)
  if not is_null(self._state_group_quality) then
    self._state_group_quality:SetState(tonumber(self._extra_data.cfg.rank) or 0)
  end
end

function M:_refresh_npc_cloth_quality(item_id)
  local is_npc_cloth = item_module:is_npc_cloth(item_id)
  local has_npc_quality = not is_null(self._img_npc_quality)
  local use_npc_quality = is_npc_cloth and has_npc_quality
  local img_quality = self._item_cls and self._item_cls.img_quality or nil
  if not is_null(img_quality) then
    UIUtil.set_active(img_quality, not use_npc_quality)
  end
  if not has_npc_quality then
    return
  end
  UIUtil.set_active(self._img_npc_quality, use_npc_quality)
  if not use_npc_quality then
    return
  end
  local rank = tonumber(self._extra_data.cfg.rank) or 0
  local color_key = item_module.npc_cloth_quality_color_key_by_rank[rank] or item_module.npc_cloth_quality_color_key_by_rank[0]
  UIUtil.set_image_color(self._img_npc_quality, color_key)
end

function M:_get_recipe_name(recipe_id)
  local data = recipe_module:get_recipe_cfg_by_id(recipe_id)
  if data then
    return data.name
  end
  return ""
end

return M
