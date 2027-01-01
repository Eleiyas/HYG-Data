local M = G.Class("PhonePagePanel", G.UIPanel)
local base = G.UIPanel
local func_item_cls = "UI/Phone/PhonePageFuncItem"

function M:on_create()
  base.on_create(self)
  self._func_tbl = {}
end

function M:register_events()
  base.register_events(self)
  self:add_lua_listener(lua_event_module.event_type.phone_func_anim_hide_other, pack(self, M.on_phone_func_anim_hide_other))
end

function M:set_data(func_cfg_tbl, index)
  if self._setting_data then
    self._pending_func_cfg_tbl = func_cfg_tbl
    self._pending_index = index
    return
  end
  self._setting_data = true
  self:_apply_func_data(func_cfg_tbl, index)
  local round = 0
  while self._pending_func_cfg_tbl ~= nil and round < 2 do
    round = round + 1
    local pending_tbl = self._pending_func_cfg_tbl
    local pending_index = self._pending_index
    self._pending_func_cfg_tbl = nil
    self._pending_index = nil
    self:_apply_func_data(pending_tbl, pending_index)
  end
  self._setting_data = false
end

function M:_apply_func_data(func_cfg_tbl, index)
  if not_null(self._mask) then
    self._mask.enabled = true
  end
  self.index = index
  local keep = {}
  for _, func_cfg in ipairs(func_cfg_tbl) do
    if not is_null(func_cfg) then
      keep[func_cfg.Key] = func_cfg
    end
  end
  for cfg_key, func_item in pairs(self._func_tbl) do
    if keep[cfg_key] == nil and func_item ~= nil and func_item.is_active and not_null(func_item.trans) then
      func_item:set_active(false, true)
    end
  end
  local sibling_index = 0
  for _, func_cfg in ipairs(func_cfg_tbl) do
    if not is_null(func_cfg) then
      local cfg_key = func_cfg.Key
      local func_item = self._func_tbl[cfg_key]
      if func_item == nil or is_null(func_item.trans) then
        func_item = self:create_func_item(func_cfg.buttonName)
        if not is_null(func_item) then
          self._func_tbl[cfg_key] = func_item
        end
      else
        func_item:set_active(true)
      end
      if not is_null(func_item) and not_null(func_item.trans) then
        func_item.trans:SetSiblingIndex(sibling_index)
        sibling_index = sibling_index + 1
        func_item:set_data(func_cfg, index)
      end
    end
  end
end

function M:check_download_animation()
  for _, func_item in pairs(self._func_tbl) do
    if func_item and func_item.is_active then
      func_item:check_unlock_anim()
    end
  end
end

function M:get_func_items()
  return self._func_tbl
end

function M:get_app_trans(entrance_id)
  for _, func_item in pairs(self._func_tbl) do
    if func_item and func_item.is_active and func_item:check_entrance_id(entrance_id) then
      return func_item.trans
    end
  end
  return nil
end

function M:has_app(entrance_id)
  return self:get_app_trans(entrance_id) ~= nil
end

function M:on_phone_func_anim_hide_other(in_open_state_type)
  for _, func_item in pairs(self._func_tbl) do
    local open_state_type = func_item._func_cfg.openStateType
    if in_open_state_type ~= open_state_type then
      local canvas_group = UIUtil.find_cmpt(func_item.trans, nil, typeof(CanvasGroup))
      canvas_group.alpha = 0
    end
  end
end

function M:create_func_item(name)
  local func_trans = UIUtil.load_prefab_set_parent(self._trans_child_small, self._app_list_trans, name)
  if is_null(func_trans) then
    return nil
  end
  UIUtil.set_active(func_trans, true)
  return self:add_panel(func_item_cls, func_trans, self:get_extra_data())
end

return M
