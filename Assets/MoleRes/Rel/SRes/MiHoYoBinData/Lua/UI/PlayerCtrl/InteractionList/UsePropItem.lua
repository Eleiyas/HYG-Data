local M = G.Class("UsePropItem", G.UIPanel)
local base = G.UIPanel

function M:init()
  base.init(self)
end

function M:on_create()
  base.on_create(self)
  self:_add_ui_listener()
end

function M:on_enable()
  base.on_enable(self)
  self:refresh()
end

function M:on_disable()
  base.on_disable(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.LuaSetActionBtnState, function(active)
    self:refresh()
  end)
end

function M:unregister_events()
  base.unregister_events(self)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
end

function M:refresh()
  if is_null(self.game_obj) or self.holder == nil or is_null(self.holder.game_obj) then
    return
  end
  self:hide()
  do return end
  local has_any_active_item = self.holder:has_any_active_item()
  local config_id = self:_get_id()
  local player_guid = player_module:get_player_guid()
  local is_sitting = CsFurnitureUtil.IsEntitySitting(player_guid)
  if config_id and config_id ~= 0 and is_sitting and has_any_active_item then
    if item_module:is_contain_cup(config_id) or config_id == 10251 or item_module:is_contain_coffee_cup(config_id) then
      UIUtil.set_text_by_id(self._txt_interact_name, "Interaction_Drink")
    else
      UIUtil.set_text_by_id(self._txt_interact_name, "Interaction_Eat")
    end
    self:show()
  else
    self:hide()
  end
end

function M:_get_id()
  local config_id = 0
  if not config_id or config_id == 0 then
    local guid = player_module:get_player_guid()
    if 0 < guid then
      config_id = CsToolUtil.GetCurrentToolConfigId(guid)
      if config_id and (item_module:is_food(config_id) or item_module:is_contain_coffee_cup(config_id)) then
        return config_id
      end
    end
  else
    return config_id
  end
  return 0
end

function M:show()
  if is_null(self.game_obj) then
    return
  end
  UIUtil.set_active(self.game_obj, true)
end

function M:hide()
  if is_null(self.game_obj) then
    return
  end
  UIUtil.set_active(self.game_obj, false)
end

function M:set_last_index()
  self.trans:SetAsLastSibling()
end

return M
