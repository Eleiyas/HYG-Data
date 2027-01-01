local M = G.Class("RecipeGroupNewItem", G.UIPanel)
local base = G.UIPanel

function M:on_create()
  base.on_create(self)
  local extra_data = self:get_extra_data() or {}
  self._on_click = extra_data.on_click
  self:bind_callback(self._btn_item, function()
    if self._on_click then
      self._on_click(self)
    end
  end)
end

function M:set_data(group_id, all_recipe_group)
  self.id = group_id
  local set_cfg = recipe_module:get_group_item_cfg_by_id(group_id)
  if set_cfg == nil then
    Logger.LogError("RecipeGroupNewItem:set_data set cfg nil, group_id=" .. tostring(group_id))
    return
  end
  local cur_num = #((all_recipe_group or {})[group_id] or {})
  local max_num = #(recipe_module:get_recipe_cfg_ids_by_group_id(group_id) or {})
  UIUtil.set_text(self._txt_name, set_cfg.name)
  UIUtil.set_text(self._txt_num, string.format("%s/%s", cur_num, max_num))
  UIUtil.set_image(self._img_pic, set_cfg.icon, self:get_load_proxy())
  self:refresh_red_point()
end

function M:_get_red_point()
  if self._red_point_cmpt ~= nil then
    return self._red_point_cmpt
  end
  if is_null(self._redpoint) then
    return nil
  end
  if self._redpoint.ShowRedPoint ~= nil then
    self._red_point_cmpt = self._redpoint
  else
    local cmpt = self._redpoint:GetComponent(typeof(MonoRedPointContainer))
    if is_null(cmpt) then
      cmpt = self._redpoint:GetComponentInChildren(typeof(MonoRedPointContainer), true)
    end
    if is_null(cmpt) then
      Logger.LogError("RecipeGroupNewItem:_get_red_point MonoRedPointContainer not found")
      return nil
    end
    self._red_point_cmpt = cmpt
  end
  return self._red_point_cmpt
end

function M:refresh_red_point()
  local red_point = self:_get_red_point()
  if red_point == nil then
    return
  end
  red_point:ShowRedPoint(RedPointType.None)
end

function M:delete_red_point_record()
  if not red_point_module:is_recorded_with_id(red_point_module.red_point_type.diy_group_recipe, self.id) then
    return
  end
  red_point_module:delete_record_with_id(red_point_module.red_point_type.diy_group_recipe, self.id)
  local red_point = self:_get_red_point()
  if red_point ~= nil then
    red_point:ShowRedPoint(RedPointType.None)
  end
  lua_event_module:send_event(lua_event_module.event_type.diy_group_recipe)
end

return M
