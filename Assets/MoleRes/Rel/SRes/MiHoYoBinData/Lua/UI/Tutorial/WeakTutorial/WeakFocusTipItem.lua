local M = G.Class("WeakFocusTipItem", G.UIPanel)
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

function M:bind_input_action()
  base.bind_input_action(self)
end

function M:_add_ui_listener()
end

function M:set_text(text)
  local filtered_text = UIUtil.layout_text_filter(text)
  UIUtil.set_text_with_dynamic_sprite(self._text, filtered_text)
end

function M:refresh_sub_tip(focus_data)
  if focus_data then
    if focus_data.showHeadIcon then
      self._ui_state_dir:SetState(focus_data.dir)
      self._ui_state_group_profile:SetState(1)
      UIUtil.set_image(self._img_npc_profile, focus_data.icon, self:get_load_proxy())
    else
      self._ui_state_group_profile:SetState(0)
      self._ui_state_dir:SetState(focus_data.dir)
    end
    if focus_data.showSubTip and focus_data.subTipData then
      UIUtil.set_active(self._sub_tip, true)
      UIUtil.set_text_with_dynamic_sprite(self._sub_tip, UIUtil.layout_text_filter(focus_data.subTipData.tip))
      if self._sub_tip_orientation then
        self._sub_tip_orientation:SetOrientationType(focus_data.subTipData.orientation)
      end
    else
      UIUtil.set_active(self._sub_tip, false)
    end
  else
    UIUtil.set_active(self._sub_tip, false)
  end
end

return M
