local M = G.Class("FertilizerBlendHintScene", "UI/OverheadHint/HintSceneBase")
local base = G.HintSceneBase

function M:init()
  base.init(self)
  self.config.prefab_path = "UI/OverheadHint/FertilizerBlendHintScene"
  self.config.type = EUIType.Scene
  self.distance = fortune_wheel_module:get_hide_distance()
  self.hint_order = overhead_hint_module.overhead_hint_order.gentle_hint
  self.hint_item_cls_name = "UI/OverheadHint/FertilizerBlendHintItem"
end

function M:on_create()
  base.on_create(self)
end

function M:add_fertilizer_blend_hint(guid)
  if not player_module:is_local_player_scene_owner() then
    return
  end
  if not EntityUtil.is_valid(guid) then
    Logger.Log("_add_hint_item err guid = " .. tostring(guid))
    self:remove_hint_item(guid)
    return
  end
  local fertilizer_blend_state = fertilizer_blend_module:get_fertilizer_blend_state(guid)
  local cls = self:add_hint_item(guid)
  cls:refresh(guid, fertilizer_blend_state)
end

function M:remove_fertilizer_blend_hint(guid)
  self:remove_hint_item(guid)
end

function M:on_enable()
  base.on_enable(self)
end

function M:update(deltaTime)
  base.update(self, deltaTime)
end

function M:on_disable()
  base.on_disable(self)
end

function M:on_destroy()
  base.on_destroy(self)
end

function M:register_events()
  base.register_events(self)
  self:add_evt_listener(EventID.OnFertilizerBlendHintDistanceChanged, function(state_data)
    if is_null(state_data) or is_null(self.tbl_cur_show_hint_item) then
      return
    end
    local cls = self.tbl_cur_show_hint_item[state_data.guid]
    if cls then
      cls:set_detail_visible(state_data.isInDistance)
    end
  end)
end

function M:bind_input_action()
  base.bind_input_action(self)
end

return M
