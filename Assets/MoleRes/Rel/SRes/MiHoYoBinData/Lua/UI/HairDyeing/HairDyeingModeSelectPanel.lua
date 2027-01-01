local M = G.Class("HairDyeingModeSelectPanel", G.UIPanel)
local base = G.UIPanel
local coin_item_cls = common_ui_module.common_coin_item_view_cls
local anim_first_in = "hair_select_first_in"
local anim_event_ui_scene_open = "hair_uiscene_open"

function M:init()
  base.init(self)
  self.config.prefab_path = hair_dyeing_module.ui_prefab_path.mode_select
  self._on_mode_selected = nil
  self._on_close = nil
  self._consume_first_in = nil
  self._on_ui_scene_open = nil
  self._coin_item = nil
end

function M:on_create()
  base.on_create(self)
  self:bind_callback(self._btn_flower, pack(self, M._on_btn_flower))
  self:bind_callback(self._btn_dye, pack(self, M._on_btn_dye))
  self:bind_callback(self._btn_close, pack(self, M._on_btn_close))
  self:bind_callback(self._btn_help, pack(self, M._on_btn_help))
end

function M:register_events()
  base.register_events(self)
end

function M:set_on_mode_selected(callback)
  self._on_mode_selected = callback
end

function M:set_on_close(callback)
  self._on_close = callback
end

function M:set_first_in_handler(consume, on_ui_scene_open)
  self._consume_first_in = consume
  self._on_ui_scene_open = on_ui_scene_open
end

function M:play_enter_anim()
  local is_first_in = self._consume_first_in ~= nil and self._consume_first_in()
  if not is_first_in or not self._has_binder then
    if is_first_in then
      self:_notify_ui_scene_open()
    end
    base.play_enter_anim(self)
    return
  end
  self:play_anim(anim_first_in, function()
    self:_notify_ui_scene_open()
    self:enter_anim_call_back()
  end)
end

function M:on_animation_event(key_tag)
  if key_tag == anim_event_ui_scene_open then
    self:_notify_ui_scene_open()
    return
  end
  if base.on_animation_event then
    base.on_animation_event(self, key_tag)
  end
end

function M:_notify_ui_scene_open()
  if self._on_ui_scene_open then
    self._on_ui_scene_open()
  end
end

function M:_on_btn_flower()
  self:_select(hair_dyeing_module.dye_mode.flower)
end

function M:_on_btn_dye()
  self:_select(hair_dyeing_module.dye_mode.dye)
end

function M:_select(mode)
  self:_notify_ui_scene_open()
  if self._on_mode_selected then
    self._on_mode_selected(mode)
  end
end

function M:_on_btn_close()
  if self._on_close then
    self._on_close()
  end
end

function M:_on_btn_help()
  hair_dyeing_module:open_help_dialog()
end

return M
